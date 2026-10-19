extends Node
## Player settings in user://settings.cfg (TECH_DESIGN §11): audio, controls, language,
## subtitles, accessibility and graphics. Applied at startup and whenever a value changes.

signal changed(key: String)

var PATH: String = UserDir.path("settings.cfg")   # UserDir: tests and dev runs keep their own
const BUSES := ["Master", "Ambience", "SFX", "Radio", "Voice", "Music", "UI"]
const SUBTITLE_SIZES := [22, 28, 36, 46]

const DEFAULTS := {
	"audio/Master": 0.9, "audio/Ambience": 0.8, "audio/SFX": 0.9, "audio/Radio": 0.9,
	"audio/Voice": 1.0, "audio/Music": 0.7, "audio/UI": 0.8,
	"controls/mouse_sensitivity": 0.0025, "controls/invert_y": false, "controls/stick_sensitivity": 2.6,
	"game/language": "", "game/subtitles": true, "game/subtitle_size": 1, "game/subtitle_background": true,
	"game/pause_clock_in_dialogue": false,
	"game/objective": true,
	"game/hints": 1,   # Hellem's hints: 0 off, 1 subtle (her first line on a stalled step only), 2 full (R3 review, 17/10)   # (on by default; its notes hint, they do not solve: Allan, 15/10)
	 "game/asked_objective": false, "game/taught_walkie": false, "player/name": "",
	"access/reduce_effects": false,
	"video/fullscreen": false, "video/vsync": true, "video/fov": 62.0, "video/render_scale": 1.0,
	"video/quality": "medium",
	"video/smooth_aa": true,   # TAA (no shimmer in motion) + a light sharpen in the station's post
	"video/max_fps": 0,   # 0: no cap of the player's own (V-Sync, or 240 without it)
}

var _cfg := ConfigFile.new()


func _ready() -> void:
	InputSetup.register_defaults()
	_cfg.load(PATH)   # missing file is fine: defaults apply
	if OS.has_feature("template") and not _cfg.has_section_key("video", "fullscreen"):
		_cfg.set_value("video", "fullscreen", true)   # a player's first start fills the screen; dev runs stay windowed
	if older_amd() and not _cfg.has_section_key("video", "smooth_aa"):
		_cfg.set_value("video", "smooth_aa", false)   # (TAA spread black blocks there: see older_amd)
	if older_amd() and not _cfg.has_section_key("video", "render_scale"):
		_cfg.set_value("video", "render_scale", 0.75)   # (a 2 GB card: 3D drawn at 3/4 and scaled up)
	elif retina_mac() and not _cfg.has_section_key("video", "render_scale"):
		# A Mac's Retina screen: 3D drawn at 0.65 and rebuilt by MetalFX (19/10, M4, high, radio room:
		# 24 fps native against 39 at 0.67 and 46 at 0.5, the radio's labels as legible; full
		# resolution was 5.4 million pixels a frame). A player who sets the slider keeps theirs.
		_cfg.set_value("video", "render_scale", 0.65)
	_load_remaps()
	apply_all()
	get_tree().root.size_changed.connect(_fit_ui)
	_fit_ui()


## A Mac on a Retina (HiDPI) screen, drawing through Metal: MetalFX can rebuild a smaller picture.
func retina_mac() -> bool:
	return OS.get_name() == "macOS" and RenderingServer.get_current_rendering_driver_name() == "metal" \
		and DisplayServer.screen_get_scale() >= 1.5


## An older AMD card (GCN: Radeon RX 400/500, Vega, R7/R9, HD; a player's RX 550, 18/10/2026): in
## Godot's Forward+ its screen-space reflections and TAA turned stray invalid pixels into black
## blocks that spread over the picture. There the game starts without TAA, and the station leaves
## its screen-space reflections off whatever the quality.
static func older_amd() -> bool:
	if OS.get_environment("DEAD_AIR_WEAK_GPU") == "1":   # (to try this profile on any machine)
		return true
	var vendor := RenderingServer.get_video_adapter_vendor().to_lower()
	if not (vendor.contains("amd") or vendor.contains("ati") or vendor.contains("advanced micro")):
		return false
	var name := RenderingServer.get_video_adapter_name().to_lower()
	var re := RegEx.create_from_string("rx ?[45]\\d\\d|vega|\\br[579] |\\bhd ?[5-8]\\d{3}|radeon\\(tm\\) graphics|polaris")
	return re.search(name) != null


func get_value(key: String) -> Variant:
	var parts := key.split("/")
	return _cfg.get_value(parts[0], parts[1], DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	var parts := key.split("/")
	_cfg.set_value(parts[0], parts[1], value)
	_cfg.save(PATH)
	_apply(key)
	changed.emit(key)


func subtitle_font_size() -> int:
	return SUBTITLE_SIZES[clampi(int(get_value("game/subtitle_size")), 0, SUBTITLE_SIZES.size() - 1)]


func apply_all() -> void:
	for key in DEFAULTS:
		_apply(key)


func _apply(key: String) -> void:
	var value: Variant = get_value(key)
	if key.begins_with("audio/"):
		var bus := AudioServer.get_bus_index(key.trim_prefix("audio/"))
		if bus >= 0:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(value), 0.0001)))
	elif key == "game/language":
		var lang := str(value)
		TranslationServer.set_locale(lang if lang != "" else _system_language())
	elif key == "video/fullscreen":
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
			if not value and OS.has_feature("template"):
				_fit_window.call_deferred()
	elif key == "video/vsync":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		if not PauseMenu.dev_run():
			Engine.max_fps = _fps_cap()
	elif key == "video/max_fps":
		if not PauseMenu.dev_run():
			Engine.max_fps = _fps_cap()
	elif key == "video/render_scale":
		get_tree().root.scaling_3d_scale = float(value)
		_apply_upscaler()
	elif key == "video/smooth_aa":
		_apply_upscaler()


## How the 3D picture is scaled and smoothed. Measured with dev/noise_audit: TAA cuts the shimmer of
## fine detail in motion ~2.5×; FXAA then only blurs, so it is off. Without TAA, MSAA 2× + FXAA
## (sharper, shimmers when turning). Below full resolution on a Mac, MetalFX rebuilds the picture
## nearly at full sharpness (measured fullscreen on the M4 Air, medium, 0.5: the radio's text as crisp
## as native at 45 fps against 21 native; bilinear blurred it, and under 0.5 MetalFX lets the CRT
## grain break the text up). It smooths in time by itself, so TAA, MSAA and FXAA step aside. Elsewhere
## the scale stays bilinear (FSR 2 sharpened the CRT grain into noise).
func _apply_upscaler() -> void:
	var root := get_tree().root
	var metalfx := float(get_value("video/render_scale")) < 0.99 and RenderingServer.get_current_rendering_driver_name() == "metal"
	var smooth := bool(get_value("video/smooth_aa"))
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if metalfx else Viewport.SCALING_3D_MODE_BILINEAR
	root.use_taa = smooth and not metalfx
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if smooth or metalfx else Viewport.SCREEN_SPACE_AA_FXAA
	root.msaa_3d = Viewport.MSAA_DISABLED if metalfx else int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", Viewport.MSAA_2X)) as Viewport.MSAA


## With V-Sync off nothing held the frame rate: the menu and the pause screen ran the GPU flat out
## (fans, heat, a laptop's battery). And a game left behind (Alt+Tab, minimised: the night is paused
## by then) drew at full rate for nobody. Dev runs keep their own rate (captures, recordings, --perf).
const FPS_CAP_NO_VSYNC := 240
const FPS_BEHIND := 15


func _fps_cap() -> int:
	var own := int(get_value("video/max_fps"))   # the player's choice (Settings: 30 keeps a fanless laptop cool)
	if own > 0:
		return own
	return 0 if bool(get_value("video/vsync")) else FPS_CAP_NO_VSYNC


func _notification(what: int) -> void:
	if PauseMenu.dev_run():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Engine.max_fps = FPS_BEHIND
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = _fps_cap()


## A window larger than the screen (1920×1080 on a 1080p laptop at 125% scaling, the usual Windows
## setting) would hang off its edges, title bar and all: shrink it to 90% of the free area, centred.
func _fit_window() -> void:
	var screen := DisplayServer.window_get_current_screen()
	var free := DisplayServer.screen_get_usable_rect(screen)
	var size := Vector2(DisplayServer.window_get_size())
	if size.x <= free.size.x and size.y <= free.size.y:
		return
	var k := minf(free.size.x * 0.9 / size.x, free.size.y * 0.9 / size.y)
	var fitted := Vector2i(size * k)
	DisplayServer.window_set_size(fitted)
	DisplayServer.window_set_position(free.position + (free.size - fitted) / 2)


## The interface keeps its share of the screen from 810 px of height up: its text and boxes are
## sized for 1280×720 to 1440×810, and a larger window draws that same 1440×810 layout bigger
## (1080p ×1.33, 1440p ×1.78, 4K ×2.67). Laid out for 1080p as before, the HUD at 1080p was its
## 720p pixel size on a screen half as tall again: objective and notes ~17 px (playtest 15/10).
## Below 810 it keeps its own size, which the Deck's 1280×800 and 1280×720 fit (a plain
## canvas_items stretch shrank its smallest text to ~9 px there).
const UI_BASE := Vector2(1440.0, 810.0)


func _fit_ui() -> void:
	var root := get_tree().root
	root.content_scale_factor = ui_scale(Vector2(root.size))


## How much the interface grows in a window of this size (pixels).
static func ui_scale(window: Vector2) -> float:
	return maxf(1.0, minf(window.x / UI_BASE.x, window.y / UI_BASE.y))


func _system_language() -> String:
	return "pt_BR" if OS.get_locale_language() == "pt" else "en"


# ---------------------------------------------------------------- remapping

func remap_action(action: String, events: Array[InputEvent]) -> void:
	InputMap.action_erase_events(action)
	for e in events:
		InputMap.action_add_event(action, e)
	_cfg.set_value("input", action, events)
	_cfg.save(PATH)


func reset_controls() -> void:
	if _cfg.has_section("input"):
		_cfg.erase_section("input")
		_cfg.save(PATH)
	InputSetup.register_defaults()


func _load_remaps() -> void:
	if not _cfg.has_section("input"):
		return
	for action in _cfg.get_section_keys("input"):
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
			for e in _cfg.get_value("input", action, []):
				if e is InputEvent:
					InputMap.action_add_event(action, e)
