class_name RadioConsole
extends Console

## A Mara line reached the receiver; `audible` is false when it arrived as noise (not tuned / no
## power / Eco). Subtitles follow this so they never show more than the radio could.
signal line_received(key: String, audible: bool)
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
const ROUTES := ["deck", "walkway", "tunnel", "long"]
const TEO_PLANS := ["aurora", "viaduto", "ficar"]   # chapter 3: which way Teo's group goes

var frequency: float = 144.10
var _left: ScreenSurface
var _right: ScreenSurface
var _freq_label: Label
var _meter: Label
var _head: Label
var _log: RichTextLabel
var _menu: VBoxContainer
var _menu_state: String = "root"
var _menu_route: String = ""
var _menu_sig: String = ""
var _log_lines: Array[String] = []
var _static: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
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


func _build() -> void:
	power_load = "radio"
	var model := instance_model(MODEL, Vector3(0, 0, 0.008))   # back kept on the wall
	var mic := MIC.instantiate() as Node3D
	add_child(mic)
	mic.position = Vector3(0.33, 0.735, 0.22)
	mic.rotation_degrees.y = -24.0
	var headset := preload("res://assets/models/props/headset.glb").instantiate() as Node3D
	headset.name = "Headset"
	headset.position = Vector3(-0.14, 0.735, 0.3)   # 5 cm clear of the shift notes' clipboard, 4 cm as it lifts
	headset.rotation_degrees.y = 35.0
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
	# Lean in close: the two CRTs fill the view.
	var mid := (_left.position + _right.position) * 0.5
	var normal := _left.transform.basis.z
	focus.transform = Transform3D(Basis(), mid + normal * 0.34 + Vector3(0, 0.01, 0)).looking_at(mid, Vector3.UP)
	_build_left()
	_build_right()
	_static = AudioDirector.loop_3d("static", self, "Radio", -18.0)
	_static.position = Vector3(0.3, 1.0, 0.2)
	_voice = AudioDirector.loop_3d("babble", self, "Voice", -80.0)
	_voice.position = _static.position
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
	box.add_child(tune)


func _build_right() -> void:
	var root := UiTheme.screen_root(_right.viewport)
	var title := UiTheme.label(tr("radio.reply"), 22, UiTheme.PHOSPHOR_DIM)
	title.position = Vector2(14, 6)
	root.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 34)
	scroll.size = Vector2(380, 258)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(366, 0)
	_menu.add_theme_constant_override("separation", 4)
	scroll.add_child(_menu)


# ---------------------------------------------------------------- tuning

func tune_by(step: float) -> void:
	frequency = clampf(snappedf(frequency + step, 0.05), BAND_MIN, BAND_MAX)
	_tuned_time = 0.0
	reach("right", _knob, 0.9)
	AudioDirector.play_sfx("button", -14.0)


func tuned_to(f: float) -> bool:
	return absf(frequency - f) < LOCK_WIDTH


## After first contact the receiver keeps Mara's channel locked (MISSION_01: her lines are
## never lost to tuning once she is in contact).
func hears_mara() -> bool:
	return tuned_to(MARA_FREQ) or Sim.sim.world.is_flag("mara.contacted")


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
	_freq_label.text = "%06.2f MHz" % frequency
	var to_eco := int(ceil(sim.seconds_to_eco() / 60.0))
	var eco := (tr("radio.eco_in") % to_eco) if to_eco > 0 else tr("radio.eco_now")
	_head.text = "%s · %s · %s%s" % [tr("radio.title"), MissionClock.format(sim.clock.time_s), eco, "  ▶▶" if Sim.fast_forward else ""]
	var strength := _strength()
	var bars := int(round(strength * 8.0))
	_meter.text = tr("radio.signal") + " " + "|".repeat(bars) + ".".repeat(8 - bars)
	_tuned_time += delta
	if tuned_to(DC_FREQ) and on:
		if _tuned_time > 2.5 and not sim.signals.is_discovered("S01") and sim.signals.is_defined("S01"):
			Sim.intent({"type": "signal.observe", "id": "S01"})
			_append("[color=#ffb347]%s[/color] %s" % [tr("radio.dc"), tr("m01.bulletin")])
	_listen_teo(sim, on)
	var station := "teo" if tuned_to(TEO_FREQ) else ""
	if station != _tuned_station:   # chapter 3: Teo's lines reach the Simulation's "heard" only here
		_tuned_station = station
		Sim.intent({"type": "radio.tune", "station": station})
	# Audio: static fades as a station comes in; Mara's "voice" while a line is up.
	_voice_left = maxf(0.0, _voice_left - delta)
	if not sim.power.is_powered("radio"):
		_static.volume_db = -80.0
		_voice.volume_db = -80.0
	else:
		_static.volume_db = -80.0 if silenced else lerpf(-12.0, -26.0, strength) + (6.0 if sim.eco_active else 0.0)
		_voice.volume_db = -8.0 if _voice_left > 0.0 else -80.0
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
	_rebuild_menu_if_needed()
	_animate_meters(sim, strength, delta)


## The VU meters live with the receiver: signal strength, audio (voice or static), transmitter and
## supply; the tuning pointer turns with the frequency. All drop when the radio loses power.
func _animate_meters(sim: Simulation, strength: float, delta: float) -> void:
	var powered := sim.power.is_powered("radio")
	var audio := 0.0
	if powered:
		audio = randf_range(0.45, 0.85) if _voice_left > 0.0 else 0.12 + (1.0 - strength) * 0.12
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
		if heard:
			var who := tr("speaker.teo") if key.contains(".teo.") else tr("speaker.hellem")
			_append("[color=#9fd3ff]%s:[/color] %s" % [who, StoryText.line(key)])
			line_received.emit(key, true)
			_voice_left = clampf(tr(key).length() / 15.0, 1.5, 8.0)
		elif Sim.sim.power.is_powered("radio"):
			_append("[color=#2f6b40]%s[/color]" % tr("radio.carrier"))
		return
	if Sim.sim.world.is_flag("mara.in_station"):   # the intercom: no tuning, works in a blackout
		_append("[color=#73ff9e]%s (%s):[/color] %s" % [tr("speaker.hellem"), tr("sub.intercom"), StoryText.line(key)])
		line_received.emit(key, true)
		return
	if not heard or not hears_mara():
		_append("[color=#2f6b40]%s[/color]" % tr("radio.lost"))
		line_received.emit(key, false)
		return
	_append("[color=#73ff9e]%s:[/color] %s" % [tr("speaker.hellem"), StoryText.line(key)])
	line_received.emit(key, true)
	_voice_left = clampf(tr(key).length() / 15.0, 1.5, 7.0)


func _append(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > 30:
		_log_lines.pop_front()
	_log.text = "\n".join(_log_lines)


## Save/load: the tuning and the log are part of what the player remembers.
func get_state() -> Dictionary:
	return {"frequency": frequency, "log": _log_lines.duplicate()}


func set_state(state: Dictionary) -> void:
	frequency = float(state.get("frequency", frequency))
	_log_lines.assign(state.get("log", []))
	_log.text = "\n".join(_log_lines)


# ---------------------------------------------------------------- reply menu

var _menu_signature: String = ""


func _rebuild_menu_if_needed() -> void:
	var sim := Sim.sim
	var sig := "%s|%s|%s|%s|%s|%s%s|%s|%s|%d" % [_menu_state, _menu_route, sim.world.is_flag("mara.doubts_deck"), sim.world.is_flag("mara.calling"),
		sim.world.is_flag("mara.contacted"), sim.mara.state, sim.mara.is_at_start(), sim.world.is_flag("mara.knows_overpass"),
		tuned_to(MARA_FREQ), sim.signals.discovered_ids().size()]
	sig += "|%s|%s|%s|%s" % [sim.task.get("id", ""), int(float(sim.task.get("left", 0.0)) / 5.0), sim.mara_condition(),
		sim.power.feeder_on.get("B", true) and sim.power.breaker_ok]
	sig += "|%s|%s|%s|%s|%s|%s|%s|%s" % [sim.world.is_flag("teo.calling"), sim.world.is_flag("teo.contacted"), tuned_to(TEO_FREQ),
		sim.group.state, sim.group.route_id, sim.world.flag("group.plan"), sim.world.is_flag("group.hold"), _menu_route]
	sig += "|%s|%s|%s|%s|%s|%s" % [sim.open_claims(), sim.world.flag("ensaio.hold"), sim.world.is_flag("broadcast.on"),
		sim.act_available("broadcast"), sim.act_available("send_d1"), sim.eco_active]
	sig += "|%s|%s" % [sim.night_settled(), Sim.wait_for_eco]
	if sig == _menu_signature:
		return
	_menu_signature = sig
	for c in _menu.get_children():
		c.queue_free()
	match _menu_state:
		"root":
			_root_menu()
		"route":
			for r in ROUTES:
				var route: String = r
				_button(tr("route.%s" % route), func() -> void: _menu_route = route; _menu_state = "evidence")
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"contest":
			_menu.add_child(_wrapped(tr("radio.contest_q")))
			for id in sim.signals.discovered_ids():
				var sid: String = id
				_evidence_button(sid, "contest", func() -> void: _contest(sid))
			_button(tr("radio.trust_me"), func() -> void: _contest("trust"))
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"evidence":
			_menu.add_child(_wrapped(tr("radio.argument") % tr("route.%s" % _menu_route)))
			for id in sim.signals.discovered_ids():
				var sid: String = id
				_evidence_button(sid, _menu_route, func() -> void: _propose(sid))
			_button(tr("radio.trust_me"), func() -> void: _propose("trust"))
			_button(tr("radio.no_argument"), func() -> void: _propose(""))
			_button(tr("ui.back"), func() -> void: _menu_state = "route")
		"tasks":
			_menu.add_child(_wrapped(_mara_status()))
			for id in _available_tasks():
				var task_id: String = id
				var b := _button(tr("task.%s" % task_id), func() -> void:
					Sim.intent({"type": "mara.task", "task": task_id})
					_menu_state = "root")
				b.disabled = not sim.task.is_empty() or sim.mara_condition() == "asleep"
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"ensaio":
			_menu.add_child(_wrapped(tr("radio.ensaio_q")))
			for c in sim.open_claims():
				var claim: String = c
				_button("%s  %s" % [claim, tr("sig.%s.short" % claim)], func() -> void:
					_menu_route = claim
					_menu_state = "ensaio_evidence")
			_button(tr("ui.back"), func() -> void: _menu_state = "root")
		"ensaio_evidence":
			_menu.add_child(_wrapped(tr("radio.ensaio_evidence") % tr("sig.%s.short" % _menu_route)))
			for id in sim.signals.discovered_ids():
				var sid: String = id
				if sid.begins_with("E") or sim.world.is_flag("burned.%s" % sid):
					continue   # its own claims, and what it has already rewritten
				var tried := sim.world.is_flag("dodged.%s.%s" % [_menu_route, sid])
				var b := _button("%s  %s%s" % [sid, tr("sig.%s.short" % sid), ("  ✗ " + tr("radio.tried")) if tried else ""], func() -> void:
					Sim.intent({"type": "debate.counter", "claim": _menu_route, "evidence": sid})
					AudioDirector.play_sfx("blip", -10.0)
					_menu_state = "root")
				b.disabled = tried
			_button(tr("ui.back"), func() -> void: _menu_state = "ensaio")
		"teo_plan":
			_menu.add_child(_wrapped(tr("radio.teo_plan_q")))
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
			_menu.add_child(_wrapped(tr("radio.teo_argument") % tr("plan.%s" % _menu_route)))
			for id in sim.signals.discovered_ids():
				var sid: String = id
				_button("%s  %s" % [sid, tr("sig.%s.short" % sid)], func() -> void:
					_teo({"type": "group.propose", "plan": _menu_route, "evidence": sid}))
			_button(tr("radio.trust_me"), func() -> void: _teo({"type": "group.propose", "plan": _menu_route, "evidence": "trust"}))
			_button(tr("radio.no_argument"), func() -> void: _teo({"type": "group.propose", "plan": _menu_route, "evidence": ""}))
			_button(tr("ui.back"), func() -> void: _menu_state = "teo_plan")


## Chapter 3: Teo's call and his group's plan, on 151.10.
func _teo_menu() -> void:
	var sim := Sim.sim
	if sim.world.is_flag("teo.calling") and not sim.world.is_flag("teo.contacted"):
		var answer := _button(StoryText.fill(tr("radio.teo_answer")), func() -> void: _teo({"type": "group.answer"}))
		answer.disabled = not tuned_to(TEO_FREQ)
		if answer.disabled:
			_menu.add_child(_wrapped(tr("radio.teo_tune")))
		return
	if not sim.world.is_flag("teo.contacted"):
		return
	_menu.add_child(_wrapped(tr("radio.teo_status") % _group_status()))
	if not tuned_to(TEO_FREQ):
		_menu.add_child(_wrapped(tr("radio.teo_tune")))
		return
	var g := sim.group
	var plan := str(sim.world.flag("group.plan")) if sim.world.flag("group.plan") != null else "aurora"
	if g.has_routes() and g.is_at_start() and not sim.eco_active:
		_button(tr("radio.teo_plan"), func() -> void: _menu_state = "teo_plan")
		if plan != "ficar":
			if not sim.world.is_flag("group.hold") and g.state == MaraAgent.IDLE:
				_button(tr("radio.teo_hold"), func() -> void: _teo({"type": "group.propose", "plan": "esperar"}))
			_button(tr("radio.teo_go"), func() -> void: _teo({"type": "group.propose", "plan": "agora"}))
	_button(tr("radio.teo_ask"), func() -> void: _teo({"type": "group.ask"}))


## Chapter 5: the ENSAIO's hold, its open claims, the broadcast over the Eco and, if everything was
## kept, the frozen D1 frame.
func _ensaio_menu() -> void:
	var sim := Sim.sim
	if sim.act_available("send_d1"):
		var send := _button(tr("radio.send_d1"), func() -> void:
			Sim.intent({"type": "act", "id": "send_d1"})
			AudioDirector.play_sfx("beep", -4.0, 0.8))
		send.add_theme_color_override("font_color", UiTheme.AMBER)
	_menu.add_child(_wrapped(tr("radio.hold") % int(sim.world.flag("ensaio.hold"))))
	if not sim.open_claims().is_empty() and not sim.eco_active:
		_button(tr("radio.ensaio"), func() -> void: _menu_state = "ensaio")
	if sim.world.is_flag("broadcast.on"):
		_menu.add_child(_wrapped(tr("radio.broadcast_on")))
		_button(tr("radio.broadcast_stop"), func() -> void: Sim.intent({"type": "act", "id": "broadcast_stop"}))
	else:
		var go := _button(tr("radio.broadcast"), func() -> void:
			Sim.intent({"type": "act", "id": "broadcast"})
			AudioDirector.play_sfx("relay", -4.0, 0.8))
		go.disabled = not sim.act_available("broadcast")
		if go.disabled:
			_menu.add_child(_wrapped(tr("radio.broadcast_need")))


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
	if sim.world.is_flag("mara.calling") and not sim.world.is_flag("mara.contacted"):
		var answer := _button(StoryText.line("radio.answer"), func() -> void: Sim.intent({"type": "radio.answer"}))
		answer.disabled = not tuned_to(MARA_FREQ)
		if answer.disabled:
			_menu.add_child(_wrapped(tr("radio.tune_hint")))
	if sim.world.is_flag("mara.contacted") and sim.mara.is_at_start():
		if not sim.world.is_flag("mara.doubts_deck"):
			_button(tr("radio.contest"), func() -> void: _menu_state = "contest")
		_button(tr("radio.propose"), func() -> void: _menu_state = "route")
	var long_ok := sim.mara.is_at_start() or sim.mara.route_id == "long"
	if sim.signals.is_discovered("S07") and not sim.world.is_flag("mara.knows_overpass") and long_ok \
			and sim.world.is_flag("mara.contacted"):
		_button(tr("radio.overpass"), func() -> void: Sim.intent({"type": "radio.tell_overpass"}))
	if sim.mission_data().has("debate"):
		_ensaio_menu()
	if sim.group.has_routes() or sim.world.is_flag("teo.calling") or sim.world.is_flag("teo.contacted"):
		_teo_menu()
	if sim.world.is_flag("mara.in_station"):
		_menu.add_child(_wrapped(_mara_status()))
		_button(tr("radio.intercom"), func() -> void: _menu_state = "tasks")
	if sim.mara.state == MaraAgent.EN_ROUTE and not sim.mara.is_at_start():
		_menu.add_child(_wrapped(tr("radio.mara_moving") % tr("route.%s" % sim.mara.route_id)))
	if sim.night_settled() and not Sim.wait_for_eco:
		_button(tr("radio.wait_eco"), func() -> void: Sim.wait_for_eco = true)
	var wait := _button(tr("radio.wait"), func() -> void: pass)
	wait.toggle_mode = true
	wait.button_pressed = Sim.fast_forward   # the menu is rebuilt often; keep the button truthful
	wait.toggled.connect(func(on: bool) -> void: Sim.fast_forward = on)


## The errands that make sense right now (B can only be held open while it is closed, etc.).
func _available_tasks() -> Array[String]:
	var sim := Sim.sim
	var out: Array[String] = []
	for id in sim.mission_data().get("tasks", {}):
		if not sim.task_available(str(id)):
			continue
		match str(id):
			"feeder_b_off":
				if not sim.power.feeder_on["B"]:
					continue
			"feeder_b_on":
				if sim.power.feeder_on["B"]:
					continue
			"reset_breaker":
				if sim.power.breaker_ok:
					continue
			"follow_cable":
				if sim.signals.is_discovered("K5"):
					continue
		out.append(str(id))
	return out


func _mara_status() -> String:
	var sim := Sim.sim
	var cond := sim.mara_condition()
	if cond == "asleep":
		return tr("radio.mara_asleep")
	if not sim.task.is_empty():
		return tr("radio.mara_busy") % [tr("task.%s" % sim.task["id"]), int(ceil(float(sim.task["left"])))]
	return tr("radio.mara_drowsy") if cond == "drowsy" else tr("radio.mara_ready")


func _wrapped(text: String) -> Label:
	var l := UiTheme.label(text, 20, UiTheme.PHOSPHOR_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(360, 0)
	return l


func _contest(evidence: String) -> void:
	Sim.intent({"type": "radio.contest", "evidence": evidence})
	AudioDirector.play_sfx("blip", -10.0)
	_menu_state = "root"


func _propose(evidence: String) -> void:
	Sim.intent({"type": "radio.propose", "route": _menu_route, "evidence": evidence})
	AudioDirector.play_sfx("blip", -10.0)
	_menu_state = "root"


## A piece of evidence in the argument menus: tried already here, it says so (and how it went), so
## the player does not pay for the same refusal twice without meaning to.
func _evidence_button(id: String, context: String, action: Callable) -> Button:
	var tried := str(Sim.sim.world.flags.get("tried.%s.%s" % [context, id], ""))
	var mark := "" if tried == "" else ("  ✓" if tried == "ok" else "  ✗ " + tr("radio.tried"))
	var b := _button("%s  %s%s" % [id, tr("sig.%s.short" % id), mark], action)
	if tried == "no":
		b.modulate = Color(1, 1, 1, 0.55)
	return b


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 22)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(360, 0)
	b.pressed.connect(func() -> void:
		AudioDirector.play_sfx("button", -12.0)
		action.call())
	_menu.add_child(b)
	return b
