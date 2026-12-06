extends GridContainer
## Réglages du son : volumes de la musique et des bruitages, coupure générale.
## Utilisé dans l'écran Réglages du menu principal et dans le menu pause.


func _ready() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 14)
	add_theme_constant_override("v_separation", 12)
	_slider(Lang.t("Musique"), Sons.music_volume, Sons.set_music_volume, "", Lang.t("Volume de la musique d'ambiance (menu, exploration, combat)."))
	_slider(Lang.t("Bruitages"), Sons.sfx_volume, Sons.set_sfx_volume, "touche", Lang.t("Volume des bruitages (coups, sorts, coffres…). Un bruitage est joué en relâchant le curseur pour juger du niveau."))
	add_child(Control.new())
	var mute := CheckBox.new()
	mute.text = "Couper le son  [M en partie]"
	mute.button_pressed = Sons.muted
	mute.tooltip_text = "Coupe toute la musique et tous les bruitages, sans perdre les volumes réglés."
	mute.toggled.connect(Sons.set_muted)
	add_child(mute)
	add_child(Control.new())


func _slider(label: String, value: float, setter: Callable, sample: String, tip: String) -> void:
	var l := Label.new()
	l.text = label
	add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size = Vector2(220, 0)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.tooltip_text = tip
	add_child(sl)
	var pct := Label.new()
	pct.custom_minimum_size = Vector2(48, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = "%d %%" % roundi(value * 100)
	add_child(pct)
	sl.value_changed.connect(func(v: float):
		setter.call(v)
		pct.text = "%d %%" % roundi(v * 100))
	if sample != "":
		sl.drag_ended.connect(func(_changed: bool): Sons.play(sample))
