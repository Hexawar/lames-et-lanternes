extends Control
## Affichage de la carte : cases colorées et figurines posées sur un socle
## (bleu = héros, rouge = monstres). Molette de la souris : zoom.

signal tile_clicked(tile: Vector2i, button: int)
signal tile_hovered(tile: Vector2i)

const MINIS_DIR := "res://assets/minis/"
const DECOR_DIR := "res://assets/decor/"
const TILE_MIN := 28
const TILE_MAX := 72
const TILE_DEFAULT := 46

const COL_BG := Color(0.03, 0.03, 0.04)
const COL_WALL := Color(0.40, 0.36, 0.31)
const COL_FLOOR := Color(0.19, 0.18, 0.17)
const COL_STAIRS := Color(1.0, 0.84, 0.37)
const COL_REACH := Color(0.35, 0.55, 1.0, 0.20)
const COL_HERO_BASE := Color("#2f6dff")
const COL_MONSTER_BASE := Color("#d8343a")

var state: GameState = null
var focus := Vector2i.ZERO
var target_id := -1
var ally_id := -1
var reach: Dictionary = {}
var hover := Vector2i(-1, -1)
var tile: int = TILE_DEFAULT
var _offset := Vector2.ZERO
var _minis: Dictionary = {}   # clé (classe ou type de monstre) -> Texture2D ou null
var _decor: Dictionary = {}   # sol, mur, escalier, coffre, coffre_ouvert -> Texture2D ou null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	# En combat, on redessine en continu pour animer la pastille du héros actif.
	if state != null and state.mode == GameState.COMBAT:
		var c := state.current_actor()
		if c != null and c.is_hero:
			queue_redraw()


func _mini(c: Creature) -> Texture2D:
	var key: String = c.cls if c.is_hero else c.mtype
	if not _minis.has(key):
		var path := MINIS_DIR + key + ".png"
		_minis[key] = load(path) if ResourceLoader.exists(path) else null
	return _minis[key]


func _deco(key: String) -> Texture2D:
	if not _decor.has(key):
		var path := DECOR_DIR + key + ".png"
		_decor[key] = load(path) if ResourceLoader.exists(path) else null
	return _decor[key]


## Dessine une texture de case avec une orientation pseudo-aléatoire (fixe pour une case donnée),
## pour casser la répétition du motif.
func _tile_tex(tex: Texture2D, r: Rect2, p: Vector2i, mod: Color) -> void:
	var h := absi(p.x * 73856093 ^ p.y * 19349663)
	var angle := (h % 4) * PI / 2.0
	var flip := Vector2(-1.0 if (h >> 2) & 1 else 1.0, 1.0)
	draw_set_transform(r.get_center(), angle, flip)
	draw_texture_rect(tex, Rect2(-r.size / 2.0, r.size), false, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _compute_offset() -> void:
	var d := state.dungeon
	var map_px := Vector2(d.width, d.height) * tile
	var o := size / 2.0 - (Vector2(focus) + Vector2(0.5, 0.5)) * tile
	if map_px.x <= size.x:
		o.x = (size.x - map_px.x) / 2.0
	else:
		o.x = clampf(o.x, size.x - map_px.x, 0.0)
	if map_px.y <= size.y:
		o.y = (size.y - map_px.y) / 2.0
	else:
		o.y = clampf(o.y, size.y - map_px.y, 0.0)
	_offset = o.round()


func tile_rect(p: Vector2i) -> Rect2:
	return Rect2(_offset + Vector2(p) * tile, Vector2(tile, tile))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COL_BG)
	if state == null or state.dungeon == null:
		return
	_compute_offset()
	var d := state.dungeon
	var font := get_theme_default_font()
	var view := Rect2(Vector2.ZERO, size).grow(tile)
	var tex_floor := _deco("sol")
	var tex_wall := _deco("mur")
	var tex_stairs := _deco("escalier")
	for y in d.height:
		for x in d.width:
			var p := Vector2i(x, y)
			if not d.is_explored(p):
				continue
			var r := tile_rect(p)
			if not view.intersects(r):
				continue
			var vis := state.visible_tiles.has(p)
			var t := d.get_tile(p)
			# hors du champ de vision : case déjà explorée, assombrie
			var mod := Color.WHITE if vis else Color(0.32, 0.32, 0.38)
			var tex := tex_wall if t == Dungeon.WALL else tex_floor
			if tex != null:
				_tile_tex(tex, r, p, mod)
			else:
				var col := COL_WALL if t == Dungeon.WALL else COL_FLOOR
				draw_rect(r.grow(-0.5), col * mod)
			if t != Dungeon.WALL:
				# ombre portée au pied d'un mur, pour donner du relief
				if d.get_tile(p + Vector2i(0, -1)) == Dungeon.WALL:
					draw_rect(Rect2(r.position, Vector2(tile, tile * 0.22)), Color(0, 0, 0, 0.45))
				if d.get_tile(p + Vector2i(-1, 0)) == Dungeon.WALL:
					draw_rect(Rect2(r.position, Vector2(tile * 0.12, tile)), Color(0, 0, 0, 0.3))
				if vis:
					draw_rect(r, Color(0, 0, 0, 0.22), false, 1.0)
			if t == Dungeon.STAIRS:
				if tex_stairs != null:
					draw_texture_rect(tex_stairs, r, false, mod)
				else:
					_text(font, r, ">", int(tile * 0.75), COL_STAIRS if vis else COL_STAIRS.darkened(0.5))
			if vis and reach.has(p):
				draw_rect(r.grow(-1.0), COL_REACH)
	# coffres
	for ch in state.chests:
		var cp: Vector2i = ch["pos"]
		if not d.is_explored(cp):
			continue
		var opened: bool = ch["opened"]
		var ctex := _deco("coffre_ouvert" if opened else "coffre")
		var cmod := Color.WHITE if state.visible_tiles.has(cp) else Color(0.4, 0.4, 0.45)
		if opened:
			cmod = cmod * Color(0.75, 0.75, 0.75)
		if ctex != null:
			var tr := tile_rect(cp)
			draw_texture_rect(ctex, Rect2(tr.position + Vector2(tile * 0.06, tile * 0.02), Vector2(tile * 0.88, tile * 0.88)), false, cmod)
		else:
			var cr := tile_rect(cp).grow(-tile * 0.25)
			draw_rect(cr, Color(0.45, 0.4, 0.35) if opened else Color(0.85, 0.6, 0.2))
			draw_rect(cr, Color(0, 0, 0, 0.6), false, 1.5)
	# créatures, de haut en bas pour que les figurines du premier plan passent devant
	var shown: Array = []
	for c in state.creatures:
		if c.dead or (not c.is_hero and not state.visible_tiles.has(c.pos)):
			continue
		if view.intersects(tile_rect(c.pos)):
			shown.append(c)
	shown.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	var current := state.current_actor()
	for c in shown:
		_draw_creature(c, font, state.mode == GameState.COMBAT and c == current)
	if d.in_bounds(hover) and d.is_explored(hover):
		draw_rect(tile_rect(hover), Color(1, 1, 1, 0.5), false, 1.0)


func _ellipse(center: Vector2, radius: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return pts


func _ring(center: Vector2, radius: Vector2, col: Color, width: float) -> void:
	var pts := _ellipse(center, radius)
	pts.append(pts[0])
	draw_polyline(pts, col, width, true)


func _draw_creature(c: Creature, font: Font, is_current: bool) -> void:
	var r := tile_rect(c.pos)
	var down := c.is_down()
	# socle : bleu pour les héros, rouge pour les monstres
	var base_c := r.position + Vector2(tile * 0.5, tile * 0.80)
	var base_r := Vector2(tile * 0.46, tile * 0.17)
	var base_col := COL_HERO_BASE if c.is_hero else COL_MONSTER_BASE
	draw_colored_polygon(_ellipse(base_c + Vector2(0, 2), base_r), Color(0, 0, 0, 0.5))
	draw_colored_polygon(_ellipse(base_c, base_r), base_col.darkened(0.35) if down else base_col)
	_ring(base_c, base_r, base_col.lightened(0.45), 1.5)
	# anneaux de sélection autour du socle
	if is_current:
		_ring(base_c, base_r + Vector2(4, 3), Color.WHITE, 2.0)
	if c.id == target_id:
		_ring(base_c, base_r + Vector2(6, 4), Color("#ff4040"), 3.0)
	if c.id == ally_id:
		_ring(base_c, base_r + Vector2(6, 4), Color("#50ff80"), 2.5)
	# figurine (déborde un peu vers le haut, comme une vraie miniature)
	var tex := _mini(c)
	var fig := Rect2(r.position + Vector2(tile * -0.03, tile * -0.14), Vector2(tile * 1.06, tile * 1.06))
	if c.boss:
		fig = fig.grow(tile * 0.18)
		fig.position.y -= tile * 0.18
	if tex != null:
		var mod := Color(0.55, 0.55, 0.55, 0.9) if down else Color.WHITE
		if down:
			# héros à terre : figurine couchée
			draw_set_transform(fig.get_center() + Vector2(0, tile * 0.25), PI / 2, Vector2.ONE)
			draw_texture_rect(tex, Rect2(-fig.size / 2, fig.size), false, mod)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		else:
			draw_texture_rect(tex, fig, false, mod)
	else:
		var col := Color(0.45, 0.45, 0.45) if down else Color(c.color)
		draw_circle(r.get_center(), tile * 0.40, col)
		_text(font, r, c.letter, int(tile * 0.6), Color(0.05, 0.05, 0.05))
	# pastille des héros : initiale sur la couleur de classe, pour distinguer deux héros de même classe
	if c.is_hero:
		var bc := r.position + Vector2(tile * 0.86, tile * 0.14)
		var br := maxf(7.0, tile * 0.19)
		var badge_col := Color(c.color)
		if is_current:
			# héros dont c'est le tour : la pastille clignote (allumée 0,45 s, éteinte 0,35 s)
			var lit := Time.get_ticks_msec() % 800 < 450
			if lit:
				br *= 1.25
				draw_circle(bc, br + 5.0, Color(1, 1, 1, 0.9))
				badge_col = badge_col.lerp(Color.WHITE, 0.35)
		draw_circle(bc, br + 1.5, Color(0, 0, 0, 0.7))
		draw_circle(bc, br, badge_col)
		_text(font, Rect2(bc - Vector2(br, br), Vector2(br, br) * 2), c.letter, int(br * 1.4), Color(0.05, 0.05, 0.05))
	# pastilles des états : en colonne le long du bord gauche, sous la zone des pastilles d'initiale
	# (lettre sur la couleur de l'état)
	var i := 0
	for cid in c.conditions:
		var cd: Dictionary = GameData.CONDITIONS.get(cid, {})
		if cd.is_empty():
			continue
		var pr := maxf(6.0, tile * 0.14)
		var pc := r.position + Vector2(pr + 1.0, tile * 0.34 + pr + i * (pr * 2.0 + 1.0))
		draw_circle(pc, pr + 1.5, Color(0, 0, 0, 0.75))
		draw_circle(pc, pr, Color(cd["color"]))
		_text(font, Rect2(pc - Vector2(pr, pr), Vector2(pr, pr) * 2), cd["icon"], int(pr * 1.4), Color(0.05, 0.05, 0.05))
		i += 1
	if down:
		_text(font, r, "x", int(tile * 0.7), Color("#ff6b6b"))
	# barre de vie sous le socle
	if c.hp < c.max_hp and c.hp > 0:
		var bw := tile * 0.8
		var bar := Rect2(r.position + Vector2(tile * 0.1, tile - 4), Vector2(bw, 4))
		draw_rect(bar, Color(0.15, 0, 0))
		draw_rect(Rect2(bar.position, Vector2(bw * float(c.hp) / c.max_hp, 4)), Color("#50d050") if c.is_hero else Color("#e04848"))


func _text(font: Font, r: Rect2, s: String, fsize: int, col: Color) -> void:
	var asc := font.get_ascent(fsize)
	var desc := font.get_descent(fsize)
	var y := r.position.y + (r.size.y + asc - desc) / 2.0
	draw_string(font, Vector2(r.position.x, y), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fsize, col)


func tile_at(local: Vector2) -> Vector2i:
	return Vector2i(((local - _offset) / tile).floor())


func set_zoom(new_tile: int) -> void:
	tile = clampi(new_tile, TILE_MIN, TILE_MAX)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				tile_clicked.emit(tile_at(event.position), event.button_index)
				accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				set_zoom(tile + 4)
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				set_zoom(tile - 4)
				accept_event()
	elif event is InputEventMouseMotion:
		var t := tile_at(event.position)
		if t != hover:
			hover = t
			tile_hovered.emit(t)
			queue_redraw()
