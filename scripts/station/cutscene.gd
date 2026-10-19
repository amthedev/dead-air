class_name Cutscene
extends Node
## A night's opening, before the operator has the room (Allan, 19/10: "antes de começar um novo
## turno, uma cutscene... e mostrando como o jogo funciona, como um manual, só que em vídeo"). Shot
## by shot from data/cutscenes.json:
##   city    {set, seconds, push}            the night's city through a cinematic camera of its own
##   station {from, to, look, seconds}       a camera moving through the station
##   manual  {console, seconds, title, text, keys, act}   the visual manual: the camera at a console,
##                                           a card with what it is for and the key, and the thing
##                                           working on screen (act: tune, board, power, cameras, robot)
## Every shot may carry a caption (a tr key, the narration's subtitle) and a voice (an audio file,
## the operator's own voice). Letterboxed; held E (or the pad's A) skips it; then the night's card.

signal finished

const DATA := "res://data/cutscenes.json"
const HOLD_TO_SKIP := 0.9
const BAR := 0.11   # letterbox height, a fraction of the screen

var station: Station
var _shots: Array = []
var _i := -1
var _t := 0.0
var _cam: Camera3D
var _layer: CanvasLayer
var _caption: Label
var _card: PanelContainer
var _card_title: Label
var _card_text: Label
var _card_keys: Label
var _skip: Label
var _hold := 0.0
var _city_view: TextureRect
var _city_port: SubViewport
var _city_cam: Camera3D
var _voice: AudioStreamPlayer
var _shot_tween: Tween
var _done := false
var _archive: ColorRect      # the old-recording look over the picture (the past)
var _stamp: Label            # the recording's date and time, running
var _stamp_t := 0.0
var _stamp_base := -1.0
var _stamp_day := ""
var _rec_set: CitySet
var _rec_name := ""
var _rec_from := 0.0
var _rec_rate := 1.0
var _fill: OmniLight3D


## A night's opening is its story (Allan, 19/10: "cutscene antes de iniciar tem que mostrar o passado...
## o que aconteceu, ou o que sabemos até o momento"): "story". The walking manual is apart ("manual"),
## every night's so far, from the pause menu.
static func shots_for(mission: String, part: String = "") -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		return []
	if part == "manual":   # every night's manual so far, the first night's first
		var all: Array = []
		for night in range(1, int(mission.trim_prefix("m")) + 1):
			all.append_array(((data as Dictionary).get("m%02d" % night, {}) as Dictionary).get("manual", []))
		return all
	var story: Array = ((data as Dictionary).get(mission, {}) as Dictionary).get("story", [])
	return story.filter(func(s: Dictionary) -> bool:   # (a recap line only when that is what happened)
		return not s.has("if") or Sim.sim == null or Condition.evaluate(s["if"], Sim.sim))


func _init(p_station: Station, shots: Array) -> void:
	station = p_station
	_shots = shots
	name = "Cutscene"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	Sim.held = true   # (the night waits: nobody calls in the middle of the opening)
	var p := station.player
	p.set_physics_process(false)
	p.set_process_unhandled_input(false)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	station.add_child(_cam)
	_cam.make_current()
	# A soft fill on the camera for the manual's close views (a console in a dark corner read black).
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.93, 0.82)
	_fill.light_energy = 0.0
	_fill.omni_range = 2.4
	_fill.shadow_enabled = false
	_cam.add_child(_fill)
	_fill.position = Vector3(0.0, 0.25, 0.1)
	if station._subtitles:   # (the station's own notes wait: they came up over the opening)
		station._subtitles.visible = false
	_build_overlay()
	_next()


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 29
	add_child(_layer)
	_city_view = TextureRect.new()
	_city_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_city_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_city_view.visible = false
	_city_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_city_view)
	# The past's look (Allan: the opening shows what happened): grey, worn, grain and lines, a soft
	# roll; drawn over whatever the camera sees, on the shots marked "archive".
	_archive = ColorRect.new()
	_archive.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += (h(vec2(floor(uv.y * 240.0), floor(TIME * 24.0))) - 0.5) * 0.0025;
	vec3 c = texture(screen, uv).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	g = pow(g, 0.9) * 1.12;
	vec3 tint = vec3(g) * vec3(1.0, 0.97, 0.9);
	float grain = (h(uv * vec2(1280.0, 720.0) + TIME * 37.0) - 0.5) * 0.13;
	float lines = 0.92 + 0.08 * sin(uv.y * 900.0);
	float roll = 0.96 + 0.04 * sin(uv.y * 6.0 - TIME * 2.0);
	vec2 d = uv - 0.5;
	float vig = 1.0 - dot(d, d) * 1.4;
	COLOR = vec4((tint + grain) * lines * roll * vig, 1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_archive.material = mat
	_archive.visible = false
	_layer.add_child(_archive)
	_stamp = Label.new()
	_stamp.add_theme_font_override("font", UiTheme.mono())
	_stamp.add_theme_font_size_override("font_size", 26)
	_stamp.add_theme_color_override("font_color", Color(0.92, 0.92, 0.85, 0.9))
	_stamp.anchor_left = 0.0
	_stamp.anchor_top = BAR + 0.02
	_stamp.offset_left = 40
	_stamp.visible = false
	_layer.add_child(_stamp)
	for top in [true, false]:   # the letterbox
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
		_layer.add_child(bar)
	_caption = Label.new()
	_caption.anchor_left = 0.1
	_caption.anchor_right = 0.9
	_caption.anchor_top = 1.0 - BAR + 0.012
	_caption.anchor_bottom = 1.0 - 0.012
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override("font", UiTheme.sans())
	_caption.add_theme_font_size_override("font_size", 24)
	_caption.add_theme_color_override("font_color", Color(0.88, 0.87, 0.82))
	_layer.add_child(_caption)
	# The manual's card: what a thing is for, and the key, on the left of the picture.
	_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.035, 0.03, 0.86)
	style.border_color = Color(0.72, 0.9, 0.3, 0.85)
	style.border_width_left = 4
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 20
	style.content_margin_bottom = 22
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	_card.add_theme_stylebox_override("panel", style)
	_card.anchor_left = 0.0
	_card.anchor_top = 0.3
	_card.offset_left = 0.0
	_card.custom_minimum_size = Vector2(520, 0)
	_card.visible = false
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_card.add_child(col)
	var kicker := Label.new()
	kicker.text = tr("manual.kicker")
	kicker.add_theme_font_override("font", UiTheme.mono())
	kicker.add_theme_font_size_override("font_size", 15)
	kicker.add_theme_color_override("font_color", Color(0.72, 0.9, 0.3))
	col.add_child(kicker)
	_card_title = Label.new()
	_card_title.add_theme_font_override("font", UiTheme.stencil())
	_card_title.add_theme_font_size_override("font_size", 40)
	_card_title.add_theme_color_override("font_color", Color(0.93, 0.92, 0.86))
	col.add_child(_card_title)
	_card_text = Label.new()
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_text.custom_minimum_size = Vector2(470, 0)
	_card_text.add_theme_font_override("font", UiTheme.sans())
	_card_text.add_theme_font_size_override("font_size", 22)
	_card_text.add_theme_color_override("font_color", Color(0.82, 0.82, 0.78))
	col.add_child(_card_text)
	_card_keys = Label.new()
	_card_keys.add_theme_font_override("font", UiTheme.mono())
	_card_keys.add_theme_font_size_override("font_size", 19)
	_card_keys.add_theme_color_override("font_color", Color(0.98, 0.86, 0.35))
	col.add_child(_card_keys)
	_skip = Label.new()
	_skip.text = InputHints.format(tr("cutscene.skip"))
	_skip.add_theme_font_override("font", UiTheme.sans())
	_skip.add_theme_font_size_override("font_size", 16)
	_skip.add_theme_color_override("font_color", Color(0.55, 0.55, 0.52))
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = BAR * 0.5
	_skip.offset_left = -360
	_skip.offset_right = -28
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_layer.add_child(_skip)


func _process(delta: float) -> void:
	if _done:
		return
	# Held E / A: skip the rest (a tap does nothing, so nobody skips by accident).
	if Input.is_action_pressed("interact"):
		_hold += delta
		_skip.modulate = Color(1, 1, 1, 0.6 + 0.4 * minf(_hold / HOLD_TO_SKIP, 1.0))
		if _hold >= HOLD_TO_SKIP:
			_finish()
			return
	else:
		_hold = 0.0
		_skip.modulate = Color(1, 1, 1, 0.6)
	if _i < 0 or _i >= _shots.size():
		return
	_t += delta
	if _rec_set and is_instance_valid(_rec_set):
		_rec_set.pose_recording(_rec_name, _rec_from + maxf(_t, 0.0) * _rec_rate)
	if _stamp.visible and _stamp_base >= 0.0:
		var secs := int(_stamp_base + maxf(_t, 0.0))
		_stamp.text = "● REC   %s   %02d:%02d:%02d" % [_stamp_day, (secs / 3600) % 24, (secs / 60) % 60, secs % 60]
	if _t >= float((_shots[_i] as Dictionary).get("seconds", 5.0)):
		_next()


func _next() -> void:
	_i += 1
	_t = 0.0
	if _shot_tween:
		_shot_tween.kill()
	if _i >= _shots.size():
		_finish()
		return
	var shot: Dictionary = _shots[_i]
	_caption.text = StoryText.fill(tr(str(shot["caption"]))) if shot.has("caption") else ""
	if shot.has("voice") and ResourceLoader.exists(str(shot["voice"])):
		if _voice:
			_voice.queue_free()
		_voice = AudioStreamPlayer.new()
		_voice.stream = load(str(shot["voice"]))
		_voice.bus = "Voice"
		add_child(_voice)
		_voice.play()
	_card.visible = false
	_fill.light_energy = 0.0
	_archive.visible = bool(shot.get("archive", false))
	_stamp.visible = shot.has("stamp")
	if shot.has("stamp"):   # "D1 23:46:10": the day, and the clock it starts from
		var parts := str(shot["stamp"]).split(" ")
		_stamp_day = parts[0]
		var hms := parts[1].split(":")
		_stamp_base = int(hms[0]) * 3600.0 + int(hms[1]) * 60.0 + (float(hms[2]) if hms.size() > 2 else 0.0)
	_rec_set = null
	# Walking the station in his own eyes, he is not also standing there (he was seen passing himself).
	station.player.body.visible = str(shot.get("type", "")) in ["operator", "station"]
	_drop_city()
	match str(shot.get("type", "")):
		"operator":
			_operator(shot)
		"city":
			_city(shot)
		"station":
			_station(shot)
		"manual":
			_manual(shot)
		"black":   # nothing but the words, and the hiss of a dead channel
			_city_view.visible = false
			_cam.global_transform = Transform3D(Basis(), Vector3(0, -50, 0))
			AudioDirector.play_sfx("static", -10.0)


## The night's city through a camera of its own (not the CCTV's): the set's own view, pushed in slowly.
func _city(shot: Dictionary) -> void:
	_city_port = SubViewport.new()
	_city_port.own_world_3d = true
	_city_port.size = get_viewport().get_visible_rect().size
	_city_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_city_port)
	var set: CitySet
	match str(shot.get("set", "bridge")):
		"yard":
			set = RailYard.new()
		"aurora":
			set = AuroraStreet.new()
		"linha_norte":
			set = LinhaNorte.new()
		_:
			set = BridgeEast.new()
	_city_port.add_child(set)
	if shot.has("recording"):   # the past, played back: the set posed at its recording's moments
		_rec_set = set
		_rec_name = str(shot["recording"])
		_rec_from = float(shot.get("from_t", 0.0))
		_rec_rate = float(shot.get("rate", 1.0))
		set.pose_recording(_rec_name, _rec_from)
	elif Sim.sim:
		set.sync(Sim.sim)
	_city_cam = Camera3D.new()
	_city_cam.fov = 52.0
	_city_port.add_child(_city_cam)
	var from := set.camera.global_transform if set.camera else Transform3D(Basis(), Vector3(0, 3, 8))
	_city_cam.global_transform = from
	_city_cam.make_current()
	var push := float(shot.get("push", 2.0))
	var to := from.translated_local(Vector3(0, -0.3, -push))
	_shot_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_shot_tween.tween_property(_city_cam, "global_transform", to, float(shot.get("seconds", 6.0)))
	_city_view.texture = _city_port.get_texture()
	_city_view.visible = true


func _drop_city() -> void:
	_city_view.visible = false
	_city_view.texture = null
	if _city_port:
		_city_port.queue_free()
		_city_port = null


## A camera through the station: from → to, looking at `look` (or straight ahead).
func _station(shot: Dictionary) -> void:
	var a := _vec(shot["from"])
	var b := _vec(shot.get("to", shot["from"]))
	var look := _vec(shot["look"]) if shot.has("look") else b + Vector3(0, 0, -1)
	_cam.global_transform = Transform3D(Basis(), a).looking_at(look, Vector3.UP)
	var end := Transform3D(Basis(), b).looking_at(look, Vector3.UP)
	_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shot_tween.tween_property(_cam, "global_transform", end, float(shot.get("seconds", 5.0)))


## Over the operator's shoulder, wherever the night has put him, closing in on what he faces.
func _operator(shot: Dictionary) -> void:
	var p := station.player
	var eyes := p.camera.global_position
	var fwd := -p.global_transform.basis.z
	var side := p.global_transform.basis.x
	var look := eyes + fwd * 3.0 + Vector3(0, -0.25, 0)
	var a := eyes - fwd * 1.5 + side * 0.45 + Vector3(0, 0.15, 0)
	var b := eyes - fwd * 0.9 + side * 0.35 + Vector3(0, 0.05, 0)
	_cam.global_transform = Transform3D(Basis(), a).looking_at(look, Vector3.UP)
	_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shot_tween.tween_property(_cam, "global_transform", Transform3D(Basis(), b).looking_at(look, Vector3.UP), float(shot.get("seconds", 4.5)))


## The station's doors (station.gd: the corridor runs along x, |z| < 1.25): the room side and the
## corridor side of each, so the walk between consoles goes through them, never through a wall.
const DOORS := {
	"radio": [Vector3(0.0, 0, -2.3), Vector3(0.0, 0, 0.0)],
	"archive": [Vector3(-8.25, 0, -2.3), Vector3(-8.25, 0, 0.0)],
	"energy": [Vector3(-7.75, 0, 2.3), Vector3(-7.75, 0, 0.0)],
	"workshop": [Vector3(7.75, 0, 2.3), Vector3(7.75, 0, 0.0)],
}
const EYE := 1.62
const WALK := 1.7    # m/s, a walk with somewhere to be
const STRIDE := 0.62 # s between steps


static func _room(p: Vector3) -> String:
	if p.z < -1.25:
		return "radio" if p.x > -5.5 else "archive"
	if p.z > 1.25:
		return "energy" if p.x < 0.0 else "workshop"
	return "corridor"


## Floor points from `a` to `b` through the doors between their rooms.
static func _route(a: Vector3, b: Vector3) -> Array:
	var ra := _room(a)
	var rb := _room(b)
	var pts := [a]
	if ra != rb:
		if ra != "corridor":
			pts.append(DOORS[ra][0])
			pts.append(DOORS[ra][1])
		if rb != "corridor":
			pts.append(DOORS[rb][1])
			pts.append(DOORS[rb][0])
	pts.append(b)
	return pts


## Walked in first person: eyes at standing height with a step's bob, facing where he goes, the
## boots on the concrete; then `done`.
func _walk(to: Vector3, face: Vector3, done: Callable) -> void:
	var from := Vector3(_cam.global_position.x, 0, _cam.global_position.z)
	var pts := _route(from, Vector3(to.x, 0, to.z))
	var lengths := []
	var total := 0.0
	for k in range(1, pts.size()):
		var d: float = (pts[k] as Vector3).distance_to(pts[k - 1])
		lengths.append(d)
		total += d
	if total < 0.2:
		done.call()
		return
	var secs := total / WALK
	_t -= secs + 0.9   # (the shot's own seconds start once he is there)
	var yaw0 := _cam.global_rotation.y
	var step_t := [0.0]
	_shot_tween = create_tween()
	_shot_tween.tween_method(func(u: float) -> void:
		var dist := u * total
		var k := 0
		while k < lengths.size() - 1 and dist > float(lengths[k]):
			dist -= float(lengths[k])
			k += 1
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var seg := float(lengths[k])
		var p := a.lerp(b, clampf(dist / maxf(seg, 0.001), 0.0, 1.0))
		var walked := u * total
		var bob := sin(walked / (WALK * STRIDE) * PI) * 0.025
		var dir := (b - a).normalized()
		var near_end := total - walked < 1.2
		var target := face if near_end else p + dir * 3.0 + Vector3(0, EYE - 0.15, 0)
		var eye := Vector3(p.x, EYE + absf(bob), p.z)
		var want := Transform3D(Basis(), eye).looking_at(Vector3(target.x, target.y if near_end else eye.y - 0.12, target.z), Vector3.UP)
		_cam.global_transform = Transform3D(_cam.global_transform.basis.slerp(want.basis, 0.12), eye)
		step_t[0] += get_process_delta_time()
		if step_t[0] >= STRIDE:
			step_t[0] = 0.0
			AudioDirector.play_sfx("step", -10.0, randf_range(0.92, 1.08)), 0.0, 1.0, secs)
	_shot_tween.tween_callback(done)


## The manual: he walks to the console, leans into its view, and the card to a console's own view, the card says what it is for and the key,
## and the thing is seen working (nothing in the night changes: every act is put back).
func _manual(shot: Dictionary) -> void:
	var console := station.consoles.get(str(shot.get("console", ""))) as Console
	if console and not bool(shot.get("walked", false)) and _i > 0:
		var stand := console.global_position + console.global_transform.basis.z.normalized() * 1.05
		var face := console.global_position + Vector3(0, 1.05, 0)
		_card.visible = false
		_walk(stand, face, func() -> void:
			var again := shot.duplicate()
			again["walked"] = true
			_manual(again))
		return
	if bool(shot.get("front", false)) and console:   # (from in front of the thing itself: its own view looked past it)
		var c := console.global_transform
		var centre := c.origin + Vector3(0, 0.85, 0)
		var b := centre + c.basis.z.normalized() * 1.1 + c.basis.x.normalized() * 0.2 + Vector3(0, 0.45, 0)
		if not bool(shot.get("walked", false)):
			var a := centre + c.basis.z.normalized() * 1.5 + c.basis.x.normalized() * 0.35 + Vector3(0, 0.55, 0)
			_cam.global_transform = Transform3D(Basis(), a).looking_at(centre, Vector3.UP)
		_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_shot_tween.tween_property(_cam, "global_transform", Transform3D(Basis(), b).looking_at(centre, Vector3.UP), float(shot.get("seconds", 6.0)))
	elif shot.has("from") and shot.has("look"):   # (a framing of its own: some consoles' views look past them)
		var look := _vec(shot["look"])
		_cam.global_transform = Transform3D(Basis(), _vec(shot["from"])).looking_at(look, Vector3.UP)
		_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_shot_tween.tween_property(_cam, "global_transform", Transform3D(Basis(), _vec(shot.get("to", shot["from"]))).looking_at(look, Vector3.UP), float(shot.get("seconds", 6.0)))
	elif console:
		var view := console.focus.global_transform
		if not bool(shot.get("walked", false)):   # (walked up to it: he leans in from where he stands)
			_cam.global_transform = view.translated_local(Vector3(0.05, 0.05, 0.55))
		_shot_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_shot_tween.tween_property(_cam, "global_transform", view, 1.1)
	_fill.light_energy = 0.55
	_card_title.text = tr(str(shot.get("title", "")))
	_card_text.text = StoryText.fill(tr(str(shot.get("text", ""))))
	_card_keys.text = InputHints.format(tr(str(shot["keys"]))) if shot.has("keys") else ""
	_card_keys.visible = shot.has("keys")
	_card.visible = true
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.4).set_delay(0.5)
	match str(shot.get("act", "")):
		"tune":   # the dial sweeps up the band and settles back where it was
			var radio := console as RadioConsole
			if radio:
				var was := radio.frequency
				var t := create_tween()
				t.tween_interval(1.6)
				for k in 24:
					t.tween_callback(radio.tune_by.bind(0.05))
					t.tween_interval(0.06)
				t.tween_interval(1.2)
				t.tween_callback(func() -> void:
					if is_instance_valid(radio):
						radio.tune_by(was - radio.frequency))


func _finish() -> void:
	if _done:
		return
	_done = true
	if _shot_tween:
		_shot_tween.kill()
	if _voice:
		_voice.stop()
	_drop_city()
	Sim.held = false
	station.player.body.visible = true
	if station._subtitles:
		station._subtitles.visible = true
	var p := station.player
	p.camera.make_current()
	p.set_physics_process(true)
	p.set_process_unhandled_input(true)
	_cam.queue_free()
	finished.emit()
	queue_free()


static func _vec(v: Variant) -> Vector3:
	var a := v as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
