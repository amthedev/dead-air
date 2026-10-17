class_name HellemTalk
extends CanvasLayer
## And from anywhere in the station on the portable radio clipped to the operator's vest ([V],
## "walkie"; Allan, 15/10: "sem ir lá toda vez no rádio grande"): the same errands; her answer then
## comes over the radio as before.
##
## Talking with Hellem in person (Allan, 15/10: "não faz sentido pedir as coisas pra Hellem pelo
## rádio depois dela estar com a gente"): with her near and in sight, [E] on her brings up what can
## be asked of her (the same errands as the radio's intercom menu), and what she says comes as plain
## speech, not over the intercom (near(): Subtitles and the radio drop the "intercom" and its babble).

const NEAR := 9.0   # metres: within this, in sight, she is spoken to, not called (6 m left her
# "on the intercom" across the same control room; R1 review, 17/10)

var mara: MaraActor
var player: Player
var radio: RadioConsole
var _area: Interactable
var _panel: PanelContainer
var _list: VBoxContainer


## Hellem is close to the player and nothing stands between their heads.
static func near(mara_node: Node3D, player_node: Node3D) -> bool:
	if mara_node == null or player_node == null or not mara_node.is_inside_tree() or not mara_node.visible:
		return false
	var a := player_node.global_position + Vector3(0, 1.6, 0)
	var b := mara_node.global_position + Vector3(0, 1.5, 0)
	if a.distance_to(b) > NEAR:
		return false
	var skip: Array[RID] = []
	for n: Node in [player_node, mara_node]:
		for body in [n] + n.find_children("*", "CollisionObject3D", true, false):
			if body is CollisionObject3D:
				skip.append((body as CollisionObject3D).get_rid())
	# In sight if any of head, chest or a shoulder is clear: a console or a chair between them in
	# the same room does not turn her voice into the intercom.
	var space := player_node.get_world_3d().direct_space_state
	var side := (b - a).cross(Vector3.UP).normalized() * 0.3
	for off: Vector3 in [Vector3.ZERO, Vector3(0, -0.5, 0), side]:
		var q := PhysicsRayQueryParameters3D.create(a, b + off)
		q.exclude = skip
		if space.intersect_ray(q).is_empty():
			return true
	return false


func _init(p_mara: MaraActor, p_player: Player, p_radio: RadioConsole) -> void:
	mara = p_mara
	player = p_player
	radio = p_radio
	layer = 20


func _ready() -> void:
	_area = Interactable.new("mara.talk", Vector3(0.7, 1.7, 0.7))
	_area.position = Vector3(0, 0.9, 0)
	mara.add_child(_area)
	_area.used.connect(func(_p: Node) -> void: _open())
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.screen_theme()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.visible = false
	add_child(_panel)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_panel.add_child(_list)


func _process(_delta: float) -> void:
	_area.enabled = not _panel.visible and player.console == null and near(mara, player) \
		and Sim.sim.task.is_empty() and Sim.sim.mara_condition() != "asleep"
	_area.visible = _area.enabled



func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible and event.is_action_pressed("walkie") and player.console == null and not get_tree().paused:
		get_viewport().set_input_as_handled()
		AudioDirector.play_sfx("click", -10.0)   # (the radio's key)
		_open()
		return
	if _panel.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("walkie")):
		get_viewport().set_input_as_handled()
		_close()


func _open() -> void:
	for c in _list.get_children():
		c.queue_free()
	var title := Label.new()
	var by_radio := not near(mara, player)
	title.text = (tr("mara.talk.walkie") + "\n" if by_radio else "") + radio._mara_status()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 420
	_list.add_child(title)
	var gone := not Sim.sim.world.is_flag("mara.in_station")
	if gone:   # (only static answers: no errands for someone who is not here)
		AudioDirector.play_sfx("static", -12.0, 1.0)
	for id in ([] if gone else radio._available_tasks()):
		var task_id: String = id
		var b := Button.new()
		b.text = tr("task.%s" % task_id)
		b.disabled = not Sim.sim.task.is_empty() or Sim.sim.mara_condition() == "asleep"   # (as the big radio's: busy or asleep)
		b.pressed.connect(func() -> void:
			Sim.intent({"type": "mara.task", "task": task_id})
			_close())
		_list.add_child(b)
	var back := Button.new()
	back.text = tr("mara.talk.never_mind")
	back.pressed.connect(_close)
	_list.add_child(back)
	_panel.visible = true
	_panel.reset_size()
	_panel.position = (get_viewport().get_visible_rect().size - _panel.size) * 0.5
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _list.get_child_count() > 1:
		(_list.get_child(1) as Control).grab_focus()


func _close() -> void:
	_panel.visible = false
	player.set_process_input(true)
	player.set_process_unhandled_input(true)
	player.set_physics_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
