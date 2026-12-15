extends SceneTree
## Test de fumée de l'interface : guilde (recrutement, équipement, marchand), choix du groupe,
## expédition, pause, sauvegarde/chargement, retour victorieux et défaite.
##   Godot --headless --path . -s tests/ui_smoke.gd
## Utilise une guilde et un dossier de sauvegarde dédiés : les données du joueur ne sont pas touchées.

var fails := 0


func _initialize() -> void:
	_run()


func check(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  ÉCHEC ") + msg)
	if not cond:
		fails += 1


func _find_buttons(node: Node, prefix: String) -> Array:
	var out: Array = []
	for ch in node.get_children():
		if ch is Button and ch.text.begins_with(prefix) and not ch.is_queued_for_deletion():
			out.append(ch)
		out.append_array(_find_buttons(ch, prefix))
	return out


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	# --- mise à jour automatique : comparaison de versions et choix du fichier (sans réseau)
	var Upd = load("res://scripts/ui/updater.gd")
	check(Upd.is_newer("2026.12.04.0", "2026.12.03.1") and Upd.is_newer("2026.12.03.10", "2026.12.03.9"), "version plus récente détectée")
	check(not Upd.is_newer("2026.12.03.1", "2026.12.03.1") and not Upd.is_newer("2026.11.30.5", "2026.12.03.0"), "version identique ou plus ancienne ignorée")
	check(Upd.is_newer("v2027.01.01.0", "2026.12.31.9"), "préfixe v toléré")
	var rel := {"assets": [{"name": "notes.txt"}, {"name": "LamesEtLanternes-2026.12.04.0-windows.zip", "size": 5}]}
	check(Upd.pick_asset(rel).get("size", 0) == 5 and Upd.pick_asset({}).is_empty(), "zip Windows choisi dans la release")
	check(not Upd.can_self_update(), "pas de mise à jour hors jeu exporté (l'exécutable est Godot)")

	# --- nouveautés : notes des versions, versions sautées, version déjà vue (fichier de test)
	var News = load("res://scripts/ui/news.gd")
	News.seen_path = "user://test_nouveautes.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(News.seen_path))
	var secs := [{"version": "2026.12.03.2", "texte": "- C"}, {"version": "2026.12.05.0", "texte": "- **A**"}, {"version": "2026.12.04.0", "texte": "- B"}]
	var between: Array = News.sections_between(secs, "2026.12.03.2", "2026.12.05.0")
	check(between.size() == 2, "nouveautés des versions sautées (2 sur 3)")
	var bb: String = News.to_bbcode("- **Rage** [E] `x`")
	check(bb.contains("[b]Rage[/b]") and bb.contains("[ul") and bb.ends_with("[/ul]") and bb.contains("[lb]E]") and not bb.contains("`"), "notes converties pour l'affichage")
	var real: Array = News.load_sections()
	var cur: String = Upd.current_version()
	check(real.size() >= 3 and real[0]["version"] == cur and not (real[0]["texte"] as String).is_empty(), "notes de la version %s intégrées au jeu" % cur)
	check(Upd.is_newer(real[0]["version"], real[1]["version"]), "notes triées de la plus récente à la plus ancienne")
	check(News.sections_at_startup(false).is_empty() and News.last_seen() == cur, "nouveau joueur : rien à présenter, version retenue")
	check(News.sections_at_startup(true).is_empty(), "version déjà vue : rien à présenter")
	News.mark_seen("2026.12.03.0")
	check(News.sections_at_startup(true).size() == real.filter(func(s): return Upd.is_newer(s["version"], "2026.12.03.0") and not Upd.is_newer(s["version"], cur)).size() and News.last_seen() == cur, "toutes les versions parues depuis la dernière vue")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(News.seen_path))
	var since_031 := real.filter(func(s): return Upd.is_newer(s["version"], "2026.12.03.1") and not Upd.is_newer(s["version"], cur)).size()
	check(since_031 >= 1 and News.sections_at_startup(true, "2026.12.03.1").size() == since_031, "joueur sans fichier venant d'une mise à jour : versions depuis --depuis")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(News.seen_path))
	# Tutoriel : fichier dédié, désactivé pour le parcours principal (testé à la fin).
	# Textes vérifiés en français, quelle que soit la langue du système (fichier de langue de test).
	Lang.path = "user://test_langue.cfg"
	Lang.set_language("fr")
	# Nouveautés en anglais : une section anglaise par version, repli sur le français sinon.
	var real_en: Array = News.load_sections(News.NOTES_PATH_EN)
	check(real_en.map(func(s): return s["version"]) == real.map(func(s): return s["version"]) and real_en.all(func(s): return not (s["texte"] as String).is_empty()), "notes en anglais pour chaque version (data/versions.en.md)")
	check(News.load_notes()[0]["texte"] == real[0]["texte"], "Nouveautés en français dans le jeu en français")
	Lang.set_language("en", false)
	var notes_en: Array = News.load_notes()
	var notes_repli: Array = News.load_notes(News.NOTES_PATH, "res://data/absent.md")
	Lang.set_language("fr", false)
	check(notes_en[0]["texte"] == real_en[0]["texte"] and notes_en[0]["texte"] != real[0]["texte"] and notes_en.size() == real.size(), "Nouveautés en anglais dans le jeu en anglais")
	check(notes_repli[0]["texte"] == real[0]["texte"], "Nouveautés sans traduction anglaise : notes françaises")
	var Tut = load("res://scripts/ui/tutorial.gd")
	Tut.path = "user://test_tutoriel.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tut.path))
	Tut.set_mode("non")
	var session = root.get_node("Session")
	var enligne = root.get_node("EnLigne")
	enligne.settings_path = "user://test_en_ligne.cfg"
	enligne.url = ""   # pas de relais pendant le test (les écrans en ligne sont vérifiés à part)
	session.save_dir = "user://sauvegardes_test/"
	session.guild_path = "user://guilde_test.txt"
	for slot in session.SLOTS:
		session.delete_save(slot)
	if FileAccess.file_exists(session.guild_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session.guild_path))
	session.load_guild()
	check(session.guild.heroes.is_empty() and session.guild.gold == Guild.START_GOLD, "guilde neuve")

	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)

	# --- écran Réglages (fichier de réglages dédié : ceux du joueur ne sont pas touchés)
	var sons = root.get_node("Sons")
	var real_settings: String = sons.settings_path
	var vol_before: float = sons.music_volume
	sons.settings_path = "user://reglages_test.cfg"
	main.show_settings()
	await _frames(2)
	var sliders: Array = main._screen.find_children("*", "HSlider", true, false)
	check(sliders.size() == 2, "écran Réglages : 2 curseurs de volume")
	sliders[0].value = 0.25
	check(is_equal_approx(sons.music_volume, 0.25), "le curseur règle le volume de la musique")
	sons.music_volume = vol_before
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sons.settings_path))
	sons.settings_path = real_settings
	main._screen.back_requested.emit()
	await _frames(2)
	check(main._screen.get_script().resource_path.ends_with("menu_screen.gd"), "retour au menu principal")
	var ver_label = main._screen.find_child("Version", true, false)
	check(ver_label != null and ver_label.text.contains(str(ProjectSettings.get_setting("application/config/version"))), "numéro de version affiché sur l'écran d'accueil")
	var news_btn: Button = null
	for b in main._screen.find_children("*", "Button", true, false):
		if b.text == "Nouveautés":
			news_btn = b
	check(news_btn != null, "bouton Nouveautés sur l'écran d'accueil")
	var menu = main._screen
	check(menu.buttons.has("campaigns") and menu.buttons.has("expedition") and menu.buttons.has("guild") and menu.buttons.has("load") and menu.buttons.has("settings") and menu.buttons.has("quit"), "menu : campagnes, expédition libre, guilde, charger, réglages, quitter")
	check(menu.buttons.has("continue") and menu.buttons["continue"].disabled == (session.latest_slot(true) == ""), "menu : « Continuer » grisé sans expédition en cours")
	var menu_texts: Array = menu.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(not menu_texts.any(func(t): return t.contains("po ·") or t.contains("héros ·")), "menu : plus de résumé de la guilde (héros, po, potions)")
	check(menu.buttons.has("multiplayer") and menu.buttons["multiplayer"].text == "Multijoueur", "menu : bouton Multijoueur")
	news_btn.pressed.emit()
	await _frames(2)
	var news_win = main.get_children().filter(func(c): return c.get_script() == load("res://scripts/ui/news.gd"))
	check(news_win.size() == 1 and news_win[0]._text.text.contains("Version "), "fenêtre Nouveautés ouverte avec les notes")
	news_win[0]._close()
	await _frames(2)

	# --- recrutement de deux héros
	main.show_creation("guild")
	await _frames(2)
	var cs = main._screen
	cs.class_opt.select(0)   # guerrier
	cs._refresh()
	cs._add_hero()
	cs.class_opt.select(2)   # magicien
	cs._refresh()
	cs._add_hero()
	check(session.guild.heroes.size() == 2, "2 héros recrutés dans la guilde")
	var fighter: Creature = session.guild.heroes[0]
	check(fighter.equipment.has("arme") and fighter.equipment["armure"]["id"] == "cotte_mailles", "équipement de base du guerrier")
	check(fighter.ac() == 18, "CA du guerrier équipé = 18")
	cs.back_requested.emit()
	await _frames(2)

	# --- écran de la guilde : retirer / équiper / acheter / vendre
	var gs = main._screen
	check(gs.get_script().resource_path.ends_with("guild_screen.gd"), "retour à l'écran de la guilde")
	gs.selected_uid = fighter.uid
	gs._on_unequip("bouclier")
	check(fighter.ac() == 16 and session.guild.stash.size() == 1, "bouclier retiré vers le coffre (CA 16)")
	check(gs.stash_list.get_item_tooltip(0).contains("CA +2 : classe d'armure"), "bulle du bouclier dans le coffre : CA expliquée")
	gs.stash_list.select(0)
	gs._on_equip()
	check(fighter.ac() == 18 and session.guild.stash.is_empty(), "bouclier rééquipé")
	await _frames(1)
	var slot_tips: Array = gs.slots_box.find_children("*", "RichTextLabel", true, false).map(func(l): return l.tooltip_text)
	check(slot_tips.any(func(t): return t.contains("CA (classe d'armure) : ")), "bulle de l'armure portée : CA expliquée")
	var cape_tip := GameData.item_tooltip(GameData.new_item("cape_protection"))
	check(cape_tip.contains("CA +1 : classe d'armure") and cape_tip.contains("JS +1 : bonus à tous les jets de sauvegarde"), "bulle de la cape de protection : CA et JS expliqués")
	check(GameData.item_tooltip(GameData.new_item("baguette_toile")).contains("DD (degré de difficulté)"), "bulle d'une baguette : DD expliqué")
	# Objet unique dans le coffre : nom doré, bulle « objet unique »
	session.guild.stash.append(GameData.new_item("langue_de_feu"))
	gs._refresh_stash()
	var ui_idx: int = gs.stash_list.item_count - 1
	check(gs.stash_list.get_item_custom_fg_color(ui_idx) == Color(GameData.UNIQUE_COLOR) and gs.stash_list.get_item_tooltip(ui_idx).contains("(objet unique)"),
		"objet unique dans le coffre : nom doré et bulle")
	session.guild.stash.pop_back()
	gs._refresh_stash()
	session.guild.gold = 1000
	var shop_idx: int = gs._shop_ids.find("epee_deux_mains")
	gs.shop_list.select(shop_idx)
	gs._on_buy()
	check(session.guild.gold == 950 and session.guild.stash.size() == 1, "achat d'une épée à deux mains (50 po)")
	gs.stash_list.select(0)
	gs._on_equip()
	check(fighter.equipment["arme"]["id"] == "epee_deux_mains" and not fighter.equipment.has("bouclier"), "arme à deux mains : le bouclier retourne au coffre")
	var wizard: Creature = session.guild.heroes[1]
	gs.selected_uid = wizard.uid
	gs.refresh()
	var idx := -1
	for i in session.guild.stash.size():
		if session.guild.stash[i]["id"] == "bouclier":
			idx = i
	gs.stash_list.select(idx)
	gs._on_equip()
	check(not wizard.equipment.has("bouclier"), "le magicien ne peut pas porter de bouclier")
	var gold_before: int = session.guild.gold
	gs.stash_list.select(0)
	gs._on_sell()
	check(session.guild.gold > gold_before, "vente d'un objet au marchand")
	gs.shop_list.select(0)
	gs._on_buy()
	check(session.guild.potions == Guild.START_POTIONS + 1, "achat d'une potion")
	# parchemins : listés dans le coffre après l'équipement, ne s'équipent pas, se revendent
	gs.shop_list.select(gs._shop_ids.find("parchemin_soins"))
	gs._on_buy()
	gs.shop_list.select(gs._shop_ids.find("parchemin_soins"))
	gs._on_buy()
	var sc_idx: int = session.guild.stash.size()
	check(gs.stash_list.item_count == sc_idx + 1 and gs.stash_list.get_item_text(sc_idx).begins_with("Parchemin de soins × 2"),
		"les parchemins de la guilde sont listés dans le coffre (%d lignes)" % gs.stash_list.item_count)
	gs.stash_list.select(sc_idx)
	gs._refresh_buttons()
	check(gs.equip_btn.disabled and "Lisible par" in gs.stash_info.text, "un parchemin ne s'équipe pas, le coffre dit qui sait le lire")
	var gold_sc: int = session.guild.gold
	gs._on_sell()
	check(int(session.guild.scrolls.get("parchemin_soins", 0)) == 1 and session.guild.gold == gold_sc + 30, "vente d'un parchemin (moitié prix)")
	gs.stash_list.select(sc_idx)
	gs._on_sell()
	check(not session.guild.scrolls.has("parchemin_soins") and gs.stash_list.item_count == sc_idx, "plus de ligne quand le dernier parchemin est vendu")
	# bâtiments : construire, forger, ressusciter ; étude impossible entre héros de niveau 1
	var gold_keep: int = session.guild.gold
	session.guild.gold = 5000
	gs.refresh()
	check(not gs.forge_btn.visible and gs.bld_build["forge"].visible and not gs.bld_action["temple"].visible, "bâtiments à construire, pas de bouton de forge")
	gs._on_build("forge")
	check(session.guild.has_building("forge") and session.guild.gold == 4500 and gs.forge_btn.visible and not gs.bld_build["forge"].visible,
		"forge construite : bouton de forge sous le coffre")
	session.guild.stash.append(GameData.new_item("epee_longue"))
	gs.refresh()
	var forge_idx: int = session.guild.stash.size() - 1
	gs.stash_list.select(forge_idx)
	gs._refresh_buttons()
	check(not gs.forge_btn.disabled and "+1 (500 po)" in gs.forge_btn.text, "forge : bouton prêt (%s)" % gs.forge_btn.text)
	gs._on_forge()
	check(int(session.guild.stash[forge_idx]["bonus"]) == 1 and session.guild.gold == 4000 and gs.stash_list.get_item_text(forge_idx).begins_with("Épée longue +1"),
		"forge : épée longue +1 dans le coffre (%s)" % gs.stash_list.get_item_text(forge_idx))
	session.guild.stash.remove_at(forge_idx)
	gs._on_build("temple")
	wizard.dead = true
	gs.selected_uid = wizard.uid
	gs.refresh()
	check(gs.bld_action["temple"].visible and not gs.bld_action["temple"].disabled and "Ressusciter" in gs.bld_action["temple"].text, "temple : résurrection proposée pour un mort")
	gs._on_raise()
	check(not wizard.dead and session.guild.gold == 4000 - 750 - 200, "temple : magicien ressuscité (%d po)" % session.guild.gold)
	gs._on_build("bibliotheque")
	check("Succès débloqué : Bâtisseurs" in gs.message.text and session.guild.achievements.has("batisseurs"), "succès annoncé dans la guilde (%s)" % gs.message.text)
	check("Statistiques de la guilde" in gs.achievements_text.text and "★ [b]Bâtisseurs[/b]" in gs.achievements_text.text, "onglet Succès : statistiques et succès débloqué")
	check(gs.bld_action["bibliotheque"].disabled and "meilleur héros" in gs.bld_info["bibliotheque"].text, "bibliothèque : rien à apprendre entre héros de niveau 1")
	# Guilde d'avant les succès : bâtiments construits mais succès jamais débloqué.
	session.guild.achievements.erase("batisseurs")
	main.show_guild()
	await _frames(2)
	gs = main._screen
	check(session.guild.achievements.has("batisseurs") and "Succès débloqué : Bâtisseurs" in gs.message.text, "succès déjà atteint débloqué à l'ouverture de la guilde (%s)" % gs.message.text)
	main.show_guild()
	await _frames(2)
	gs = main._screen
	check(session.guild.achievements.count("batisseurs") == 1 and not "Succès débloqué" in gs.message.text, "pas de nouvelle annonce à la réouverture")
	session.guild.gold = gold_keep
	session.guild.buildings.clear()
	gs.refresh()
	gs.back_requested.emit()
	await _frames(2)

	# --- choix du groupe et départ
	main.show_party()
	await _frames(2)
	var ps = main._screen
	check(ps.selected().size() == 2, "groupe pré-sélectionné (2 héros)")
	# galerie : un clic ajoute ou retire, l'ordre des clics donne l'ordre de marche
	var g0: int = ps.selected()[0]
	var g1: int = ps.selected()[1]
	check(ps._badges[g0].text == "1" and ps._badges[g1].text == "2" and ps._count_label.text == "Groupe : 2 / 4", "galerie : numéros d'ordre et compte du groupe")
	ps._checks[g0].button_pressed = false
	check(ps.selected() == [g1] and ps._badges[g0].text == "" and ps._badges[g1].text == "1", "galerie : héros retiré, le suivant mène le groupe")
	ps._checks[g0].button_pressed = true
	check(ps.selected() == [g1, g0] and ps._badges[g0].text == "2", "galerie : héros rajouté en fin de groupe")
	ps.show_sheet(g1)
	check(ps.sheet_title.get_parsed_text().contains(session.guild.hero(g1).name) and ps.sheet_text.get_parsed_text().contains("Attaques") and ps.sheet_status.get_parsed_text().contains("N° 1"), "fiche du héros survolé : nom, attaques, place dans le groupe")
	await _frames(2)
	var sheet_h: float = ps.sheet_panel.size.y
	var screen_h: float = ps.get_child(0).get_child(0).size.y
	ps.show_sheet(g0)
	await _frames(2)
	check(sheet_h == ps.SHEET_HEIGHT and ps.sheet_panel.size.y == sheet_h and ps.get_child(0).get_child(0).size.y == screen_h, "fiche de hauteur fixe : l'écran ne bouge pas d'un héros à l'autre")
	ps._checks[g1].button_pressed = false
	ps._checks[g1].button_pressed = true
	check(ps.selected() == [g0, g1], "galerie : ordre de départ rétabli")
	ps._start()
	await _frames(15)
	check(main._screen.get_script().resource_path.ends_with("game_screen.gd"), "expédition lancée")
	check(session.guild.potions == 0 and session.state.potions == Guild.START_POTIONS + 1, "les potions partent avec le groupe")
	check(session.state.heroes()[0].uid == fighter.uid, "les héros de l'expédition sont liés à la guilde")

	# --- sac du groupe : équiper un objet trouvé
	var game0 = main._screen
	session.state.mode = GameState.EXPLORE
	session.state.loot.append({"id": "dague", "bonus": 2})
	game0._open_inventory()
	await _frames(3)
	var inv = game0._modal
	check(inv != null and inv.has_method("refresh"), "fenêtre du sac ouverte")
	inv.selected_id = session.state.heroes()[1].id   # le magicien
	inv.refresh()
	inv.bag_list.select(session.state.loot.size() - 1)
	inv._on_equip()
	await _frames(2)
	check(session.state.heroes()[1].equipment["arme"]["id"] == "dague", "le magicien équipe la Dague +2 depuis le sac")
	check(session.state.loot[session.state.loot.size() - 1]["id"] == "baton", "le bâton retourne dans le sac")
	# Parchemins trouvés : listés dans le sac (après le butin), même sans personne pour les lire
	session.state.scrolls = {"parchemin_boule_de_feu": 2}
	inv.selected_id = session.state.heroes()[0].id   # le guerrier
	inv.refresh()
	var n_loot: int = session.state.loot.size()
	check(inv.bag_list.item_count == n_loot + 1 and inv.bag_list.get_item_text(n_loot).contains("boule de feu") and inv.bag_list.get_item_text(n_loot).contains("2"), "parchemins listés dans le sac (%s)" % (inv.bag_list.get_item_text(n_loot) if inv.bag_list.item_count > n_loot else "absents"))
	if inv.bag_list.item_count > n_loot:
		inv.bag_list.select(n_loot)
		inv._refresh_buttons()
		check(inv.equip_btn.disabled and inv.bag_info.text.contains("magicien"), "parchemin : pas à équiper, on dit qui peut le lire (%s)" % inv.bag_info.text)
	session.state.scrolls = {}
	inv.refresh()
	inv._close()
	await _frames(2)
	check(game0._modal == null, "fenêtre du sac refermée")

	# --- survol d'une figurine : bulle posée sur la carte, près de la créature
	var hov: Creature = session.state.heroes()[0]
	game0._on_tile_hovered(hov.pos)
	await _frames(2)
	check(game0.map_view.creature_info_visible(), "bulle de survol affichée près de la figurine")
	check(not game0.target_label.text.contains("Survol"), "plus de ligne de survol dans le panneau latéral")
	game0._on_tile_hovered(Vector2i(-1, -1))
	await _frames(1)
	check(not game0.map_view.creature_info_visible(), "bulle masquée hors des figurines")

	# --- panneau latéral : menu des sorts, journal toujours visible
	var mage: Creature = session.state.heroes()[1]
	game0._open_spell_menu(mage, mage.spells())
	await _frames(2)
	check(game0._spell_menu.item_count == mage.spells().size() and game0._spell_menu.visible, "menu des sorts ouvert (%d sorts)" % game0._spell_menu.item_count)
	var menu_txt := ""
	for i in game0._spell_menu.item_count:
		menu_txt += game0._spell_menu.get_item_text(i) + "\n"
	check(menu_txt.contains("coût ") and not menu_txt.contains("emplacement"), "menu des sorts : coût des sorts, sans « emplacement »")
	game0._spell_menu.hide()
	check(game0.actions_scroll.custom_minimum_size.y <= game0.ACTIONS_MAX_H, "zone des actions limitée en hauteur")
	check(game0.log_box.size.y >= game0.LOG_MIN_H - 1, "journal visible (%d px)" % game0.log_box.size.y)
	# Panneau surchargé (combat, héros avec des états) : rien ne sort de la fenêtre.
	# (fenêtre à la taille du jeu : sans affichage, elle fait 1600 × 1600 par défaut)
	var old_size := root.size
	root.size = Vector2i(1600, 900)
	var lines: Array = []
	for i in 16:
		lines.append("Ligne de tour %d" % i)
	game0.turn_label.text = "\n".join(lines)
	await _frames(2)
	game0._fit_side()
	await _frames(3)
	var bottom: float = game0.side_box.get_global_rect().end.y
	check(bottom <= game0.size.y + 0.5, "panneau surchargé : rien ne dépasse de la fenêtre (bas à %d px sur %d)" % [bottom, game0.size.y])
	check(game0.log_box.get_global_rect().end.y <= game0.size.y and game0.log_box.size.y >= 59, "journal entier et visible (%d px)" % game0.log_box.size.y)
	game0._refresh()
	await _frames(3)
	check(game0.log_box.size.y >= game0.LOG_MIN_H - 1, "le journal retrouve sa place (%d px)" % game0.log_box.size.y)
	root.size = old_size
	await _frames(2)

	# --- souris : trajet au survol, menu du clic droit, visée d'un sort, carte qu'on fait glisser
	var ms: GameState = session.state
	ms.creatures = ms.creatures.filter(func(c): return c.is_hero)
	ms.mode = GameState.EXPLORE
	ms.traps.clear()
	var mlead := ms.leader()
	var mage2: Creature = ms.heroes()[1]
	var far := Vector2i(-1, -1)
	for p in ms._cells_near(mlead.pos, 60):
		var dd := GameData.dist(p, mlead.pos)
		if dd >= 3 and dd <= 5 and ms.creature_at(p) == null and not ms.chests.any(func(ch): return ch["pos"] == p) \
				and ms.event_at(p) == null and not ms.find_path(mlead.pos, p, true, true).is_empty():
			far = p
			break
	check(far.x >= 0, "case libre à quelques pas du chef")
	ms.dungeon.set_explored(far)
	game0._on_tile_hovered(far)
	var mv = game0.map_view
	check(mv.preview_path.size() >= 3 and mv.preview_path[-1] == far and mv.preview_limit == -1 and mv.preview_risky.is_empty(),
		"trajet affiché au survol (%d cases, sans limite hors combat)" % mv.preview_path.size())
	check(mv.mouse_default_cursor_shape == Control.CURSOR_MOVE, "curseur de déplacement sur une case accessible")
	var rcell := Vector2i(-1, -1)
	for dd in GameState.DIRS:
		var q: Vector2i = mlead.pos + dd
		if ms.dungeon.get_tile(q) == Dungeon.FLOOR and ms.creature_at(q) == null and q != far:
			rcell = q
			break
	var rat := ms._spawn("rat", rcell)
	ms.update_visibility()
	game0._on_tile_hovered(rcell)
	check(mv.mouse_default_cursor_shape == Control.CURSOR_CROSS and mv.preview_path.is_empty(), "curseur d'attaque sur un ennemi au contact")
	var labels: Array = game0.context_items(rcell).map(func(it): return it["label"])
	check(labels.has("Attaquer %s" % rat.name) and labels.has("Examiner"), "clic droit sur un ennemi : attaquer, examiner (%s)" % [labels])
	mlead.hp = 1
	labels = game0.context_items(mlead.pos).map(func(it): return it["label"])
	check(labels.any(func(l): return l.begins_with("Potion de soins pour %s" % mlead.name)) and labels.has("Choisir %s pour les soins" % mlead.name),
		"clic droit sur un allié blessé : potion, choisir pour les soins (%s)" % [labels])
	mlead.hp = mlead.max_hp
	ms.traps.append({"pos": far, "kind": "fosse", "dc": 12, "found": true, "spent": false, "searched": false})
	labels = game0.context_items(far).map(func(it): return it["label"])
	check(labels.has("Désamorcer le piège"), "clic droit sur un piège repéré : désamorcer (%s)" % [labels])
	ms.traps.clear()
	labels = game0.context_items(far).map(func(it): return it["label"])
	check(labels.has("Aller ici") and labels.has("Examiner"), "clic droit sur le sol : aller ici, examiner")
	# Visée : zone autour du lanceur (Mains brûlantes), annulée au clic droit ; zone sur l'ennemi survolé
	check(game0.aim_side(GameData.SPELLS["boule_de_feu"]) == "enemy" and game0.aim_side(GameData.SPELLS["soins"]) == "ally"
		and game0.aim_side(GameData.SPELLS["mains_brulantes"]) == "self" and game0.aim_side(GameData.SPELLS["retour_a_la_vie"]) == "none", "camp visé selon le sort")
	check(game0.aim_side(GameData.SPELLS["epargner_les_mourants"]) == "ally" and game0.aim_side(GameData.SPELLS["assistance"]) == "ally"
		and game0.aim_side(GameData.SPELLS["poigne_electrique"]) == "enemy", "tours de magie : Épargner les mourants et Assistance visent un allié")
	var assist: Dictionary = GameData.SPELLS["assistance"]
	check(game0.ally_spell_useful(assist, mlead) and not game0.ally_spell_useful(GameData.SPELLS["epargner_les_mourants"], mlead), "Assistance utile sur un allié debout, Épargner les mourants non")
	mlead.conditions["assistance"] = {"rounds": 10, "src": -1}
	check(not game0.ally_spell_useful(assist, mlead), "Assistance inutile sur un allié qui l'a déjà")
	mlead.conditions.erase("assistance")
	game0._start_aim("mains_brulantes", mage2)
	game0._on_tile_hovered(far)
	check(not game0._aim.is_empty() and mv.aim_cells.has(mage2.pos) and mv.mouse_default_cursor_shape == Control.CURSOR_CROSS, "Mains brûlantes : zone affichée autour du magicien")
	game0._on_tile_clicked(far, MOUSE_BUTTON_RIGHT)
	check(game0._aim.is_empty() and mv.aim_cells.is_empty(), "clic droit : visée annulée")
	game0._aim = {"entry": "trait_de_feu", "caster": mage2.id}
	game0._on_tile_hovered(rcell)
	check(mv.aim_ids.has(rat.id) and mv.aim_cells.has(rcell) and not mv.aim_bad, "Trait de feu : l'ennemi survolé est visé")
	game0._cancel_aim()
	# Un seul ennemi en vue, à portée : le sort part sans visée ; deux ennemis : on vise
	var tdf: Dictionary = GameData.SPELLS["trait_de_feu"]
	check(game0.single_enemy_target(ms, mage2, tdf) == rat, "un seul ennemi en vue : cible évidente")
	check(game0.single_enemy_target(ms, mage2, GameData.SPELLS["poigne_electrique"]) == (rat if GameData.dist(mage2.pos, rat.pos) <= 1 else null), "seul ennemi hors de portée : pas de cible évidente")
	var rat_hp: int = rat.hp
	rat.hp = 999
	ms.mode = GameState.COMBAT
	ms.order = [mage2.id, rat.id]
	ms.turn_index = 0
	mage2.action_used = false
	ms.say("-- visée --")
	game0._start_aim("trait_de_feu", mage2)
	var after: Array = ms.log_lines.slice(ms.log_lines.rfind("-- visée --") + 1)
	check(game0._aim.is_empty() and after.any(func(l): return "Trait de feu" in str(l)), "Trait de feu sur le seul ennemi en vue : lancé sans visée (%s)" % [after])
	mage2.action_used = false
	ms.mode = GameState.EXPLORE
	ms.order = []
	rat.hp = rat_hp
	rat.dead = false
	# Aucun ennemi à portée : sort offensif indisponible (menu grisé, touche refusée), en combat seulement
	var pe: Dictionary = GameData.SPELLS["poigne_electrique"]
	var mage_pos: Vector2i = mage2.pos
	mage2.pos = far
	check(GameData.dist(far, rat.pos) > 1 and game0.enemies_in_range(ms, mage2, pe).is_empty() and not game0.no_enemy_in_range(ms, mage2, pe),
		"hors combat : la portée ne grise pas les sorts")
	ms.mode = GameState.COMBAT
	ms.order = [mage2.id, rat.id]
	ms.turn_index = 0
	mage2.action_used = false
	check(game0.no_enemy_in_range(ms, mage2, pe) and not game0._can_cast_now(mage2, "poigne_electrique") and game0._can_cast_now(mage2, "trait_de_feu"),
		"Poigne électrique sans ennemi au contact : indisponible ; Trait de feu, à portée : disponible")
	var pe_i: int = game0._usable_spells(mage2).find("poigne_electrique")
	if pe_i >= 0:
		ms.say("-- touche --")
		game0._cast(pe_i)
		after = ms.log_lines.slice(ms.log_lines.rfind("-- touche --") + 1)
		check(game0._aim.is_empty() and not mage2.action_used and not after.any(func(l): return "Poigne" in str(l)), "touche d'un sort sans ennemi à portée : rien n'est lancé (%s)" % [after])
	# Ennemi visible et assez proche, mais un mur coupe la ligne de tir : ce n'est pas une cible
	var wall_cell := Vector2i(-1, -1)
	var wall_keep := 0
	if GameData.dist(mage2.pos, rat.pos) >= 2:
		for q in ms._cells_near(mage2.pos, 10):
			if q == mage2.pos or q == rat.pos or ms.dungeon.get_tile(q) == Dungeon.WALL:
				continue
			wall_keep = ms.dungeon.get_tile(q)
			ms.dungeon.tiles[q.y * ms.dungeon.width + q.x] = Dungeon.WALL
			if not ms.dungeon.line_clear(mage2.pos, rat.pos):
				wall_cell = q
				break
			ms.dungeon.tiles[q.y * ms.dungeon.width + q.x] = wall_keep
	check(wall_cell.x >= 0 and ms.visible_tiles.has(rat.pos) and GameData.dist(mage2.pos, rat.pos) <= int(tdf["range"]), "mur entre le magicien et un ennemi visible, à portée")
	if wall_cell.x >= 0:
		check(game0.enemies_in_range(ms, mage2, tdf).is_empty() and game0.no_enemy_in_range(ms, mage2, tdf) and not game0._can_cast_now(mage2, "trait_de_feu"),
			"mur sur la ligne de tir : ennemi hors de portée, Trait de feu grisé")
		check(not ms.spell_reaches(mage2, rat, int(tdf["range"])), "même règle que le jeu (ligne de tir)")
		ms.dungeon.tiles[wall_cell.y * ms.dungeon.width + wall_cell.x] = wall_keep
		check(game0.enemies_in_range(ms, mage2, tdf).has(rat), "mur retiré : l'ennemi redevient une cible")
	mage2.pos = mage_pos
	check(not game0.no_enemy_in_range(ms, mage2, GameData.SPELLS["soins"]), "sort de soutien : jamais grisé par la portée")
	ms.mode = GameState.EXPLORE
	ms.order = []
	var rcell2 := Vector2i(-1, -1)
	for dd in GameState.DIRS:
		var q: Vector2i = mlead.pos + dd
		if ms.dungeon.get_tile(q) == Dungeon.FLOOR and ms.creature_at(q) == null and q != far and ms.visible_tiles.has(q):
			rcell2 = q
			break
	var rat2 = ms._spawn("rat", rcell2) if rcell2.x >= 0 else null
	if rat2 != null:
		ms.update_visibility()
		check(game0.single_enemy_target(ms, mage2, tdf) == null, "deux ennemis en vue : pas de cible évidente")
		game0._start_aim("trait_de_feu", mage2)
		check(not game0._aim.is_empty(), "deux ennemis en vue : on vise à la souris")
		game0._cancel_aim()
		ms.creatures.erase(rat2)
		ms.update_visibility()
	# Attaque d'opportunité : quitter le contact du rat éveillé
	ms.mode = GameState.COMBAT
	rat.awake = true
	var away := Vector2i(-1, -1)
	for dd in GameState.DIRS:
		var q: Vector2i = mlead.pos + dd
		if ms.dungeon.is_floor(q) and ms.creature_at(q) == null and GameData.dist(q, rat.pos) > 1:
			away = q
			break
	if away.x >= 0:
		check(game0.risky_cells(ms, mlead, [away]).has(mlead.pos), "trajet qui quitte le contact d'un ennemi : « ! » sur la case de départ")
	check(game0.risky_cells(ms, mlead, []).is_empty(), "pas de trajet, pas d'attaque d'opportunité")
	ms.mode = GameState.EXPLORE
	ms.creatures.erase(rat)
	ms.update_visibility()
	# Carte qu'on fait glisser avec le bouton du milieu, recentrée quand la vue change de case
	mv.pan = Vector2.ZERO
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_MIDDLE
	mb.pressed = true
	mv._gui_input(mb)
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-2.0 * mv.tile, 0)
	mv._gui_input(mm)
	mb.pressed = false
	mv._gui_input(mb)
	check(is_equal_approx(mv.pan.x, 2.0), "carte glissée de 2 cases (%.1f)" % mv.pan.x)
	mv._compute_offset()
	mv.focus += Vector2i(1, 0)
	mv._compute_offset()
	check(mv.pan == Vector2.ZERO, "vue recentrée quand elle suit une autre case")
	game0._on_tile_hovered(Vector2i(-1, -1))
	game0._refresh()
	await _frames(2)

	# --- salle spéciale : fenêtre de choix, Partir, Examiner, touche numérique
	var est: GameState = session.state
	est.creatures = est.creatures.filter(func(c): return c.is_hero)
	est.mode = GameState.EXPLORE
	est.traps.clear()
	var elead := est.leader()
	var edir := Vector2i.ZERO
	for dd in GameState.DIRS:
		var ep: Vector2i = elead.pos + dd
		if est.can_step(elead.pos, dd) and est.creature_at(ep) == null and est.dungeon.get_tile(ep) == Dungeon.FLOOR and not est.chests.any(func(ch): return ch["pos"] == ep):
			edir = dd
			break
	var altar := {"pos": elead.pos + edir, "kind": "autel", "dc": 13, "done": false, "failed": []}
	est.events = [altar]
	est.gold = 5000
	session.submit({"type": "move", "dir": edir})
	await _frames(3)
	check(game0._modal != null and game0._event_choices == ["prier", "offrande", "piller", "partir"], "fenêtre de choix ouverte sur l'autel (%s)" % [game0._event_choices])
	game0._event_choice("partir")
	await _frames(3)
	check(game0._modal == null and est.pending_event.is_empty() and not altar["done"], "Partir : fenêtre refermée, autel laissé en place")
	var examine: Array = game0.actions_box.get_children().filter(func(b): return b is Button and b.text.begins_with("Examiner"))
	check(examine.size() == 1, "bouton Examiner sur la salle laissée de côté")
	examine[0].pressed.emit()
	await _frames(2)
	check(game0._modal != null and not game0._event_choices.is_empty(), "Examiner rouvre la fenêtre")
	var key2 := InputEventKey.new()
	key2.keycode = KEY_2
	key2.pressed = true
	game0._input(key2)
	await _frames(3)
	check(game0._modal == null and altar["done"] and est.blessed and game0.turn_label.text.contains("béni"), "touche 2 : offrande faite, groupe béni")
	est.gold = 0

	# --- combat dans une petite fenêtre : « Fin du tour » toujours visible, même si les actions défilent
	var fcs: GameState = session.state
	var old_size2 := root.size
	root.size = Vector2i(1280, 640)
	var clead := fcs.leader()
	var kob := fcs._spawn("kobold", fcs._cells_near(clead.pos, 30).filter(func(p): return fcs.creature_at(p) == null and GameData.dist(p, clead.pos) >= 3)[0])
	kob.awake = true
	# beaucoup de monstres : l'ordre d'initiative doit tenir sur une ligne
	var crowd: Array = []
	for i in 8:
		var cell: Array = fcs._cells_near(clead.pos, 120).filter(func(p): return fcs.creature_at(p) == null and GameData.dist(p, clead.pos) >= 2)
		var extra := fcs._spawn("necrophage" if i % 2 == 0 else "kobold", cell[0])
		extra.awake = true
		crowd.append(extra)
	fcs.start_combat()
	fcs.turn_index = fcs.order.find(clead.id)
	clead.moves_left = 0
	clead.action_used = true
	clead.attacks_left = 0
	game0._refresh()
	await _frames(4)
	# toutes les actions disponibles : elles s'affichent en entier, le journal rétrécit d'abord
	clead.moves_left = clead.speed
	clead.action_used = false
	clead.attacks_left = 1
	clead.bonus_used = false
	game0._refresh()
	await _frames(4)
	# panneau du haut chargé (groupe de quatre, avertissements) : il reste peu de place sous la cible
	game0.turn_label.text += "\nLigne".repeat(6)
	await _frames(5)
	# Répartition périmée (calculée quand les textes n'avaient pas encore leur hauteur, cas vu en
	# jeu : une seule rangée d'actions) : sans appel à _fit_side, le panneau doit se recalculer
	# seul dès qu'un texte du haut change de taille.
	game0.actions_scroll.custom_minimum_size.y = 38
	game0.actions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	await _frames(3)
	check(game0.actions_scroll.size.y < 40, "répartition périmée simulée (actions %d px)" % game0.actions_scroll.size.y)
	game0.turn_label.resized.emit()
	await _frames(3)
	var init_line: String = game0.turn_label.get_parsed_text().split("\n")[0]
	var tfont: Font = game0.turn_label.get_theme_font("normal_font")
	var init_w: float = tfont.get_string_size(init_line, HORIZONTAL_ALIGNMENT_LEFT, -1, game0.turn_label.get_theme_font_size("normal_font_size")).x
	check(init_line.begins_with("Initiative : " + clead.name) and init_line.contains("+") and init_w <= game0.turn_label.size.x,
		"%d combattants : initiative sur une ligne, à partir du héros actif (%s ; %d / %d px)" % [fcs.order.size(), init_line, init_w, game0.turn_label.size.x])
	var ban: Label = game0.round_banner
	var map_r: Rect2 = game0.map_view.get_global_rect()
	var ban_r: Rect2 = ban.get_global_rect()
	check(ban.is_visible_in_tree() and ban.text == "Combat — round %d" % fcs.round_num and not game0.turn_label.text.contains("round"),
		"bandeau du round sur la carte, plus dans le panneau (%s)" % ban.text)
	check(absf(ban_r.get_center().x - map_r.get_center().x) < 2.0 and ban_r.position.y - map_r.position.y < 40.0,
		"bandeau en haut au milieu de la carte (%s dans %s)" % [ban_r, map_r])
	var act_content: float = game0.actions_box.get_combined_minimum_size().y
	var act_shown: float = game0.actions_scroll.size.y
	check(act_shown >= minf(act_content, game0.ACTIONS_MAX_H) - 0.5 or game0.log_box.size.y <= game0.LOG_FLOOR_H + 1,
		"combat en petite fenêtre : actions visibles en entier avant de réserver le journal (actions %d / %d px, journal %d px)" % [act_shown, act_content, game0.log_box.size.y])
	check(act_shown >= minf(act_content, 3 * 38.0) - 0.5, "au moins trois rangées d'actions visibles (%d px)" % act_shown)
	# En combat, pas de ligne de détails sous chaque héros (PX, sorts…) : elle passe dans la bulle des PV.
	var detail_lines := 0
	var detail_tips := 0
	for lab in game0.party_box.find_children("*", "Label", true, false):
		if lab.text.begins_with("   ") and lab.text.contains("PX"):
			detail_lines += 1
		if lab.tooltip_text.contains("PX"):
			detail_tips += 1
	check(detail_lines == 0 and detail_tips == fcs.heroes().size(), "combat : détails des héros dans la bulle des PV (%d lignes, %d bulles)" % [detail_lines, detail_tips])
	# Zone d'actions trop petite : rangées entières, pas de rangée coupée.
	# On ajoute des lignes jusqu'à ce que les actions doivent défiler (la hauteur des textes dépend des polices du système).
	var cut_h: float = game0.actions_scroll.size.y
	for _i in 8:
		game0.turn_label.text += "\nLigne".repeat(10)
		await _frames(5)
		cut_h = game0.actions_scroll.size.y
		if cut_h < act_content - 0.5:
			break
	check(cut_h < act_content - 0.5 and is_zero_approx(fmod(cut_h + 6.0, 38.0)), "actions qui défilent : rangées entières (%.1f px sur %.1f ; fenêtre %d px, texte du tour %d px)" % [cut_h, act_content, game0.size.y, game0.turn_label.size.y])
	clead.moves_left = 0
	clead.action_used = true
	clead.attacks_left = 0
	game0._refresh()
	await _frames(4)
	var ends: Array = _find_buttons(game0, "Fin du tour")
	check(ends.size() == 1, "un bouton Fin du tour en combat (%d)" % ends.size())
	if ends.size() == 1:
		var eb: Button = ends[0]
		var er := eb.get_global_rect()
		var inside: bool = er.end.y <= game0.size.y + 0.5 and eb.is_visible_in_tree()
		if game0.actions_scroll.is_ancestor_of(eb):
			var sr: Rect2 = game0.actions_scroll.get_global_rect()
			inside = inside and er.position.y >= sr.position.y - 0.5 and er.end.y <= sr.end.y + 0.5
		check(inside, "Fin du tour visible sans faire défiler (bouton %s, fenêtre %d px)" % [er, game0.size.y])
		check(not eb.disabled and eb.text.contains("plus rien à faire"), "Fin du tour possible, signalé quand il ne reste rien à faire (%s)" % eb.text)
	fcs.creatures.erase(kob)
	for extra in crowd:
		fcs.creatures.erase(extra)
	fcs.mode = GameState.EXPLORE
	fcs.order.clear()
	game0._refresh()
	check(not game0.round_banner.visible, "pas de bandeau de round en exploration")
	root.size = old_size2
	# --- classes du SRD : boutons de combat, touches, panneau du groupe
	var srd: GameState = session.state
	srd.creatures = srd.creatures.filter(func(c): return c.is_hero)
	srd.mode = GameState.EXPLORE
	var slead := srd.leader()
	var skob_cell := Vector2i(-1, -1)
	for p in srd._cells_near(slead.pos, 60):
		if GameData.dist(p, slead.pos) == 1 and srd.creature_at(p) == null:
			skob_cell = p
			break
	var skob := srd._spawn("kobold", skob_cell)
	skob.awake = true
	skob.hp = 200
	skob.max_hp = 200
	srd.start_combat()
	var srd_btns := {"moine": ["Frappe à mains nues [B]", "Déluge de coups", "Frappe étourdissante [T]"], "barde": ["Inspiration bardique"],
		"ensorceleur": ["Sort accéléré"], "druide": ["Forme sauvage"]}
	for cls in srd_btns:
		var nh := Creature.make_hero("Essai", "humain", cls, GameData.assign_scores(cls, GameData.STANDARD_ARRAY))
		nh.id = srd.next_id
		srd.next_id += 1
		nh.pos = srd._cells_near(slead.pos, 60).filter(func(p): return srd.creature_at(p) == null and GameData.dist(p, skob.pos) == 1)[0]
		srd.creatures.append(nh)
		srd.hero_ids.append(nh.id)
		srd.gain_xp(nh, GameData.XP_THRESHOLDS[4])
		nh.restore_features()
		srd.order.append(nh.id)
		srd.turn_index = srd.order.size() - 1
		srd._reset_turn(nh)
		game0._refresh()
		await _frames(2)
		for lab in srd_btns[cls]:
			check(_find_buttons(game0, lab).size() == 1, "%s : bouton « %s »" % [cls, lab])
		if cls == "druide":
			game0._bonus()
			await _frames(2)
			var panel_txt := " ".join(game0.party_box.find_children("*", "Label", true, false).map(func(l): return l.text + " " + l.tooltip_text))
			check(nh.wild_shape and panel_txt.contains("FORME SAUVAGE") and panel_txt.contains("(+%d)" % nh.temp_hp), "druide : forme sauvage à la touche B, affichée dans le groupe")
			check(_find_buttons(game0, "Sorts (0)").size() == 1 and _find_buttons(game0, "Sorts (0)")[0].disabled, "druide : pas de sort sous forme sauvage")
		elif cls == "barde":
			var tgt := srd.get_creature(game0._inspire_target(nh))
			check(tgt != null and tgt.is_hero and tgt != nh, "barde : un allié à inspirer")
			labels = game0.context_items(slead.pos).map(func(it): return it["label"])
			check(labels.has("Inspiration bardique pour %s" % slead.name), "clic droit sur un allié : inspiration bardique (%s)" % [labels])
		elif cls == "moine":
			nh.action_used = true
			game0._refresh()
			await _frames(2)
			check(_find_buttons(game0, "Esquiver (Défense patiente)").size() == 1 and _find_buttons(game0, "Foncer (Pas du vent)").size() == 1,
				"moine : défense patiente et pas du vent en action bonus")
		srd.creatures.erase(nh)
		srd.hero_ids.erase(nh.id)
		srd.order.erase(nh.id)
	srd.creatures.erase(skob)
	srd.mode = GameState.EXPLORE
	srd.order.clear()
	game0._refresh()
	# --- attaquer une cible hors d'atteinte : le héros s'approche (en enjambant un allié), puis frappe
	var acs: GameState = session.state
	acs.creatures = acs.creatures.filter(func(c): return c.is_hero)
	acs.mode = GameState.EXPLORE
	var alead := acs.leader()
	var other: Creature = acs.heroes()[1]
	var spot := Vector2i(-1, -1)
	for p in acs._cells_near(alead.pos, 60):
		if GameData.dist(p, alead.pos) == 2 and acs.creature_at(p) == null and acs.trap_at(p) == null:
			spot = p
			break
	var akob := acs._spawn("kobold", spot)
	akob.awake = true
	akob.hp = 200
	akob.max_hp = 200
	acs.start_combat()
	acs.turn_index = acs.order.find(alead.id)
	acs._reset_turn(alead)
	other.hp = 0
	var bow = alead.equipment.get("distance")
	alead.equipment.erase("distance")   # pas d'arme à distance : il faut aller au contact
	game0.target_id = akob.id
	game0._refresh()
	await _frames(2)
	check(acs.best_attack(alead, akob).is_empty() and not acs.approach_path(alead, akob).is_empty(), "cible à 2 cases, hors d'atteinte mais accessible")
	game0._attack()
	await create_timer(1.5).timeout
	check(GameData.dist(alead.pos, akob.pos) <= 1 and alead.action_used, "[F] sur une cible hors d'atteinte : le héros s'approche puis attaque")
	acs.creatures.erase(akob)
	other.hp = other.max_hp
	if bow != null:
		alead.equipment["distance"] = bow
	acs.mode = GameState.EXPLORE
	acs.order.clear()
	game0._refresh()
	await _frames(2)

	# --- sauvegarde / chargement (fenêtre)
	var game = main._screen
	game._open_panel("save")
	await _frames(2)
	game._modal._do_save("2")
	await _frames(2)
	check(not session.list_saves()[2]["meta"].is_empty(), "sauvegarde dans l'emplacement 2")
	session.state.gold += 999
	game._open_panel("load")
	await _frames(2)
	game._modal.load_requested.emit("2")
	await _frames(10)
	check(session.state.gold == 0, "chargement de l'emplacement 2")

	# --- retour victorieux : butin, or, PX, équipement rapportés
	var gold_start: int = session.guild.gold
	var st: GameState = session.state
	st.gold = 321
	st.loot.append({"id": "rapiere", "bonus": 1})
	st.heroes()[0].xp = 400
	st.heroes()[0].level = 2
	st.victory = true
	st.say("victoire simulée")
	session.state_changed.emit()
	await _frames(3)
	check(st.settled, "expédition clôturée")
	check(fighter.level == 2 and fighter.xp == 400, "les héros gardent leurs PX et niveaux")
	check(session.guild.gold == gold_start + 321, "l'or rapporté arrive au coffre")
	check(session.guild.stat("victories") == 1 and session.guild.achievements.has("premiere_victoire") and main._screen.overlay_summary.text.contains("Succès débloqué : Premier trophée"),
		"première victoire : statistiques et succès au bilan")
	var has_rapier := false
	for it in session.guild.stash:
		if it["id"] == "rapiere" and it["bonus"] == 1:
			has_rapier = true
	check(has_rapier, "le butin (Rapière +1) arrive au coffre")
	check(session.guild.potions == Guild.START_POTIONS + 1, "les potions restantes reviennent")
	var gold_after: int = session.guild.gold
	session.finish_expedition()
	check(session.guild.gold == gold_after, "le butin n'est rapporté qu'une fois")
	check(session.has_save() and session.is_finished("2") and session.latest_slot(true) == "",
		"la sauvegarde de l'emplacement 2 appartient désormais à une expédition terminée")
	main.show_menu()
	await _frames(2)
	check(main._screen.buttons["continue"].disabled and not main._screen.buttons["load"].disabled,
		"expédition terminée : « Continuer l'expédition » grisé, « Charger » reste disponible")
	var menu_end = main._screen
	menu_end._open_load()
	await _frames(2)
	var sp = menu_end.get_children().filter(func(c): return c.get_script() == load("res://scripts/ui/save_panel.gd"))[0]
	var row2: Array = sp._list.get_child(2).get_child(0).get_children()
	check(row2[1].disabled and "Expédition terminée" in row2[0].text and not row2[2].disabled,
		"Charger : expédition terminée signalée, chargement impossible, suppression possible")
	sp._close()
	check(not session.load_game("2") and session.state == st, "une expédition terminée ne se recharge pas (pas de second règlement)")
	session.state = GameState.new()
	session.state.setup_new_game([Creature.from_dict(session.guild.heroes[0].to_dict())], 5)
	session.save_game("3")
	main.show_menu()
	await _frames(2)
	check(not session.is_finished("3") and session.latest_slot(true) == "3" and not main._screen.buttons["continue"].disabled,
		"une nouvelle expédition des mêmes héros se continue")
	session.delete_save("3")
	session.state.get_creature(session.state.hero_ids[0]).uid = 0
	session.save_game("3")
	check(session.is_finished("3") and session.latest_slot(true) == "", "partie d'avant la guilde : pas proposée par « Continuer »")
	session.delete_save("3")

	# --- contrat : choisi au départ, prime et renommée au retour
	main.show_party()
	await _frames(2)
	var pc = main._screen
	var board_before: Array = session.guild.board().duplicate(true)
	check(pc._contract_btns.size() == Contracts.BOARD_SIZE + 1 and pc.contract_index == -1 and pc.campaign_btn == null, "expédition libre : tableau des contrats, sans la campagne, expédition libre par défaut")
	pc._contract_btns[1].pressed.emit()
	check(pc.contract_index == 0 and "Prime :" in pc._contract_info.text, "contrat choisi : objectif et prime affichés")
	pc._start()
	await _frames(10)
	st = session.state
	check(st.contract["kind"] == board_before[0]["kind"] and int(st.contract["prime"]) > 0, "le contrat part avec le groupe (prime %d po)" % int(st.contract.get("prime", 0)))
	check(main._screen.header.text.contains("Contrat"), "l'avancement du contrat est affiché en jeu")
	var prime: int = int(st.contract["prime"])
	var gold_c: int = session.guild.gold
	st.boss_killed = true
	st.contract["kills"] = 99
	st.contract["rescued"] = true
	st.contract["relic"] = true
	st.victory = true
	session.state_changed.emit()
	await _frames(3)
	check(session.guild.gold == gold_c + prime and session.guild.renown == 1, "contrat rempli : prime versée, renommée 1")
	check(main._screen.overlay_summary.text.contains("Contrat rempli"), "bilan : contrat rempli")
	check(session.guild.contracts.size() == Contracts.BOARD_SIZE, "tableau renouvelé après l'expédition")

	# --- contrat en difficulté facile : prime versée, pas de renommée
	main.show_party()
	await _frames(2)
	pc = main._screen
	pc._diff_btns["facile"].pressed.emit()
	pc._contract_btns[1].pressed.emit()
	check(pc.difficulty == "facile" and "Pas de renommée en difficulté facile" in pc._contract_info.text, "facile : le contrat prévient qu'il ne rapporte pas de renommée")
	pc._start()
	await _frames(10)
	st = session.state
	prime = int(st.contract["prime"])
	gold_c = session.guild.gold
	st.boss_killed = true
	st.contract["kills"] = 99
	st.contract["rescued"] = true
	st.contract["relic"] = true
	st.victory = true
	session.state_changed.emit()
	await _frames(3)
	check(session.guild.gold == gold_c + prime and session.guild.renown == 1, "facile : prime versée, renommée inchangée")
	check(main._screen.overlay_summary.text.contains("pas de renommée en difficulté facile"), "bilan : pas de renommée en facile")
	session.last_difficulty = "normal"

	# --- campagne : écran Campagnes depuis le menu, chapitre préparé, réussi, puis chapitre raté
	main.show_guild()
	await _frames(2)
	check(main._screen.tabs.get_node_or_null("Campagne") == null, "guilde : plus d'onglet Campagne")
	main.show_menu()
	await _frames(2)
	main._screen.buttons["campaigns"].pressed.emit()
	await _frames(2)
	var gc = main._screen
	check(gc.get_script().resource_path.ends_with("campaign_screen.gd") and gc.campaign_btns.size() == Campaign.ids().size(), "menu : bouton Campagnes, écran des campagnes")
	check(gc.campaign_btns[Campaign.DEFAULT].button_pressed and gc.campaign_btns[Campaign.DEFAULT].text.contains("À commencer"), "campagnes : la première choisie, pas commencée")
	check(gc.campaign_text.text.contains(Campaign.data()["name"]) and gc.campaign_text.text.contains("Chapitre 1 : La crypte profanée"), "campagnes : premier chapitre présenté")
	check(gc.chapter_btn.visible and not gc.chapter_btn.disabled and gc.chapter_btn.text == "Préparer le chapitre 1", "campagnes : bouton du premier chapitre")
	check(gc.campaign_text.text.contains("Chapitre 2 : à découvrir") and not gc.end_row.visible, "campagnes : chapitres suivants cachés, pas d'épilogue")
	gc.chapter_btn.pressed.emit()
	await _frames(2)
	pc = main._screen
	check(pc.contract_index == session.CAMPAIGN and pc.campaign_btn.button_pressed and pc._contract_info.text.contains("Niveau conseillé"), "écran du groupe : chapitre 1 présélectionné")
	pc.back_requested.emit()
	await _frames(2)
	check(main._screen.get_script().resource_path.ends_with("campaign_screen.gd"), "écran du groupe : le retour ramène aux campagnes")
	main.show_party(true)
	await _frames(2)
	pc = main._screen
	pc._start()
	await _frames(10)
	st = session.state
	check(st.floors == 3 and st.theme == "crypte" and st.contract.get("campaign", "") == Campaign.DEFAULT and int(st.contract["prime"]) > 0, "chapitre 1 : crypte de 3 étages, prime fixée")
	check(main._screen.header.text.contains("étage 1 / 3") and main._screen.header.text.contains("Chapitre 1"), "en jeu : 3 étages et avancement du chapitre")
	prime = int(st.contract["prime"])
	gold_c = session.guild.gold
	var renown_c: int = session.guild.renown
	st.boss_killed = true
	st.victory = true
	session.state_changed.emit()
	await _frames(3)
	check(Campaign.done(session.guild) == 1 and session.guild.gold == gold_c + prime and session.guild.renown == renown_c + 1, "chapitre 1 réussi : prime, renommée, chapitre suivant ouvert")
	check(main._screen.overlay_summary.text.contains("Chapitre 1 : La crypte profanée réussi") and main._screen.overlay_summary.text.contains("sceau de la Lanterne noire"), "bilan : chapitre réussi et dénouement")
	check(session.guild.stat("chapters") == 1, "statistique : chapitre réussi")
	main.show_party(true)
	await _frames(2)
	pc = main._screen
	check(pc.campaign_btn.button_pressed and pc.campaign_btn.text.contains("Chapitre 2"), "écran du groupe : chapitre 2 proposé")
	pc._start()
	await _frames(10)
	st = session.state
	check(st.floors == 4 and st.theme == "caverne" and st.contract["kind"] == "sauvetage", "chapitre 2 : cavernes de 4 étages, sauvetage")
	# Escalier de l'étage 3 sans Maëlle : le jeu demande confirmation avant de descendre.
	var gch2 = main._screen
	st.floor_num = 3
	st.build_floor()
	st.creatures = st.creatures.filter(func(c): return c.is_hero)
	st.mode = GameState.EXPLORE
	st.leader().pos = st.dungeon.stairs
	gch2._submit_checked("descend")
	await _frames(2)
	check(st.floor_num == 3 and gch2.objective_confirm != null and gch2.objective_confirm.visible and "prisonnier" in gch2.objective_confirm.dialog_text
		and "Le chapitre sera manqué." in gch2.objective_confirm.dialog_text, "escalier sans le prisonnier : confirmation, le groupe reste à l'étage")
	gch2.objective_confirm.confirmed.emit()
	await _frames(3)
	check(st.floor_num == 4 and st.contract["broken"], "confirmation acceptée : descente, chapitre manqué")
	# Selon le tirage de l'étage 4, des monstres peuvent repérer le groupe à l'arrivée : le combat
	# masquerait le bouton (can_return_home exige l'exploration). On retire ces monstres.
	st.creatures = st.creatures.filter(func(c): return c.is_hero)
	st.mode = GameState.EXPLORE
	st.boss_killed = true
	st.boss_looted = true
	st.contract["broken"] = false
	st.contract["rescued"] = false
	st.contract["floor"] = 4
	gch2._refresh()
	await _frames(2)
	check(gch2.find_children("*", "Button", true, false).any(func(b): return b.text == "Rentrer à la guilde" and b.visible),
		"seigneur vaincu, objectif à finir : bouton « Rentrer à la guilde »")
	st.contract["broken"] = true
	st.contract["floor"] = 3
	st.victory = true
	session.state_changed.emit()
	await _frames(3)
	check(Campaign.done(session.guild) == 1 and main._screen.overlay_summary.text.contains("non réussi"), "chapitre 2 raté (prisonnier non libéré) : à retenter")
	check(main._screen.overlay_label.text == "Chapitre manqué", "chapitre raté : titre « Chapitre manqué », pas « VICTOIRE ! »")
	main.show_campaigns()
	await _frames(2)
	check(main._screen.campaign_text.text.contains("✓") and main._screen.chapter_btn.text == "Préparer le chapitre 2", "campagnes : chapitre 1 réussi, chapitre 2 à préparer")
	check(main._screen.campaign_btns[Campaign.DEFAULT].text.contains("Chapitre 2 sur 5"), "campagnes : avancement dans la liste")

	# --- campagne, étape 2 : choix entre deux chapitres, dernier chapitre, épilogue
	Campaign.progress(session.guild)["done"] = 2
	main.show_campaigns()
	await _frames(2)
	gc = main._screen
	check(gc.choice_box.visible and gc.choice_btns.has("guide") and gc.choice_btns.has("villages") and not gc.chapter_btn.visible, "campagnes : choix de Maëlle avant le chapitre 3, chapitre bloqué")
	main.show_party(true)
	await _frames(2)
	check(main._screen.contract_index == -1 and main._screen.campaign_btn == null, "écran du groupe : pas de chapitre tant qu'un choix attend")
	main.show_campaigns()
	await _frames(2)
	gc = main._screen
	gc.choice_btns["guide"].pressed.emit()
	await _frames(2)
	check(Campaign.choices_of(session.guild).get("maelle", "") == "guide" and gc.chapter_btn.visible and gc.chapter_btn.text == "Préparer le chapitre 3", "choix fait : chapitre 3 à préparer")
	check(gc.campaign_text.text.contains("Choix : Qu'elle guide la guilde") and gc.campaign_text.text.contains("Vos choix"), "campagnes : choix rappelé et effet sur le chapitre")
	Campaign.progress(session.guild)["done"] = 4
	Campaign.progress(session.guild)["choices"]["lanterne"] = "garder"
	gc.refresh()
	await _frames(2)
	check(gc.choice_btns.has("poursuivre"), "campagnes : choix de la faille avant le dernier chapitre")
	gc.choice_btns["poursuivre"].pressed.emit()
	await _frames(2)
	check(gc.chapter_btn.text == "Préparer le chapitre 5" and gc.campaign_text.text.contains("Le cœur des ténèbres") and gc.campaign_text.text.contains("5 étages"), "campagnes : dernier chapitre réglé par les choix")
	gc.chapter_btn.pressed.emit()
	await _frames(2)
	pc = main._screen
	check(pc.campaign_btn.button_pressed and pc._contract_info.text.contains("Vos choix") and pc._contract_info.text.contains("Rattraper Morvan"), "écran du groupe : dernier chapitre et effets des choix")
	pc._start()
	await _frames(10)
	st = session.state
	check(st.floors == 5 and st.contract["kind"] == "marche" and st.contract.get("boss_weak", false) and st.contract.get("scout", false), "chapitre 5 : 5 étages sans repos, Lanterne et éclaireuse")
	var renown_5: int = session.guild.renown
	st.boss_killed = true
	st.victory = true
	session.state_changed.emit()
	await _frames(3)
	check(Campaign.finished(session.guild) and session.campaign_ended and main._screen.overlay_btn.text == "Épilogue de la campagne", "campagne terminée : bouton de l'épilogue au bilan")
	check(main._screen.overlay_summary.text.contains("est terminée") and session.guild.stat("campaigns") == 1 and session.guild.achievements.has("lanterne_rallumee"), "bilan : campagne terminée, statistique et succès")
	main._screen.overlay_btn.pressed.emit()
	await _frames(2)
	var ep = main._screen
	check(ep.get("epilogue_text") != null and ep.epilogue_text.text.contains("première éclaireuse") and ep.epilogue_text.text.contains("enchaîné") and ep.recap_text.text.contains("Le poursuivre sur-le-champ"), "écran de fin : épilogue selon les choix")
	ep.back_requested.emit()
	await _frames(2)
	gc = main._screen
	check(gc.get_script().resource_path.ends_with("campaign_screen.gd") and gc.end_row.visible and not gc.chapter_btn.visible and gc.campaign_text.text.contains("La campagne est terminée"), "écran de fin : retour aux campagnes, campagne terminée, épilogue à revoir")
	check(gc.campaign_btns[Campaign.DEFAULT].text.contains("Terminée"), "campagnes : campagne terminée dans la liste")
	gc._restart_campaign()
	await _frames(2)
	check(Campaign.done(session.guild) == 0 and gc.chapter_btn.text == "Préparer le chapitre 1" and session.guild.stat("campaigns") == 1, "campagne recommencée, succès conservés")
	renown_c += session.guild.renown - renown_5

	# --- défaite : le groupe meurt, l'équipement est perdu
	main.show_party()
	await _frames(2)
	main._screen.contract_index = 0
	main._screen._start()
	await _frames(10)
	st = session.state
	st.game_over = true
	st.say("défaite simulée")
	session.state_changed.emit()
	await _frames(3)
	check(fighter.dead and wizard.dead, "défaite : les héros sont morts dans la guilde")
	check(fighter.equipment.is_empty(), "défaite : l'équipement est perdu")
	check(session.guild.living().is_empty(), "plus aucun héros disponible")
	check(main._screen.overlay_summary.text.contains("Contrat non rempli") and session.guild.renown == renown_c + 1, "défaite : contrat non rempli, pas de renommée")

	# rechargement de la guilde depuis le disque
	var g2 := Guild.from_dict(str_to_var(FileAccess.get_file_as_string(session.guild_path)))
	check(g2.heroes.size() == 2 and g2.heroes[0].dead, "guilde relue depuis le disque")

	# --- tutoriel : nouveau joueur, groupe conseillé, conseils en jeu, réglages
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tut.path))
	check(not Tut.is_new_player(session.guild), "guilde qui a déjà fait une expédition : pas de tutoriel d'office")
	session.guild = Guild.new()
	check(Tut.mode() == "auto" and Tut.is_active(session.guild), "nouveau joueur : tutoriel actif d'office")
	main.show_party()
	await _frames(2)
	var tp = main._screen
	check(tp.starter_btn != null and tp.tutorial_label != null and tp.tutorial_label.get_parsed_text().contains("groupe conseillé"), "écran du groupe : conseil et bouton du groupe conseillé")
	tp.starter_btn.pressed.emit()
	await _frames(2)
	tp = main._screen
	var tcls: Array = session.guild.living().map(func(h): return h.cls)
	check(tcls == ["guerrier", "clerc", "magicien", "roublard"], "groupe conseillé recruté : guerrier, clerc, magicien, roublard")
	check(tp.starter_btn == null and tp.tutorial_label != null and tp.selected().size() == 4, "écran reconstruit : 4 héros cochés, conseil de départ")
	tp._contract_btns[1].pressed.emit()
	# Départ comme par « Partir à l'aventure ! », mais sans monstre en vue au premier étage
	# (donjon tiré au sort) : le premier conseil doit être celui de l'exploration.
	session.start_expedition(tp.selected(), 0, tp.difficulty, tp.contract_index)
	var st0: GameState = session.state
	if st0.mode == GameState.COMBAT:
		st0.creatures = st0.creatures.filter(func(c): return c.is_hero)
		st0.mode = GameState.EXPLORE
		st0.order.clear()
		st0.turn_index = 0
	main.show_game()
	await _frames(10)
	var tg = main._screen
	st = session.state
	check(tg.tutorial != null and tg.tutorial.visible and tg.tutorial.step_id == "exploration" and tg.tutorial.text().contains("%d étages" % GameData.FLOORS), "en jeu : premier conseil, l'exploration")
	check(tg.tutorial.ok_btn.focus_mode == Control.FOCUS_NONE, "la carte du tutoriel ne prend pas le focus clavier (Espace, Entrée)")
	tg.tutorial.ok_btn.pressed.emit()
	await _frames(2)
	check(Tut.seen().has("exploration") and tg.tutorial.visible and tg.tutorial.step_id == "contrat", "Compris : conseil suivant (contrat)")
	tg.tutorial.ok_btn.pressed.emit()
	await _frames(2)
	if tg.tutorial.visible:   # coffre ou escalier déjà en vue : on passe
		Tut.mark_seen(tg.tutorial.step_id)
		tg.tutorial.visible = false
	var th0: Creature = st.heroes()[0]
	th0.hp = th0.max_hp / 2
	session.state_changed.emit()
	await _frames(2)
	check(tg.tutorial.step_id == "blesse" and tg.tutorial.text().contains(th0.name), "héros à moitié de ses PV : conseil de soins")
	tg.tutorial.ok_btn.pressed.emit()
	await _frames(2)
	if tg.tutorial.visible and tg.tutorial.step_id != "niveau":
		Tut.mark_seen(tg.tutorial.step_id)
		tg.tutorial.visible = false
	var th1: Creature = st.heroes()[1]
	st.gain_xp(th1, GameData.XP_THRESHOLDS[1])
	session.state_changed.emit()
	await _frames(2)
	check(tg.tutorial.step_id == "niveau" and tg.tutorial.text().contains(th1.name) and tg.tutorial.text().contains("niveau 2"), "héros qui monte de niveau : conseil")
	tg.tutorial.ok_btn.pressed.emit()
	await _frames(2)
	check(not (tg.tutorial.visible and tg.tutorial.step_id in ["blesse", "niveau", "exploration"]), "un conseil vu ne revient pas")
	var tf: Dictionary = tg.tutorial_facts(st)
	check(not tf.has("combat") and tf.has("exploration") and tf.has("blesse"), "conditions des conseils en exploration")
	th0.hp = 0
	th0.stable = false
	var tf2: Dictionary = tg.tutorial_facts(st)
	check(tf2.has("a_terre") and tf2["a_terre"]["nom"] == th0.name and not (tf2.has("blesse") and tf2["blesse"]["nom"] == th0.name), "héros à terre : conseil dédié")
	th0.hp = th0.max_hp
	var tcard = tg.tutorial
	tcard.show_step("piege")
	tcard.off_btn.pressed.emit()
	await _frames(2)
	check(Tut.mode() == "non" and not Tut.is_active(session.guild) and not tcard.visible, "Désactiver le tutoriel depuis la carte")
	session.state_changed.emit()
	await _frames(2)
	check(tg.tutorial == null and not tcard.visible, "plus aucun conseil une fois désactivé")
	main.show_settings()
	await _frames(2)
	var tset = main._screen
	check(tset.tutorial_btn.text == "Revoir le tutoriel", "réglages : Revoir le tutoriel")
	tset.tutorial_btn.pressed.emit()
	check(Tut.mode() == "oui" and Tut.seen().is_empty() and tset.tutorial_btn.text == "Désactiver le tutoriel", "Revoir le tutoriel : relancé depuis le début")
	tset.tutorial_btn.pressed.emit()
	check(Tut.mode() == "non", "réglages : tutoriel désactivé")
	Tut.set_mode("auto")
	session.guild.heroes[0].xp = 300
	check(not Tut.is_active(session.guild), "héros expérimenté dans la guilde : pas de tutoriel d'office")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tut.path))

	# --- version anglaise : choix dans les Réglages, écrans affichés en anglais sans erreur
	main.show_settings()
	await _frames(2)
	var lopt: OptionButton = main._screen.language_opt
	check(lopt.item_count == 1 + Lang.LANGUAGES.size() and lopt.get_item_metadata(lopt.selected) == "fr", "réglages : choix de la langue (français en cours)")
	var en_idx := -1
	for i in lopt.item_count:
		if lopt.get_item_metadata(i) == "en":
			en_idx = i
	lopt.select(en_idx)
	lopt.item_selected.emit(en_idx)
	await _frames(3)
	var en_set = main._screen
	check(Lang.current() == "en" and Lang.setting() == "en", "réglages : anglais choisi et enregistré")
	check(en_set.language_opt.selected == en_idx and en_set.language_opt.get_item_text(0).begins_with("System language"),
		"réglages réaffichés en anglais")
	check(en_set.tutorial_btn.atr(en_set.tutorial_btn.text) != en_set.tutorial_btn.text, "texte fixe d'un bouton traduit par Godot")
	main.show_guild()
	await _frames(3)
	main.show_party()
	await _frames(3)
	main._screen._start()
	await _frames(10)
	check(main._screen.get_script().resource_path.ends_with("game_screen.gd") and main._screen.header.text.to_lower().contains("floor"),
		"expédition affichée en anglais : %s" % main._screen.header.text.get_slice("\n", 0))
	check(session.state.log_lines.size() > 0 and not session.state.log_lines.any(func(l): return "Trouvez l'escalier" in l), "journal de l'expédition en anglais")
	main.show_menu()
	await _frames(2)
	Lang.set_language("fr")

	# --- multijoueur : salon hébergé sur cette machine, groupe, partie en réseau vue par l'hôte
	main.show_menu()
	await _frames(2)
	main._screen.buttons["multiplayer"].pressed.emit()
	await _frames(3)
	var lob = main._screen
	check(lob.get_script().resource_path.ends_with("lobby_screen.gd") and lob.controls.has("host") and lob.controls.has("join") and lob.controls.has("name"), "salon : héberger ou rejoindre")
	lob.controls["join"].pressed.emit()
	await _frames(2)
	check(session.net_role == "" and main._screen.status.contains("adresse"), "salon : adresse demandée pour rejoindre")
	lob = main._screen
	lob.controls["name"].text = "Alice"
	lob.controls["port"].value = 24900 + randi() % 90
	lob.controls["host"].pressed.emit()
	await _frames(3)
	lob = main._screen
	check(session.net_role == "host" and session.player_label(1) == "Alice", "salon : partie hébergée par Alice")
	check(lob.controls.has("party") and lob.controls["start"].disabled and lob.controls.has("leave"), "salon : groupe à choisir avant de partir")
	lob.controls["party"].pressed.emit()
	await _frames(3)
	var pick = main._screen
	check(pick.get_script().resource_path.ends_with("party_screen.gd") and pick.for_lobby and pick.start_btn.text == "Amener ce héros" and pick.selected().size() == 1 and pick.max_party() == 1, "salon : choix d'un seul héros pour l'hôte")
	var lob_uids: Array = pick.selected()
	pick._start()
	await _frames(3)
	lob = main._screen
	check(lob.get_script().resource_path.ends_with("lobby_screen.gd") and session.lobby_uids == lob_uids, "salon : groupe retenu, retour au salon")
	check(lob.controls.has("hero_of_1") and lob.controls["party"].text == "Changer votre héros..." and not lob.controls["start"].disabled, "salon : héros de l'hôte affiché, départ possible")
	lob.controls["start"].pressed.emit()
	await _frames(5)
	var net_gs = main._screen
	check(net_gs.get_script().resource_path.ends_with("game_screen.gd") and session.playing, "salon : expédition lancée en réseau")
	var party_text: String = " ".join(net_gs.party_box.find_children("*", "RichTextLabel", true, false).map(func(l): return l.text))
	check(party_text.contains("· vous"), "partie en réseau : joueur de chaque héros affiché")
	check(net_gs.chat_input != null and net_gs.chat_input.visible, "partie en réseau : champ du chat sous le journal")
	net_gs._send_chat("Bonjour [b]à tous[/b]")
	await _frames(2)
	check(net_gs.log_box.get_parsed_text().contains("Alice : Bonjour [b]à tous[/b]") and net_gs.chat_input.text == "", "partie en réseau : message du chat dans le journal, sans mise en forme")
	# Tour d'un héros confié à un autre joueur : rien à faire ici, on attend.
	var nst: GameState = session.state
	var nh: Creature = nst.heroes()[0]
	var foe_n := nst._spawn("gobelin", nh.pos + Vector2i(1, 0))
	foe_n.awake = true
	nst.start_combat()
	nst.turn_index = nst.order.find(nh.id)
	nh.owner_peer = 99
	nst.game_over = false
	net_gs._refresh()
	await _frames(2)
	check(net_gs.actions_box.get_child_count() == 0 and not net_gs.end_turn_btn.visible and net_gs.turn_label.text.contains("attendez votre tour"), "partie en réseau : pas d'action pendant le tour d'un autre joueur")
	nh.owner_peer = 1
	net_gs._refresh()
	await _frames(2)
	check(net_gs.actions_box.get_child_count() > 0, "partie en réseau : actions pendant le tour de son héros")
	net_gs._open_pause()
	await _frames(2)
	var pause_texts: Array = net_gs._modal.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(pause_texts.has("Retour au salon (pour tous les joueurs)"), "partie en réseau : la pause ramène au salon")
	net_gs._close_modal()
	net_gs._to_menu()
	await _frames(3)
	lob = main._screen
	check(lob.get_script().resource_path.ends_with("lobby_screen.gd") and session.net_role == "host" and not session.playing, "partie en réseau : retour au salon de l'hôte")
	lob.controls["leave"].pressed.emit()
	await _frames(2)
	check(session.net_role == "" and main._screen.controls.has("host"), "salon : partie fermée")
	# Salon vu par un joueur qui a rejoint (état injecté, sans connexion) : il choisit son héros.
	session.net_role = "client"
	session.local_peer = 7
	session.lobby = {"players": [[1, "Alice"], [7, "Bob"]], "party": [{"uid": 1, "name": "Brak", "cls": "guerrier", "level": 3, "owner": 1}], "difficulty": "normal", "contract": "", "resume": false}
	main.show_lobby()
	await _frames(3)
	lob = main._screen
	var mine = lob.controls.get("my_hero")
	check(mine is OptionButton and mine.item_count == session.guild.living().size() + 1 and lob.controls.has("recruit"), "salon du joueur : choix d'un héros de sa guilde, ou en recruter un")
	check(lob.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with("Sans héros pour l'instant : Bob")), "salon : joueur sans héros signalé")
	session.net_role = ""
	session.local_peer = 1
	session.lobby = {}
	main.show_lobby()
	await _frames(2)
	main._screen.controls["back"].pressed.emit()
	await _frames(2)
	check(main._screen.get_script().resource_path.ends_with("menu_screen.gd"), "salon : retour au menu")
	check(main._screen.chat_panel == null, "menu : pas de chat sans relais configuré")

	# --- en ligne : liste des parties et chat du menu (données injectées, sans connexion)
	enligne.url = "ws://127.0.0.1:9/ws"
	main.show_lobby()
	await _frames(3)
	enligne.disconnect_hall()
	enligne.status = "on"
	enligne.games = [
		{"code": "ABCDE", "nom": "Zoé", "version": enligne.version(), "joueurs": 2, "max": 4, "enCours": false, "titre": "facile"},
		{"code": "FGHIJ", "nom": "Max", "version": "0.0.0", "joueurs": 1, "max": 4, "enCours": true, "titre": ""},
		{"code": "KLMNP", "nom": "Léa", "version": enligne.version(), "joueurs": 4, "max": 4, "enCours": false, "titre": ""}]
	enligne.changed.emit()
	await _frames(2)
	lob = main._screen
	var row_texts: Array = lob._games_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(lob.controls.has("host_online") and lob.controls.has("local") and not lob.controls.has("host"), "en ligne : héberger en ligne, réseau local replié")
	check(not lob.controls["game_ABCDE"].disabled and lob.controls["game_FGHIJ"].disabled and lob.controls["game_KLMNP"].disabled, "en ligne : partie à rejoindre, autre version et partie complète grisées")
	check(row_texts.has("Partie de Zoé") and row_texts.any(func(t): return t.contains("2/4 joueurs") and t.contains("au salon") and t.contains("Facile")) and row_texts.any(func(t): return t.contains("version 0.0.0")), "en ligne : nom, joueurs, état et version de chaque partie")
	lob.controls["local"].pressed.emit()
	await _frames(2)
	check(main._screen.controls.has("host") and main._screen.controls.has("join"), "en ligne : réseau local déplié")
	main._screen.controls["local"].pressed.emit()
	await _frames(2)
	main.show_menu()
	await _frames(3)
	var mchat = main._screen.chat_panel
	check(mchat != null and mchat.join_btn.is_visible_in_tree() and not mchat.input.is_visible_in_tree(), "menu : chat en ligne proposé, pas encore rejoint")
	enligne.chat_enabled = true
	enligne.disconnect_hall()
	enligne.status = "on"
	enligne.chat = [{"nom": "Zoé", "texte": "Bonjour [b]tous[/b]", "heure": 0.0}, {"nom": "Max", "texte": "Salut", "heure": 0.0}]
	enligne.changed.emit()
	await _frames(2)
	var chat_text: String = mchat.log_box.get_parsed_text()
	check(mchat.input.is_visible_in_tree() and chat_text.contains("Zoé : Bonjour [b]tous[/b]") and chat_text.contains("Max : Salut"), "menu : messages du chat affichés tels quels")
	mchat._on_meta("Zoé".uri_encode())
	await _frames(2)
	check(enligne.is_muted("Zoé") and not mchat.log_box.get_parsed_text().contains("Bonjour") and mchat.unmute_btn.visible, "menu : joueur masqué d'un clic sur son nom")
	mchat.unmute_btn.pressed.emit()
	await _frames(2)
	check(not enligne.is_muted("Zoé") and mchat.log_box.get_parsed_text().contains("Bonjour"), "menu : joueurs masqués affichés à nouveau")
	enligne.chat_enabled = false
	enligne.disconnect_hall()
	enligne.chat = []
	enligne.url = ""
	main.show_menu()
	await _frames(2)

	for slot in session.SLOTS:
		session.delete_save(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.save_dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(session.guild_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Lang.path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(enligne.settings_path))
	print("==== %s ====" % ("INTERFACE OK" if fails == 0 else "%d ÉCHEC(S)" % fails))
	quit(1 if fails > 0 else 0)
