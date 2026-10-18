class_name PowerConsole
extends Console
## Power distribution (MISSION_01 §7): the panel model with the main breaker lever, and a control
## screen listing every load with its units. Over capacity trips the breaker: the station goes
## dark and the player has to reset it here, by the lever or the screen.

const MODEL := preload("res://assets/models/articulated/power_panel.scn")   # lever and switches move (dev/articulate)
const SWITCH_ON := -42.0     # degrees: the toggle flips up
const LEVER_TRIPPED := 62.0  # the breaker handle drops towards the operator

var _rows: VBoxContainer
var _demand: Label
var _bar: ProgressBar
var _breaker: Label
var _reset: Button
var _reset_ready: bool = false   # the reset button is lit: a reset would work now
var _load_rows: LoadRows
var _lever: Interactable
var _dials: Array[Gauge] = []
var _lamps: Array[StandardMaterial3D] = []
var _switches: Array[Node3D] = []
var _main_lever: Node3D
var _was_ok: bool = true
var _was_switched: Array[bool] = []
var _clicked: Array[bool] = []     # each toggle's click already heard for where it is going
var _lever_clicked: bool = true    # and the main handle's clack
var _switches_known: bool = false  # (the first frame takes the panel as it is, silently)
const TOGGLE_SNAP := 0.06          # seconds: a toggle's over-centre spring throws it to its stop
const LEVER_SNAP := 0.09           # the breaker's spring throws its handle down when it trips
const LEVER_PUSH := 0.35           # the hand pushes it back up, easing in and out
const OVER_CENTRE := 0.7          # pushed by hand, the share of its travel before its spring takes over
const REBOUND := 0.04              # share of its travel a snapped part bounces back off its stop…
const REBOUND_TIME := 0.11         # …and settles in this long (two bounces, the second a third of the first)
## What the station shows of the power follows this panel's parts, not the Simulation's instant:
## the lights go out (and the cabinet jolts) when the breaker handle lands, come back when it is home,
## and a load's lamp and screen follow its toggle as it lands (Allan's finishing standard: the effect
## after the cause; the rooms went dark before the handle had moved). The Simulation stays the truth
## and changes at once; only what is seen and heard waits, never longer than LAG_MAX.
signal breaker_landed(ok: bool)
const LAG_MAX := 1.5               # seconds: a part that has not landed by then (nobody drew it) gives way
static var _station_panel: PowerConsole   # the panel the station's lights follow (fed())
var _shown_ok: bool = true                # the breaker as the handle shows it
var _shown_switched: Array[bool] = []     # each toggle as it shows
var _lag: float = 0.0
## Chapter 2: the generator's own ammeter, the feeder breakers, the generator switch, the K tie
## (S-49, only once its label is known) and the air quality line.
var _feeders: HBoxContainer
var _feeder_buttons: Dictionary = {}   # "A" | "B" | "gen" | "k" -> Button
var _air: Label
var _focus_time: float = 0.0


func _build() -> void:
	_station_panel = self
	process_priority = -1   # its parts land before the station reads them (the lights, in the same frame)
	# Meshy T2 panel (loose textured pieces), moved forward so its back stays on the wall.
	var panel := instance_model(MODEL, Vector3(0, 0, 0.035))   # back on the wall
	add_blocker(Vector3(1.28, 1.8, 0.61), Vector3(0, 0.9, 0.035))
	# Live dials and the lamps over the switches, seated on the printed ones (dev/fit_overlays):
	# the lamps show which loads are fed, the dials the generator.
	for part in ["volts", "amps", "panel", "hertz", "feeder_a", "feeder_b"]:
		_dials.append(add_fitted_gauge(panel, part, Gauge.Style.ROUND))
	for i in 10:
		_lamps.append(add_fitted_lamp(panel, "lamp_%d" % i, UiTheme.AMBER))
		_switches.append(joint(panel, "switch_%d" % i))
	_main_lever = joint(panel, "main_lever")
	# Control monitor on a narrow electrical cabinet beside the panel (CC0, Poly Haven).
	var cabinet := Kit.scene("utility_box_01").instantiate() as Node3D
	add_child(cabinet)
	align_model(cabinet, -0.2, 0.0)
	cabinet.position.x += 1.05
	var screen := add_tv(Vector3(1.05, 1.12, -0.12))
	add_reading_zoom(screen, 20.0)   # its rows read ~14 px from the focus view
	add_blocker(Vector3(0.55, 1.55, 0.45), Vector3(1.05, 0.77, 0.0))
	add_interactable("console.power", Vector3(0.6, 0.6, 0.4), Vector3(1.05, 1.25, 0.2))
	focus.transform = Transform3D(Basis(), screen.position + Vector3(0, 0.03, 0.42)).looking_at(screen.position, Vector3.UP)
	_lever = Interactable.new("console.breaker", Vector3(0.35, 0.5, 0.3))
	_lever.position = Vector3(0.39, 0.98, 0.34)
	add_child(_lever)
	_lever.used.connect(func(_p: Node) -> void: _reset_breaker())
	_build_ui()


func _build_ui() -> void:
	var root := UiTheme.screen_root(screens[0].viewport)
	root.add_child(_at(UiTheme.label(tr("power.title"), 24, UiTheme.PHOSPHOR_DIM), Vector2(14, 6)))
	_demand = _at(UiTheme.label("", 30), Vector2(14, 34))
	root.add_child(_demand)
	_bar = ProgressBar.new()
	_bar.position = Vector2(320, 44)
	_bar.size = Vector2(300, 22)
	_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.PHOSPHOR
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.12, 0.07)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", bg)
	root.add_child(_bar)
	_breaker = _at(UiTheme.label("", 24), Vector2(14, 72))
	root.add_child(_breaker)
	_reset = Button.new()
	_reset.text = tr("power.reset")
	_reset.position = Vector2(14, 104)
	_reset.add_theme_font_size_override("font_size", 22)
	_reset.pressed.connect(_reset_breaker)
	root.add_child(_reset)
	_style_reset(false)
	var chapter2 := Sim.sim != null and Sim.sim.power.ids().has("recorder")
	if chapter2:
		_bar.visible = false   # the ammeter line replaces the bar (generator vs panel)
		_reset.position = Vector2(400, 66)
		_feeders = HBoxContainer.new()
		_feeders.position = Vector2(10, 104)
		_feeders.add_theme_constant_override("separation", 6)
		root.add_child(_feeders)
		for key in ["A", "B", "gen", "k"]:
			var id: String = key
			var b := Button.new()
			b.toggle_mode = true
			b.add_theme_font_size_override("font_size", 20)
			b.custom_minimum_size = Vector2(150, 36)
			b.toggled.connect(func(on: bool) -> void: _switch_feeder(id, on))
			_feeders.add_child(b)
			_feeder_buttons[id] = b
		_air = _at(UiTheme.label("", 22, UiTheme.PHOSPHOR_DIM), Vector2(24, 444))
		root.add_child(_air)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 146)
	scroll.size = Vector2(620, 290 if chapter2 else 300)   # clear of the tube's curved bottom corners
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.custom_minimum_size = Vector2(590, 0)
	_rows.add_theme_constant_override("separation", 2)
	scroll.add_child(_rows)


func _exit_tree() -> void:
	if _station_panel == self:
		_station_panel = null


## Whether load `id` is fed as far as the eye can tell: the Simulation's feed, with the breaker and
## the load's toggle as the panel shows them.
func shown_powered(id: String) -> bool:
	var p := Sim.sim.power
	var i := p.ids().find(id)
	var switched := _shown_switched[i] if i >= 0 and i < _shown_switched.size() else p.is_switched(id)
	# (generator_live: switched on and warm, and with diesel in it; a stalled machine does nothing: Upkeep)
	return _shown_ok and p.generator_live() and switched and bool(p.feeder_on.get(p.feeder(id), true)) and not p.jammed.has(id)


## Load `id` as the station shows it (lights, screens): what the panel shows once it has a panel,
## the Simulation's own answer otherwise.
static func fed(id: String) -> bool:
	if Sim.sim == null:
		return false
	if _station_panel and is_instance_valid(_station_panel) and _station_panel._switches_known:
		return _station_panel.shown_powered(id)
	return Sim.sim.power.is_powered(id)


## The breaker as the station shows it (see fed()).
static func breaker_shown() -> bool:
	if _station_panel and is_instance_valid(_station_panel) and _station_panel._switches_known:
		return _station_panel._shown_ok
	return Sim.sim != null and Sim.sim.power.breaker_ok


func _at(c: Control, pos: Vector2) -> Control:
	c.position = pos
	return c


func _switch_feeder(id: String, on: bool) -> void:
	match id:
		"A", "B":
			Sim.intent({"type": "power.feeder", "feeder": id, "on": on})
		"gen":
			var r := Sim.intent({"type": "power.generator", "on": on})
			if not r.get("ok", true) and str(r.get("reason", "")) == "generator_stopped":
				var station := get_tree().get_first_node_in_group("station")
				if station:
					station.note(tr("station.generator_stopped"), 4.0)   # dead: start it by hand first
		"k":
			Sim.intent({"type": "power.k_tie", "on": on})
	AudioDirector.play_sfx("breaker" if id != "k" else "relay", -4.0, 0.9)


func _reset_breaker() -> void:
	if Sim.sim.power.breaker_ok:   # nothing to reset: say so (audit 15/10: the lever did nothing at all)
		var station := get_tree().get_first_node_in_group("station")
		if station:
			station.note(tr("note.breaker_already_on"))
		return
	var ok := bool(Sim.intent({"type": "power.reset_breaker"}).get("ok", false))
	if not ok:   # refused: the handle will not go (reset, it clacks home as it lands: _animate_switches)
		AudioDirector.play_sfx("thunk", -2.0, 0.7)


## A time left on a screen: "4:23".
## A wait of `seconds` of mission time as it lasts for the player: the mission clock runs
## clock.scale times faster than real time (Allan, 14/10: a lockout shown as "5:00" was over in 2:30).
## Waits are shown in real time; times of day (the clocks, "Eco 04:12") stay in mission time.
static func real(seconds: float) -> float:
	var scale := Sim.sim.clock.scale if Sim.sim else 1.0
	return seconds / maxf(scale, 0.001)


## A wait of `seconds` of mission time as m:ss of real time.
static func mmss(seconds: float) -> String:
	var s := int(ceil(maxf(real(seconds), 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


## The breaker line and its reset button say whether a reset can work now (playtest 13/10: four
## presses in four seconds on a locked-out breaker and nothing on the screen said why). Locked out:
## the relays are cooling and the button counts the time down, dark. Over capacity: the load it would
## trip on. Only a reset that can work lights the button.
func _show_reset(p: PowerGrid) -> void:
	var why := p.reset_refusal()
	if Sim.sim and Sim.sim.fire.burning() and not p.breaker_ok:   # (on fire: nothing resets it)
		why = "fire"
	if why == "fire":
		_breaker.text = tr("power.breaker_tripped")
		_reset.text = tr("fire.reset_refused")
	elif _shown_ok:   # the screen reads the breaker as its handle stands (it said OK before the handle moved)
		_breaker.text = tr("power.breaker_ok")
	elif p.breaker_ok:   # reset, the handle still on its way home
		_breaker.text = tr("power.breaker_tripped")
		_reset.text = tr("power.reset")
	elif p.fuse_pulled:   # a station fuse out in Sala K: nothing here brings it back
		_breaker.text = tr("power.breaker_fuse")
		_reset.text = tr("power.reset_fuse")
	elif why == "locked_out":   # over capacity too: what to do while the relays cool
		_breaker.text = tr("power.breaker_over") if p.demand() > p.capacity else tr("power.breaker_cooling")
		_reset.text = tr("power.reset_locked") % mmss(p.lockout_left)
	elif why == "over_capacity":
		_breaker.text = tr("power.breaker_over")
		_reset.text = tr("power.reset_over") % [p.demand(), p.capacity]
	else:
		_breaker.text = tr("power.breaker_tripped")
		_reset.text = tr("power.reset")
	var ready := not p.breaker_ok and why == ""
	if ready != _reset_ready:
		_style_reset(ready)
	# Lit, it breathes, so the eye finds it.
	_reset.self_modulate.a = 0.89 + 0.11 * sin(Time.get_ticks_msec() * 0.006) if ready else 1.0


func _style_reset(ready: bool) -> void:
	_reset_ready = ready
	var dark := Color(0.32, 0.1, 0.07)
	var box := StyleBoxFlat.new()
	box.bg_color = UiTheme.PHOSPHOR if ready else Color(0, 0, 0, 0)
	box.border_color = UiTheme.PHOSPHOR if ready else dark
	box.set_border_width_all(2)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	for state in ["normal", "hover", "pressed", "focus"]:
		_reset.add_theme_stylebox_override(state, box)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_reset.add_theme_color_override(c, Color.BLACK if ready else Color(UiTheme.ALERT, 0.72))


func _refresh(_delta: float) -> void:
	var p := Sim.sim.power
	_animate_switches(p, _delta)   # (first: the lamps follow what has landed this frame)
	_animate_panel(p)
	_demand.text = "%s %d/%d U" % [tr("power.load"), p.demand(), p.capacity]
	if _feeders:
		_refresh_chapter2(p, _delta)
	_bar.max_value = p.capacity
	_bar.value = p.demand()
	_breaker.add_theme_color_override("font_color", UiTheme.PHOSPHOR if _shown_ok else UiTheme.ALERT)
	_reset.visible = not _shown_ok
	_show_reset(p)
	if _load_rows == null:
		_load_rows = LoadRows.new(_rows, p.ids())
		_load_rows.click = false   # the toggles on the panel sound as they land (_animate_switches)
	_load_rows.refresh(p)


func _refresh_chapter2(p: PowerGrid, delta: float) -> void:
	var sim := Sim.sim
	# The generator's ammeter reads the whole bus; the panel only adds what it knows.
	var generator := (p.panel_load() + (p.phantom_units if p.k_on_bus else 0)) if p.generator_on else 0
	_demand.text = tr("power.ammeter") % [generator, p.panel_load(), p.capacity]
	var states := {"A": p.feeder_on["A"], "B": p.feeder_on["B"], "gen": p.generator_on, "k": p.k_on_bus}
	for id in _feeder_buttons:
		var b: Button = _feeder_buttons[id]
		b.set_pressed_no_signal(bool(states[id]))
		var label := tr("power.switch_%s" % id)
		if id == "B" and p.reclose_left.has("B"):
			label += " %d" % int(ceil(real(float(p.reclose_left["B"]))))
		b.text = "%s %s" % ["[■]" if states[id] else "[ ]", label]
	# S-49 isolates line K: it shows once the two-person experiment proved K is not on the station's
	# feeders (K8; 13/10 audit: the 90-second cable errand used to give it away).
	(_feeder_buttons["k"] as Button).visible = sim.signals.is_discovered("K8") \
		or not p.k_on_bus or bool(sim.mission_data().get("s49_visible", false))
	var co2 := float(sim.meters.get("co2", 0.0))
	# The upkeep's two gauges beside the air (Upkeep: diesel, the ventilation's filter).
	var up := sim.upkeep
	_air.text = "%s   %s   %s" % [tr("power.air") % int(800.0 + co2 * 3.0), tr("power.fuel") % int(ceil(up.fuel)),
		tr("power.filter") % int(ceil(up.filter))]
	var bad := sim.mara_condition() != "ok" or up.fuel < Upkeep.LOW or up.filter < Upkeep.FILTER_WARN
	_air.add_theme_color_override("font_color", UiTheme.ALERT if bad else UiTheme.PHOSPHOR_DIM)
	# Reading the ammeter against the panel is the K1 observation.
	_focus_time = _focus_time + delta if focused else 0.0
	if _focus_time > 2.0 and sim.is_available("K1") and not sim.signals.is_discovered("K1"):
		Sim.intent({"type": "signal.observe", "id": "K1"})


## The panel itself is alive: volts, amps, load, frequency and the two feeders on the dials, and one
## lamp per load over its switch. A trip drops every needle but the generator's own.
func _animate_panel(p: PowerGrid) -> void:
	var running := p.generator_on
	var bus := _shown_ok and running   # (as the handle shows it)
	var amps := float(p.demand()) / float(p.capacity) if bus else (float(p.phantom_units) / p.capacity if running and p.k_on_bus else 0.0)
	var values := [0.62 if running else 0.0, amps, float(p.panel_load()) / p.capacity, 0.5 if running else 0.0,
		float(p.feeder_load("A")) / p.capacity, float(p.feeder_load("B")) / p.capacity]
	for i in _dials.size():
		_dials[i].lit = bus   # the meter lamps hang on the main bus
		_dials[i].value = values[i]
		_dials[i].jitter = 0.015 if running else 0.0
	var ids := p.ids()
	for i in _lamps.size():
		var lit := i < ids.size() and shown_powered(ids[i])
		_lamps[i].emission_energy_multiplier = 2.6 if lit else 0.0


## The toggles under the lamps flip with their loads; the main breaker handle drops when the
## breaker trips and goes back up when it is reset. Each one sounds where it is, on the frame it
## hits its stop (they used to sound on the press, before anything on the panel had moved).
func _animate_switches(p: PowerGrid, delta: float) -> void:
	var ids := p.ids()
	_was_switched.resize(_switches.size())
	if _clicked.size() != _switches.size():
		_clicked.resize(_switches.size())
		_clicked.fill(true)
		_shown_switched.resize(_switches.size())
	for i in _switches.size():
		var on := i < ids.size() and p.is_switched(ids[i])
		var to := SWITCH_ON if on else 0.0
		var landed := _throw(_switches[i], to, delta, TOGGLE_SNAP, true, not _switches_known)
		if not _switches_known or _switches[i] == null:
			_shown_switched[i] = on
		if on != _was_switched[i]:
			_clicked[i] = not _switches_known
			if focused:
				reach("left", _switches[i], 0.6)
		_was_switched[i] = on
		if not _clicked[i] and landed:
			_clicked[i] = true
			_shown_switched[i] = on   # its lamp, and what it feeds, follow it now
			# (a slightly different pitch each: toggles landing together do not phase into one loud click)
			AudioDirector.play_at("relay", grip_point(_switches[i]), self, -6.0, (1.0 if on else 0.85) * randf_range(0.96, 1.04))
	if focused and p.breaker_ok and not _was_ok:
		reach("left", _main_lever, 0.8)
	var lever_to := 0.0 if p.breaker_ok else LEVER_TRIPPED
	# tripped, its spring throws it down; reset, the hand pushes it home
	var lever_landed := _throw(_main_lever, lever_to, delta, LEVER_PUSH if p.breaker_ok else LEVER_SNAP, not p.breaker_ok, not _switches_known)
	if not _switches_known:
		_shown_ok = p.breaker_ok
	if p.breaker_ok != _was_ok:
		_lever_clicked = not _switches_known
	# a handle that never gets there (its console not drawn) still lets the station follow
	_lag = _lag + delta if _shown_ok != p.breaker_ok else 0.0
	if _lag > LAG_MAX or _main_lever == null:
		_lever_clicked = true
		_land_breaker(p.breaker_ok)
	if not _lever_clicked and lever_landed:
		_lever_clicked = true   # tripped: it slams down (the cabinet thuds with it); reset: it clacks home
		var at := grip_point(_main_lever)
		AudioDirector.play_at("breaker", at, self, 0.0 if not p.breaker_ok else -2.0, 0.8 if not p.breaker_ok else 1.0)
		if not p.breaker_ok:
			AudioDirector.play_at("thunk", at, self, -4.0, 0.8)
		_land_breaker(p.breaker_ok)
	_was_ok = p.breaker_ok
	_switches_known = true


## The breaker handle has landed (tripped or home): from now on the station shows it.
func _land_breaker(ok: bool) -> void:
	_lag = 0.0
	if ok != _shown_ok:
		_shown_ok = ok
		breaker_landed.emit(ok)


## Moves an articulated part to `to` the way a real one goes, and says on which frame it gets there
## (its sound and what it switches go on that frame, not before). `snap`: thrown by a spring, it
## gathers speed all the way, stops dead on its stop and rebounds a little; otherwise pushed by hand,
## it eases in and out. (It used to approach exponentially: off at full speed, and never quite there,
## so the click sounded with the handle still moving.) `instant`: put it there (a loaded panel).
static func _throw(pivot: Node3D, to: float, delta: float, seconds: float, snap: bool, instant: bool = false) -> bool:
	if pivot == null:
		return false
	if instant or not pivot.has_meta("throw_to"):
		pivot.set_meta("throw_to", to)
		pivot.set_meta("throw_from", to)
		pivot.set_meta("throw_t", 99.0)
		drive_joint(pivot, to, 1.0, 1.0e6)
		return false
	if float(pivot.get_meta("throw_to")) != to:   # sent somewhere new: from where it is now
		pivot.set_meta("throw_to", to)
		pivot.set_meta("throw_from", float(pivot.get_meta("angle", 0.0)))
		pivot.set_meta("throw_t", 0.0)
		pivot.set_meta("throw_snap", snap)
	var from := float(pivot.get_meta("throw_from"))
	var t := float(pivot.get_meta("throw_t"))
	snap = bool(pivot.get_meta("throw_snap", snap))
	var landed := t < seconds and t + delta >= seconds
	t += delta
	pivot.set_meta("throw_t", t)
	var u := clampf(t / seconds, 0.0, 1.0)
	# pushed: the hand takes it to its spring's centre against the spring, then it snaps over onto
	# its stop (it eased onto its stop and clacked on nothing)
	var k := u * u if snap else (OVER_CENTRE * smoothstep(0.0, 1.0, u / OVER_CENTRE) if u < OVER_CENTRE \
		else OVER_CENTRE + (1.0 - OVER_CENTRE) * pow((u - OVER_CENTRE) / (1.0 - OVER_CENTRE), 2.0))
	var value := lerpf(from, to, k)
	var back := (t - seconds) / REBOUND_TIME
	if landed:
		value = to   # the frame it lands, it is on its stop
	elif back > 0.0 and back < 1.0:   # then off it a little and back onto it, twice, dying away
		var hop := back / 0.62 if back < 0.62 else (back - 0.62) / 0.38
		value = to - (to - from) * REBOUND * sin(PI * hop) * (1.0 if back < 0.62 else 0.33)
	drive_joint(pivot, value, 1.0, 1.0e6)
	return landed
