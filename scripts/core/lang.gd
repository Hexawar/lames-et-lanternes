class_name Lang
## Langue du jeu. Le français est la langue source : chaque texte français du code sert
## d'identifiant, et locale/en.po en donne la traduction anglaise.
## Godot traduit tout seul le texte fixe des Label, Button et infobulles ; les phrases composées
## (« %s frappe ») passent par Lang.f(), qui traduit le gabarit et ses morceaux de texte.
## Choix enregistré dans user://langue.cfg : "auto" suit la langue du système (français si le
## système est en français, anglais sinon).

const LANGUAGES := {"fr": "Français", "en": "English"}
const SECTION := "langue"

## Remplacé par les tests.
static var path := "user://langue.cfg"


## "auto", "fr" ou "en".
static func setting() -> String:
	var cfg := ConfigFile.new()
	cfg.load(path)
	var v := str(cfg.get_value(SECTION, "langue", "auto"))
	return v if v == "auto" or LANGUAGES.has(v) else "auto"


static func system_language() -> String:
	return "fr" if OS.get_locale_language() == "fr" else "en"


## Langue effective d'un réglage ("auto" résolu).
static func resolve(v: String) -> String:
	return system_language() if v == "auto" else v


## Applique la langue enregistrée (au lancement du jeu).
static func apply() -> void:
	TranslationServer.set_locale(resolve(setting()))


## Change de langue ; save = false pour ne rien écrire (tests).
static func set_language(v: String, save := true) -> void:
	if save:
		var cfg := ConfigFile.new()
		cfg.load(path)
		cfg.set_value(SECTION, "langue", v)
		cfg.save(path)
	TranslationServer.set_locale(resolve(v))


## Langue en cours ("fr" ou "en").
static func current() -> String:
	return "fr" if TranslationServer.get_locale().begins_with("fr") else "en"


static func is_french() -> bool:
	return current() == "fr"


## Traduction d'un texte français (inchangé en français ou sans traduction connue).
static func t(s: String) -> String:
	return TranslationServer.translate(s)


## Phrase composée : traduit le gabarit, puis chaque argument texte qui a une traduction
## (nom de monstre, d'objet, de sort...) ; les nombres et les noms des héros restent tels quels.
static func f(fmt: String, args: Array) -> String:
	var out: Array = []
	for a in args:
		out.append(TranslationServer.translate(a) if a is String or a is StringName else a)
	return TranslationServer.translate(fmt) % out
