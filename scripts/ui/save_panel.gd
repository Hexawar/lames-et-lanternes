extends Control
## Fenêtre de sauvegarde / chargement (emplacements 1 à 5 + sauvegarde automatique).
## mode = "save" : enregistre la partie en cours ; mode = "load" : émet load_requested(slot).

signal load_requested(slot: String)
signal saved(slot: String)
signal closed

var mode := "load"
var _list: VBoxContainer
var _info: Label
var _confirm: ConfirmationDialog
var _pending: Callable


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var title := Label.new()
	title.text = "Sauvegarder la partie" if mode == "save" else Lang.t("Charger une partie")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	v.add_child(title)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	_info.text = "Choisissez un emplacement." if mode == "save" else Lang.t("Choisissez la partie à reprendre. La sauvegarde automatique est faite à chaque nouvel étage et en revenant au menu.")
	v.add_child(_info)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	var close := Button.new()
	close.text = "Fermer [Échap]"
	close.custom_minimum_size = Vector2(0, 40)
	close.pressed.connect(_close)
	v.add_child(close)
	_confirm = ConfirmationDialog.new()
	_confirm.ok_button_text = Lang.t("Oui")
	_confirm.cancel_button_text = Lang.t("Annuler")
	_confirm.confirmed.connect(func(): _pending.call())
	add_child(_confirm)
	_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


static func format_meta(meta: Dictionary) -> String:
	if meta.is_empty():
		return Lang.t("— vide —")
	var date: String = meta.get("date", "")
	if date.length() >= 16:
		# "AAAA-MM-JJ HH:MM:SS" -> "JJ/MM/AAAA HH:MM"
		date = "%s/%s/%s %s" % [date.substr(8, 2), date.substr(5, 2), date.substr(0, 4), date.substr(11, 5)]
	var party: Array = meta.get("party", [])
	var diff: String = Lang.t(GameData.DIFFICULTIES.get(meta.get("difficulty", "normal"), GameData.DIFFICULTIES["normal"])["name"])
	var theme: String = Lang.t(GameData.THEMES.get(meta.get("theme", "donjon"), GameData.THEMES["donjon"])["name"])
	return Lang.f("%s\n%s, étage %d/%d · %s · niveau %d · %d po · %s", [
		", ".join(party), theme, int(meta.get("floor", 1)), int(meta.get("floors", GameData.FLOORS)), diff, int(meta.get("level", 1)), int(meta.get("gold", 0)), date])


func _rebuild() -> void:
	for ch in _list.get_children():
		ch.queue_free()
	for entry in Session.list_saves():
		var slot: String = entry["slot"]
		var meta: Dictionary = entry["meta"]
		if mode == "save" and slot == "auto":
			continue
		var row := PanelContainer.new()
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.16, 0.16, 0.2)
		rsb.set_corner_radius_all(4)
		rsb.set_content_margin_all(10)
		row.add_theme_stylebox_override("panel", rsb)
		_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var txt := RichTextLabel.new()
		txt.bbcode_enabled = true
		txt.fit_content = true
		txt.scroll_active = false
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Expédition terminée depuis : on ne peut plus la reprendre (elle serait réglée deux fois).
		var finished := not meta.is_empty() and Session.is_finished(slot)
		var col := "#9a9aa8" if meta.is_empty() or finished else "#e8e8ee"
		txt.text = "[b]%s[/b]\n[color=%s]%s[/color]" % [Lang.t(entry["label"]), col, format_meta(meta)]
		if finished:
			txt.text += "\n[color=#c9a94a]%s[/color]" % Lang.t("Expédition terminée : les héros sont rentrés à la guilde.")
		h.add_child(txt)
		var act := Button.new()
		act.custom_minimum_size = Vector2(150, 0)
		if mode == "save":
			act.text = "Sauvegarder ici" if meta.is_empty() else Lang.t("Écraser")
			act.pressed.connect(_on_save.bind(slot, not meta.is_empty()))
		else:
			act.text = "Charger"
			act.disabled = meta.is_empty() or finished
			if finished:
				act.tooltip_text = Lang.t("Cette expédition est terminée : elle ne peut plus être reprise. Vous pouvez supprimer la sauvegarde.")
			act.pressed.connect(func(): load_requested.emit(slot))
		h.add_child(act)
		var del := Button.new()
		del.text = "Supprimer"
		del.disabled = meta.is_empty()
		del.pressed.connect(_on_delete.bind(slot, entry["label"]))
		h.add_child(del)


func _ask(text: String, action: Callable) -> void:
	_pending = action
	_confirm.dialog_text = text
	_confirm.popup_centered()


func _on_save(slot: String, occupied: bool) -> void:
	if occupied:
		_ask(Lang.f("Remplacer la sauvegarde de l'emplacement %s ?", [slot]), _do_save.bind(slot))
	else:
		_do_save(slot)


func _do_save(slot: String) -> void:
	if Session.save_game(slot):
		saved.emit(slot)
		_close()
	else:
		_info.text = "Échec de l'écriture de la sauvegarde."


func _on_delete(slot: String, label: String) -> void:
	_ask(Lang.f("Supprimer définitivement « %s » ?", [label]), _do_delete.bind(slot))


func _do_delete(slot: String) -> void:
	Session.delete_save(slot)
	_rebuild()
