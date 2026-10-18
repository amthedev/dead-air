class_name KeyProp
extends Node3D
## The archive cabinet's key (chapter 3 only). It has slid down onto the floor behind the archive
## shelves; Hellem finds it with her flashlight and points it out, and the operator walks over and
## picks it up with [E]. Picking it up sets the world flag `found.cabinet_key`, which unlocks the
## steel cabinet (data/locks.json). Taken, it is gone for good (it persists on the flag), so it
## never reappears on a later night or a reload.

const MODEL_PATH := "res://assets/models/props/archive_key.glb"
const FLAG := "found.cabinet_key"
const SPOTTED := "cabinet_key.spotted"   # Hellem's search has turned it up: only now is it there to be found

var _area: Interactable
var _model: Node3D


func _ready() -> void:
	_model = (load(MODEL_PATH) as PackedScene).instantiate()
	add_child(_model)
	# It lies flat on the floor, turned a little, as if dropped and kicked under the shelf.
	rotation_degrees = Vector3(90.0, 37.0, 0.0)
	_area = Interactable.new("station.take_key", Vector3(0.35, 0.3, 0.35))
	_area.position = Vector3(0, 0.1, 0)
	add_child(_area)
	_area.used.connect(_take)
	# Already taken on an earlier visit or a loaded save: it is not here at all.
	if Sim.sim and Sim.sim.world.is_flag(FLAG):
		queue_free()


func _process(_delta: float) -> void:
	# Hidden until Hellem's light has found it; then it is on the floor to be picked up.
	var spotted := Sim.sim != null and Sim.sim.world.is_flag(SPOTTED)
	visible = spotted
	_area.enabled = spotted
	_area.monitoring = spotted


func _take(_player: Node) -> void:
	if Sim.sim == null:
		return
	Sim.sim.world.set_flag(FLAG, true)
	var station := get_tree().get_first_node_in_group("station") as Station
	if station:
		station.note(tr("m03.key_taken"), 4.0)
	AudioDirector.play_at("click", global_position, get_parent(), -10.0, 1.3)   # the key lifted off the concrete
	queue_free()
