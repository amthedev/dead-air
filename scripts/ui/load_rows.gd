class_name LoadRows
extends RefCounted
## Toggle rows for power loads, shared by the power room and the radio-room field controls.
## Rows are built once and updated in place: rebuilding under the cursor would drop clicks.

var _container: VBoxContainer
var _ids: Array = []
var _buttons: Dictionary = {}   # load id -> Button


func _init(container: VBoxContainer, ids: Array) -> void:
	_container = container
	_ids = ids


func button(id: String) -> Button:
	return _buttons.get(id)


func refresh(power: PowerGrid) -> void:
	if _buttons.is_empty():
		_build(power)
	for id in _ids:
		var row: Button = _buttons[id]
		var def := power.definition(id)
		row.set_pressed_no_signal(power.is_switched(id))
		var note := ""
		if def.has("pulse_seconds"):
			note = tr("power.pulse") % int(def["pulse_seconds"]) if power.pulse_left(id) <= 0.0 else tr("power.pulsing") % int(power.pulse_left(id))
		elif def.has("warmup_seconds") and power.is_switched(id) and power.warmup_left(id) > 0.0:
			note = tr("power.warming") % int(power.warmup_left(id))
		row.text = "%s %-22s %dU  %s" % ["[■]" if power.is_switched(id) else "[ ]", tr(str(def.get("label_key", id))), int(def["units"]), note]


func _build(power: PowerGrid) -> void:
	for id in _ids:
		var load_id: String = id
		var row := Button.new()
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", 22)
		row.custom_minimum_size = Vector2(585, 0)   # leaves room for the scroll bar
		row.toggled.connect(func(on: bool) -> void:
			var result := Sim.intent({"type": "power.switch", "load": load_id, "on": on})
			if result.get("result", "") == "tripped":
				AudioDirector.play_sfx("breaker", 0.0, 0.8)
			else:
				AudioDirector.play_sfx("relay", -6.0))
		_container.add_child(row)
		_buttons[load_id] = row
