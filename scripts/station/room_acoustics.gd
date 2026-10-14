class_name RoomAcoustics
extends Node
## How the station sounds from where the player stands (docs/PONTOS_CEGOS.md §2.6-2.7):
##   • rooms: the SFX and Radio buses take the reverb of the room the listener is in (data/
##     acoustics.json: Sabine's RT60 for each room's size and surfaces, fitted to Godot's reverb by
##     tools/audio/reverb_fit.py), sliding to the next room's through a doorway;
##   • walls: a 3D sound with a wall between it and the listener plays on its bus's "Muffled" twin
##     (low-pass at 700 Hz, -6 dB), so the generator is heard through the energy room's door, not
##     through its wall;
##   • floors: what a foot lands on (surface_at), for the footsteps.
## Godot's own Area3D reverb is not used: it sends a sound only to the reverb bus, so its own bus
## (and the player's volume setting for it) would stop applying (audio_stream_player_3d.cpp, 4.6).

const DATA := "res://data/acoustics.json"
const REVERB_BUSES := ["SFX", "Radio"]
const MUFFLED := " Muffled"
const GLIDE := 4.0          # 1/s: through a doorway the reverb becomes the next room's in ~0.5 s
const CHECK_EVERY := 0.1    # s between wall checks of the sounds already playing
const SOURCE_CLEAR := 0.1   # m: a hit this close to the sound is the surface it sits on
const DOCK_HALF := 0.69     # the lift's steel deck in the workshop floor (Station's hazard border)

static var _presets: Dictionary = {}

var room: String = ""             # where the listener is ("" outside every room: the last one holds)
var _now: Dictionary = {}         # the reverb as it is (gliding toward the room's)
var _check_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioDirector.placed.connect(_on_placed)
	_now = preset("radio").duplicate()


func _exit_tree() -> void:
	if AudioDirector.placed.is_connected(_on_placed):
		AudioDirector.placed.disconnect(_on_placed)
	apply(preset("radio"))   # the menu is the radio room, in the dark


## The Godot reverb for a room: {room_size, damping, wet} (data/acoustics.json "godot").
static func preset(id: String) -> Dictionary:
	if _presets.is_empty():
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_presets = data.get("godot", {})
	return _presets.get(id, _presets.get("radio", {"room_size": 0.7, "damping": 0.5, "wet": 0.45}))


## The room a point is in, from the station's own plan; "" between rooms (the vestibule, the K-49
## shaft, the tunnel).
static func room_at(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	if pos.y < -1.0:
		return ""
	for id in ["radio", "archive", "energy", "workshop", "corridor"]:
		if _rect(id).has_point(p):
			return id
	return ""


static func _rect(id: String) -> Rect2:
	match id:
		"radio": return Station.RADIO_ROOM
		"archive": return Station.ARCHIVE
		"energy": return Station.ENERGY
		"workshop": return Station.WORKSHOP
	return Station.CORRIDOR


## What a foot at `pos` lands on: "puddle", "metal" (the lift's deck), "wet" (the corridor's damp
## concrete) or "concrete".
static func surface_at(pos: Vector3, tree: SceneTree) -> String:
	for node in tree.get_nodes_in_group("puddle"):
		var decal := node as Decal
		if decal and decal.is_inside_tree():
			var local := decal.global_transform.affine_inverse() * pos
			if absf(local.x) < decal.size.x * 0.4 and absf(local.z) < decal.size.z * 0.4 and absf(local.y) < 0.3:
				return "puddle"
	if absf(pos.x - Station.DOCK.x) < DOCK_HALF and absf(pos.z - Station.DOCK.z) < DOCK_HALF and pos.y > -0.3:
		return "metal"
	if Station.CORRIDOR.has_point(Vector2(pos.x, pos.z)):
		return "wet"
	return "concrete"


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var here := room_at(camera.global_position)
	if here != "":
		room = here
	if room != "":
		var target := preset(room)
		var k := 1.0 - exp(-GLIDE * delta)
		for key in ["room_size", "damping", "wet"]:
			_now[key] = lerpf(float(_now.get(key, target[key])), float(target[key]), k)
		apply(_now)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = CHECK_EVERY
		for node in get_tree().get_nodes_in_group(AudioDirector.OCCLUDABLE):
			_occlude(node as AudioStreamPlayer3D, camera)


static func apply(p: Dictionary) -> void:
	for bus_name in REVERB_BUSES:
		var bus := AudioServer.get_bus_index(bus_name)
		for i in AudioServer.get_bus_effect_count(bus):
			var reverb := AudioServer.get_bus_effect(bus, i) as AudioEffectReverb
			if reverb:
				reverb.room_size = float(p["room_size"])
				reverb.damping = float(p["damping"])
				reverb.wet = float(p["wet"])


func _on_placed(player: AudioStreamPlayer3D) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_occlude(player, camera)


## A sound on the other side of a wall plays muffled; in sight (or round a doorway), clear.
func _occlude(player: AudioStreamPlayer3D, camera: Camera3D) -> void:
	if player == null or not player.is_inside_tree() or player.get_world_3d() != camera.get_world_3d():
		return
	var dry := str(player.get_meta("dry_bus", player.bus))
	var muffled := dry + MUFFLED
	if AudioServer.get_bus_index(muffled) < 0:
		return
	var want := muffled if walled(camera.get_world_3d().direct_space_state, camera.global_position, player.global_position) else dry
	if player.bus != want:
		player.bus = want


## Whether a wall or a piece of the station stands between two points. The body a sound sits inside
## (its console, the generator's casing) is its own, not a wall; people and the robot are not walls.
static func walled(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var exclude: Array[RID] = []
	var inside := PhysicsPointQueryParameters3D.new()
	inside.position = to
	for hit in space.intersect_point(inside, 8):
		exclude.append(hit["rid"])
	for i in 6:
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < SOURCE_CLEAR:
			return false
		if hit["collider"] is StaticBody3D:
			return true
		exclude.append(hit["rid"])
	return false
