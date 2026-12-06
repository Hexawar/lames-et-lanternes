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
## Aperçu du trajet au survol : cases du chemin, nombre de cases que le héros peut encore
## parcourir (-1 : sans limite, hors combat), cases d'où partirait une attaque d'opportunité.
var preview_path: Array = []
var preview_limit := -1
var preview_risky: Dictionary = {}
## Visée d'un sort : cases de la zone touchée, cibles possibles (ids), cible hors de portée.
var aim_cells: Dictionary = {}
var aim_ids: Array = []
var aim_bad := false
## Vue déplacée en faisant glisser la carte (bouton du milieu), en cases. Remise à zéro quand
## la vue se recentre sur un autre héros ou une autre case.
var pan := Vector2.ZERO
var _dragging := false
var _pan_focus := Vector2i(-99999, -99999)
var tile: int = TILE_DEFAULT
var _offset := Vector2.ZERO
var _minis: Dictionary = {}   # clé (classe ou type de monstre) -> Texture2D ou null
var _decor: Dictionary = {}   # sol, mur, escalier, coffre, coffre_ouvert -> Texture2D ou null

# Animations : les règles changent les positions d'un coup, l'affichage les fait glisser.
const MOVE_SPEED := 8.0      # cases par seconde (plus vite quand la figurine a du retard)
const SNAP_DIST := 8.0       # au-delà, la figurine est posée sans glisser (nouvel étage, chargement)
const FLOAT_TIME := 1.1      # durée d'un chiffre flottant, en secondes
const FLASH_TIME := 0.35
const SHAKE_TIME := 0.2
const CONE_TIME := 0.8       # souffle de dragon : cases embrasées qui s'éteignent
var _disp: Dictionary = {}   # id -> position affichée (en cases, flottante)
var _paths: Dictionary = {}  # id -> étapes restantes (Vector2i) d'un déplacement de monstre
var _floats: Array = []      # chiffres flottants : {id, pos, text, color, big, age, delay}
var _flashes: Array = []     # éclairs des coups critiques : {pos, age}
var _shake := 0.0
var _cones: Array = []       # souffles : {cells, age}
var _cam := Vector2.ZERO
var _cam_ready := false
var _anim_state: GameState = null
var _anim_floor := -1

# Bulle d'information de la créature survolée, posée sous sa figurine (au-dessus faute de place).
var _tip: PanelContainer
var _tip_label: RichTextLabel
var _tip_id := -1


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_tip = PanelContainer.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, 0.92)
	sb.border_color = Color(0.62, 0.55, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	_tip.add_theme_stylebox_override("panel", sb)
	_tip_label = RichTextLabel.new()
	_tip_label.bbcode_enabled = true
	_tip_label.fit_content = true
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tip_label.scroll_active = false
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label.add_theme_font_size_override("normal_font_size", 14)
	_tip_label.add_theme_font_size_override("bold_font_size", 14)
	_tip.add_child(_tip_label)
	add_child(_tip)


## Affiche (id >= 0) ou masque (id < 0) la bulle d'information d'une créature.
func show_creature_info(id: int, text: String) -> void:
	_tip_id = id
	if id < 0 or text == "":
		_tip.visible = false
		return
	if _tip_label.text != text:
		_tip_label.text = text
		_tip.reset_size()
	_tip.visible = true
	_place_tip()


## Vrai si la bulle d'information est affichée (tests).
func creature_info_visible() -> bool:
	return _tip.visible


## Pose la bulle sous la figurine, au-dessus si elle déborderait en bas, sans sortir de la carte.
func _place_tip() -> void:
	if not _tip.visible:
		return
	var c := state.get_creature(_tip_id) if state != null else null
	if c == null or c.hp <= 0 and not c.is_hero:
		_tip.visible = false
		return
	var r := _creature_rect(c)
	var sz := _tip.get_combined_minimum_size()
	_tip.size = sz
	var x := clampf(r.get_center().x - sz.x / 2.0, 4.0, maxf(4.0, size.x - sz.x - 4.0))
	var y := r.end.y + 4.0
	if y + sz.y > size.y - 4.0:
		y = r.position.y - sz.y - 4.0
	_tip.position = Vector2(x, maxf(4.0, y))


func _process(delta: float) -> void:
	if state == null:
		return
	if state != _anim_state or state.floor_num != _anim_floor:
		# Nouvelle partie, partie chargée ou nouvel étage : tout est posé sans animation.
		_anim_state = state
		_anim_floor = state.floor_num
		_disp.clear()
		_paths.clear()
		_floats.clear()
		_flashes.clear()
		_cones.clear()
		_cam_ready = false
	var busy := _update_motion(delta)
	busy = _update_effects(delta) or busy
	_place_tip()   # suit la figurine qui glisse, le zoom et la caméra
	# En combat, on redessine en continu pour animer la pastille du héros actif.
	var c := state.current_actor() if state.mode == GameState.COMBAT else null
	if busy or (c != null and c.is_hero):
		queue_redraw()


## Vrai tant qu'une figurine glisse vers sa case (l'IA attend la fin du mouvement).
func is_moving() -> bool:
	if state == null:
		return false
	for c in state.creatures:
		if not _paths.get(c.id, []).is_empty():
			return true
		if _disp.has(c.id) and (_disp[c.id] as Vector2).distance_to(Vector2(c.pos)) > 0.01:
			return true
	return false


func _update_motion(delta: float) -> bool:
	var any := false
	var alive := {}
	for c in state.creatures:
		alive[c.id] = true
		var target := Vector2(c.pos)
		if not _disp.has(c.id):
			_disp[c.id] = target
			continue
		var cur: Vector2 = _disp[c.id]
		var path: Array = _paths.get(c.id, [])
		var goal := Vector2(path[0]) if not path.is_empty() else target
		if path.is_empty() and cur.distance_to(target) > SNAP_DIST:
			_disp[c.id] = target
			any = true
			continue
		if cur == goal:
			if not path.is_empty():
				path.pop_front()
				any = true
			continue
		var remaining := cur.distance_to(goal) + path.size()
		var nxt := cur.move_toward(goal, delta * maxf(MOVE_SPEED, remaining * 10.0))
		_disp[c.id] = nxt
		any = true
		if nxt == goal and not path.is_empty():
			path.pop_front()
	for id in _disp.keys():
		if not alive.has(id):
			_disp.erase(id)
			_paths.erase(id)
	# La caméra suit le héros en douceur.
	var f := Vector2(focus)
	if not _cam_ready or _cam.distance_to(f) > SNAP_DIST * 2.0:
		_cam = f
		_cam_ready = true
	elif _cam != f:
		_cam = _cam.lerp(f, minf(1.0, delta * 8.0))
		if _cam.distance_to(f) < 0.02:
			_cam = f
		any = true
	return any


func _update_effects(delta: float) -> bool:
	for fl in _floats:
		fl["age"] += delta
	_floats = _floats.filter(func(fl): return fl["age"] < fl["delay"] + FLOAT_TIME)
	for fl in _flashes:
		fl["age"] += delta
	_flashes = _flashes.filter(func(fl): return fl["age"] < FLASH_TIME)
	for co in _cones:
		co["age"] += delta
	_cones = _cones.filter(func(co): return co["age"] < CONE_TIME)
	_shake = maxf(0.0, _shake - delta)
	return not _floats.is_empty() or not _flashes.is_empty() or not _cones.is_empty() or _shake > 0.0


## Effets envoyés par la partie (Session.fx_played) : chiffres de dégâts et de soins, ratés,
## éclairs des critiques, chemins des monstres.
func play_fx(events: Array) -> void:
	for e in events:
		var id: int = int(e.get("id", -1))
		match str(e.get("t", "")):
			"path":
				_paths[id] = (e["cells"] as Array).duplicate()
			"hit":
				var crit: bool = e.get("crit", false)
				var col := Color("#ffd75e") if crit else (Color("#ff6b6b") if e.get("hero", false) else Color("#fff2c0"))
				_add_float(e, (Lang.t("-%d !") if crit else "-%d") % int(e["amount"]), col, crit)
				if crit:
					_flashes.append({"pos": Vector2(e["pos"]), "id": id, "age": 0.0})
					_shake = SHAKE_TIME
			"heal":
				_add_float(e, "+%d" % int(e["amount"]), Color("#7dff8a"), false)
			"miss":
				_add_float(e, Lang.t("raté"), Color("#c8c8d4"), false)
			"cone":
				_cones.append({"cells": (e["cells"] as Array).duplicate(), "age": 0.0})
				_shake = SHAKE_TIME * 2.0
	queue_redraw()


func _add_float(e: Dictionary, text: String, col: Color, big: bool) -> void:
	var id: int = int(e.get("id", -1))
	# Plusieurs chiffres sur la même créature : ils partent l'un après l'autre.
	var n := _floats.filter(func(fl): return fl["id"] == id and fl["age"] < fl["delay"] + 0.3).size()
	_floats.append({"id": id, "pos": Vector2(e["pos"]), "text": text, "color": col, "big": big, "age": 0.0, "delay": n * 0.18})


## Position affichée d'une créature (en cases).
func _disp_of(id: int, fallback: Vector2) -> Vector2:
	return _disp.get(id, fallback)


func _creature_rect(c: Creature) -> Rect2:
	return Rect2(_offset + _disp_of(c.id, Vector2(c.pos)) * tile, Vector2(tile, tile))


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


## Texture du thème du donjon (sol_crypte…), sinon celle du donjon classique.
func _theme_deco(key: String) -> Texture2D:
	if state.theme != "donjon":
		var tex := _deco("%s_%s" % [key, state.theme])
		if tex != null:
			return tex
	return _deco(key)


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
	var cam := _cam if _cam_ready else Vector2(focus)
	if focus != _pan_focus:
		_pan_focus = focus
		pan = Vector2.ZERO
	pan = (cam + pan).clamp(Vector2.ZERO, Vector2(d.width - 1, d.height - 1)) - cam
	cam += pan
	var o := size / 2.0 - (cam + Vector2(0.5, 0.5)) * tile
	if map_px.x <= size.x:
		o.x = (size.x - map_px.x) / 2.0
	else:
		o.x = clampf(o.x, size.x - map_px.x, 0.0)
	if map_px.y <= size.y:
		o.y = (size.y - map_px.y) / 2.0
	else:
		o.y = clampf(o.y, size.y - map_px.y, 0.0)
	if _shake > 0.0:
		var k := _shake / SHAKE_TIME * tile * 0.08
		o += Vector2(randf_range(-k, k), randf_range(-k, k))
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
	var tex_floor := _theme_deco("sol")
	var tex_wall := _theme_deco("mur")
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
	_draw_events()
	_draw_hidden()
	# créatures, de haut en bas pour que les figurines du premier plan passent devant
	var shown: Array = []
	for c in state.creatures:
		if c.dead or (not c.is_hero and not state.visible_tiles.has(c.pos)):
			continue
		if view.intersects(_creature_rect(c)):
			shown.append(c)
	shown.sort_custom(func(a, b): return _disp_of(a.id, Vector2(a.pos)).y < _disp_of(b.id, Vector2(b.pos)).y)
	_draw_cones()
	var current := state.current_actor()
	for c in shown:
		_draw_creature(c, font, state.mode == GameState.COMBAT and c == current)
	_draw_aim()
	_draw_preview(font)
	_draw_effects(font)
	if d.in_bounds(hover) and d.is_explored(hover):
		draw_rect(tile_rect(hover), Color(1, 1, 1, 0.5), false, 1.0)


## Trajet survolé : un point par case (rouge au-delà du déplacement restant), un « ! » orange là où
## le héros quitterait le contact d'un ennemi (attaque d'opportunité), le nombre de cases au bout.
func _draw_preview(font: Font) -> void:
	if preview_path.is_empty():
		return
	var ok_col := Color(0.6, 0.85, 1.0, 0.95)
	var far_col := Color(1.0, 0.38, 0.38, 0.95)
	for i in preview_path.size():
		var r := tile_rect(preview_path[i])
		var col := ok_col if preview_limit < 0 or i < preview_limit else far_col
		draw_circle(r.get_center(), maxf(2.5, tile * 0.09), Color(0, 0, 0, 0.6))
		draw_circle(r.get_center(), maxf(2.0, tile * 0.07), col)
	for p in preview_risky:
		var r := tile_rect(p)
		var c := r.position + Vector2(tile * 0.22, tile * 0.22)
		draw_circle(c, tile * 0.17, Color(0, 0, 0, 0.75))
		draw_circle(c, tile * 0.14, Color("#ff9a50"))
		_text(font, Rect2(c - Vector2(tile * 0.14, tile * 0.14), Vector2(tile * 0.28, tile * 0.28)), "!", int(tile * 0.26), Color.BLACK)
	var n := preview_path.size()
	var end := tile_rect(preview_path[n - 1])
	var txt := Lang.f("%d case%s", [n, "s" if n > 1 else ""])
	var fsize := maxi(11, int(tile * 0.3))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 10
	var box := Rect2(end.get_center() + Vector2(-w / 2.0, -tile * 0.95), Vector2(w, fsize + 6))
	draw_rect(box, Color(0, 0, 0, 0.75))
	_text(font, box, txt, fsize, ok_col if preview_limit < 0 or n <= preview_limit else far_col)


## Visée d'un sort : zone touchée teintée (rouge si la cible est hors de portée), cibles possibles cerclées.
func _draw_aim() -> void:
	var zone := Color(1.0, 0.35, 0.35, 0.30) if aim_bad else Color(1.0, 0.6, 0.15, 0.30)
	for p in aim_cells:
		draw_rect(tile_rect(p), zone)
	for id in aim_ids:
		var c := state.get_creature(id)
		if c == null:
			continue
		var r := tile_rect(c.pos)
		draw_rect(r.grow(-1.5), Color(1.0, 0.6, 0.15, 0.9), false, 2.0)


## Salles spéciales (fontaine, autel, prisonnier, grimoire), assombries une fois résolues.
func _draw_events() -> void:
	var d := state.dungeon
	for ev in state.events:
		var ep: Vector2i = ev["pos"]
		if not d.is_explored(ep):
			continue
		var emod := Color.WHITE if state.visible_tiles.has(ep) else Color(0.4, 0.4, 0.45)
		if ev["done"]:
			emod = emod * Color(0.5, 0.5, 0.5)
		var r := tile_rect(ep)
		var tex := _deco("evenement_%s" % ev["kind"])
		if tex != null:
			draw_texture_rect(tex, Rect2(r.position + Vector2(tile * 0.04, 0.0), Vector2(tile * 0.92, tile * 0.92)), false, emod)
		else:
			draw_circle(r.get_center(), tile * 0.32, Color(0.35, 0.55, 0.95) * emod)
			draw_arc(r.get_center(), tile * 0.32, 0, TAU, 24, Color(0, 0, 0, 0.6), 1.5)
		if not ev["done"] and state.visible_tiles.has(ep):
			# liseré doré : un choix attend le groupe
			draw_rect(r.grow(-1.5), Color(1.0, 0.84, 0.37, 0.8), false, 2.0)


## Portes secrètes trouvées et pièges repérés (assombris une fois déclenchés ou désamorcés).
func _draw_hidden() -> void:
	var d := state.dungeon
	var door_tex := _deco("porte_secrete")
	for sd in d.secrets:
		var sp: Vector2i = sd["pos"]
		if not sd["found"] or not d.is_explored(sp):
			continue
		var smod := Color.WHITE if state.visible_tiles.has(sp) else Color(0.4, 0.4, 0.45)
		var r := tile_rect(sp)
		if door_tex != null:
			draw_texture_rect(door_tex, r, false, smod)
		else:
			draw_rect(r.grow(-tile * 0.15), Color(0.45, 0.3, 0.15) * smod)
			draw_rect(r.grow(-tile * 0.15), Color(0, 0, 0, 0.6), false, 1.5)
	for t in state.traps:
		var tp: Vector2i = t["pos"]
		if not t["found"] or not d.is_explored(tp):
			continue
		var tmod := Color.WHITE if state.visible_tiles.has(tp) else Color(0.4, 0.4, 0.45)
		if t["spent"]:
			tmod = tmod * Color(0.55, 0.55, 0.55)
		var r := tile_rect(tp)
		var tex := _deco("piege_%s" % t["kind"])
		if tex != null:
			draw_texture_rect(tex, r.grow(-tile * 0.04), false, tmod)
		else:
			var col := Color(0.9, 0.25, 0.2) * tmod
			var inner := r.grow(-tile * 0.22)
			draw_line(inner.position, inner.end, col, 3.0)
			draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), col, 3.0)
		if not t["spent"] and state.visible_tiles.has(tp):
			# liseré rouge : piège encore armé
			draw_rect(r.grow(-1.5), Color(1.0, 0.3, 0.25, 0.85), false, 2.0)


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


## Souffle de dragon : les cases du cône s'embrasent (jaune au centre, orange au bord) puis s'éteignent.
func _draw_cones() -> void:
	for co in _cones:
		var k: float = co["age"] / CONE_TIME
		var alpha := 0.75 * (1.0 - k * k)
		for p in co["cells"]:
			var r := tile_rect(p)
			draw_rect(r, Color(1.0, 0.42, 0.1, alpha))
			draw_rect(r.grow(-tile * (0.18 + 0.12 * k)), Color(1.0, 0.85, 0.35, alpha * 0.8))


func _draw_effects(font: Font) -> void:
	for fl in _flashes:
		var k: float = fl["age"] / FLASH_TIME
		var center: Vector2 = _offset + (_disp_of(fl["id"], fl["pos"]) + Vector2(0.5, 0.45)) * tile
		draw_circle(center, tile * (0.35 + 0.45 * k), Color(1, 1, 0.85, 0.75 * (1.0 - k)))
		_ring(center, Vector2.ONE * tile * (0.5 + 0.6 * k), Color(1, 0.85, 0.3, 1.0 - k), 3.0)
	for fl in _floats:
		var t: float = fl["age"] - fl["delay"]
		if t < 0.0:
			continue
		var k := t / FLOAT_TIME
		var fsize := maxi(14, int(tile * (0.62 if fl["big"] else 0.46)))
		if t < 0.12:
			fsize = int(fsize * 1.3)   # petit « pop » à l'apparition
		var alpha := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		var text: String = fl["text"]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var p: Vector2 = _offset + (_disp_of(fl["id"], fl["pos"]) + Vector2(0.5, 0.15)) * tile + Vector2(-w / 2.0, -k * tile * 0.8)
		var col: Color = fl["color"]
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, maxi(3, fsize / 6), Color(0, 0, 0, alpha))
		draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(col, alpha))


func _draw_creature(c: Creature, font: Font, is_current: bool) -> void:
	var r := _creature_rect(c)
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


func _notification(what: int) -> void:
	# Souris sortie de la carte : plus de case survolée, donc plus de bulle.
	if what == NOTIFICATION_MOUSE_EXIT:
		_dragging = false
	if what == NOTIFICATION_MOUSE_EXIT and hover != Vector2i(-1, -1):
		hover = Vector2i(-1, -1)
		tile_hovered.emit(hover)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if state == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		# Faire glisser la carte pour regarder ailleurs ; elle se recentre au mouvement suivant.
		_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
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
		if _dragging:
			pan -= event.relative / float(tile)
			queue_redraw()
		var t := tile_at(event.position)
		if t != hover:
			hover = t
			tile_hovered.emit(t)
			queue_redraw()
