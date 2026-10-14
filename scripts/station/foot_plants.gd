class_name FootPlants
extends RefCounted
## Which foot just met the floor, read from the walk clip itself (ACABAMENTO: the sound in the frame
## of the contact). A foot that has lifted, then comes back down near its planted height and stops
## falling, has landed: footsteps play on that, not on a timer, so they keep time with the clip at
## any speed (walking, running, shuffling round on the spot).

const LIFT := 0.05     # m above its planted height: the foot has left the floor (re-arms it)
const NEAR := 0.035    # m: back within this and no longer falling, it has landed
const STILL := -0.08   # m/s: "no longer falling"

var _skel: Skeleton3D
var _floor: Node3D
var _bones: PackedInt32Array = []
var _planted: PackedFloat32Array = []   # each foot's height when flat on the floor
var _last: PackedFloat32Array = []
var _armed: Array[bool] = []


## `floor_node`: whose global height is the floor under the character (its body root).
func _init(skel: Skeleton3D, floor_node: Node3D, bones: Array = ["LeftFoot", "RightFoot"]) -> void:
	_skel = skel
	_floor = floor_node
	for name in bones:
		var i := skel.find_bone(name)
		if i < 0:
			continue
		_bones.append(i)
		var h := height(_bone_y(skel.get_bone_global_rest(i)))
		_planted.append(h)
		_last.append(h)
		_armed.append(false)


func valid() -> bool:
	return not _bones.is_empty() and is_instance_valid(_skel)


## The feet (0, 1...) that landed since the last call.
func update(delta: float) -> PackedInt32Array:
	var landed := PackedInt32Array()
	if not valid() or delta <= 0.0:
		return landed
	for k in _bones.size():
		var h := height(_bone_y(_skel.get_bone_global_pose(_bones[k])))
		_planted[k] = minf(_planted[k], h)   # the lowest it gets is its height on the floor
		var falling := (h - _last[k]) / delta
		if h > _planted[k] + LIFT:
			_armed[k] = true
		elif _armed[k] and h < _planted[k] + NEAR and falling > STILL:
			_armed[k] = false
			landed.append(k)
		_last[k] = h
	return landed


## Where foot `k` is now, in the world.
func foot_position(k: int) -> Vector3:
	return _skel.global_transform * _skel.get_bone_global_pose(_bones[k]).origin


func _bone_y(pose: Transform3D) -> float:
	return (_skel.global_transform * pose.origin).y


func height(world_y: float) -> float:
	return world_y - _floor.global_position.y
