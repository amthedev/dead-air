class_name TunnelPlan
extends RefCounted
## The service tunnel's plan as the robot finds it (DIVERSAO §4.3, Duskers): a 1 m grid over the
## tunnel, the K duct and Sala K, in tunnel x/z metres. A cell is revealed once the robot has been
## within REACH of it, or had it in its lamp's beam (LAMP_REACH, the camera head's way), with a clear
## line inside the tunnel to it: never through a wall, never what it has not been near. The duct and
## the K cable are known once a cell they are in has been revealed. Pure data: the robot console
## draws it; tested without a screen.

const REACH := 2.5          # metres round the robot it maps with its lamp or infrared on
const DARK_REACH := 1.0     # with both off: only what it is touching (it maps what it sees)
const LAMP_REACH := 6.0     # along its lamp's beam (lamp or infrared on)
const LAMP_HALF := 0.49     # rad (28°): the lamp beam's bright core
const STEP := 0.25          # line-of-sight samples

## The spaces, as x/z rectangles (Rect2: x, z, width, depth): the tunnel's two legs, the K duct and
## Sala K (TunnelSet's walls).
var rects: Array[Rect2] = []
var duct: Rect2
var room: Rect2
var cells := {}             # Vector2i -> Rect2 (the cell clipped to its space)
var revealed := {}          # Vector2i -> true
var cable: Array = []       # the K cable's centre line, x/z (Vector2), with its face's normal
var _last := Vector3(INF, INF, INF)


func _init(with_sala_k: bool = true) -> void:
	rects.append(Rect2(-1.5, -41.5, 3.0, 41.5))     # north from the hatch
	rects.append(Rect2(-1.5, -41.5, 33.5, 3.0))     # east under the canal
	if with_sala_k:
		duct = Rect2(-7.6, TunnelSet.K_DUCT_Z - 0.55, 6.1, 1.1)
		room = Rect2(-12.0, -15.0, 4.4, 6.0)
		rects.append(duct)
		rects.append(room)
		for p in KCable.route():
			var v: Vector3 = p[0]
			var n: Vector3 = p[1]
			cable.append([Vector2(v.x, v.z), Vector2(n.x, n.z)])
	for r in rects:
		for i in range(floori(r.position.x), ceili(r.end.x) + 1):
			for j in range(floori(r.position.y), ceili(r.end.y) + 1):
				var c := Vector2i(i, j)
				var clip := Rect2(i - 0.5, j - 0.5, 1.0, 1.0).intersection(r)
				if clip.get_area() >= 0.25 and not cells.has(c):
					cells[c] = clip


## Inside the tunnel's spaces (with a centimetre's grace on their edges).
func inside(p: Vector2) -> bool:
	for r in rects:
		if r.grow(0.01).has_point(p):
			return true
	return false


## A clear line from `a` to `b` without leaving the spaces (no seeing through a wall).
func clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / STEP))
	for k in n + 1:
		if not inside(a.lerp(b, float(k) / n)):
			return false
	return true


## The robot at `p` (x/z), its camera head looking along `look` (x/z), its lamp on or not: what it
## maps from here. Returns whether anything new was revealed.
func reveal(p: Vector2, look: Vector2, lamp: bool) -> bool:
	var key := Vector3(p.x, p.y, atan2(look.y, look.x) if lamp else 99.0)
	if key.distance_to(_last) < 0.1:
		return false
	_last = key
	var found := false
	var dir := look.normalized()
	for c in cells:
		if revealed.has(c):
			continue
		var centre := (cells[c] as Rect2).get_center()
		var to := centre - p
		var d := to.length()
		var near := d <= (REACH if lamp else DARK_REACH)
		var lit := lamp and d <= LAMP_REACH and d > 0.01 and absf(dir.angle_to(to)) <= LAMP_HALF
		if (near or lit) and clear(p, _toward(centre, p)):
			revealed[c] = true
			found = true
	return found


## A point just inside the cell towards the robot (its centre can sit on a space's very edge).
func _toward(centre: Vector2, p: Vector2) -> Vector2:
	return centre + (p - centre).limit_length(0.3)


## Whether the point (x/z) lies in a revealed cell (one on a space's edge counts for the cell it
## touches: the K cable runs on the duct's wall, outside the cells' grid lines).
func is_revealed(p: Vector2) -> bool:
	var c := Vector2i(roundi(p.x), roundi(p.y))
	if cells.has(c):
		return revealed.has(c)
	for side in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		if cells.has(c + side) and (cells[c + side] as Rect2).grow(0.1).has_point(p):
			return revealed.has(c + side)
	return false


## Whether the duct's mouth has been seen (a duct cell revealed).
func duct_known() -> bool:
	if duct.size == Vector2.ZERO:
		return false
	for c in revealed:
		if duct.has_point((cells[c] as Rect2).get_center()):
			return true
	return false


func room_known() -> bool:
	if room.size == Vector2.ZERO:
		return false
	for c in revealed:
		if room.has_point((cells[c] as Rect2).get_center()):
			return true
	return false


## The K cable's stretches the robot has seen: [a, b, normal] for each piece of its centre line whose
## middle lies in a revealed cell (its drop from the slab is a point in plan: left out).
func cable_seen() -> Array:
	var out: Array = []
	for k in cable.size() - 1:
		var a: Vector2 = cable[k][0]
		var b: Vector2 = cable[k + 1][0]
		if a.distance_to(b) < 0.001:
			continue
		if is_revealed((a + b) * 0.5):
			out.append([a, b, cable[k][1]])
	return out


## Whether this cell side is a wall (its neighbour across it is not part of the plan).
func wall(c: Vector2i, side: Vector2i) -> bool:
	return not cells.has(c + side)


## The revealed area's bounds (x/z), with `p` in it.
func bounds(p: Vector2) -> Rect2:
	var box := Rect2(p, Vector2.ZERO)
	for c in revealed:
		box = box.merge(cells[c])
	return box


func get_state() -> Array:
	var out: Array = []
	for c in revealed:
		out.append([c.x, c.y])
	return out


func set_state(state: Array) -> void:
	revealed.clear()
	_last = Vector3(INF, INF, INF)
	for c in state:
		var v := Vector2i(int(c[0]), int(c[1]))
		if cells.has(v):
			revealed[v] = true
