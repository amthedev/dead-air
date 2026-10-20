class_name Epilogue
extends Node
## The last night's ending, played in the station before its card (Allan, 13/10: "desfecho"): for a
## minute or two the operator still walks the room while the ending happens round them. The blast
## door opens on a real dawn; their own voice comes back out of the radio; Hellem leaves alone and
## the clocks run back to three; or the room empties until only the radio is left, calling.
##
## The beats are data (data/epilogues.json, by mission and outcome). Each runs `after` seconds past
## the one before it, when its `if` (a Condition) holds; a "wait" holds the ones after it until the
## operator does what the objective asks, or `timeout` seconds pass (nobody is ever stuck there).
##   note {key, seconds} · objective {key} · line {key} · radio_quiet · lights {to, seconds}
##   open_door · close_door · dawn {seconds} · hellem {to} · clocks {to, seconds} · doc {console, key}
##   wait {near: [x, y, z], radius | use: console | read: console | gone, timeout} · empty {every}
##   vanish {console} · fade {color, seconds} · end
## The two scares (Allan, 18/10: "algo pra te dar um susto gigante na primeira e na última noite"):
##   seize / release (the operator cannot move) · hush {seconds} / unhush (the room goes silent)
##   voice {stream, db} (a line straight in the ear, no subtitle) · blowout (every lamp bursts, a hit)
##   apparition {seconds} (the other Hellem, right before the eyes, in a red flash) · black
##   rewind (the tape runs back: in the radio's chair again, 23:00) · turn_around {seconds}
##   double (the operator himself, down the corridor, comes at the camera)

signal finished

const DATA := "res://data/epilogues.json"
const WAIT_TIMEOUT := 120.0
const DISSOLVE := 1.6   # seconds for a console to fade out of the room
const SCARE_HIT := preload("res://assets/audio/scare/scare_hit.wav")
const TAPE_REWIND := preload("res://assets/audio/scare/tape_rewind.wav")
const HUSHED := ["Ambience", "SFX", "Radio", "Music"]

var station: Station
var objective: String = ""   # what the operator is asked to do now (a tr key; "" = nothing)
var _steps: Array = []
var _i: int = 0
var _t: float = 0.0
var _waiting: Dictionary = {}
var _opened: bool = false     # a "read" wait: the document has been opened
var _empty_left: Array = []   # an "empty" step: what is still to go, the farthest first
var _empty_every: float = 1.0
var _empty_t: float = 0.0
var _fade: ColorRect


## The beats for this mission's outcome, or none.
static func steps_for(mission: String, outcome: String) -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		return []
	var night: Dictionary = (data as Dictionary).get(mission, {})
	if night.has(outcome):
		return night[outcome]
	if Sim.sim and Sim.sim.failed():   # (a lost night is played again: no ending, no scare)
		return []
	return night.get("*", [])   # ("*": every other outcome of the night)


func _init(p_station: Station, steps: Array) -> void:
	station = p_station
	_steps = steps
	name = "Epilogue"


func _process(delta: float) -> void:
	_empty_step(delta)
	_t += delta
	if not _waiting.is_empty():
		if not _wait_done() and _t < float(_waiting.get("timeout", WAIT_TIMEOUT)):
			return
		_waiting = {}
		objective = ""
		_t = 0.0
	while _i < _steps.size():
		var step: Dictionary = _steps[_i]
		if step.has("if") and not Condition.evaluate(step["if"], Sim.sim):
			_i += 1
			continue
		if _t < float(step.get("after", 0.0)):
			return
		_i += 1
		_t = 0.0
		_run(step)
		if not _waiting.is_empty():
			return


func _run(step: Dictionary) -> void:
	match str(step.get("do", "")):
		"note":
			station.note(StoryText.fill(tr(str(step["key"]))), float(step.get("seconds", 5.0)))
		"objective":
			objective = str(step["key"])
			station.note("▸ " + StoryText.fill(tr(objective)), float(step.get("seconds", 7.0)))
		"line":   # through the radio (or the intercom), with its subtitle
			Sim.line.emit(str(step["key"]), true)
		"radio_quiet":
			var radio := station.consoles.get("radio") as RadioConsole
			if radio:
				radio.silenced = true
			AudioDirector.play_sfx("relay", -4.0)
		"lights":
			create_tween().tween_property(station, "epilogue_light", float(step.get("to", 1.0)), float(step.get("seconds", 2.0)))
		"open_door":
			station.open_blast_door()
		"close_door":
			station.close_blast_door()
		"dawn":
			_dawn(float(step.get("seconds", 8.0)))
		"hellem":
			if station._mara:
				station._mara.epilogue_spot = str(step["to"])
		"clocks":   # the wall clocks run to another time (back to three, for another turn)
			var now := Sim.sim.clock.time_s if station.clock_override < 0.0 else station.clock_override
			station.clock_override = now
			var to := MissionClock.parse(str(step["to"])) if step.has("to") else now
			create_tween().set_trans(Tween.TRANS_SINE).tween_property(station, "clock_override", to, float(step.get("seconds", 6.0)))
		"doc":
			var doc := station.consoles.get(str(step["console"])) as DocumentProp
			if doc:
				doc.body_key = str(step["key"])
		"wait":
			_waiting = step
			_opened = false
		"empty":
			_empty_every = float(step.get("every", 1.0))
			_empty_t = 0.0
			_empty_left = _emptying_order(str(step.get("what", "things")))
		"vanish":
			var node := station.consoles.get(str(step["console"])) as Node3D
			if node:
				_dissolve(node)
		"fade":
			_fade_to(_color(step.get("color", [0, 0, 0])), float(step.get("seconds", 2.0)))
		"end":
			finished.emit()
		"seize":
			station.player.set_physics_process(false)
			station.player.set_process_unhandled_input(false)
		"release":
			station.player.set_physics_process(true)
			station.player.set_process_unhandled_input(true)
		"hush":
			_hush(-60.0, float(step.get("seconds", 1.5)))
		"unhush":
			_hush(0.0, 0.05)
		"voice":
			_play(load(str(step["stream"])) as AudioStream, float(step.get("db", 0.0)))
		"blowout":
			_blowout()
		"apparition":
			_apparition(float(step.get("seconds", 0.3)))
		"black":
			_fade_to(Color.BLACK, 0.0)
		"rewind":
			_rewind()
		"turn_around":
			var p := station.player
			create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(p, "rotation:y", p.rotation.y + PI, float(step.get("seconds", 1.4)))
		"double":
			_double()


## A scare's loudness: "reduce effects" keeps it to a jolt, not a blast.
func _scare_db(db: float) -> float:
	return db - (12.0 if bool(Settings.get_value("access/reduce_effects")) else 0.0)


func _play(stream: AudioStream, db: float) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = stream
	a.volume_db = _scare_db(db)
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


## Every bus but the voice's falls silent (the scare needs the quiet before it).
func _hush(to_db: float, seconds: float) -> void:
	for bus in HUSHED:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		if not has_meta("bus_" + bus):
			set_meta("bus_" + bus, AudioServer.get_bus_volume_db(i))
		var from := AudioServer.get_bus_volume_db(i)
		var target := to_db if to_db < -1.0 else float(get_meta("bus_" + bus))
		create_tween().tween_method(func(v: float) -> void: AudioServer.set_bus_volume_db(i, v), from, target, maxf(seconds, 0.01))


## Every lamp in the room bursts at once: the hit, a white pop, then only a red glow is left.
func _blowout() -> void:
	_hush(0.0, 0.01)
	_play(SCARE_HIT, 2.0)
	for light in station._room_lights:
		light.set_meta("off", true)
	_flash(Color(1, 1, 1), 0.08)
	var red := OmniLight3D.new()
	red.name = "ScareRed"
	red.light_color = Color(0.9, 0.06, 0.04)
	red.light_energy = 2.6
	red.omni_range = 4.0
	red.shadow_enabled = false
	station.add_child(red)
	red.global_position = station.player.camera.global_position + Vector3(0, 1.0, 0)


## The other Hellem, a step in front of the eyes, lit red: there for `seconds`, then gone.
func _apparition(seconds: float) -> void:
	var cam := station.player.camera
	var her := CitySet.MARA.instantiate() as Node3D
	station.add_child(her)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var at := cam.global_position + fwd * 0.8
	at.y = station.player.global_position.y
	her.global_position = at
	her.look_at(Vector3(cam.global_position.x, at.y, cam.global_position.z), Vector3.UP, true)
	for mi in her.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var src := m.get_active_material(0) as BaseMaterial3D
		var dim := StandardMaterial3D.new()
		if src:
			dim.albedo_texture = src.albedo_texture
		dim.albedo_color = Color(0.55, 0.42, 0.4)
		dim.roughness = 0.95
		m.material_override = dim
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := her.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		var anim := ap[0] as AnimationPlayer
		for clip in anim.get_animation_list():
			if str(clip).to_lower().contains("idle"):
				anim.play(clip)
				break
	get_tree().create_timer(seconds).timeout.connect(her.queue_free)


## A frame of light over everything (the lamps going), fading at once.
func _flash(color: Color, seconds: float) -> void:
	_fade_to(color, 0.0)
	create_tween().tween_property(_fade, "color:a", 0.0, seconds)


## The tape runs back: a squeal, the picture whites out, and the operator is in the radio's chair
## again at 23:00, the lamps on, as at the start of every turn.
func _rewind() -> void:
	_play(TAPE_REWIND, 0.0)
	_fade_to(Color(0.9, 0.92, 1.0), 0.15)
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if not is_instance_valid(station) or not is_inside_tree():
			return
		var radio := station.consoles.get("radio") as Node3D
		var p := station.player
		if radio:
			p.global_position = radio.global_position + radio.global_transform.basis.z * 1.0
			p.rotation.y = radio.global_rotation.y
		station.close_blast_door()
		var dawn := station._arrival.get_node_or_null("VestibuleEnd") as MeshInstance3D
		if dawn:
			dawn.transparency = 0.0
		for light in station._room_lights:
			light.remove_meta("off")
		station.epilogue_light = 1.0
		station.clock_override = MissionClock.parse("23:00")
		create_tween().tween_property(_fade, "color:a", 0.0, 0.6))


## The operator himself, down the room, standing still, then coming at the camera in a breath. He
## stands short of whatever is between them (a table): the rush never goes through furniture.
func _double() -> void:
	var cam := station.player.camera
	var me := PlayerBody.BODY_SCENE.instantiate() as Node3D
	me.visible = false   # (until his clip has posed him: the first frame showed him in a T)
	station.add_child(me)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var floor_y := station.player.global_position.y
	var from := Vector3(cam.global_position.x, floor_y + 0.5, cam.global_position.z)   # (under a table top)
	var reach := 4.5
	var hit := station.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + fwd * reach, 1, [station.player.get_rid()]))
	if not hit.is_empty():
		reach = maxf(1.4, from.distance_to(hit["position"]) - 0.5)
	var far := from + fwd * reach
	var near := from + fwd * 0.5
	me.global_position = Vector3(far.x, floor_y, far.z)
	me.look_at(Vector3(cam.global_position.x, floor_y, cam.global_position.z), Vector3.UP, true)
	for mi in me.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := me.find_children("*", "AnimationPlayer", true, false)
	var anim: AnimationPlayer = ap[0] if not ap.is_empty() else null
	if anim:
		anim.play(_clip(anim, ["idle", "breath", "stand"]))
	var shown: WeakRef = weakref(me)   # (a plain capture errors once the station is gone, in tests)
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		var him := shown.get_ref() as Node3D
		if him:
			him.visible = true)
	var t := create_tween()
	t.tween_interval(1.4)
	t.tween_callback(func() -> void:
		_play(SCARE_HIT, 3.0)
		if anim:
			anim.play(_clip(anim, ["run", "sprint", "walk"]), 0.05, 2.2))
	t.tween_property(me, "global_position", Vector3(near.x, floor_y, near.z), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_interval(0.07)
	t.tween_callback(func() -> void: _fade_to(Color.BLACK, 0.0))
	t.tween_interval(0.05)
	t.tween_callback(me.queue_free)


## The first of an animation player's clips whose name holds one of `words` (else its first).
static func _clip(anim: AnimationPlayer, words: Array) -> String:
	var clips := anim.get_animation_list()
	for w in words:
		for c in clips:
			if str(c).to_lower().contains(w):
				return c
	return clips[0] if not clips.is_empty() else ""


func _wait_done() -> bool:
	if _waiting.has("near"):
		var at := _vec(_waiting["near"])
		var p := station.player.global_position
		return Vector2(p.x - at.x, p.z - at.z).length() < float(_waiting.get("radius", 1.0))
	if _waiting.has("use"):
		return station.player.console == station.consoles.get(str(_waiting["use"]))
	if _waiting.has("gone"):   # Hellem out of sight (out of the door, alone)
		return station._mara == null or not station._mara.visible
	if _waiting.has("read"):   # opened, then put down
		var doc := station.consoles.get(str(_waiting["read"])) as DocumentProp
		if doc == null:
			return true
		if doc._reader:
			_opened = true
		return _opened and doc._reader == null and not get_tree().paused
	return true


## What empties out of the room in the hidden ending: "things" (Hellem and every console but the
## radio) while the lights are still on, then the "lights"; the farthest from the operator first, so
## the room closes in on them.
func _emptying_order(what: String) -> Array:
	var items: Array = []
	if what == "lights":
		items.append_array(station._room_lights)
	else:
		for id in station.consoles:
			if id != "radio":
				items.append(station.consoles[id])
		if station._mara and station._mara.visible:
			items.append(station._mara)
	var from := station.player.global_position
	items.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(from) > b.global_position.distance_squared_to(from))
	return items


func _empty_step(delta: float) -> void:
	if _empty_left.is_empty():
		return
	_empty_t -= delta
	if _empty_t > 0.0:
		return
	_empty_t = _empty_every
	var item: Node3D = _empty_left.pop_front()
	if item is Light3D:
		item.set_meta("off", true)
		AudioDirector.play_at("relay", item.global_position, station, -14.0, 0.7)
	else:
		_dissolve(item)


## A console (or Hellem) fades out of the room and is gone: no longer there to use.
func _dissolve(node: Node3D) -> void:
	if station.player.console == node:
		station.player.exit_focus()
	var t := create_tween().set_parallel()
	for mesh in node.find_children("*", "GeometryInstance3D", true, false):
		t.tween_property(mesh, "transparency", 1.0, DISSOLVE)
	t.chain().tween_callback(func() -> void:
		node.visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED   # its interactions leave with it
		for player in node.find_children("*", "AudioStreamPlayer3D", true, false):
			(player as AudioStreamPlayer3D).stop())
	AudioDirector.play_at("relay", node.global_position, station, -12.0, 0.55)


## The last dawn: the vestibule's far end opens onto daylight, which comes down the corridor.
func _dawn(seconds: float) -> void:
	var arrival := station._arrival
	var wall := arrival.get_node_or_null("VestibuleEnd") as MeshInstance3D
	if wall:
		wall.transparency = 1.0   # (it keeps its collision: the walk ends at the light)
	var sky := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.7)
	sky.mesh = quad
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.0, 0.0, 0.0)
	sky.material_override = glow
	sky.position = Vector3(15.6, 1.25, 0)
	sky.rotation_degrees.y = 90.0   # facing back down the vestibule
	arrival.add_child(sky)
	var spill := OmniLight3D.new()
	spill.light_color = Color(0.78, 0.84, 0.95)
	spill.omni_range = 7.0
	spill.light_energy = 0.0
	spill.shadow_enabled = false   # (Hellem fading out beside it threw a huge black blot on the floor)
	spill.position = Vector3(15.0, 1.6, 0)
	arrival.add_child(spill)
	var beam := SpotLight3D.new()
	beam.light_color = spill.light_color
	beam.spot_range = 16.0
	beam.spot_angle = 32.0
	beam.light_energy = 0.0
	beam.light_volumetric_fog_energy = 2.0
	beam.shadow_enabled = true
	beam.position = Vector3(15.4, 1.9, 0)
	beam.rotation_degrees = Vector3(-6, 90, 0)   # down the corridor (−X)
	arrival.add_child(beam)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	t.tween_property(glow, "albedo_color", Color(0.93, 0.95, 1.0), seconds)
	t.tween_property(spill, "light_energy", 2.2, seconds)
	t.tween_property(beam, "light_energy", 5.0, seconds)
	var lamp := arrival.get_node_or_null("VestibuleLamp") as Node3D
	if lamp:
		lamp.visible = false


func _fade_to(color: Color, seconds: float) -> void:
	if _fade == null:
		var layer := CanvasLayer.new()
		layer.layer = 24   # under the ending card (25)
		add_child(layer)
		_fade = ColorRect.new()
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_fade)
	_fade.color = Color(color, 0.0)
	create_tween().tween_property(_fade, "color:a", 1.0, seconds)


static func _vec(v: Variant) -> Vector3:
	var a := v as Array
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _color(v: Variant) -> Color:
	var a := v as Array
	return Color(float(a[0]), float(a[1]), float(a[2]))
