class_name Dice
extends RefCounted
## Lanceur de dés à graine reproductible : la même graine redonne la même partie,
## ce qui servira à synchroniser/rejouer une partie en multijoueur.

var rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value


func d(sides: int) -> int:
	return rng.randi_range(1, sides)


## Décompose une expression « 2d6+3 » en {count, sides, mod}.
static func parse(expr: String) -> Dictionary:
	var e := expr.replace(" ", "").to_lower()
	var mod := 0
	var cut := -1
	for i in range(1, e.length()):
		if e[i] == "+" or e[i] == "-":
			cut = i
			break
	var core := e
	if cut >= 0:
		var sgn := 1 if e[cut] == "+" else -1
		mod = sgn * e.substr(cut + 1).to_int()
		core = e.substr(0, cut)
	var dpos := core.find("d")
	if dpos < 0:
		return {"count": 0, "sides": 0, "mod": core.to_int() + mod}
	var count := 1
	if dpos > 0:
		count = core.substr(0, dpos).to_int()
	return {"count": count, "sides": core.substr(dpos + 1).to_int(), "mod": mod}


## Lance une expression. crit = nombre de dés doublé (coup critique).
## Retourne {total, text, rolls} ; text ressemble à « 2d6(4, 1)+3 ».
func roll(expr: String, crit: bool = false, extra_mod: int = 0) -> Dictionary:
	var p := parse(expr)
	var count: int = p["count"] * (2 if crit else 1)
	var sides: int = p["sides"]
	var m: int = p["mod"] + extra_mod
	var rolls: Array = []
	var total := m
	for i in count:
		var r := d(sides)
		rolls.append(r)
		total += r
	var text := ""
	if count > 0:
		var parts: Array = []
		for r in rolls:
			parts.append(str(r))
		text = "%dd%d(%s)" % [count, sides, ", ".join(parts)]
		if m != 0:
			text += GameData.signed(m)
	else:
		text = str(m)
	return {"total": total, "text": text, "rolls": rolls}


## 4d6 en gardant les 3 meilleurs : {total, text}.
func roll_ability() -> Dictionary:
	var rolls: Array = []
	for i in 4:
		rolls.append(d(6))
	var sorted := rolls.duplicate()
	sorted.sort()
	var total: int = sorted[1] + sorted[2] + sorted[3]
	return {"total": total, "text": "%d (%s)" % [total, ", ".join(rolls.map(func(x): return str(x)))]}
