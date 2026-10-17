class_name FootSteps
extends RefCounted
## Footfalls read off the walk itself: a step sounds on the frame a foot comes down, not on a
## timer beside the animation (finishing pass 14/10: the timers ran at their own pace, so the
## steps drifted against the planted feet and kept ticking through a turn on the spot).
##
## Each ankle's height over the character's own origin is watched; a foot that has lifted more
## than LIFT above its lowest has landed on the frame its fall stops (the heel strike), back
## within LIFT of the floor. The lowest point is learned as it walks (and relaxes slowly).

const FEET := ["LeftFoot", "RightFoot"]
const LIFT := 0.07    # metres above its lowest: the foot is in the air
const PLANT := 0.04    # and it is down on the floor (a slow settle into the standing pose is not a step)
const SETTLED := -0.3  # m/s: falling slower than this, the foot has stopped coming down
const RELAX := 0.02   # metres a second the learned lowest point drifts up (a new stance)
const MIN_GAP := 0.2  # seconds: two landings closer than this are one step (a foot settling in a turn's blend)

var _skeleton: Skeleton3D
var _bones: PackedInt32Array = []
var _low: Array[float] = [INF, INF]
var _up: Array[bool] = [false, false]
var _last: Array[float] = [NAN, NAN]
var _since := 1.0   # seconds since the last step sounded


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	for name in FEET:
		_bones.append(skeleton.find_bone(name) if skeleton else -1)


## Call every frame while the character's feet may move; `origin` is the node standing on the
## floor. Returns the world position of a foot that landed this frame, or Vector3.INF.
func update(origin: Node3D, delta: float) -> Vector3:
	if _skeleton == null or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree():
		return Vector3.INF
	var landed := Vector3.INF
	_since += delta
	var floor_y := origin.global_position.y
	for i in 2:
		if _bones[i] < 0:
			continue
		var at := _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[i]).origin
		var h := at.y - floor_y
		var fall := (h - _last[i]) / maxf(delta, 0.001) if not is_nan(_last[i]) else 0.0
		_last[i] = h
		_low[i] = minf(_low[i] + RELAX * delta, h)
		if h > _low[i] + LIFT:
			_up[i] = true
		elif _up[i] and fall > SETTLED and h < _low[i] + PLANT:
			_up[i] = false
			if _since >= MIN_GAP:
				landed = Vector3(at.x, floor_y + 0.02, at.z)
				_since = 0.0
	return landed


## Forget which feet were in the air (after standing still or being placed somewhere else).
func reset() -> void:
	_up = [false, false]
	_last = [NAN, NAN]
