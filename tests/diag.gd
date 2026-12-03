extends SceneTree
## Diagnostic : joue une partie et affiche l'état régulièrement.

func _initialize() -> void:
	var specs := [["Brak", "nain", "guerrier"], ["Agathe", "humain", "clerc"], ["Pépin", "halfelin", "roublard"], ["Lia", "elfe", "magicien"]]
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	var n := int(args[1]) if args.size() > 1 else 2
	var party: Array = []
	for i in n:
		party.append(Creature.make_hero(specs[i][0], specs[i][1], specs[i][2], GameData.assign_scores(specs[i][2], GameData.STANDARD_ARRAY)))
	var s := GameState.new()
	s.setup_new_game(party, seed_value)
	var t0 := Time.get_ticks_msec()
	var last_log := 0
	for step in 4000:
		if s.game_over or s.victory:
			break
		if s.is_ai_turn():
			s.run_ai_turn()
		else:
			var a := AutoPlayer.next_action(s)
			if a.is_empty() or not s.apply_action(a):
				if s.mode == GameState.COMBAT:
					s.apply_action({"type": "end_turn"})
				else:
					print("bloqué en exploration, action ", a)
					break
		if step % 200 == 0:
			var lead := s.leader()
			print("pas %d  %d ms  étage %d  mode %s  round %d  chef %s  monstres %d" % [step, Time.get_ticks_msec() - t0, s.floor_num, s.mode, s.round_num, lead.pos if lead else "-", s.monsters().size()])
	for l in s.log_lines.slice(-70):
		print("   ", l)
	print("FIN étage %d victoire %s défaite %s en %d ms" % [s.floor_num, s.victory, s.game_over, Time.get_ticks_msec() - t0])
	quit()
