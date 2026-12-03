extends SceneTree
## Tests sans affichage :
##   Godot --headless --path . -s tests/run_tests.gd
## Vérifie les dés, la sauvegarde/rechargement (et le déterminisme), puis simule
## des dizaines de parties complètes jouées par AutoPlayer.

var failures := 0


func _initialize() -> void:
	_test_dice()
	_test_rules()
	_test_save_roundtrip()
	_test_loot_equipment()
	_test_high_levels()
	_test_sounds()
	_test_difficulty()
	for diff in GameData.DIFFICULTY_ORDER:
		_simulate_many(diff)
	_simulate_high_levels()
	print("")
	print("==== %s ====" % ("TOUS LES TESTS PASSENT" if failures == 0 else "%d ÉCHEC(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  ÉCHEC : ", msg)


func _party(n: int) -> Array:
	var specs := [["Brak", "nain", "guerrier"], ["Agathe", "humain", "clerc"], ["Pépin", "halfelin", "roublard"], ["Lia", "elfe", "magicien"]]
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


func _play(s: GameState, max_steps: int) -> int:
	var steps := 0
	while steps < max_steps and not s.game_over and not s.victory:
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


## Groupe de 4 héros montés au niveau donné.
func _leveled_party(level: int, n: int = 4) -> Array:
	var party := _party(n)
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
	check(wizard.level == 20 and wizard.spells().size() == 11, "le magicien 20 connaît 11 sorts (%d)" % wizard.spells().size())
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


func _simulate_high_levels() -> void:
	print("- Parties simulées à haut niveau")
	for level in [8, 14, 20]:
		var wins := 0
		var losses := 0
		var stuck := 0
		for seed_value in range(1, 9):
			var s := GameState.new()
			s.setup_new_game(_leveled_party(level), 1000 + seed_value)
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


func _simulate_many(diff: String = "normal") -> void:
	print("- Parties simulées (%s)" % diff)
	var wins := 0
	var losses := 0
	var stuck := 0
	var floors_total := 0
	for seed_value in range(1, 41):
		var size := (seed_value % 4) + 1
		var s := GameState.new()
		s.setup_new_game(_party(size), seed_value, 3, diff)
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


## Équipement qu'un groupe aurait accumulé à ce niveau (marchand et butin) : meilleure armure,
## puis +1 au niveau 5, +2 au niveau 11, +3 au niveau 17.
func _gear_up(h: Creature, level: int) -> void:
	var bonus := 3 if level >= 17 else (2 if level >= 11 else (1 if level >= 5 else 0))
	var better := {"guerrier": "harnois", "clerc": "demi_plate", "roublard": "cuir_cloute"}
	if level >= 5 and better.has(h.cls):
		h.equipment["armure"] = {"id": better[h.cls], "bonus": 0}
	for slot in ["arme", "distance", "armure"]:
		if h.equipment.has(slot):
			h.equipment[slot]["bonus"] = bonus
	if level >= 8:
		h.equipment["amulette"] = {"id": "amulette", "bonus": bonus - 1}
