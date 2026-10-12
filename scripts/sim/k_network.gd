class_name KNetwork
extends RefCounted
## Chapter 4 (CHAPTER_04 §2.1): the Line K gallery as a graph of straight tunnels (a tree), in the
## tunnel's own x/z metres. Radio inside the gallery travels along the tunnels: a link loses
## strength with the distance walked and with every bend on the way. The robot's link is the best
## of the relays it can reach (the base on Sala K's rack, or the antenna Hellem lowers, and the
## repeaters it dropped), and a relay never passes on more than it receives.
##
## mission.json "k_network": {"nodes": {id: [x, z]}, "edges": [[a, b], ...], "width": m,
##     "range": m, "bend_loss": f, "connect_min": f, ...}

var nodes: Dictionary = {}      # id -> Vector2
var edges: Array[Dictionary] = []   # {a, b, len}
var width: float = 2.4
var range_m: float = 90.0
var bend_loss: float = 0.12
var connect_min: float = 0.25
var _adj: Dictionary = {}       # node id -> [neighbour ids]
## Rooms opening off a node (the lab): inside one the robot is still in the gallery, at that node.
var rooms: Array[Dictionary] = []   # {node, rect: Rect2}


func setup(data: Dictionary) -> void:
	for id in data.get("nodes", {}):
		var p: Array = data["nodes"][id]
		nodes[str(id)] = Vector2(float(p[0]), float(p[1]))
		_adj[str(id)] = []
	for e in data.get("edges", []):
		var a := str(e[0])
		var b := str(e[1])
		edges.append({"a": a, "b": b, "len": (nodes[a] as Vector2).distance_to(nodes[b])})
		(_adj[a] as Array).append(b)
		(_adj[b] as Array).append(a)
	for r in data.get("rooms", []):
		var c: Array = r["center"]
		var size: Array = r["size"]
		rooms.append({"node": str(r["node"]), "rect": Rect2(float(c[0]) - float(size[0]) * 0.5, float(c[1]) - float(size[1]) * 0.5, float(size[0]), float(size[1]))})
	width = float(data.get("width", width))
	range_m = float(data.get("range", range_m))
	bend_loss = float(data.get("bend_loss", bend_loss))
	connect_min = float(data.get("connect_min", connect_min))


func is_empty() -> bool:
	return edges.is_empty()


## The nearest point of the gallery: {"edge": index, "t": 0..1 from a to b, "d": metres off its axis}.
func project(p: Vector2) -> Dictionary:
	var best := {"edge": -1, "t": 0.0, "d": INF}
	for i in edges.size():
		var a: Vector2 = nodes[edges[i]["a"]]
		var b: Vector2 = nodes[edges[i]["b"]]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < float(best["d"]):
			best = {"edge": i, "t": t, "d": d}
	return best


## Inside the gallery (on a tunnel, not in Sala K or the service tunnel).
func contains(p: Vector2) -> bool:
	if is_empty():
		return false
	for r in rooms:
		if (r["rect"] as Rect2).has_point(p):
			return true
	return float(project(p)["d"]) <= width * 0.5 + 0.4


func point_of(proj: Dictionary) -> Vector2:
	var e: Dictionary = edges[int(proj["edge"])]
	return (nodes[e["a"]] as Vector2).lerp(nodes[e["b"]], float(proj["t"]))


## Distance along the tunnels between two points of the gallery, and the bends on the way.
func path(p: Vector2, q: Vector2) -> Dictionary:
	var pp := project(p)
	var pq := project(q)
	var p_on := point_of(pp)
	var q_on := point_of(pq)
	if int(pp["edge"]) == int(pq["edge"]):
		return {"dist": p_on.distance_to(q_on), "bends": 0}
	var ep: Dictionary = edges[int(pp["edge"])]
	var eq: Dictionary = edges[int(pq["edge"])]
	var best := {"dist": INF, "bends": 0}
	for x in [ep["a"], ep["b"]]:
		for y in [eq["a"], eq["b"]]:
			var route := _node_path(str(x), str(y))
			if route.is_empty():
				continue
			var points: Array[Vector2] = [p_on]
			for n in route:
				points.append(nodes[n])
			points.append(q_on)
			var dist := 0.0
			for i in points.size() - 1:
				dist += points[i].distance_to(points[i + 1])
			var bends := _bends(points)
			if dist < float(best["dist"]) - 0.01 or (absf(dist - float(best["dist"])) <= 0.01 and bends < int(best["bends"])):
				best = {"dist": dist, "bends": bends}
	return best


## Link quality over a path: falls with distance, and loses a share at every bend.
func strength(dist: float, bends: int) -> float:
	var by_distance := clampf(1.0 - pow(dist / range_m, 1.6), 0.0, 1.0)
	return clampf(by_distance - bend_loss * bends, 0.0, 1.0)


func link(p: Vector2, q: Vector2) -> float:
	var route := path(p, q)
	return strength(float(route["dist"]), int(route["bends"]))


## The quality each repeater works at (−1 when it reaches no relay well enough to pass anything on).
## A repeater hears the best connected relay and passes on no more than it hears.
func relay_qualities(base: Vector2, base_q: float, repeaters: Array) -> Array[float]:
	var q: Array[float] = []
	q.resize(repeaters.size())
	q.fill(-1.0)
	var changed := true
	while changed:
		changed = false
		for i in repeaters.size():
			var best := minf(base_q, link(base, repeaters[i]))
			for j in repeaters.size():
				if j != i and q[j] >= 0.0:
					best = maxf(best, minf(q[j], link(repeaters[j], repeaters[i])))
			if best >= connect_min and best > q[i] + 0.0001:
				q[i] = best
				changed = true
	return q


## The robot's link at `p`: the best relay it can hear, as good as that relay's own link at most.
func signal_at(p: Vector2, base: Vector2, base_q: float, repeaters: Array) -> float:
	var best := minf(base_q, link(base, p))
	var q := relay_qualities(base, base_q, repeaters)
	for i in repeaters.size():
		if q[i] >= 0.0:
			best = maxf(best, minf(q[i], link(repeaters[i], p)))
	return best


func _node_path(from: String, to: String) -> Array[String]:
	var parent := {from: ""}
	var queue: Array[String] = [from]
	while not queue.is_empty():
		var n: String = queue.pop_front()
		if n == to:
			break
		for m in _adj.get(n, []):
			if not parent.has(m):
				parent[m] = n
				queue.append(str(m))
	var out: Array[String] = []
	if not parent.has(to):
		return out
	var cur := to
	while cur != "":
		out.push_front(cur)
		cur = str(parent[cur])
	return out


## Direction changes along a polyline (segments shorter than 10 cm are skipped).
static func _bends(points: Array[Vector2]) -> int:
	var dirs: Array[Vector2] = []
	for i in points.size() - 1:
		var d := points[i + 1] - points[i]
		if d.length() > 0.1:
			dirs.append(d.normalized())
	var count := 0
	for i in dirs.size() - 1:
		if dirs[i].dot(dirs[i + 1]) < 0.95:
			count += 1
	return count
