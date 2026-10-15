class_name FieldControl
extends Console
## Remote relays in the radio room (playtest 1: three walks to the power room just to press a gate
## or the elevator were dead time). Same loads and budget as the power room; shedding other loads
## and resetting the breaker still happen there.
##
## The remote substations' line (data/locks.json "field_link") is on the screen every night: NO LINK
## before night three, the relays themselves on night three, and after it LINK LOST with the
## relays' last reading as night three left them (its facts carried in the persistent world).

const LOADS := ["gate_deck", "gate_walkway", "elevator", "pump", "sg_n2"]
## Chapter 2 has no field relays: the city link (feeder B) is what can be shed from here.
const CITY_LINK := ["cam01", "cam02", "cam03"]

var _rows: VBoxContainer
var _load_rows: LoadRows
var _free: Label
var _breaker: Label
var _relay_state: Label   # chapter 3: what the remote substations and the hospital gate report
var _remote: Button       # other nights: the remote substations' line, not linked (pressing says why)


func _build() -> void:
	# A monitor on top of an electrical cabinet (both CC0, Poly Haven).
	var cabinet := Kit.scene("utility_box_02").instantiate() as Node3D
	add_child(cabinet)
	align_model(cabinet, -0.22, 0.0)
	var screen := add_tv(Vector3(0, 1.12, -0.12))
	add_reading_zoom(screen, 20.0)   # its rows read ~14 px from the focus view
	add_blocker(Vector3(0.92, 1.55, 0.45), Vector3(0, 0.77, 0))
	add_interactable("console.field", Vector3(0.9, 0.6, 0.4), Vector3(0, 1.25, 0.2))
	focus.transform = Transform3D(Basis(), screen.position + Vector3(0, 0.03, 0.42)).looking_at(screen.position, Vector3.UP)
	var root := UiTheme.screen_root(screens[0].viewport)
	var title := UiTheme.label(tr("field.title"), 24, UiTheme.PHOSPHOR_DIM)
	title.position = Vector2(14, 6)
	root.add_child(title)
	_free = UiTheme.label("", 30)
	_free.position = Vector2(14, 36)
	root.add_child(_free)
	_breaker = UiTheme.label("", 22)
	_breaker.position = Vector2(14, 76)
	root.add_child(_breaker)
	_rows = VBoxContainer.new()
	_rows.position = Vector2(10, 112)
	_rows.custom_minimum_size = Vector2(620, 0)
	_rows.add_theme_constant_override("separation", 4)
	root.add_child(_rows)
	var hint := UiTheme.label(tr("field.hint"), 20, UiTheme.PHOSPHOR_DIM)
	hint.position = Vector2(14, 440)
	root.add_child(hint)
	_relay_state = UiTheme.label("", 22)
	_relay_state.position = Vector2(14, 330)
	_relay_state.size = Vector2(612, 100)
	_relay_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_relay_state)
	if Sim.sim.locks.state("field_link") != Locks.OPEN:
		_remote = Button.new()
		_remote.flat = true
		_remote.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_remote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_remote.position = Vector2(10, 326)
		_remote.custom_minimum_size = Vector2(612, 0)
		_remote.size = Vector2(612, 100)
		_remote.add_theme_font_size_override("font_size", 20)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			_remote.add_theme_color_override(c, UiTheme.PHOSPHOR_DIM if c != "font_hover_color" else UiTheme.PHOSPHOR)
		_remote.pressed.connect(func() -> void:
			var station := get_tree().get_first_node_in_group("station") as Station
			if station:
				station.try_lock("field_link", to_global(Vector3(0, 1.0, 0.25))))
		root.add_child(_remote)
		_remote.text = _remote_text(Sim.sim)


## The remote line on a night it is not linked: NO LINK, or LINK LOST and the last reading.
func _remote_text(sim: Simulation) -> String:
	if sim.locks.state("field_link") == Locks.LOCKED:
		return "%s\n%s" % [tr("locks.field.remote"), tr("locks.field.no_link")]
	var world := sim.world
	var reading: Array[String] = []
	if world.fact("tracao.aurora") != null:
		var at := str(world.fact("se07.reclosed_at")) if world.fact("se07.reclosed_at") != null else "02:44"
		reading.append(tr("field.se07_live") % at if str(world.fact("tracao.aurora")) == "ligada" else tr("field.se07_dead"))
	if world.fact("hospital.portao_patio") != null:
		reading.append(tr("field.gate_open") if str(world.fact("hospital.portao_patio")) == "aberto" else tr("field.gate_shut"))
	return "%s\n%s %s" % [tr("locks.field.remote"), tr("locks.field.link_lost"), " · ".join(reading)]


func _refresh(_delta: float) -> void:
	var p := Sim.sim.power
	_free.text = tr("field.free") % [p.free_units(), p.capacity]
	_breaker.text = tr("power.breaker_ok") if p.breaker_ok else tr("power.breaker_tripped")
	if p.reset_refusal() == "locked_out":   # how long before the power room can reset it
		_breaker.text += " · " + tr("power.reset_locked") % PowerConsole.mmss(p.lockout_left)
	_breaker.add_theme_color_override("font_color", UiTheme.PHOSPHOR if p.breaker_ok else UiTheme.ALERT)
	if _load_rows == null:
		var ids := LOADS.filter(func(id: String) -> bool: return p.ids().has(id))
		var relays: Array = Sim.sim.mission_data().get("field_relays", [])
		if not relays.is_empty():   # chapter 3: the substations and the hospital gate
			ids = relays.filter(func(id: String) -> bool: return p.ids().has(id))
		if ids.is_empty():
			ids = CITY_LINK.filter(func(id: String) -> bool: return p.ids().has(id))
		_load_rows = LoadRows.new(_rows, ids)
	_load_rows.refresh(p)
	var world := Sim.sim.world
	if _remote == null and world.fact("tracao.aurora") != null:   # night three: live readings
		var live := str(world.fact("tracao.aurora")) == "ligada"
		var closed_at := str(world.fact("se07.reclosed_at")) if world.fact("se07.reclosed_at") != null else "02:44"
		_relay_state.text = "%s\n%s" % [(tr("field.se07_live") % closed_at) if live else tr("field.se07_dead"),
			tr("field.gate_open") if str(world.fact("hospital.portao_patio")) == "aberto" else tr("field.gate_shut")]
		_relay_state.add_theme_color_override("font_color", UiTheme.ALERT if live else UiTheme.PHOSPHOR)
