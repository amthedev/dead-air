class_name SensorPanel
extends Console
## Bridge sensors (MISSION_01 §5): VS-N1 vibration on pier P2 (noise while the tunnel pump runs)
## and SG-N2 strain gauge on the walkway (2 U, 4 min warm-up). Reading a value records it.

const MODEL := preload("res://assets/models/station/sensor_panel.glb")

var _vs: Label
var _vs_state: Label
var _sg: Label
var _sg_state: Label
var _graph: Line2D
var _read_timer: float = 0.0
var _dials: Array[Gauge] = []


func _build() -> void:
	power_load = "board"
	var model := instance_model(MODEL)
	var o := align_model(model, -0.12, 1.15)
	add_interactable("console.sensors", Vector3(0.9, 0.6, 0.3), Vector3(0, 1.45, 0.15))
	var screen := fit_screen_flat(model, Vector2(-0.279 + o.x, 1.598), Vector2(0.145, 0.109), Vector2i(640, 480))
	# The two big dials read VS-N1 and SG-N2; the small one the panel's own supply.
	var verts := _local_vertices(model)
	# Measured on the raw model (dev/capture --front), which is imported at ×1.8.
	for x in [-0.013, 0.212]:
		_dials.append(add_gauge(verts, Vector2(x + o.x, 0.454 + o.y), Vector2(0.155, 0.155), Gauge.Style.ROUND))
	_dials.append(add_gauge(verts, Vector2(0.356 + o.x, 0.466 + o.y), Vector2(0.06, 0.044), Gauge.Style.VU))
	screen.set_corner_radius(0.1)
	focus.transform = Transform3D(Basis(), screen.position + screen.transform.basis.z * 0.2).looking_at(screen.position, Vector3.UP)
	var root := UiTheme.screen_root(screens[0].viewport)
	root.add_child(_at(UiTheme.label(tr("sensors.title"), 24, UiTheme.PHOSPHOR_DIM), Vector2(16, 8)))
	root.add_child(_at(UiTheme.label(tr("sensors.vs"), 26), Vector2(16, 46)))
	_vs = _at(UiTheme.label("", 52), Vector2(16, 76))
	root.add_child(_vs)
	_vs_state = _at(UiTheme.label("", 24), Vector2(16, 136))
	root.add_child(_vs_state)
	_graph = Line2D.new()
	_graph.width = 2.0
	_graph.default_color = UiTheme.PHOSPHOR
	_graph.position = Vector2(330, 60)
	root.add_child(_graph)
	root.add_child(_at(UiTheme.label(tr("sensors.sg"), 26), Vector2(16, 250)))
	_sg = _at(UiTheme.label("", 52), Vector2(16, 280))
	root.add_child(_sg)
	_sg_state = _at(UiTheme.label("", 24), Vector2(16, 340))
	root.add_child(_sg_state)
	root.add_child(_at(UiTheme.label(tr("sensors.note"), 20, UiTheme.PHOSPHOR_DIM), Vector2(16, 430)))


func _at(c: Control, pos: Vector2) -> Control:
	c.position = pos
	return c


func _refresh(delta: float) -> void:
	var sim := Sim.sim
	var t := Time.get_ticks_msec() / 1000.0
	var pump := sim.power.is_powered("pump")
	var points := PackedVector2Array()
	for i in 60:
		var x := float(i) * 4.8
		var y := 0.0
		if pump:
			y = randf_range(-55.0, 55.0)
		else:
			y = sin(i * 0.9 + t * 9.0) * 26.0 + sin(i * 0.31 + t * 2.0) * 14.0
		points.append(Vector2(x, 70.0 + y))
	_graph.points = points
	if sim.eco_active:
		_vs.text = "--.-"
		_vs_state.text = tr("sensors.no_link")
	elif pump:
		_vs.text = "~~.~ mm/s"
		_vs_state.text = tr("sensors.noise")
		_vs_state.add_theme_color_override("font_color", UiTheme.AMBER)
	else:
		_vs.text = "%.1f mm/s" % (4.1 + sin(t * 1.7) * 0.15)
		_vs_state.text = tr("sensors.over_limit")
		_vs_state.add_theme_color_override("font_color", UiTheme.ALERT)
	if not sim.power.is_powered("sg_n2"):
		_sg.text = "---"
		_sg_state.text = tr("sensors.sg_off")
	elif not sim.power.is_ready("sg_n2"):
		var left := int(sim.power.warmup_left("sg_n2"))
		_sg.text = "%d:%02d" % [left / 60, left % 60]
		_sg_state.text = tr("sensors.warming")
	else:
		_sg.text = "%d%%" % (12 + int(sin(t) * 1.0))
		_sg_state.text = tr("sensors.sg_normal")
	var link := not sim.eco_active and sim.power.is_powered("board")
	_dials[0].value = (0.9 if pump else 0.82 + sin(t * 1.7) * 0.03) if link else 0.0
	_dials[0].jitter = 0.08 if pump and link else 0.01
	_dials[1].value = 0.12 + sin(t) * 0.01 if link and sim.power.is_ready("sg_n2") else 0.0
	_dials[2].value = 0.6 if sim.power.is_powered("board") else 0.0
	for d in _dials:
		d.lit = sim.power.is_powered("board")
	# Two seconds of attention record whatever is readable.
	_read_timer = _read_timer + delta if focused else 0.0
	if _read_timer > 2.0:
		for id in ["S03", "S04"]:
			if not sim.signals.is_discovered(id) and sim.is_available(id):
				Sim.intent({"type": "signal.observe", "id": id})
