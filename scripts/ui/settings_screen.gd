extends Control
## Écran Réglages (depuis le menu principal) : langue, son et tutoriel.

signal back_requested
## Langue changée : main reconstruit l'écran pour l'afficher dans la nouvelle langue.
signal language_changed

const SoundSettings := preload("res://scripts/ui/sound_settings.gd")
const Tutorial := preload("res://scripts/ui/tutorial.gd")

var tutorial_btn: Button
var language_opt: OptionButton
var _tutorial_hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	var title := Label.new()
	title.text = "Réglages"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(title)
	var lsec := Label.new()
	lsec.text = "Langue"
	lsec.add_theme_font_size_override("font_size", 22)
	box.add_child(lsec)
	language_opt = OptionButton.new()
	language_opt.custom_minimum_size = Vector2(0, 40)
	# Noms des langues jamais traduits : chacun reconnaît la sienne.
	language_opt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var codes := ["auto"] + Lang.LANGUAGES.keys()
	for code in codes:
		var label: String = Lang.LANGUAGES.get(code, "")
		if code == "auto":
			label = Lang.f("Langue du système (%s)", [Lang.LANGUAGES[Lang.system_language()]])
		language_opt.add_item(label)
		language_opt.set_item_metadata(language_opt.item_count - 1, code)
	language_opt.select(codes.find(Lang.setting()))
	language_opt.item_selected.connect(func(i: int):
		Lang.set_language(str(language_opt.get_item_metadata(i)))
		language_changed.emit())
	box.add_child(language_opt)
	var section := Label.new()
	section.text = "Son"
	section.add_theme_font_size_override("font_size", 22)
	box.add_child(section)
	box.add_child(SoundSettings.new())
	var hint := Label.new()
	hint.text = "Les réglages sont enregistrés automatiquement. Ils restent modifiables en partie depuis le menu pause (Échap)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	box.add_child(hint)
	var tsec := Label.new()
	tsec.text = "Tutoriel"
	tsec.add_theme_font_size_override("font_size", 22)
	box.add_child(tsec)
	tutorial_btn = Button.new()
	tutorial_btn.custom_minimum_size = Vector2(0, 40)
	tutorial_btn.pressed.connect(_toggle_tutorial)
	box.add_child(tutorial_btn)
	_tutorial_hint = Label.new()
	_tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_hint.add_theme_font_size_override("font_size", 13)
	_tutorial_hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	box.add_child(_tutorial_hint)
	_refresh_tutorial()
	box.add_child(HSeparator.new())
	var back := Button.new()
	back.text = "Retour  [Échap]"
	back.custom_minimum_size = Vector2(0, 46)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func(): back_requested.emit())
	box.add_child(back)


func _toggle_tutorial() -> void:
	if Tutorial.is_active(Session.guild):
		Tutorial.set_mode("non")
	else:
		Tutorial.restart()
	_refresh_tutorial()


func _refresh_tutorial() -> void:
	if Tutorial.is_active(Session.guild):
		tutorial_btn.text = "Désactiver le tutoriel"
		_tutorial_hint.text = "Des conseils s'affichent pendant l'expédition, chacun une seule fois, au moment où ils servent."
	else:
		tutorial_btn.text = "Revoir le tutoriel"
		_tutorial_hint.text = "Les conseils de la première expédition reprendront depuis le début, à l'expédition suivante."


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back_requested.emit()
