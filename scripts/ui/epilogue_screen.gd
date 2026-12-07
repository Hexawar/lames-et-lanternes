extends Control
## Écran de fin de la campagne (P2b) : épilogue selon les choix de la guilde, héros de la guilde,
## choix faits et bilan de la campagne. Montré au retour du dernier chapitre réussi, et depuis
## l'écran Campagnes (« Revoir l'épilogue »).

signal back_requested

var epilogue_text: RichTextLabel
var recap_text: RichTextLabel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g: Guild = Session.guild
	var cp := Campaign.data(Campaign.id_of(g))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(820, 0)
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var sub := Label.new()
	sub.text = Lang.f("Campagne « %s »", [Lang.t(cp["name"])])
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	box.add_child(sub)
	var title := Label.new()
	title.text = "La lumière revient"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(title)

	# Les héros vivants de la guilde, en figurines
	var minis := HBoxContainer.new()
	minis.alignment = BoxContainer.ALIGNMENT_CENTER
	minis.add_theme_constant_override("separation", 6)
	box.add_child(minis)
	for h in g.living().slice(0, 8):
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		minis.add_child(col)
		var tr := TextureRect.new()
		tr.texture = UiAssets.hero_mini(h.cls)
		tr.custom_minimum_size = Vector2(72, 72)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.tooltip_text = Lang.f("%s — %s niv. %d", [h.name, h.class_label(), h.level])
		col.add_child(tr)
		var nm := Label.new()
		nm.text = h.name
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 13)
		col.add_child(nm)

	epilogue_text = RichTextLabel.new()
	epilogue_text.bbcode_enabled = true
	epilogue_text.fit_content = true
	epilogue_text.scroll_active = false
	epilogue_text.custom_minimum_size = Vector2(820, 0)
	epilogue_text.add_theme_font_size_override("normal_font_size", 18)
	epilogue_text.text = Campaign.epilogue(g)
	box.add_child(epilogue_text)

	box.add_child(HSeparator.new())
	recap_text = RichTextLabel.new()
	recap_text.bbcode_enabled = true
	recap_text.fit_content = true
	recap_text.scroll_active = false
	recap_text.add_theme_font_size_override("normal_font_size", 15)
	recap_text.text = _recap(g, cp)
	box.add_child(recap_text)

	var back := Button.new()
	back.text = "Retour aux campagnes  [Échap]"
	back.custom_minimum_size = Vector2(0, 46)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func(): back_requested.emit())
	box.add_child(back)


## Choix faits et bilan chiffré de la campagne.
static func _recap(g: Guild, cp: Dictionary) -> String:
	var made := Campaign.choices_of(g)
	var lines: Array = []
	for cho in cp.get("choices", []):
		var o := Campaign.option(cho, str(made.get(cho["id"], "")))
		if not o.is_empty():
			lines.append("[color=#8fd3ff]•[/color] %s" % Lang.t(o["name"]))
	var t := ""
	if not lines.is_empty():
		t += Lang.t("[b]Vos choix[/b]
") + "
".join(lines) + "

"
	t += Lang.f("[color=#b8b8c4]Chapitres réussis : %d · expéditions de campagne : %d · chapitres manqués : %d · renommée de la guilde : %d[/color]", [
		Campaign.done(g), int(Campaign.progress(g).get("attempts", 0)), int(Campaign.progress(g).get("fails", 0)), g.renown])
	return t


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back_requested.emit()
