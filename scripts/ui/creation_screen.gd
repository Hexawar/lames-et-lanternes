extends Control
## Recrutement d'un héros pour la guilde (race, classe, caractéristiques).

signal recruited(uid: int)
signal back_requested


var dice := Dice.new()
var name_edit: LineEdit
var race_opt: OptionButton
var class_opt: OptionButton
var race_desc: Label
var class_desc: Label
var roll_label: Label
var stats_label: RichTextLabel
var party_list: ItemList
var add_btn: Button

var race_keys: Array = []
var class_keys: Array = []
var scores: Array = GameData.STANDARD_ARRAY.duplicate()
var party: Array = []
var auto_name := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 40)
	margin.add_child(root)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(460, 0)
	right.add_theme_constant_override("separation", 10)
	root.add_child(right)

	_title(left, Lang.t("Recruter un héros"))
	var row := _row(left, Lang.t("Nom"))
	name_edit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.max_length = 20
	name_edit.text_changed.connect(func(_t): auto_name = false; _refresh())
	row.add_child(name_edit)
	var rnd := Button.new()
	rnd.text = "Nom aléatoire"
	rnd.pressed.connect(_random_name)
	row.add_child(rnd)

	row = _row(left, Lang.t("Race"))
	race_opt = OptionButton.new()
	race_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in GameData.RACES:
		race_keys.append(k)
		race_opt.add_item(Lang.t(GameData.RACES[k]["name"]))
	race_opt.item_selected.connect(_on_race_selected)
	row.add_child(race_opt)
	race_desc = _desc(left)

	row = _row(left, Lang.t("Classe"))
	class_opt = OptionButton.new()
	class_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in GameData.CLASSES:
		class_keys.append(k)
		class_opt.add_item(Lang.t(GameData.CLASSES[k]["name"]))
	class_opt.item_selected.connect(func(_i): _refresh())
	row.add_child(class_opt)
	class_desc = _desc(left)

	left.add_child(HSeparator.new())
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	left.add_child(row)
	var b1 := Button.new()
	b1.text = "Lancer les dés (4d6, garder les 3 meilleurs)"
	b1.pressed.connect(_roll_scores)
	row.add_child(b1)
	var b2 := Button.new()
	b2.text = "Tableau standard (15, 14, 13, 12, 10, 8)"
	b2.pressed.connect(_standard_scores)
	row.add_child(b2)
	roll_label = _desc(left)
	roll_label.text = "Les valeurs sont réparties automatiquement selon les priorités de la classe."
	stats_label = RichTextLabel.new()
	stats_label.bbcode_enabled = true
	stats_label.fit_content = true
	stats_label.scroll_active = false
	stats_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(stats_label)
	add_btn = Button.new()
	add_btn.text = "Recruter ce héros"
	add_btn.custom_minimum_size = Vector2(0, 42)
	add_btn.pressed.connect(_add_hero)
	left.add_child(add_btn)

	_title(right, Lang.t("Héros de la guilde"))
	var info := _desc(right)
	info.text = "Chaque héros recruté rejoint la guilde avec l'équipement de base de sa classe. Il garde ensuite ses niveaux et son équipement d'une expédition à l'autre."
	party_list = ItemList.new()
	party_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_list.fixed_icon_size = Vector2i(40, 40)
	right.add_child(party_list)
	var back := Button.new()
	back.text = "Terminé"
	back.custom_minimum_size = Vector2(0, 46)
	back.pressed.connect(func(): back_requested.emit())
	right.add_child(back)

	_refresh_list()
	_random_name()
	_refresh()


func _title(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color("#ffd75e"))
	parent.add_child(l)


func _row(parent: Control, label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(80, 0)
	row.add_child(l)
	return row


func _desc(parent: Control) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	l.add_theme_font_size_override("font_size", 14)
	parent.add_child(l)
	return l


func _on_race_selected(_i: int) -> void:
	if auto_name:
		_random_name()
	_refresh()


func _race() -> String:
	return race_keys[race_opt.selected]


func _cls() -> String:
	return class_keys[class_opt.selected]


func _random_name() -> void:
	var names: Array = GameData.NAMES[_race()]
	var used := party.map(func(h): return h.name)
	var choices := names.filter(func(n): return not used.has(n))
	if choices.is_empty():
		choices = names
	name_edit.text = choices[dice.rng.randi_range(0, choices.size() - 1)]
	auto_name = true
	_refresh()


func _roll_scores() -> void:
	scores.clear()
	var parts: Array = []
	for i in 6:
		var r := dice.roll_ability()
		scores.append(r["total"])
		parts.append(r["text"])
	roll_label.text = Lang.t("Jets (4d6) : ") + " · ".join(parts)
	_refresh()


func _standard_scores() -> void:
	scores = GameData.STANDARD_ARRAY.duplicate()
	roll_label.text = "Tableau standard : 15, 14, 13, 12, 10, 8."
	_refresh()


func _preview() -> Creature:
	var nm := name_edit.text.strip_edges()
	return Creature.make_hero(nm if nm != "" else "?", _race(), _cls(), GameData.assign_scores(_cls(), scores))


func _refresh() -> void:
	if stats_label == null or party_list == null:
		return
	race_desc.text = Lang.t(GameData.RACES[_race()]["desc"])
	var cd: Dictionary = GameData.CLASSES[_cls()]
	class_desc.text = Lang.t(cd["desc"])
	var h := _preview()
	var t := ""
	for ab in GameData.ABILITIES:
		t += "[b]%s[/b] %d (%s)    " % [Lang.t(GameData.ABILITY_SHORT[ab]), h.abilities[ab], GameData.signed(h.mod(ab))]
	t += Lang.f("\n\n[b]PV[/b] %d   ·   [b]CA[/b] %d (%s)   ·   [b]Vitesse[/b] %d cases   ·   [b]Vision[/b] %d cases", [
		h.max_hp, h.ac(), _gear_text(h), h.speed, GameState.BASE_VISION + h.vision])
	t += Lang.t("\n[b]Attaques[/b] : ") + h.attack_summary()
	if not h.spells().is_empty():
		t += Lang.f("\n[b]Sorts[/b] (réserve %d, DD %d) :", [h.slots_max, h.spell_dc()])
		for sp_id in h.spells():
			var sp: Dictionary = GameData.SPELLS[sp_id]
			t += "\n  • [b]%s[/b] — %s" % [Lang.t(sp["name"]), Lang.t(sp["desc"])]
	for f in GameData.features_for(_cls(), 1):
		t += "\n• " + str(f)
	t += Lang.t("\n[color=#9a9aa8]Progression jusqu'au niveau 20 : nouvelles capacités et nouveaux sorts en chemin.[/color]")
	stats_label.text = t
	var full := Session.guild.living().size() >= Guild.MAX_HEROES
	add_btn.disabled = full or name_edit.text.strip_edges() == ""
	add_btn.text = "Recruter ce héros" if not full else Lang.f("La guilde est complète (%d héros)", [Guild.MAX_HEROES])


func _add_hero() -> void:
	var h := _preview()
	Session.guild.recruit(h)
	Session.save_guild()
	recruited.emit(h.uid)
	_random_name()
	_refresh_list()
	_refresh()


func _refresh_list() -> void:
	party_list.clear()
	party = Session.guild.living()
	for h in party:
		party_list.add_item(Lang.f("%s — %s niv. %d", [h.name, h.class_label(), h.level]), UiAssets.hero_mini(h.cls))


func _gear_text(h: Creature) -> String:
	var a = h.equipment.get("armure")
	var t: String = GameData.item_name(a) if a != null else Lang.t("sans armure")
	if h.equipment.has("bouclier"):
		t += Lang.t(" et bouclier")
	return t
