class_name UiAssets
extends RefCounted
## Accès aux images du jeu (figurines, objets). Retourne null si l'image n'existe pas.


static func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null


static func hero_mini(cls: String) -> Texture2D:
	return _tex("res://assets/minis/%s.png" % cls)


static func item_icon(item_id: String) -> Texture2D:
	return _tex("res://assets/items/%s.png" % item_id)


static func title(text: String, font_size: int = 28) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color("#ffd75e"))
	return l


static func panel_box(bg: Color = Color(0.11, 0.11, 0.14)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(12)
	return sb


## Bouton du menu et des écrans qui en partent : fond sombre bordé de bronze, cadre doré au
## survol. primary : l'action principale de l'écran, fond doré sombre et texte doré.
static func style_button(b: Button, primary: bool = false) -> void:
	var base := Color(0.30, 0.22, 0.09) if primary else Color(0.12, 0.12, 0.15)
	var edge := Color("#c9a94a") if primary else Color(0.32, 0.28, 0.20)
	var states := {
		"normal": [base, edge, 1],
		"hover": [base.lightened(0.10), Color("#ffd75e"), 2],
		"pressed": [base.darkened(0.15), Color("#ffd75e"), 2],
		"hover_pressed": [base.lightened(0.04), Color("#ffd75e"), 2],
		"focus": [Color(0, 0, 0, 0), Color("#ffd75e"), 1],
		"disabled": [Color(0.10, 0.10, 0.12), Color(0.20, 0.20, 0.22), 1],
	}
	for st in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[st][0]
		sb.border_color = states[st][1]
		sb.set_border_width_all(states[st][2])
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(8)
		sb.draw_center = st != "focus"
		b.add_theme_stylebox_override(st, sb)
	var font := Color("#ffd75e") if primary else Color(0.90, 0.90, 0.93)
	b.add_theme_color_override("font_color", font)
	b.add_theme_color_override("font_hover_color", Color("#ffe9a0") if primary else Color("#ffd75e"))
	b.add_theme_color_override("font_pressed_color", Color("#ffd75e"))
	b.add_theme_color_override("font_hover_pressed_color", Color("#ffd75e"))
	b.add_theme_color_override("font_focus_color", font)
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.42, 0.46))


## Fond du menu et des écrans qui en partent : dalles de donjon en mosaïque, très assombries,
## sous un halo clair au centre et noir aux bords, comme éclairées par une lanterne.
static func add_dungeon_background(parent: Control) -> void:
	var tiles := TextureRect.new()
	tiles.texture = load("res://assets/decor/sol.png")
	tiles.stretch_mode = TextureRect.STRETCH_TILE
	tiles.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tiles.modulate = Color(0.32, 0.30, 0.28)
	tiles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tiles)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.04, 0.03, 0.35))
	grad.set_color(1, Color(0.02, 0.02, 0.03, 0.97))
	var halo_tex := GradientTexture2D.new()
	halo_tex.gradient = grad
	halo_tex.fill = GradientTexture2D.FILL_RADIAL
	halo_tex.fill_from = Vector2(0.5, 0.45)
	halo_tex.fill_to = Vector2(1.05, 1.0)
	var halo := TextureRect.new()
	halo.texture = halo_tex
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_SCALE
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(halo)
