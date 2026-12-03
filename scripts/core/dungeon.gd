class_name Dungeon
extends RefCounted
## Carte d'un étage : salles reliées par des couloirs, générées à partir d'une graine.

const WALL := 0
const FLOOR := 1
const STAIRS := 2

var width: int = 48
var height: int = 32
var tiles := PackedByteArray()
var explored := PackedByteArray()
var rooms: Array = []           # Array de Rect2i
var start := Vector2i.ZERO
var stairs := Vector2i(-1, -1)  # (-1, -1) au dernier étage
var boss_room: int = -1


func generate(rng: RandomNumberGenerator, w: int, h: int, final_floor: bool) -> void:
	width = w
	height = h
	tiles = PackedByteArray()
	tiles.resize(w * h)
	tiles.fill(WALL)
	explored = PackedByteArray()
	explored.resize(w * h)
	explored.fill(0)
	rooms = []
	var tries := 0
	while rooms.size() < 11 and tries < 400:
		tries += 1
		var rw := rng.randi_range(5, 11)
		var rh := rng.randi_range(4, 7)
		var r := Rect2i(rng.randi_range(1, w - rw - 1), rng.randi_range(1, h - rh - 1), rw, rh)
		var ok := true
		for o in rooms:
			if r.grow(2).intersects(o):
				ok = false
				break
		if ok:
			rooms.append(r)
	rooms.sort_custom(func(a, b): return a.position.x < b.position.x)
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				tiles[y * w + x] = FLOOR
	for i in range(1, rooms.size()):
		_connect(rng, rooms[i - 1], rooms[i])
	for k in 2:
		var a := rng.randi_range(0, rooms.size() - 1)
		var b := rng.randi_range(0, rooms.size() - 1)
		if a != b:
			_connect(rng, rooms[a], rooms[b])
	start = _center(rooms[0])
	# La salle la plus éloignée (en distance de marche) accueille l'escalier ou le boss.
	var distances := bfs_distances(start)
	var far_idx := rooms.size() - 1
	var far_d := -1
	for i in range(1, rooms.size()):
		var c := _center(rooms[i])
		var dd: int = distances.get(c, -1)
		if dd > far_d:
			far_d = dd
			far_idx = i
	if final_floor:
		boss_room = far_idx
		stairs = Vector2i(-1, -1)
	else:
		boss_room = -1
		stairs = _center(rooms[far_idx])
		tiles[stairs.y * w + stairs.x] = STAIRS


func _center(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


func _connect(rng: RandomNumberGenerator, a: Rect2i, b: Rect2i) -> void:
	var c1 := _center(a)
	var c2 := _center(b)
	if rng.randi() % 2 == 0:
		_carve_h(c1.x, c2.x, c1.y)
		_carve_v(c1.y, c2.y, c2.x)
	else:
		_carve_v(c1.y, c2.y, c1.x)
		_carve_h(c1.x, c2.x, c2.y)


func _carve_h(x1: int, x2: int, y: int) -> void:
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		if tiles[y * width + x] == WALL:
			tiles[y * width + x] = FLOOR


func _carve_v(y1: int, y2: int, x: int) -> void:
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		if tiles[y * width + x] == WALL:
			tiles[y * width + x] = FLOOR


func in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


func get_tile(p: Vector2i) -> int:
	if not in_bounds(p):
		return WALL
	return tiles[p.y * width + p.x]


func is_floor(p: Vector2i) -> bool:
	return get_tile(p) != WALL


func is_explored(p: Vector2i) -> bool:
	return in_bounds(p) and explored[p.y * width + p.x] == 1


func set_explored(p: Vector2i) -> void:
	if in_bounds(p):
		explored[p.y * width + p.x] = 1


func room_cells(r: Rect2i) -> Array:
	var out: Array = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var p := Vector2i(x, y)
			if get_tile(p) == FLOOR:
				out.append(p)
	return out


func bfs_distances(from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var queue: Array = [from]
	var head := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in dirs:
			var n: Vector2i = cur + d
			if is_floor(n) and not dist.has(n):
				dist[n] = dist[cur] + 1
				queue.append(n)
	return dist


## Vrai si rien ne bloque la ligne de vue entre a et b (les extrémités ne comptent pas).
func line_clear(a: Vector2i, b: Vector2i) -> bool:
	var x0 := a.x
	var y0 := a.y
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	while true:
		if x0 == b.x and y0 == b.y:
			return true
		if not (x0 == a.x and y0 == a.y) and get_tile(Vector2i(x0, y0)) == WALL:
			return false
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true


## Cases visibles depuis origin dans un rayon donné.
func fov(origin: Vector2i, radius: int) -> Array:
	var out: Array = []
	var r2 := radius * radius + radius
	for y in range(origin.y - radius, origin.y + radius + 1):
		for x in range(origin.x - radius, origin.x + radius + 1):
			var p := Vector2i(x, y)
			if not in_bounds(p):
				continue
			var dx := x - origin.x
			var dy := y - origin.y
			if dx * dx + dy * dy > r2:
				continue
			if line_clear(origin, p):
				out.append(p)
	return out


func to_dict() -> Dictionary:
	return {
		"width": width, "height": height, "tiles": tiles, "explored": explored,
		"rooms": rooms.duplicate(), "start": start, "stairs": stairs, "boss_room": boss_room,
	}


static func from_dict(d: Dictionary) -> Dungeon:
	var g := Dungeon.new()
	g.width = d["width"]
	g.height = d["height"]
	g.tiles = d["tiles"]
	g.explored = d["explored"]
	g.rooms = (d["rooms"] as Array).duplicate()
	g.start = d["start"]
	g.stairs = d["stairs"]
	g.boss_room = d["boss_room"]
	return g
