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
## Portes secrètes : {pos, found, dc, searched}. Tant qu'elle n'est pas trouvée, la case reste un mur.
var secrets: Array = []
## Salles secrètes (Rect2i), reliées au reste de l'étage par une porte secrète.
var secret_rooms: Array = []


## Forme des étages selon le thème du donjon : nombre et taille des salles, piliers, couloirs.
const STYLES := {
	"donjon": {"rooms": 11, "w": [5, 11], "h": [4, 7]},
	"crypte": {"rooms": 14, "w": [4, 9], "h": [4, 6], "pillars": 3},
	"caverne": {"rooms": 10, "w": [6, 12], "h": [5, 8], "cave": true},
	"forteresse": {"rooms": 8, "w": [8, 13], "h": [5, 8], "pillars": 2, "wide": true},
}

var _style: Dictionary = {}


func generate(rng: RandomNumberGenerator, w: int, h: int, final_floor: bool, style: String = "donjon") -> void:
	_style = STYLES.get(style, STYLES["donjon"])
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
	while rooms.size() < int(_style["rooms"]) and tries < 400:
		tries += 1
		var rw := rng.randi_range(_style["w"][0], _style["w"][1])
		var rh := rng.randi_range(_style["h"][0], _style["h"][1])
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
		if _style.get("cave", false):
			_carve_cave_room(rng, r)
		else:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					tiles[y * w + x] = FLOOR
			if _style.has("pillars"):
				_add_pillars(r, int(_style["pillars"]))
	for i in range(1, rooms.size()):
		_connect(rng, rooms[i - 1], rooms[i])
	for k in 2:
		var a := rng.randi_range(0, rooms.size() - 1)
		var b := rng.randi_range(0, rooms.size() - 1)
		if a != b:
			_connect(rng, rooms[a], rooms[b])
	start = _center(rooms[0])
	_fill_unreachable()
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
	secrets = []
	secret_rooms = []
	_add_secret_room(rng)


## Petite salle cachée dans un massif de roche, reliée à un couloir ou une salle par un passage
## dont la dernière case est une porte secrète (un mur tant qu'on ne l'a pas trouvée).
func _add_secret_room(rng: RandomNumberGenerator) -> bool:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for attempt in 300:
		var rw := rng.randi_range(3, 5)
		var rh := rng.randi_range(3, 4)
		var r := Rect2i(rng.randi_range(2, width - rw - 2), rng.randi_range(2, height - rh - 2), rw, rh)
		if not _all_wall(r.grow(1)):
			continue
		var c := _center(r)
		var order := dirs.duplicate()
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp
		for d in order:
			# premier mur hors de la salle, au milieu du côté choisi
			var p: Vector2i = c
			while r.has_point(p):
				p += d
			var passage: Array = []
			var side := Vector2i(d.y, d.x)
			for k in 7:
				if not in_bounds(p + d) or p.x < 1 or p.y < 1 or p.x > width - 2 or p.y > height - 2:
					break
				if get_tile(p) != WALL or get_tile(p + side) != WALL or get_tile(p - side) != WALL:
					break
				passage.append(p)
				if get_tile(p + d) == FLOOR:
					for y in range(r.position.y, r.end.y):
						for x in range(r.position.x, r.end.x):
							tiles[y * width + x] = FLOOR
					for q in passage.slice(0, passage.size() - 1):
						tiles[q.y * width + q.x] = FLOOR
					secrets.append({"pos": p, "found": false, "dc": 15, "searched": false})
					secret_rooms.append(r)
					return true
				p += d
	return false


func _all_wall(r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not in_bounds(Vector2i(x, y)) or tiles[y * width + x] != WALL:
				return false
	return true


## Porte secrète non trouvée à cette case (ou null).
func secret_at(p: Vector2i) -> Variant:
	for sd in secrets:
		if sd["pos"] == p:
			return sd
	return null


## Ouvre une porte secrète trouvée : la case devient du sol.
func reveal_secret(sd: Dictionary) -> void:
	sd["found"] = true
	var p: Vector2i = sd["pos"]
	tiles[p.y * width + p.x] = FLOOR


func _center(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


## Salle de caverne : ellipse aux bords irréguliers dans le rectangle de la salle.
func _carve_cave_room(rng: RandomNumberGenerator, r: Rect2i) -> void:
	var c := Vector2(r.position) + Vector2(r.size - Vector2i.ONE) / 2.0
	var rad := Vector2(r.size) / 2.0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var k := Vector2((x - c.x) / rad.x, (y - c.y) / rad.y).length_squared()
			if k <= 1.0 + rng.randf_range(-0.3, 0.15):
				tiles[y * width + x] = FLOOR
	var center := _center(r)
	tiles[center.y * width + center.x] = FLOOR


## Rangées de piliers le long des grands murs d'une salle (jamais sur la croix centrale).
func _add_pillars(r: Rect2i, step: int) -> void:
	if r.size.x < 7 or r.size.y < 5:
		return
	var center := _center(r)
	for y in [r.position.y + 1, r.end.y - 2]:
		for x in range(r.position.x + 1, r.end.x - 1, step):
			if x != center.x and y != center.y:
				tiles[y * width + x] = WALL


## Couloir de caverne : marche qui serpente vers la cible, par endroits sur deux cases de large.
func _carve_winding(rng: RandomNumberGenerator, from: Vector2i, to: Vector2i) -> void:
	var p := from
	var steps := 0
	while p != to and steps < 600:
		steps += 1
		var d := to - p
		var step := Vector2i.ZERO
		if rng.randf() < 0.25:
			step = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][rng.randi_range(0, 3)]
		elif d.x != 0 and (d.y == 0 or rng.randi_range(0, absi(d.x) + absi(d.y) - 1) < absi(d.x)):
			step = Vector2i(signi(d.x), 0)
		else:
			step = Vector2i(0, signi(d.y))
		var n := p + step
		if n.x < 1 or n.y < 1 or n.x > width - 2 or n.y > height - 2:
			continue
		p = n
		tiles[p.y * width + p.x] = FLOOR
		if rng.randf() < 0.3:
			var side := p + Vector2i(step.y, step.x)
			if side.x >= 1 and side.y >= 1 and side.x <= width - 2 and side.y <= height - 2:
				tiles[side.y * width + side.x] = FLOOR
	if p != to:
		_carve_h(p.x, to.x, p.y)
		_carve_v(p.y, to.y, to.x)


## Les cases de sol coupées du départ redeviennent des murs (aucun monstre ni coffre hors d'atteinte).
func _fill_unreachable() -> void:
	var reach := bfs_distances(start)
	for y in height:
		for x in width:
			if tiles[y * width + x] == FLOOR and not reach.has(Vector2i(x, y)):
				tiles[y * width + x] = WALL


func _connect(rng: RandomNumberGenerator, a: Rect2i, b: Rect2i) -> void:
	var c1 := _center(a)
	var c2 := _center(b)
	if _style.get("cave", false):
		_carve_winding(rng, c1, c2)
		return
	if rng.randi() % 2 == 0:
		_carve_h(c1.x, c2.x, c1.y)
		_carve_v(c1.y, c2.y, c2.x)
	else:
		_carve_v(c1.y, c2.y, c1.x)
		_carve_h(c1.x, c2.x, c2.y)


func _carve_h(x1: int, x2: int, y: int) -> void:
	var wide: bool = _style.get("wide", false)
	for x in range(mini(x1, x2), maxi(x1, x2) + 1):
		if tiles[y * width + x] == WALL:
			tiles[y * width + x] = FLOOR
		# Couloirs de deux cases de large (forteresse)
		if wide and y + 1 <= height - 2 and tiles[(y + 1) * width + x] == WALL:
			tiles[(y + 1) * width + x] = FLOOR


func _carve_v(y1: int, y2: int, x: int) -> void:
	var wide: bool = _style.get("wide", false)
	for y in range(mini(y1, y2), maxi(y1, y2) + 1):
		if tiles[y * width + x] == WALL:
			tiles[y * width + x] = FLOOR
		if wide and x + 1 <= width - 2 and tiles[y * width + x + 1] == WALL:
			tiles[y * width + x + 1] = FLOOR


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
		"secrets": secrets.duplicate(true), "secret_rooms": secret_rooms.duplicate(),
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
	g.secrets = (d.get("secrets", []) as Array).duplicate(true)
	g.secret_rooms = (d.get("secret_rooms", []) as Array).duplicate()
	return g
