class_name TorchCharger
extends Node3D
## The flashlight's charger on the workshop cart (PlayerMind.battery charges only here). [E] puts the
## flashlight in it (the light goes off and the hand is empty) and [E] again takes it back. A small
## lamp on it: red charging, green full.

var player: Player
var _area: Interactable
var _lamp: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _docked: Node3D   # the flashlight standing in the cradle while it charges (R2 review: it vanished)


func _ready() -> void:
	var b := StationBuilder
	b.box(self, Vector3(0.16, 0.06, 0.1), Vector3(0, 0.03, 0), b.surface("plate"))   # (worn steel, not a flat grey box: R2)
	b.box(self, Vector3(0.072, 0.035, 0.072), Vector3(-0.03, 0.075, 0), b.paint(Color(0.05, 0.05, 0.05), 0.5, 0.2))   # the cradle
	_lamp_mat = StationBuilder.emissive(Color(1, 0.2, 0.15), 0.0)
	_lamp = b.box(self, Vector3(0.012, 0.008, 0.012), Vector3(0.055, 0.062, 0.03), _lamp_mat)
	_docked = PlayerBody.FLASHLIGHT_MODEL.instantiate() as Node3D
	_docked.position = Vector3(-0.03, 0.062, 0)   # upright, its foot 3 cm down in the cradle
	_docked.visible = false
	add_child(_docked)
	_area = Interactable.new("torch.charger", Vector3(0.3, 0.25, 0.25))
	_area.position = Vector3(0, 0.1, 0)
	add_child(_area)
	_area.used.connect(func(_p: Node) -> void: _use())


func _use() -> void:
	var mind := Sim.sim.mind
	mind.charging = not mind.charging
	if mind.charging:
		player.light_on = false
	AudioDirector.play_sfx("click", -6.0, 0.9)
	player.note_cb.call(tr("torch.put_in") if mind.charging else tr("torch.taken") % int(mind.battery))


func _process(_d: float) -> void:
	if Sim.sim == null:
		return
	var mind := Sim.sim.mind
	_area.prompt_key = "torch.charger_take" if mind.charging else "torch.charger"
	var full := mind.battery >= 99.5
	_lamp_mat.emission = Color(0.2, 1.0, 0.35) if full else Color(1.0, 0.2, 0.15)
	_lamp_mat.emission_energy_multiplier = 2.0 if mind.charging else 0.0
	_docked.visible = mind.charging
	if player and player.body:   # (in the charger, it is not in his hand)
		for lamp in player.body._lamps:
			if mind.charging:
				lamp.visible = false
