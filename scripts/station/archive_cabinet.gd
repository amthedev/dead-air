class_name ArchiveCabinet
extends Console
## A four-drawer steel filing cabinet in the archive (CHAPTER_03 §2.5), from Meshy (realistic, the
## bottom drawer cut out with Auto Split: dev/articulate). It stands there every night: locked until
## night three (its key is not on the ring: a rattle and a line, data/locks.json "archive_cabinet").
## The top drawer holds the city's traction plans (A0). The bottom one is dented and jammed; once
## Hellem has forced it (G214, flag found.drawer214, carried) it stands open on every night after,
## stuffed with shift notes, and can be read.
##
## Nothing here moves by itself: the forced drawer waits for her hand (Station.hellem_touches), then
## strains, gives with a jolt and runs out on its runners against their stop; the locked drawer
## jerks only when the operator pulls it, against its bolt.

const MODEL := preload("res://assets/models/articulated/filing_cabinet.scn")
const SIZE := Vector3(0.49, 1.3, 0.76)
const BACK := 0.07           # the model moved forward: its back 2 cm off the archive wall
## The bottom drawer's front (console-local, measured on the model: its pivot at z 0.342 and the
## front's face 4.2 cm before it, plus BACK), its half width and top.
const DRAWER_FRONT := 0.4535
const DRAWER_HALF_W := 0.235
const DRAWER_TOP := 0.43
## How far the dented drawer runs out before its bent runner stops it, with room before it.
const DRAWER_TRAVEL := 0.22
## How far Hellem's shoes reach in front of where she stands (her root), towards what she faces:
## measured on her skin over the lamp search at the cabinet spot (15/10: 26.5 cm). Where she stands
## to force it decides how far it comes out, the same tonight and on every night after.
const SHOE_REACH := 0.265
const FORCE_HOLD := 0.45     # seconds it strains in her hand before it gives
const FORCE_JOLT := 0.04     # the jolt as it comes free of the dent
const FORCE_CATCH := 0.09
const RUN_FRICTION := 1.6    # m/s² its runners brake it by, dry and bent
const STOP_SPEED := 0.35     # m/s it hits its runner stop at (the clank)
const RUN_MIN := 0.005       # less room than this past the jolt and it does not run on
const CLEAR := 0.01          # never closer than this to anyone's shins or shoes
## The locked drawer yanked by the operator: it comes out to the bolt (BOLT_PLAY) and is stopped
## dead, springs back against the frame, and its loose front chatters in the runners.
const BOLT_PLAY := 0.007
const YANK_SPEED := 0.32     # m/s as the hand jerks it
const YANK_HOLD := 0.16      # seconds the hand keeps pulling against the bolt
const YANK_AGAIN := 0.42     # seconds after the first, a second, softer tug (nobody tries a locked drawer once)
const YANK_SOFT := 0.7       # the second tug's speed, as a share of the first

var _bottom: Node3D
var _opened: bool = false
var _model: Node3D
var _seen: bool = false          # past the first refresh: a drawer found forced is posed, not animated
var _z0: float = 0.0             # the drawer pivot's shut position
## The forced drawer: "" shut | "waiting" for her hand | "forcing" | "running" | "open".
var _drawer: String = ""
var _wait_t: float = 0.0
var _force: Motion.Breakaway
var _run: Motion.Drive
var _run_x: float = 0.0          # metres out of the cabinet
var _strain_rock: float = 0.0    # degrees the front rocks while she strains at it
## The locked drawer against its bolt.
var _rattle: Motion.Spring       # metres out (0 shut against the frame .. BOLT_PLAY on the bolt)
var _wobble: Motion.Spring       # degrees its loose front pitches in the runners
var _yank_t: float = -1.0
var _tugs_left: int = 0


func _build() -> void:
	var model := instance_model(MODEL, Vector3(0, 0, BACK))
	_model = model
	_bottom = joint(model, "bottom_drawer")
	_z0 = _bottom.position.z
	# The drawer's body behind its front (the model is only the front): a steel tray, open on top.
	var steel := StationBuilder.paint(Color(0.3, 0.32, 0.3), 0.6, 0.5)
	for spec in [[Vector3(0.4, 0.012, 0.52), Vector3(0, -0.12, -0.3)],
			[Vector3(0.012, 0.22, 0.52), Vector3(-0.2, -0.015, -0.3)],
			[Vector3(0.012, 0.22, 0.52), Vector3(0.2, -0.015, -0.3)],
			[Vector3(0.4, 0.22, 0.012), Vector3(0, -0.015, -0.56)]]:
		var wall := StationBuilder.box(_bottom, spec[0], spec[1], steel)
		wall.set_meta("qa_attach", _bottom)
	# Out of the cabinet the drawer is solid too (the player walked through the open drawer).
	var tray := AnimatableBody3D.new()
	tray.name = "DrawerBody"
	tray.sync_to_physics = false
	var tray_shape := CollisionShape3D.new()
	var tray_box := BoxShape3D.new()
	tray_box.size = Vector3(0.44, 0.3, 0.56)
	tray_shape.shape = tray_box
	tray_shape.position = Vector3(0, -0.02, -0.24)
	tray.add_child(tray_shape)
	_bottom.add_child(tray)
	add_blocker(Vector3(SIZE.x, SIZE.y, SIZE.z), Vector3(0, SIZE.y * 0.5, BACK))
	add_interactable("console.cabinet", Vector3(SIZE.x + 0.1, SIZE.y, 0.4), Vector3(0, SIZE.y * 0.5, BACK + SIZE.z * 0.5))
	_rattle = Motion.Spring.new(7.0, 0.35, 0.0, BOLT_PLAY, 0.35)
	_rattle.hit_stop.connect(_on_rattle_hit)
	_wobble = Motion.Spring.new(11.0, 0.12, -1.2, 1.2, 0.3)


func _refresh(delta: float) -> void:
	if _drawer == "" and Sim.sim.locks.state("cabinet_drawer") == Locks.DONE:
		if not _seen:   # opened on an earlier night, or in a loaded save: it already stands out
			_pose_open()
		else:   # the key unlocked the cabinet this night: the jammed drawer gives with it, right away
			_begin_forcing()
	_seen = true
	_step_forced(delta)
	_step_rattle(delta)
	_bottom.position.z = _z0 + _run_x + _rattle.x
	_bottom.rotation_degrees.x = _wobble.x + _strain_rock


## The forced drawer, moved by what moves it: her hand on it (or, after Station.TOUCH_WAIT, the
## night going on without that pose), the strain, the jolt free of the dent (clank), the run out on
## its runners (a scrape) braked by their friction, and the knock on its stop.
## The jammed bottom drawer gives as the cabinet is unlocked: it strains against its dent, then
## jolts free with a clank and runs out on its runners (no hand waits on it — the key did it).
func _begin_forcing() -> void:
	_drawer = "forcing"
	_force = Motion.Breakaway.new(FORCE_HOLD, FORCE_JOLT, FORCE_CATCH, 0.6)
	_force.gave.connect(func() -> void:
		AudioDirector.play_at("clank", to_global(Vector3(0, 0.25, DRAWER_FRONT)), get_parent(), -6.0, 1.35))
	_force.start()
	AudioDirector.play_at("creak", to_global(Vector3(0, 0.25, DRAWER_FRONT)), get_parent(), -14.0, 1.6)   # bent steel under strain


func _step_forced(delta: float) -> void:
	match _drawer:
		"forcing":
			var r := _force.step(delta)
			_run_x = float(r["offset"])
			_strain_rock = float(r["tremble"])
			if _force.done():
				_strain_rock = 0.0
				_fill()
				# Pulled on, it runs out on its runners and hits their stop; with someone in front,
				# only as far as the room before them, and their friction stops it there.
				var stop := minf(_forced_out(), _room_in_front())
				if stop <= FORCE_JOLT + RUN_MIN:   # no room to run: it stays where the jolt left it
					_drawer = "open"
					_wobble.kick(-6.0)
					return
				var reach_stop := stop >= DRAWER_TRAVEL - 0.001
				var run := maxf(stop - FORCE_JOLT, 0.0)
				var v0 := sqrt((STOP_SPEED * STOP_SPEED if reach_stop else 0.0) + 2.0 * RUN_FRICTION * run)
				_run = Motion.Drive.new(1.0, 10.0, RUN_FRICTION, 0.0, stop)
				_run.x = FORCE_JOLT
				_run.kick(v0)
				_run.release()
				_drawer = "running"
				if run > 0.01:
					AudioDirector.play_at("scrape", to_global(Vector3(0, 0.25, DRAWER_FRONT)), get_parent(), Motion.thud_db(v0, 1.2, -18.0) - 6.0, 1.5)
		"running":
			var was := _run.v
			_run_x = _run.step(delta)
			if _run.v <= 0.0:
				_drawer = "open"
				if was > 0.05 and _run_x >= _run.hi - 0.0005:   # into its stop: the clank, and the front shakes
					AudioDirector.play_at("clank", to_global(Vector3(0, 0.25, DRAWER_FRONT + _run_x)), get_parent(), Motion.thud_db(was, 0.5, -20.0), 1.2)
					_wobble.kick(-was * 25.0)


## How far it comes out once forced: as far as her shoes leave it room where she stands to force it
## (MaraActor.SPOTS "cabinet"), at least the jolt, at most its runners' travel.
func _forced_out() -> float:
	var spot := to_local(MaraActor.SPOTS["cabinet"]["pos"] as Vector3)
	var out := clampf(spot.z - SHOE_REACH - DRAWER_FRONT - CLEAR, FORCE_JOLT, DRAWER_TRAVEL)
	return out if out > FORCE_JOLT + RUN_MIN else FORCE_JOLT   # (too little to run: the jolt's)


## Points of the drawer the operator would see it by (its front's corners and middle).
func _marks() -> Array:
	var out := []
	for x in [-DRAWER_HALF_W, 0.0, DRAWER_HALF_W]:
		for y in [0.08, DRAWER_TOP - 0.02]:
			out.append(to_global(Vector3(x, y, DRAWER_FRONT + 0.01)))
	return out


## How far the drawer can come out before whoever stands in front of the cabinet (Hellem's shins and
## shoes, the operator's legs): measured off their bones, less CLEAR.
func _room_in_front() -> float:
	var room := INF
	var station := _station()
	if station and station.hellem() and station.hellem().visible:
		var sk := station.hellem().find_children("*", "Skeleton3D", true, false)
		if not sk.is_empty():
			var skel := sk[0] as Skeleton3D
			for b in skel.get_bone_count():
				var bone := skel.get_bone_name(b)
				var r := _limb_radius(bone)
				if r <= 0.0:
					continue
				var p := to_local(skel.global_transform * skel.get_bone_global_pose(b).origin)
				if absf(p.x) < DRAWER_HALF_W + r and p.y < DRAWER_TOP + r and p.z > DRAWER_FRONT - 0.05:
					room = minf(room, p.z - r - DRAWER_FRONT - CLEAR)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var p := to_local(player.global_position)
		if absf(p.x) < DRAWER_HALF_W + 0.3 and p.z > DRAWER_FRONT - 0.05:
			room = minf(room, p.z - 0.3 - DRAWER_FRONT - CLEAR)
	return maxf(room, FORCE_JOLT)


## How far a leg bone's skin (and shoe) reaches round it, metres; 0 for the bones above the knee.
static func _limb_radius(bone: String) -> float:
	var b := bone.to_lower()
	if b.contains("toe"):
		return 0.075   # (the shoe's toe runs on past the ball of the foot)
	if b.contains("foot"):
		return 0.11    # (heel and the shoe round the ankle)
	if b.contains("leg") and not b.contains("up"):
		return 0.07    # the knee and shin
	return 0.0


## The drawer as an earlier night left it: forced and standing out, its notes on top.
func _pose_open() -> void:
	_drawer = "open"
	_run_x = _forced_out()
	_fill()


## Bundles of notes stacked on top of its files (seen once it is out).
func _fill() -> void:
	if _opened:
		return
	_opened = true
	var paper := StationBuilder.paint(UiTheme.PAPER, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 214
	for k in 5:
		var stack := StationBuilder.box(_bottom, Vector3(0.21, 0.04 + rng.randf() * 0.05, 0.28), Vector3(rng.randf_range(-0.07, 0.07), -0.08 + k * 0.035, -0.3 + rng.randf_range(-0.05, 0.05)), paper)
		stack.rotation_degrees.y = rng.randf_range(-8.0, 8.0)
		stack.set_meta("qa_attach", _bottom)


## The locked drawer under the operator's hand: jerked out against the bolt (held there for a
## moment), let go, the spring of its runners bringing it back against the frame; then a second,
## softer tug the same way.
func _step_rattle(delta: float) -> void:
	if _yank_t >= 0.0:
		_yank_t += delta
		if _yank_t > YANK_HOLD and _rattle.goal > 0.0:
			_rattle.goal = -0.002   # let go: back against the frame
		if _yank_t > YANK_AGAIN and _tugs_left > 0:
			_tugs_left -= 1
			_tug(YANK_SPEED * YANK_SOFT)
		elif _yank_t > YANK_AGAIN:
			_yank_t = -1.0
	_rattle.step(delta)
	_wobble.step(delta)


## A knock on the bolt (side 1) or on the frame (side -1), in the frame of contact: the sound by
## how hard it hit, and the loose front pitching in its runners.
func _on_rattle_hit(speed: float, side: int) -> void:
	var at := to_global(Vector3(0, 0.25, DRAWER_FRONT))
	if side > 0:
		AudioDirector.play_at("rattle", at, get_parent(), Motion.thud_db(speed, 0.3, -22.0) - 4.0, 1.15)
		_wobble.kick(speed * 150.0)
	else:
		AudioDirector.play_at("click", at, get_parent(), Motion.thud_db(speed, 0.3, -26.0) - 6.0, 0.7)
		_wobble.kick(-speed * 90.0)


func yank() -> void:
	_rattle.snap_to(_rattle.x)
	_rattle.goal = BOLT_PLAY + 0.01   # the hand pulls on past the bolt
	_rattle.kick(YANK_SPEED)
	_yank_t = 0.0
	_tugs_left = 1


func _tug(speed: float) -> void:
	_rattle.goal = BOLT_PLAY + 0.01
	_rattle.kick(speed)
	_yank_t = 0.0


func _station() -> Station:
	return get_tree().get_first_node_in_group("station") as Station


func _on_used(_player: Node) -> void:
	var sim := Sim.sim
	if sim.locks.state("archive_cabinet") == Locks.LOCKED:   # locked until the key is found (chapter 3) and picked up
		yank()   # (its knocks sound as they happen: _on_rattle_hit)
		var station := _station()
		if station:
			station.try_lock("archive_cabinet", to_global(Vector3(0, 0.25, DRAWER_FRONT)), false)
		return
	# Chapter 3: the first time it is unlocked with the key, the top drawer gives up the traction
	# plans and the jammed bottom drawer comes open with them (G214); Hellem reads it out.
	if not sim.world.is_flag("found.drawer214") and sim.signals.is_defined("G214"):
		sim.signals.discover("A0", sim.clock.time_s)
		sim.signals.discover("G214", sim.clock.time_s)
		sim.world.set_flag("found.drawer214", true)
		sim.run_effects([{"mara_say": "m03.mara.drawer"}])   # she reads out the plans and the drawer
	if sim.signals.is_defined("A0"):
		Sim.intent({"type": "signal.observe", "id": "A0"})
	var drawer_signal := str(sim.mission_data().get("cabinet_signal", ""))
	if _opened and drawer_signal != "" and sim.signals.is_defined(drawer_signal):
		Sim.intent({"type": "signal.observe", "id": drawer_signal})
	AudioDirector.play_sfx("chair", -10.0, 1.4)
	var body := StoryText.line("doc.traction.body")
	var title := StoryText.line("doc.traction.title")
	if _opened:   # the forced drawer is what stands open now
		title = StoryText.line("doc.drawer214.title")
		body = StoryText.line("doc.drawer214.body")
	else:
		body += "\n\n" + tr("cabinet.locked")
	get_tree().root.add_child(DocumentProp.DocumentReader.new(title, body))
