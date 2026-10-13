extends Node3D
## Dev: the title screen's radio room alone, no menu (Steam store art: dev/out/store).
##   $GODOT --path . res://dev/capture.tscn -- --scene=res://dev/key_art.tscn --size=3840x2160 --figure --out=...


func _ready() -> void:
	add_child(MenuBackdrop.new())
