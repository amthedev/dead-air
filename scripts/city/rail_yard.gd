class_name RailYard
extends CitySet
## CAM-02, the rail yard (MISSION_01 §4). Reliable feed: rain, the tipped freight car across the
## main track and the west gate with a chain. Mara crosses it live if she takes the long route.

# The west gate (two chain-link leaves on the fence's posts, chained shut by GateChain) stands in
# the west fence south of the tipped car, in the camera's clear view: behind the car (where it was)
# the CCTV never showed the chain that signal S07 reports (PLAYTEST_02 item 7).
const GATE := Vector3(-9.0, 0.0, 3.5)
const HINGE_POST := 1.55     # the hinge posts' centres either side of the gate's centre
const LEAF_TUBE := 0.03      # 60 mm galvanized tube (GateChain.STILE_R)
const LEAF_TOP := 2.07
# The long route crosses the yard on the camera side of the tipped freight car (lying across both
# tracks at 28°), over the two tracks by their level crossings (concrete panels at rail height,
# 19 cm, with ramps), and ends at the chained gate, beside the chain (she does not hide it).
const PATH := [Vector3(9, 0, 4.5), Vector3(5.6, 0, 4.57), Vector3(4.3, 0.19, 4.6), Vector3(1.7, 0.19, 4.6),
	Vector3(0.4, 0, 4.6), Vector3(-0.4, 0, 4.5), Vector3(-1.7, 0.19, 4.3), Vector3(-4.3, 0.19, 4.05),
	Vector3(-5.6, 0, 3.9), Vector3(-6.4, 0, 3.55), Vector3(-8.3, 0, 2.85)]
# From the gate (she found it chained) north along the fence, past the tipped car's west end and
# out of sight behind it, towards the footbridge.
const NORTH_PATH := [Vector3(-8.3, 0, 2.85), Vector3(-7.4, 0, 1.6), Vector3(-6.6, 0, -0.4), Vector3(-6.6, 0, -3.2),
	Vector3(-5.0, 0, -7.6)]
# Down off the footbridge, outside the yard, she makes for the goods depot and passes behind its
# west corner (the camera sees all the open ground out there).
const BEYOND_PATH := [Vector3(-15.0, 0, -13.6), Vector3(-17.0, 0, -20.0), Vector3(-17.2, 0, -31.0)]
const CROSSINGS := [Vector2(3.0, 4.4), Vector2(-3.0, 4.2)]   # track x, centre z (PATH crosses both)
const AT_GATE := Vector3(-0.7, 0, 0.65)   # facing the chain from the end of PATH
const OVERPASS_PATH := [Vector3(9, 0, 4), Vector3(9.0, 0, 2.0), Vector3(9.0, 0, 0.5), Vector3(7.0, 3.5, -8.0), Vector3(-10.5, 3.5, -12.6), Vector3(-15.0, 0, -13.6)]


func _build() -> void:
	# On the near lamp post (5 m up, beside its pole), looking across the yard to the west fence: the
	# tipped car and the main track to the right, the chained gate lit by its own lamp on the left,
	# 8 m away (from the old spot east of the car the car hid the gate).
	camera.position = Vector3(-2.3, 4.6, 7.7)
	camera.fov = 57.0
	camera.look_at(Vector3(-6.9, 1.5, 1.5), Vector3.UP)
	slab(Vector3(160, 0.2, 160), Vector3(0, -0.1, -6), "ground")
	# Two tracks: rails seated on the sleepers (QA: they were sunk 7 cm into them).
	var track := Node3D.new()
	track.name = "Tracks"
	add_child(track)
	for x in [-3.0, 3.0]:
		for rail in [-0.7, 0.7]:
			StationBuilder.box(track, Vector3(0.1, 0.12, 40), Vector3(x + rail, 0.13, -6), StationBuilder.surface("rust"))
	for z in range(-24, 14, 1):
		for x in [-3.0, 3.0]:
			StationBuilder.box(track, Vector3(2.0, 0.08, 0.22), Vector3(x, 0.03, z), StationBuilder.surface("concrete_old"))
	for c in CROSSINGS:
		_level_crossing(track, c.x, c.y)
	# Freight car tipped on its side across the main track.
	var car := _prop("res://assets/models/city/freight_car.glb", Vector3(0.0, 1.45, -4.0), 28.0)
	car.rotation_degrees.x = 82.0   # tipped onto its side
	_grime(car)
	# West fence: CC0 chain-link panels along x = −9, laid out from the gate both ways (a 1.95 m
	# panel spans fz..fz+1.95 with a post at fz); the two posts beside the gate are its hinge posts.
	var fence := Node3D.new()
	fence.name = "WestFence"
	add_child(fence)
	var fz := GATE.z - HINGE_POST
	Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_post", Vector3(-9.0, 0, fz), 0.0, "city")
	while fz > -21.0:
		fz -= 1.95
		_see_through(Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_double", Vector3(-9.0, 0, fz), 90.0, "city"))
		Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_post", Vector3(-9.0, 0, fz), 0.0, "city")
	fz = GATE.z + HINGE_POST
	while fz < 14.0:
		Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_post", Vector3(-9.0, 0, fz), 0.0, "city")
		_see_through(Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_double", Vector3(-9.0, 0, fz), 90.0, "city"))
		fz += 1.95
	Kit.piece(fence, "modular_chainlink_fence", "modular_chainlink_fence_post", Vector3(-9.0, 0, fz), 0.0, "city")
	var gate := _west_gate()
	gate.set_meta("qa_attach", fence)   # it hangs on the fence's posts (world QA)
	# The chain round the two meeting stiles; GateChain's frame is the gate's (+Z faces the yard).
	var chain := GateChain.new()
	chain.name = "GateChain"
	chain.position = GATE
	chain.rotation_degrees.y = 90.0
	chain.set_meta("qa_attach", fence)   # on the gate, which hangs on the fence (world QA)
	add_child(chain)
	# A yard lamp over the gate, so the chain reads on the feed (it stood in the dark).
	var gate_lamp := lamp_post(Vector3(-8.1, 0, 6.3), 5.5, -158.0)   # south of it, the arm over the gate
	gate_lamp.light_color = Color(1.0, 0.62, 0.32)
	gate_lamp.light_energy = 2.4   # with the camera's infrared, more burnt the gate white
	gate_lamp.omni_range = 10.0
	# Footbridge over the tracks (the way around): a ramp up beside the east track, a deck over both
	# tracks and the fence on four piers, a ramp down outside the yard. Mara walks its top.
	var p: Array = OVERPASS_PATH
	var bridge := Node3D.new()
	bridge.name = "Footbridge"
	add_child(bridge)
	for k in [2, 3, 4]:
		var part := span_slab(p[k], p[k + 1], 1.8 if k != 3 else 2.0, 0.3, "concrete_old")
		part.reparent(bridge)
		for side in [-1.0, 1.0]:
			var rail := span_slab(p[k] + Vector3(0, 1.0, 0), p[k + 1] + Vector3(0, 1.0, 0), 0.05, 0.06, "rust")
			rail.position += rail.transform.basis.x.normalized() * side * (0.85 if k != 3 else 0.95)
			rail.reparent(bridge)
	var deck_a: Vector3 = p[3]
	var deck_b: Vector3 = p[4]
	for t in [0.0, 0.4, 0.76, 1.0]:   # piers clear of the rails (x ±2.3..3.7) and of the fence
		var at := deck_a.lerp(deck_b, t)
		StationBuilder.box(bridge, Vector3(0.6, at.y - 0.3, 0.6), Vector3(at.x, (at.y - 0.3) * 0.5, at.z), StationBuilder.surface("concrete_old"))
	# A yard lamp north of the deck, between the tracks, its arm over it: in the dark her walk
	# across read as a figure in mid-air.
	var deck_lamp := lamp_post(Vector3(-1.0, 0, -12.6), 6.5, 0.0)
	deck_lamp.light_energy = 2.0
	deck_lamp.omni_range = 9.0
	deck_lamp.shadow_enabled = false
	# Yard clutter and the catenary poles.
	cc0("covered_car", Vector3(8.5, 0, -11.5), 75.0)
	# The two drums under the camera: their glossy red went flat white in the infrared; dulled.
	_grime(cc0("Barrel_01", Vector3(-6.5, 0, 5.5), 0.0))
	_grime(cc0("Barrel_01", Vector3(-7.1, 0, 5.1), 40.0))
	cc0("old_tyre", Vector3(4.2, 0, 6.2), 0.0)
	cc0("metal_trash_can", Vector3(-7.6, 0, -1.0), 70.0)
	cc0("concrete_road_barrier_02", Vector3(1.5, 0, 8.6), 10.0)
	for z in [-16.0, 1.0]:   # catenary poles clear of the tipped car
		Kit.piece(self, "modular_electricity_poles", "preset_01_pole", Vector3(5.2, 0, z), 0.0, "city")
	# One sodium yard light still working.
	var light := lamp_post(Vector3(11.0, 0, -4.5), 8.0, 180.0)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 3.0
	var near := lamp_post(Vector3(-2.0, 0, 7.55), 6.0, -40.0)   # it carries the CCTV camera
	near.light_energy = 3.2
	# Background: the goods depot with its loading doors closes the yard to the north, a block of
	# flats stands beyond the west fence, and a second car waits on the far track.
	building(Vector3(-16.0, 0.0, -26.5), 8, 2, "modular_factory_facade",
		["wall_door_garage_door_01", "wall_door_garage_double_01", "wall_standard_standard_01", "wall_door_garage_door_02"],
		["wall_window_centered_double_01", "wall_window_tall_small_01", "wall_standard_standard_01"], 0.0, 12.0, 0.08)
	building(Vector3(-22.0, 0.0, 6.0), 6, 4, "modular_urban_apartments_facade",
		["wall_door_centered_large_01", "wall_window_centered_large_01"],
		["wall_window_centered_large_02", "wall_window_centered_double_01", "wall_window_offset_small_03"], 90.0, 9.0, 0.2)
	var dock := lamp_post(Vector3(-3.0, 0, -24.8), 7.0, 0.0)   # a lamp over the loading doors
	dock.light_color = Color(1.0, 0.6, 0.3)
	dock.omni_range = 18.0
	dock.shadow_enabled = false
	var waiting := _prop("res://assets/models/city/freight_car.glb", Vector3(3.0, 0.0, -18.5), 0.0)
	waiting.name = "WaitingCar"
	_grime(waiting)
	add_rain(Vector3(22, 12, 20), Vector3(-2, 10, -6))
	add_rain_ripples(Rect2(-13, -16, 22, 20), 0.012)   # the yard's ground


## The west gate: two leaves of 60 mm galvanized tube with chain-link fabric (the fence's own,
## see-through), hung on the fence's hinge posts by strap hinges and collars. Built here rather than
## taken from Meshy: the Meshy gate's fabric was an opaque sheet a chain could not pass through, and
## it carried a padlock of its own. Local frame as GateChain's: +X along the gate, +Z to the yard.
func _west_gate() -> Node3D:
	var gate := Node3D.new()
	gate.name = "WestGate"
	gate.position = GATE
	gate.rotation_degrees.y = 90.0
	add_child(gate)
	var steel := StationBuilder.paint(Color(0.47, 0.49, 0.48), 0.55, 0.55)
	var r := LEAF_TUBE
	var post_r := 0.042   # the kit post's tube (its 75 mm is the foot plate)
	for side in [-1.0, 1.0]:
		var inner: float = side * GateChain.STILE_X
		var outer: float = side * (HINGE_POST - post_r - 0.03 - r)   # 30 mm hinge gap
		var bottom := 0.07
		for x in [inner, outer]:
			StationBuilder.cylinder(gate, r, LEAF_TOP - bottom, Vector3(x, (LEAF_TOP + bottom) * 0.5, 0), Vector3.ZERO, steel)
			var cap := MeshInstance3D.new()   # the tube's domed cap
			var dome := SphereMesh.new()
			dome.radius = r
			dome.height = r
			dome.is_hemisphere = true
			cap.mesh = dome
			cap.material_override = steel
			cap.position = Vector3(x, LEAF_TOP, 0)
			gate.add_child(cap)
		var span := absf(outer - inner) - 2.0 * r + 0.01   # rails set 5 mm into the stiles
		var mid := (inner + outer) * 0.5
		for y in [0.12, 1.1, LEAF_TOP - 0.05]:
			StationBuilder.cylinder(gate, 0.021, span, Vector3(mid, y, 0), Vector3(0, 0, 90), steel)
		# Fabric: the fence panel (1.914 x 2.37 m, spanning local −x from its origin) scaled into the
		# frame, its edges tucked into the tubes as the ties pull them.
		var width := absf(outer - inner) - 2.0 * r + 0.02
		var sx := width / 1.914
		var sy := (LEAF_TOP - 0.05 - 0.12) / 2.37
		var right: float = maxf(inner, outer) - r + 0.01
		var fabric := Kit.piece(gate, "modular_chainlink_fence", "modular_chainlink_fence_double", Vector3(right + 0.038 * sx, 0.12 - 0.06 * sy, 0), 0.0, "city")
		fabric.mesh = _wire_only(fabric.mesh)   # the panel's own rails and bolts stay out of the leaf
		_see_through(fabric)
		fabric.scale = Vector3(sx, sy, 0.25)   # the kit panel is a 49 mm slab: thinned so the rails show
		# Strap hinges: a collar round the post, a strap across the gap to a collar on the stile.
		for y in [0.35, 1.78]:
			var post_x: float = side * HINGE_POST
			StationBuilder.cylinder(gate, post_r + 0.008, 0.07, Vector3(post_x, y, 0), Vector3.ZERO, steel)
			StationBuilder.cylinder(gate, r + 0.007, 0.06, Vector3(outer, y, 0), Vector3.ZERO, steel)
			var gap: float = absf(post_x - outer) - post_r - r
			StationBuilder.box(gate, Vector3(gap + 0.02, 0.04, 0.014), Vector3(outer + side * (r + gap * 0.5), y, 0), steel)
	return gate


## A level crossing: concrete panels flush with the rail tops (19 cm) between and beside the rails,
## set on the sleepers, with a 1.3 m ramp (8°) down to the ground on each side.
func _level_crossing(parent: Node3D, x: float, z: float) -> void:
	var concrete := StationBuilder.surface("concrete_old")
	var width := 1.6
	StationBuilder.box(parent, Vector3(1.24, 0.12, width), Vector3(x, 0.13, z), concrete)   # 3 cm flangeways
	for side in [-1.0, 1.0]:
		StationBuilder.box(parent, Vector3(0.52, 0.12, width), Vector3(x + side * 1.04, 0.13, z), concrete)
		var ramp := span_slab(Vector3(x + side * 1.3, 0.19, z), Vector3(x + side * 2.6, 0.0, z), width, 0.12, "concrete_old")
		ramp.reparent(parent)


static var _wire_mesh: ArrayMesh
static var _wire_mat: StandardMaterial3D


## The kit panel's fabric alone (surface 0; surface 1 is its posts and rails).
static func _wire_only(src: Mesh) -> ArrayMesh:
	if _wire_mesh == null:
		_wire_mesh = ArrayMesh.new()
		_wire_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(0))
		_wire_mesh.surface_set_material(0, src.surface_get_material(0))
	return _wire_mesh


## Chain-link you can see through: the kit's wire texture came as a JPG (no alpha), so its holes
## rendered as a black sheet. A cut-out copy (alpha from the wire, made from that JPG) instead.
static func _see_through(panel: MeshInstance3D) -> void:
	if _wire_mat == null:
		var base := panel.get_active_material(0) as StandardMaterial3D
		_wire_mat = base.duplicate() as StandardMaterial3D if base else StandardMaterial3D.new()
		_wire_mat.albedo_texture = load("res://assets/models/cc0/modular_chainlink_fence/textures/modular_chainlink_fence_wire_cut_1k.png")
		_wire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_wire_mat.alpha_scissor_threshold = 0.5
		_wire_mat.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		_wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	panel.set_surface_override_material(0, _wire_mat)


var _follower: Node3D
var _follower_anim: AnimationPlayer


const RAMP_T := 0.4   # seconds to get up to pace, and to stop


## Where a walker is `t` seconds into a list of beats — ["walk", points] at `speed` m/s (easing in
## and out over RAMP_T), ["stand", seconds, clip, facing] or ["away", seconds] (out of sight) — by
## distance along the lines, so the pace is even. "v" is the speed at that moment.
static func walk_state(beats: Array, t: float, speed: float) -> Dictionary:
	var left := t
	var last := {}
	for beat in beats:
		if beat[0] == "walk":
			var pts: Array = beat[1]
			var total := 0.0
			for i in pts.size() - 1:
				total += (pts[i] as Vector3).distance_to(pts[i + 1])
			var dur := total / speed + RAMP_T
			if left <= dur:
				var d: float
				var v: float
				if left < RAMP_T:
					d = speed * left * left / (2.0 * RAMP_T)
					v = speed * left / RAMP_T
				elif left > dur - RAMP_T:
					var r := dur - left
					d = total - speed * r * r / (2.0 * RAMP_T)
					v = speed * r / RAMP_T
				else:
					d = speed * (left - RAMP_T * 0.5)
					v = speed
				for i in pts.size() - 1:
					var seg := (pts[i] as Vector3).distance_to(pts[i + 1])
					if d <= seg or i == pts.size() - 2:
						var a: Vector3 = pts[i]
						var b: Vector3 = pts[i + 1]
						return {"pos": a.lerp(b, clampf(d / maxf(seg, 0.001), 0.0, 1.0)), "dir": b - a, "moving": true, "v": v}
					d -= seg
			left -= dur
			var n := pts.size()
			last = {"pos": pts[n - 1], "dir": (pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)}
		elif beat[0] == "away":
			if left <= float(beat[1]):
				return {"done": true}
			left -= float(beat[1])
		else:
			if left <= float(beat[1]):
				return {"pos": last["pos"], "dir": beat[3], "moving": false, "clip": beat[2], "v": 0.0}
			left -= float(beat[1])
	return {"done": true}


## Poses a walker from walk_state: placed, turned the way she goes, the walk clip matched to her
## pace (`stand_speed` for the clip she stands in).
func _pose_walker(fig: Node3D, anim: AnimationPlayer, state: Dictionary, walk_clip: String, stand_speed: float, is_mara: bool) -> void:
	fig.visible = not state.has("done")
	if state.has("done"):
		fig.remove_meta("yaw_t")
		return
	fig.position = state["pos"]
	# She turns at a person's pace (at most 270°/s), not in one frame.
	var dir: Vector3 = state["dir"]
	if Vector2(dir.x, dir.z).length() > 0.01:
		var want := atan2(-dir.x, -dir.z)   # look_at's yaw for that direction
		var yaw := want
		if fig.has_meta("yaw_t"):
			var dt := clampf(_clock - float(fig.get_meta("yaw_t")), 0.0, 0.5)
			var cur: float = fig.rotation.y
			yaw = cur + clampf(wrapf(want - cur, -PI, PI), -deg_to_rad(270.0) * dt, deg_to_rad(270.0) * dt)
		fig.set_meta("yaw_t", _clock)
		fig.rotation = Vector3(0, yaw, 0)
	var clip: String = walk_clip if state["moving"] else str(state.get("clip", "Idle"))
	if is_mara:
		play_mara(clip)
	elif anim and anim.current_animation != clip and anim.has_animation(clip):
		anim.play(clip, 0.3)
	if anim:
		anim.speed_scale = pace_for(walk_clip, float(state["v"])) if state["moving"] else stand_speed


## The tape's beats: across the yard looking back twice, a while at the chain, then off north.
static func _tape_beats() -> Array:
	var p: Array = PATH
	var back := Vector3(1, 0, 0.2)
	return [["walk", p.slice(0, 8)], ["stand", 0.9, "Short_Breathe_and_Look_Around", back],
		["walk", p.slice(7, 10)], ["stand", 0.9, "Short_Breathe_and_Look_Around", back],
		["walk", p.slice(9)], ["stand", 1.2, "Short_Breathe_and_Look_Around", AT_GATE], ["walk", NORTH_PATH]]


## Recording "cam02_d3" (D3 02:09:30 onwards, 6 s per second): Mara crosses the yard looking back
## twice, stands at the chained gate, and goes off north along the fence behind the tipped car;
## forty seconds later (6.6 s of tape) a second figure with her exact gait does the same, gone
## behind the car before the tape's 20 s run out. Sped up like the tape: an even 3.6 m/s on screen,
## the walk clip matched to it.
const TAPE_SPEED := 3.6
const TAPE_START := 0.3
const TAPE_FOLLOWER := 6.6


func pose_recording(_recording: String, t: float) -> void:
	set_rain(true)
	var beats := _tape_beats()
	mara_figure()
	var mt := t - TAPE_START
	_pose_walker(_mara, _mara_anim, walk_state(beats, mt, TAPE_SPEED) if mt > 0.0 else {"done": true}, "Walking_Woman", 2.0, true)
	if _follower == null:
		_follower = mara_double()
		var players := _follower.find_children("*", "AnimationPlayer", true, false)
		_follower_anim = players[0] if not players.is_empty() else null
	var ft := mt - TAPE_FOLLOWER
	_pose_walker(_follower, _follower_anim, walk_state(beats, ft, TAPE_SPEED) if ft > 0.0 else {"done": true}, "Walking_Woman", 2.0, false)


## Live: she walks at her own pace (the clip's) across what the camera sees, posed every frame on
## this set's own clock (the night runs fast while she travels), and spends the rest of each stretch
## where the camera does not see her: at the gate when she finds it chained (unwarned, the ten
## minutes the route costs her), behind the car on her way round to the footbridge, and beyond the
## goods depot once she is over. A walk once started is finished on screen, whatever the night does
## meanwhile (a warning at the gate, the stretch ending early): she never vanishes in view.
var _live := false        # posed by sync() (the camera bank), not by a tape
var _live_beats: Array = []
var _live_seg := ""
var _live_clip := "Walking_Woman"
var _walk_t := 0.0
var _clock := 0.0   # this set's own running time (game time: the Movie Maker records it right)


func _process(delta: float) -> void:
	_clock += delta
	if not _live:
		return
	if _live_beats.is_empty():
		mara_figure().visible = false
		return
	_walk_t += delta
	var state := walk_state(_live_beats, _walk_t, float(WALK_PACE[_live_clip]))
	_pose_walker(mara_figure(), _mara_anim, state, _live_clip, 1.0, true)
	if state.has("done"):
		_live_beats = []


func sync(sim: Simulation) -> void:
	set_rain(true)
	mara_figure()
	_live = true
	var seg := sim.mara.current_segment() if sim.mara.state == MaraAgent.EN_ROUTE and sim.mara.route_id == "long" else {}
	var id := str(seg.get("id", ""))
	if id == _live_seg:
		return
	_live_seg = id
	if id != "yard_street" and id != "yard_cross":
		return   # elsewhere on her way: whatever walk is under way plays out
	_live_clip = "Injured_Walk" if sim.mara.injured else "Walking_Woman"
	var speed := float(WALK_PACE[_live_clip])
	var rate := maxf(sim.clock.scale * (Sim.pace() if Sim.sim == sim else 1.0), 0.01)   # sim s per wall s
	_walk_t = sim.mara.segment_elapsed / rate   # a loaded game picks up where the night says she is
	var over: Array = OVERPASS_PATH
	var beyond: Array = BEYOND_PATH
	if id == "yard_street":   # she walks into the yard in the stretch's last seconds
		var start: Vector3 = PATH[0]
		var seg_real := float(seg.get("minutes", 1.0)) * 60.0 / rate
		_live_beats = [["away", maxf(seg_real - 2.0 / speed - RAMP_T, 0.0)], ["walk", [start + Vector3(0, 0, 2), start]]]
	elif sim.world.is_flag("mara.knows_overpass"):
		_live_beats = [["walk", over + beyond.slice(1)]]
	else:
		# Behind the car she walks round to the footbridge's foot (30 s), then up and over it.
		_live_beats = [["walk", PATH], ["stand", 40.0, "Short_Breathe_and_Look_Around", AT_GATE],
			["walk", NORTH_PATH], ["away", 30.0], ["walk", over.slice(3) + beyond.slice(1)]]


## The cars' cream paint under years of soot and rain, and matt: the camera's infrared lamp turned
## the near one into a flat white block (no ribs, no rust), so its own colour goes down and its
## sheen goes away. A copy of each material: the imported one is shared.
func _grime(car: Node3D) -> void:
	for node in car.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var base := mi.get_active_material(i) as BaseMaterial3D
			if base == null:
				continue
			var m := base.duplicate() as BaseMaterial3D
			m.albedo_color = base.albedo_color * Color(0.56, 0.54, 0.5)
			m.roughness = maxf(base.roughness, 0.85)
			m.metallic_specular = 0.25
			mi.set_surface_override_material(i, m)
