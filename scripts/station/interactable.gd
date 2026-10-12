class_name Interactable
extends Area3D
## Something the player can use from first person. The player's ray hits areas on the
## "interact" layer; `used` fires on the interact action. Prompts are translation keys.

signal used(player: Node)

const LAYER_INTERACT := 1 << 1

@export var prompt_key: String = ""
var enabled: bool = true


func _init(p_prompt_key: String = "", p_size: Vector3 = Vector3(0.6, 0.6, 0.6)) -> void:
	prompt_key = p_prompt_key
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = p_size
	shape.shape = box
	add_child(shape)


func prompt() -> String:
	return tr(prompt_key)


func use(player: Node) -> void:
	if enabled:
		used.emit(player)
