class_name RadioConsole
extends Console

## A Mara line reached the receiver; `audible` is false when it arrived as noise (not tuned / no
## power / Eco). Subtitles follow this so they never show more than the radio could.
signal line_received(key: String, audible: bool)
## Hellem spoke while the receiver was off her frequency (after first contact): a note for the HUD,
## which says where to tune.
signal off_tune(text: String)
## Why the last line was not heard, for its subtitle: where Hellem is when the set is tuned away
## ("" when it was just lost: the set off, the Eco).
var lost_reason: String = ""
## The main radio (MISSION_01 §9/§11). Left CRT: frequency, signal meter and the radio log.
## Right CRT: what the operator can say. Tuning is local presentation state; everything that
## changes the world goes through Sim intents.

const MODEL := preload("res://assets/models/articulated/radio_console.scn")   # tuning knob turns (dev/articulate)
const MIC := preload("res://assets/models/props/desk_microphone.glb")
const MARA_FREQ := 147.30
const DC_FREQ := 152.40
const TEO_FREQ := 151.10      # chapter 2: a second survivor, central hospital
const BAND_MIN := 140.0
const BAND_MAX := 175.0
const LOCK_WIDTH := 0.06
const NEAR_WIDTH := 0.6       # MHz: inside this a station still bleeds through, in fragments (the meter rises)
const REPEAT_AFTER := 1.0     # s locked on 147.30 before Hellem repeats what was missed
const MISSED_KEEP := 2        # she repeats at most her last two lines
const SWEEP_MHZ_S := 30.0     # the memory button turns the dial at this pace once the hand is on the knob
const HAND_LEAD := 0.25       # s from the press to the hand on the knob (measured: ~0.2 s to the grip)
const OFF_TUNE_NOTE_GAP := 8.0   # s between two HUD notes about the tuning
const ROUTES := ["deck", "walkway", "tunnel", "long"]
const TEO_PLANS := ["aurora", "viaduto", "ficar"]   # chapter 3: which way Teo's group goes
# Reply menu rows: one line each, all the same height, so nothing below a row moves when its text
# or its mark changes (playtest 13/10: a mark that wrapped pushed every choice under it down).
const ROW_W := 366.0
const ROW_H := 27.0          # one line at 22 px with the button's frame
const ROW_H2 := 47.0         # two lines at 20 px: a text too long for one readable line
const ROW_FONT := 22
const ROW_FONT_MIN := 18     # a long row shrinks its letters this far (still legible at 720p)...
const ROW_FONT_TWO := 20     # ...and past that takes two lines, never "…" (later chapters' signals)
const LABEL_LINE := 20.0     # a 20 px status line, and 3 px between lines (Label)
const CLICK_SHIELD := 0.5    # s: rows just replaced take no click this long (a double click lands nowhere; macOS ~0.5 s)
const SWAP_BLANK := 0.15     # s: the list is dark this long when its rows are replaced (TAA would ghost the old ones)...
const SWAP_BLANK_FRAMES := 6 # ...and at least this many frames: the smoothing fades per frame, not per second
const MARK_W := 24.0         # the right-hand column of ✓ / ✗ / ↻, never part of the text
const MARK_OK := "✓"
const MARK_TRIED := "✗"      # tried here and it would fail the same way again
const MARK_RETRY := "↻"      # tried and failed, but what made it fail has changed since
const MARK_LIFT := -1.0      # the marks' vertical nudge to the row's middle (measured on captures)
const MARK_LIFT_RETRY := -3.0

var frequency: float = 144.10
var _left: ScreenSurface
var _right: ScreenSurface
var _freq_label: Label
var _memory: Button           # jumps to the next known station; its text says which
var _sweep_to: float = -1.0   # where the memory button is taking the dial (-1: nowhere)
var _sweep_wait: float = 0.0   # s before the dial moves: the hand's way to the knob
var _memory_last: float = -1.0   # where its last press went: from there it steps on along the list
var _memory_shield: float = 0.0  # s: its text just changed, so a click meant for the old one is dropped
var _meter: Label
var _head: Label
var _log: RichTextLabel
var _menu: Control            # the whole reply screen: the list of choices and the fixed footer
var _list: VBoxContainer      # the rows of the menu on screen
var _rows: VBoxContainer      # where the rows being built go (compared with _list, see _rebuild_menu_if_needed)
var _scroll: ScrollContainer
var _wait: Button             # AGUARDAR: in the footer, never where a choice was
var _title: Label
var _legend_line: RichTextLabel   # what the marks mean, on the title line while a menu shows any
var _shield_left: float = 0.0     # rows take no click while > 0 (see _settle_rows)
var _blank_left: float = 0.0      # the list stays dark while this or _blank_frames is > 0
var _blank_frames: int = 0
var _menu_state: String = "root"
var _menu_route: String = ""
var _shown_menu: String = ""  # state|route the rows on screen were built for
var _menu_ids: Array[String] = []   # the evidence an argument menu lists, fixed while it is open
var _marks_seen: Dictionary = {}
var _log_lines: Array[String] = []
var _static: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
## The dub (VoiceLines): a recorded line plays here, started with its subtitle; the babble keeps quiet
## for a line that has a recording.
const RADIO_VOICE_DB := 6.0     # a voice through the set (it was quiet under the static)
const PERSON_VOICE_DB := 8.0    # and spoken beside you
var _recorded: AudioStreamPlayer    # a recorded line over the radio / intercom / walkie: in the ear, through the set's band
var _in_person: AudioStreamPlayer3D  # and spoken beside the player: from Hellem's own mouth
var _dropout := 0.0                  # seconds to the next break-up of the signal
var _dropout_left := 0.0             # seconds the current break-up still lasts
## Hellem's actor (set by the station): her in-person lines come from her head.
var mara_node: Node3D
var _recorded_needs_radio: bool = false
var _dubbed: bool = false
var silenced: bool = false   # the last night's "Silence": line K dead, not even static
var _voice_left: float = 0.0
var _tuned_time: float = 0.0
var _call_lamp: MeshInstance3D
var _call_beep: float = 0.0
var _carrier_shown: String = ""
var _vu: Array[Gauge] = []
var _dial: Node3D
var _knob: Node3D
var _tuned_station: String = "-"   # what the Simulation was last told the receiver is locked onto
## Hellem's lines that reached the set while it was tuned elsewhere (after first contact): she says
## them again once the receiver is back on 147.30, so tuning costs time, never the night (playtest
## 13/10: on 149.30, "SIGNAL ........", every line still came through clear).
var _missed: Array[String] = []
## Chapter 3: Teo's last call that reached the set tuned elsewhere (or while a montage check ran its
## two minutes in a moment). He is still calling: once the receiver locks onto 151.10 the call comes
## through, so the first words a player hears are his, not the answer's (playtest 15/10).
var _teo_missed_call: String = ""
var _note_cooldown: float = 0.0


func _build() -> void:
	power_load = "radio"
	var model := instance_model(MODEL, Vector3(0, 0, 0.008))   # back kept on the wall
	var mic := MIC.instantiate() as Node3D
	add_child(mic)
	mic.position = Vector3(0.33, 0.735, 0.22)
	mic.rotation_degrees.y = -24.0
	var headset := preload("res://assets/models/props/headset.glb").instantiate() as Node3D
	headset.name = "Headset"
	headset.position = Vector3(-0.06, 0.735, 0.25)   # lying on its side, 10 cm clear of the shift notes (also as they lift) and of the mic
	headset.rotation_degrees.y = 75.0
	headset.scale = Vector3.ONE * 0.9
	add_child(headset)
	# Collision that hugs the model (measured on radio_console.scn): the desk up to its worktop
	# (0.74 m) over the whole footprint, and the panel sloping up behind it to 1.2 m. One box up to
	# the panel's top stood over the worktop and hid the shift notes lying on it from the crosshair.
	add_blocker(Vector3(1.23, 0.74, 0.86), Vector3(0, 0.37, 0.007))
	add_profile_blocker(PackedVector2Array([Vector2(-0.423, 0.7), Vector2(-0.423, 1.195), Vector2(-0.125, 1.195),
			Vector2(-0.085, 1.15), Vector2(-0.05, 1.05), Vector2(-0.025, 0.95), Vector2(0.0, 0.9), Vector2(0.02, 0.85),
			Vector2(0.035, 0.8), Vector2(0.05, 0.74), Vector2(0.05, 0.7)]), 1.23)
	# The panel above the worktop and the cabinet's top (y 0.76..1.45, back to the wall), not the
	# worktop: the shift notes lie on it and must be reachable. Up to 1.45 so the crosshair keeps the
	# radio as the head dips on stopping at the worktop (it crossed the panel's front over 1.36).
	add_interactable("console.radio", Vector3(1.3, 0.69, 0.59), Vector3(0, 1.105, -0.135))
	_left = add_fitted_screen(model, "screen_left", Vector2i(400, 300))
	_right = add_fitted_screen(model, "screen_right", Vector2i(400, 300))
	add_reading_zoom(_left, 18.0)   # the tuning row and the log read ~14 px from the focus view
	add_reading_zoom(_right, 18.0)
	# Lean in close: the two CRTs fill the view.
	var mid := (_left.position + _right.position) * 0.5
	var normal := _left.transform.basis.z
	focus.transform = Transform3D(Basis(), mid + normal * 0.34 + Vector3(0, 0.01, 0)).looking_at(mid, Vector3.UP)
	_build_left()
	_build_right()
	_static = AudioDirector.loop_3d("static", self, "Radio", -18.0)
	_static.position = Vector3(0.3, 1.0, 0.2)
	_voice = AudioDirector.loop_3d("babble", self, "Radio", -80.0)   # (voices over the air: through the set, as the recorded lines)
	_voice.position = _static.position
	_recorded = AudioStreamPlayer.new()
	# Through the set (band-limited, a little overdriven, compressed), on the voices' own volume: on
	# "Radio" (the band's static and babble) a player who turned the static off lost every voice on the
	# air with it (Allan, 19/10: "sem voz nenhuma"; his Radio slider was at 0).
	_recorded.bus = "VoiceRadio"
	_recorded.volume_db = RADIO_VOICE_DB
	add_child(_recorded)
	_in_person = AudioStreamPlayer3D.new()
	_in_person.bus = "Voice"   # (dry: she is beside you, not on the air)
	_in_person.volume_db = PERSON_VOICE_DB
	_in_person.unit_size = 4.0
	# A recording waiting its turn keeps the babble off until the line before it is done.
	line_received.connect(func(key: String, audible: bool) -> void: _dubbed = _dubbed or (audible and VoiceLines.has(key)))
	var lamp_fit := fit_data(source_of(model), "call_lamp")
	var lamp_relief: Array = lamp_fit["relief"]
	var lamp_base := float(lamp_relief[lamp_relief.size() / 2][(lamp_relief[0] as Array).size() / 2])
	_call_lamp = StationBuilder.box(self, Vector3(0.016, 0.016, 0.006), Vector3.ZERO, StationBuilder.emissive(UiTheme.AMBER, 0.0))
	_call_lamp.transform = fit_transform(model, "call_lamp") * Transform3D(Basis(), Vector3(0, 0, lamp_base + 0.003))
	# Live meters (signal, audio, transmitter, supply) and a pointer on the tuning dial.
	# Seated exactly on the printed parts (dev/fit_overlays → data/console_fits.json).
	for part in ["vu_signal", "vu_audio", "vu_tx", "vu_supply"]:
		_vu.append(add_fitted_gauge(model, part, Gauge.Style.VU))
	_knob = joint(model, "tuning_knob")
	_dial = Node3D.new()
	_dial.transform = fit_transform(model, "tuning")
	add_child(_dial)
	var ring := fit_data(source_of(model), "tuning")
	var ring_r := float(ring["size"][0]) * 0.5
	var ring_top := 0.0   # the pointer sweeps the scale ring: ride over its highest point
	var rows: Array = ring["relief"]
	for gy in rows.size():
		var row: Array = rows[gy]
		for gx in row.size():
			var r := Vector2(gx / float(row.size() - 1) - 0.5, gy / float(rows.size() - 1) - 0.5).length()
			if r > 0.33 and r < 0.47:
				ring_top = maxf(ring_top, float(row[gx]))
	ring_top += float(ring["clearance"]) + 0.0006
	var pointer := StationBuilder.box(_dial, Vector3(0.003, ring_r * 0.22, 0.0012), Vector3(0, ring_r * 0.8, ring_top), StationBuilder.emissive(UiTheme.ALERT, 0.6))
	pointer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Sim.line.connect(_on_line)


func _surface_front(model: Node3D, x: float, y: float) -> float:
	return _surface_z(_local_vertices(model), x, y, 0.02) + 0.006


func _build_left() -> void:
	var root := UiTheme.screen_root(_left.viewport)
	var box := VBoxContainer.new()
	box.position = Vector2(14, 8)
	box.size = Vector2(372, 284)
	box.add_theme_constant_override("separation", 2)
	root.add_child(box)
	_head = UiTheme.label(tr("radio.title"), 22, UiTheme.PHOSPHOR_DIM)
	box.add_child(_head)
	_freq_label = UiTheme.label("", 46)
	box.add_child(_freq_label)
	_meter = UiTheme.label("", 22)
	box.add_child(_meter)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(372, 150)
	_log.add_theme_font_size_override("normal_font_size", 20)
	box.add_child(_log)
	var tune := HBoxContainer.new()
	tune.alignment = BoxContainer.ALIGNMENT_CENTER
	tune.add_child(UiTheme.label(tr("radio.tune_label") + "  ", 18, UiTheme.PHOSPHOR_DIM))
	for spec in [["<<", -0.5], ["<", -0.05], [">", 0.05], [">>", 0.5]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", 22)
		var step: float = spec[1]
		b.pressed.connect(func() -> void: tune_by(step))
		tune.add_child(b)
	# One click to the next station the operator knows (playtest 03: 144.10 to Teo's 151.10 was 14
	# clicks on ">>" every night). The button names where it goes, so it explains itself.
	_memory = Button.new()
	_memory.add_theme_font_size_override("font_size", 22)
	_memory.pressed.connect(tune_next_known)
	tune.add_child(_memory)
	box.add_child(tune)


func _build_right() -> void:
	var root := UiTheme.screen_root(_right.viewport)
	_menu = root
	_title = UiTheme.label(tr("radio.reply"), 22, UiTheme.PHOSPHOR_DIM)
	_title.position = Vector2(14, 6)
	root.add_child(_title)
	_legend_line = RichTextLabel.new()
	_legend_line.bbcode_enabled = true
	_legend_line.scroll_active = false
	_legend_line.autowrap_mode = TextServer.AUTOWRAP_OFF
	_legend_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_line.add_theme_font_size_override("normal_font_size", 22)   # as legible as the title it replaces
	_legend_line.add_theme_color_override("default_color", UiTheme.PHOSPHOR)
	_legend_line.position = Vector2(14, 8)
	_legend_line.size = Vector2(372, 24)
	_legend_line.visible = false
	root.add_child(_legend_line)
	var footer_y := float(_right.viewport.size.y) - 6.0 - ROW_H
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(10, 34)
	_scroll.size = Vector2(380, footer_y - 6.0 - 34.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(ROW_W, 0)
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	var rule := ColorRect.new()   # the list ends here; below it, time
	rule.color = Color(UiTheme.PHOSPHOR_DIM, 0.6)
	rule.position = Vector2(10, footer_y - 4.0)
	rule.size = Vector2(ROW_W, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rule)
	# Waiting is apart from the choices and always in the same place (playtest 13/10: when a choice
	# left the list, the clicks meant for PROPOR landed on AGUARDAR and ran time at 12×).
	_wait = _make_button(tr("radio.wait"), Callable())
	_wait.toggle_mode = true
	_wait.toggled.connect(func(on: bool) -> void: Sim.fast_forward = on)
	var theme := UiTheme.screen_theme()   # on and pointed at: lit like any row under the pointer
	_wait.add_theme_stylebox_override("hover_pressed", theme.get_stylebox("hover", "Button"))
	_wait.add_theme_color_override("font_hover_pressed_color", Color.BLACK)
	root.add_child(_wait)   # in the tree first: its height then comes from the screen's font
	_wait.position = Vector2(10, footer_y)
	_wait.size = Vector2(ROW_W, ROW_H)


# ---------------------------------------------------------------- tuning

func tune_by(step: float) -> void:
	_sweep_to = -1.0   # a hand on the arrows takes over from the memory button
	frequency = clampf(snappedf(frequency + step, 0.05), BAND_MIN, BAND_MAX)
	_tuned_time = 0.0
	Sim.pacer.beat()   # turning the dial is acting: the clocks stop running fast
	reach("right", _knob, 0.9)
	AudioDirector.play_sfx("button", -14.0)


## The stations the operator knows, low to high: the two written on the card by the radio, and
## Teo's once he has been heard, or the night has told where he calls.
func known_frequencies() -> Array[float]:
	var out: Array[float] = [MARA_FREQ, DC_FREQ]
	var world := Sim.sim.world
	var teo_known := world.is_flag("teo.known") or world.is_flag("teo.calling") or world.is_flag("teo.contacted")
	for air in ["teo.t1", "teo.t2", "teo.t3"]:
		teo_known = teo_known or world.is_flag("heard.%s" % air)
	if teo_known:
		out.append(TEO_FREQ)
	out.sort()
	return out


## Where the memory button goes from here: whoever is calling now, if not tuned in already; else
## the next known station up the band, round to the first. Pressed again where it last went, it
## steps on along the list (inspection 15/10: with Teo calling it went 151.10 ↔ 152.40 for ever).
func next_known() -> float:
	var world := Sim.sim.world
	var known := known_frequencies()
	var air := str(world.flag("radio.on_air")) if world.flag("radio.on_air") != null else ""
	if _memory_last > 0.0 and tuned_to(_memory_last):
		pass
	elif known.has(TEO_FREQ) and (world.is_flag("teo.calling") or air.begins_with("teo")) and not tuned_to(TEO_FREQ):
		return TEO_FREQ
	elif (world.is_flag("mara.calling") or not _missed.is_empty()) and not tuned_to(MARA_FREQ):
		return MARA_FREQ
	for f in known:
		if f > frequency + LOCK_WIDTH:
			return f
	return known[0]


## The hand goes to the knob first; the dial (the number, the signal) sweeps there once it holds it
## (inspection 15/10: the number jumped 7 MHz before the hand had moved).
func tune_next_known() -> void:
	if _memory_shield > 0.0:
		return
	_sweep_to = next_known()
	_memory_last = _sweep_to
	_sweep_wait = HAND_LEAD
	reach("right", _knob, HAND_LEAD + 0.3 + absf(_sweep_to - frequency) / SWEEP_MHZ_S)
	AudioDirector.play_sfx("button", -14.0)


func _sweep(delta: float) -> void:
	if _sweep_to < 0.0:
		return
	_sweep_wait -= delta
	if _sweep_wait > 0.0 or (has_method("part_free") and not bool(call("part_free", "right", _knob))):
		return   # the hand is still on its way to the knob
	frequency = move_toward(frequency, _sweep_to, SWEEP_MHZ_S * delta)
	_tuned_time = 0.0
	if absf(frequency - _sweep_to) < 0.001:
		frequency = snappedf(_sweep_to, 0.05)
		_sweep_to = -1.0


func tuned_to(f: float) -> bool:
	return absf(frequency - f) < LOCK_WIDTH


## Hellem is heard only on her frequency. Off it, after first contact, her lines come through in
## fragments (near it) or not at all, the log says so and where to tune, and she repeats them once the
## receiver is back on 147.30 (REPEAT_AFTER): tuning matters, and nothing she says is lost for good.
func hears_mara() -> bool:
	return tuned_to(MARA_FREQ)


## Reaching Hellem needs her frequency too: a reply sent elsewhere goes nowhere, and the log says why.
## Returns true when she can hear the operator.
func _reach_mara() -> bool:
	if tuned_to(MARA_FREQ) or not Sim.sim.world.is_flag("mara.contacted") or Sim.sim.world.is_flag("mara.in_station"):
		return true
	_append("[color=#ffb347]%s[/color]" % (tr("radio.not_heard") % [_freq_text(frequency), _freq_text(MARA_FREQ)]))
	AudioDirector.play_sfx("blip", -16.0, 0.6)
	_menu_state = "root"
	return false


## A frequency as the screens write it, in the player's language ("147.30" / "147,30").
static func _freq_text(f: float) -> String:
	return TranslationServer.translate("radio.freq_fmt") % ("%.2f" % f).replace(".", TranslationServer.translate("radio.decimal"))


## What is left of a line heard off frequency: whole words kept with probability `clarity`, the rest
## "…" (runs of lost words fold into one). Deterministic for a given seed, so a repeat reads the same.
static func garble(text: String, clarity: float, seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array[String] = []
	for word in text.split(" ", false):
		if rng.randf() < clarity:
			out.append(word)
		elif out.is_empty() or out[out.size() - 1] != "…":
			out.append("…")
	return " ".join(out)


func focus_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed:
		var step := 0.5 if event.shift_pressed else 0.05
		if event.is_action("move_left") or event.is_action("ui_left"):
			tune_by(-step)
			return true
		if event.is_action("move_right") or event.is_action("ui_right"):
			tune_by(step)
			return true
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_LEFT:
			tune_by(-0.05)
			return true
		if event.button_index == JOY_BUTTON_DPAD_RIGHT:
			tune_by(0.05)
			return true
	if event.is_action_pressed("wait_time"):
		Sim.fast_forward = true
		return true
	if event.is_action_released("wait_time"):
		Sim.fast_forward = false
		return true
	return false


func on_focus_exited() -> void:
	Sim.fast_forward = false
	super.on_focus_exited()


# ---------------------------------------------------------------- frame

func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var on := sim.can_talk()
	_sweep(delta)
	_freq_label.text = "%06.2f MHz" % frequency
	_memory_shield = maxf(0.0, _memory_shield - delta)
	if _sweep_to < 0.0:   # (while the dial sweeps, the button keeps saying where it is going)
		var to := ("%.2f" % next_known()).replace(".", tr("radio.decimal"))
		var fmt := tr("radio.memory")
		var text := fmt % to if fmt.contains("%s") else to   # (a stale translation has no %s)
		if text != _memory.text:
			if _memory.text != "":
				_memory_shield = CLICK_SHIELD
			_memory.text = text
	var to_eco := int(ceil(sim.seconds_to_eco() / 60.0))
	var eco := (tr("radio.eco_in") % to_eco) if to_eco > 0 else tr("radio.eco_now")
	# While the clock runs fast ([T], or by itself through dead time) the ▶▶ takes the Eco countdown's
	# place beside the clock: both did not fit inside the tube's curve (finishing inspector 15/10).
	if Sim.fast_forward or Sim.hurrying():
		_head.text = "%s · %s ▶▶" % [tr("radio.title"), MissionClock.format(sim.clock.time_s)]
	else:
		_head.text = "%s · %s · %s" % [tr("radio.title"), MissionClock.format(sim.clock.time_s), eco]
	var strength := _strength()
	var bars := int(round(strength * 8.0))
	_meter.text = tr("radio.signal") + " " + "|".repeat(bars) + ".".repeat(8 - bars)
	_tuned_time += delta
	if tuned_to(DC_FREQ) and on:
		if _tuned_time > 2.5 and not sim.signals.is_discovered("S01") and sim.signals.is_defined("S01"):
			Sim.intent({"type": "signal.observe", "id": "S01"})
			_append("[color=#ffb347]%s[/color] %s" % [tr("radio.dc"), tr("m01.bulletin")])
	_listen_teo(sim, on)
	if _teo_missed_call != "" and tuned_to(TEO_FREQ) and on and _tuned_time > REPEAT_AFTER:
		_repeat_teo_call(sim)
	_note_cooldown = maxf(0.0, _note_cooldown - delta)
	if not _missed.is_empty() and tuned_to(MARA_FREQ) and on and _tuned_time > REPEAT_AFTER:
		_repeat_missed()
	var station := "teo" if tuned_to(TEO_FREQ) else ""
	if station != _tuned_station:   # chapter 3: Teo's lines reach the Simulation's "heard" only here
		_tuned_station = station
		Sim.intent({"type": "radio.tune", "station": station})
	# Audio: static fades as a station comes in; Mara's "voice" while a line is up.
	_voice_left = maxf(0.0, _voice_left - delta)
	if not sim.power.is_powered("radio"):
		_static.volume_db = -80.0
		_voice.volume_db = -80.0
		if _recorded.playing and _recorded_needs_radio:   # the set went dead mid-sentence
			_recorded.stop()
	else:
		_static.volume_db = -80.0 if silenced else lerpf(-12.0, -26.0, strength) + (6.0 if sim.eco_active else 0.0)
		_voice.volume_db = -8.0 if _voice_left > 0.0 and not _dubbed and not _voice_playing() else -80.0
	_break_up(delta)
	# Call lamp blinks while Mara is calling and nobody answered.
	var calling := ((sim.world.is_flag("mara.calling") and not sim.world.is_flag("mara.contacted"))
		or (sim.world.is_flag("teo.calling") and not sim.world.is_flag("teo.contacted"))) and on
	var lamp := _call_lamp.material_override as StandardMaterial3D
	lamp.emission_energy_multiplier = 3.0 if calling and fmod(Time.get_ticks_msec() / 500.0, 2.0) < 1.0 else 0.0
	if calling:
		_call_beep -= delta
		if _call_beep <= 0.0:
			_call_beep = 3.0
			AudioDirector.play_at("beep", global_position + Vector3(0, 1.0, 0), self, -6.0)
	_rebuild_menu_if_needed(delta)
	_animate_meters(sim, strength, delta)


## The VU meters live with the receiver: signal strength, audio (voice or static), transmitter and
## supply; the tuning pointer turns with the frequency. All drop when the radio loses power.
func _animate_meters(sim: Simulation, strength: float, delta: float) -> void:
	var powered := sim.power.is_powered("radio")
	var audio := 0.0
	if powered:
		audio = randf_range(0.45, 0.85) if _voice_left > 0.0 or _voice_playing() else 0.12 + (1.0 - strength) * 0.12
	var values := [strength if powered else 0.0, audio, 0.62 if powered else 0.0,
		float(sim.power.demand()) / float(sim.power.capacity) if powered else 0.0]
	for i in _vu.size():
		_vu[i].lit = powered
		_vu[i].value = values[i]
		_vu[i].jitter = 0.04 if powered and i < 2 else 0.0
	var target := deg_to_rad(150.0 - 300.0 * (frequency - BAND_MIN) / (BAND_MAX - BAND_MIN))
	_dial.rotation.z = lerp_angle(_dial.rotation.z, target, minf(1.0, 12.0 * delta))
	# The knob itself: three full turns across the band, clockwise as the frequency rises.
	drive_joint(_knob, -1080.0 * (frequency - BAND_MIN) / (BAND_MAX - BAND_MIN), delta, 14.0)


## Teo is only heard by someone tuned to 151.10 while he is on the air; a carrier shows up on the
## log for anyone tuned elsewhere, so the player knows there is something to find.
func _listen_teo(sim: Simulation, on: bool) -> void:
	var air := str(sim.world.flag("radio.on_air")) if sim.world.flag("radio.on_air") != null else ""
	if not air.begins_with("teo") or not on:
		_carrier_shown = ""
		return
	if tuned_to(TEO_FREQ):
		if _tuned_time > 1.5 and not sim.world.is_flag("heard.%s" % air):
			Sim.intent({"type": "radio.listen", "station": "teo"})
			_append("[color=#9fd3ff]TEO:[/color] %s" % tr("m02.%s" % air))
			line_received.emit("m02.%s" % air, true)
			_voice_left = clampf(tr("m02.%s" % air).length() / 15.0, 2.0, 9.0)
	elif _carrier_shown != air:
		_carrier_shown = air
		_append("[color=#2f6b40]%s[/color]" % tr("radio.carrier"))


func _strength() -> float:
	var best := 0.0
	for f in [MARA_FREQ, DC_FREQ, TEO_FREQ]:
		best = maxf(best, clampf(1.0 - absf(frequency - f) / 0.6, 0.0, 1.0))
	if Sim.sim.eco_active:
		return 0.0
	return best


func _on_line(key: String, heard: bool) -> void:
	if key.begins_with("m02.teo"):
		return   # Teo goes through the tuner (_listen_teo), never straight to the log
	if key.contains(".ensaio."):   # chapter 5: your own voice, on every speaker, radio on or off
		_append("[color=#ff7a66]%s:[/color] %s" % [StoryText.fill("{operator}").to_upper(), StoryText.line(key)])
		line_received.emit(key, true)
		_voice_left = clampf(tr(key).length() / 15.0, 1.5, 9.0)
		return
	if key.contains(".unknown."):   # the hidden ending: a stranger on 147.30, and no one to answer
		_append("[color=#9a9a9a]%s:[/color] %s" % [tr("speaker.unknown"), StoryText.line(key)])
		line_received.emit(key, true)
		_voice_left = clampf(tr(key).length() / 15.0, 1.5, 8.0)
		return
	if key.contains(".fake."):   # chapter 5: Hellem's voice on 147.30 that is not Hellem
		_append("[color=#73ff9e]%s:[/color] %s" % [tr("speaker.fake"), StoryText.line(key)])
		line_received.emit(key, true)
		return
	if key.contains(".teo.") or key.contains(".hellem_radio."):   # chapter 3+: Teo's band, 151.10 only
		var calling := key.contains(".teo.") and _teo_calling(Sim.sim)
		if heard:
			var who := tr("speaker.teo") if key.contains(".teo.") else tr("speaker.hellem")
			_append("[color=#9fd3ff]%s:[/color] %s" % [who, StoryText.line(key)])
			line_received.emit(key, true)
			_voice_left = clampf(tr(key).length() / 15.0, 1.5, 8.0)
			if calling:
				_teo_missed_call = ""
		else:
			if Sim.sim.power.is_powered("radio"):
				_append("[color=#2f6b40]%s[/color]" % tr("radio.carrier"))
			if calling:
				_teo_missed_call = key
		return
	if Sim.sim.world.is_flag("mara.in_station"):   # the intercom: no tuning, works in a blackout
		if not _mara_near():   # (beside the player she just speaks: nothing comes over the set)
			_append("[color=#73ff9e]%s (%s):[/color] %s" % [tr("speaker.hellem"), tr("sub.intercom"), StoryText.line(key)])
		line_received.emit(key, true)
		return
	if heard and not hears_mara() and Sim.sim.world.is_flag("mara.contacted"):
		_heard_off_tune(key)
		return
	if not heard or not hears_mara():
		_append("[color=#2f6b40]%s[/color]" % tr("radio.lost"))
		lost_reason = ""
		line_received.emit(key, false)
		return
	_append("[color=#73ff9e]%s:[/color] %s" % [tr("speaker.hellem"), StoryText.line(key)])
	line_received.emit(key, true)
	_voice_left = clampf(tr(key).length() / 15.0, 1.5, 7.0)


## A Hellem line that reached a set tuned elsewhere: fragments in the log near her frequency, only
## her call sign far from it, and the frequency to go back to; kept for her to repeat.
func _heard_off_tune(key: String) -> void:
	var clarity := clampf(1.0 - absf(frequency - MARA_FREQ) / NEAR_WIDTH, 0.0, 1.0) * 0.6
	var where := _freq_text(MARA_FREQ)
	if clarity > 0.05:
		_append("[color=#2f6b40]%s:[/color] [color=#2f6b40]%s[/color]" % [tr("radio.hellem_weak"),
			garble(StoryText.line(key), clarity, hash(key))])
	_append("[color=#ffb347]%s[/color]" % (tr("radio.off_tune") % where))
	lost_reason = tr("radio.off_tune") % where
	line_received.emit(key, false)
	_missed.append(key)
	while _missed.size() > MISSED_KEEP:
		_missed.pop_front()
	if _note_cooldown <= 0.0:
		_note_cooldown = OFF_TUNE_NOTE_GAP
		off_tune.emit(tr("radio.off_tune_note") % where)


## The order the argument menus list the evidence in: what the player worked out (a montage, an
## analysis) first, then the rest newest first, ties in the order the mission defines them. In the
## order of definition, chapter 3's T1 came last, under A3 and R1–R5, below the fold (playtest 15/10).
const CONCLUSION_SOURCES := ["montage", "analysis"]
static func argument_order(sim: Simulation) -> Array[String]:
	var ids := sim.signals.discovered_ids()
	var rank := {}
	for i in ids.size():
		rank[ids[i]] = i
	var concluded := func(id: String) -> bool:
		return CONCLUSION_SOURCES.has(str(sim.signals.definition(id).get("source", "")))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ca: bool = concluded.call(a)
		var cb: bool = concluded.call(b)
		if ca != cb:
			return ca
		if not ca:
			var ta := sim.signals.discovered_at(a)
			var tb := sim.signals.discovered_at(b)
			if ta != tb:
				return ta > tb
		return int(rank[a]) < int(rank[b]))
	return ids


## The subtitles stay clear of both screens: a four-line line touched the buttons under them.
func hud_keep_clear() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for screen in [_left, _right]:
		out.append(screen_rect_on_hud(screen, Rect2(Vector2.ZERO, Vector2(screen.resolution))))
	return out


func _teo_calling(sim: Simulation) -> bool:
	return sim.world.is_flag("teo.calling") and not sim.world.is_flag("teo.contacted")


## Locked onto 151.10 while Teo is still calling: his call, which the set missed, comes through.
func _repeat_teo_call(sim: Simulation) -> void:
	var key := _teo_missed_call
	_teo_missed_call = ""
	if not _teo_calling(sim):
		return
	_append("[color=#2f6b40]%s[/color]" % tr("radio.teo_repeats"))   # marked like Hellem's repeats
	_append("[color=#9fd3ff]%s:[/color] %s" % [tr("speaker.teo"), StoryText.line(key)])
	line_received.emit(key, true)
	_voice_left = clampf(tr(key).length() / 15.0, 1.5, 8.0)


## Back on 147.30: she says again what the set missed, marked as a repeat in the log.
func _repeat_missed() -> void:
	var keys := _missed.duplicate()
	_missed.clear()
	_append("[color=#2f6b40]%s[/color]" % tr("radio.repeats"))
	for k in keys:
		_append("[color=#73ff9e]%s:[/color] %s" % [tr("speaker.hellem"), StoryText.line(str(k))])
		line_received.emit(str(k), true)
		_voice_left = clampf(tr(str(k)).length() / 15.0, 1.5, 7.0)


## Whether Hellem is beside the player (HellemTalk.near, set by the station).
var mara_near: Callable


func _mara_near() -> bool:
	return mara_near.is_valid() and bool(mara_near.call())


## The recorded voice of a line, as its subtitle comes up (Subtitles.line_started). Your own voice
## (chapter 5) and the intercom do not need the set; everything else is cut by a dead radio.
func play_recorded(key: String, heard: bool) -> void:
	if not heard:
		return
	var s := VoiceLines.stream(key)
	if s == null:   # not recorded yet: the babble, now that its subtitle is up
		_dubbed = false
		if Sim.sim.world.is_flag("mara.in_station") and _mara_near():
			return   # (she is beside the player: no babble from the set)
		_voice_left = maxf(_voice_left, clampf(tr(key).length() / 15.0, 1.5, 8.0))
		return
	_recorded_needs_radio = not key.contains(".ensaio.") and not Sim.sim.world.is_flag("mara.in_station")
	if _recorded_needs_radio and not Sim.sim.power.is_powered("radio"):
		return
	# Beside the player she just speaks, from where she stands (Allan, 15/10: plain voice, louder);
	# otherwise it comes through the set, band-limited, breaking up now and then.
	if key.contains(".mara.") and Sim.sim.world.is_flag("mara.in_station") and _mara_near() and mara_node:
		if _in_person.get_parent() != mara_node:
			if _in_person.get_parent():
				_in_person.get_parent().remove_child(_in_person)
			mara_node.add_child(_in_person)
			_in_person.position = Vector3(0, 1.55, 0)
		_in_person.stream = s
		_in_person.play()
		return
	_recorded.stream = s
	_recorded.volume_db = RADIO_VOICE_DB
	_dropout = randf_range(1.2, 3.0)
	_recorded.play()


func _voice_playing() -> bool:
	return _recorded.playing or _in_person.playing


## A voice over the radio drops out for a moment now and then (a fading carrier), the static
## swelling in the gap.
func _break_up(delta: float) -> void:
	if not _recorded.playing:
		return
	if _dropout_left > 0.0:
		_dropout_left -= delta
		if _dropout_left <= 0.0:
			_recorded.volume_db = RADIO_VOICE_DB
		return
	_dropout -= delta
	if _dropout <= 0.0:
		_dropout = randf_range(1.5, 4.0)
		_dropout_left = randf_range(0.06, 0.16)
		_recorded.volume_db = RADIO_VOICE_DB - randf_range(14.0, 30.0)


func _append(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > 30:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


## Save/load: the tuning and the log are part of what the player remembers.
func get_state() -> Dictionary:
	return {"frequency": frequency, "log": _log_lines.duplicate(), "missed": _missed.duplicate()}


func set_state(state: Dictionary) -> void:
	frequency = float(state.get("frequency", frequency))
	_log_lines.assign(state.get("log", []))
	_missed.assign(state.get("missed", []))
	_log.text = "\n".join(_log_lines)


# ---------------------------------------------------------------- reply menu

var _menu_signature: String = ""


func _rebuild_menu_if_needed(delta: float = 0.0) -> void:
	var sim := Sim.sim
	_wait.set_pressed_no_signal(Sim.fast_forward)   # the menu changes often; the footer stays truthful
	_shield_left = maxf(0.0, _shield_left - delta)
	_blank_left = maxf(0.0, _blank_left - delta)
	_blank_frames = maxi(0, _blank_frames - 1)
	_list.modulate.a = 0.0 if _blank_left > 0.0 or _blank_frames > 0 else 1.0
	var menu := "%s|%s" % [_menu_state, _menu_route]
	var sig := "%s|%s|%s|%s|%s%s|%s|%s|%d" % [menu, sim.world.is_flag("mara.doubts_deck"), sim.world.is_flag("mara.calling"),
		sim.world.is_flag("mara.contacted"), sim.mara.state, sim.mara.is_at_start(), sim.world.is_flag("mara.knows_overpass"),
		tuned_to(MARA_FREQ), sim.signals.discovered_ids().size()]
	sig += "|%s|%s|%s|%s|%s" % [sim.task.get("id", ""), _task_seconds_left(), sim.mara_condition(),
		sim.power.feeder_on.get("B", true) and sim.power.breaker_ok, sim.mara.route_id]
	sig += "|%s|%s|%s|%s|%s|%s|%s" % [sim.world.is_flag("teo.calling"), sim.world.is_flag("teo.contacted"), tuned_to(TEO_FREQ),
		sim.group.state, sim.group.route_id, sim.world.flag("group.plan"), sim.world.is_flag("group.hold")]
	sig += "|%s|%s|%s|%s|%s|%s" % [sim.open_claims(), sim.world.flag("ensaio.hold"), sim.world.is_flag("broadcast.on"),
		sim.act_available("broadcast"), sim.act_available("send_d1"), sim.eco_active]
	sig += "|%s|%s|%s|%s" % [sim.night_settled(), Sim.wait_for_eco, _marks_signature(), sim.overpass_known()]
	if sig == _menu_signature:
		return
	if menu == _shown_menu and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return   # a click is on its way down: the row under it stays put until it lands
	_menu_signature = sig
	var opened := menu != _shown_menu
	if opened:   # an argument menu lists what was in hand when it opened; a new find never pushes rows down
		_menu_ids.assign(argument_order(sim))
	_marks_seen.clear()
	_rows = VBoxContainer.new()
	match _menu_state:
		"root":
			_root_menu()
		"route":
			for r in ROUTES:
				var route: String = r
				_button(tr("route.%s" % route), func() -> void: _menu_route = route; _menu_state = "evidence")
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"contest":
			_add(_wrapped(tr("radio.contest_q")))
			for id in _menu_ids:
				var sid: String = id
				_argument_row(_signal_text(sid), "contest", sid, func() -> void: _contest(sid))
			_argument_row(tr("radio.trust_me"), "contest", "trust", func() -> void: _contest("trust"))
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"evidence":
			_add(_wrapped(tr("radio.argument") % tr("route.%s" % _menu_route)))
			for id in _menu_ids:
				var sid: String = id
				_argument_row(_signal_text(sid), _menu_route, sid, func() -> void: _propose(sid))
			_argument_row(tr("radio.trust_me"), _menu_route, "trust", func() -> void: _propose("trust"))
			_argument_row(tr("radio.no_argument"), _menu_route, "none", func() -> void: _propose(""))
			_button(tr("ui.back"), func() -> void: _menu_state = "route")
		"tasks":
			_add(_wrapped(_mara_status()))
			for id in _available_tasks():
				var task_id: String = id
				var b := _button(tr("task.%s" % task_id), func() -> void:
					Sim.intent({"type": "mara.task", "task": task_id})
					_menu_state = "root")
				b.disabled = not sim.task.is_empty() or sim.mara_condition() == "asleep"
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"ensaio":
			_add(_wrapped(tr("radio.ensaio_q")))
			for c in sim.open_claims():
				var claim: String = c
				_button(_signal_text(claim), func() -> void:
					_menu_route = claim
					_menu_state = "ensaio_evidence")
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"ensaio_evidence":
			_add(_wrapped(tr("radio.ensaio_evidence") % tr("sig.%s.short" % _menu_route)))
			for id in _menu_ids:
				var sid: String = id
				if sid.begins_with("E") or sim.world.is_flag("burned.%s" % sid):
					continue   # its own claims, and what it has already rewritten
				var tried := sim.world.is_flag("dodged.%s.%s" % [_menu_route, sid])
				var b := _button(_signal_text(sid), func() -> void:
					Sim.intent({"type": "debate.counter", "claim": _menu_route, "evidence": sid})
					AudioDirector.play_sfx("blip", -10.0)
					_menu_state = "root")
				_set_mark(b, MARK_TRIED if tried else "")
				b.disabled = tried
				if tried:
					_marks_seen[MARK_TRIED] = true
			_button(tr("ui.back"), func() -> void: _menu_state = "ensaio")
		"teo_plan":
			_add(_wrapped(tr("radio.teo_plan_q")))
			for p in TEO_PLANS:
				var plan: String = p
				_button(tr("plan.%s" % plan), func() -> void:
					if plan == "aurora":   # their own plan: no argument needed
						_teo({"type": "group.propose", "plan": plan})
					else:
						_menu_route = plan
						_menu_state = "teo_evidence")
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"teo_evidence":
			_add(_wrapped(tr("radio.teo_argument") % tr("plan.%s" % _menu_route)))
			for id in _menu_ids:
				var sid: String = id
				_button(_signal_text(sid), func() -> void:
					_teo({"type": "group.propose", "plan": _menu_route, "evidence": sid}))
			_button(tr("radio.trust_me"), func() -> void: _teo({"type": "group.propose", "plan": _menu_route, "evidence": "trust"}))
			_button(tr("radio.no_argument"), func() -> void: _teo({"type": "group.propose", "plan": _menu_route, "evidence": ""}))
			_button(tr("ui.back"), func() -> void: _menu_state = "teo_plan")
	_settle_rows(opened)
	_shown_menu = menu
	_show_legend()


## Puts the rows just built on screen. Within the same menu, the rows that are still the same kind
## as before are updated where they are (the row under the pointer keeps its hover and its click, the
## list its scroll) and only the tail that changed is replaced; a menu just opened replaces them all
## and starts at its top. Whenever a row the pointer may be over is replaced, or a button there
## changes what it says, its rows take no click for CLICK_SHIELD seconds (the pointer still hovers
## and the wheel still scrolls): the second click of a double click meant for the old row lands
## nowhere (inspection 14/10: it told Hellem about the overpass). Replaced rows also start dark for
## SWAP_BLANK, or the screen's temporal smoothing shows the old menu through the new one.
func _settle_rows(opened: bool) -> void:
	var old := _list.get_children()
	var fresh := _rows.get_children()
	var keep := 0
	if not opened:
		while keep < mini(old.size(), fresh.size()) and _same_kind(old[keep] as Control, fresh[keep] as Control):
			keep += 1
	var replaced := opened or keep < old.size()
	var changed := replaced
	for i in keep:
		changed = _copy_row(fresh[i] as Control, old[i] as Control) or changed
	for i in range(keep, old.size()):
		_list.remove_child(old[i])   # out at once: the list never holds two menus for a frame
		old[i].queue_free()
	for i in range(keep, fresh.size()):
		_rows.remove_child(fresh[i])
		_list.add_child(fresh[i])
	_rows.free()
	_rows = null
	if opened:
		_scroll.scroll_vertical = 0
	if changed and _shown_menu != "":
		_shield_left = CLICK_SHIELD
	if replaced and _shown_menu != "":
		_blank_left = SWAP_BLANK
		_blank_frames = SWAP_BLANK_FRAMES
		_list.modulate.a = 0.0
	# Lay the list out now: the ScrollContainer sizes its bar from the list size it measured last
	# (in its minimum size, recomputed only later in the frame), so the old menu's bar stayed a frame.
	_list.update_minimum_size()
	_scroll.update_minimum_size()
	_scroll.get_combined_minimum_size()
	_scroll.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _same_kind(a: Control, b: Control) -> bool:
	return a.get_class() == b.get_class() and a.has_node("Mark") == b.has_node("Mark") \
		and a.custom_minimum_size.y == b.custom_minimum_size.y


## Copies what a freshly built row says and does onto the one on screen; true when a button now says
## something else.
func _copy_row(src: Control, dst: Control) -> bool:
	dst.modulate = src.modulate
	if src is Label:
		(dst as Label).text = (src as Label).text
		return false
	var s := src as Button
	var d := dst as Button
	var changed := d.text != s.text
	d.text = s.text
	d.autowrap_mode = s.autowrap_mode
	d.disabled = s.disabled
	d.toggle_mode = s.toggle_mode
	d.set_pressed_no_signal(s.button_pressed)
	d.add_theme_font_size_override("font_size", s.get_theme_font_size("font_size"))
	for key in ["font_color", "font_disabled_color"]:
		if s.has_theme_color_override(key):
			d.add_theme_color_override(key, s.get_theme_color(key))
		else:
			d.remove_theme_color_override(key)
	d.set_meta("action", s.get_meta("action"))
	if s.has_node("Mark"):
		_set_mark(d, (s.get_node("Mark") as Label).text)
	return changed


## Chapter 3: Teo's call and his group's plan, on 151.10. Once he is on the air his rows stay put
## all night, greyed out when they do not apply (tuned elsewhere, the group under way, a signal
## already given), and the status above them keeps its two lines whatever it says.
func _teo_menu() -> void:
	var sim := Sim.sim
	if sim.world.is_flag("teo.calling") and not sim.world.is_flag("teo.contacted"):
		var answer := _button(StoryText.fill(tr("radio.teo_answer")), func() -> void: _teo({"type": "group.answer"}))
		answer.disabled = not tuned_to(TEO_FREQ)
		_add(_status(tr("radio.teo_tune") if answer.disabled else ""))
		return
	if not sim.world.is_flag("teo.contacted"):
		return
	var tuned := tuned_to(TEO_FREQ)
	_add(_status(tr("radio.teo_status") % _group_status() if tuned else tr("radio.teo_tune")))
	var g := sim.group
	var plan := str(sim.world.flag("group.plan")) if sim.world.flag("group.plan") != null else "aurora"
	var deciding := tuned and g.has_routes() and g.is_at_start() and not sim.eco_active
	var held := sim.world.is_flag("group.hold")
	var change := _button(tr("radio.teo_plan"), func() -> void: _menu_state = "teo_plan")
	change.disabled = not deciding
	var hold := _button(tr("radio.teo_hold"), func() -> void: _teo({"type": "group.propose", "plan": "esperar"}))
	hold.disabled = not deciding or plan == "ficar" or held or g.state != MaraAgent.IDLE
	_set_mark(hold, MARK_OK if held and plan != "ficar" else "")
	var go := _button(tr("radio.teo_go"), func() -> void: _teo({"type": "group.propose", "plan": "agora"}))
	go.disabled = not deciding or plan == "ficar"
	var ask := _button(tr("radio.teo_ask"), func() -> void: _teo({"type": "group.ask"}))
	ask.disabled = not tuned or not sim.can_talk()   # in the Eco nothing gets through (it only blipped)


## Chapter 5: the ENSAIO's hold, its open claims and the broadcast over the Eco, each in a place of
## its own (the frozen D1 frame, when everything was kept, goes at the end of the list: _root_menu).
func _ensaio_menu() -> void:
	var sim := Sim.sim
	var hold := int(sim.world.flag("ensaio.hold"))   # (and whether line K's cuts would hold against it: R3b)
	_add(_status(tr("radio.hold") % hold, 1))
	_add(_wrapped(tr("radio.hold_strong" if hold > 3 else "radio.hold_weak")))   # (its own wrapped line: on one it ran off the screen; R5)
	var answer := _button(tr("radio.ensaio"), func() -> void: _menu_state = "ensaio")
	answer.disabled = sim.open_claims().is_empty() or sim.eco_active
	if sim.world.is_flag("broadcast.on"):
		_button(tr("radio.broadcast_stop"), func() -> void: Sim.intent({"type": "act", "id": "broadcast_stop"}))
		_add(_status(tr("radio.broadcast_on"), 1))
	else:
		var go := _button(tr("radio.broadcast"), func() -> void:
			Sim.intent({"type": "act", "id": "broadcast"})
			AudioDirector.play_sfx("relay", -4.0, 0.8))
		go.disabled = not sim.act_available("broadcast")
		_add(_status(tr("radio.broadcast_need") if go.disabled else "", 1))


func _group_status() -> String:
	var sim := Sim.sim
	var g := sim.group
	var plan := str(sim.world.flag("group.plan")) if sim.world.flag("group.plan") != null else "aurora"
	if g.state == MaraAgent.EN_ROUTE:
		return tr("radio.teo_moving") % tr("plan.%s" % g.route_id)
	if g.state == MaraAgent.ARRIVED:
		return tr("plan.%s" % g.route_id) + " — OK"
	if sim.world.is_flag("group.hold") and plan != "ficar":
		return tr("radio.teo_holding")
	return tr("radio.teo_idle") % tr("plan.%s" % plan)


func _teo(intent: Dictionary) -> void:
	Sim.intent(intent)
	AudioDirector.play_sfx("blip", -10.0)
	_menu_state = "root"


func _root_menu() -> void:
	var sim := Sim.sim
	var contacted := sim.world.is_flag("mara.contacted")
	if sim.world.is_flag("mara.calling") and not contacted:
		var answer := _button(StoryText.line("radio.answer"), func() -> void: Sim.intent({"type": "radio.answer"}))
		answer.disabled = not tuned_to(MARA_FREQ)
		if answer.disabled:   # nothing to click under it until she is on the line
			_add(_status(tr("radio.tune_hint")))
	# Hellem's decisions keep their places all night: settled, or out of reach while she walks, they
	# stay greyed out, so a click meant for one never lands on its neighbour (playtest 13/10: "THE ROAD
	# IS NOT SAFE" left the list, PROPOSE moved up, and its old place held WAIT). Only on a night she
	# walks a route to the station (chapter 1); inside the station she is "contacted" too.
	if contacted and sim.mara.has_routes():
		var listening := sim.mara.is_at_start()
		var doubts := sim.world.is_flag("mara.doubts_deck")
		var contest := _button(tr("radio.contest"), func() -> void: _menu_state = "contest")
		contest.disabled = doubts or not listening
		_set_mark(contest, MARK_OK if doubts else "")
		var propose := _button(tr("radio.propose"), func() -> void: _menu_state = "route")
		propose.disabled = not listening
		if sim.overpass_known():   # read on the board, not just on file (CAM-02 cannot show the chain)
			var told := sim.world.is_flag("mara.knows_overpass")
			var long_ok := listening or sim.mara.route_id == "long"
			# Its own shorter text (m01.csv): "radio.overpass" took two lines, or 15 px letters on one.
			var warn := _button(tr("m01.radio.overpass"), func() -> void:
				if _reach_mara():
					Sim.intent({"type": "radio.tell_overpass"}))
			warn.disabled = told or not long_ok
			_set_mark(warn, MARK_OK if told else "")
	if sim.mission_data().has("debate"):
		_ensaio_menu()
	if sim.group.has_routes() or sim.world.is_flag("teo.calling") or sim.world.is_flag("teo.contacted"):
		_teo_menu()
	if sim.world.is_flag("mara.in_station"):   # the button first: its status under it, out of its way
		_button(tr("radio.intercom"), func() -> void: _menu_state = "tasks")
		_add(_status(_mara_status()))
	# What comes and goes goes last, where it pushes nothing.
	if sim.night_settled() and not Sim.wait_for_eco:
		_button(tr("radio.wait_eco"), func() -> void: Sim.wait_for_eco = true)
	if sim.act_available("send_d1"):   # chapter 5, everything kept: the frozen D1 frame
		var send := _button(tr("radio.send_d1"), func() -> void:
			Sim.intent({"type": "act", "id": "send_d1"})
			AudioDirector.play_sfx("beep", -4.0, 0.8))
		send.add_theme_color_override("font_color", UiTheme.AMBER)
	if sim.mara.state == MaraAgent.EN_ROUTE and not sim.mara.is_at_start():
		_add(_status(tr("radio.mara_moving") % tr("route.%s" % sim.mara.route_id)))
	# WAIT is not here: it has its own place under the list (_build_right).


## The errands that make sense right now (B can only be held open while it is closed, etc.).
func _available_tasks() -> Array[String]:
	var sim := Sim.sim
	var out: Array[String] = []
	if not sim.world.is_flag("mara.in_station"):
		return out
	for id in sim.mission_data().get("tasks", {}):
		if not sim.task_available(str(id)):
			continue
		match str(id):
			"feeder_b_off":
				if not sim.power.feeder_on["B"] or sim.world.is_flag("mara.at_lever"):
					continue
			"feeder_b_on":   # (also how she is sent away from the lever: she stood there all night; R2 review)
				if sim.power.feeder_on["B"] and not sim.world.is_flag("mara.at_lever"):
					continue
			"reset_breaker":
				if sim.power.breaker_ok or sim.fire.burning():   # (not with the panel on fire: R3-R5)
					continue
			"follow_cable":
				if sim.signals.is_discovered("K5"):
					continue
		out.append(str(id))
	return out


## Hellem's errand countdown as the screen shows it: real seconds (Allan, 14/10), like every wait on
## the station's screens; times of day stay in mission time.
func _task_seconds_left() -> int:
	return ceili(PowerConsole.real(float(Sim.sim.task.get("left", 0.0))))


func _mara_status() -> String:
	var sim := Sim.sim
	if not sim.world.is_flag("mara.in_station"):   # (she left: the set says so, not "by the map table"; R2b)
		return tr("radio.mara_gone")
	var cond := sim.mara_condition()
	if cond == "asleep":
		return tr("radio.mara_asleep")
	if not sim.task.is_empty():
		return tr("radio.mara_busy") % [tr("task.%s" % sim.task["id"]), _task_seconds_left()]
	if not sim.power.feeder_on.get("B", true) and not sim.power.reclose_left.has("B"):
		return tr("radio.mara_holding_b")   # she stays at the panel holding the lever (playtest 03: it said "by the map table")
	return tr("radio.mara_drowsy") if cond == "drowsy" else tr("radio.mara_ready")


func _wrapped(text: String) -> Label:
	var l := UiTheme.label(text, 20, UiTheme.PHOSPHOR_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(360, 0)
	return l


func _contest(evidence: String) -> void:
	if not _reach_mara():
		return
	Sim.intent({"type": "radio.contest", "evidence": evidence})
	AudioDirector.play_sfx("blip", -10.0)
	_menu_state = "root"


func _propose(evidence: String) -> void:
	if not _reach_mara():
		return
	Sim.intent({"type": "radio.propose", "route": _menu_route, "evidence": evidence})
	AudioDirector.play_sfx("blip", -10.0)
	_menu_state = "root"


## A way to argue in the argument menus (a signal, "trust me", no argument), with what came of it
## the last time in a column of its own: ✓ it worked; ✗ it failed and would fail the same way now
## (dim letters, so the player does not pay for the same refusal twice); ↻ it failed, but what made
## it fail has changed since, so trying again is invited, in amber (playtest 13/10: S03 kept "✗
## already tried" after S01's metadata made it the winning argument, and the player gave up on it).
func _argument_row(text: String, context: String, key: String, action: Callable) -> Button:
	var b := _button(text, action)
	var mark := _argument_mark(context, key)
	_set_mark(b, mark)
	if mark == MARK_TRIED:
		b.add_theme_color_override("font_color", UiTheme.PHOSPHOR_DIM)   # the ✗ itself stays bright
	elif mark == MARK_RETRY:   # amber, the station's "look here" (the call lamp, the bulletin)
		b.add_theme_color_override("font_color", UiTheme.AMBER)
	if mark != "":
		_marks_seen[mark] = true
	return b


## The mark for an argument already tried in this context ("contest" or a route): the Simulation's
## own judgement of it now, never a guess made here.
func _argument_mark(context: String, key: String) -> String:
	var sim := Sim.sim
	var tried := str(sim.world.flags.get("tried.%s.%s" % [context, key], ""))
	if tried == "ok":
		return MARK_OK
	if tried != "no":
		return ""
	var evidence := "" if key == "none" else key
	var verdict := sim.judge_contest(evidence) if context == "contest" else sim.judge_route(context, evidence)
	return MARK_RETRY if bool(verdict["accepted"]) else MARK_TRIED


## The argument menus' marks, so the menu is redrawn when one changes (S01 inspected at the board
## while the radio still shows the contest menu, trust gained...).
func _marks_signature() -> String:
	if _menu_state != "contest" and _menu_state != "evidence":
		return ""
	var context := "contest" if _menu_state == "contest" else _menu_route
	var out := ""
	for key in _menu_ids + ["trust", "none"]:
		out += _argument_mark(context, str(key))
	return out


## What the marks on screen mean, on the title line (always in view, never in the list), in the
## marks' own colours; the title comes back when the menu shows none.
func _show_legend() -> void:
	var parts: Array[String] = []
	if _marks_seen.has(MARK_TRIED):
		parts.append("[color=#%s]%s[/color] %s" % [UiTheme.ALERT.to_html(false), MARK_TRIED, tr("radio.tried")])
	if _marks_seen.has(MARK_RETRY):
		parts.append("[color=#%s]%s[/color] %s" % [UiTheme.AMBER.to_html(false), MARK_RETRY, tr("m01.radio.changed")])
	_legend_line.text = "   ".join(parts)
	_legend_line.visible = not parts.is_empty()
	_title.visible = parts.is_empty()


func _signal_text(id: String) -> String:
	return "%s  %s" % [id, StoryText.fill(tr("sig.%s.short" % id))]


func _add(row: Control) -> void:
	_rows.add_child(row)


func _button(text: String, action: Callable) -> Button:
	var b := _make_button(text, action)
	# The click shield: a left click on a row that just appeared is swallowed before the button sees it.
	b.gui_input.connect(func(event: InputEvent) -> void:
		if _shield_left > 0.0 and event is InputEventMouseButton \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			b.accept_event())
	_rows.add_child(b)
	return b


## A status line in the root menu: it keeps the height of `lines` lines whatever it says (a countdown,
## a route name, nothing at all), so the choices under it never move.
func _status(text: String, lines: int = 2) -> Label:
	var l := _wrapped(text)
	l.max_lines_visible = lines
	l.custom_minimum_size.y = lines * LABEL_LINE + (lines - 1) * 3.0
	return l


## A reply row, always the same height for the same text: one line at 22 px, shrinking to 18 px if it
## must; a text that still does not fit takes a row of two lines (ROW_H2), never "…". The height
## depends only on the row's own text, never on its mark or on the state, so nothing under it moves.
## The action is kept in a meta so a row updated in place (_copy_row) does what its new text says.
func _make_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.set_meta("action", action)
	_fit_text(b, text)
	b.pressed.connect(func() -> void:
		AudioDirector.play_sfx("button", -12.0)
		var act: Callable = b.get_meta("action")
		if act.is_valid():
			act.call())
	return b


func _fit_text(b: Button, text: String) -> void:
	b.text = text
	var room := ROW_W - 20.0 - (MARK_W + 4.0 if b.has_node("Mark") else 0.0)   # 10 px margins (UiTheme)
	var font := UiTheme.mono()
	var px := ROW_FONT
	while px > ROW_FONT_MIN and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var two := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room
	if two:
		px = ROW_FONT_TWO
		while px > ROW_FONT_MIN and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, px).y \
				> 2.0 * font.get_height(px) + 0.5:
			px -= 1
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if two else TextServer.AUTOWRAP_OFF
	b.custom_minimum_size = Vector2(ROW_W, ROW_H2 if two else ROW_H)
	b.add_theme_font_size_override("font_size", px)


## The fixed right-hand column of a row, with its mark ("" leaves the column empty).
func _set_mark(b: Button, mark: String) -> void:
	var l := b.get_node_or_null("Mark") as Label
	if l == null:
		l = UiTheme.label("", ROW_FONT + 4)   # the symbols come from a fallback font, smaller than VT323
		l.name = "Mark"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.anchor_left = 1.0
		l.anchor_right = 1.0
		l.anchor_bottom = 1.0
		l.offset_left = -MARK_W - 8.0
		l.offset_right = -8.0
		l.grow_vertical = Control.GROW_DIRECTION_BOTH   # taller than the row: grows up as much as down
		b.add_child(l)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(state, _marked_box(state))
		b.mouse_entered.connect(func() -> void: _color_mark(b, true))
		b.mouse_exited.connect(func() -> void: _color_mark(b, false))
		_fit_text(b, b.text)
	l.text = mark
	# A settled choice (✓, greyed out) is still read: full letters, only its frame is dark.
	if mark == MARK_OK:
		b.add_theme_color_override("font_disabled_color", UiTheme.PHOSPHOR)
	else:
		b.remove_theme_color_override("font_disabled_color")
	_color_mark(b, b.is_inside_tree() and b.is_hovered())


func _color_mark(b: Button, hovered: bool) -> void:
	var l := b.get_node_or_null("Mark") as Label
	if l == null:
		return
	var c := UiTheme.PHOSPHOR
	if l.text == MARK_TRIED:
		c = UiTheme.ALERT
	elif l.text == MARK_RETRY:
		c = UiTheme.AMBER
	l.add_theme_color_override("font_color", Color.BLACK if hovered and not b.disabled else c)
	# The fallback font draws ↻ small and low: larger, and lifted to the row's middle.
	var retry := l.text == MARK_RETRY
	l.add_theme_font_size_override("font_size", ROW_FONT + (10 if retry else 4))
	l.offset_top = MARK_LIFT_RETRY if retry else MARK_LIFT
	l.offset_bottom = l.offset_top


static var _marked_boxes: Dictionary = {}


## The screen theme's button frames with room on the right for the mark column.
static func _marked_box(state: String) -> StyleBox:
	if not _marked_boxes.has(state):
		var theme := UiTheme.screen_theme()
		var base := theme.get_stylebox(state if theme.has_stylebox(state, "Button") else "pressed", "Button")
		var box := base.duplicate() as StyleBox
		box.content_margin_right = base.content_margin_right + MARK_W + 4.0
		_marked_boxes[state] = box
	return _marked_boxes[state]
