extends Control
## Sac du groupe pendant une expédition : équiper le butin trouvé sur un héros, ou ranger
## un objet porté dans le sac. Hors combat uniquement. Toutes les modifications passent par
## Session.submit() (actions "equip" / "unequip"), comme le reste du jeu.
## Les parchemins du groupe sont listés après le butin : ils ne s'équipent pas, ils se lisent
## en combat (menu Objets magiques) par un héros de la bonne classe.

signal closed

var hero_list: ItemList
var sheet: RichTextLabel
var slots_box: VBoxContainer
var bag_list: ItemList
var bag_info: RichTextLabel
var equip_btn: Button
var header: Label
var selected_id := -1
var _hero_ids: Array = []
## Parchemins listés dans le sac, après le butin (index du sac - taille du butin).
var _scroll_ids: Array = []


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
	panel.custom_minimum_size = Vector2(1380, 760)
	var sb := UiAssets.panel_box()
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	v.add_child(top)
	top.add_child(UiAssets.title(Lang.t("Sac du groupe"), 28))
	header = Label.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	header.mouse_filter = Control.MOUSE_FILTER_PASS   # bulle d'aide : détail des parchemins
	top.add_child(header)
	var close := Button.new()
	close.text = "Fermer [I / Échap]"
	close.pressed.connect(_close)
	top.add_child(close)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	v.add_child(cols)

	# héros
	var c1 := _column(cols, 270)
	c1.add_child(UiAssets.title(Lang.t("Héros"), 20))
	hero_list = ItemList.new()
	hero_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_list.fixed_icon_size = Vector2i(44, 44)
	hero_list.item_selected.connect(func(i): selected_id = _hero_ids[i]; refresh())
	c1.add_child(hero_list)

	# équipement du héros choisi
	var c2 := _column(cols, 0)
	sheet = RichTextLabel.new()
	sheet.bbcode_enabled = true
	sheet.fit_content = true
	sheet.scroll_active = false
	c2.add_child(sheet)
	slots_box = VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 6)
	c2.add_child(slots_box)

	# sac
	var c3 := _column(cols, 470)
	c3.add_child(UiAssets.title(Lang.t("Butin de l'expédition"), 20))
	bag_list = ItemList.new()
	bag_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_list.fixed_icon_size = Vector2i(40, 40)
	bag_list.item_selected.connect(func(_i): _refresh_buttons())
	c3.add_child(bag_list)
	bag_info = RichTextLabel.new()
	bag_info.bbcode_enabled = true
	bag_info.fit_content = true
	bag_info.scroll_active = false
	bag_info.custom_minimum_size = Vector2(0, 48)
	c3.add_child(bag_info)
	equip_btn = Button.new()
	equip_btn.custom_minimum_size = Vector2(0, 40)
	equip_btn.pressed.connect(_on_equip)
	c3.add_child(equip_btn)

	var lead := Session.state.leader()
	selected_id = lead.id if lead != null else -1
	Session.state_changed.connect(refresh)
	refresh()


func _column(parent: Control, width: int) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.14, 0.14, 0.18)))
	if width > 0:
		p.custom_minimum_size = Vector2(width, 0)
	else:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode == KEY_I):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


func _in_combat() -> bool:
	return Session.state.mode == GameState.COMBAT


func _hero() -> Creature:
	return Session.state.get_creature(selected_id)


func refresh() -> void:
	var s: GameState = Session.state
	header.text = Lang.f("Or trouvé : %d po   ·   Potions : %d   ·   Parchemins : %d   ·   Le butin rejoint le coffre de la guilde en cas de victoire.", [s.gold, s.potions, Guild.scrolls_count(s.scrolls)])
	header.tooltip_text = Lang.f("Parchemins du groupe : %s.", [Guild.scrolls_text(s.scrolls)])
	hero_list.clear()
	_hero_ids.clear()
	for h in s.living_heroes():
		var idx := hero_list.add_item("%s — %s" % [h.name, Lang.t(GameData.CLASSES[h.cls]["name"])], UiAssets.hero_mini(h.cls))
		_hero_ids.append(h.id)
		if h.id == selected_id:
			hero_list.select(idx)
	_refresh_hero()
	bag_list.clear()
	var h := _hero()
	for it in s.loot:
		var idx := bag_list.add_item("%s — %s" % [GameData.item_name(it), GameData.item_stats(it)], UiAssets.item_icon(it["id"]))
		bag_list.set_item_tooltip(idx, GameData.item_tooltip(it))
		if h != null and h.cannot_equip_reason(it) != "":
			bag_list.set_item_custom_fg_color(idx, Color(0.55, 0.55, 0.6))
		elif GameData.is_unique(it):
			bag_list.set_item_custom_fg_color(idx, Color(GameData.UNIQUE_COLOR))
	_scroll_ids.clear()
	for sid in GameData.scroll_ids():
		var n := int(s.scrolls.get(sid, 0))
		if n <= 0:
			continue
		_scroll_ids.append(sid)
		var idx := bag_list.add_item(Lang.f("%s × %d — parchemin (%s)", [Lang.t(GameData.ITEMS[sid]["name"]), n, ", ".join(GameData.scroll_classes(sid))]), UiAssets.item_icon(sid))
		if _scroll_readers(sid).is_empty():
			bag_list.set_item_custom_fg_color(idx, Color(0.55, 0.55, 0.6))
	_refresh_buttons()


## Héros du groupe capables de lire ce parchemin.
func _scroll_readers(sid: String) -> Array:
	return Session.state.living_heroes().filter(func(x): return GameData.can_use(x.cls, sid))


func _refresh_hero() -> void:
	for ch in slots_box.get_children():
		ch.queue_free()
	var h := _hero()
	if h == null:
		sheet.text = ""
		return
	sheet.text = Lang.f("[font_size=22][b][color=%s]%s[/color][/b][/font_size] — %s niv. %d\n[b]CA[/b] %d   [b]PV[/b] %d/%d\n[b]Attaques[/b] : %s", [
		h.color, h.name, h.class_label(), h.level, h.ac(), maxi(0, h.hp), h.max_hp, h.attack_summary()])
	for slot in GameData.EQUIP_SLOTS:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.18, 0.18, 0.23)))
		slots_box.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var it = h.equipment.get(slot)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(44, 44)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiAssets.item_icon(it["id"]) if it != null else null
		hb.add_child(icon)
		var lab := RichTextLabel.new()
		lab.bbcode_enabled = true
		lab.fit_content = true
		lab.scroll_active = false
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it != null:
			lab.text = "[color=#9a9aa8]%s[/color]  [b]%s[/b] — %s" % [Lang.t(GameData.SLOT_NAMES[slot]), GameData.item_name(it), GameData.item_stats(it)]
			if GameData.is_unique(it):
				lab.text = lab.text.replace("[b]%s[/b]" % GameData.item_name(it), "[b][color=%s]%s[/color][/b]" % [GameData.UNIQUE_COLOR, GameData.item_name(it)])
			lab.tooltip_text = GameData.item_tooltip(it)
			icon.tooltip_text = lab.tooltip_text
		else:
			lab.text = Lang.f("[color=#9a9aa8]%s[/color]  [color=#6a6a78]— vide —[/color]", [Lang.t(GameData.SLOT_NAMES[slot])])
		hb.add_child(lab)
		var rm := Button.new()
		rm.text = "Ranger au sac"
		rm.disabled = it == null or _in_combat()
		rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rm.pressed.connect(func(): Session.submit({"type": "unequip", "actor": h.id, "slot": slot}))
		hb.add_child(rm)


func _refresh_buttons() -> void:
	var h := _hero()
	var sel := bag_list.get_selected_items()
	equip_btn.text = Lang.f("Équiper sur %s", [h.name]) if h != null else Lang.t("Équiper")
	equip_btn.disabled = sel.is_empty() or h == null or _in_combat()
	var n_loot: int = Session.state.loot.size()
	if not sel.is_empty() and sel[0] >= n_loot:
		# Parchemin : il ne s'équipe pas.
		equip_btn.disabled = true
		var sid: String = _scroll_ids[sel[0] - n_loot]
		var readers: Array = _scroll_readers(sid).map(func(x): return x.name)
		var who := Lang.f("Lisible par : %s.", [", ".join(GameData.scroll_classes(sid))])
		if readers.is_empty():
			bag_info.text = Lang.f("[color=#9a9aa8]%s Personne dans le groupe ne peut le lire : il rejoindra le coffre de la guilde en cas de victoire.[/color]", [who])
		else:
			bag_info.text = Lang.f("[color=#8ef08e]%s En combat, %s peut le lire (menu Objets magiques).[/color]", [who, Lang.t(" ou ").join(readers)])
	elif _in_combat():
		bag_info.text = "[color=#ff9a50]On ne change pas d'équipement en plein combat.[/color]"
	elif Session.state.loot.is_empty() and _scroll_ids.is_empty():
		bag_info.text = "[color=#9a9aa8]Le sac est vide. Les objets trouvés dans les coffres arrivent ici.[/color]"
	elif sel.is_empty():
		bag_info.text = "[color=#9a9aa8]Choisissez un objet. En gris : inutilisable par ce héros (parchemin : par tout le groupe).[/color]"
	elif h != null:
		var err := h.cannot_equip_reason(Session.state.loot[sel[0]])
		bag_info.text = (Lang.f("[color=#8ef08e]%s peut l'utiliser.[/color]", [h.name])) if err == "" else "[color=#ff8080]%s[/color]" % err
		equip_btn.disabled = equip_btn.disabled or err != ""


func _on_equip() -> void:
	var sel := bag_list.get_selected_items()
	var h := _hero()
	if sel.is_empty() or h == null or sel[0] >= Session.state.loot.size():
		return
	Session.submit({"type": "equip", "actor": h.id, "index": sel[0]})
