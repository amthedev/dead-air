class_name ArchiveCabinet
extends Console
## A four-drawer steel filing cabinet in the archive (CHAPTER_03 §2.5), from Meshy (realistic, the
## bottom drawer cut out with Auto Split: dev/articulate). The top drawer holds the city's traction
## plans (A0). The bottom one is dented and jammed; once Hellem has forced it (G214) it stands open,
## stuffed with shift notes, and can be read.

const MODEL := preload("res://assets/models/articulated/filing_cabinet.scn")
const SIZE := Vector3(0.49, 1.3, 0.76)
const BACK := 0.07           # the model moved forward: its back 2 cm off the archive wall

var _bottom: Node3D
var _opened: bool = false


func _build() -> void:
	var model := instance_model(MODEL, Vector3(0, 0, BACK))
	_bottom = joint(model, "bottom_drawer")
	# The drawer's body behind its front (the model is only the front): a steel tray, open on top.
	var steel := StationBuilder.paint(Color(0.3, 0.32, 0.3), 0.6, 0.5)
	for spec in [[Vector3(0.4, 0.012, 0.52), Vector3(0, -0.12, -0.3)],
			[Vector3(0.012, 0.22, 0.52), Vector3(-0.2, -0.015, -0.3)],
			[Vector3(0.012, 0.22, 0.52), Vector3(0.2, -0.015, -0.3)],
			[Vector3(0.4, 0.22, 0.012), Vector3(0, -0.015, -0.56)]]:
		var wall := StationBuilder.box(_bottom, spec[0], spec[1], steel)
		wall.set_meta("qa_attach", _bottom)
	add_blocker(Vector3(SIZE.x, SIZE.y, SIZE.z), Vector3(0, SIZE.y * 0.5, BACK))
	add_interactable("console.cabinet", Vector3(SIZE.x + 0.1, SIZE.y, 0.4), Vector3(0, SIZE.y * 0.5, BACK + SIZE.z * 0.5))


func _refresh(_delta: float) -> void:
	var sim := Sim.sim
	if not _opened and ((sim.signals.is_defined("G214") and sim.signals.is_discovered("G214"))
			or bool(sim.mission_data().get("drawer_open", false))):   # chapter 5: open tonight, waiting
		_open_bottom()


## Hellem forced it: the drawer stands out, bundles of notes stacked on top of its files.
func _open_bottom() -> void:
	_opened = true
	# A jerk (it was jammed), then it slides out.
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_bottom, "position:z", _bottom.position.z + 0.04, 0.12)
	t.tween_property(_bottom, "position:z", _bottom.position.z + 0.34, 0.55)
	var paper := StationBuilder.paint(UiTheme.PAPER, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 214
	for k in 5:
		var stack := StationBuilder.box(_bottom, Vector3(0.21, 0.04 + rng.randf() * 0.05, 0.28), Vector3(rng.randf_range(-0.07, 0.07), -0.08 + k * 0.035, -0.3 + rng.randf_range(-0.05, 0.05)), paper)
		stack.rotation_degrees.y = rng.randf_range(-8.0, 8.0)
		stack.set_meta("qa_attach", _bottom)


func _on_used(_player: Node) -> void:
	var sim := Sim.sim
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
