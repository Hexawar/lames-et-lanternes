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
