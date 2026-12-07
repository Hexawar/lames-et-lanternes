extends Control
## Fenêtre « Nouveautés » : notes des versions (data/versions.md, et data/versions.en.md pour le
## jeu en anglais ; intégrés au jeu exporté).
## Affichée une fois après chaque changement de version (mise à jour automatique ou zip
## installé à la main), avec toutes les versions parues depuis la dernière vue, et à la
## demande depuis l'écran d'accueil. La dernière version présentée au joueur est retenue
## dans user://nouveautes.cfg.

signal closed

const Updater := preload("res://scripts/ui/updater.gd")

const NOTES_PATH := "res://data/versions.md"
const NOTES_PATH_EN := "res://data/versions.en.md"
const SEEN_SECTION := "nouveautes"
const SEEN_KEY := "derniere_version_vue"
## Dernière version publiée sans cette fenêtre : un joueur qui a des héros mais n'a jamais vu
## les nouveautés vient au plus de celle-ci.
const BEFORE_NEWS := "2026.12.03.2"

static var seen_path := "user://nouveautes.cfg"   # remplacé par les tests

var _title: Label
var _sub: Label
var _text: RichTextLabel
var _btn: Button


# --- notes (testées sans affichage) ---

## Sections du fichier de notes, de la plus récente à la plus ancienne : [{version, texte}].
static func load_sections(path: String = NOTES_PATH) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var current: Dictionary = {}
	for line in FileAccess.get_file_as_string(path).replace("\r\n", "\n").split("\n"):
		if line.begins_with("## "):
			current = {"version": line.substr(3).strip_edges(), "texte": ""}
			out.append(current)
		elif line.begins_with("# "):
			current = {}
		elif not current.is_empty():
			current["texte"] += line + "\n"
	for s in out:
		s["texte"] = (s["texte"] as String).strip_edges()
	out.sort_custom(func(a, b): return Updater.is_newer(a["version"], b["version"]))
	return out


## Notes dans la langue du jeu : en anglais, le texte de data/versions.en.md pour chaque version
## qui y a sa section, le français sinon. en_path : remplacé par les tests.
static func load_notes(path: String = NOTES_PATH, en_path: String = NOTES_PATH_EN) -> Array:
	var sections := load_sections(path)
	if Lang.is_french():
		return sections
	var en := {}
	for s in load_sections(en_path):
		if not (s["texte"] as String).is_empty():
			en[s["version"]] = s["texte"]
	for s in sections:
		s["texte"] = en.get(s["version"], s["texte"])
	return sections


## Sections des versions plus récentes que after (exclue) et pas plus récentes que upto (incluse).
static func sections_between(sections: Array, after: String, upto: String) -> Array:
	return sections.filter(func(s): return (after == "" or Updater.is_newer(s["version"], after)) \
		and not Updater.is_newer(s["version"], upto))


## Markdown simple des notes -> BBCode : **gras**, `code` (texte simple), listes « - ».
static func to_bbcode(md: String) -> String:
	var bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	var lines: Array = []
	var in_list := false
	for line in md.split("\n"):
		var l := line.replace("[", "[lb]").replace("`", "")
		l = bold.sub(l, "[b]$1[/b]", true)
		var item := l.begins_with("- ")
		if item and not in_list:
			lines.append("[ul bullet=•]" + l.substr(2))   # liste à puces : retrait des lignes suivantes
		elif item:
			lines.append(l.substr(2))
		else:
			if in_list:
				lines[lines.size() - 1] += "[/ul]"
			lines.append(l)
		in_list = item
	if in_list:
		lines[lines.size() - 1] += "[/ul]"
	return "\n".join(lines)


## Texte complet de la fenêtre pour une liste de sections.
static func sections_bbcode(sections: Array) -> String:
	var parts: Array = []
	for s in sections:
		parts.append(Lang.f("[font_size=22][color=#ffd75e]Version %s[/color][/font_size]\n%s", [s["version"], to_bbcode(s["texte"])]))
	return "\n\n".join(parts)


static func last_seen() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(seen_path) != OK:
		return ""
	return str(cfg.get_value(SEEN_SECTION, SEEN_KEY, ""))


static func mark_seen(version: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(seen_path)
	cfg.set_value(SEEN_SECTION, SEEN_KEY, version)
	cfg.save(seen_path)


## Sections à présenter au lancement (vide = rien à montrer), et mémorise la version courante.
## from : version d'avant la mise à jour automatique (--depuis=), "" si inconnue.
## Jamais vu les nouveautés : un joueur qui a déjà des héros vient d'une version sans cette
## fenêtre (au plus BEFORE_NEWS, ou from) ; un nouveau joueur n'a rien de « nouveau ».
static func sections_at_startup(has_heroes: bool, from: String = "", sections: Array = []) -> Array:
	var current := Updater.current_version()
	var seen := last_seen()
	if sections.is_empty():
		sections = load_notes()
	var shown: Array = []
	if seen == "":
		if has_heroes:
			shown = sections_between(sections, from if from != "" else BEFORE_NEWS, current)
			if shown.is_empty():
				shown = sections_between(sections, "", current).slice(0, 1)
	elif Updater.is_newer(current, seen):
		shown = sections_between(sections, seen, current)
	if seen != current:
		mark_seen(current)
	return shown


# --- fenêtre ---

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(760, 0)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(_title)
	_sub = Label.new()
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	box.add_child(_sub)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 420)
	box.add_child(scroll)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 16)
	_text.add_theme_font_size_override("bold_font_size", 16)
	_text.add_theme_constant_override("line_separation", 4)
	scroll.add_child(_text)
	_btn = Button.new()
	_btn.text = "Fermer"
	_btn.custom_minimum_size = Vector2(0, 44)
	_btn.pressed.connect(_close)
	box.add_child(_btn)


## Affiche des sections. updated : version installée par la mise à jour automatique ("" sinon).
func show_sections(sections: Array, updated: String = "", all_versions: bool = false) -> void:
	if updated != "":
		_title.text = "Mise à jour terminée"
		_sub.text = Lang.f("Lames & Lanternes est maintenant en version %s. Vos héros et vos sauvegardes sont conservés.", [updated])
		_btn.text = "Jouer"
	elif all_versions:
		_title.text = "Nouveautés"
		_sub.text = Lang.f("Vous jouez à la version %s. Toutes les versions parues :", [Updater.current_version()])
	else:
		_title.text = "Nouveautés"
		_sub.text = Lang.f("Vous jouez maintenant à la version %s.", [Updater.current_version()])
		_btn.text = "Jouer"
	if sections.is_empty():
		_text.text = "[color=#9a9aa8]Pas de notes pour cette version.[/color]"
	else:
		if not all_versions and sections.size() > 1:
			_sub.text += Lang.t(" Nouveautés depuis votre dernière version :")
		_text.text = sections_bbcode(sections)
	_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
