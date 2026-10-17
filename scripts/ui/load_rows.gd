class_name LoadRows
extends RefCounted
## Toggle rows for power loads, shared by the power room and the radio-room field controls.
## Rows are built once and updated in place: rebuilding under the cursor would drop clicks.

var _container: VBoxContainer
var _ids: Array = []
var _buttons: Dictionary = {}   # load id -> Button
var _armed: Dictionary = {}     # load id -> msec until which a second press switches it on over capacity
## The relay / breaker heard on a press. A console with real switches turns this off and sounds
## them itself, when each toggle (and the main breaker handle) reaches its stop.
var click: bool = true
const ARM_MS := 3000


func _init(container: VBoxContainer, ids: Array) -> void:
	_container = container
	_ids = ids


func button(id: String) -> Button:
	return _buttons.get(id)


func refresh(power: PowerGrid) -> void:
	if _buttons.is_empty():
		_build(power)
	# The name column as wide as the longest name (in this language): "Quadro + mapa + sensores"
	# ran past a fixed 22 and pushed its units out of line.
	var col := 0
	for id in _ids:
		col = maxi(col, tr(str(power.definition(id).get("label_key", id))).length())
	for id in _ids:
		var row: Button = _buttons[id]
		var def := power.definition(id)
		row.set_pressed_no_signal(power.is_switched(id))
		var note := ""
		if def.has("pulse_seconds"):
			# seconds the player waits, not mission seconds (PowerConsole.real)
			note = tr("power.pulse") % ceili(PowerConsole.real(float(def["pulse_seconds"]))) if power.pulse_left(id) <= 0.0 \
					else tr("power.pulsing") % ceili(PowerConsole.real(power.pulse_left(id)))
		elif def.has("warmup_seconds") and power.is_switched(id) and power.warmup_left(id) > 0.0:
			note = tr("power.warming") % ceili(PowerConsole.real(power.warmup_left(id)))
		if _armed.has(id) and Time.get_ticks_msec() < int(_armed[id]):
			note = tr("power.overload") % [int(def["units"]), maxi(power.free_units(), 0)]
			row.modulate = Color(1.0, 0.55, 0.45)
		else:
			_armed.erase(id)
			row.modulate = Color.WHITE
		row.text = "%s %s %dU  %s" % ["[■]" if power.is_switched(id) else "[ ]", tr(str(def.get("label_key", id))).rpad(col), int(def["units"]), note]


func _build(power: PowerGrid) -> void:
	for id in _ids:
		var load_id: String = id
		var row := Button.new()
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 22)
		row.custom_minimum_size = Vector2(585, 0)   # leaves room for the scroll bar
		row.toggled.connect(func(on: bool) -> void:
			# A load that would overload the generator asks first: the row turns red and says by how
			# much; a second press within three seconds switches it on anyway (and trips the breaker).
			var grid := Sim.sim.power
			if on and grid.breaker_ok and grid.units(load_id) > grid.free_units() and not _armed.has(load_id):
				_armed[load_id] = Time.get_ticks_msec() + ARM_MS
				row.set_pressed_no_signal(false)
				AudioDirector.play_sfx("thunk", -10.0, 1.3)
				return
			_armed.erase(load_id)
			var result := Sim.intent({"type": "power.switch", "load": load_id, "on": on})
			if not click:
				return
			if result.get("result", "") == "tripped":
				AudioDirector.play_sfx("breaker", 0.0, 0.8)
			else:
				AudioDirector.play_sfx("relay", -6.0))
		_container.add_child(row)
		_buttons[load_id] = row
