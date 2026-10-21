class_name Extinguisher
extends Node3D
## The power room's fire extinguisher, the one way to put out the panel (PanelFire). [E] on it takes
## it off its stand: the body hangs from his left fist by its carrying handle, the discharge hose
## runs from it up to the horn in his right fist, held up in front as the flashlight is (PlayerBody
## .carrying: the same Meshy clips, the flashlight put away). Holding [E] sprays powder out of the
## horn, and with the fire within reach and in front it puts it out (Simulation intent
## "fire.spray"). [Q] sets it down where you stand (its hose back on the body).

const MODEL := "korean_fire_extinguisher_01"
const NOZZLE := preload("res://assets/models/props/extinguisher_nozzle.glb")
const REACH := 3.2          # metres from the eyes to the fire it reaches
const AIM := 0.8            # how straight at the fire (cos of the angle) the nozzle has to point
const HANDLE_DOWN := 0.06    # the carrying handle, this far under the top of the valve
const TAIL_OUT := 0.075   # the horn's rear end this far behind the middle of the fist
const NOZZLE_LEN := 0.1177  # from its middle to the hose end behind and to the mouth ahead (model scaled on import)

## The model's own geometry (metres, model space): the stand under y STAND_TOP, the hose strapped to the
## body (a vertical run at x −0.113 outside the body's radius, from the stand to the valve's outlet).
const STAND_TOP := 0.13
const AXIS := Vector2(0.0, 0.0295)
const BODY_R := 0.097
const OUTLET := Vector3(-0.113, 0.54, 0.0305)

## The hose is a chain of points (verlet): pinned at the valve outlet and at the horn's rear end,
## it hangs and swings with the hands as the view moves.
const ROPE_N := 16
const ROPE_LEN := 1.3     # (from the body at his hip up to the horn in his raised fist, with slack: at 0.95 it pulled taut and kinked; R4)
const HOSE_R := 0.0148
const HOSE_SIDES := 12

var player: Player
var fire_at: Node3D        # the panel's fire (PanelFireView)
var carried: bool = false
var _home: Transform3D     # its own stand by the panel
var _model: Node3D         # on the floor: the whole model; carried: only the stand stays here
var _full_mesh: Mesh
var _stand_mesh: Mesh
var _held: Node3D          # in his left fist (his own eyes' copy): body without stand or hose
var _held_others: Node3D   # the same, in the others' copy of his left fist
var _nozzle_others: Node3D # the horn in the others' copy of his right fist
var _outlet: Marker3D
var _nozzle: Node3D
var _tail: Marker3D
var _mouth: Marker3D
var _floor: GPUParticlesCollisionBox3D
var _was_at_console := false
var _ferrules: Array[MeshInstance3D] = []   # brass couplings at both ends of the hose
var _area: Interactable
var _jet: GPUParticles3D
var _cloud: GPUParticles3D
var _hose: MeshInstance3D
var _hiss: AudioStreamPlayer
var _spraying: bool = false
var dev_spray: bool = false   # dev: hold the jet on without the trigger (--grab=spray)
var _rope := PackedVector3Array()   # his own eyes' hose's points (the first of _hoses)
var _hoses: Array[Dictionary] = []
var _prev := PackedVector3Array()
var _t: float = 0.0
var _shake: float = 0.0   # 0 … 1, eased: the horn bucks once the powder runs
static var _puff: Texture2D


func _ready() -> void:
	_home = global_transform
	_model = Kit.place(self, MODEL, Vector3.ZERO)
	var mi := _model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_full_mesh = mi.mesh
	_stand_mesh = _filtered(_full_mesh, func(c: Vector3) -> bool: return c.y < STAND_TOP)
	_area = Interactable.new("station.extinguisher", Vector3(0.4, 0.8, 0.4))
	_area.position = Vector3(0, 0.4, 0)
	add_child(_area)
	_area.used.connect(func(_p: Node) -> void: _take())
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = AudioDirector.stream("spray")
	_hiss.bus = "SFX"
	add_child(_hiss)


## `src` with only the triangles whose centre `keep` accepts (surfaces and materials as they were, vertices
## compacted so the bounds are those of what is left).
func _filtered(src: Mesh, keep: Callable) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var remap := {}
		var order := PackedInt32Array()
		var kept := PackedInt32Array()
		for t in idx.size() / 3:
			var c := (v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0
			if not keep.call(c):
				continue
			for k in 3:
				var vi := idx[t * 3 + k]
				if not remap.has(vi):
					remap[vi] = order.size()
					order.append(vi)
				kept.append(remap[vi])
		if kept.is_empty():
			continue
		var packed := arrays.duplicate()
		for slot in packed.size():
			var a = packed[slot]
			if a == null or slot == Mesh.ARRAY_INDEX:
				continue
			var picked = a.duplicate()
			picked.clear()
			var per := 4 if slot == Mesh.ARRAY_TANGENT else 1
			for vi in order:
				for q in per:
					picked.append(a[vi * per + q])
			packed[slot] = picked
		packed[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, packed)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
	return out


## The body without its stand and without the hose strapped to it (the hose is the rope now).
func _is_body(c: Vector3) -> bool:
	if c.y < STAND_TOP:
		return false
	var off := Vector2(c.x, c.z).distance_to(AXIS)
	return not (c.y < OUTLET.y + 0.005 and off > BODY_R and c.x < -0.07)


func _take() -> void:
	if carried or player == null:
		return
	if player.body.hauling or player.task_lock:   # (one thing in the hands at a time: a can or the filter, then this)
		if player.note_cb.is_valid():
			player.note_cb.call(tr("upkeep.hands_busy"))
		return
	carried = true
	var subs := get_tree().get_first_node_in_group(Subtitles.GROUP) as Subtitles
	if subs:   # ("Get the extinguisher" is done: R3/R4, it stayed up with it in his hands)
		subs.drop_note(tr("fire.ignited"))
	if player.note_cb.is_valid():   # (how to use it: R2b, "o extintor não ensina nada")
		player.note_cb.call(InputHints.format(tr("ext.how")))
	player.light_on = false   # (his hands are on the extinguisher's body and its nozzle: R2 review)
	add_to_group("held_tool")   # (while it is in hand [E] sprays and touches nothing: Player)
	_area.enabled = false
	_area.visible = false
	(_model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh = _stand_mesh   # the stand stays
	player.body.carrying = true
	# In his hands (R2 review: body and horn floated, no hand on either): the body hangs from the left
	# fist by its carrying handle, the horn is in the right fist held up in front. One copy for his own
	# eyes, one for every other camera (and the shadows), each in that copy's hands.
	var body_mesh := _filtered(_full_mesh, _is_body)
	var top := body_mesh.get_aabb().end.y
	var turn := Basis(Vector3.UP, PI)   # (its outlet ahead, the way his thumb points)
	var hang := Transform3D(turn, turn * -Vector3(AXIS.x, top - HANDLE_DOWN, AXIS.y))   # (its handle in the fist)
	_held = Node3D.new()
	_held.name = "HeldExtinguisher"
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.layers = 1 << (PlayerBody.LAYER_FIRST_PERSON - 1)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held.add_child(body)
	player.body.left_fist(true).add_child(_held)
	_held.transform = hang
	_held_others = Node3D.new()
	var body3 := MeshInstance3D.new()
	body3.mesh = body_mesh
	body3.layers = 1 << (PlayerBody.LAYER_THIRD_PERSON - 1)
	_held_others.add_child(body3)
	player.body.left_fist(false).add_child(_held_others)
	_held_others.transform = hang
	# the horn: in the right fist, its mouth ahead; its rear (the hose's end) towards the body
	_nozzle = Node3D.new()
	_nozzle.name = "HeldNozzle"
	_nozzle.top_level = true
	add_child(_nozzle)
	var horn := NOZZLE.instantiate() as Node3D
	_nozzle.add_child(horn)
	_open_mouth(horn)
	_layer(horn, PlayerBody.LAYER_FIRST_PERSON)
	_nozzle_others = Node3D.new()
	_nozzle_others.top_level = true
	add_child(_nozzle_others)
	var horn3 := NOZZLE.instantiate() as Node3D
	_nozzle_others.add_child(horn3)
	_layer(horn3, PlayerBody.LAYER_THIRD_PERSON)
	_place_nozzles()
	_mouth = Marker3D.new()   # (its -Z is out of the horn: the particles' default direction)
	_mouth.position = Vector3(0, 0, NOZZLE_LEN)
	_mouth.rotation.y = PI
	_nozzle.add_child(_mouth)
	_make_jet()
	_make_hoses()
	AudioDirector.play_sfx("clank", -12.0, 1.3)


## Where it can be set down: on the floor near him, clear of furniture and walls (R3 review: set down
## against a cabinet it dropped inside it, out of reach, and a later fire could never be put out);
## nowhere free, back on its own stand.
func _free_spot() -> Transform3D:
	var space := player.get_world_3d().direct_space_state
	var f := -player.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var r := f.cross(Vector3.UP)
	var feet := Vector3(player.global_position.x, player.global_position.y, player.global_position.z)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.15
	cap.height = 0.62
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = [player.get_rid()]
	for off: Vector3 in [f * 0.5, f * 0.5 + r * 0.35, f * 0.5 - r * 0.35, r * 0.55, -r * 0.55, f * 0.8, -f * 0.5]:
		var at := feet + off
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, -1.5, 0), 0xFFFFFFFF, [player.get_rid()]))
		if down.is_empty() or absf((down["position"] as Vector3).y - feet.y) > 0.25:
			continue   # (only on the floor he stands on, not up on a table top)
		at.y = (down["position"] as Vector3).y
		q.transform = Transform3D(Basis(), at + Vector3(0, 0.33, 0))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var seen := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet + Vector3(0, 0.4, 0), at + Vector3(0, 0.4, 0), 0xFFFFFFFF, [player.get_rid()]))
		if not seen.is_empty():
			continue   # (not through a wall or a cabinet's side)
		return Transform3D(Basis(Vector3.UP, player.rotation.y), at)
	return _home


## Each horn in its copy's right fist: gripped by its rear half, its mouth (+Z) turned from the
## knuckles' way towards where the crosshair looks, 3 m ahead (the powder goes where the view does).
func _place_nozzles() -> void:
	var eye := player.camera.global_transform
	var target := eye * Vector3(0, 0, -3.0)
	for pair in [[_nozzle, true], [_nozzle_others, false]]:
		var node := pair[0] as Node3D
		if node == null:
			continue
		# The horn's mouth (+Z) points where the eyes look, so the powder goes there. The grip's roll
		# is the hand's own: its up is the thumb's side (player.body.fist_pose), so the fist closes
		# round the horn thumb-up, as it does round the flashlight — not the back of the hand up, which
		# read as held on backwards. It used to take a world up, which rolled the hand over (Allan).
		var pose: Transform3D = player.body.fist_pose(bool(pair[1]))
		var aim := (target - pose.origin).normalized()
		var thumb := pose.basis.y   # the real thumb's side, from the hand bone
		var up := (thumb - aim * thumb.dot(aim)).normalized()   # squared to the aim; keeps the grip's roll
		if up.length_squared() < 0.01:   # aim almost along the thumb: fall back to the barrel's up
			up = -pose.basis.z
		var basis := Basis.looking_at(-aim, up)   # mouth (+Z) at the target, rolled thumb-up
		node.global_transform = Transform3D(basis, pose.origin + aim * (NOZZLE_LEN - TAIL_OUT))


func _layer(n: Node, layer: int) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1 << (layer - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer == PlayerBody.LAYER_THIRD_PERSON else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The horn's model has a solid disc across its mouth: the powder came out of a closed cone
## ("fumaça dentro do modelo", R1). The faces closing its +Z end are taken out.
func _open_mouth(horn: Node3D) -> void:
	for mi: MeshInstance3D in horn.find_children("*", "MeshInstance3D", true, false):
		var to_nozzle := _nozzle.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else Transform3D()
		var arrays := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var zmax := -INF
		for p in v:
			zmax = maxf(zmax, (to_nozzle * p).z)
		var keep := PackedInt32Array()
		for t in idx.size() / 3:
			var a := to_nozzle * v[idx[t * 3]]
			var b := to_nozzle * v[idx[t * 3 + 1]]
			var c := to_nozzle * v[idx[t * 3 + 2]]
			var n := (b - a).cross(c - a).normalized()
			var cap := absf(n.z) > 0.85 and minf(a.z, minf(b.z, c.z)) > zmax - 0.012
			if not cap:
				keep.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
		arrays[Mesh.ARRAY_INDEX] = keep
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, mi.get_active_material(0))
		mi.mesh = m
		var mat := mi.get_active_material(0)
		if mat is BaseMaterial3D:   # (open, its inside shows: both faces drawn)
			mat = mat.duplicate()
			(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = mat


func _put_down() -> void:
	carried = false
	remove_from_group("held_tool")
	_spray(false)
	for f in _ferrules:
		f.queue_free()
	_ferrules.clear()
	player.body.carrying = false
	for h in _hoses:
		(h["hose"] as Node).queue_free()
	_hoses.clear()
	for n in [_held, _nozzle, _jet, _cloud, _held_others, _nozzle_others]:
		if n:
			(n as Node).queue_free()
	_held = null
	_held_others = null
	_nozzle_others = null
	_nozzle = null
	_hose = null
	_jet = null
	_cloud = null
	(_model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh = _full_mesh
	global_transform = _free_spot()
	_area.enabled = true
	_area.visible = true
	AudioDirector.play_sfx("thunk", -10.0, 1.2)


func _process(delta: float) -> void:
	if not carried:
		return
	_t += delta
	var on := false
	var at_console := player.console != null
	if at_console or get_tree().paused:
		_spray(false)
		_was_at_console = true
	elif _was_at_console:   # (the [Q] that left the console does not also drop the extinguisher)
		_was_at_console = Input.is_action_pressed("focus_exit")
	elif Input.is_action_just_pressed("focus_exit") and player.is_processing_input():   # ([Q] closing a menu (it takes the player's input) does not also drop it: R3-R5)
		_put_down()
		return
	else:
		# (not while a menu has the pointer: a click on the portable radio's list also sprayed; R2b)
		on = dev_spray or (Input.is_action_pressed("interact") and player.is_processing_input())
		_spray(on)
		if on and reaches_fire():
			Sim.intent({"type": "fire.spray", "dt": delta})
	# the horn bucks a little under the powder's push, and settles when it stops
	_shake = move_toward(_shake, 1.0 if _spraying else 0.0, delta * (6.0 if _spraying else 3.0))
	var jitter := Vector3(sin(_t * 53.0), cos(_t * 41.0), sin(_t * 29.0)) * 0.0016 * _shake
	_place_nozzles()
	_nozzle.global_transform = Transform3D(_nozzle.global_basis * Basis(Vector3.RIGHT, 0.012 * sin(_t * 37.0) * _shake), _nozzle.global_position + _nozzle.global_basis * jitter)
	_step_rope(minf(delta, 1.0 / 30.0))


## The nozzle points at the panel's fire, near enough.
func reaches_fire() -> bool:
	if fire_at == null or Sim.sim == null or not Sim.sim.fire.burning():
		return false
	var eye := player.camera.global_transform
	var to := fire_at.global_position + Vector3(0, 0.3, 0) - eye.origin
	if to.length() > REACH or (-eye.basis.z).dot(to.normalized()) < AIM:
		return false
	# Nothing in between (a wall, the other room): the powder stops on what it hits (R2 review: the
	# fire went out from the next room). The ray stops short of the panel's own face.
	var q := PhysicsRayQueryParameters3D.create(eye.origin, eye.origin + to * maxf(0.0, 1.0 - 0.3 / to.length()))
	var skip: Array[RID] = [player.get_rid()]
	for body in fire_at.get_parent().find_children("*", "CollisionObject3D", true, false):   # (the burning panel itself is no wall: R5, its box stands out past the face the fire is on)
		skip.append((body as CollisionObject3D).get_rid())
	q.exclude = skip
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _spray(on: bool) -> void:
	if on == _spraying:
		return
	_spraying = on
	_jet.emitting = on
	_cloud.emitting = on
	if on:
		_hiss.play()
	else:
		_hiss.stop()


# ---------------------------------------------------------------- the hose

## One hose per copy of him (R3 review: a single hose, tied to the first-person horn the view moves
## into sight, hung 20 cm off the horn the other cameras see): his own eyes' from the body in his left
## fist to the horn in his raised fist, the others' between their copies. Each a chain of points
## (verlet) pinned at the valve's outlet and the horn's rear, pushed out of his legs.
func _make_hoses() -> void:
	_hoses.clear()
	for first_person in [true, false]:
		var held: Node3D = _held if first_person else _held_others
		var nozzle: Node3D = _nozzle if first_person else _nozzle_others
		var outlet := Marker3D.new()
		outlet.position = OUTLET
		held.add_child(outlet)
		var tail := Marker3D.new()
		tail.position = Vector3(0, 0, -NOZZLE_LEN)
		nozzle.add_child(tail)
		var mouth := Marker3D.new()
		mouth.position = Vector3(0, 0, NOZZLE_LEN)
		nozzle.add_child(mouth)
		var hose := MeshInstance3D.new()
		hose.name = "Hose"
		hose.top_level = true   # its points are world positions
		hose.layers = 1 << ((PlayerBody.LAYER_FIRST_PERSON if first_person else PlayerBody.LAYER_THIRD_PERSON) - 1)
		hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hose.material_override = StationBuilder.paint(Color(0.025, 0.025, 0.027), 0.55, 0.0)
		add_child(hose)
		var h := {"first_person": first_person, "held": held, "outlet": outlet, "tail": tail, "mouth": mouth,
			"hose": hose, "ferrules": [], "rope": PackedVector3Array(), "prev": PackedVector3Array(),
			"legs": player.body.leg_bones(first_person)}
		var a := outlet.global_position
		var bb := tail.global_position
		var rope := PackedVector3Array()
		rope.resize(ROPE_N)
		for i in ROPE_N:
			var k := float(i) / float(ROPE_N - 1)
			rope[i] = a.lerp(bb, k) + Vector3(0, -0.12 * sin(k * PI), 0)
		h["rope"] = rope
		h["prev"] = rope.duplicate()
		_hoses.append(h)
	if not _hoses.is_empty():
		_outlet = _hoses[0]["outlet"]
		_tail = _hoses[0]["tail"]
		_mouth = _mouth if _mouth else _hoses[0]["mouth"]
		_hose = _hoses[0]["hose"]
		_rope = _hoses[0]["rope"]


func _step_rope(dt: float) -> void:
	for h in _hoses:
		_step_hose(h, dt)
	if not _hoses.is_empty():
		_rope = _hoses[0]["rope"]


const LEG_R := 0.11    # the hose kept this far off the middle of his thigh and shin bones (a thigh is ~9 cm thick at the top)


func _step_hose(h: Dictionary, dt: float) -> void:
	var rope: PackedVector3Array = h["rope"]
	var prev: PackedVector3Array = h["prev"]
	var a := (h["outlet"] as Node3D).global_position
	var b := (h["tail"] as Node3D).global_position
	var seg := ROPE_LEN / float(ROPE_N - 1)
	for i in range(1, ROPE_N - 1):
		var vel := (rope[i] - prev[i]) * 0.97
		prev[i] = rope[i]
		rope[i] += vel + Vector3(0, -9.8, 0) * dt * dt
	# The hose goes into the nozzle's rear along the nozzle, and leaves the valve along its outlet
	# (Allan, 16/10: it met the nozzle side-on, as if not screwed in): the second and the
	# second-to-last points are held on those axes too.
	var into := (b - (h["mouth"] as Node3D).global_position).normalized()   # (out of the nozzle's rear)
	var out_dir := ((h["held"] as Node3D).global_basis * Vector3(-1, 0, 0)).normalized()   # (out of the valve's side outlet, -X)
	var legs: Array = h["legs"]
	for it in 10:
		rope[0] = a
		rope[1] = a + out_dir * seg
		rope[ROPE_N - 1] = b
		rope[ROPE_N - 2] = b + into * seg
		for i in ROPE_N - 1:
			var d := rope[i + 1] - rope[i]
			var l := d.length()
			if l < 0.00001:
				continue
			var fix := d * ((l - seg) / l)
			if i == 0:
				rope[i + 1] -= fix
			elif i + 1 == ROPE_N - 1:
				rope[i] += fix
			else:
				rope[i] += fix * 0.5
				rope[i + 1] -= fix * 0.5
		for i in range(2, ROPE_N - 2):   # a rubber hose does not fold: it pulls itself straight a little
			rope[i] = rope[i].lerp((rope[i - 1] + rope[i + 1]) * 0.5, 0.06)
		for i in range(2, ROPE_N - 2):   # never through his legs (R3 review: it ran through the left thigh)
			for bone: Array in legs:
				rope[i] = _off_segment(rope[i], (bone[0] as Callable).call(), (bone[1] as Callable).call(), LEG_R + HOSE_R)
	rope[0] = a
	rope[1] = a + out_dir * seg
	rope[ROPE_N - 2] = b + into * seg
	rope[ROPE_N - 1] = b
	h["rope"] = rope
	h["prev"] = prev
	var hose := h["hose"] as MeshInstance3D
	hose.global_transform = Transform3D.IDENTITY
	hose.mesh = _tube(rope)
	_couple(h, 0, a, out_dir)
	_couple(h, 1, b, into)


## `p` pushed out of the capsule round the segment from `s0` to `s1`, `r` in radius.
static func _off_segment(p: Vector3, s0: Vector3, s1: Vector3, r: float) -> Vector3:
	var d := s1 - s0
	var t := clampf((p - s0).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
	var c := s0 + d * t
	var away := p - c
	var l := away.length()
	if l >= r:
		return p
	if l < 1e-5:
		away = Vector3.FORWARD
		l = 1.0
	return c + away / l * r


## A crimped brass coupling over each end of the hose, sleeved onto the valve's outlet and into the
## nozzle's rear (Allan, 16/10: the bare hose only touched them, it did not look fitted).
func _couple(h: Dictionary, i: int, at: Vector3, along: Vector3) -> void:
	var ferrules: Array = h["ferrules"]
	while ferrules.size() <= i:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = HOSE_R * 1.45
		cyl.bottom_radius = HOSE_R * 1.45
		cyl.height = 0.03
		cyl.radial_segments = 12
		m.mesh = cyl
		m.material_override = StationBuilder.paint(Color(0.55, 0.45, 0.25), 0.35, 0.9)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = (h["hose"] as MeshInstance3D).layers
		m.top_level = true
		add_child(m)
		ferrules.append(m)
		_ferrules.append(m)
	var y := along.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	(ferrules[i] as MeshInstance3D).global_transform = Transform3D(Basis(x, y, x.cross(y)), at + y * 0.012)   # (half on the fitting, half on the hose)
	(ferrules[i] as MeshInstance3D).visible = true


func _tube(pts: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var up := Vector3.UP
	for i in pts.size():
		var tan := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tan.cross(up)
		if side.length() < 0.05:
			side = tan.cross(Vector3.RIGHT)
		side = side.normalized()
		var lift := side.cross(tan).normalized()
		var ring: Array = []
		for k in HOSE_SIDES:
			var ang := TAU * float(k) / float(HOSE_SIDES)
			var n := side * cos(ang) + lift * sin(ang)
			ring.append([pts[i] + n * HOSE_R, n])
		rings.append(ring)
	for i in pts.size() - 1:
		for k in HOSE_SIDES:
			var k2 := (k + 1) % HOSE_SIDES
			var p00: Array = rings[i][k]
			var p01: Array = rings[i][k2]
			var p10: Array = rings[i + 1][k]
			var p11: Array = rings[i + 1][k2]
			for tri in [[p00, p11, p10], [p00, p01, p11]]:   # (wound to face out: inside out, the black hose showed cream; R1)
				for v in tri:
					st.set_normal(v[1])
					st.add_vertex(v[0])
	return st.commit()


# ---------------------------------------------------------------- the powder

func _make_jet() -> void:
	# A real dry-powder discharge: a hard white jet out of the mouth that breaks up into billowing,
	# turbulent clouds, not an even fan. The jet carries turbulence now (it was 0, which drew a
	# regular arc of beads — Allan: "parece que foi feito só com código"), a wide spread of speeds,
	# and feeds a thicker, slower cloud that rolls and drifts.
	# The jet: many small, fast, faint grains close to the mouth that pile into a dense opaque core
	# and blur together (big bright grains read as separate snowflakes in the air, Allan). The cloud
	# behind it carries the billowing volume.
	_jet = _emitter(2800, 0.85, 9.0, 3.0, 12.0, 2.4, 5.2, 0.9, Vector2(0.045, 0.045), 1.3, 3.6, 0.22)
	_cloud = _emitter(620, 3.2, 28.0, 1.1, 3.6, 0.85, 1.5, 0.45,
		 Vector2(0.34, 0.34), 0.9, 8.5, 0.17)
	# The jet as streaks along its flight (R2-R5 reviews: round puffs, from the side a string of cotton
	# balls): each quad stands along its own velocity, long and thin, turned to the eye about it.
	# The jet's grains billboard to the camera as little puffs, not streaks drawn along their flight
	# (those read as thin feathers across the cloud, Allan). Just the near, fast grains, blurred by
	# speed into the body of the discharge; the cloud does the volume.
	var streak := (_jet.draw_pass_1 as QuadMesh)
	streak.size = Vector2(0.1, 0.1)
	_mouth.add_child(_jet)
	_mouth.add_child(_cloud)
	for p in [_jet, _cloud]:   # (they leave the horn 3 cm out of its mouth)
		(p as Node3D).position = Vector3(0, 0, 0.015)   # (from just inside the open cone)
	if _floor == null:   # the floor, for the powder to settle on: a slab under it, not a height field
		# (R7 review: the height field took the panel's top for ground, and from 1.6 m or closer the
		# jet rose off it in a grey column beside the horn, never reaching the flames)
		_floor = GPUParticlesCollisionBox3D.new()
		_floor.size = Vector3(40, 1.0, 40)
		_floor.top_level = true
		add_child(_floor)
	_floor.global_position = Vector3(player.global_position.x, player.global_position.y - 0.5, player.global_position.z)   # (the floor he stands on now)


func _emitter(amount: int, life: float, spread: float, v0: float, v1: float, damp0: float, damp1: float, turb: float, size: Vector2, grow0: float, grow1: float, alpha: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	p.fixed_fps = 0          # (stepped at a fixed 30 a second, each step's puffs left together: a string of beads; R2)
	p.fract_delta = true
	p.interpolate = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-4, -3, -6), Vector3(8, 6, 8))
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0, -1)
	mat.spread = spread
	mat.initial_velocity_min = minf(v0, v1) * 0.8
	mat.initial_velocity_max = maxf(v0, v1)
	mat.damping_min = minf(damp0, damp1)
	mat.damping_max = maxf(damp0, damp1)
	mat.gravity = Vector3(0, -0.15, 0)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE   # (out of the mouth's opening, not one point)
	mat.emission_sphere_radius = 0.012
	mat.collision_mode = ParticleProcessMaterial.COLLISION_RIGID   # (it piles against walls and settles on the floor, never through)
	mat.collision_friction = 0.8
	mat.collision_bounce = 0.0
	mat.collision_use_scale = true
	mat.angle_min = 0.0
	mat.angle_max = 360.0
	mat.angular_velocity_min = -40.0
	mat.angular_velocity_max = 40.0
	if turb > 0.0:
		mat.turbulence_enabled = true
		mat.turbulence_noise_strength = turb
		mat.turbulence_noise_scale = 1.3          # bigger eddies: rolling clouds, not a fine fizz
		mat.turbulence_noise_speed = Vector3(0.4, 0.4, 0.4)   # the eddies churn, so the cloud boils
		mat.turbulence_influence_min = 0.2
		mat.turbulence_influence_max = 0.8        # it takes hold as the powder slows, breaking the jet up
	var grow := Curve.new()
	grow.add_point(Vector2(0, grow0 * 0.35))   # (born the mouth's width: at 6 mm nothing showed leaving it; R2. Bigger hid the nozzle)
	grow.add_point(Vector2(0.35, grow0 * 0.4 + grow1 * 0.25))
	grow.add_point(Vector2(1, grow1))
	grow.max_value = grow1
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	mat.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.05, 1.0])   # (dense from the mouth: it only showed 1.6 m out; R1)
	fade.colors = PackedColorArray([Color(0.92, 0.9, 0.85, alpha * 0.8), Color(0.9, 0.88, 0.83, alpha), Color(0.85, 0.83, 0.8, 0.0)])   # (warm white: cool grey read as a lilac beam)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	mat.color_ramp = ramp
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = size
	var draw := StandardMaterial3D.new()
	draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw.vertex_color_use_as_albedo = true
	draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw.particles_anim_h_frames = 1
	draw.particles_anim_v_frames = 1
	draw.albedo_texture = _puff_texture()
	# Lit by the room and the flashlight like any dust (unshaded, it glowed white in the dark), a
	# little of its own pale so it still reads; soft where it meets the nozzle, a wall or the floor
	# (it cut hard into them, as if inside the model), and faded right at the eye.
	draw.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	draw.disable_receive_shadows = true
	draw.emission_enabled = true
	draw.emission = Color(0.45, 0.45, 0.44)
	draw.emission_energy_multiplier = 0.1   # (a trace: the room light and the beam show it, not itself; R1)
	draw.proximity_fade_enabled = true
	draw.proximity_fade_distance = 0.18
	draw.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	draw.distance_fade_min_distance = 0.06   # (faded only right at the eye: at 0.25-0.7 m the first 30 cm out of the horn never showed; R3)
	draw.distance_fade_max_distance = 0.22
	quad.material = draw
	p.draw_pass_1 = quad
	return p


## A puff of powder: noisy, soft at the edges (a plain radial dot read as a white balloon).
static func _puff_texture() -> Texture2D:
	if _puff:
		return _puff
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.06
	n.fractal_octaves = 5          # more octaves: fine wisps over the big lumps, like real powder
	n.seed = 7
	# a second, coarser noise warps the edge, so the puff is a ragged clump, not a soft disc
	var warp := FastNoiseLite.new()
	warp.noise_type = FastNoiseLite.TYPE_SIMPLEX
	warp.frequency = 0.03
	warp.seed = 19
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_LA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5, y - size * 0.5).length() / (size * 0.5)
			d += 0.35 * warp.get_noise_2d(x, y)   # ragged outline
			var edge := clampf(1.0 - d, 0.0, 1.0)
			edge = edge * edge * (3.0 - 2.0 * edge)
			var cloud := 0.45 + 0.55 * n.get_noise_2d(x, y)   # more contrast: lumps and holes
			var a := clampf(edge * cloud * 1.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_puff = ImageTexture.create_from_image(img)
	return _puff
