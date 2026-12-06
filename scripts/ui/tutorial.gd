extends PanelContainer
## Tutoriel de la première expédition : des conseils courts, chacun montré une seule fois, au
## moment où il sert (premier combat, premier héros blessé, premier escalier...).
## Actif d'office pour un nouveau joueur (aucune expédition, aucun héros expérimenté) ; « Revoir
## le tutoriel » dans les réglages le relance, le bouton « Désactiver » de la carte l'arrête.
## Carte affichée en bas à gauche de la carte du donjon : elle ne bloque ni le jeu ni le clavier.

signal acknowledged(id: String)

const SECTION := "tutoriel"
## Fichier séparé des réglages du son ; remplacé par les tests.
static var path := "user://tutoriel.cfg"

## Conseils de l'écran de jeu, par ordre de priorité quand plusieurs s'appliquent en même temps.
## Le texte peut contenir {nom}, {niveau} ou {etages}, fournis par l'écran de jeu.
const STEPS := [
	{"id": "exploration", "title": "Bienvenue dans le donjon",
		"text": "Le groupe suit son chef. Pour avancer, cliquez une case ou utilisez les flèches (ou ZQSD). Survolez une case ou une figurine pour la décrire. Le but : descendre jusqu'au seigneur du donjon, au dernier des {etages} étages. [b]F1[/b] affiche toutes les commandes."},
	{"id": "a_terre", "title": "Héros à terre",
		"text": "{nom} est tombé à 0 PV. À chacun de ses tours, il fait un jet contre la mort : trois échecs et il meurt. Soignez-le (potion, sort de soins) ou stabilisez-le au plus vite."},
	{"id": "combat", "title": "Le combat",
		"text": "Chacun agit à son tour, dans l'ordre d'initiative affiché à droite. À son tour, un héros peut se déplacer (cases éclairées) puis agir. Cliquez un monstre pour le cibler, puis cliquez-le encore (ou [b]F[/b]) pour l'attaquer. [b]Espace[/b] termine le tour."},
	{"id": "sorts", "title": "Les sorts",
		"text": "{nom} connaît des sorts : bouton « Sorts » ou touches [b]1[/b] à [b]9[/b]. La zone touchée s'affiche au survol ; cliquez pour lancer, clic droit ou [b]Échap[/b] pour annuler. Les emplacements de sorts reviennent au repos long."},
	{"id": "blesse", "title": "Se soigner",
		"text": "{nom} a perdu plus de la moitié de ses PV. En combat : une potion ([b]P[/b]) ou un sort de soins. Hors combat, le repos long ([b]R[/b], une fois par étage) rend tous les PV et les sorts."},
	{"id": "niveau", "title": "Niveau supérieur",
		"text": "{nom} passe au niveau {niveau} : plus de PV et, selon sa classe, de nouvelles capacités ou de nouveaux sorts. Les héros gardent leur progression s'ils reviennent vivants de l'expédition."},
	{"id": "contrat", "title": "Le contrat",
		"text": "L'objectif du contrat et son avancement s'affichent en haut du panneau de droite. Revenez victorieux, l'objectif rempli, pour toucher la prime."},
	{"id": "coffre", "title": "Un coffre",
		"text": "Marchez sur le coffre pour l'ouvrir. Les objets trouvés vont dans le sac du groupe ([b]I[/b]), où vous pouvez les équiper. L'or et le butin ne sont rapportés à la guilde qu'en cas de victoire."},
	{"id": "piege", "title": "Piège repéré",
		"text": "La case piégée est marquée sur la carte. Contournez-la, ou placez un héros à côté et appuyez sur [b]N[/b] pour tenter de la désamorcer (le roublard y excelle). [b]X[/b] fouille les alentours."},
	{"id": "escalier", "title": "L'escalier",
		"text": "Il mène à l'étage suivant, plus dangereux : [b]Entrée[/b], ou clic droit dessus puis « Descendre ». Explorez d'abord si vous voulez plus d'or et de PX. La partie est sauvegardée à chaque nouvel étage."},
]

## Conseils de l'écran de départ (choix du groupe).
const PARTY_EMPTY_TEXT := "Une expédition part avec 1 à 4 héros. Pour une première partie, prenez le groupe conseillé : un guerrier qui encaisse les coups, un clerc qui soigne, un magicien qui frappe de loin et un roublard qui repère les pièges. Vous pourrez recruter vos propres héros plus tard (« Recruter un héros »)."
const PARTY_TEXT := "Cliquez les figurines des héros qui partent (4 au plus) ; le n° 1 mène le groupe. La difficulté normale convient pour commencer, la facile pardonne davantage. Un contrat est facultatif : il ajoute un objectif et une prime. Puis « Partir à l'aventure ! »."
## Groupe conseillé : [race, classe].
const STARTER_PARTY := [["nain", "guerrier"], ["humain", "clerc"], ["elfe", "magicien"], ["halfelin", "roublard"]]

var step_id := ""
var _count: Label
var _title: Label
var _text: RichTextLabel
var ok_btn: Button
var off_btn: Button


# ---------------------------------------------------------------- état (fichier)

static func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(path)
	return cfg


## "auto" (nouveau joueur seulement), "oui" (relancé dans les réglages) ou "non" (désactivé).
static func mode() -> String:
	return str(_cfg().get_value(SECTION, "mode", "auto"))


static func set_mode(m: String) -> void:
	var cfg := _cfg()
	cfg.set_value(SECTION, "mode", m)
	cfg.save(path)


static func seen() -> Array:
	return _cfg().get_value(SECTION, "vus", [])


static func mark_seen(id: String) -> void:
	var cfg := _cfg()
	var vus: Array = cfg.get_value(SECTION, "vus", [])
	if not vus.has(id):
		vus.append(id)
	cfg.set_value(SECTION, "vus", vus)
	cfg.save(path)


## Relance le tutoriel depuis le début (bouton des réglages).
static func restart() -> void:
	var cfg := _cfg()
	cfg.set_value(SECTION, "mode", "oui")
	cfg.set_value(SECTION, "vus", [])
	cfg.save(path)


## Nouveau joueur : aucune expédition terminée et aucun héros expérimenté (une guilde d'avant
## les statistiques a des héros qui ont des PX).
static func is_new_player(guild: Guild) -> bool:
	if guild == null:
		return true
	if guild.stat("expeditions") > 0:
		return false
	for h in guild.heroes:
		if h.xp > 0 or h.level > 1:
			return false
	return true


static func is_active(guild: Guild) -> bool:
	match mode():
		"oui":
			return true
		"non":
			return false
	return is_new_player(guild)


## Premier conseil non vu dont la condition est remplie. facts : id -> valeurs du texte
## (Dictionary, éventuellement vide) pour chaque conseil qui s'applique maintenant.
static func next_step(facts: Dictionary) -> String:
	var vus := seen()
	for st in STEPS:
		if facts.has(st["id"]) and not vus.has(st["id"]):
			return st["id"]
	return ""


static func step(id: String) -> Dictionary:
	for st in STEPS:
		if st["id"] == id:
			return st
	return {}


## Recrute le groupe conseillé dans la guilde (noms tirés au sort, valeurs standard).
static func recruit_starter_party(guild: Guild, rng: RandomNumberGenerator = null) -> Array:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var used: Array = guild.heroes.map(func(h): return h.name)
	var out: Array = []
	for sp in STARTER_PARTY:
		var names: Array = GameData.NAMES[sp[0]].filter(func(n): return not used.has(n))
		if names.is_empty():
			names = GameData.NAMES[sp[0]]
		var nm: String = names[rng.randi_range(0, names.size() - 1)]
		used.append(nm)
		var h := Creature.make_hero(nm, sp[0], sp[1], GameData.assign_scores(sp[1], GameData.STANDARD_ARRAY))
		guild.recruit(h)
		out.append(h)
	return out


# ---------------------------------------------------------------- carte affichée en jeu

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(440, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14, 0.96)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 8
	add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 12)
	_count.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))
	box.add_child(_count)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 19)
	_title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(_title)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(412, 0)
	_text.add_theme_font_size_override("normal_font_size", 15)
	_text.add_theme_font_size_override("bold_font_size", 15)
	box.add_child(_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	# Pas de focus clavier : Espace et Entrée restent au jeu (fin du tour, descendre).
	ok_btn = Button.new()
	ok_btn.text = "Compris"
	ok_btn.focus_mode = Control.FOCUS_NONE
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.pressed.connect(_on_ok)
	row.add_child(ok_btn)
	off_btn = Button.new()
	off_btn.text = "Désactiver le tutoriel"
	off_btn.focus_mode = Control.FOCUS_NONE
	off_btn.tooltip_text = "Plus aucun conseil. « Revoir le tutoriel » dans les Réglages le relance."
	off_btn.pressed.connect(_on_off)
	row.add_child(off_btn)
	visible = false


## Montre le conseil id ; values remplit {nom}, {niveau}, {etages}.
func show_step(id: String, values: Dictionary = {}) -> void:
	var st := step(id)
	if st.is_empty():
		return
	step_id = id
	_count.text = Lang.f("Tutoriel · conseil %d sur %d", [mini(seen().size() + 1, STEPS.size()), STEPS.size()])
	_title.text = Lang.t(st["title"])
	_text.text = Lang.t(str(st["text"])).format(values)
	visible = true
	reset_size()


func text() -> String:
	return _title.text + "\n" + _text.get_parsed_text()


func _on_ok() -> void:
	if step_id != "":
		mark_seen(step_id)
	var id := step_id
	step_id = ""
	visible = false
	acknowledged.emit(id)


func _on_off() -> void:
	set_mode("non")
	step_id = ""
	visible = false
	acknowledged.emit("")
