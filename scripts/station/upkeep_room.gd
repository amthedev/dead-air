class_name UpkeepRoom
extends Node3D
## The power room's upkeep, done with the body (Allan, 20/10: "nem tem animação abastecendo o gerador,
## nem trocando filtro"; "o galão acaba"). The rules are Upkeep's (the week's counted cans, the can in
## the hand, the log, the TURNO 213 can, the refuel by nobody, the filter out); this is the room they
## happen in and the hands that do them:
##
## - The week's cans stand by the door in stacks of two on low wooden pallets along the wall (5 stacks
##   west of the door, 4 east): what is left is what stands there. A bottom can is free once the one
##   on it has gone (every handle open from above: no shelf over a can for the hand to go through). A can is picked off a shelf (his Meshy "bend over, pick up"),
##   carried in the right fist (the "carry water bucket" walk: slow, the left arm out for the weight,
##   no flashlight — it lives in that fist), poured into the day tank by the generator (his pouring
##   clip, the can held in both hands and tipped over the tank's funnel: the diesel runs, glugs, and
##   the tank's sight glass rises), and the empty one set down where he stands. A full can can go back
##   on a shelf, an empty one be picked up again. With the racks bare, the old drum's tap gives its
##   last dregs into the empty can he crouches with under it (slow, in the dark, his back to the door).
## - The ventilation's filter comes out of its housing in both hands, is beaten clean (three hard
##   downward shakes: each sudden stop throws its dust off) and pushed back in. While it is out the fan
##   stands and the duct behind is open: something breathes in it.
## - The diesel log hangs on a nail by the racks: every can, at its time, in his hand. One night it has
##   a line he never wrote. One night the racks hold one can too many.
##
## Every pose is one of his Meshy clips; the code moves him to where his hands reach the work (a
## console's glide), puts the object in his hands when they get to it, and lets go when the clip lets
## go. Nothing happens before its cause: the diesel is in the tank when the can has emptied, the
## filter is clean when it has been beaten.

signal job_finished(kind: String)

const ROOM := AABB(Vector3(-10.8, -0.5, 1.45), Vector3(6.1, 3.5, 5.9))   # the power room (the ghost waits for it to be empty)
const CAN_MODEL := "metal_jerrycan_green"
## The pallets against the south wall (its face at z 1.45), either side of the door: the stacks start
## at x0 and step CAN_STEP east, their middles at RACK_Z; a stack is two cans, one on the other.
const RACKS := [{"x0": -10.2, "n": 5}, {"x0": -6.13, "n": 4}]   # (the east one clear of the extinguisher by the door)
const PALLET_H := 0.10
const RACK_Z := 1.66
const CAN_STEP := 0.4
const RACK_DEPTH := 0.36
const DAY_TANK := Vector3(-9.70, 0.0, 6.25)   # between the drums and the generator, piped to it
const TANK_R := 0.22
const TANK_H := 0.80
const FUNNEL_TOP := 0.9
const FUNNEL_R := 0.15   # a wide fuel funnel: the diesel lands in it from wherever the spout is over it
const FILTER_AT := Vector3(-10.84, 1.55, 5.62)   # the housing on the west wall (face at -10.78)
const FILTER_SIZE := Vector3(0.05, 0.43, 0.50)   # (deep, tall, wide)
const FILTER_FACE_X := -10.805                   # the filter's middle sitting in its housing (its face flush with the frame's)
const CAN213_AT := Vector3(-8.3, 0.0, 2.05)     # on the floor at the west rack's end, off its line
const DRUM_TAP := Vector3(-10.4, 0.56, 5.97)     # the front drum's tap, on its face towards the room
const DREGS_REACH := 0.59                         # the fist this far ahead of his feet, crouched at the floor
const DREGS_WAIT := 6.0                           # seconds crouched while it runs
const LOG_AT := Vector3(-8.75, 1.42, 1.462)       # the clipboard on its nail, between the west rack and the door
## His clips' timing (dev/upkeep_shot measures them): the pick-up clip's hand comes forward level with
## a waist-high shelf at PICK_TOP_AT and reaches the floor at PICK_LOW; at PICK_END it hangs again.
const PICK_TOP_FROM := 2.15
const PICK_LOW := 1.6
const PICK_END := 6.4
## The clip goes on to lift the can to his chest and look at it: a can is not looked at. Taken, it is
## let hang once lifted clear (PICK_RISE_END, blended into carrying it); set down, the clip is played
## back from where the hand is ahead at his waist (DOWN_FROM), not from that look.
const PICK_RISE_END := 3.0
const DOWN_FROM := 2.3
const DOWN_PACE := -0.7
## Where the right fist is, off his feet, at the moment it reaches a shelf's can (his right, ahead):
const REACH_TOP := Vector2(0.31, 0.44)
const REACH_LOW := Vector2(0.17, 0.40)
## The pouring clip: lifts to the chest, tips forward, holds still while it empties, back, down.
const POUR_TIP := Vector2(1.0, 2.6)
const POUR_HOLD := Vector2(2.6, 6.6)
const POUR_BACK := Vector2(6.6, 7.4)
const POUR_END := 8.1
const POUR_SLOW := 0.4            # the hold at this pace: the can runs out over ~10 s, his back to the room
const POUR_TILT := deg_to_rad(105.0)
const HOLD_MID := Vector3(0.38, 1.17, 0.35)    # the hands' middle in the hold, off his feet (right, up, ahead; measured in the game)
## The filter clip: hands on the filter's frame at the housing, three hard shakes down, pushed back in.
const FILTER_GRAB := 0.45
const FILTER_IN := 6.85
const FILTER_END := 9.9
const FILTER_REACH := 0.385       # his feet this far from the filter's face (the grab and the push split the 12 cm)
## The three shakes' sudden stops in his clip (seconds; measured: the hands' downward swing ends there).
const SHAKES := [2.12, 3.32, 5.15]

var station: Station
var _set: Node3D   # (the pieces stand in the station itself, each its own object: the world's QA judges each one)
var player: Player:   # (the station builds him after the room: asked for when needed)
	get:
		return station.player if station else null
var _slots: Array = []            # each: {"pos": Vector3 (handle-less base), "shelf": int, "can": Node3D or null, "area": Interactable}
var _can_box := AABB()            # the can model's bounds (its own space; origin at its base)
var _cap_local := Vector3.ZERO    # its spout cap's middle (own space)
var _held: Node3D                 # the can in his hands (one object: every camera, and its shadow)
var _held_kind := ""
var _can213: Node3D
var _area213: Interactable
var _tank_area: Interactable
var _glass_fluid: MeshInstance3D
var _glass_level := -1.0
var _stream: MeshInstance3D
var _filter: Node3D
var _filter_media: StandardMaterial3D
var _filter_area: Interactable
var _duct: AudioStreamPlayer3D
var _dust: GPUParticles3D
var _log_area: Interactable
var _dregs_area: Interactable
var _job := ""                    # "take" | "put" | "pour" | "drop" | "filter" | "dregs" | ""
var _job_slot := -1
var _attached := false
var _released := false
var _attach_t := 0.0
var _rest: Transform3D            # where the can stood before the hand took it
var _pour_from := 0.0
var _pour_to := 0.0
var _shake_v := 0.0
var _shakes := 0
var _prev_mid := Vector3.ZERO
var _filter_level0 := 0.0
var _swing := Vector2.ZERO        # the hanging can's swing (x: forward, y: sideways), radians
var _swing_v := Vector2.ZERO
var _prev_fist := Vector3.ZERO
var _slosh_t := 0.0
var _outside := 0.0               # seconds nobody has been in the power room (the ghost refuel waits for it)
var _dropped: Array[Node3D] = []   # empty cans set down this night (each can be picked up again)
var _job_can: Node3D               # the dropped can being picked up


func setup(p_station: Station) -> void:
	station = p_station
	_set = station
	var probe := Kit.place(_set, CAN_MODEL, Vector3.ZERO)
	_can_box = _bounds(probe)
	for mi: MeshInstance3D in probe.find_children("*cap*", "MeshInstance3D", true, false):
		_cap_local = (probe.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb().get_center()
	probe.queue_free()
	_build_racks()
	_build_day_tank()
	_build_filter()
	_build_drum_tap()
	_build_log()
	refresh()
	if Sim.sim:
		Sim.sim.upkeep.ghost_refuelled.connect(_on_ghost)


# ---------------------------------------------------------------- the room

func _build_racks() -> void:
	var b := StationBuilder
	var wood := b.surface("furniture")
	var dark := b.paint(Color(0.2, 0.15, 0.1), 0.85)
	var can_h := _can_box.end.y
	for rack: Dictionary in RACKS:
		var n := int(rack["n"])
		var x0 := float(rack["x0"]) - CAN_STEP * 0.5 - 0.02
		var w := CAN_STEP * n + 0.04
		var mid := Vector3(x0 + w * 0.5, 0, RACK_Z)
		# a low pallet: top boards over three runners
		for k in 5:
			b.box(_set, Vector3(w, 0.022, 0.06), mid + Vector3(0, PALLET_H - 0.011, -RACK_DEPTH * 0.5 + 0.03 + k * (RACK_DEPTH - 0.06) / 4.0), wood).set_meta("qa", "prop")
		for k in 3:
			b.box(_set, Vector3(w, PALLET_H - 0.022, 0.07), mid + Vector3(0, (PALLET_H - 0.022) * 0.5, -RACK_DEPTH * 0.5 + 0.035 + k * (RACK_DEPTH - 0.07) * 0.5), dark).set_meta("qa", "prop")
		var body := StaticBody3D.new()   # (he stops at the stacks; their handles are reached from above)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, PALLET_H + can_h * 2.0, 0.16)   # (the back of the stacks: his capsule is fatter than his belly, he stands as close as a man does)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(mid.x, (PALLET_H + can_h * 2.0) * 0.5, RACK_Z - RACK_DEPTH * 0.5 + 0.08)
		add_child(body)
		for level in 2:
			for i in n:
				var at := Vector3(float(rack["x0"]) + i * CAN_STEP, PALLET_H + level * can_h, RACK_Z)
				var area := Interactable.new("upkeep.take", Vector3(0.36, can_h, 0.3))
				area.position = at + Vector3(0, can_h * 0.5, 0)
				add_child(area)
				var slot := {"pos": at, "shelf": level, "can": null, "area": area, "below": -1}
				var idx := _slots.size()
				if level == 1:
					slot["below"] = idx - n   # (the can it stands on)
					_slots[idx - n]["above"] = idx
				area.used.connect(func(_p: Node) -> void: _use_slot(idx))
				_slots.append(slot)
	# The TURNO 213 can: on the floor at the west rack's end, a little off the line of the others.
	_area213 = Interactable.new("upkeep.take213", Vector3(0.4, 0.55, 0.36))
	_area213.position = CAN213_AT + Vector3(0, 0.27, 0)
	add_child(_area213)
	_area213.used.connect(func(_p: Node) -> void: _take(-1))


## Cans on the racks as the stock stands (bottom shelves first, west before east), the TURNO 213 can
## if it is there, and each slot's prompt for what his hands hold.
func refresh() -> void:
	if Sim.sim == null:
		return
	var up := Sim.sim.upkeep
	var want := clampi(up.cans, 0, _slots.size())
	var order := _fill_order()
	var have := 0
	for i in order:
		if _slots[i]["can"] != null:
			have += 1
	# Too many standing (a can gone: taken, or by nobody): the top-most, east-most go first.
	for k in range(order.size() - 1, -1, -1):
		if have <= want:
			break
		var s: Dictionary = _slots[order[k]]
		if s["can"] != null and _job_slot != order[k]:
			(s["can"] as Node3D).queue_free()
			s["can"] = null
			have -= 1
	for i in order:   # too few (a load, a can put back): from the bottom up
		if have >= want:
			break
		var s: Dictionary = _slots[i]
		if s["can"] == null:
			s["can"] = _can_at(s["pos"], 0.0)
			have += 1
	var hands := up.held
	for s: Dictionary in _slots:
		var area := s["area"] as Interactable
		var above := int(s.get("above", -1))
		var below := int(s.get("below", -1))
		var covered := above >= 0 and _slots[above]["can"] != null
		var footed := below < 0 or _slots[below]["can"] != null
		if s["can"] != null:
			area.prompt_key = "upkeep.take"
			area.enabled = hands == "" and _job == "" and not covered
		else:
			area.prompt_key = "upkeep.put_back"
			area.enabled = hands == Upkeep.FULL and _job == "" and footed and not covered
		area.visible = area.enabled
	if up.can213 == "here" and _can213 == null:
		_can213 = _can_at(CAN213_AT, 23.0)
		_tag(_can213)
	elif up.can213 != "here" and _can213 != null and _job_slot != -1:
		_can213.queue_free()
		_can213 = null
	_area213.enabled = up.can213 == "here" and hands == "" and _job == ""
	_area213.visible = _area213.enabled
	if _tank_area:
		_tank_area.prompt_key = "upkeep.pour" if hands in [Upkeep.FULL, Upkeep.DARK, Upkeep.DREGS, Upkeep.HOLLOW] else "upkeep.tank"
		_tank_area.enabled = _job == ""
	if _filter_area:
		_filter_area.enabled = hands == "" and _job == "" and not up.filter_out
	if _dregs_area:
		_dregs_area.enabled = hands == Upkeep.EMPTY and _job == ""
	for can in _dropped:
		if is_instance_valid(can):
			var a := can.get_node_or_null("Pick") as Interactable
			if a:
				a.enabled = hands == "" and _job == ""
	_set_media(up.filter)


## The slots, bottom shelf first, west rack before east: the order cans stand in.
func _fill_order() -> Array:
	var out := []
	for shelf in 2:
		for i in _slots.size():
			if int(_slots[i]["shelf"]) == shelf:
				out.append(i)
	return out


func _can_at(pos: Vector3, yaw: float) -> Node3D:
	var can := Kit.place(_set, CAN_MODEL, pos, yaw)
	can.set_meta("qa", "prop")
	return can


## A paper tag on the can's handle, in his hand: TURNO 213.
func _tag(can: Node3D) -> void:
	var tag := Label3D.new()
	tag.text = tr("upkeep.tag213")
	tag.font = UiTheme.mono()
	tag.font_size = 22
	tag.pixel_size = 0.0011
	tag.modulate = Color(0.12, 0.11, 0.1)
	tag.outline_size = 0
	var paper := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.035)
	paper.mesh = q
	paper.material_override = StationBuilder.paint(UiTheme.PAPER.darkened(0.25), 0.95)
	paper.position = Vector3(_can_box.get_center().x, _can_box.end.y - 0.07, _can_box.end.z + 0.004)
	paper.rotation_degrees.z = -9.0
	can.add_child(paper)
	tag.position = Vector3(0, 0, 0.002)
	paper.add_child(tag)


func _build_day_tank() -> void:
	var b := StationBuilder
	var steel := b.paint(Color(0.34, 0.33, 0.27), 0.6, 0.45)
	var tank := b.cylinder(_set, TANK_R, TANK_H + 0.06, DAY_TANK + Vector3(0, (TANK_H + 0.06) * 0.5, 0), Vector3.ZERO, steel)
	tank.name = "DayTank"
	tank.set_meta("qa", "prop")
	var funnel_at := DAY_TANK + Vector3(0, TANK_H + 0.06, -0.10)   # on the top, towards the room
	b.cylinder(_set, 0.035, 0.05, funnel_at + Vector3(0, 0.025, 0), Vector3.ZERO, steel)
	var funnel := b.cylinder(_set, FUNNEL_R, 0.035, funnel_at + Vector3(0, 0.07, 0), Vector3.ZERO, steel)
	funnel.set_meta("qa", "prop")
	var mouth := b.cylinder(_set, FUNNEL_R - 0.012, 0.002, funnel_at + Vector3(0, 0.088, 0), Vector3.ZERO, b.paint(Color(0.02, 0.02, 0.018), 0.4, 0.2))
	mouth.name = "FunnelMouth"
	b.stencil(self, "upkeep.sign.diesel", DAY_TANK + Vector3(0, 0.55, -TANK_R - 0.004), Vector3(0, 0, -1), 22)
	# The pipe to the engine, low along the floor.
	b.box(_set, Vector3(0.22, 0.03, 0.03), DAY_TANK + Vector3(TANK_R + 0.09, 0.12, 0.05), steel)
	# Its sight glass: a glass tube on the face towards the room with the diesel standing in it.
	var glass_at := DAY_TANK + Vector3(0.11, 0.0, -TANK_R + 0.005)
	for y in [0.12, TANK_H - 0.02]:
		b.box(_set, Vector3(0.03, 0.025, 0.04), glass_at + Vector3(0, y, -0.01), steel)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.8, 0.85, 0.8, 0.18)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.05
	var tube := b.cylinder(_set, 0.011, TANK_H - 0.14, glass_at + Vector3(0, (TANK_H + 0.1) * 0.5, -0.025), Vector3.ZERO, glass_mat)
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fluid := StandardMaterial3D.new()
	fluid.albedo_color = Color(0.42, 0.28, 0.08)
	fluid.roughness = 0.2
	fluid.emission_enabled = true   # (diesel in glass catches what light there is)
	fluid.emission = Color(0.12, 0.07, 0.01)
	_glass_fluid = b.cylinder(_set, 0.008, 1.0, glass_at + Vector3(0, 0.13, -0.025), Vector3.ZERO, fluid)
	_glass_fluid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = TANK_R + 0.02
	cyl.height = TANK_H + 0.15
	shape.shape = cyl
	body.add_child(shape)
	body.position = DAY_TANK + Vector3(0, (TANK_H + 0.15) * 0.5, 0)
	add_child(body)
	_tank_area = Interactable.new("upkeep.tank", Vector3(0.6, 1.0, 0.6))
	_tank_area.position = DAY_TANK + Vector3(0, 0.6, -0.05)
	add_child(_tank_area)
	_tank_area.used.connect(func(_p: Node) -> void: _use_tank())
	# The diesel's stream out of the can's spout, drawn while it runs.
	_stream = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.009
	c.bottom_radius = 0.006
	c.height = 1.0
	c.radial_segments = 8
	_stream.mesh = c
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.5, 0.33, 0.08, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.1
	_stream.material_override = sm
	_stream.visible = false
	_stream.top_level = true
	add_child(_stream)


## The diesel standing in the sight glass, eased towards `fuel` (%).
func _show_level(fuel: float, delta: float = -1.0) -> void:
	var want := clampf(fuel / 100.0, 0.0, 1.0)
	_glass_level = want if delta < 0.0 or _glass_level < 0.0 else move_toward(_glass_level, want, delta * 0.25)
	var h := maxf(0.002, (TANK_H - 0.16) * _glass_level)
	_glass_fluid.scale = Vector3(1, h, 1)
	var base := DAY_TANK + Vector3(0.11, 0.13, -TANK_R - 0.02)
	_glass_fluid.position = base + Vector3(0, h * 0.5, 0)


func _build_filter() -> void:
	var b := StationBuilder
	var sheet := b.paint(Color(0.32, 0.35, 0.31), 0.6, 0.3)
	# An open frame on the wall round the filter's slot, the duct dark behind it.
	var duct := b.box(_set, Vector3(0.01, 0.55, 0.62), FILTER_AT + Vector3(-0.055, 0, 0), b.paint(Color(0.015, 0.015, 0.014), 0.95, 0.0))
	duct.name = "FilterGrille"
	for y in [0.245, -0.245]:   # top and bottom (12 cm deep, the slot between)
		b.box(_set, Vector3(0.12, 0.06, 0.62), FILTER_AT + Vector3(0, y, 0), sheet).name = "FilterHousing"
	for z in [0.28, -0.28]:
		b.box(_set, Vector3(0.12, 0.43, 0.06), FILTER_AT + Vector3(0, 0, z), sheet)
	for k in 3:   # the duct's vanes, glimpsed behind the paper
		var vane := b.box(_set, Vector3(0.05, 0.008, 0.48), FILTER_AT + Vector3(-0.03, -0.12 + k * 0.12, 0), b.paint(Color(0.05, 0.05, 0.045), 0.8, 0.3))
		vane.rotation_degrees.z = 35.0
	b.stencil(self, "upkeep.sign.filter", Vector3(-10.885, FILTER_AT.y + 0.37, FILTER_AT.z), Vector3(1, 0, 0), 32)
	# The filter: a galvanised frame round pleated paper, its pleats running top to bottom.
	_filter = Node3D.new()
	_filter.name = "Filter"
	_filter.top_level = true
	_set.add_child(_filter)
	var frame := b.paint(Color(0.55, 0.56, 0.54), 0.45, 0.7)
	var w := FILTER_SIZE.z
	var h := FILTER_SIZE.y
	var d := FILTER_SIZE.x
	for y in [h * 0.5 - 0.012, -h * 0.5 + 0.012]:
		b.box(_filter, Vector3(d, 0.024, w), Vector3(0, y, 0), frame)
	for z in [w * 0.5 - 0.012, -w * 0.5 + 0.012]:
		b.box(_filter, Vector3(d, h, 0.024), Vector3(0, 0, z), frame)
	_filter_media = StandardMaterial3D.new()
	_filter_media.roughness = 0.95
	var pleats := 18
	for i in pleats:   # zig-zag pleats: thin slabs tipped alternately
		var z := -w * 0.5 + 0.024 + (w - 0.048) * (i + 0.5) / pleats
		var slab := b.box(_filter, Vector3(d * 0.9, h - 0.05, 0.004), Vector3(0, 0, z), _filter_media)
		slab.rotation_degrees.y = 55.0 if i % 2 == 0 else -55.0
	_filter.global_transform = _filter_home()
	_filter_area = Interactable.new("upkeep.filter_take", Vector3(0.3, 0.6, 0.7))
	_filter_area.position = FILTER_AT + Vector3(0.22, 0, 0)
	add_child(_filter_area)
	_filter_area.used.connect(func(_p: Node) -> void: _start_filter())
	_duct = AudioStreamPlayer3D.new()
	_duct.stream = AudioDirector.stream("breath")
	_duct.bus = "SFX"
	_duct.volume_db = -12.0
	_duct.unit_size = 1.2
	_duct.attenuation_filter_cutoff_hz = 1700.0   # (from inside the duct)
	_duct.position = FILTER_AT + Vector3(-0.02, 0, 0)
	add_child(_duct)
	_dust = GPUParticles3D.new()
	_dust.one_shot = true
	_dust.emitting = false
	_dust.amount = 420
	_dust.lifetime = 2.6
	_dust.explosiveness = 0.92
	_dust.top_level = true
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.03, 0.2, 0.24)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, -0.35, 0)   # (dust: it hangs and drifts down)
	pm.damping_min = 1.2
	pm.damping_max = 2.4
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.36, 0.33, 0.29, 0.35))
	ramp.set_color(1, Color(0.36, 0.33, 0.29, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	_dust.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.018)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.roughness = 1.0
	var puff := GradientTexture2D.new()   # (a soft round speck, not a square)
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = soft
	puff.width = 32
	puff.height = 32
	dm.albedo_texture = puff
	quad.material = dm
	_dust.draw_pass_1 = quad
	add_child(_dust)


## Where the filter sits in its housing, its face to the room.
func _filter_home() -> Transform3D:
	return Transform3D(Basis(), Vector3(FILTER_FACE_X, FILTER_AT.y, FILTER_AT.z))


## The paper greys and blackens as it clogs (100 clean … 0 choked).
func _set_media(level: float) -> void:
	if _filter_media:
		var k := clampf(1.0 - level / 100.0, 0.0, 1.0)
		_filter_media.albedo_color = Color(0.6, 0.56, 0.47).lerp(Color(0.09, 0.08, 0.07), k)   # (beaten clean is not new: a dusty beige)


func _build_drum_tap() -> void:
	var b := StationBuilder
	var brass := b.paint(Color(0.45, 0.36, 0.2), 0.45, 0.8)
	b.box(_set, Vector3(0.03, 0.03, 0.07), DRUM_TAP + Vector3(0, 0, -0.02), brass)   # (out of the drum's face)
	b.box(_set, Vector3(0.012, 0.04, 0.012), DRUM_TAP + Vector3(0, -0.03, -0.05), brass)
	b.box(_set, Vector3(0.05, 0.01, 0.01), DRUM_TAP + Vector3(0, 0.025, -0.02), brass)   # its little lever
	_dregs_area = Interactable.new("upkeep.dregs", Vector3(0.5, 0.6, 0.4))
	_dregs_area.position = DRUM_TAP + Vector3(0, -0.1, -0.15)
	add_child(_dregs_area)
	_dregs_area.used.connect(func(_p: Node) -> void: _start_dregs())


func _build_log() -> void:
	var board := Kit.place(_set, "clipboard", LOG_AT, 0.0, 1.0, "prop")
	board.rotation_degrees = Vector3(90, 180, 0)   # (hung on its nail, face to the room)
	board.set_meta("qa_float_ok", true)   # (it hangs on the nail below, driven into the wall)
	var nail := StationBuilder.box(_set, Vector3(0.006, 0.006, 0.05), LOG_AT + Vector3(0, 0.13, -0.01), StationBuilder.paint(Color(0.25, 0.24, 0.22), 0.4, 0.8))
	nail.set_meta("qa_attach", board)
	var sheet := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.27)
	sheet.mesh = q
	sheet.material_override = StationBuilder.paint(UiTheme.PAPER, 0.95)
	sheet.position = LOG_AT + Vector3(0, -0.02, 0.012)
	sheet.set_meta("qa_attach", board)   # (the sheet is on the clipboard)
	_set.add_child(sheet)
	var title := Label3D.new()
	title.text = tr("upkeep.log.title")
	title.font = UiTheme.stencil()
	title.font_size = 20
	title.pixel_size = 0.0009
	title.modulate = Color(0.15, 0.14, 0.12)
	title.position = LOG_AT + Vector3(0, 0.09, 0.014)
	add_child(title)
	_log_area = Interactable.new("upkeep.log_read", Vector3(0.3, 0.4, 0.2))
	_log_area.position = LOG_AT + Vector3(0, -0.02, 0.08)
	add_child(_log_area)
	_log_area.used.connect(func(_p: Node) -> void:
		AudioDirector.play_sfx("cloth", -16.0, 1.5)
		get_tree().root.add_child(DocumentProp.DocumentReader.new(tr("upkeep.log.title"), log_text())))


## The diesel log as he wrote it (every line, the one he did not write too).
func log_text() -> String:
	var up := Sim.sim.upkeep
	var lines: Array[String] = [tr("upkeep.log.stock") % [up.cans + _taken_cans(up), up.on_pallet()], ""]
	var entries := up.log_lines()   # (with the line for a can not yet taken, some nights)
	if entries.is_empty():
		lines.append(tr("upkeep.log.empty"))
	for e: Dictionary in entries:
		match str(e.get("who", "")):
			"213":
				lines.append(tr("upkeep.log.line213") % str(e["t"]))
			"dregs":
				lines.append(tr("upkeep.log.dregs") % str(e["t"]))
			_:
				lines.append(tr("upkeep.log.line") % [int(e["n"]), str(e["t"])])
	return "\n".join(lines)


static func _taken_cans(up: Upkeep) -> int:
	var n := 0
	for e: Dictionary in up.diesel_log:
		if str(e.get("who", "")) in ["op", "ghost"]:
			n += 1
	return n


# ---------------------------------------------------------------- the jobs

func _use_slot(i: int) -> void:
	if _job != "" or Sim.sim == null:
		return
	var s: Dictionary = _slots[i]
	if s["can"] != null and Sim.sim.upkeep.held == "":
		_take(i)
	elif s["can"] == null and Sim.sim.upkeep.held == Upkeep.FULL:
		_put_back(i)


## A can off a shelf (or the TURNO 213 can off the floor, i = -1): he steps up to it, bends or reaches
## (his pick-up clip, from where its hand meets that height), the can is his once the fist is on its
## handle, and it hangs from his right fist.
func _take(i: int) -> void:
	if _extinguisher_in_hand():
		return
	if _job != "" or Sim.sim.upkeep.held != "":
		return
	var can: Node3D = _can213 if i < 0 else _slots[i]["can"]
	if can == null:
		return
	var low := i < 0 or int(_slots[i]["shelf"]) == 0
	_begin("take", i)
	_held = can
	_held_kind = Upkeep.DARK if i < 0 else Upkeep.FULL
	_rest = can.global_transform
	await _step_up(_handle_world(can), low)
	if not _job_ok("take"):
		return
	player.body.task("CAN_PICK", 0.0 if low else PICK_TOP_FROM, 1.0, 0.45 if low else 0.6)


func _put_back(i: int) -> void:
	_begin("put", i)
	var at: Vector3 = _slots[i]["pos"]
	var low := int(_slots[i]["shelf"]) == 0
	_rest = Transform3D(Basis(), at)
	await _step_up(at + Vector3(0, _can_box.end.y, 0), low)
	if not _job_ok("put"):
		return
	player.body.task("CAN_PICK", PICK_RISE_END, -1.0, 0.35)


func _use_tank() -> void:
	if _extinguisher_in_hand():
		return
	if _job != "" or Sim.sim == null:
		return
	var up := Sim.sim.upkeep
	if up.held == Upkeep.EMPTY:
		station.note(tr("upkeep.can_empty"), 3.0)
		return
	if not up.held in [Upkeep.FULL, Upkeep.DARK, Upkeep.DREGS, Upkeep.HOLLOW]:
		station.note(tr("upkeep.tank_reading") % roundi(up.fuel), 3.0)
		return
	if up.fuel >= 99.0:
		station.note(tr("upkeep.tank_full"), 3.0)
		return
	_begin("pour", -1)
	# He stands so the spout, tipped over in the hold, is over the funnel's mouth (coming from the room,
	# facing north), turned so the can and the funnel are in the middle of his view.
	var spout := _tipped_spout_offset()
	var aim := _aim(Vector2(spout.x, -spout.z), PI, DAY_TANK + Vector3(0, FUNNEL_TOP, -0.10))
	if aim.is_empty():
		_no_room()
		return
	await _glide(aim[0], aim[1], aim[2])
	if not _job_ok("pour"):
		return
	_pour_from = up.fuel
	_pour_to = minf(100.0, up.fuel + {Upkeep.FULL: Upkeep.CAN, Upkeep.DARK: Upkeep.DARK_CAN, Upkeep.DREGS: Upkeep.DREG, Upkeep.HOLLOW: 0.0}[up.held])
	player.body.task("POUR", 0.0, 1.0, 0.4)


## Where the spout ends up in the hold, off his feet in his own frame (x right, z back: Godot's).
func _tipped_spout_offset() -> Vector3:
	var can_mid := Vector3(HOLD_MID.x, HOLD_MID.y, -HOLD_MID.z)   # (ahead is -z)
	var t := _pour_basis(0.0, POUR_TILT)
	var c := _can_box.get_center()
	return can_mid + t * (_cap_local - c)


## The can's turn in his hands: its spout end ahead, tipped forward by `tilt` about his right.
func _pour_basis(yaw: float, tilt: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt) * _ahead()


## The can turned so its spout's end leads (a can is carried and poured end first): its long axis
## (the model's x) along his ahead (-z).
func _ahead() -> Basis:
	return Basis(Vector3.UP, -PI * 0.5 if _cap_local.x < _can_box.get_center().x else PI * 0.5)


## Upright, his way, the spout's end ahead.
func _upright(yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw) * _ahead()


func _start_filter() -> void:
	if _extinguisher_in_hand():
		return
	if _job != "" or Sim.sim == null or Sim.sim.upkeep.held != "":
		return
	if Sim.sim.upkeep.filter >= 95.0 and not Sim.sim.power.jammed.has("ventilation"):
		station.note(tr("upkeep.filter_clean"), 3.0)
		return
	_begin("filter", -1)
	var yaw := PI * 0.5   # facing west (-x), the housing before him
	var feet := Vector3(FILTER_FACE_X + FILTER_REACH, 0, FILTER_AT.z)
	await _glide(feet, yaw, deg_to_rad(-4.0))
	if not _job_ok("filter"):
		return
	_shakes = 0
	_filter_level0 = Sim.sim.upkeep.filter
	player.task_eyes = Vector3(0, -0.06, 0.18)   # (the filter is held up at his face: his eyes a little back from it)
	player.body.task("FILTER", 0.0, 1.0, 0.4)


func _start_dregs() -> void:
	if _extinguisher_in_hand():
		return
	if _job != "" or Sim.sim == null:
		return
	var up := Sim.sim.upkeep
	if up.on_pallet() > 0:
		station.note(tr("upkeep.cans_left"), 3.0)
		return
	if up.dregs_used:
		station.note(tr("upkeep.drum_dry"), 3.0)
		return
	_begin("dregs", -1)
	# He crouches with the empty can under the drum's tap (facing north, the drum before him).
	var under := Vector3(DRUM_TAP.x, 0.3, DRUM_TAP.z - 0.12)
	var aim := _aim(Vector2(REACH_LOW.x, DREGS_REACH), PI, under)
	if aim.is_empty():
		_no_room()
		return
	await _glide(aim[0], aim[1], aim[2])
	if not _job_ok("dregs"):
		return
	player.body.task("CAN_PICK", DOWN_FROM, DOWN_PACE, 0.4)   # (down to the floor with it: picking up, played back)


func _begin(kind: String, slot: int) -> void:
	_job = kind
	_job_slot = slot
	_attached = false
	_released = false
	player.task_lock = true
	player.light_on = false
	refresh()


func _job_ok(kind: String) -> bool:
	return _job == kind and is_inside_tree()


func _end_job(blend: float = 0.4) -> void:
	var kind := _job
	_job = ""
	_job_slot = -1
	player.body.end_task(blend)
	player.task_lock = false
	player.task_eyes = Vector3.ZERO
	_stream.visible = false
	refresh()
	job_finished.emit(kind)


## He steps up to where his right fist, in the pick-up clip, meets `handle` (the stacks are south of
## him), turned so the can is in the middle of his view.
func _step_up(handle: Vector3, low: bool) -> void:
	var aim := _aim(REACH_LOW if low else REACH_TOP, 0.0, handle)
	if aim.is_empty():
		_no_room()
		return
	await _glide(aim[0], aim[1], aim[2])


## No place to stand to reach it (something in the way): the job is given up, nothing moved.
func _no_room() -> void:
	station.note(tr("upkeep.no_room"), 3.0)
	if _job == "take":
		_held = null   # (the can it was going for stays where it stands)
	_end_job(0.2)


## Where to stand and look to work at `target` with the right fist `reach` (right, ahead) off his feet,
## coming at it facing `base_yaw`: turned so the target is as near the middle of his view as the room
## lets him stand (the clip's reach is to his right; a turn that would put his feet in the generator or
## a wall is skipped for the next free one), the eyes down on it. [feet, yaw, pitch]
func _aim(reach: Vector2, base_yaw: float, target: Vector3) -> Array:
	var centred := base_yaw - atan2(reach.x, reach.y)
	var best: Array = []
	for k in 33:   # 0, +5, -5, +10, -10 … ±80 degrees off the centred turn
		var off := deg_to_rad(5.0 * ceili(k / 2.0) * (1.0 if k % 2 == 1 else -1.0))
		var yaw := centred + off
		var basis := Basis(Vector3.UP, yaw)
		var feet := target - basis * Vector3(reach.x, 0, -reach.y)
		feet.y = 0.0
		if absf(off) > deg_to_rad(60.0):
			break   # (turned further his reach would not meet it as the clip has it)
		if _room_for_him(feet):
			best = [feet, yaw]
			break
	if best.is_empty():
		return []   # nowhere he can stand to reach it
	var basis := Basis(Vector3.UP, float(best[1]))
	var eye := (best[0] as Vector3) + basis * Vector3(0, Player.EYE_HEIGHT, -0.13)
	var flat := Vector2(target.x - eye.x, target.z - eye.z).length()
	var pitch := -atan2(eye.y - target.y, maxf(flat, 0.05))
	return [best[0], best[1], clampf(pitch, deg_to_rad(-70.0), deg_to_rad(10.0))]


## His body fits standing there (nothing he stops at inside his capsule).
func _room_for_him(feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), feet + Vector3(0, 0.95, 0))
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _glide(feet: Vector3, yaw: float, pitch: float) -> void:
	var tw := player.step_to(feet, yaw, pitch, 0.5)
	await tw.finished


## An empty can he set down, picked up again.
func _take_dropped(can: Node3D) -> void:
	if _extinguisher_in_hand():
		return
	if _job != "" or Sim.sim.upkeep.held != "":
		return
	_begin("take", -2)
	_job_can = can
	_held = can
	_held_kind = Upkeep.EMPTY
	_rest = can.global_transform
	var handle := _handle_world(can)
	var to := (handle - player.global_position)
	to.y = 0.0
	var aim := _aim(REACH_LOW, atan2(-to.x, -to.z), handle)   # (coming at it from where he is)
	if aim.is_empty():
		_no_room()
		return
	await _glide(aim[0], aim[1], aim[2])
	if not _job_ok("take"):
		return
	player.body.task("CAN_PICK", 0.0, 1.0, 0.45)


func _handle_world(can: Node3D) -> Vector3:
	return can.global_transform * Vector3(_can_box.get_center().x, _can_box.end.y, _can_box.get_center().z)


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if Sim.sim == null or player == null:
		return
	var up := Sim.sim.upkeep
	_show_level(up.fuel if _job != "pour" else _glass_level * 100.0, delta)
	match _job:
		"take":
			_step_take(delta)
		"dregs":
			_step_dregs()
		"put":
			_step_put()
		"pour":
			_step_pour(delta)
		"filter":
			_step_filter(delta)
		"drop":
			_step_drop()
		"":
			_step_carry(delta)
	_watch_for_nobody(delta)


## A can hanging from his right fist by its handle, upright, swinging a little with his steps.
func _step_carry(delta: float) -> void:
	var up := Sim.sim.upkeep
	player.body.hauling = up.held != ""
	if up.held == "" or _held == null:
		return
	player.haul_speed = 0.95 if up.held == Upkeep.EMPTY else Player.HAUL_SPEED
	var fist := player.body.right_fist(false).global_position
	var accel := (fist - _prev_fist) / maxf(delta, 0.001)
	_prev_fist = fist
	var fwd := -player.global_basis.z
	var right := player.global_basis.x
	# a pendulum from the handle: pushed by the fist's moves, settling back to hang
	_swing_v += (Vector2(-accel.dot(fwd), accel.dot(right)) * 0.05 - _swing * 18.0 - _swing_v * 3.0) * delta
	_swing += _swing_v * delta
	_swing = _swing.limit_length(0.35)
	_hang(fist, Basis(Vector3.UP, player.rotation.y) * Basis(Vector3.RIGHT, _swing.x) * Basis(Vector3.FORWARD, _swing.y) * _ahead())
	if Input.is_action_just_pressed("focus_exit") and player.console == null and not get_tree().paused and player.is_processing_input():
		if up.held == Upkeep.EMPTY:
			_start_drop()
		else:   # (a full can is not dropped: it goes into the tank or back on its shelf)
			station.note(tr("upkeep.full_hint"), 3.0)
	if up.held in [Upkeep.FULL, Upkeep.DARK] and Vector2(player.velocity.x, player.velocity.z).length() > 0.4:
		_slosh_t -= delta
		if _slosh_t <= 0.0:
			_slosh_t = randf_range(0.55, 0.8)
			AudioDirector.play_at("slosh", _held.global_position, self, -14.0, randf_range(0.9, 1.1))


## The can with its handle in `fist`, turned `basis` (upright, his way).
func _hang(fist: Vector3, basis: Basis) -> void:
	var handle := Vector3(_can_box.get_center().x, _can_box.end.y, _can_box.get_center().z)
	_held.global_transform = Transform3D(basis, fist - basis * handle)


## Picking up: the can stays where it stands until the fist reaches its handle; then it is in the
## hand (never through the shelf or the floor under it), and hangs from it at the clip's end.
func _step_take(_delta: float) -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var fist := player.body.right_fist(false).global_position
	var handle := _rest * Vector3(_can_box.get_center().x, _can_box.end.y, _can_box.get_center().z)
	if not _attached:
		if fist.distance_to(handle) < 0.13 or (t > PICK_LOW and fist.y >= handle.y - 0.02 and Vector2(fist.x - handle.x, fist.z - handle.z).length() < 0.2):
			_attached = true
			_attach_t = t
			AudioDirector.play_at("clank", handle, self, -12.0, 0.8)
			var r := Sim.intent({"type": "upkeep.pick_empty"}) if _job_slot == -2 else Sim.intent({"type": "upkeep.take_can", "which": _held_kind})
			if not bool(r.get("ok", false)):
				_attached = false
				_end_job()
				return
			if _job_slot >= 0:
				_slots[_job_slot]["can"] = null
			elif _job_slot == -1:
				_can213 = null
			else:
				_dropped.erase(_job_can)
				var pick := _job_can.get_node_or_null("Pick")
				if pick:
					pick.queue_free()
	if _attached:
		var basis := _rest.basis.orthonormalized().slerp(_upright(player.rotation.y), smoothstep(_attach_t, PICK_RISE_END, t))   # (it turns from the moment the hand has it)
		_hang(fist, basis)
		var lift := _held.global_position.y - _rest.origin.y
		if lift < 0.0:   # (the fist goes on down past the handle: the can stays on what it stands on)
			_held.global_position.y = _rest.origin.y
	if _attached and t >= PICK_RISE_END:
		_held_kind = Sim.sim.upkeep.held
		_end_job(0.55)   # (lifted clear: it swings down to hang at his side as he takes up carrying it)


## The dregs: down to the floor with the empty can (picking up, played back) under the drum's tap; he
## stays crouched while it runs into the can, and comes up with it (the clip forward again).
func _step_dregs() -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var fist := player.body.right_fist(false).global_position
	_hang(fist, _upright(player.rotation.y))
	if _held.global_position.y < 0.0:
		_held.global_position.y = 0.0
	if not _released and t <= PICK_LOW:
		_released = true
		player.body.task_speed(0.0)
		station.note(tr("upkeep.dregs_doing"), DREGS_WAIT)
		AudioDirector.play_at("creak", DRUM_TAP, self, -10.0, 1.6)   # (the tap's lever)
		var tw := create_tween()
		for k in int(DREGS_WAIT / 0.55):
			tw.tween_callback(func() -> void: AudioDirector.play_at("drip", DRUM_TAP + Vector3(0, -0.2, -0.05), self, -6.0, randf_range(0.55, 0.75)))
			tw.tween_interval(randf_range(0.35, 0.75))
		tw.tween_callback(func() -> void:
			if _job == "dregs":
				Sim.intent({"type": "upkeep.pump"})
				player.body.task_speed(0.8))
	if _released and t >= PICK_RISE_END:
		_end_job(0.55)


## Setting a full can back on its shelf: the pick-up clip played back; the can is let go when its
## base reaches the shelf, and stands there.
func _step_put() -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var fist := player.body.right_fist(false).global_position
	if not _released:
		_hang(fist, _upright(player.rotation.y))
		if _held.global_position.y <= _rest.origin.y + 0.005 or t <= PICK_TOP_FROM:
			_held.global_transform = Transform3D(Basis(), _rest.origin)   # (square on its shelf, as the others stand)
			_released = true
			AudioDirector.play_at("thunk", _rest.origin, self, -10.0, 0.9)
			Sim.intent({"type": "upkeep.put_back"})
			_slots[_job_slot]["can"] = _held
			_held = null
	if _released and t <= (PICK_TOP_FROM if int(_slots[_job_slot]["shelf"]) == 1 else 0.05):
		_end_job(0.45)


func _start_drop() -> void:
	_begin("drop", -1)
	player.body.task("CAN_PICK", DOWN_FROM, DOWN_PACE, 0.4)


## The empty can set down where he stands: played back to the floor, let go there.
func _step_drop() -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var fist := player.body.right_fist(false).global_position
	if not _released:
		_hang(fist, _upright(player.rotation.y))
		if _held.global_position.y <= 0.002 or t <= PICK_LOW:
			_held.global_transform = Transform3D(_upright(player.rotation.y), Vector3(_held.global_position.x, 0.0, _held.global_position.z))   # (set down upright on its base)
			_released = true
			AudioDirector.play_at("clank", _held.global_position, self, -6.0, 1.25)   # (hollow: it is empty)
			Sim.intent({"type": "upkeep.drop_empty"})
			var can := _held
			var pick := Interactable.new("upkeep.take_empty", Vector3(0.4, 0.55, 0.4))
			pick.name = "Pick"
			pick.position = Vector3(_can_box.get_center().x, 0.27, _can_box.get_center().z)
			can.add_child(pick)
			pick.used.connect(func(_p: Node) -> void: _take_dropped(can))
			_dropped.append(can)
			_held = null
	if _released and t <= 0.05:
		_end_job(0.45)


## The pour: the can in both hands (between the fists), the spout end ahead; tipped as the clip tips
## it, the diesel running from the spout into the funnel through the hold (held slow), the sight glass
## rising as it does, then upright and down. The tank has it once the can is upright again.
func _step_pour(delta: float) -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var r := player.body.right_fist(false).global_position
	var l := player.body.left_fist(false).global_position
	var mid := (r + l) * 0.5
	var tilt := POUR_TILT * (smoothstep(POUR_TIP.x, POUR_TIP.y, t) - smoothstep(POUR_BACK.x, POUR_BACK.y, t))
	var basis := _pour_basis(player.rotation.y, tilt)
	var into := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(POUR_END - 0.6, POUR_END, t))   # (from the right fist into both hands, and back)
	var up_b := _upright(player.rotation.y)
	var hang_at := Transform3D(up_b, r - up_b * Vector3(_can_box.get_center().x, _can_box.end.y, _can_box.get_center().z))
	var held_at := Transform3D(basis, mid - basis * _can_box.get_center())
	_held.global_transform = hang_at.interpolate_with(held_at, into)
	var hollow := Sim.sim.upkeep.held == Upkeep.HOLLOW
	if hollow and not _released and t > POUR_TIP.y - 0.3:
		_released = true   # (tipped over the funnel: nothing; a hollow knock inside the can)
		AudioDirector.play_at("clank", _held.global_position, self, -6.0, 1.4)
		station.note(tr("upkeep.hollow"), 5.0)
		Sim.intent({"type": "upkeep.refuel"})
	var running := not hollow and t > POUR_TIP.y - 0.3 and t < POUR_BACK.x + 0.2
	player.body.task_speed(POUR_SLOW if t > POUR_HOLD.x and t < POUR_HOLD.y else 1.0)
	if running:
		var spout := _held.global_transform * _cap_local
		var mouth := DAY_TANK + Vector3(0, FUNNEL_TOP, -0.10)
		var drop := spout.y - mouth.y
		var over := Vector2(spout.x - mouth.x, spout.z - mouth.z).length() < FUNNEL_R - 0.02
		_stream.visible = drop > 0.01 and over   # (it falls straight down from the spout into the funnel)
		var w := sin(Time.get_ticks_msec() * 0.023) * 0.0012
		_stream.global_transform = Transform3D(Basis(), Vector3(spout.x + w, mouth.y + drop * 0.5, spout.z + w * 0.6))
		_stream.scale = Vector3(1, maxf(drop, 0.01), 1)
		var dark := _held_kind == Upkeep.DARK or Sim.sim.upkeep.held == Upkeep.DARK
		(_stream.material_override as StandardMaterial3D).albedo_color = Color(0.12, 0.08, 0.05, 0.92) if dark else Color(0.5, 0.33, 0.08, 0.85)
		var share := clampf((t - POUR_HOLD.x) / (POUR_HOLD.y - POUR_HOLD.x), 0.0, 1.0)
		_glass_level = lerpf(_pour_from, _pour_to, share) / 100.0
		_show_level(_glass_level * 100.0, -1.0)
		if not _released:
			_released = true
			_glug(true, dark)
	elif _released and _stream.visible:
		_stream.visible = false
		_glug(false, false)
		var poured := Sim.sim.upkeep.held
		var res := Sim.intent({"type": "upkeep.refuel"})
		if bool(res.get("ok", false)):
			station.note(tr("upkeep.dark_pour") if poured == Upkeep.DARK else tr("upkeep.refuel_done"), 4.0)
	if t >= POUR_END - 0.05:
		_end_job(0.35)
	elif Input.is_action_just_pressed("focus_exit") and t < POUR_TIP.y:
		_stream.visible = false
		_end_job(0.35)   # (changed his mind before the can was over: nothing poured)


var _glug_player: AudioStreamPlayer3D


func _glug(on: bool, dark: bool) -> void:
	if _glug_player == null:
		_glug_player = AudioStreamPlayer3D.new()
		_glug_player.stream = AudioDirector.stream("glug")
		_glug_player.bus = "SFX"
		_glug_player.unit_size = 2.5
		_glug_player.position = DAY_TANK + Vector3(0, FUNNEL_TOP, -0.1)
		add_child(_glug_player)
	if on:
		_glug_player.volume_db = -8.0
		_glug_player.pitch_scale = 0.82 if dark else 1.0   # (thicker)
		_glug_player.play()
	else:
		_glug_player.stop()


## The filter in both hands (between the fists, square to him): taken from its housing when they reach
## it, three hard shakes (each sudden stop throws the dust off it, and the paper comes up cleaner),
## pushed home when they bring it back. While it is out the fan stands and the duct breathes.
func _step_filter(delta: float) -> void:
	if not player.body.busy():
		return
	var t := player.body.task_time()
	var r := player.body.right_fist(false).global_position
	var l := player.body.left_fist(false).global_position
	var mid := (r + l) * 0.5
	var face := player.global_basis.z   # (its face towards him, upright: as it sits in its housing)
	face.y = 0.0
	face = face.normalized()
	var basis := Basis(face, Vector3.UP, face.cross(Vector3.UP))
	if not _attached and t >= FILTER_GRAB:
		_attached = true
		Sim.intent({"type": "upkeep.take_filter"})
		AudioDirector.play_at("scrape", _filter.global_position, self, -10.0, 1.5)
		_duct.play()
		_duct_voice()
	if _attached and not _released:
		var home := _filter_home()
		var held := Transform3D(basis, mid)
		var out := smoothstep(FILTER_GRAB, FILTER_GRAB + 0.35, t) * (1.0 - smoothstep(FILTER_IN - 0.3, FILTER_IN, t))
		var at := home.interpolate_with(held, out)
		if t > FILTER_GRAB + 0.35 and t < FILTER_IN - 0.3:   # (out of its slot: it stays clear of the frame until pushed home)
			at.origin.x = maxf(at.origin.x, FILTER_AT.x + 0.06 + FILTER_SIZE.x * 0.5 + 0.01)
		_filter.global_transform = at
		if _shakes < SHAKES.size() and t >= float(SHAKES[_shakes]):   # (the swing down stops dead: the dust flies)
			_shakes += 1
			_shake_dust(_filter.global_position)
		if t >= FILTER_IN:
			_released = true
			_filter.global_transform = home
			Sim.intent({"type": "upkeep.put_filter", "cleaned": _shakes >= 3})
			AudioDirector.play_at("thunk", home.origin, self, -8.0, 1.2)
			_duct.stop()
			if _shakes >= 3:
				station.note(tr("upkeep.clean_done"), 3.5)
	_prev_mid = mid
	if t >= FILTER_END - 0.05:
		_end_job(0.4)


func _shake_dust(at: Vector3) -> void:
	_dust.global_position = at
	_dust.restart()
	AudioDirector.play_at("cloth", at, self, -4.0, 0.7)
	AudioDirector.play_at("thunk", at, self, -14.0, 1.6)
	var level := lerpf(_filter_level0, 100.0, float(_shakes) / 3.0)
	_set_media(level)
	if _shakes == 1:
		_debris(at)


## What falls out of the filter on the first shake, some nights (mission.json "upkeep" "debris").
func _debris(at: Vector3) -> void:
	var what := str(Sim.sim.mission_data().get("upkeep", {}).get("debris", ""))
	if what == "":
		return
	var piece := Node3D.new()
	piece.top_level = true
	add_child(piece)
	if what == "hair":
		var mat := StationBuilder.paint(Color(0.05, 0.04, 0.035), 0.6)
		var p := Vector3.ZERO
		for k in 7:   # a long hair, curling
			var seg := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.0008
			c.bottom_radius = 0.0008
			c.height = 0.05
			seg.mesh = c
			seg.material_override = mat
			var ang := k * 0.7
			seg.position = p + Vector3(0, 0, 0)
			seg.rotation = Vector3(PI * 0.5, ang, 0)
			piece.add_child(seg)
			p += Vector3(cos(ang), 0, sin(ang)) * 0.045
	else:
		var scrap := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.06, 0.025)
		scrap.mesh = q
		scrap.rotation_degrees.x = -90.0
		scrap.material_override = StationBuilder.paint(UiTheme.PAPER.darkened(0.45), 0.95)
		piece.add_child(scrap)
		var text := Label3D.new()
		text.text = tr("upkeep.debris.label_text")
		text.font = UiTheme.mono()
		text.font_size = 18
		text.pixel_size = 0.0009
		text.modulate = Color(0.1, 0.1, 0.1)
		text.rotation_degrees.x = -90.0
		text.position.y = 0.001
		piece.add_child(text)
	piece.global_position = at
	var floor_at := Vector3(at.x + 0.18, 0.003, at.z + randf_range(-0.15, 0.15))
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(piece, "global_position", floor_at, 0.9)
	tw.tween_callback(func() -> void: station.note(tr("upkeep.debris." + what), 6.0))


## With the filter out, something breathes in the duct; on the later nights, it says something.
func _duct_voice() -> void:
	if Sim.sim.mission_id in ["m04", "m05"] or Sim.sim.mind.dread > 0.4:
		await get_tree().create_timer(2.6, false).timeout
		if _job == "filter":
			AudioDirector.play_at("whisper", FILTER_AT + Vector3(-0.05, 0.05, 0), self, -12.0, 0.85)


# ---------------------------------------------------------------- the refuel by nobody

## A refuel by nobody (Upkeep.ghost, from the night's events) waits until nobody is in the power room,
## then happens: a can gone from its shelf, the tank lower, a line in his hand in the log. Whoever is
## in the station hears it from the power room: the diesel running, a can set down.
func _watch_for_nobody(delta: float) -> void:
	if Sim.sim.upkeep.ghost.is_empty() or _job != "":
		_outside = 0.0
		return
	_outside = 0.0 if ROOM.has_point(player.global_position) else _outside + delta
	if _outside >= 4.0:
		_outside = 0.0
		Sim.intent({"type": "upkeep.ghost"})


func _on_ghost(_entry: Dictionary) -> void:
	refresh()
	var where := DAY_TANK + Vector3(0, FUNNEL_TOP, -0.1)
	var far := AudioStreamPlayer3D.new()
	far.stream = AudioDirector.stream("glug")
	far.bus = "SFX"
	far.unit_size = 6.0   # (heard from the corridor, faintly)
	far.volume_db = -6.0
	far.position = where
	add_child(far)
	far.play()
	await get_tree().create_timer(5.0, false).timeout
	far.stop()
	far.queue_free()
	AudioDirector.play_at("clank", where + Vector3(0.3, -0.8, -0.3), self, 0.0, 1.2)


# ---------------------------------------------------------------- dev

## dev/upkeep_shot: starts a job as the player would.
func dev_start(act: String, _p: Node) -> void:
	match act:
		"take":
			for i in _fill_order().size():
				var k: int = _fill_order()[_fill_order().size() - 1 - i]
				if _slots[k]["can"] != null:
					_take(k)
					return
		"take_low":   # (the west-most bottom can, the one on it taken off first, as the game requires)
			for k: int in _fill_order():
				if _slots[k]["can"] == null:
					continue
				var above := int(_slots[k].get("above", -1))
				if above >= 0 and _slots[above]["can"] != null:
					(_slots[above]["can"] as Node3D).queue_free()
					_slots[above]["can"] = null
					Sim.sim.upkeep.cans -= 1
				refresh()
				_take(k)
				return
		"pour", "carry":
			var r := Sim.intent({"type": "upkeep.take_can"})
			if bool(r.get("ok", false)):
				_held = _can_at(Vector3.ZERO, 0.0)
				_held_kind = Upkeep.FULL
				refresh()
				if act == "pour":
					_use_tank()
		"filter":
			_start_filter()
		"take213":
			_take(-1)
		"drop", "dregs":
			Sim.sim.upkeep.held = Upkeep.EMPTY
			_held = _can_at(Vector3.ZERO, 0.0)
			_step_carry(0.016)
			if act == "drop":
				_start_drop()
			else:
				Sim.sim.upkeep.cans = 0
				refresh()
				_start_dregs()


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := n.global_transform.affine_inverse()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := (inv * mi.global_transform) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## The extinguisher is in his hands (one thing at a time: Allan, 20/10, "deixa só pegar um de cada vez").
func _extinguisher_in_hand() -> bool:
	if get_tree().get_nodes_in_group("held_tool").is_empty():
		return false
	station.note(tr("upkeep.drop_extinguisher"), 3.0)
	return true
