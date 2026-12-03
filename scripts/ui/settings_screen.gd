extends Control
## Écran Réglages (depuis le menu principal) : son pour l'instant.

signal back_requested

const SoundSettings := preload("res://scripts/ui/sound_settings.gd")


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
	box.add_child(HSeparator.new())
	var back := Button.new()
	back.text = "Retour  [Échap]"
	back.custom_minimum_size = Vector2(0, 46)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func(): back_requested.emit())
	box.add_child(back)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back_requested.emit()
