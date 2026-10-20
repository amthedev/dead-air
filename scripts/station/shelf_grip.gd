class_name ShelfGrip
extends Console
## The operator dragging the archive shelf off door K-49 (Allan, 17/10: never pulled out for him;
## he finds the door through the gap and drags the shelf himself). It is a console the shelf
## carries: [E] on its front end steps him up to it, both gloves close on the corner post
## (ConsoleArms) and only then does the shelf come unstuck and slide (docs/ACABAMENTO.md: the effect
## after its cause). The view rides with it; let go ({focus_exit}) and it drags to a stop on its
## feet, to be taken up again.

## Where his gloves close, in the shelf's own space (x out of its face into the room, y up, z along
## it): round the outside of the corner post at its leading end (its boxes stand right up to the post
## inside: finishing audit 17/10, the upper glove's fingers went into them).
const GRIP_LEFT := Vector3(0.22, 0.95, 0.70)
const GRIP_RIGHT := Vector3(0.22, 1.28, 0.70)
## His eyes while he drags it: a stride out from its face and past its end, looking at the post.
const EYE := Vector3(0.80, 1.55, 0.98)
const LOOK_AT := Vector3(0.18, 1.08, 0.66)
## The longest a reach takes (ConsoleArms: 0.25-0.35 s and the glove's close, 0.12 s): no grip is
## taken as held before this (audit 17/10: the contact came before the gloves were there).
const SETTLE := 0.5
const FOLLOW := 10.0   # 1/s: how fast the view catches the shelf once the step up to it is done

var station: Node   # (Station: the drag itself lives there, with the shelf's path)
var _since: float = 0.0


func _build() -> void:
	focus.transform = Transform3D(Basis(), EYE).looking_at(LOOK_AT, Vector3.UP)
	interactable = add_interactable("station.shelf_push", Vector3(0.6, 1.2, 0.5), Vector3(0.25, 1.1, 0.7))
	interactable.enabled = false   # (only once he has looked through the gap)


func on_focus_entered() -> void:
	_since = 0.0
	super.on_focus_entered()


func _refresh(delta: float) -> void:
	if not focused or station == null:
		return
	_since += delta
	var player: Node = station.get("player")
	if player == null:
		return
	# The view rides with the shelf once the step up to it is done (eased, never snapped), and his
	# body under it (hidden at a console: it is where he stands when he lets go).
	var tw: Tween = player.get("_tween")
	var cam := player.get("camera") as Camera3D
	if tw == null or not tw.is_running():
		cam.global_transform = cam.global_transform.interpolate_with(focus.global_transform, minf(1.0, FOLLOW * delta))
	var at := focus.global_position
	(player as Node3D).global_position = Vector3(at.x, (player as Node3D).global_position.y, at.z)
	if gripped() and str(station.get("_shelf_move")) in ["", "waiting"]:
		station.call("_start_shelf_push")


## Both hands on the post, all the while he is at it.
func hand_targets(_cam: Transform3D) -> Dictionary:
	return {"left": to_global(GRIP_LEFT), "right": to_global(GRIP_RIGHT)}


## Both gloves are closed on it (and have had the time to get there): the shelf may move.
func gripped() -> bool:
	return focused and _since >= SETTLE and touching("left") and touching("right")


## He lets go where he stands: his head is put where the view already is, turned as it looks, so
## the view going back to his eyes neither crosses the shelf nor rolls (audit 17/10).
func release(player: Node) -> void:
	var fwd := -focus.global_basis.z
	var body := player as Node3D
	body.rotation.y = atan2(-fwd.x, -fwd.z)
	player.set("_pitch", asin(clampf(fwd.y, -1.0, 1.0)))
	(player.get("head") as Node3D).rotation.x = float(player.get("_pitch"))
	var flat := Vector3(fwd.x, 0.0, fwd.z).normalized()
	var at := focus.global_position - flat * 0.13   # (his eyes ride 13 cm ahead of his body's axis)
	body.global_position = Vector3(at.x, body.global_position.y, at.z)
	player.call("exit_focus")


func controls_hint() -> String:
	return ""
