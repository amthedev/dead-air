class_name SectorMap
extends Node3D
## The city grid status board in the energy room (MISSION_01 §5.1, clue 1): sector N2 — where the
## North Bridge lamps are — has had no power since D1 23:48. Yet CAM-01 shows the lamps lit.

func _ready() -> void:
	var b := StationBuilder
	position = Vector3(-5.9, 0, 7.36)
	rotation_degrees.y = 180.0   # the board's front (+Z) faces into the energy room
	b.box(self, Vector3(1.9, 1.1, 0.04), Vector3(0, 1.6, 0), b.paint(Color(0.16, 0.18, 0.16), 0.8))
	var title := b.stencil(self, "sector.title", Vector3(0, 2.05, 0.03), Vector3(0, 0, 1), 44)
	title.modulate = Color(0.85, 0.82, 0.7)
	var rows := [["N1", "sector.ok"], ["N2", "sector.n2"], ["N3", "sector.ok"], ["L1", "sector.off"], ["O1", "sector.ok"]]
	for i in rows.size():
		var y := 1.85 - i * 0.16
		var lamp_on: bool = rows[i][1] == "sector.ok"
		var lamp := b.box(self, Vector3(0.05, 0.05, 0.02), Vector3(-0.82, y, 0.03),
			b.emissive(Color(0.4, 1.0, 0.5) if lamp_on else Color(1.0, 0.3, 0.2), 3.0 if lamp_on else 1.5))
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var label := b.stencil(self, rows[i][0], Vector3(-0.74, y, 0.03), Vector3(0, 0, 1), 36)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var status := b.stencil(self, rows[i][1], Vector3(-0.52, y, 0.03), Vector3(0, 0, 1), 30)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var interact := Interactable.new("sector.read", Vector3(1.6, 1.1, 0.3))
	interact.position = Vector3(0, 1.6, 0.15)
	add_child(interact)
	interact.used.connect(func(_p: Node) -> void:
		Sim.intent({"type": "signal.observe", "id": "S14"})
		var station := get_parent() as Station
		if station:
			station.note(tr("sector.n2_note")))
