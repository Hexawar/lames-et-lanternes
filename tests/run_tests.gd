extends SceneTree
## Tests sans affichage :
##   Godot --headless --path . -s tests/run_tests.gd
## Vérifie les dés, la sauvegarde/rechargement (et le déterminisme), puis simule
## des dizaines de parties complètes jouées par AutoPlayer.

var failures := 0


func _initialize() -> void:
	# Textes vérifiés en français, quelle que soit la langue du système.
	TranslationServer.set_locale("fr")
	_test_dice()
	_test_rules()
	_test_save_roundtrip()
	_test_loot_equipment()
	_test_high_levels()
	_test_sounds()
	_test_difficulty()
	_test_conditions()
	_test_control_spells()
	_test_cantrips()
	_test_magic_items()
	_test_unique_items()
	_test_guild_buildings()
	_test_contracts()
	_test_campaign()
	_test_campaign_choices()
	_test_achievements()
	_test_dragon_breath()
	_test_themes()
	_test_traps_secrets()
	_test_follow()
	_test_events()
	_test_opportunity()
	_test_new_classes()
	_test_srd_classes()
	_test_english()
	for diff in GameData.DIFFICULTY_ORDER:
		_simulate_many(diff)
	_simulate_high_levels()
	_simulate_many("normal", NEW_PARTY)
	_simulate_high_levels(NEW_PARTY)
	_simulate_many("normal", SRD_PARTY)
	_simulate_high_levels(SRD_PACT_PARTY)
	_simulate_campaign()
	print("")
	print("==== %s ====" % ("TOUS LES TESTS PASSENT" if failures == 0 else "%d ÉCHEC(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  ÉCHEC : ", msg)


## Groupe des nouvelles classes (barbare, paladin, rôdeur) avec un clerc.
const NEW_PARTY := [["Ulfgar", "humain", "barbare"], ["Elara", "nain", "paladin"], ["Faelar", "elfe", "rodeur"], ["Agathe", "humain", "clerc"]]
## Classes du SRD ajoutées ensuite (moine, barde, ensorceleur, druide, occultiste).
const SRD_PARTY := [["Kai", "humain", "moine"], ["Lysandre", "elfe", "barde"], ["Ignis", "humain", "ensorceleur"], ["Sylve", "elfe", "druide"]]
const SRD_PACT_PARTY := [["Kai", "humain", "moine"], ["Morwen", "humain", "occultiste"], ["Ignis", "humain", "ensorceleur"], ["Sylve", "elfe", "druide"]]
const SRD_ALL := [["Kai", "humain", "moine"], ["Lysandre", "elfe", "barde"], ["Ignis", "humain", "ensorceleur"], ["Sylve", "elfe", "druide"], ["Morwen", "humain", "occultiste"]]


## Classes d'un groupe, pour l'intitulé des simulations.
func _classes_label(specs: Array) -> String:
	return "" if specs.is_empty() else ", " + ", ".join(specs.map(func(sp): return str(GameData.CLASSES[sp[2]]["name"]).to_lower()))


func _party(n: int, specs: Array = []) -> Array:
	if specs.is_empty():
		specs = [["Brak", "nain", "guerrier"], ["Agathe", "humain", "clerc"], ["Pépin", "halfelin", "roublard"], ["Lia", "elfe", "magicien"]]
	var out: Array = []
	for i in n:
		var sp: Array = specs[i]
		out.append(Creature.make_hero(sp[0], sp[1], sp[2], GameData.assign_scores(sp[2], GameData.STANDARD_ARRAY)))
	return out


func _test_dice() -> void:
	print("- Dés")
	var d := Dice.new(42)
	var p := Dice.parse("2d6+3")
	check(p["count"] == 2 and p["sides"] == 6 and p["mod"] == 3, "parse 2d6+3")
	p = Dice.parse("2d6-2")
	check(p["mod"] == -2, "parse 2d6-2")
	p = Dice.parse("d20")
	check(p["count"] == 1 and p["sides"] == 20, "parse d20")
	for i in 500:
		var r: int = d.roll("2d6+3")["total"]
		check(r >= 5 and r <= 15, "2d6+3 hors bornes : %d" % r)
		var c: Dictionary = d.roll("1d8", true)
		check((c["rolls"] as Array).size() == 2, "critique = dés doublés")
		var a: int = d.roll_ability()["total"]
		check(a >= 3 and a <= 18, "4d6 garder 3 hors bornes")
	var d1 := Dice.new(99)
	var d2 := Dice.new(99)
	var same := true
	for i in 50:
		if d1.d(20) != d2.d(20):
			same = false
	check(same, "même graine = mêmes jets")


func _test_rules() -> void:
	print("- Règles")
	check(GameData.ability_mod(10) == 0 and GameData.ability_mod(8) == -1 and GameData.ability_mod(15) == 2 and GameData.ability_mod(20) == 5, "modificateurs")
	var g := Creature.make_hero("T", "humain", "guerrier", GameData.assign_scores("guerrier", GameData.STANDARD_ARRAY))
	check(g.abilities["str"] == 16 and g.mod("str") == 3, "FOR guerrier humain = 16")
	check(g.ac() == 18, "CA guerrier = 18 (mailles + bouclier) : %d" % g.ac())
	check(g.max_hp == 10 + g.mod("con"), "PV niveau 1")
	var m := Creature.make_hero("M", "elfe", "magicien", GameData.assign_scores("magicien", GameData.STANDARD_ARRAY))
	check(m.ac() == 13 + m.mod("dex"), "CA magicien")
	check(m.slots_max == 2, "2 emplacements au niveau 1")
	var s := GameState.new()
	s.setup_new_game([g], 5)
	s.gain_xp(g, 300)
	check(g.level == 2, "niveau 2 à 300 PX")
	s.gain_xp(g, 10000)
	check(g.level == 5, "niveau 5 à 10 300 PX (%d)" % g.level)
	check(g.num_attacks() == 2, "attaque supplémentaire au niveau 5")
	s.gain_xp(g, 400000)
	check(g.level == GameData.MAX_LEVEL and GameData.MAX_LEVEL == 20, "niveau max 20")
	check(g.num_attacks() == 4, "quatre attaques au niveau 20")
	check(g.crit_min() == 18, "critique sur 18-20 au niveau 15+")
	check(g.uses_left("surge") == 2, "deux Fougues au niveau 17+")
	check(g.abilities["str"] == 20, "FOR plafonnée à 20 (%d)" % g.abilities["str"])
	check(s.dungeon.rooms.size() >= 4, "au moins 4 salles")
	check(s.dungeon.get_tile(s.dungeon.stairs) == Dungeon.STAIRS, "escalier présent")
	check(not s.find_path(s.dungeon.start, s.dungeon.stairs, true).is_empty(), "escalier accessible")


## collect : tableau qui reçoit toutes les lignes du journal de la partie (facultatif).
func _play(s: GameState, max_steps: int, collect = null) -> int:
	var steps := 0
	var seen := s.log_total
	while steps < max_steps and not s.game_over and not s.victory:
		if collect != null:
			collect.append_array(s.log_lines.slice(maxi(0, s.log_lines.size() - (s.log_total - seen))))
			seen = s.log_total
		steps += 1
		if s.is_ai_turn():
			s.run_ai_turn()
			continue
		var a := AutoPlayer.next_action(s)
		if a.is_empty():
			return -steps
		if not s.apply_action(a):
			if s.mode == GameState.COMBAT:
				s.apply_action({"type": "end_turn"})
			else:
				return -steps
	if collect != null:
		collect.append_array(s.log_lines.slice(maxi(0, s.log_lines.size() - (s.log_total - seen))))
	return steps


func _test_save_roundtrip() -> void:
	print("- Sauvegarde / déterminisme")
	var s := GameState.new()
	s.setup_new_game(_party(3), 1234)
	_play(s, 400)
	var txt := var_to_str(s.to_dict())
	var data = str_to_var(txt)
	check(typeof(data) == TYPE_DICTIONARY, "relecture de la sauvegarde")
	var s2 := GameState.from_dict(data)
	check(var_to_str(s2.to_dict()) == txt, "sauvegarde identique après rechargement")
	_play(s, 600)
	_play(s2, 600)
	check(var_to_str(s.to_dict()) == var_to_str(s2.to_dict()), "même suite de partie après rechargement (déterminisme)")


func _test_loot_equipment() -> void:
	print("- Équiper le butin en expédition")
	var party := _party(4)
	var s := GameState.new()
	s.setup_new_game(party, 77)
	if s.mode == GameState.COMBAT:
		s.mode = GameState.EXPLORE
	var fighter: Creature = s.heroes()[0]
	var wizard: Creature = s.heroes()[3]
	s.loot.append({"id": "harnois", "bonus": 1})
	s.loot.append({"id": "epee_deux_mains", "bonus": 0})
	check(fighter.ac() == 18, "CA initiale du guerrier 18")
	check(s.apply_action({"type": "equip", "actor": fighter.id, "index": 0}), "équiper le Harnois +1")
	check(fighter.ac() == 21, "Harnois +1 + bouclier = CA 21 (%d)" % fighter.ac())
	check(s.loot.size() == 2 and s.loot[1]["id"] == "cotte_mailles", "l'ancienne armure retourne dans le sac")
	check(not s.apply_action({"type": "equip", "actor": wizard.id, "index": 1}), "le magicien refuse la cotte de mailles")
	check(s.apply_action({"type": "equip", "actor": fighter.id, "index": 0}), "équiper l'épée à deux mains")
	check(not fighter.equipment.has("bouclier"), "l'arme à deux mains retire le bouclier")
	var shield_in_bag := false
	for it in s.loot:
		if it["id"] == "bouclier":
			shield_in_bag = true
	check(shield_in_bag, "le bouclier est dans le sac")
	check(s.apply_action({"type": "unequip", "actor": fighter.id, "slot": "distance"}), "ranger l'arbalète")
	check(not fighter.equipment.has("distance"), "plus d'arme à distance")
	s.mode = GameState.COMBAT
	check(not s.apply_action({"type": "equip", "actor": fighter.id, "index": 0}), "pas de changement d'équipement en combat")
	s.mode = GameState.EXPLORE
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(restored.loot.size() == s.loot.size() and restored.heroes()[0].equipment["armure"]["bonus"] == 1, "sac et équipement sauvegardés")


func _test_difficulty() -> void:
	print("- Difficultés")
	var depths := {}
	for diff in GameData.DIFFICULTY_ORDER:
		var party := _party(2)
		var tmp := GameState.new()
		tmp.setup_new_game(party, 5)
		tmp.gain_xp(party[0], GameData.XP_THRESHOLDS[5])   # niveau 6 et niveau 1
		var s := GameState.new()
		s.setup_new_game(party, 5, 3, diff)
		depths[diff] = s.depth
	check(depths["facile"] == 1 and depths["normal"] == 4 and depths["difficile"] == 6,
		"profondeur avec des héros de niveau 6 et 1 : facile 1, normal 4, difficile 6 (%s)" % str(depths))
	# PX d'un même monstre selon la difficulté
	var xp := {}
	for diff in GameData.DIFFICULTY_ORDER:
		var s := GameState.new()
		s.setup_new_game(_party(1), 9, 3, diff)
		s.pending_xp = 0
		var m := s._spawn("orc", Vector2i(1, 1))
		s._kill_monster(m)
		xp[diff] = s.pending_xp
	check(xp["facile"] < xp["normal"] and xp["normal"] < xp["difficile"], "PX : facile < normal < difficile (%s)" % str(xp))
	var hard := GameState.new()
	hard.setup_new_game(_party(1), 9, 3, "difficile")
	hard.depth = 1
	check(hard._max_bonus() == 2, "difficile : un cran de bonus en plus (+2 dès la profondeur 1)")
	var restored := GameState.from_dict(str_to_var(var_to_str(hard.to_dict())))
	check(restored.difficulty == "difficile", "la difficulté est sauvegardée")
	var old := hard.to_dict()
	old.erase("difficulty")
	check(GameState.from_dict(old).difficulty == "normal", "une ancienne sauvegarde se charge en normal")


func _test_conditions() -> void:
	print("- États")
	var party := _leveled_party(5)
	var fighter: Creature = party[0]   # nain
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]     # halfelin
	var wizard: Creature = party[3]    # elfe
	var s := GameState.new()
	s.setup_new_game(party, 11)
	# Seulement des monstres de test, placés autour du groupe.
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(cleric.pos, 40)
	check(cells[34] != cells[0], "assez de place pour le test des états")
	cleric.pos = cells[0]
	fighter.pos = cells[1]
	rogue.pos = cells[2]
	wizard.pos = cells[3]
	var orc := s._spawn("orc", cells[30])
	var ghoul := s._spawn("goule", cells[31])
	var skel := s._spawn("squelette", cells[32])
	var golem := s._spawn("golem_pierre", cells[33])
	var ogre := s._spawn("ogre", cells[34])
	for m in [orc, ghoul, skel, golem, ogre]:
		m.awake = true
	# Sauvegardes, capacités des monstres, immunités
	check(fighter.save_mod("str") == fighter.mod("str") + fighter.prof() and fighter.save_mod("dex") == fighter.mod("dex"),
		"sauvegardes maîtrisées du guerrier : FOR et CON seulement")
	check(Creature.make_monster("loup", s.dice).attacks()[0]["cond"]["id"] == "a_terre", "la morsure du loup renverse")
	var claw: Dictionary = ghoul.attacks()[0]["cond"]
	check(not s.inflict(wizard, claw, 99, "con", ghoul) and wizard.conditions.is_empty(), "les elfes sont insensibles à la paralysie de la goule")
	check(s.inflict(fighter, claw, 99, "con", ghoul) and fighter.has_cond("paralyse"), "le guerrier nain est paralysé par la goule")
	check(not s.saving_throw(fighter, "dex", 1)["ok"], "paralysé : JS de Dextérité raté d'office")
	check(not s.inflict(skel, {"id": "empoisonne", "save": "con"}, 99, "con", wizard), "mort-vivant insensible au poison")
	check(not s.inflict(golem, {"id": "paralyse", "save": "wis"}, 99, "wis", wizard), "golem insensible à la paralysie")
	var hold: Dictionary = GameData.SPELLS["immobilisation_de_personne"]
	check(s.spell_target_reason(hold, orc) == "" and s.spell_target_reason(hold, ogre) != "", "Immobilisation de personne : humanoïdes seulement")
	check(s.spell_target_reason(GameData.SPELLS["immobilisation_de_monstre"], skel) != "", "Immobilisation de monstre : pas les morts-vivants")
	# Avantage et désavantage
	var cm: Dictionary = s._cond_modifiers(rogue, fighter, 1)
	check(cm["adv"] and not cm["dis"], "attaque contre un paralysé : avantage")
	ogre.conditions["a_terre"] = {"rounds": 0}
	check(s._cond_modifiers(wizard, ogre, 5)["dis"] and s._cond_modifiers(rogue, ogre, 1)["adv"], "à terre : désavantage à distance, avantage au contact")
	orc.conditions["empoisonne"] = {"rounds": 1}
	check(s._cond_modifiers(orc, cleric, 1)["dis"], "empoisonné : désavantage à ses attaques")
	ogre.boss = true
	check(str(s.saving_throw(ogre, "wis", 10, "paralyse")["text"]).contains("avantage"), "seigneur du donjon : avantage contre les états")
	ogre.boss = false
	# Tour du paralysé passé, JS raté à la fin de son tour
	s.mode = GameState.COMBAT
	s.order = [orc.id, fighter.id, rogue.id, cleric.id]
	s.turn_index = 0
	fighter.conditions["paralyse"]["dc"] = 99
	s._next_turn()
	check(s.current_actor() == rogue, "le guerrier paralysé passe son tour (%s joue)" % s.current_actor().name)
	check(int(fighter.conditions.get("paralyse", {}).get("rounds", 0)) == 9, "JS raté à la fin de son tour : encore 9 rounds au plus")
	check(not orc.has_cond("empoisonne"), "l'empoisonnement d'un round prend fin")
	# Entravé : ne peut pas se déplacer
	var step := Vector2i.ZERO
	for d in GameState.DIRS:
		if s.can_step(rogue.pos, d) and s.creature_at(rogue.pos + d) == null:
			step = d
			break
	rogue.conditions["entrave"] = {"rounds": 3, "save": "str", "dc": 99, "repeat": true}
	var before := rogue.pos
	check(step != Vector2i.ZERO and not s.apply_action({"type": "move", "dir": step}) and rogue.pos == before, "entravé : déplacement refusé")
	rogue.conditions.erase("entrave")
	check(s.apply_action({"type": "move", "dir": step}) and rogue.pos == before + step, "libéré, il se déplace")
	# À terre : se relève pour la moitié de son déplacement
	rogue.conditions["a_terre"] = {"rounds": 0}
	s._reset_turn(rogue)
	s._start_of_turn(rogue)
	check(not rogue.has_cond("a_terre") and rogue.moves_left == rogue.speed - ceili(rogue.speed / 2.0), "se relever coûte la moitié du déplacement")
	# Effrayé : ne peut pas s'approcher ; la peur cesse quand l'orc meurt
	cleric.conditions["effraye"] = {"rounds": 10, "save": "wis", "dc": 99, "repeat": true, "src": orc.id}
	var toward := Vector2i(signi(orc.pos.x - cleric.pos.x), signi(orc.pos.y - cleric.pos.y))
	check(GameData.dist(cleric.pos, orc.pos) >= 2 and s._fear_blocks(cleric, cleric.pos + toward) and not s._fear_blocks(cleric, cleric.pos - toward),
		"effrayé : ne peut pas s'approcher de l'orc")
	s._kill_monster(orc)
	check(not cleric.has_cond("effraye"), "la peur cesse quand l'orc meurt")
	# Restauration partielle (clerc au contact du guerrier)
	s.order = [cleric.id, fighter.id, ghoul.id]
	s.turn_index = 0
	s._reset_turn(cleric)
	check(s.apply_action({"type": "spell", "spell": "restauration_partielle", "target": fighter.id, "actor": cleric.id}), "Restauration partielle lancée")
	check(not fighter.has_cond("paralyse"), "Restauration partielle met fin à la paralysie")
	# Toile d'araignée (magicien)
	s.order = [wizard.id, ghoul.id]
	s.turn_index = 0
	s._reset_turn(wizard)
	s.update_visibility()
	var slots := wizard.slots
	check(s.apply_action({"type": "spell", "spell": "toile_d_araignee", "target": ghoul.id, "actor": wizard.id}) and wizard.slots == slots - 2,
		"Toile d'araignée lancée (2 emplacements)")
	# Sauvegarde, puis fin du combat
	ghoul.conditions["entrave"] = {"rounds": 4, "save": "str", "dc": 13, "repeat": true, "src": wizard.id}
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	var rg := restored.get_creature(ghoul.id)
	check(rg != null and rg.has_cond("entrave") and int(rg.conditions["entrave"]["dc"]) == 13, "les états sont sauvegardés")
	# Sauvegarde d'avant les états : la goule y avait des griffes sans paralysie, l'orc aucun trait.
	var old_ghoul := ghoul.to_dict()
	old_ghoul["monster_attacks"] = [{"name": "Griffes", "to_hit": 4, "dice": "2d4", "dmg": 2, "range": 1}]
	var old_orc := orc.to_dict()
	old_orc["traits"] = []
	check(str(Creature.from_dict(old_ghoul).attacks()[0]["cond"].get("id", "")) == "paralyse",
		"une goule d'une ancienne sauvegarde paralyse de nouveau")
	check(Creature.from_dict(old_orc).traits.has("humanoid"), "un orc d'une ancienne sauvegarde redevient humanoïde")
	# Présence terrifiante du dragon rouge adulte : une seule fois, la peur vient de lui
	var dragon := s._spawn("dragon_rouge_adulte", cells[20])
	s._frightful_presence(dragon)
	check(dragon.uses.has("fright"), "Présence terrifiante utilisée")
	check(s.living_heroes().all(func(h): return not h.has_cond("effraye") or int(h.conditions["effraye"]["src"]) == dragon.id),
		"les héros effrayés le sont par le dragon")
	fighter.conditions["aveugle"] = {"rounds": 5}
	s._end_combat()
	check(s.creatures.all(func(c): return c.conditions.is_empty()), "les états prennent fin avec le combat")


func _test_magic_items() -> void:
	print("- Objets magiques")
	for id in GameData.ITEMS:
		check(FileAccess.file_exists("res://assets/items/%s.png" % id), "image de l'objet %s" % id)
	var party := _leveled_party(9)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	# Anneau et cape de protection : +1 CA et JS chacun
	var ac := rogue.ac()
	var sv := rogue.save_mod("wis")
	rogue.equip_item(GameData.new_item("anneau_protection"))
	rogue.equip_item(GameData.new_item("cape_protection"))
	check(rogue.ac() == ac + 2 and rogue.save_mod("wis") == sv + 2, "anneau et cape de protection : CA et JS +2")
	check(GameData.item_stats(GameData.new_item("cape_protection")) == "CA +1, JS +1", "description de la cape de protection")
	# Parchemins : pas dans l'équipement, lus selon la classe
	check(rogue.cannot_equip_reason(GameData.new_item("parchemin_soins")) != "", "un parchemin ne s'équipe pas")
	check(GameData.can_use("clerc", "parchemin_soins") and not GameData.can_use("magicien", "parchemin_soins")
		and GameData.can_use("magicien", "parchemin_boule_de_feu"), "parchemins lus par les classes qui connaissent le sort")
	check(not GameData.can_use("guerrier", "baguette_toile") and GameData.can_use("guerrier", "baguette_projectiles")
		and GameData.can_use("paladin", "baguette_toile"), "baguettes de lanceur de sorts")
	var s := GameState.new()
	s.setup_new_game(party, 21)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(wizard.pos, 4)
	wizard.pos = cells[0]
	cleric.pos = cells[1]
	fighter.pos = cells[2]
	rogue.pos = cells[3]
	var near := _free_cells(s, wizard.pos, 3)
	var orc := s._spawn("orc", near[near.size() - 1])
	orc.awake = true
	orc.hp = 300
	# Anneau de liberté d'action
	fighter.equip_item(GameData.new_item("anneau_liberte"))
	check(s.immunity(fighter, "paralyse") != "" and s.immunity(fighter, "ralenti") != "" and s.immunity(fighter, "empoisonne") == "",
		"anneau de liberté d'action : ni paralysé ni ralenti")
	check(not s.inflict(fighter, {"id": "entrave", "save": "str"}, 99, "str", orc), "anneau de liberté d'action : pas entravé")
	# Anneau de régénération
	cleric.equip_item(GameData.new_item("anneau_regeneration"))
	cleric.hp = 5
	s._start_of_turn(cleric)
	check(cleric.hp > 5 and cleric.hp <= 11, "anneau de régénération : 1d6 PV au début du tour (%d)" % cleric.hp)
	# Baguette de boules de feu : une charge, ni emplacement ni Évocation, DD 15
	wizard.equip_item(GameData.new_item("baguette_boules_de_feu"))
	_caster_turn(s, wizard)
	var slots := wizard.slots
	check(s.apply_action({"type": "wand", "target": orc.id, "actor": wizard.id}), "baguette de boules de feu utilisée")
	check(int(wizard.equipment["baguette"]["charges"]) == 6 and wizard.slots == slots and s._dc_override == -1, "une charge dépensée, aucun emplacement")
	check(not s.apply_action({"type": "wand", "target": orc.id, "actor": wizard.id}), "une seule action par tour")
	wizard.equipment["baguette"]["charges"] = 0
	_caster_turn(s, wizard)
	check(not s.apply_action({"type": "wand", "target": orc.id, "actor": wizard.id}), "baguette vide")
	wizard.restore_features()
	check(int(wizard.equipment["baguette"]["charges"]) == 7, "les charges reviennent au repos")
	# Baguette de projectiles magiques : utilisable par le guerrier
	fighter.equip_item(GameData.new_item("baguette_projectiles"))
	_caster_turn(s, fighter)
	var hp := orc.hp
	check(s.apply_action({"type": "wand", "target": orc.id, "actor": fighter.id}) and orc.hp < hp, "le guerrier tire des projectiles magiques avec sa baguette")
	# Cape de déplacement : l'illusion tombe au premier coup, revient à son tour
	rogue.equip_item(GameData.new_item("cape_deplacement"))
	rogue.hp = 999
	rogue.max_hp = 999
	var broken := false
	for i in 60:
		orc.action_used = false
		orc.attacks_left = 0
		var before := rogue.hp
		s._perform_attack(orc, rogue, s._melee_attack(orc))
		if rogue.hp < before:
			broken = rogue.displacement_broken
			break
	check(broken, "cape de déplacement : dissipée quand il est touché")
	s._start_of_turn(rogue)
	check(not rogue.displacement_broken, "cape de déplacement : rétablie au début de son tour")
	# Parchemins : lus hors combat, consommés
	s.mode = GameState.EXPLORE
	s.scrolls = {"parchemin_soins": 1}
	fighter.hp = 1
	fighter.pos = _free_cells(s, cleric.pos, 1)[0]   # Soins : au contact
	check(not s.apply_action({"type": "scroll", "item": "parchemin_soins", "target": fighter.id, "actor": wizard.id}), "le magicien ne lit pas un parchemin de soins")
	slots = cleric.slots
	check(s.apply_action({"type": "scroll", "item": "parchemin_soins", "target": fighter.id, "actor": cleric.id}) and fighter.hp > 1,
		"le clerc lit le parchemin de soins")
	check(s.scrolls.is_empty() and cleric.slots == slots, "parchemin consommé, sans emplacement")
	check(not s.apply_action({"type": "scroll", "item": "parchemin_soins", "target": fighter.id, "actor": cleric.id}), "plus de parchemin")
	s.scrolls = {"parchemin_boule_de_feu": 2}
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(int(restored.scrolls.get("parchemin_boule_de_feu", 0)) == 2, "les parchemins sont sauvegardés")
	check(int(restored.get_creature(wizard.id).equipment["baguette"]["charges"]) == 7, "les charges de la baguette sont sauvegardées")
	# Butin : objets merveilleux selon la profondeur, jamais de parchemin dans le sac
	s.depth = 1
	for i in 200:
		var it := s._random_item(true)
		check(GameData.ITEMS[it["id"]]["slot"] != "parchemin" and s.depth >= int(GameData.ITEMS[it["id"]].get("min_depth", 1)), "objet de butin permis : %s" % it["id"])
		check(int(GameData.ITEMS[s._random_scroll()].get("min_depth", 1)) <= 1, "parchemin de l'étage 1")
	s.depth = 12
	var kinds := {}
	for i in 400:
		kinds[s._random_item(true)["id"]] = true
	check(kinds.has("anneau_regeneration") and kinds.has("baguette_boules_de_feu") and kinds.has("cape_deplacement"), "objets merveilleux trouvés en profondeur")
	# Guilde : achat de parchemins, sauvegarde
	var g := Guild.new()
	g.gold = 1000
	check(g.buy("parchemin_sommeil") == "" and int(g.scrolls.get("parchemin_sommeil", 0)) == 1 and g.stash.is_empty(), "achat d'un parchemin")
	check(int(Guild.from_dict(g.to_dict()).scrolls.get("parchemin_sommeil", 0)) == 1, "parchemins de la guilde sauvegardés")
	check(Guild.scrolls_text(g.scrolls) == "1 × Parchemin de sommeil", "texte des parchemins")


func _test_unique_items() -> void:
	print("- Objets uniques")
	var ids := GameData.unique_ids()
	check(ids.size() == 9, "9 objets uniques (%d)" % ids.size())
	for id in ids:
		var d: Dictionary = GameData.ITEMS[id]
		check(not d.get("shop", true) and d.has("desc") and d.has("short") and not d.get("wondrous", false), "objet unique hors boutique, décrit : %s" % id)
		check(GameData.item_tooltip(GameData.new_item(id)).contains("(objet unique)"), "bulle d'objet unique : %s" % id)
	check(GameData.item_stats(GameData.new_item("langue_de_feu")) == "1d8, +2d6 feu", "résumé de la Langue de feu")
	check(GameData.can_use("guerrier", "langue_de_feu") and not GameData.can_use("magicien", "langue_de_feu")
		and GameData.can_use("clerc", "masse_de_l_aube") and GameData.can_use("roublard", "langue_de_feu") == GameData.can_use("roublard", "epee_longue"),
		"un objet unique suit la maîtrise de son objet d'origine")
	var party := _leveled_party(9)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	var s := GameState.new()
	s.setup_new_game(party, 33)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(wizard.pos, 4)
	wizard.pos = cells[0]
	cleric.pos = cells[1]
	fighter.pos = cells[2]
	rogue.pos = cells[3]
	# Langue de feu : +2d6 feu à chaque coup ; Masse de l'aube : seulement contre les morts-vivants
	fighter.equip_item(GameData.new_item("langue_de_feu"))
	var atk: Dictionary = fighter.attacks()[0]
	check(atk["item"] == "langue_de_feu", "attaque avec la Langue de feu")
	var orc := s._spawn("orc", _free_cells(s, fighter.pos, 1)[0])
	orc.hp = 500
	orc.max_hp = 500
	check(_hit_line(s, fighter, orc, atk).contains("+ feu"), "Langue de feu : +2d6 feu au coup porté")
	cleric.equip_item(GameData.new_item("masse_de_l_aube"))
	var catk: Dictionary = cleric.attacks()[0]
	check(not _hit_line(s, cleric, orc, catk).contains("radiants"), "Masse de l'aube : rien en plus contre un orc")
	var zombie := s._spawn("zombie", _free_cells(s, cleric.pos, 1)[0])
	zombie.hp = 500
	zombie.max_hp = 500
	check(_hit_line(s, cleric, zombie, catk).contains("+ radiants"), "Masse de l'aube : +2d6 radiants contre un mort-vivant")
	var scared := false
	for i in 40:
		_hit_line(s, cleric, zombie, catk)
		if zombie.has_cond("effraye"):
			scared = true
			break
	check(scared, "Masse de l'aube : le mort-vivant peut être effrayé")
	s.creatures.erase(zombie)
	# Familles visées
	var golem := s._spawn("armure_animee", _free_cells(s, fighter.pos, 3)[0])
	var drag := s._spawn("jeune_dragon_rouge", _free_cells(s, fighter.pos, 6)[0])
	check(golem.is_family("construct") and drag.is_family("dragon") and not orc.is_family("dragon") and not golem.is_family("undead"),
		"créatures artificielles et dragons reconnus")
	s.creatures.erase(golem)
	s.creatures.erase(drag)
	# Arc de la sentinelle : +2 au toucher, tir au contact sans désavantage
	rogue.equip_item(GameData.new_item("arc_long"))
	var plain: Dictionary = rogue.attacks()[1]
	rogue.equip_item(GameData.new_item("arc_de_la_sentinelle"))
	var sent: Dictionary = rogue.attacks()[1]
	check(int(sent["to_hit"]) == int(plain["to_hit"]) + 2 and sent["close_shot"] and not plain["close_shot"], "Arc de la sentinelle : +2 au toucher, tir au contact")
	# Harnois d'adamantium : un coup critique devient un coup normal
	fighter.equip_item(GameData.new_item("harnois"))
	var plate_ac := fighter.ac()
	fighter.equip_item(GameData.new_item("harnois_d_adamantium"))
	check(fighter.ac() == plate_ac, "Harnois d'adamantium : CA du harnois (%d)" % fighter.ac())
	fighter.hp = 999
	fighter.max_hp = 999
	fighter.conditions["paralyse"] = {"rounds": 9}
	var line := ""
	for i in 40:
		orc.action_used = false
		orc.attacks_left = 0
		var before := fighter.hp
		var n := s.log_lines.size()
		s._perform_attack(orc, fighter, s._melee_attack(orc))
		if fighter.hp < before:
			line = "\n".join(s.log_lines.slice(n))
			break
	check(line.contains("annule le critique") and not line.contains("CRITIQUE"), "Harnois d'adamantium : pas de critique (%s)" % line.left(160))
	fighter.conditions.erase("paralyse")
	# Amulette de cicatrisation : stabilisé sans jet contre la mort
	cleric.equip_item(GameData.new_item("amulette_de_cicatrisation"))
	cleric.hp = 3
	s._damage(cleric, 4)
	check(cleric.is_down() and cleric.stable, "Amulette de cicatrisation : stabilisé en tombant")
	s._damage(cleric, 2)
	check(not cleric.stable and cleric.death_failures == 1, "un coup reçu à terre compte comme un échec")
	s._death_save(cleric)
	check(cleric.stable and cleric.death_failures == 1, "Amulette de cicatrisation : restabilisé sans jet")
	cleric.hp = cleric.max_hp
	cleric.stable = false
	cleric.death_failures = 0
	# Anneau de vigilance : +5 à l'initiative
	s.dice.rng.seed = 77
	var ini := s._roll_initiative(wizard)
	wizard.equip_item(GameData.new_item("anneau_de_vigilance"))
	s.dice.rng.seed = 77
	check(s._roll_initiative(wizard) == ini + 5, "Anneau de vigilance : +5 à l'initiative")
	# Cape des braises : qui frappe le porteur au contact se brûle
	rogue.equip_item(GameData.new_item("cape_des_braises"))
	rogue.hp = 999
	rogue.max_hp = 999
	orc.pos = _free_cells(s, rogue.pos, 1)[0]
	var burned := false
	for i in 40:
		orc.action_used = false
		orc.attacks_left = 0
		var hp0 := orc.hp
		var before := rogue.hp
		s._perform_attack(orc, rogue, s._melee_attack(orc))
		if rogue.hp < before:
			burned = orc.hp < hp0
			break
	check(burned, "Cape des braises : l'orc qui touche se brûle")
	# Un seul exemplaire : ni à la guilde, ni dans le sac, ni porté
	s.depth = 1
	check(s.free_uniques().is_empty(), "aucun objet unique avant la profondeur 3")
	s.depth = 5
	var free := s.free_uniques()
	check(free.size() == 2 and free.has("fleau_des_dragons") and free.has("brise_rouages"), "les objets portés ne sont plus libres (%s)" % [free])
	s.owned_uniques = ["fleau_des_dragons"]
	check(s.free_uniques() == ["brise_rouages"], "ni à la guilde (%s)" % [s.free_uniques()])
	var last := s._random_unique(1.0)
	check(last.get("id", "") == "brise_rouages", "objet unique tiré quand il en reste un")
	s.loot.append(last)
	check(s.free_uniques().is_empty() and s._random_unique(1.0).is_empty(), "ni dans le sac : plus aucun objet unique à trouver")
	for i in 300:
		check(not GameData.is_unique(s._random_item(true)), "jamais d'objet unique dans le butin ordinaire")
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(restored.owned_uniques == ["fleau_des_dragons"], "objets uniques de la guilde sauvegardés")
	var g := Guild.new()
	g.stash.append(GameData.new_item("langue_de_feu"))
	g.stash.append(GameData.new_item("epee_longue", 1))
	check(g.unique_ids() == ["langue_de_feu"], "la guilde connaît ses objets uniques")
	check(GameData.item_value(GameData.new_item("langue_de_feu")) / 2 == 2500, "un objet unique se revend à moitié prix")


## Attaque jusqu'à toucher (cible à PV élevés) et retourne les lignes de journal du coup.
func _hit_line(s: GameState, att: Creature, tgt: Creature, atk: Dictionary) -> String:
	for i in 60:
		att.action_used = false
		att.attacks_left = 0
		var before := tgt.hp
		var n := s.log_lines.size()
		s._perform_attack(att, tgt, atk)
		if tgt.hp < before:
			return "\n".join(s.log_lines.slice(n))
	return ""


func _test_guild_buildings() -> void:
	print("- Bâtiments de la guilde")
	var g := Guild.new()
	g.gold = 5000
	check(g.build("chateau") != "" and g.buildings.is_empty(), "bâtiment inconnu refusé")
	# Forge : +1, +2, +3 sur une arme, une armure ou un bouclier du coffre
	g.stash.append(GameData.new_item("epee_longue"))
	check(g.forge(0) != "" and int(g.stash[0]["bonus"]) == 0, "pas de forge sans l'avoir construite")
	check(g.build("forge") == "" and g.has_building("forge") and g.gold == 4500, "forge construite (500 po)")
	check(g.build("forge") != "" and g.gold == 4500, "on ne construit pas deux fois la forge")
	check(Guild.forge_cost(g.stash[0]) == 500 and g.forge(0) == "" and int(g.stash[0]["bonus"]) == 1 and g.gold == 4000, "forge : épée longue +1 pour 500 po")
	check(g.forge(0) == "" and g.forge(0) == "" and int(g.stash[0]["bonus"]) == 3 and g.gold == 1500, "forge : +2 pour 1000 po, +3 pour 1500 po")
	check(g.forge(0) != "" and int(g.stash[0]["bonus"]) == 3 and g.gold == 1500, "forge : pas au-delà de +3")
	check(Guild.forge_reason(GameData.new_item("bouclier")) == "" and Guild.forge_reason(GameData.new_item("armure_cuir")) == "", "la forge travaille boucliers et armures")
	check(Guild.forge_reason(GameData.new_item("anneau_protection")) != "" and Guild.forge_reason(GameData.new_item("langue_de_feu")) != "",
		"ni anneau ni objet unique à la forge")
	g.gold = 100
	g.stash.append(GameData.new_item("bouclier"))
	check(g.forge(1) != "" and int(g.stash[1]["bonus"]) == 0 and g.gold == 100, "forge : pas assez d'or")
	# Temple : 200 po par niveau du héros
	g.gold = 5000
	var leveler := GameState.new()
	var vet := Creature.make_hero("Vétéran", "humain", "guerrier", GameData.assign_scores("guerrier", GameData.STANDARD_ARRAY))
	leveler.gain_xp(vet, GameData.XP_THRESHOLDS[4])
	g.recruit(vet)
	var fallen := Creature.make_hero("Défunt", "nain", "clerc", GameData.assign_scores("clerc", GameData.STANDARD_ARRAY))
	leveler.gain_xp(fallen, GameData.XP_THRESHOLDS[2])
	g.recruit(fallen)
	fallen.dead = true
	fallen.hp = 0
	check(g.raise_dead(fallen.uid) != "" and fallen.dead, "pas de résurrection sans temple")
	check(g.build("temple") == "" and g.gold == 4250, "temple construit (750 po)")
	check(Guild.raise_cost(fallen) == 600 and g.raise_dead(fallen.uid) == "" and not fallen.dead and fallen.hp == fallen.max_hp and g.gold == 3650,
		"temple : héros de niveau 3 ressuscité pour 600 po")
	check(g.raise_dead(fallen.uid) != "" and g.gold == 3650, "on ne ressuscite pas un vivant")
	# Bibliothèque : 1 po pour 2 PX, jusqu'au niveau du meilleur héros moins 1
	var rookie := Creature.make_hero("Recrue", "elfe", "magicien", GameData.assign_scores("magicien", GameData.STANDARD_ARRAY))
	g.recruit(rookie)
	check(g.study(rookie.uid) != "" and rookie.level == 1, "pas d'étude sans bibliothèque")
	check(g.build("bibliotheque") == "" and g.gold == 3150, "bibliothèque construite (500 po)")
	check(g.study_cap() == 4, "on étudie jusqu'au niveau du meilleur héros moins 1 (%d)" % g.study_cap())
	var hp1 := rookie.max_hp
	check(Guild.study_cost(rookie) == 150 and g.study(rookie.uid) == "" and rookie.level == 2 and rookie.xp == 300 and g.gold == 3000 and rookie.max_hp > hp1,
		"bibliothèque : niveau 2 pour 150 po (%d po, niveau %d)" % [g.gold, rookie.level])
	check(rookie.hp == rookie.max_hp and rookie.slots == rookie.slots_max, "PV et réserve de sorts pleins après l'étude")
	check(g.study(rookie.uid) == "" and rookie.level == 3 and g.gold == 2700, "bibliothèque : niveau 3 pour 300 po")
	check(g.study(rookie.uid) == "" and rookie.level == 4, "bibliothèque : niveau 4")
	check(g.study_reason(rookie) != "" and g.study(rookie.uid) != "" and rookie.level == 4, "pas au-delà du meilleur héros moins 1")
	check(g.study_reason(vet) != "", "le meilleur héros n'apprend rien dans les livres")
	vet.dead = true
	check(g.study_cap() == 3 and g.study_reason(vet) != "", "un mort n'étudie pas, et ne compte plus comme le meilleur héros")
	# Sauvegarde
	var back := Guild.from_dict(str_to_var(var_to_str(g.to_dict())))
	check(back.buildings == ["forge", "temple", "bibliotheque"] and int(back.stash[0]["bonus"]) == 3, "bâtiments et objets forgés sauvegardés")
	var old := g.to_dict()
	old.erase("buildings")
	check(Guild.from_dict(old).buildings.is_empty(), "guilde d'avant les bâtiments : aucun bâtiment")


func _test_contracts() -> void:
	print("- Contrats de la guilde")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 30:
		var board := Contracts.generate(rng, 1 + i % 12, 0)
		var kinds := {}
		for c in board:
			kinds[c["kind"]] = true
			check(Contracts.goal(c) != "" and Contracts.title(c) != "" and not c["unique"], "contrat décrit, sans objet unique sans renommée")
			if c["kind"] == "chasse":
				check(c["theme"] == Contracts.HUNTS[c["family"]]["theme"], "chasse : thème imposé")
			if c["kind"] in ["sauvetage", "relique"]:
				check(int(c["floor"]) >= 2 and int(c["floor"]) < GameData.FLOORS, "étage du contrat entre 2 et %d" % (GameData.FLOORS - 1))
		check(board.size() == Contracts.BOARD_SIZE and kinds.size() == Contracts.BOARD_SIZE, "tableau de 3 contrats différents")
	for i in 20:
		check(not Contracts.generate(rng, 15, 0).any(func(c): return c["kind"] == "chasse"), "pas de chasse au niveau 15")
		check(Contracts.generate(rng, 5, 3).filter(func(c): return c["unique"]).size() == 1, "renommée 3 : un contrat promet un objet unique")
	var march := {"kind": "marche", "theme": "", "unique": false}
	check(Contracts.prime(march, 5, 0) == 400 and Contracts.prime(march, 5, 5) == 600 and Contracts.prime(march, 5, 25) == 800, "prime : 80 po × profondeur, +10 % par point de renommée (plafond +100 %)")
	check(Contracts.final_depth(3) == GameData.FLOORS and Contracts.final_depth(9) == 9 and Contracts.final_depth(40) == GameData.MAX_DEPTH, "profondeur du dernier étage")
	# Chasse : thème imposé, morts-vivants comptés
	var s := GameState.new()
	s.setup_new_game(_leveled_party(3), 41, 3, "normal", "", {"kind": "chasse", "family": "undead", "count": 2, "theme": "crypte", "unique": false, "prime": 100})
	check(s.theme == "crypte" and int(s.contract["kills"]) == 0 and "Contrat" in "\n".join(s.log_lines), "chasse : crypte imposée, contrat annoncé")
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cell: Vector2i = _free_cells(s, s.heroes()[0].pos, 3)[0]
	s._kill_monster(s._spawn("zombie", cell))
	s._kill_monster(s._spawn("orc", cell))
	check(int(s.contract["kills"]) == 1 and not s.contract_done() and "1 / 2 morts-vivants" in s.contract_progress(), "chasse : seul le mort-vivant compte (%s)" % s.contract_progress())
	s._kill_monster(s._spawn("squelette", cell))
	check(s.contract_done() and "Objectif du contrat rempli" in s.log_lines[-1], "chasse : objectif rempli")
	var back := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(back.contract["kind"] == "chasse" and int(back.contract["kills"]) == 2 and back.contract_done(), "contrat sauvegardé avec la partie")
	# Sauvetage : prisonnier garanti à l'étage du contrat
	var resc := {"kind": "sauvetage", "theme": "", "floor": 2, "unique": false, "prime": 100}
	for seed in [3, 8, 13]:
		s = GameState.new()
		s.setup_new_game(_leveled_party(2), seed, 3, "normal", "", resc)
		s.floor_num = 2
		s.build_floor()
		var pris: Array = s.events.filter(func(e): return e["kind"] == "prisonnier")
		check(pris.size() == 1, "sauvetage : prisonnier à l'étage 2 (graine %d)" % seed)
		if pris.is_empty():
			continue
		s._free_prisoner(pris[0], s.heroes()[0], "briser")
		check(s.contract["rescued"] and s.contract_done(), "sauvetage : prisonnier libéré, objectif rempli")
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 4, 3, "normal", "", resc)
	s.floor_num = 2
	s.build_floor()
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE
	s.leader().pos = s.dungeon.stairs
	check(s._act_descend() and s.floor_num == 3 and s.contract["broken"] and not s.contract_done() and "rompu" in s.contract_progress(),
		"sauvetage : quitter l'étage sans le prisonnier rompt le contrat")
	# Relique : dans un coffre de l'étage du contrat
	for seed in [5, 9, 21]:
		s = GameState.new()
		s.setup_new_game(_leveled_party(2), seed, 3, "normal", "", {"kind": "relique", "theme": "", "floor": 3, "unique": false, "prime": 100})
		check(not s.chests.any(func(c): return c.get("relic", false)), "étage 1 : pas de relique")
		s.floor_num = 3
		s.build_floor()
		var relics: Array = s.chests.filter(func(c): return c.get("relic", false))
		check(relics.size() == 1, "relique : un coffre à l'étage 3 (graine %d)" % seed)
		if relics.is_empty():
			continue
		s.creatures = s.creatures.filter(func(c): return c.is_hero)
		var h: Creature = s.heroes()[0]
		s.traps.clear()
		h.pos = relics[0]["pos"]
		s._after_hero_moved(h)
		check(s.contract["relic"] and s.contract_done(), "relique trouvée en ouvrant le coffre")
	# Marche forcée : se reposer rompt le contrat
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 6, 3, "normal", "", march.merged({"prime": 100}))
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE
	s.boss_killed = true
	check(s.contract_done(), "marche forcée : seigneur vaincu sans repos")
	s.boss_killed = false
	s._act_rest()
	s.boss_killed = true
	check(s.contract["broken"] and not s.contract_done(), "marche forcée : le repos rompt le contrat")
	# Purge : aucun héros mort à la fin
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 7, 3, "normal", "", {"kind": "purge", "theme": "caverne", "unique": false, "prime": 100})
	s.boss_killed = true
	check(s.theme == "caverne" and s.contract_done(), "purge : thème imposé, seigneur vaincu sans perte")
	s.heroes()[1].dead = true
	check(not s.contract_done() and "à ramener à la vie" in s.contract_progress(), "purge : un héros mort fait échouer le contrat")
	# Expédition libre : pas de contrat
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 7)
	check(s.contract.is_empty() and s.contract_progress() == "" and not s.contract_done(), "expédition libre : aucun contrat")
	# Seigneur vaincu avant l'objectif : l'expédition continue, avec ce qu'il reste à faire
	var hunt := {"kind": "chasse", "family": "undead", "count": 2, "theme": "crypte", "unique": false, "prime": 100}
	s = GameState.new()
	s.setup_new_game(_leveled_party(3), 41, 3, "normal", "", hunt)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	cell = _free_cells(s, s.heroes()[0].pos, 3)[0]
	var lord := s._spawn("ogre", cell)
	lord.boss = true
	s.mode = GameState.COMBAT
	s._kill_monster(lord)
	s._end_combat()
	check(s.boss_killed and not s.victory and s.objective_pending() and s.can_return_home() and "il reste 2 morts-vivants à abattre" in "\n".join(s.log_lines.slice(-3)),
		"chasse : seigneur vaincu trop tôt, l'expédition continue et dit quoi faire")
	check(AutoPlayer.next_action(s) == {"type": "return_home"}, "le joueur automatique rentre quand l'objectif reste à finir")
	var loot_n := s.loot.size()
	s.mode = GameState.COMBAT
	s._kill_monster(s._spawn("zombie", cell))
	s._end_combat()
	check(not s.victory and s.loot.size() == loot_n, "chasse : un seul trésor du seigneur, toujours en cours")
	var back2 := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(back2.boss_looted and back2.objective_pending(), "seigneur vaincu, objectif à finir : sauvegardé avec la partie")
	s.mode = GameState.COMBAT
	s._kill_monster(s._spawn("squelette", cell))
	s._end_combat()
	check(s.victory and s.contract_done() and "Victoire" in "\n".join(s.log_lines.slice(-2)), "chasse : objectif rempli après le seigneur, victoire")
	s = GameState.new()
	s.setup_new_game(_leveled_party(3), 41, 3, "normal", "", hunt)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	lord = s._spawn("ogre", cell)
	lord.boss = true
	s.mode = GameState.COMBAT
	s._kill_monster(lord)
	s._end_combat()
	check(s.apply_action({"type": "return_home"}) and s.victory and not s.contract_done() and "objectif manqué" in s.log_lines[-1],
		"« Rentrer à la guilde » : fin de l'expédition, objectif manqué")
	check(not s.can_return_home() and not s.apply_action({"type": "return_home"}), "on ne rentre qu'une fois")
	# Purge : héros mort quand le seigneur tombe, le ramener à la vie remplit l'objectif
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 7, 3, "normal", "", {"kind": "purge", "theme": "caverne", "unique": false, "prime": 100})
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var fallen: Creature = s.heroes()[1]
	fallen.dead = true
	fallen.hp = 0
	lord = s._spawn("ogre", _free_cells(s, s.heroes()[0].pos, 3)[0])
	lord.boss = true
	s.mode = GameState.COMBAT
	s._kill_monster(lord)
	s._end_combat()
	check(not s.victory and s.objective_pending() and ("ramenez %s à la vie" % fallen.name) in "\n".join(s.log_lines.slice(-3)), "purge : seigneur vaincu, héros à ramener à la vie")
	fallen.dead = false
	fallen.hp = 1
	s.apply_action({"type": "search"})
	check(s.victory and s.contract_done(), "purge : héros ramené à la vie, victoire")
	# Objectif déjà manqué : le seigneur termine l'expédition, sans « Victoire »
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 4, 3, "normal", "", resc)
	s.floor_num = 2
	s.build_floor()
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE
	s.leader().pos = s.dungeon.stairs
	check("prisonnier" in s.objective_warning("descend") and s.objective_warning("descend").ends_with("Le contrat sera rompu.") and s.objective_warning("rest") == "",
		"avertissement avant de quitter l'étage sans le prisonnier")
	s.contract["campaign"] = "lanterne_noire"
	check(s.objective_warning("descend").ends_with("Le chapitre sera manqué."), "avertissement de campagne : chapitre manqué")
	s.contract.erase("campaign")
	s._act_descend()
	check(s.objective_warning("descend") == "", "plus d'avertissement une fois le contrat rompu")
	lord = s._spawn("ogre", _free_cells(s, s.heroes()[0].pos, 3)[0])
	lord.boss = true
	s.mode = GameState.COMBAT
	s._kill_monster(lord)
	s._end_combat()
	check(s.victory and not s.contract_done() and "objectif manqué" in s.log_lines[-1] and not ("Victoire" in s.log_lines[-1]),
		"objectif déjà manqué : retour à la guilde à la mort du seigneur, sans « Victoire »")
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 4, 3, "normal", "", {"kind": "relique", "theme": "", "floor": 1, "unique": false, "prime": 100})
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE
	s.leader().pos = s.dungeon.stairs
	check("relique" in s.objective_warning("descend"), "avertissement avant de quitter l'étage sans la relique")
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 6, 3, "normal", "", march.merged({"prime": 100}))
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE
	check("marche forcée" in s.objective_warning("rest") and s.objective_warning("descend") == "", "avertissement avant de dresser le camp en marche forcée")
	# Guilde : tableau, renommée, sauvegarde
	var g := Guild.new()
	check(g.board().size() == Contracts.BOARD_SIZE and g.renown == 0, "tableau créé pour une guilde neuve")
	g.renown = 4
	var gb := Guild.from_dict(str_to_var(var_to_str(g.to_dict())))
	check(gb.renown == 4 and gb.contracts == g.contracts, "renommée et tableau sauvegardés")
	check(not Contracts.gives_renown("facile") and Contracts.gives_renown("normal") and Contracts.gives_renown("difficile"), "pas de renommée en difficulté facile")


func _test_campaign() -> void:
	print("- Campagne")
	var chs := Campaign.chapters()
	check(chs.size() >= 4 and Campaign.data()["name"] != "" and Campaign.data()["pitch"] != "", "campagne décrite, au moins 4 chapitres")
	for i in chs.size():
		var ch: Dictionary = chs[i]
		var tag := "chapitre %d" % (i + 1)
		check(GameData.THEMES.has(ch["theme"]) and GameData.MONSTERS.has(ch["boss"]) and Contracts.KINDS.has(ch["kind"]), "%s : thème, seigneur et objectif connus" % tag)
		check(int(ch["floors"]) >= 2 and int(ch["floors"]) <= 10 and int(ch["min_depth"]) >= int(ch["floors"]) and int(ch["level"]) >= 1, "%s : de 2 à 10 étages, profondeur minimale cohérente" % tag)
		for k in ["title", "boss_title", "goal", "intro", "outro"]:
			check(str(ch[k]) != "", "%s : texte %s" % [tag, k])
		if ch["kind"] in ["sauvetage", "relique"]:
			check(int(ch["floor"]) >= 2 and int(ch["floor"]) < int(ch["floors"]), "%s : étage de l'objectif avant le dernier" % tag)
		check(i == 0 or int(ch["level"]) > int(chs[i - 1]["level"]), "%s : niveau conseillé croissant" % tag)
	var c1 := Campaign.chapter_contract(0)
	check(c1["campaign"] == Campaign.DEFAULT and int(c1["chapter"]) == 0 and Contracts.title(c1) == "Chapitre 1 : La crypte profanée" and Contracts.goal(c1) == chs[0]["goal"], "contrat du chapitre 1")
	check(Campaign.chapter_contract(chs.size()).is_empty() and Campaign.chapter_contract(-1).is_empty(), "pas de chapitre hors de la campagne")
	check(Contracts.prime(c1, 3, 0) == int(chs[0]["rate"]) * 3 and Contracts.prime(c1, 3, 5) == roundi(int(chs[0]["rate"]) * 3 * 1.5), "prime du chapitre : son taux × profondeur, renommée comprise")
	check(Campaign.final_depth(c1, 1) == 3 and Campaign.final_depth(c1, 7) == 7, "profondeur du dernier étage d'un chapitre")
	# Chapitre 1 : crypte de 3 étages, Profanateur au dernier
	var s := GameState.new()
	s.setup_new_game(_leveled_party(1), 61, 3, "normal", "", c1)
	check(s.floors == 3 and s.theme == "crypte" and s.depth == 1, "chapitre 1 : 3 étages, crypte, profondeur 1 au départ")
	check(chs[0]["intro"] in "\n".join(s.log_lines) and "Chapitre 1" in s.contract_progress(), "chapitre 1 : texte d'ouverture et avancement")
	check(not s.contract_done() and "vaincre le Profanateur" in s.contract_progress(), "chapitre 1 : seigneur à vaincre (%s)" % s.contract_progress())
	s.floor_num = 3
	s.build_floor()
	var bosses: Array = s.creatures.filter(func(c): return c.boss)
	check(s.depth == 3 and bosses.size() == 1 and bosses[0].mtype == "necrophage" and "le Profanateur de la crypte" in bosses[0].name, "chapitre 1 : le Profanateur au dernier étage, profondeur 3 (%s)" % (bosses[0].name if not bosses.is_empty() else "aucun"))
	s.boss_killed = true
	check(s.contract_done() and "seigneur vaincu" in s.contract_progress(), "chapitre 1 : objectif rempli, seigneur vaincu")
	var back := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(back.floors == 3 and back.contract["campaign"] == Campaign.DEFAULT, "nombre d'étages et chapitre sauvegardés avec la partie")
	# Groupe bien plus fort que conseillé : le seigneur ordinaire de la profondeur, s'il est plus redoutable
	check(Campaign.boss_kind(c1, 3) == "necrophage" and Campaign.boss_kind(c1, 12) == GameData.DEPTH_BOSS[12], "seigneur du chapitre, ou plus redoutable selon la profondeur")
	s = GameState.new()
	s.setup_new_game(_leveled_party(12), 62, 3, "normal", "", c1)
	s.floor_num = 3
	s.build_floor()
	bosses = s.creatures.filter(func(c): return c.boss)
	check(bosses.size() == 1 and bosses[0].mtype == GameData.DEPTH_BOSS[s.depth] and "le Profanateur de la crypte" in bosses[0].name, "groupe de niveau 12 : seigneur de la profondeur %d, titre du chapitre" % s.depth)
	# Chapitre 4 : profondeur minimale même pour un groupe faible
	var c4 := Campaign.chapter_contract(3)
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 63, 3, "normal", "", c4)
	check(s.floors == int(chs[3]["floors"]) and s.depth == int(chs[3]["min_depth"]) - int(chs[3]["floors"]) + 1, "chapitre 4 : premier étage à la profondeur minimale (%d)" % s.depth)
	# Expédition libre : 5 étages
	s = GameState.new()
	s.setup_new_game(_leveled_party(2), 64)
	check(s.floors == GameData.FLOORS, "expédition libre : %d étages" % GameData.FLOORS)
	# Guilde : avancement sauvegardé, campagne terminée
	var g := Guild.new()
	check(Campaign.done(g) == 0 and Campaign.next_index(g) == 0, "guilde neuve : chapitre 1 à jouer")
	check(not Campaign.started(g) and g.campaigns.is_empty() and Campaign.id_of(g) == Campaign.DEFAULT, "guilde neuve : campagne pas commencée, la première choisie")
	g.campaigns = {Campaign.DEFAULT: {"done": 2}}
	var gb := Guild.from_dict(str_to_var(var_to_str(g.to_dict())))
	check(Campaign.done(gb) == 2 and Campaign.next_index(gb) == 2 and Campaign.started(gb), "avancement de la campagne sauvegardé")
	Campaign.progress(g)["done"] = chs.size()
	check(Campaign.next_index(g) == -1, "campagne terminée : plus de chapitre")
	var old := g.to_dict()
	old.erase("campaigns")
	old.erase("campaign_id")
	check(Guild.from_dict(old).campaigns.is_empty(), "guilde d'avant la campagne : aucun chapitre réussi")
	# Guilde d'avant les campagnes multiples : son avancement unique est repris sous l'id de sa campagne
	old["campaign"] = {"id": Campaign.DEFAULT, "done": 3, "choices": {"maelle": "guide"}, "attempts": 5, "fails": 1}
	var mig := Guild.from_dict(old)
	check(Campaign.id_of(mig) == Campaign.DEFAULT and Campaign.done(mig) == 3 and Campaign.choices_of(mig)["maelle"] == "guide" and int(Campaign.progress(mig)["fails"]) == 1 and not Campaign.progress(mig).has("id"), "ancienne sauvegarde : avancement de campagne repris")
	var mig2 := Guild.from_dict(str_to_var(var_to_str(mig.to_dict())))
	check(Campaign.done(mig2) == 3 and not mig2.to_dict().has("campaign"), "avancement repris, sauvegardé au nouveau format")
	mig.returned[3] = 1234.5
	var mig3 := Guild.from_dict(str_to_var(var_to_str(mig.to_dict())))
	check(mig3.returned.get(3) == 1234.5 and Guild.from_dict({}).returned.is_empty(), "date de retour des héros enregistrée avec la guilde")
	# Plusieurs campagnes : chacune son avancement ; une campagne inconnue revient à la première
	var g2 := Guild.new()
	g2.campaigns = {Campaign.DEFAULT: {"done": 1}, "autre": {"done": 4}}
	check(Campaign.done(g2) == 1 and Campaign.done(g2, "autre") == 4, "avancement rangé par campagne")
	g2.campaign_id = "inconnue"
	check(Campaign.id_of(g2) == Campaign.DEFAULT and Campaign.ids()[0] == Campaign.DEFAULT, "campagne inconnue : la première")


func _test_campaign_choices() -> void:
	print("- Campagne : choix, dernier chapitre, épilogue")
	var chs := Campaign.chapters()
	var cp := Campaign.data()
	var last: Dictionary = chs[chs.size() - 1]
	check(chs.size() == 5 and last["boss"] == "porte_nuit" and last.get("boss_fixed", false), "5 chapitres, le Porte-Nuit au dernier")
	check(GameData.MONSTERS.has("porte_nuit") and not GameData.DEPTH_BOSS.values().has("porte_nuit"), "Porte-Nuit : monstre propre à la campagne")
	for d in GameData.DEPTH_MONSTERS:
		check(not GameData.DEPTH_MONSTERS[d].has("porte_nuit"), "Porte-Nuit absent des rencontres de la profondeur %d" % d)
	for cho in cp["choices"]:
		check(int(cho["after"]) >= 0 and int(cho["after"]) < chs.size() - 1 and str(cho["question"]) != "" and (cho["options"] as Array).size() == 2, "choix %s décrit" % cho["id"])
		for o in cho["options"]:
			check(str(o["name"]) != "" and str(o["desc"]) != "" and str(o["epilogue"]) != "", "option %s.%s décrite" % [cho["id"], o["id"]])
	# Seigneur imposé : le Porte-Nuit même à la profondeur 20
	var c5 := Campaign.chapter_contract(4)
	check(Campaign.boss_kind(c5, 11) == "porte_nuit" and Campaign.boss_kind(c5, 20) == "porte_nuit", "dernier chapitre : toujours le Porte-Nuit")
	# Choix en attente : ils bloquent le chapitre suivant, dans l'ordre
	var g := Guild.new()
	g.campaigns = {Campaign.DEFAULT: {"done": 1}}
	check(Campaign.pending_choice(g).is_empty() and Campaign.available_index(g) == 1, "après le chapitre 1 : pas de choix")
	Campaign.progress(g)["done"] = 2
	check(Campaign.pending_choice(g)["id"] == "maelle" and Campaign.available_index(g) == -1 and Campaign.next_index(g) == 2, "après le chapitre 2 : choix de Maëlle avant le chapitre 3")
	check(Campaign.choose(g, "lanterne", "garder") == "" and Campaign.choose(g, "maelle", "rien") == "", "choix hors de propos refusé")
	var gold0 := g.gold
	var txt := Campaign.choose(g, "maelle", "villages")
	check(g.gold == gold0 + 500 and "500 po" in txt and Campaign.choices_of(g)["maelle"] == "villages", "Maëlle prévient les villages : 500 po")
	check(Campaign.pending_choice(g).is_empty() and Campaign.available_index(g) == 2, "choix fait : chapitre 3 disponible")
	check(Campaign.choose(g, "maelle", "guide") == "", "un choix ne se refait pas")
	# Guilde qui avait déjà fini les 4 chapitres avant les choix : les trois choix, dans l'ordre
	g = Guild.new()
	g.campaigns = {Campaign.DEFAULT: {"done": 4}}
	var order: Array = []
	for o in ["guide", "nains", "poursuivre"]:
		var cho := Campaign.pending_choice(g)
		order.append(cho.get("id", ""))
		Campaign.choose(g, cho["id"], o)
	check(order == ["maelle", "lanterne", "faille"] and Campaign.available_index(g) == 4, "choix rattrapés dans l'ordre (%s)" % [order])
	check(g.stash.size() == 1 and GameData.ITEMS[g.stash[0]["id"]].get("unique", false), "Lanterne rendue aux nains : un objet unique au coffre")
	# Effets sur les contrats de chapitre
	var made := {"maelle": "guide", "lanterne": "garder", "faille": "poursuivre"}
	check(not Campaign.chapter_contract(1, Campaign.DEFAULT, made).has("scout") and Campaign.chapter_contract(2, Campaign.DEFAULT, made).get("scout", false), "Maëlle guide la guilde à partir du chapitre 3")
	var cf := Campaign.chapter_contract(4, Campaign.DEFAULT, made)
	check(cf["kind"] == "marche" and int(cf["floors"]) == 5 and float(cf["boss_hp"]) == 0.75 and cf.get("boss_weak", false) and cf.get("scout", false), "poursuite : 5 étages sans repos, Porte-Nuit affaibli")
	check(Contracts.goal(cf).begins_with("Rattraper Morvan") and Campaign.effects(cf).size() == 3, "objectif réécrit et effets listés (%s)" % [Campaign.effects(cf)])
	var cp5 := Campaign.chapter_contract(4, Campaign.DEFAULT, {"lanterne": "nains", "faille": "preparer"})
	check(cp5["kind"] == "seigneur" and int(cp5["floors"]) == 7 and int(cp5["potions"]) == 3 and not cp5.has("boss_weak"), "assaut préparé : 7 étages, 3 potions")
	# En jeu : potions, escalier repéré, Porte-Nuit affaibli et nommé
	var s := GameState.new()
	s.setup_new_game(_leveled_party(10), 71, 3, "normal", "", cp5)
	check(s.potions == 6 and s.floors == 7, "assaut préparé : 3 + 3 potions, 7 étages")
	s = GameState.new()
	s.setup_new_game(_leveled_party(10), 72, 3, "normal", "", cf)
	check(s.floors == 5 and s.dungeon.is_explored(s.dungeon.stairs), "poursuite : 5 étages, escalier repéré dès l'arrivée")
	s.floor_num = 5
	s.build_floor()
	var bosses: Array = s.creatures.filter(func(c): return c.boss)
	var ref := GameState.new()
	ref.setup_new_game(_leveled_party(10), 72, 3, "normal", "", Campaign.chapter_contract(4))
	ref.floor_num = 7
	ref.build_floor()
	var rb: Array = ref.creatures.filter(func(c): return c.boss)
	check(bosses.size() == 1 and bosses[0].name == "Le Porte-Nuit" and not bosses[0].traits.has("regen") and not bosses[0].traits.has("frightful"), "Porte-Nuit nommé, sans régénération ni présence terrifiante")
	check(rb.size() == 1 and rb[0].traits.has("regen") and rb[0].traits.has("frightful") and GameData.MONSTERS["porte_nuit"]["traits"].has("regen"), "sans la Lanterne : régénération et présence terrifiante (données intactes)")
	# PV tirés aux dés (14d10+42), × 1,5 pour 4 héros : au plus 273, au plus 204 aux trois quarts
	check(bosses[0].max_hp <= 204 and rb[0].max_hp >= 84, "poursuite : Porte-Nuit aux trois quarts de ses PV (%d, contre %d)" % [bosses[0].max_hp, rb[0].max_hp])
	s.creatures.erase(bosses[0])
	s.boss_killed = true
	check(s.contract_done(), "poursuite : objectif rempli, Porte-Nuit vaincu")
	# Épilogue et nouvelle partie
	var ep := Campaign.epilogue(g)
	check(cp["epilogue_start"] in ep and "première éclaireuse" in ep and "nains de Durnheim" in ep and "enchaîné" in ep, "épilogue selon les choix")
	Campaign.progress(g)["done"] = chs.size()
	check(Campaign.finished(g) and Campaign.next_index(g) == -1, "campagne terminée")
	Campaign.restart(g)
	check(Campaign.done(g) == 0 and Campaign.choices_of(g).is_empty() and int(Campaign.progress(g)["runs"]) == 1, "campagne recommencée : chapitre 1, choix à refaire")
	var gb := Guild.from_dict(str_to_var(var_to_str(g.to_dict())))
	check(int(Campaign.progress(gb)["runs"]) == 1, "campagne recommencée sauvegardée")


func _test_achievements() -> void:
	print("- Statistiques et succès")
	var ids := {}
	for a in Achievements.LIST:
		ids[a["id"]] = true
		check(int(a["target"]) > 0 and a["name"] != "" and a["desc"] != "", "succès décrit : %s" % a["id"])
		check(Achievements.STATS.has(a["stat"]) or a["stat"] in ["max_level", "uniques", "buildings"], "statistique connue : %s" % a["stat"])
	check(ids.size() == Achievements.LIST.size(), "identifiants de succès uniques")
	# Statistiques de l'expédition
	var party := _leveled_party(5)
	var s := GameState.new()
	s.setup_new_game(party, 51)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	check(s.stats == {"kills": 0, "bosses": 0, "dragons": 0, "downs": 0, "rests": 0}, "statistiques à zéro au départ")
	var cell: Vector2i = _free_cells(s, party[0].pos, 3)[0]
	s._kill_monster(s._spawn("orc", cell))
	var boss := s._spawn("jeune_dragon_rouge", cell)
	boss.boss = true
	s._kill_monster(boss)
	check(int(s.stats["kills"]) == 2 and int(s.stats["bosses"]) == 1 and int(s.stats["dragons"]) == 1, "monstres, seigneur et dragon comptés")
	party[1].hp = 3
	s._damage(party[1], 5)
	check(party[1].is_down() and int(s.stats["downs"]) == 1, "héros tombé à 0 PV compté")
	s.mode = GameState.EXPLORE
	s._act_rest()
	check(int(s.stats["rests"]) == 1, "repos compté")
	check(GameState.from_dict(str_to_var(var_to_str(s.to_dict()))).stats == s.stats, "statistiques sauvegardées avec la partie")
	# Guilde : cumul et succès
	var g := Guild.new()
	for h in party:
		g.recruit(h)
	var win := GameState.new()
	win.setup_new_game(_leveled_party(2), 52)
	win.victory = true
	win.depth = 7
	win.gold = 300
	win.stats["kills"] = 12
	var lines := g.record_expedition(win, 100, true)
	check(g.stat("expeditions") == 1 and g.stat("victories") == 1 and g.stat("kills") == 12 and g.stat("max_depth") == 7 and g.stat("gold") == 400 and g.stat("contracts") == 1,
		"victoire reportée dans les statistiques (%s)" % [g.stats])
	check(g.stat("flawless") == 1 and g.stat("no_rest") == 1 and g.stat("deaths") == 0, "victoire sans chute ni repos")
	var joined := "\n".join(lines)
	check(g.achievements.has("premiere_victoire") and g.achievements.has("sans_egratignure") and g.achievements.has("infatigables")
		and joined.contains("Succès débloqué : Premier trophée"), "succès débloqués au retour (%s)" % joined)
	check(not g.achievements.has("veterans") and not g.achievements.has("chasseurs"), "succès pas encore atteints")
	var lose := GameState.new()
	lose.setup_new_game(_leveled_party(2), 53)
	lose.game_over = true
	lose.depth = 3
	lose.gold = 999
	lose.stats["downs"] = 2
	check(g.record_expedition(lose).is_empty(), "défaite : aucun nouveau succès")
	check(g.stat("defeats") == 1 and g.stat("deaths") == 4 and g.stat("max_depth") == 7 and g.stat("gold") == 400 and g.stat("downs") == 2,
		"défaite : 4 héros perdus, pas d'or rapporté, profondeur maximale gardée")
	check(g.achievements.count("premiere_victoire") == 1, "un succès ne se débloque qu'une fois")
	# Succès calculés sur la guilde : niveau, objets uniques, bâtiments
	check(Achievements.value(g, "max_level") == 5 and Achievements.value(g, "buildings") == 0, "niveau maximal et bâtiments")
	g.buildings = ["forge", "temple", "bibliotheque"]
	g.stash.append(GameData.new_item("langue_de_feu"))
	g.stash.append(GameData.new_item("cape_des_braises"))
	g.stash.append(GameData.new_item("brise_rouages"))
	var got: Array = g.unlock_achievements().map(func(a): return a["id"])
	check(got.has("batisseurs") and got.has("collection") and not got.has("tresor"), "bâtisseurs et collectionneurs débloqués (%s)" % [got])
	var gb := Guild.from_dict(str_to_var(var_to_str(g.to_dict())))
	check(gb.stats == g.stats and gb.achievements == g.achievements, "statistiques et succès sauvegardés avec la guilde")
	check(Guild.from_dict({}).stats.is_empty() and Guild.from_dict({}).achievements.is_empty(), "guilde d'avant les succès : rien")


func _test_themes() -> void:
	print("- Thèmes de donjon")
	for k in GameData.MONSTERS:
		check(ResourceLoader.exists("res://assets/minis/%s.png" % k), "figurine du monstre %s" % k)
	for th in GameData.THEME_ORDER:
		check(Dungeon.STYLES.has(th) and GameData.THEMES[th].has("intro"), "thème %s complet" % th)
		for k in GameData.THEMES[th]["monsters"]:
			check(GameData.MONSTERS.has(k), "monstre du thème %s inconnu : %s" % [th, k])
		if th != "donjon":
			check(ResourceLoader.exists("res://assets/decor/sol_%s.png" % th), "texture de sol du thème %s" % th)
		# Étages : tout le sol est accessible depuis le départ, escalier compris
		for sd in 6:
			var rng := RandomNumberGenerator.new()
			rng.seed = 100 + sd
			var d := Dungeon.new()
			d.generate(rng, 48, 32, sd == 5, th)
			# les salles secrètes (C8) ne sont accessibles qu'une fois leur porte trouvée
			for sec in d.secrets:
				d.reveal_secret(sec)
			var reach := d.bfs_distances(d.start)
			var floor_cells := 0
			var cut := 0
			for y in d.height:
				for x in d.width:
					if d.is_floor(Vector2i(x, y)):
						floor_cells += 1
						if not reach.has(Vector2i(x, y)):
							cut += 1
			check(d.rooms.size() >= 6 and cut == 0 and floor_cells > 250, "étage %s n° %d : %d salles, %d cases de sol, %d hors d'atteinte" % [th, sd, d.rooms.size(), floor_cells, cut])
			check(sd == 5 or reach.has(d.stairs), "escalier accessible (%s n° %d)" % [th, sd])
			check(d.rooms.all(func(r): return not d.room_cells(r).is_empty()), "aucune salle vide (%s n° %d)" % [th, sd])
	# Tirage du thème à chaque expédition
	var seen := {}
	for sd in 40:
		var t := GameState.new()
		t.setup_new_game(_party(1), sd + 1)
		seen[t.theme] = true
	check(seen.size() == GameData.THEME_ORDER.size(), "les %d thèmes sont tirés au sort (%d vus)" % [GameData.THEME_ORDER.size(), seen.size()])
	# Monstres favoris : la crypte grouille de morts-vivants, spectres et momies n'apparaissent que là
	var share := {}
	for th in ["donjon", "crypte"]:
		var s := GameState.new()
		s.setup_new_game(_leveled_party(6), 21, 3, "normal", th)
		check(s.theme == th, "thème imposé : %s" % th)
		var undead := 0
		var total := 0
		var own := 0
		for i in 15:
			s.build_floor()
			for m in s.monsters():
				total += 1
				if m.traits.has("undead"):
					undead += 1
				if m.mtype == "spectre" or m.mtype == "momie":
					own += 1
		share[th] = float(undead) / maxi(1, total)
		check(own > 0 if th == "crypte" else own == 0, "spectres et momies : %d (%s)" % [own, th])
		check(GameState.from_dict(s.to_dict()).theme == th, "thème sauvegardé (%s)" % th)
	check(share["crypte"] > share["donjon"] + 0.15, "plus de morts-vivants dans la crypte (%.0f %% contre %.0f %%)" % [share["crypte"] * 100, share["donjon"] * 100])
	var cr := GameState.new()
	cr.setup_new_game(_party(1), 3, 3, "normal", "crypte")
	check(cr.theme_monsters(6).has("momie") and cr.theme_monsters(6).has("spectre") and not cr.theme_monsters(1).has("momie"), "monstres de la crypte selon la profondeur")


## Case libre au contact du chef (ni créature, ni coffre, ni piège), et la direction pour y aller.
func _free_step(s: GameState) -> Vector2i:
	var lead := s.leader()
	for d in GameState.DIRS:
		var p: Vector2i = lead.pos + d
		if s.can_step(lead.pos, d) and s.creature_at(p) == null and s.dungeon.get_tile(p) == Dungeon.FLOOR \
				and not s.chests.any(func(ch): return ch["pos"] == p):
			return d
	return Vector2i.ZERO


## Fin forcée d'un combat de test : plus de monstres, retour en exploration.
func _calm(s: GameState) -> void:
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.mode = GameState.EXPLORE


func _trap(p: Vector2i, kind: String, dc: int, found: bool) -> Dictionary:
	return {"pos": p, "kind": kind, "dc": dc, "found": found, "spent": false, "searched": false}


func _test_traps_secrets() -> void:
	print("- Pièges et portes secrètes")
	for k in GameData.TRAPS:
		check(ResourceLoader.exists("res://assets/decor/piege_%s.png" % k), "image du piège %s" % k)
	check(ResourceLoader.exists("res://assets/decor/porte_secrete.png"), "image de la porte secrète")
	# Salle secrète : coupée du reste et invisible tant que la porte n'est pas trouvée
	var with_secret := 0
	var floors := 0
	for th in GameData.THEME_ORDER:
		for sd in 5:
			floors += 1
			var rng := RandomNumberGenerator.new()
			rng.seed = 300 + sd
			var d := Dungeon.new()
			d.generate(rng, 48, 32, sd == 4, th)
			check(d.secrets.size() == d.secret_rooms.size() and d.secrets.size() <= 1, "une salle secrète par porte (%s n° %d)" % [th, sd])
			if d.secrets.is_empty():
				continue
			with_secret += 1
			var door: Vector2i = d.secrets[0]["pos"]
			var center: Vector2i = d._center(d.secret_rooms[0])
			var reach := d.bfs_distances(d.start)
			var hidden := {}
			for y in d.height:
				for x in d.width:
					if d.is_floor(Vector2i(x, y)) and not reach.has(Vector2i(x, y)):
						hidden[Vector2i(x, y)] = true
			check(d.get_tile(door) == Dungeon.WALL and hidden.has(center), "porte fermée : salle secrète hors d'atteinte (%s n° %d)" % [th, sd])
			var leak := 0
			for p in reach:
				if GameData.dist(p, door) <= 10:
					for q in d.fov(p, 9):
						if hidden.has(q):
							leak += 1
			check(leak == 0, "salle secrète invisible depuis l'étage (%s n° %d : %d cases vues)" % [th, sd, leak])
			d.reveal_secret(d.secrets[0])
			check(d.bfs_distances(d.start).has(center), "porte ouverte : salle secrète accessible (%s n° %d)" % [th, sd])
	check(with_secret >= floors * 3 / 4, "salle secrète sur la plupart des étages (%d/%d)" % [with_secret, floors])
	# Placement des pièges et du coffre caché
	var s := GameState.new()
	s.setup_new_game(_party(4), 41, 3, "normal", "donjon")
	var dist := s.dungeon.bfs_distances(s.dungeon.start)
	check(s.traps.size() >= 3 and s.traps.size() <= 5, "3 à 5 pièges par étage (%d)" % s.traps.size())
	var spread := true
	for t in s.traps:
		spread = spread and int(dist.get(t["pos"], 0)) >= 6 and not s.chests.any(func(ch): return ch["pos"] == t["pos"])
		spread = spread and s.traps.all(func(o): return o == t or GameData.dist(o["pos"], t["pos"]) > 2)
		spread = spread and int(GameData.TRAPS[t["kind"]]["min_depth"]) <= s.depth and not t["found"]
	check(spread, "pièges loin du départ, espacés, cachés, adaptés à la profondeur")
	check(s.chests.any(func(ch): return ch.get("secret", false)) == not s.dungeon.secrets.is_empty(), "coffre caché dans la salle secrète")
	# Un héros marche sur un piège caché
	var lead := s.leader()
	var d1 := _free_step(s)
	check(d1 != Vector2i.ZERO, "case libre près du départ")
	var trap := _trap(lead.pos + d1, "flammes", 30, false)
	s.traps = [trap]
	var alerts := s.alerts
	var hp_before := 0
	for h in s.heroes():
		hp_before += h.hp
	check(s.apply_action({"type": "move", "dir": d1}) and trap["spent"] and trap["found"], "piège caché déclenché en marchant dessus")
	var hp_after := 0
	for h in s.heroes():
		hp_after += h.hp
	check(hp_after < hp_before and s.alerts > alerts, "le piège blesse le groupe (%d -> %d PV) et arrête la marche" % [hp_before, hp_after])
	check(s.heroes().all(func(h): return not h.dead and h.hp >= 1), "hors combat, un héros tombé est relevé avec 1 PV")
	# Piège repéré : les héros refusent d'y marcher, les chemins le contournent
	lead = s.leader()
	var d2 := _free_step(s)
	var known := _trap(lead.pos + d2, "fosse", 12, true)
	s.traps = [known]
	var before := lead.pos
	check(not s.apply_action({"type": "move", "dir": d2}) and lead.pos == before and not known["spent"], "on ne marche pas sur un piège repéré")
	var path := s.find_path(lead.pos, lead.pos + d2 * 2, true, true)
	check(not path.has(lead.pos + d2), "le chemin cliqué contourne le piège repéré")
	# Désamorcer : réussite, échec sans conséquence, échec de 5 ou plus
	var xp_before: int = lead.xp
	known["dc"] = -50
	check(s.apply_action({"type": "disarm"}) and known["spent"] and known.get("disarmed", false) and lead.xp > xp_before, "piège désamorcé (et PX gagnés)")
	check(not s.apply_action({"type": "disarm"}), "plus rien à désamorcer")
	var hard := _trap(lead.pos + d2, "fosse", 80, true)
	s.traps = [hard]
	check(s.apply_action({"type": "disarm"}) and hard["spent"] and not hard.get("disarmed", false), "raté de 5 ou plus : le piège se déclenche")
	var rogue: Creature = s.heroes()[2]
	check(s.disarm_bonus(rogue) == rogue.mod("dex") + 2 * rogue.prof(), "expertise du roublard pour désamorcer")
	check(s.perception(s.heroes()[3]) == s.heroes()[3].mod("wis") + s.heroes()[3].prof() and s.perception(s.heroes()[0]) == s.heroes()[0].mod("wis"), "Perception : l'elfe la maîtrise, le guerrier nain non")
	# Perception passive et fouille
	lead = s.leader()
	var near := _trap(lead.pos + _free_step(s), "fosse", 5, false)
	var far_trap := _trap(lead.pos + _free_step(s), "fosse", 60, false)
	s.traps = [near]
	s.update_visibility()
	check(near["found"], "Perception passive : piège facile repéré")
	s.traps = [far_trap]
	s.update_visibility()
	check(not far_trap["found"], "Perception passive : piège difficile non repéré")
	check(s.apply_action({"type": "search"}) and far_trap["searched"] and not far_trap["found"], "fouille ratée (DD 60)")
	far_trap["dc"] = -50
	check(s.apply_action({"type": "search"}) and far_trap["found"], "on peut refouiller après un échec")
	_calm(s)
	# Une première fouille est sans risque ; refouiller fait du bruit et finit par attirer des monstres
	var quiet := true
	for i in 20:
		s.traps = [_trap(lead.pos + _free_step(s), "fosse", 60, false)]
		s.apply_action({"type": "search"})
		quiet = quiet and s.mode == GameState.EXPLORE
	check(quiet, "une première fouille n'attire jamais de monstres")
	var noisy := _trap(lead.pos + _free_step(s), "fosse", 60, false)
	noisy["searched"] = true
	s.traps = [noisy]
	var ambushed := false
	for i in 60:
		s.apply_action({"type": "search"})
		if s.mode == GameState.COMBAT:
			ambushed = not s.monsters().is_empty()
			break
	check(ambushed, "refouiller le même endroit peut attirer des monstres errants")
	_calm(s)
	if not s.dungeon.secrets.is_empty():
		var sd0: Dictionary = s.dungeon.secrets[0]
		var saved_pos := lead.pos
		var spot := Vector2i(-1, -1)
		for p in s.dungeon.bfs_distances(s.dungeon.start):
			if GameData.dist(p, sd0["pos"]) <= 3 and s.dungeon.line_clear(p, sd0["pos"]) and not s._occupied().has(p):
				spot = p
				break
		check(spot.x >= 0, "une case d'où fouiller la porte secrète")
		lead.pos = spot
		sd0["dc"] = 60
		s.apply_action({"type": "search"})
		_calm(s)
		check(sd0["searched"] and not sd0["found"], "porte secrète : fouille ratée")
		sd0["dc"] = -50
		s.apply_action({"type": "search"})
		check(sd0["found"] and s.dungeon.is_floor(sd0["pos"]), "porte secrète : trouvée en refouillant")
		_calm(s)
		lead.pos = saved_pos
		# referme la porte pour le test de Perception passive qui suit
		var dp: Vector2i = sd0["pos"]
		s.dungeon.tiles[dp.y * s.dungeon.width + dp.x] = Dungeon.WALL
		sd0["found"] = false
		sd0["searched"] = false
	if not s.dungeon.secrets.is_empty():
		var sd: Dictionary = s.dungeon.secrets[0]
		var door: Vector2i = sd["pos"]
		var outside := Vector2i(-1, -1)
		for dd in GameState.DIRS:
			if s.dungeon.bfs_distances(s.dungeon.start).has(door + dd):
				outside = door + dd
		sd["dc"] = 5
		lead.pos = outside
		s.update_visibility()
		check(sd["found"] and s.dungeon.is_floor(door), "porte secrète repérée en passant devant")
		check(s.dungeon.bfs_distances(s.dungeon.start).has(s.dungeon._center(s.dungeon.secret_rooms[0])), "la salle secrète s'ouvre")
	var loot_before := s.loot.size()
	s._loot(lead, true)
	check(s.loot.size() == loot_before + 1, "le coffre caché contient toujours un objet")
	# Les monstres ne déclenchent pas les pièges
	var m := s._spawn("gobelin", lead.pos + Vector2i(5, 5))
	var mt := _trap(m.pos, "fosse", 12, false)
	s.traps = [mt]
	s._check_trap(m)
	check(not mt["spent"], "un monstre ne déclenche pas de piège")
	# Sauvegarde
	var back := GameState.from_dict(s.to_dict())
	check(back.traps.size() == 1 and back.traps[0]["pos"] == mt["pos"] and back.dungeon.secrets.size() == s.dungeon.secrets.size(), "pièges et portes secrètes sauvegardés")
	# En combat : ni fouille ni désamorçage
	s.creatures.erase(m)
	var foe := s._spawn("gobelin", lead.pos + Vector2i(1, 0))
	foe.awake = true
	s.start_combat()
	check(not s.apply_action({"type": "search"}) and not s.apply_action({"type": "disarm"}), "pas de fouille ni de désamorçage en combat")


## Étage d'essai : un couloir horizontal (y = 5, x = 1 à 44) qui débouche sur une salle.
func _corridor_state() -> GameState:
	var s := GameState.new()
	s.setup_new_game(_party(4), 9)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	s.chests.clear()
	s.traps.clear()
	var d := Dungeon.new()
	d.tiles.resize(d.width * d.height)
	d.tiles.fill(Dungeon.WALL)
	d.explored.resize(d.width * d.height)
	d.explored.fill(1)
	for x in range(1, 45):
		d.tiles[5 * d.width + x] = Dungeon.FLOOR
	for y in range(8, 16):
		for x in range(10, 20):
			d.tiles[y * d.width + x] = Dungeon.FLOOR
	for y in range(5, 8):
		d.tiles[y * d.width + 12] = Dungeon.FLOOR
	d.rooms = [Rect2i(10, 8, 10, 8)]
	d.start = Vector2i(2, 5)
	s.dungeon = d
	s.mode = GameState.EXPLORE
	return s


func _test_follow() -> void:
	print("- Le groupe suit le chef hors combat")
	# Après un combat, l'ordre de marche est mélangé dans un couloir d'une case : le 2e est derrière.
	var s := _corridor_state()
	var hs := s.heroes()
	hs[0].pos = Vector2i(10, 5)
	hs[1].pos = Vector2i(7, 5)
	hs[2].pos = Vector2i(8, 5)
	hs[3].pos = Vector2i(9, 5)
	for i in 12:
		check(s.apply_action({"type": "move", "dir": Vector2i(1, 0)}), "le chef avance (%d)" % i)
	var lead_x: int = hs[0].pos.x
	for i in range(1, 4):
		check(lead_x - hs[i].pos.x <= 4 and hs[i].pos.x >= 10, "couloir : %s suit le chef (x %d, chef x %d)" % [hs[i].name, hs[i].pos.x, lead_x])
	# Groupe dispersé dans une salle : il se regroupe derrière le chef.
	s = _corridor_state()
	hs = s.heroes()
	hs[0].pos = Vector2i(12, 9)
	hs[1].pos = Vector2i(18, 14)
	hs[2].pos = Vector2i(11, 14)
	hs[3].pos = Vector2i(17, 9)
	for dir in [Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(-1, 0), Vector2i(-1, 0)]:
		check(s.apply_action({"type": "move", "dir": dir}), "le chef sort de la salle")
	for i in range(1, 4):
		check(GameData.dist(hs[i].pos, hs[0].pos) <= 5, "salle : %s a rejoint le chef (%s, chef %s)" % [hs[i].name, hs[i].pos, hs[0].pos])
	var cells := {}
	for h in hs:
		cells[h.pos] = true
	check(cells.size() == 4, "jamais deux héros sur la même case")
	# En combat, un allié inconscient dans un couloir ne bloque pas le passage : on échange de place.
	s = _corridor_state()
	hs = s.heroes()
	for i in hs.size():
		hs[i].pos = Vector2i(8 - i, 5)
	hs[1].hp = 0
	var foe := s._spawn("kobold", Vector2i(20, 5))
	foe.awake = true
	s.start_combat()
	s.turn_index = s.order.find(hs[2].id)
	hs[2].moves_left = 6
	var down_pos: Vector2i = hs[1].pos
	check(s.find_path(hs[2].pos, Vector2i(10, 5), false, true, hs[2].team).size() == 4, "le chemin traverse l'allié inconscient")
	check(s.apply_action({"type": "move", "dir": Vector2i(1, 0)}) and hs[2].pos == down_pos and hs[1].pos == Vector2i(6, 5), "on enjambe un allié inconscient (échange de place)")
	# Couloir d'une case : monstre, allié inconscient, puis le héros actif. Le héros s'approche en
	# enjambant l'allié pour frapper au contact.
	s = _corridor_state()
	hs = s.heroes()
	for i in hs.size():
		hs[i].pos = Vector2i(9 - i, 5)
	hs[0].hp = 0
	var kob := s._spawn("kobold", Vector2i(10, 5))
	kob.awake = true
	s.start_combat()
	s.turn_index = s.order.find(hs[1].id)
	hs[1].moves_left = 6
	check(s.best_attack(hs[1], kob).is_empty(), "hors de portée derrière l'allié inconscient")
	var app := s.approach_path(hs[1], kob)
	check(app == [Vector2i(9, 5)], "approche : la case de l'allié inconscient, au contact du monstre (%s)" % [app])
	check(s.apply_action({"type": "move", "dir": Vector2i(1, 0)}) and hs[1].pos == Vector2i(9, 5) and hs[0].pos == Vector2i(8, 5), "le héros enjambe l'allié inconscient")
	check(not s.best_attack(hs[1], kob).is_empty() and s.approach_path(hs[1], kob).is_empty(), "au contact : plus besoin de s'approcher")
	check(s.apply_action({"type": "attack", "target": kob.id}), "attaque au contact après l'approche")
	hs[2].moves_left = 1
	check(s.approach_path(hs[2], kob).is_empty(), "pas d'approche au-delà du déplacement restant")


func _event(p: Vector2i, kind: String, dc: int) -> Dictionary:
	return {"pos": p, "kind": kind, "dc": dc, "done": false, "failed": []}


## Couloir d'essai avec le groupe en file (chef en x = 5) et un événement juste devant lui (x = 6).
func _event_state(kind: String, dc: int) -> GameState:
	var s := _corridor_state()
	var hs := s.heroes()
	for i in hs.size():
		hs[i].pos = Vector2i(5 - i, 5)
	s.events = [_event(Vector2i(6, 5), kind, dc)]
	s.update_visibility()
	return s


func _test_events() -> void:
	print("- Salles spéciales et événements à choix")
	for k in GameData.EVENT_ORDER:
		check(GameData.EVENTS.has(k), "événement %s décrit" % k)
		check(ResourceLoader.exists("res://assets/decor/evenement_%s.png" % k), "image de l'événement %s" % k)
	# Placement : une ou deux salles spéciales, jamais au départ, chez le boss, sur un coffre ou un piège
	var total := 0
	var kinds_seen := {}
	for th in GameData.THEME_ORDER:
		for sd in 6:
			var g := GameState.new()
			g.setup_new_game(_party(4), 500 + sd, 3, "normal", th)
			if sd == 5:
				g.floor_num = GameData.FLOORS
				g.build_floor()
			check(g.events.size() >= 1 and g.events.size() <= 2, "1 ou 2 événements par étage (%s n° %d : %d)" % [th, sd, g.events.size()])
			total += g.events.size()
			var ks := {}
			var reach := g.dungeon.bfs_distances(g.dungeon.start)
			for ev in g.events:
				var p: Vector2i = ev["pos"]
				ks[ev["kind"]] = true
				kinds_seen[ev["kind"]] = true
				var ok: bool = g.dungeon.get_tile(p) == Dungeon.FLOOR and reach.has(p) and not ev["done"]
				ok = ok and not g.dungeon.rooms[0].has_point(p) and (g.dungeon.boss_room < 0 or not g.dungeon.rooms[g.dungeon.boss_room].has_point(p))
				ok = ok and not g.chests.any(func(ch): return ch["pos"] == p) and g.trap_at(p) == null and g.creature_at(p) == null
				check(ok, "événement bien placé (%s n° %d, %s en %s)" % [th, sd, ev["kind"], p])
			check(ks.size() == g.events.size(), "deux événements différents par étage")
	check(kinds_seen.size() == GameData.EVENT_ORDER.size(), "les 4 événements apparaissent (%d)" % kinds_seen.size())
	# Marcher dessus : la fenêtre de choix s'ouvre et arrête la marche
	var s := _event_state("fontaine", 13)
	var ev: Dictionary = s.events[0]
	var alerts := s.alerts
	check(s.apply_action({"type": "move", "dir": Vector2i(1, 0)}) and s.pending_event == ev and s.alerts > alerts, "le chef s'arrête sur la fontaine : choix proposés")
	var ids: Array = s.event_options(ev).map(func(o): return o["id"])
	check(ids == ["boire", "fiole", "partir"], "choix de la fontaine (%s)" % [ids])
	check(AutoPlayer.next_action(s) == {"type": "event", "choice": "boire"}, "le joueur automatique choisit une option")
	check(s.apply_action({"type": "event", "choice": "partir"}) and s.pending_event.is_empty() and not ev["done"], "partir : l'événement reste en place")
	check(not s.apply_action({"type": "event", "choice": "nimporte"}), "choix inconnu refusé")
	var potions := s.potions
	check(s.apply_action({"type": "event", "choice": "fiole"}) and ev["done"] and s.potions == potions + 1, "revenir dessus (Examiner) : remplir une fiole")
	check(not s.apply_action({"type": "event", "choice": "boire"}), "fontaine tarie : plus de choix")
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	s.apply_action({"type": "move", "dir": Vector2i(-1, 0)})
	check(s.pending_event.is_empty(), "un événement résolu ne se déclenche plus")
	# Boire : tous les effets laissent le groupe debout hors combat
	var drank_ok := true
	for i in 24:
		s = _event_state("fontaine", 13)
		s.dice = Dice.new(700 + i)
		for h in s.heroes():
			h.hp = maxi(1, h.max_hp / 3)
			h.slots = 0
		s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
		drank_ok = drank_ok and s.apply_action({"type": "event", "choice": "boire"}) and s.events[0]["done"]
		drank_ok = drank_ok and s.heroes().all(func(h): return not h.dead and h.hp >= 1) and not s.game_over
	check(drank_ok, "boire à la fontaine : effet appliqué, personne ne reste à terre")
	# Autel : offrande (or), prière, bénédiction
	s = _event_state("autel", 13)
	ev = s.events[0]
	s.gold = 0
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	var opts: Array = s.event_options(ev)
	ids = opts.map(func(o): return o["id"])
	check(ids == ["prier", "offrande", "piller", "partir"], "choix de l'autel (%s)" % [ids])
	check(not opts[1]["enabled"] and not s.apply_action({"type": "event", "choice": "offrande"}), "offrande impossible sans or")
	check(opts[0]["label"].contains("Agathe"), "la clerc prie (%s)" % opts[0]["label"])
	s.gold = 1000
	check(s.apply_action({"type": "event", "choice": "offrande"}) and s.blessed and s.gold == 1000 - 25 * s.depth and ev["done"], "offrande : groupe béni")
	var sv := s.saving_throw(s.heroes()[0], "dex", 10)
	check(sv["text"].contains("béni"), "bénédiction : bonus aux jets de sauvegarde (%s)" % sv["text"])
	var back := GameState.from_dict(s.to_dict())
	check(back.blessed and back.events.size() == 1 and back.events[0]["done"] and back.events[0]["pos"] == ev["pos"], "événements et bénédiction sauvegardés")
	s.build_floor()
	check(not s.blessed, "la bénédiction s'arrête à l'étage suivant")
	s = _event_state("autel", -50)
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	check(s.apply_action({"type": "event", "choice": "prier"}) and s.blessed, "prière exaucée")
	s = _event_state("autel", 13)
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	var gold := s.gold
	check(s.apply_action({"type": "event", "choice": "piller"}) and s.gold > gold and s.mode == GameState.COMBAT, "piller l'autel : de l'or, puis les gardiens attaquent")
	check(not s.apply_action({"type": "event", "choice": "partir"}), "pas d'événement en plein combat")
	# Prisonnier : libéré, il révèle les pièges ; échecs
	s = _event_state("prisonnier", -50)
	s.traps = [_trap(Vector2i(30, 5), "fosse", 14, false)]
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	gold = s.gold
	check(s.apply_action({"type": "event", "choice": "crocheter"}) and s.events[0]["done"] and s.traps[0]["found"] and s.gold > gold, "prisonnier libéré : pièges révélés, bourse donnée")
	check(s.event_hero("crocheter").cls == "roublard" and s.event_hero("briser").cls == "guerrier" and s.event_hero("dechiffrer").cls == "magicien", "le plus doué tente sa chance")
	s = _event_state("prisonnier", 80)
	ev = s.events[0]
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	check(s.apply_action({"type": "event", "choice": "crocheter"}) and not ev["done"] and ev["failed"] == ["crocheter"] and s.pending_event == ev, "crochetage raté : les autres choix restent proposés")
	check(not s.apply_action({"type": "event", "choice": "crocheter"}), "une option ratée ne se retente pas")
	check(s.apply_action({"type": "event", "choice": "briser"}) and ev["done"] and s.mode == GameState.COMBAT, "chaînes intactes : le vacarme attire des monstres")
	# Grimoire
	s = _event_state("grimoire", -50)
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	var xp: int = s.heroes()[1].xp
	var n_scrolls: int = s.scrolls.values().reduce(func(a, n): return a + int(n), 0)
	check(s.apply_action({"type": "event", "choice": "dechiffrer"}) and s.heroes()[1].xp > xp and s.scrolls.values().reduce(func(a, n): return a + int(n), 0) == n_scrolls + 1, "grimoire déchiffré : PX et parchemin")
	s = _event_state("grimoire", 80)
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	var reader := s.event_hero("dechiffrer")
	var hp := reader.hp
	check(s.apply_action({"type": "event", "choice": "dechiffrer"}) and reader.hp < hp and reader.hp >= 1 and not s.game_over, "grimoire mal lu : dégâts psychiques au lecteur")
	s = _event_state("grimoire", 13)
	s.apply_action({"type": "move", "dir": Vector2i(1, 0)})
	gold = s.gold
	check(s.apply_action({"type": "event", "choice": "emporter"}) and s.gold > gold, "grimoire emporté et revendu")


func _test_dragon_breath() -> void:
	print("- Souffle des dragons")
	var party := _leveled_party(15)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	var s := GameState.new()
	s.setup_new_game(party, 11)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	# Une case bien dégagée pour le dragon
	var dpos := fighter.pos
	for p in s._cells_near(fighter.pos, 120):
		if _free_cells(s, p, 3).size() >= 20:
			dpos = p
			break
	var drag := s._spawn("jeune_dragon_rouge", dpos)
	check(drag.breath()["dice"] == "16d6" and drag.breath_ready() and fighter.breath().is_empty(), "le jeune dragon rouge a un souffle prêt, pas les héros")
	check(drag.attack_summary().contains("Souffle de feu"), "le souffle figure dans le résumé des attaques du dragon")
	var aim: Vector2i = _free_cells(s, dpos, 2).filter(func(p): return GameData.dist(dpos, p) == 2)[0]
	var cone := s.breath_cells(drag, aim)
	check(cone.size() >= 3 and cone.has(aim) and not cone.has(dpos) and cone.all(func(p): return GameData.dist(dpos, p) <= 6),
		"cône de souffle : la case visée, pas celle du dragon, 6 cases au plus (%d cases)" % cone.size())
	var other: Array = cone.filter(func(p): return p != aim)
	var outside: Array = _free_cells(s, dpos, 3).filter(func(p): return not cone.has(p))
	fighter.pos = aim
	cleric.pos = other[0]
	rogue.pos = outside[0]
	wizard.pos = outside[1]
	var victims := s.breath_victims(drag, aim)
	check(victims.has(fighter) and victims.has(cleric) and not victims.has(rogue) and not victims.has(wizard), "seuls les héros dans le cône sont pris")
	check(int(s.best_breath(drag)["count"]) >= 2, "le dragon trouve une visée qui prend 2 héros")
	# JS : le guerrier rate toujours, le clerc réussit toujours (moitié des dégâts)
	fighter.abilities["dex"] = 1
	cleric.abilities["dex"] = 50
	for h in party:
		h.max_hp = 999
		h.hp = 999
	s._breathe(drag, aim)
	var lost_f := 999 - fighter.hp
	var lost_c := 999 - cleric.hp
	check(lost_f >= 16 and lost_f <= 96 and lost_c == lost_f / 2, "souffle : %d dégâts (16d6), moitié pour le JS réussi (%d)" % [lost_f, lost_c])
	check(rogue.hp == 999 and wizard.hp == 999, "les héros hors du cône sont épargnés")
	check(not drag.breath_ready() and int(s.best_breath(drag)["count"]) == 0, "souffle épuisé après usage")
	# Recharge 5-6 au d6 : un tiers du temps environ
	var recharged := 0
	for i in 600:
		drag.uses["breath_spent"] = 1
		s._recharge_breath(drag)
		if drag.breath_ready():
			recharged += 1
	check(recharged > 140 and recharged < 260, "recharge sur 5-6 au d6 (%d/600)" % recharged)
	# Un héros à terre dans le cône subit les dégâts (échecs de JS contre la mort)
	cleric.hp = 0
	cleric.stable = true
	drag.uses.erase("breath_spent")
	s._breathe(drag, aim)
	check(cleric.dead or cleric.death_failures > 0, "un héros à terre pris dans le souffle est touché")
	# L'IA souffle dès qu'elle le peut
	cleric.dead = false
	cleric.hp = 999
	drag.uses.erase("breath_spent")
	drag.awake = true
	s.mode = GameState.COMBAT
	check(s._ai_act(drag) and not drag.breath_ready(), "le dragon souffle à son tour quand son souffle est prêt")


## Combat où c joue en premier (puis les monstres), action et déplacement disponibles.
func _caster_turn(s: GameState, c: Creature) -> void:
	s.mode = GameState.COMBAT
	s.order = [c.id]
	for m in s.monsters():
		s.order.append(m.id)
	s.turn_index = 0
	s._reset_turn(c)
	s.update_visibility()


## Cases libres (sans créature) à maxd cases ou moins de center, en vue de center.
func _free_cells(s: GameState, center: Vector2i, maxd: int) -> Array:
	var out: Array = []
	for p in s._cells_near(center, 80):
		if p != center and GameData.dist(p, center) <= maxd and s.creature_at(p) == null and s.dungeon.line_clear(center, p):
			out.append(p)
	return out


func _test_control_spells() -> void:
	print("- Sorts de contrôle")
	var low := _party(4)
	check(low[3].spells().has("sommeil") and low[1].spells().has("injonction"), "Sommeil (magicien) et Injonction (clerc) dès le niveau 1")
	var party := _leveled_party(15)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	check(["terreur", "lenteur", "mot_de_pouvoir_etourdissant"].all(func(id): return wizard.spells().has(id)),
		"le magicien de niveau 15 connaît Terreur, Lenteur et Mot de pouvoir étourdissant")
	var s := GameState.new()
	s.setup_new_game(party, 11)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(wizard.pos, 4)
	wizard.pos = cells[0]
	cleric.pos = cells[1]
	fighter.pos = cells[2]
	rogue.pos = cells[3]
	# DD des sorts hors d'atteinte : les monstres ratent toujours leurs JS.
	wizard.abilities["int"] = 40
	cleric.abilities["wis"] = 40
	var near := _free_cells(s, wizard.pos, 3)
	check(near.size() >= 6, "assez de place autour du magicien (%d cases)" % near.size())

	# Sommeil : du plus faible au plus fort, ni morts-vivants ni créatures artificielles
	var center: Vector2i = near[near.size() - 1]
	var around := _free_cells(s, center, 2)
	var k1 := s._spawn("kobold", center)
	var k2 := s._spawn("kobold", around[0])
	var k3 := s._spawn("kobold", around[1])
	var skel := s._spawn("squelette", around[2])
	for m in [k1, k2, k3, skel]:
		m.awake = true
	k1.hp = 2
	k2.hp = 1
	k3.hp = 1
	skel.hp = 1
	var cands := s.sleep_candidates(center, 2)
	check(cands.size() == 3 and not cands.has(skel) and int(cands[2].hp) == 2, "Sommeil : 3 kobolds candidats, du plus faible au plus fort, pas le squelette")
	_caster_turn(s, wizard)
	var slots := wizard.slots
	check(s.apply_action({"type": "spell", "spell": "sommeil", "target": k1.id, "actor": wizard.id}) and wizard.slots == slots - 1,
		"Sommeil lancé (1 emplacement)")
	check(k1.has_cond("endormi") and k2.has_cond("endormi") and k3.has_cond("endormi") and not skel.has_cond("endormi"),
		"les kobolds s'endorment (5d8 ≥ 5 PV), pas le squelette")
	check(k1.is_incapacitated() and not s.saving_throw(k1, "dex", 1)["ok"] and s._cond_modifiers(rogue, k1, 1)["adv"],
		"endormi : JS de Dextérité raté d'office, attaques contre lui avec l'avantage")
	# Son tour est passé ; il se réveille s'il subit des dégâts
	s.order = [wizard.id, k2.id, fighter.id]
	s.turn_index = 0
	s._next_turn()
	check(s.current_actor() == fighter and int(k2.conditions.get("endormi", {}).get("rounds", 0)) == 9, "le kobold endormi passe son tour (encore 9 rounds)")
	k1.hp = 10
	s._damage(k1, 1)
	check(not k1.has_cond("endormi") and k1.hp == 9, "un dormeur blessé se réveille")
	var golem := s._spawn("golem_pierre", s._cells_near(center, 30)[29])
	check(s.immunity(golem, "endormi") != "" and s.immunity(skel, "endormi") != "", "golem et mort-vivant ne dorment pas")
	for m in [k1, k2, k3, skel, golem]:
		s.creatures.erase(m)

	# Injonction : à terre, perd son prochain tour, puis se relève
	var orc := s._spawn("orc", near[0])
	orc.awake = true
	var zombie := s._spawn("zombie", near[1])
	zombie.awake = true
	_caster_turn(s, cleric)
	check(not s.apply_action({"type": "spell", "spell": "injonction", "target": zombie.id, "actor": cleric.id}), "Injonction sans effet sur un mort-vivant")
	check(s.apply_action({"type": "spell", "spell": "injonction", "target": orc.id, "actor": cleric.id}) and orc.has_cond("a_terre"),
		"Injonction : l'orc se jette à terre")
	s.order = [cleric.id, orc.id, fighter.id]
	s.turn_index = 0
	s._next_turn()
	check(s.current_actor() == fighter and orc.has_cond("a_terre") and not orc.conditions["a_terre"].has("skip"), "l'orc perd son tour, toujours à terre")
	s._reset_turn(orc)
	s._start_of_turn(orc)
	check(not orc.has_cond("a_terre"), "au tour suivant, il se relève")
	s.creatures.erase(zombie)

	# Terreur : fuit au lieu d'agir ; le golem n'a pas peur
	orc.pos = near[0]
	orc.hp = 500
	golem = s._spawn("golem_pierre", near[1])
	golem.awake = true
	_caster_turn(s, wizard)
	check(s.apply_action({"type": "spell", "spell": "terreur", "target": -1, "actor": wizard.id}), "Terreur lancée")
	check(orc.has_cond("effraye") and s.is_fleeing(orc) and not golem.has_cond("effraye"), "l'orc est terrifié, pas le golem")
	var before := GameData.dist(orc.pos, wizard.pos)
	s.order = [wizard.id, orc.id, fighter.id]
	s.turn_index = 0
	s._next_turn()
	check(s.current_actor() == fighter and GameData.dist(orc.pos, wizard.pos) > before, "l'orc s'enfuit loin du magicien au lieu d'agir")
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(restored.is_fleeing(restored.get_creature(orc.id)), "la fuite est sauvegardée")
	s.creatures.erase(golem)

	# Lenteur : CA -2, une seule attaque, demi-déplacement, pas de réaction
	orc.conditions.clear()
	orc.pos = near[0]
	var ogre := s._spawn("ettin", near[1])
	ogre.awake = true
	var ac := ogre.ac()
	_caster_turn(s, wizard)
	check(s.apply_action({"type": "spell", "spell": "lenteur", "target": ogre.id, "actor": wizard.id}) and ogre.has_cond("ralenti"), "Lenteur : l'ettin est ralenti")
	s._reset_turn(ogre)
	check(ogre.ac() == ac - 2 and ogre.num_attacks() == 1 and ogre.moves_left == maxi(1, ogre.speed / 2) and ogre.reaction_used,
		"ralenti : CA -2, une attaque, demi-déplacement, pas de réaction")
	check(not s.threatening(wizard, wizard.pos).has(ogre), "ralenti : pas d'attaque d'opportunité")

	# Mot de pouvoir étourdissant : sans JS, 150 PV au plus ; une fois par repos
	_caster_turn(s, wizard)
	ogre.hp = 151
	check(not s.apply_action({"type": "spell", "spell": "mot_de_pouvoir_etourdissant", "target": ogre.id, "actor": wizard.id}), "sans effet au-delà de 150 PV")
	ogre.hp = 150
	check(s.apply_action({"type": "spell", "spell": "mot_de_pouvoir_etourdissant", "target": ogre.id, "actor": wizard.id}) and ogre.has_cond("etourdi"),
		"Mot de pouvoir étourdissant : l'ettin est étourdi")
	check(ogre.is_incapacitated() and wizard.uses_left("mot_de_pouvoir_etourdissant") == 0, "étourdi : ne peut pas agir ; sort utilisé jusqu'au repos")
	s._end_combat()
	check(s.creatures.all(func(c): return c.conditions.is_empty()), "les états prennent fin avec le combat")


func _oa_count(s: GameState) -> int:
	return s.log_lines.filter(func(l): return str(l).contains("attaque d'opportunité !")).size()


## Lance un tour de magie d'attaque jusqu'à toucher (un 1 naturel rate toujours). Vrai s'il a touché.
func _cantrip_until_hit(s: GameState, c: Creature, spell_id: String, t: Creature) -> bool:
	for i in 20:
		_caster_turn(s, c)
		var hp := t.hp
		if not s.apply_action({"type": "spell", "spell": spell_id, "target": t.id, "actor": c.id}):
			return false
		if t.hp < hp:
			return true
		t.hp = hp
	return false


func _test_cantrips() -> void:
	print("- Tours de magie utilitaires")
	var low := _party(4)
	check(["trait_de_feu", "rayon_de_givre", "poigne_electrique"].all(func(id): return low[3].spells().has(id)),
		"magicien de niveau 1 : Trait de feu, Rayon de givre, Poigne électrique")
	check(["flamme_sacree", "epargner_les_mourants", "assistance"].all(func(id): return low[1].spells().has(id)) and not low[1].spells().has("resistance"),
		"clerc de niveau 1 : Flamme sacrée, Épargner les mourants, Assistance ; Résistance au niveau 4")
	var party := _leveled_party(5)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	check(cleric.spells().has("resistance") and wizard.spell_cost("poigne_electrique") == 0 and cleric.spell_cost("assistance") == 0,
		"Résistance au niveau 5 ; les tours de magie sont gratuits")
	var s := GameState.new()
	s.setup_new_game(party, 31)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(wizard.pos, 4)
	wizard.pos = cells[0]
	var near := _free_cells(s, wizard.pos, 1)
	cleric.pos = near[0]
	fighter.pos = near[1]
	rogue.pos = near[2]
	wizard.abilities["int"] = 40

	# Poigne électrique : au contact, la cible touchée ne peut plus réagir
	var spot := _free_cells(s, wizard.pos, 1)
	var orc := s._spawn("orc", spot[0])
	orc.awake = true
	orc.hp = 500
	_caster_turn(s, wizard)
	check(s.threatening(wizard, wizard.pos).has(orc), "l'orc au contact menace le magicien")
	var far := s._spawn("orc", _free_cells(s, wizard.pos, 4).filter(func(p): return GameData.dist(p, wizard.pos) >= 3)[0])
	far.awake = true
	check(not s.apply_action({"type": "spell", "spell": "poigne_electrique", "target": far.id, "actor": wizard.id}), "Poigne électrique : seulement au contact")
	s.creatures.erase(far)
	check(_cantrip_until_hit(s, wizard, "poigne_electrique", orc), "Poigne électrique touche l'orc")
	check(orc.reaction_used and not s.threatening(wizard, wizard.pos).has(orc), "Poigne électrique : plus de réaction, on peut fuir sans attaque d'opportunité")
	s._reset_turn(orc)
	check(not orc.reaction_used, "l'orc retrouve sa réaction à son tour")

	# Rayon de givre : la cible touchée perd 2 cases de déplacement à son prochain tour
	orc.pos = _free_cells(s, wizard.pos, 6).filter(func(p): return GameData.dist(p, wizard.pos) >= 3)[0]
	check(_cantrip_until_hit(s, wizard, "rayon_de_givre", orc), "Rayon de givre touche l'orc")
	check(orc.has_cond("transi"), "Rayon de givre : l'orc est transi")
	s._reset_turn(orc)
	check(orc.moves_left == orc.speed - 2, "transi : 2 cases de déplacement en moins (%d/%d)" % [orc.moves_left, orc.speed])
	s._end_of_turn(orc)
	check(not orc.has_cond("transi"), "transi : l'effet prend fin après son tour")
	s.creatures.erase(orc)

	# Épargner les mourants : stabilise un allié à 0 PV au contact (un ennemi reste en vue : le combat continue)
	var watcher := s._spawn("orc", _free_cells(s, cleric.pos, 8).filter(func(p): return GameData.dist(p, cleric.pos) >= 5)[0])
	watcher.awake = true
	fighter.hp = 0
	fighter.death_failures = 1
	_caster_turn(s, cleric)
	fighter.pos = _free_cells(s, cleric.pos, 6).filter(func(p): return GameData.dist(p, cleric.pos) >= 3)[0]
	check(not s.apply_action({"type": "spell", "spell": "epargner_les_mourants", "target": fighter.id, "actor": cleric.id}), "Épargner les mourants : seulement au contact")
	fighter.pos = _free_cells(s, cleric.pos, 1)[0]
	check(not s.apply_action({"type": "spell", "spell": "epargner_les_mourants", "target": rogue.id, "actor": cleric.id}), "Épargner les mourants : sans effet sur un allié debout")
	check(s.apply_action({"type": "spell", "spell": "epargner_les_mourants", "target": fighter.id, "actor": cleric.id}) and fighter.stable,
		"Épargner les mourants : le guerrier est stabilisé")
	s._death_save(fighter)
	check(fighter.death_failures == 1 and not fighter.dead, "stabilisé : plus de jets contre la mort")
	fighter.hp = fighter.max_hp
	fighter.stable = false
	fighter.death_failures = 0
	s.creatures.erase(watcher)

	# Assistance : +1d4 au prochain test de caractéristique, un seul allié à la fois
	s._end_combat()
	fighter.pos = _free_cells(s, cleric.pos, 1)[0]
	rogue.pos = _free_cells(s, cleric.pos, 1)[0]
	check(s.apply_action({"type": "spell", "spell": "assistance", "target": fighter.id, "actor": cleric.id}) and fighter.has_cond("assistance"),
		"Assistance lancée hors combat sur le guerrier")
	check(not s.apply_action({"type": "spell", "spell": "assistance", "target": fighter.id, "actor": cleric.id}), "le guerrier a déjà l'assistance")
	check(s.apply_action({"type": "spell", "spell": "assistance", "target": rogue.id, "actor": cleric.id}) and rogue.has_cond("assistance") and not fighter.has_cond("assistance"),
		"Assistance passe au roublard : un seul allié à la fois")
	var help := s._assist(rogue)
	check(help >= 1 and help <= 4 and not rogue.has_cond("assistance"), "assistance : +%d, puis l'effet prend fin" % help)
	check(s.apply_action({"type": "spell", "spell": "assistance", "target": fighter.id, "actor": cleric.id}), "Assistance sur le guerrier avant le combat")
	var orc2 := s._spawn("orc", _free_cells(s, fighter.pos, 6).filter(func(p): return GameData.dist(p, fighter.pos) >= 3)[0])
	orc2.awake = true
	s.start_combat()
	check(not fighter.has_cond("assistance") and s.log_lines.any(func(l): return "%s %d (assistance)" % [fighter.name, fighter.initiative] in l),
		"assistance ajoutée à l'initiative du guerrier")

	# Résistance : +1d4 au prochain jet de sauvegarde ; un effet bénéfique n'est pas un état à soigner
	_caster_turn(s, cleric)
	wizard.pos = _free_cells(s, cleric.pos, 1)[0]
	check(s.apply_action({"type": "spell", "spell": "resistance", "target": wizard.id, "actor": cleric.id}) and wizard.has_cond("resistance"),
		"Résistance lancée sur le magicien")
	check(cleric.action_used, "Résistance : une action en combat")
	var sv := s.saving_throw(wizard, "dex", 10)
	check("résistance +" in str(sv["text"]) and not wizard.has_cond("resistance"), "Résistance ajoutée au JS puis terminée (%s)" % sv["text"])
	_caster_turn(s, cleric)
	s.apply_action({"type": "spell", "spell": "resistance", "target": wizard.id, "actor": cleric.id})
	var n_log := s.log_total
	s._end_combat()
	check(not wizard.has_cond("resistance"), "les effets bénéfiques prennent fin avec le combat")
	check(not s.log_lines.slice(s.log_lines.size() - (s.log_total - n_log)).any(func(l): return "se remettent" in l), "pas d'« état » à soigner pour une résistance")
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(restored != null, "partie sauvegardée et rechargée")


func _test_opportunity() -> void:
	print("- Attaques d'opportunité")
	var party := _leveled_party(5)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	var s := GameState.new()
	s.setup_new_game(party, 23)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	# Une case dégagée pour le guerrier : l'orc d'un côté, une case libre de l'autre.
	var start := Vector2i(-1, -1)
	var away := Vector2i.ZERO
	for p in s._cells_near(fighter.pos, 60):
		for d in GameState.DIRS:
			if absi(d.x) + absi(d.y) == 1 and s.can_step(p, d) and s.can_step(p, -d) \
					and s.can_step(p + d, d) and s.can_step(p - d, Vector2i.ZERO - d):
				start = p
				away = d
				break
		if start.x >= 0:
			break
	check(start.x >= 0, "une case dégagée pour le test des attaques d'opportunité")
	var cells: Array = s._cells_near(start, 80)
	cleric.pos = cells[70]
	rogue.pos = cells[72]
	wizard.pos = cells[74]
	fighter.pos = start
	var orc := s._spawn("orc", start - away)
	orc.awake = true
	orc.pos = start - away
	s.mode = GameState.COMBAT
	s.order = [fighter.id, orc.id, cleric.id, rogue.id, wizard.id]
	s.turn_index = 0
	s._reset_turn(fighter)
	s._reset_turn(orc)
	# Rester au contact ne provoque rien ; s'éloigner, si.
	var side := Vector2i(away.y, away.x)
	check(s.opportunity_attackers(fighter, start, start + side).is_empty(), "glisser le long de l'orc ne provoque pas d'attaque")
	check(s.opportunity_attackers(fighter, start, start + away) == [orc], "quitter le contact de l'orc le laisse attaquer")
	var n := _oa_count(s)
	check(s.apply_action({"type": "move", "dir": away}), "le guerrier s'éloigne de l'orc")
	check(_oa_count(s) == n + 1 and orc.reaction_used, "l'orc frappe le guerrier qui s'éloigne, avec sa réaction")
	check(fighter.pos == start + away or not fighter.is_conscious(), "le guerrier, toujours debout, a quitté sa case")
	# Une seule réaction par round
	fighter.pos = start
	fighter.moves_left = fighter.speed
	s.apply_action({"type": "move", "dir": away})
	check(_oa_count(s) == n + 1, "une seule attaque d'opportunité par round")
	# Se désengager (action)
	fighter.pos = start
	orc.reaction_used = false
	s._reset_turn(fighter)
	check(not s.apply_action({"type": "disengage", "bonus": true}), "seul le roublard se désengage en action bonus")
	check(s.apply_action({"type": "disengage", "bonus": false}) and fighter.action_used and fighter.disengaged, "le guerrier se désengage avec son action")
	check(s.threatening(fighter, fighter.pos).is_empty(), "désengagé : plus de menace")
	check(s.apply_action({"type": "move", "dir": away}) and _oa_count(s) == n + 1 and not orc.reaction_used, "désengagé : il s'éloigne sans attaque d'opportunité")
	check(Creature.from_dict(fighter.to_dict()).disengaged, "le désengagement est sauvegardé")
	s._reset_turn(fighter)
	check(not fighter.disengaged, "le désengagement ne dure qu'un tour")
	# Roublard : Ruse (action bonus)
	s.turn_index = 3
	s._reset_turn(rogue)
	check(s.apply_action({"type": "disengage", "bonus": true}) and rogue.bonus_used and not rogue.action_used, "le roublard se désengage en action bonus (Ruse)")
	# Ennemi paralysé ou combat terminé : pas de menace
	fighter.pos = start
	s._reset_turn(fighter)
	orc.conditions["paralyse"] = {"rounds": 3}
	check(s.threatening(fighter, start).is_empty(), "un orc paralysé ne fait pas d'attaque d'opportunité")
	orc.conditions.clear()
	s.mode = GameState.EXPLORE
	check(s.threatening(fighter, start).is_empty(), "pas d'attaque d'opportunité hors combat")
	s.mode = GameState.COMBAT
	# Un monstre qui s'éloigne d'un héros s'expose aussi
	check(s.opportunity_attackers(orc, orc.pos, orc.pos - away) == [fighter], "le monstre qui s'éloigne s'expose au guerrier")
	check(s._provoke(orc, orc.pos, orc.pos - away) or orc.dead or orc.has_cond("a_terre"), "attaque d'opportunité contre l'orc")
	check(fighter.reaction_used, "le guerrier a utilisé sa réaction")
	# Héros mis hors de combat par l'attaque d'opportunité : son tour s'achève
	var brute := s._spawn("orc", start - away)
	brute.awake = true
	brute.pos = start - away
	brute.monster_attacks = [{"name": "Hache", "to_hit": 60, "dice": "1d4", "dmg": 5, "range": 1}]
	s.order = [fighter.id, brute.id, orc.id]
	var downed := false
	for i in 10:
		s.turn_index = 0
		fighter.pos = start
		fighter.hp = 1
		s._reset_turn(fighter)
		brute.reaction_used = false
		orc.reaction_used = true
		s.apply_action({"type": "move", "dir": away})
		if fighter.is_down():
			downed = true
			break
	check(downed and s.current_actor() != fighter, "tombé inconscient en s'éloignant : son tour s'achève")


func _test_new_classes() -> void:
	print("- Barbare, paladin, rôdeur")
	var p1 := _party(4, NEW_PARTY)
	var barb: Creature = p1[0]
	var pal: Creature = p1[1]
	var ranger: Creature = p1[2]
	check(barb.ac() == 10 + barb.mod("dex") + barb.mod("con"), "barbare sans armure : CA 10 + DEX + CON (%d)" % barb.ac())
	check(pal.ac() == 18 and pal.slots_max == 0 and pal.spells().is_empty(), "paladin niveau 1 : cotte de mailles et bouclier, pas encore de sorts")
	check(ranger.vision == GameData.RACES["elfe"]["vision"] + 1, "rôdeur : voit une case plus loin")
	check(barb.uses_left("rage") == 2 and pal.uses_left("lay") == 5, "rages et imposition des mains au niveau 1")
	var p5 := _leveled_party(5, 4, NEW_PARTY)
	barb = p5[0]
	pal = p5[1]
	ranger = p5[2]
	var cleric: Creature = p5[3]
	check(barb.num_attacks() == 2 and pal.num_attacks() == 2 and ranger.num_attacks() == 2, "attaque supplémentaire au niveau 5")
	check(barb.speed == GameData.RACES["humain"]["speed"] + 2, "barbare : déplacement rapide au niveau 5")
	check(pal.slots_max == GameData.SPELL_SLOTS[2] and pal.spells() == ["soins", "restauration_partielle"], "paladin niveau 5 : demi-lanceur (%s)" % str(pal.spells()))
	check(GameData.slots_for("rodeur", 20) == GameData.SPELL_SLOTS[9] and GameData.slots_for("rodeur", 1) == 0, "réserve du demi-lanceur")
	var bow: Dictionary = ranger.attacks().filter(func(a): return a["range"] > 1)[0]
	var sword: Dictionary = ranger.attacks().filter(func(a): return a["range"] == 1)[0]
	check(int(bow["to_hit"]) - int(sword["to_hit"]) == 2, "style Archerie : +2 au toucher à distance")
	var s := GameState.new()
	s.setup_new_game(p5, 31)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var cells: Array = s._cells_near(barb.pos, 40)
	barb.pos = cells[0]
	pal.pos = cells[1]
	cleric.pos = cells.filter(func(p): return p != cells[0] and p != cells[1] and GameData.dist(p, pal.pos) == 1)[0]
	var orc := s._spawn("orc", cells[12])
	orc.awake = true
	orc.pos = cells[12]
	orc.max_hp = 200
	orc.hp = 150
	ranger.pos = cells.filter(func(p): return not [barb.pos, pal.pos, cleric.pos, orc.pos].has(p) and s.dungeon.line_clear(p, orc.pos) and GameData.dist(p, orc.pos) >= 3)[0]
	s.mode = GameState.COMBAT
	# Rage et attaque téméraire
	s.order = [barb.id, orc.id, pal.id, cleric.id, ranger.id]
	s.turn_index = 0
	s._reset_turn(barb)
	check(s.apply_action({"type": "rage"}) and barb.raging and barb.bonus_used and barb.uses_left("rage") == 2, "le barbare entre en rage (action bonus)")
	check(not s.apply_action({"type": "rage"}), "pas deux rages à la fois")
	var axe: Dictionary = s._melee_attack(barb)
	check(int(s._class_damage(barb, orc, axe, false)["total"]) == 2, "rage : +2 aux dégâts au contact")
	check(str(s.saving_throw(barb, "str", 10)["text"]).contains("avantage") and str(s.saving_throw(barb, "dex", 10)["text"]).contains("avantage"),
		"avantage aux JS de Force (rage) et de Dextérité (sens du danger)")
	check(s.apply_action({"type": "reckless"}) and barb.reckless, "attaque téméraire")
	orc.monster_attacks = [{"name": "Massue", "to_hit": 60, "dice": "10", "dmg": 0, "range": 1}]
	var hit := false
	for i in 10:
		orc.attacks_left = 0
		orc.action_used = false
		barb.hp = barb.max_hp
		s._perform_attack(orc, barb, orc.attacks()[0])
		if barb.hp < barb.max_hp:
			hit = true
			break
	check(hit and barb.max_hp - barb.hp in [5, 10], "en rage, les dégâts subis sont divisés par deux (%d)" % (barb.max_hp - barb.hp))
	s._reset_turn(barb)
	check(not barb.reckless and barb.raging, "la témérité dure un tour, la rage tout le combat")
	# Paladin : imposition des mains, châtiment, aura
	s.turn_index = 2
	s._reset_turn(pal)
	cleric.hp = 5
	check(s.apply_action({"type": "lay_on_hands", "target": cleric.id, "actor": pal.id}) and cleric.hp == 5 + 25 and pal.uses_left("lay") == 0,
		"imposition des mains : 25 PV de la réserve")
	check(s.apply_action({"type": "smite"}) and pal.smite_armed, "châtiment divin armé")
	var slots := pal.slots
	var sm := s._class_damage(pal, orc, s._melee_attack(pal), false)
	check(int(sm["total"]) >= 2 and pal.slots == slots - 1 and not pal.smite_armed, "châtiment : +2d8, un emplacement dépensé")
	check(s._paladin_aura(cleric, 6) == null, "pas encore d'aura au niveau 5")
	# Rôdeur : marque du chasseur, tueur de colosses
	s.turn_index = 4
	s._reset_turn(ranger)
	s.update_visibility()
	check(s.apply_action({"type": "spell", "spell": "marque_du_chasseur", "target": orc.id, "actor": ranger.id}) and ranger.marked_id == orc.id
		and ranger.bonus_used and not ranger.action_used, "marque du chasseur (action bonus)")
	var d1 := s._class_damage(ranger, orc, bow, false)
	var d2 := s._class_damage(ranger, orc, bow, false)
	check(str(d1["text"]).contains("marque") and str(d1["text"]).contains("colosses") and not str(d2["text"]).contains("colosses"),
		"marque à chaque coup, tueur de colosses une fois par tour")
	check(Creature.from_dict(ranger.to_dict()).marked_id == orc.id and Creature.from_dict(barb.to_dict()).raging, "rage et marque sauvegardées")
	s._kill_monster(orc)
	s._check_combat_end()
	check(not barb.raging and ranger.marked_id == -1 and s.mode == GameState.EXPLORE, "rage et marque prennent fin avec le combat")
	# Hauts niveaux
	var p20 := _leveled_party(20, 4, NEW_PARTY)
	barb = p20[0]
	pal = p20[1]
	check(barb.abilities["str"] == 24 and barb.uses_left("rage") == 99, "champion primitif : Force 24, rages illimitées")
	check(pal.spells().has("retour_a_la_vie") and pal.slots_max == GameData.SPELL_SLOTS[9], "paladin niveau 20")
	var s2 := GameState.new()
	s2.setup_new_game(p20, 32)
	s2.mode = GameState.COMBAT
	p20[3].pos = pal.pos + Vector2i(5, 0)
	check(s2._paladin_aura(p20[3], 6) == pal and s2.immunity(p20[3], "effraye") != "", "auras de protection (6 cases au niveau 18) et de courage")
	barb.raging = true
	barb.hp = 3
	s2._damage(barb, 10)
	check(barb.hp == 1 or barb.is_down(), "rage implacable : 1 PV ou inconscient")
	check(barb.uses_left("implacable") == 1, "rage implacable : le DD monte à chaque fois")


## Coups portés par un sort d'attaque : relance jusqu'à ce que la cible perde des PV ; renvoie les
## PV perdus (0 si jamais touchée).
func _spell_drop(s: GameState, c: Creature, spell_id: String, t: Creature) -> int:
	for i in 20:
		_caster_turn(s, c)
		var hp := t.hp
		if not s.apply_action({"type": "spell", "spell": spell_id, "target": t.id, "actor": c.id}):
			return 0
		if t.hp < hp:
			var drop := hp - t.hp
			t.hp = hp
			return drop
	return 0


func _test_srd_classes() -> void:
	print("- Moine, barde, ensorceleur, druide, occultiste")
	var p1 := _party(5, SRD_ALL)
	var monk: Creature = p1[0]
	var bard: Creature = p1[1]
	var sorc: Creature = p1[2]
	var druid: Creature = p1[3]
	var lock: Creature = p1[4]
	check(monk.ac() == 10 + monk.mod("dex") + monk.mod("wis"), "moine sans armure : CA 10 + DEX + SAG (%d)" % monk.ac())
	check(sorc.ac() == 13 + sorc.mod("dex"), "ensorceleur : CA 13 + DEX (%d)" % sorc.ac())
	check(druid.spells().has("flammes") and bard.spells().has("moquerie_cruelle") and lock.spells().has("decharge_occulte"), "tours de magie de départ")
	check(lock.slots_max == 1 and GameData.slots_for("occultiste", 20) == 20, "magie de pacte : 1 point au niveau 1, 20 au niveau 20")
	check(bard.uses_left("inspiration") == maxi(1, bard.mod("cha")) and monk.spells().is_empty(), "inspirations du barde ; le moine ne lance pas de sorts")
	var p7 := _leveled_party(7, 5, SRD_ALL)
	monk = p7[0]
	bard = p7[1]
	sorc = p7[2]
	druid = p7[3]
	lock = p7[4]
	check(monk.num_attacks() == 2 and monk.speed == GameData.RACES["humain"]["speed"] + 3, "moine niveau 7 : deux attaques, déplacement +3")
	check(monk.uses_left("ki") == 7 and sorc.uses_left("sorcery") == 7 and druid.uses_left("wild") == 2, "ki, sorcellerie et formes sauvages au niveau 7")
	check(lock.slots_max == GameData.PACT_POINTS[6] and GameData.SPELL_SLOTS.size() > 0, "réserve de pacte au niveau 7 (%d)" % lock.slots_max)
	check(monk.attacks().back().get("unarmed", false) and not monk.attacks()[0].get("unarmed", false), "mains nues en dernier dans les attaques du moine")
	var s := GameState.new()
	s.setup_new_game(p7, 31)
	s.creatures = s.creatures.filter(func(c): return c.is_hero)
	var base: Array = s._cells_near(monk.pos, 4)
	monk.pos = base[0]
	var near := _free_cells(s, monk.pos, 2)
	for i in 4:
		p7[i + 1].pos = near[i]
	var orc := s._spawn("orc", _free_cells(s, monk.pos, 1)[0])
	orc.awake = true
	orc.max_hp = 500
	orc.hp = 500

	# Druide : forme sauvage
	_caster_turn(s, druid)
	check(s.apply_action({"type": "wild_shape"}) and druid.wild_shape and druid.bonus_used and druid.temp_hp == GameData.wild_temp_hp(7) and druid.uses_left("wild") == 1,
		"forme sauvage : action bonus, %d PV temporaires" % GameData.wild_temp_hp(7))
	check(druid.attacks().size() == 1 and str(druid.attacks()[0]["name"]).contains("Griffes"), "forme sauvage : griffes seulement")
	check(not s.apply_action({"type": "spell", "spell": "soins", "target": druid.id, "actor": druid.id}), "forme sauvage : pas de sort avant le niveau 18")
	var hp := druid.hp
	s._damage(druid, druid.temp_hp + 3)
	check(druid.hp == hp - 3 and druid.temp_hp == 0 and not druid.wild_shape, "les PV temporaires absorbent les dégâts ; la forme prend fin à 0")

	# Barde : inspiration, moquerie
	_caster_turn(s, bard)
	check(s.jack(bard) == bard.prof() / 2, "touche-à-tout : moitié de la maîtrise")
	check(not s.apply_action({"type": "inspire", "target": bard.id}), "le barde ne s'inspire pas lui-même")
	check(s.apply_action({"type": "inspire", "target": sorc.id}) and sorc.has_cond("inspiration") and int(sorc.conditions["inspiration"]["die"]) == 8 and bard.bonus_used,
		"inspiration bardique : 1d8 au niveau 7, action bonus")
	s.saving_throw(sorc, "wis", 10)
	check(not sorc.has_cond("inspiration"), "le dé d'inspiration sert au prochain jet de sauvegarde")
	orc.abilities["wis"] = 1
	var mocked := false
	for i in 30:
		_caster_turn(s, bard)
		orc.hp = 500
		s.apply_action({"type": "spell", "spell": "moquerie_cruelle", "target": orc.id, "actor": bard.id})
		if orc.has_cond("moque"):
			mocked = true
			break
	check(mocked, "Moquerie cruelle : l'orc est moqué")
	s._perform_attack(orc, bard, orc.attacks()[0])
	check(not orc.has_cond("moque"), "la moquerie ne gêne qu'une attaque")
	orc.hp = 500

	# Ensorceleur : sort accéléré, affinité élémentaire
	orc.pos = _free_cells(s, sorc.pos, 6).filter(func(p): return GameData.dist(p, sorc.pos) >= 3 and GameData.dist(p, monk.pos) >= 2)[0]
	_caster_turn(s, sorc)
	check(s.apply_action({"type": "quicken"}) and sorc.quickened, "sort accéléré armé")
	check(s.apply_action({"type": "spell", "spell": "trait_de_feu", "target": orc.id, "actor": sorc.id}) and sorc.bonus_used and not sorc.action_used
		and not sorc.quickened and sorc.uses_left("sorcery") == 5, "sort accéléré : action bonus, 2 points de sorcellerie")
	check(s.apply_action({"type": "spell", "spell": "trait_de_feu", "target": orc.id, "actor": sorc.id}) and sorc.action_used, "l'action reste disponible après un sort accéléré")
	orc.hp = 500
	var cha := int(sorc.abilities["cha"])
	sorc.abilities["cha"] = 100
	var drop := _spell_drop(s, sorc, "trait_de_feu", orc)
	check(drop >= 2 + sorc.mod("cha"), "affinité élémentaire : + CHA aux sorts de feu (%d)" % drop)
	sorc.abilities["cha"] = cha

	# Occultiste : décharge déchirante (2 rayons au niveau 7), maléfice, pacte du Fiélon
	cha = int(lock.abilities["cha"])
	lock.abilities["cha"] = 100
	orc.pos = _free_cells(s, lock.pos, 6).filter(func(p): return GameData.dist(p, lock.pos) >= 3)[0]
	drop = _spell_drop(s, lock, "decharge_occulte", orc)
	check(drop >= 1 + lock.mod("cha"), "décharge déchirante : + CHA par rayon (%d)" % drop)
	_caster_turn(s, lock)
	var n := s.log_lines.size()
	s.apply_action({"type": "spell", "spell": "decharge_occulte", "target": orc.id, "actor": lock.id})
	var rays := s.log_lines.slice(n).filter(func(l): return str(l).contains("Décharge occulte")).size()
	check(rays == 2, "décharge occulte : 2 rayons au niveau 7 (%d)" % rays)
	lock.abilities["cha"] = cha
	orc.hp = 500
	_caster_turn(s, lock)
	check(s.apply_action({"type": "spell", "spell": "malefice", "target": orc.id, "actor": lock.id}) and lock.marked_id == orc.id and lock.bonus_used and not lock.action_used,
		"maléfice (action bonus)")
	check(str(s._class_damage(lock, orc, lock.attacks()[0], false)["text"]).contains("maléfice"), "maléfice : 1d6 de plus à chaque coup")
	var orc2 := s._spawn("orc", _free_cells(s, lock.pos, 6)[0])
	_caster_turn(s, lock)
	s._kill_monster(orc2)
	check(lock.temp_hp == maxi(1, lock.mod("cha") + 7), "pacte du Fiélon : PV temporaires en abattant un ennemi (%d)" % lock.temp_hp)

	# Moine : arts martiaux, déluge de coups, frappe étourdissante, défenses
	orc.pos = _free_cells(s, monk.pos, 1)[0]
	_caster_turn(s, monk)
	check(not s.apply_action({"type": "martial", "target": orc.id, "flurry": false}), "frappe à mains nues : seulement après avoir attaqué")
	check(s.apply_action({"type": "attack", "target": orc.id}) and monk.struck, "le moine attaque avec son action")
	check(s.apply_action({"type": "martial", "target": orc.id, "flurry": true}) and monk.bonus_used and monk.uses_left("ki") == 6, "déluge de coups : 1 point de ki")
	orc.hp = 500
	_caster_turn(s, monk)
	check(s.apply_action({"type": "stun"}) and monk.stun_armed, "frappe étourdissante armée")
	var cd := s._class_damage(monk, orc, s._melee_attack(monk), false)
	check(cd["stun"] and not monk.stun_armed and monk.uses_left("ki") == 5, "frappe étourdissante : 1 point de ki au coup suivant")
	monk.action_used = true
	check(s.apply_action({"type": "dodge", "bonus": true}) and monk.dodging and monk.uses_left("ki") == 4, "défense patiente : esquiver en action bonus (1 ki)")
	_caster_turn(s, monk)
	monk.action_used = true
	var moves := monk.moves_left
	check(s.apply_action({"type": "dash", "bonus": true}) and monk.moves_left == moves + monk.speed and monk.uses_left("ki") == 3, "pas du vent : foncer en action bonus (1 ki)")
	check(s._evade(monk, "dex", true, 20) == 0 and s._evade(monk, "dex", false, 20) == 10 and s._evade(sorc, "dex", true, 20) == 10, "dérobade du moine")
	orc.monster_attacks = [{"name": "Flèche", "to_hit": 60, "dice": "1", "dmg": 0, "range": 8}]
	var arrow: Dictionary = orc.attacks()[0]
	monk.hp = monk.max_hp
	monk.reaction_used = false
	for i in 10:
		orc.attacks_left = 0
		orc.action_used = false
		s._perform_attack(orc, monk, arrow)
		if monk.reaction_used:
			break
	check(monk.reaction_used and monk.hp == monk.max_hp, "parade de projectiles : la flèche est arrêtée")

	# Fin du combat : la réserve de pacte revient à moitié, les effets prennent fin
	druid.wild_shape = true
	druid.temp_hp = 5
	sorc.quickened = true
	lock.slots = 0
	for m in s.monsters():
		s._kill_monster(m)
	s._check_combat_end()
	check(s.mode == GameState.EXPLORE and lock.slots == GameData.PACT_POINTS[6] / 2, "magie de pacte : la moitié de la réserve revient après un combat (%d)" % lock.slots)
	check(not druid.wild_shape and druid.temp_hp == 0 and lock.temp_hp == 0 and not sorc.quickened, "forme sauvage, PV temporaires et sort accéléré prennent fin avec le combat")
	check(Creature.from_dict(monk.to_dict()).uses_left("ki") == monk.uses_left("ki"), "ki sauvegardé")

	# Hauts niveaux
	var p20 := _leveled_party(20, 5, SRD_ALL)
	monk = p20[0]
	bard = p20[1]
	druid = p20[3]
	lock = p20[4]
	check(monk.speed == GameData.RACES["humain"]["speed"] + 6 and monk.save_mod("int") == monk.mod("int") + monk.prof(), "moine niveau 20 : +6 cases, âme de diamant")
	var s20 := GameState.new()
	s20.setup_new_game(p20, 32)
	check(s20.immunity(monk, "empoisonne") != "", "moine : immunisé contre le poison au niveau 10")
	check(druid.uses_left("wild") == 99 and GameData.bardic_die(20) == 12, "archidruide : formes sauvages illimitées ; dé d'inspiration d12")
	check(lock.spells().has("mot_de_pouvoir_mortel") and lock.spell_cost("mot_de_pouvoir_mortel") == 0, "occultiste : arcane mystique gratuit")
	s20.creatures = s20.creatures.filter(func(c): return c.is_hero)
	var spots := _free_cells(s20, lock.pos, 6)
	var big := s20._spawn("orc", spots[0])
	big.awake = true
	big.max_hp = 150
	big.hp = 150
	var small := s20._spawn("orc", spots[1])
	small.awake = true
	small.max_hp = 100
	small.hp = 100
	var other := s20._spawn("orc", spots[2])
	other.awake = true
	_caster_turn(s20, lock)
	check(not s20.apply_action({"type": "spell", "spell": "mot_de_pouvoir_mortel", "target": big.id, "actor": lock.id}), "Mot de pouvoir mortel : sans effet au-delà de 100 PV")
	check(s20.apply_action({"type": "spell", "spell": "mot_de_pouvoir_mortel", "target": small.id, "actor": lock.id}) and small.dead, "Mot de pouvoir mortel : la cible meurt")
	_caster_turn(s20, lock)
	check(not s20.apply_action({"type": "spell", "spell": "mot_de_pouvoir_mortel", "target": other.id, "actor": lock.id}), "arcane mystique : une fois par repos")
	bard.pos = lock.pos
	check(s20._class_near(lock, "barde", 6, 6) == bard, "contre-charme : barde à portée")


func _test_sounds() -> void:
	print("- Bruitages déclenchés par la partie")
	var s := GameState.new()
	s.setup_new_game(_party(2), 77)
	s.mode = GameState.EXPLORE
	s.sounds.clear()
	s.loot.append({"id": "dague", "bonus": 0})
	check(s.apply_action({"type": "equip", "actor": s.heroes()[1].id, "index": 0}) and s.sounds.has("equiper"), "équiper fait un bruit")
	s.sounds.clear()
	check(not s.apply_action({"type": "descend"}) and s.sounds.is_empty(), "une action refusée ne fait pas de bruit")
	var h: Creature = s.heroes()[0]
	var m := s._spawn("gobelin", h.pos + Vector2i(1, 0))
	if m == null:
		m = s.monsters()[0]
	m.awake = true
	m.pos = h.pos + Vector2i(1, 0)
	s.start_combat()
	check(s.sounds.has("alerte"), "début de combat : alerte")
	s.sounds.clear()
	s._reset_turn(h)
	s._perform_attack(h, m, s._melee_attack(h))
	check(s.sounds.has("touche") or s.sounds.has("rate") or s.sounds.has("critique"), "une attaque au corps à corps fait un bruit (%s)" % str(s.sounds))
	check(not s.to_dict().has("sounds"), "les bruitages ne sont pas sauvegardés")
	var fx_ok := s.fx.any(func(e): return e["t"] in ["hit", "miss"] and e["id"] == m.id)
	check(fx_ok, "une attaque produit un effet visuel (chiffre de dégâts ou raté)")
	check(not s.to_dict().has("fx"), "les effets visuels ne sont pas sauvegardés")
	s.fx.clear()
	s._heal(h, 3, "test")
	check(s.fx.size() == 1 and s.fx[0]["t"] == "heal" and int(s.fx[0]["amount"]) == 3, "un soin produit un chiffre vert")


## Groupe de 4 héros montés au niveau donné.
func _leveled_party(level: int, n: int = 4, specs: Array = []) -> Array:
	var party := _party(n, specs)
	var tmp := GameState.new()
	tmp.setup_new_game(party, 3)
	for h in party:
		tmp.gain_xp(h, GameData.XP_THRESHOLDS[level - 1])
		_gear_up(h, level)
		h.hp = h.max_hp
		h.slots = h.slots_max
		h.restore_features()
	return party


func _test_high_levels() -> void:
	print("- Niveaux 1 à 20")
	check(GameData.XP_THRESHOLDS.size() == 20 and GameData.SPELL_SLOTS.size() == 20 and GameData.ENCOUNTER_XP.size() == 20, "tables complètes jusqu'à 20")
	for dd in range(1, GameData.MAX_DEPTH + 1):
		check(GameData.DEPTH_MONSTERS.has(dd) and GameData.DEPTH_BOSS.has(dd), "monstres de la profondeur %d" % dd)
		for k in GameData.DEPTH_MONSTERS[dd]:
			check(GameData.MONSTERS.has(k), "monstre inconnu %s" % k)
	for cls in GameData.CLASSES:
		for sp_id in GameData.CLASSES[cls]["spells"]:
			check(GameData.SPELLS.has(sp_id), "sort inconnu %s" % sp_id)
	var party := _leveled_party(20)
	var fighter: Creature = party[0]
	var cleric: Creature = party[1]
	var rogue: Creature = party[2]
	var wizard: Creature = party[3]
	check(wizard.level == 20 and wizard.spells().size() == 21, "le magicien 20 connaît 21 sorts (%d)" % wizard.spells().size())
	check(wizard.spell_cost("projectile_magique") == 0 and wizard.spell_cost("boule_de_feu") == 3, "Maîtrise des sorts")
	check(GameData.cantrip_dice("1d10", 20) == "4d10" and GameData.cantrip_dice("1d8", 5) == "2d8", "tours de magie renforcés")
	check(wizard.slots_max == 45, "45 emplacements au niveau 20")
	check(rogue.uses_left("luck") == 1 and GameData.sneak_dice(rogue.level) == 10, "roublard 20 : coup de chance, 10d6 sournois")
	check(cleric.uses_left("channel") == 1, "clerc : Renvoi des morts-vivants")
	var s := GameState.new()
	s.setup_new_game(party, 9)
	check(s.depth == 20, "profondeur 20 pour un groupe de niveau 20 (%d)" % s.depth)
	s.floor_num = GameData.FLOORS
	s.build_floor()
	var boss: Creature = null
	for m in s.monsters():
		if m.boss:
			boss = m
	check(boss != null and boss.mtype == "balor", "seigneur du donjon de profondeur 20 : balor")
	check(boss != null and boss.num_attacks() == 2, "attaques multiples des monstres")
	# Retour à la vie
	s.mode = GameState.EXPLORE
	rogue.dead = true
	rogue.hp = 0
	var slots_before := cleric.slots
	check(s.apply_action({"type": "spell", "spell": "retour_a_la_vie", "target": rogue.id, "actor": cleric.id}), "Retour à la vie lancé")
	check(not rogue.dead and rogue.hp == 1 and cleric.slots == slots_before - 3, "le roublard revient à la vie avec 1 PV")
	# Guérison suprême : soins au maximum
	fighter.hp = 1
	check(s.apply_action({"type": "spell", "spell": "soins", "target": fighter.id, "actor": cleric.id}), "Soins lancés")
	var expected := 1 + 8 + cleric.spell_mod() + 3
	check(fighter.hp == expected, "Soins au maximum + Disciple de la vie (%d attendu, %d obtenu)" % [expected, fighter.hp])
	check(not s.apply_action({"type": "spell", "spell": "boule_de_feu", "target": boss.id, "actor": wizard.id}), "pas de sort offensif hors combat")
	# Sauvegarde des nouvelles propriétés
	var restored := GameState.from_dict(str_to_var(var_to_str(s.to_dict())))
	check(restored.heroes()[0].uses_left("surge") == 2 and restored.get_creature(boss.id).multiattack == 2, "capacités et attaques multiples sauvegardées")
	# Montée de niveau progressive : niveaux 2 à 20 sans erreur, sorts appris au bon niveau.
	var w := Creature.make_hero("W", "elfe", "magicien", GameData.assign_scores("magicien", GameData.STANDARD_ARRAY))
	var s2 := GameState.new()
	s2.setup_new_game([w], 4)
	var prev_hp := w.max_hp
	for lv in range(2, 21):
		s2.gain_xp(w, GameData.XP_THRESHOLDS[lv - 1] - w.xp)
		check(w.level == lv and w.max_hp > prev_hp, "niveau %d atteint" % lv)
		prev_hp = w.max_hp
	check(w.spells().has("nuee_de_meteores") and w.abilities["int"] == 20, "magicien 20 : Nuée de météores, INT 20")


func _simulate_high_levels(specs: Array = []) -> void:
	print("- Parties simulées à haut niveau%s" % (" (%s)" % _classes_label(specs).substr(2) if not specs.is_empty() else ""))
	for level in [8, 14, 20]:
		var wins := 0
		var losses := 0
		var stuck := 0
		for seed_value in range(1, 9):
			var s := GameState.new()
			s.setup_new_game(_leveled_party(level, 4, specs), 1000 + seed_value)
			_play(s, 40000)
			if s.game_over:
				print("    défaite niveau %d : étage %d, profondeur %d" % [level, s.floor_num, s.depth])
			if s.victory:
				wins += 1
			elif s.game_over:
				losses += 1
			else:
				stuck += 1
				print("  partie bloquée : niveau %d, graine %d, étage %d, mode %s" % [level, seed_value, s.floor_num, s.mode])
		print("  niveau %d : %d victoires, %d défaites, %d bloquées sur 8" % [level, wins, losses, stuck])
		check(stuck == 0, "aucune partie bloquée au niveau %d" % level)


## Version anglaise : traductions chargées, parties complètes jouées en anglais (aucune erreur de
## format), journal sans français. Revient au français pour les autres tests.
func _test_english() -> void:
	print("- Version anglaise")
	TranslationServer.set_locale("en")
	check(Lang.current() == "en" and Lang.t("Guerrier") == "Fighter" and Lang.t("Réglages") == "Settings", "traduction anglaise chargée")
	check(Lang.f("%s attaque %s (%s) : %s%s%s = %d contre CA %d", ["Kai", "Gobelin", "Cimeterre", "d20(12)", "+4", "", 16, 15]).begins_with("Kai attacks Goblin (Scimitar)"),
		"phrase composée : gabarit et noms traduits")
	var specs := [[], NEW_PARTY, SRD_PARTY]
	var lines: Array = []
	for seed_value in range(1, 13):
		var s := GameState.new()
		s.setup_new_game(_party((seed_value % 4) + 1, specs[seed_value % 3]), seed_value, 3, ["facile", "normal", "difficile"][seed_value % 3])
		_play(s, 30000, lines)
	# Mots français courants (les noms des héros, eux, ne sont pas traduits : pas de test sur « é »).
	var french := RegEx.create_from_string("(?i)(\\b(les|des|est|une|avec|dans|sur|pour|contre|aucun|déjà|dégâts|tour|réussi|raté)\\b| à )")
	var bad: Array = lines.filter(func(l): return french.search(l) != null)
	for l in bad.slice(0, 15):
		print("  reste en français : ", l)
	check(lines.size() > 1000 and bad.is_empty(), "journal en anglais (%d lignes, %d en français)" % [lines.size(), bad.size()])
	TranslationServer.set_locale("fr")


func _simulate_many(diff: String = "normal", specs: Array = []) -> void:
	print("- Parties simulées (%s%s)" % [diff, _classes_label(specs)])
	var wins := 0
	var losses := 0
	var stuck := 0
	var floors_total := 0
	for seed_value in range(1, 41):
		var size := (seed_value % 4) + 1
		var s := GameState.new()
		s.setup_new_game(_party(size, specs), seed_value, 3, diff)
		var steps := _play(s, 30000)
		floors_total += s.floor_num
		if s.victory:
			wins += 1
		elif s.game_over:
			losses += 1
		else:
			stuck += 1
			print("  partie bloquée : graine %d, %d héros, étage %d, mode %s, pas %d" % [seed_value, size, s.floor_num, s.mode, steps])
		for c in s.creatures:
			check(c.hp <= c.max_hp, "PV > PV max (%s)" % c.name)
	print("  40 parties : %d victoires, %d défaites, %d bloquées, étage moyen atteint %.1f" % [wins, losses, stuck, floors_total / 40.0])
	check(stuck == 0, "aucune partie bloquée")


## Chapitres de la campagne joués par AutoPlayer avec un groupe du niveau conseillé : aucune partie
## bloquée, et un aperçu de l'équilibre (victoires, objectif rempli).
func _simulate_campaign() -> void:
	print("- Campagne simulée (groupe du niveau conseillé ; choix : Maëlle guide, Lanterne rendue, assaut préparé)")
	var chs := Campaign.chapters()
	var made := {"maelle": "guide", "lanterne": "nains", "faille": "preparer"}
	for i in chs.size():
		var lvl := int(chs[i]["level"])
		var wins := 0
		var goals := 0
		var stuck := 0
		var n := 16
		for seed_value in range(1, n + 1):
			var size := (seed_value % 2) + 3
			var s := GameState.new()
			s.setup_new_game(_leveled_party(lvl, size), 500 + seed_value, 3, "normal", "", Campaign.chapter_contract(i, Campaign.DEFAULT, made).merged({"prime": 100}))
			var steps := _play(s, 30000)
			if s.victory:
				wins += 1
				if s.contract_done():
					goals += 1
			elif not s.game_over:
				stuck += 1
				print("  partie bloquée : chapitre %d, graine %d, étage %d, mode %s, pas %d" % [i + 1, seed_value, s.floor_num, s.mode, steps])
		print("  chapitre %d (niveau %d, %d étages) : %d victoires / %d, objectif rempli %d" % [i + 1, lvl, int(chs[i]["floors"]), wins, n, goals])
		check(stuck == 0, "chapitre %d : aucune partie bloquée" % (i + 1))


## Équipement qu'un groupe aurait accumulé à ce niveau (marchand et butin) : meilleure armure,
## puis +1 au niveau 5, +2 au niveau 11, +3 au niveau 17.
func _gear_up(h: Creature, level: int) -> void:
	var bonus := 3 if level >= 17 else (2 if level >= 11 else (1 if level >= 5 else 0))
	var better := {"guerrier": "harnois", "clerc": "demi_plate", "roublard": "cuir_cloute", "paladin": "harnois", "rodeur": "cuir_cloute",
		"druide": "demi_plate", "barde": "cuir_cloute", "occultiste": "cuir_cloute"}
	if level >= 5 and better.has(h.cls):
		h.equipment["armure"] = {"id": better[h.cls], "bonus": 0}
	for slot in ["arme", "distance", "armure"]:
		if h.equipment.has(slot):
			h.equipment[slot]["bonus"] = bonus
	if level >= 8:
		h.equipment["amulette"] = {"id": "amulette", "bonus": bonus - 1}
