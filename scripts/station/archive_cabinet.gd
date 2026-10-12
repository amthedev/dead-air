class_name ArchiveCabinet
extends Console
## A four-drawer steel filing cabinet in the archive (CHAPTER_03 §2.5). The top drawer holds the
## city's traction plans (A0). The bottom one is jammed; once Hellem has forced it (G214) it stands
## open, stuffed with shift notes, and can be read.

const SIZE := Vector3(0.48, 1.32, 0.62)
const DRAWERS := 4

var _bottom: Node3D
var _opened: bool = false


func _build() -> void:
	var b := StationBuilder
	var steel := b.paint(Color(0.33, 0.35, 0.33), 0.55, 0.55)
	var dark := b.paint(Color(0.08, 0.08, 0.08), 0.5, 0.6)
	# Carcass (open at the front) and the drawer fronts with their handles and label holders.
	b.box(self, Vector3(SIZE.x, SIZE.y, 0.02), Vector3(0, SIZE.y * 0.5, -SIZE.z * 0.5 + 0.01), steel)
	for x in [-SIZE.x * 0.5 + 0.01, SIZE.x * 0.5 - 0.01]:
		b.box(self, Vector3(0.02, SIZE.y, SIZE.z), Vector3(x, SIZE.y * 0.5, 0), steel)
	b.box(self, Vector3(SIZE.x, 0.02, SIZE.z), Vector3(0, SIZE.y - 0.01, 0), steel)
	b.box(self, Vector3(SIZE.x, 0.05, SIZE.z), Vector3(0, 0.025, 0), dark)
	var pitch := (SIZE.y - 0.06) / DRAWERS
	for i in DRAWERS:
		var drawer := Node3D.new()
		drawer.position = Vector3(0, 0.05 + pitch * (i + 0.5), 0)
		add_child(drawer)
		b.box(drawer, Vector3(SIZE.x - 0.05, pitch - 0.02, SIZE.z - 0.04), Vector3(0, 0, -0.01), steel)
		b.box(drawer, Vector3(SIZE.x - 0.03, pitch - 0.012, 0.015), Vector3(0, 0, SIZE.z * 0.5 - 0.005), steel)
		b.box(drawer, Vector3(0.14, 0.022, 0.03), Vector3(0, -0.04, SIZE.z * 0.5 + 0.012), dark)
		b.box(drawer, Vector3(0.09, 0.045, 0.004), Vector3(0, 0.06, SIZE.z * 0.5 + 0.003), b.paint(UiTheme.PAPER, 0.9))
		if i == 0:
			_bottom = drawer
	add_blocker(Vector3(SIZE.x, SIZE.y, SIZE.z), Vector3(0, SIZE.y * 0.5, 0))
	add_interactable("console.cabinet", Vector3(SIZE.x + 0.1, SIZE.y, 0.4), Vector3(0, SIZE.y * 0.5, SIZE.z * 0.5))


func _refresh(_delta: float) -> void:
	if not _opened and Sim.sim.signals.is_defined("G214") and Sim.sim.signals.is_discovered("G214"):
		_open_bottom()


## Hellem forced it: the drawer stands out, bundles of notes stacked on top of its files.
func _open_bottom() -> void:
	_opened = true
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_bottom, "position:z", 0.32, 0.6)
	var paper := StationBuilder.paint(UiTheme.PAPER, 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 214
	for k in 5:
		var stack := StationBuilder.box(_bottom, Vector3(0.21, 0.04 + rng.randf() * 0.05, 0.28), Vector3(rng.randf_range(-0.09, 0.09), 0.14, -0.15 + k * 0.035), paper)
		stack.rotation_degrees.y = rng.randf_range(-8.0, 8.0)
		stack.set_meta("qa_attach", _bottom)


func _on_used(_player: Node) -> void:
	var sim := Sim.sim
	if sim.signals.is_defined("A0"):
		Sim.intent({"type": "signal.observe", "id": "A0"})
	AudioDirector.play_sfx("chair", -10.0, 1.4)
	var body := StoryText.line("doc.traction.body")
	var title := StoryText.line("doc.traction.title")
	if _opened:   # the forced drawer is what stands open now
		title = StoryText.line("doc.drawer214.title")
		body = StoryText.line("doc.drawer214.body")
	else:
		body += "\n\n" + tr("cabinet.locked")
	get_tree().root.add_child(DocumentProp.DocumentReader.new(title, body))
