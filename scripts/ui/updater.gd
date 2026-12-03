extends Control
## Mise à jour automatique de la version Windows exportée.
## Au lancement, demande à GitHub la dernière version publiée ; si elle est plus récente que
## celle du jeu, prévient le joueur, télécharge le zip de la release, vérifie son empreinte
## SHA-256, remplace l'exécutable (renommé en .old, supprimé au lancement suivant) et relance
## le jeu. Les sauvegardes, la guilde et les réglages (user://) ne sont pas touchés.
## Sans réseau, ou si GitHub ne répond pas, le jeu démarre normalement sans rien afficher.

signal finished   # plus rien à faire : jeu à jour, hors ligne, ou échec signalé et refermé

const API_URL := "https://api.github.com/repos/Hexawar/lames-et-lanternes/releases/latest"
const ASSET_SUFFIX := "-windows.zip"
const ZIP_NAME := "maj_lames_et_lanternes.zip"
const HEADERS := ["User-Agent: LamesEtLanternes-maj", "Accept: application/vnd.github+json"]

var source_url := API_URL
var _http: HTTPRequest
var _tag := ""
var _asset: Dictionary = {}
var _downloading := false
var _title: Label
var _text: Label
var _bar: ProgressBar
var _status: Label
var _btn: Button


# --- utilitaires (testés sans réseau) ---

## Version du jeu en cours (réglage application/config/version, au format AAAA.MM.JJ.x).
static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## « 2026.12.03.1 » ou « v2026.12.03.1 » -> [2026, 12, 3, 1].
static func parse_version(v: String) -> Array:
	var out: Array = []
	for part in v.strip_edges().trim_prefix("v").split("."):
		out.append(part.to_int())
	return out


## Vrai si la version remote est strictement plus récente que local.
static func is_newer(remote: String, local: String) -> bool:
	var a := parse_version(remote)
	var b := parse_version(local)
	for i in maxi(a.size(), b.size()):
		var x: int = a[i] if i < a.size() else 0
		var y: int = b[i] if i < b.size() else 0
		if x != y:
			return x > y
	return false


## Fichier de la release à télécharger : le zip Windows.
static func pick_asset(release: Dictionary) -> Dictionary:
	for a in release.get("assets", []):
		if a is Dictionary and str(a.get("name", "")).ends_with(ASSET_SUFFIX):
			return a
	return {}


## Seul un jeu exporté pour Windows se met à jour : lancé depuis l'éditeur ou les sources,
## l'exécutable est Godot lui-même et ne doit surtout pas être remplacé.
static func can_self_update() -> bool:
	return OS.has_feature("template") and OS.get_name() == "Windows"


## Supprime les restes d'une mise à jour précédente (ancien exécutable, zip téléchargé).
static func cleanup() -> void:
	var exe := OS.get_executable_path()
	for p in [exe + ".old", exe + ".new", exe.get_base_dir().path_join(ZIP_NAME)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# --- déroulement ---

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # bloque le menu pendant la mise à jour
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_text)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 22)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ffd75e")
	fill.set_corner_radius_all(4)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.22, 0.22, 0.27)
	track.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", track)
	box.add_child(_bar)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	box.add_child(_status)
	_btn = Button.new()
	_btn.text = "Continuer"
	_btn.custom_minimum_size = Vector2(0, 42)
	_btn.visible = false
	_btn.pressed.connect(_close)
	box.add_child(_btn)


## Lance la vérification auprès de GitHub (silencieuse tant qu'il n'y a rien de nouveau).
func check() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)
	_http.request_completed.connect(_on_release)
	if _http.request(source_url, PackedStringArray(HEADERS)) != OK:
		_close()


## Message affiché au premier lancement qui suit une mise à jour réussie.
func show_done(tag: String) -> void:
	visible = true
	_title.text = "Mise à jour terminée"
	_text.text = "Lames & Lanternes est maintenant en version %s. Vos héros et vos sauvegardes sont conservés." % tag
	_bar.visible = false
	_status.visible = false
	_btn.text = "Jouer"
	_btn.visible = true
	_btn.grab_focus()


func _on_release(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_http.request_completed.disconnect(_on_release)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_close()   # hors ligne, GitHub indisponible ou limite d'appels : on joue avec la version actuelle
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:
		_close()
		return
	_tag = str(data.get("tag_name", ""))
	_asset = pick_asset(data)
	if _tag == "" or _asset.is_empty() or not is_newer(_tag, current_version()):
		_close()
		return
	visible = true
	_title.text = "Nouvelle version disponible"
	_text.text = ("La version %s de Lames & Lanternes est disponible (vous avez la %s).\n" +
		"Le jeu se met à jour puis redémarre tout seul. Vos héros, vos sauvegardes et vos réglages sont conservés.") \
		% [_tag, current_version()]
	_download()


func _download() -> void:
	var zip_path := OS.get_executable_path().get_base_dir().path_join(ZIP_NAME)
	var probe := FileAccess.open(zip_path, FileAccess.WRITE)
	if probe == null:
		_fail("Le dossier du jeu est protégé en écriture (%s). Téléchargez la nouvelle version sur la page du jeu." %
			OS.get_executable_path().get_base_dir())
		return
	probe.close()
	_http.download_file = zip_path
	_http.timeout = 0.0   # gros fichier : pas de délai maximal
	_http.use_threads = true
	_http.request_completed.connect(_on_downloaded)
	if _http.request(str(_asset.get("browser_download_url", "")), PackedStringArray(HEADERS)) != OK:
		_fail("Téléchargement impossible.")
		return
	_downloading = true
	_status.text = "Téléchargement…"


func _process(_delta: float) -> void:
	if not _downloading:
		return
	var total := _http.get_body_size()
	if total <= 0:
		total = int(_asset.get("size", 0))
	var got := _http.get_downloaded_bytes()
	if total > 0:
		_bar.value = clampf(float(got) / float(total), 0.0, 1.0)
		_status.text = "Téléchargement : %.1f / %.1f Mo" % [got / 1048576.0, total / 1048576.0]


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_downloading = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("Téléchargement interrompu (erreur %d, code %d)." % [result, code])
		return
	_bar.value = 1.0
	_status.text = "Vérification et installation…"
	await get_tree().process_frame
	await get_tree().process_frame
	var err := _install(_http.download_file)
	if err != "":
		_fail(err)
		return
	_status.text = "Mise à jour installée : redémarrage…"
	await get_tree().create_timer(1.2).timeout
	_restart()


## Vérifie le zip téléchargé et remplace l'exécutable. Renvoie "" si tout va bien, sinon l'erreur.
func _install(zip_path: String) -> String:
	var digest := str(_asset.get("digest", ""))
	if digest.begins_with("sha256:") and _sha256(zip_path) != digest.substr(7).to_lower():
		return "Le fichier téléchargé est corrompu : mise à jour annulée."
	var exe := OS.get_executable_path()
	var dir := exe.get_base_dir()
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return "Archive de mise à jour illisible."
	var found := false
	for f in zip.get_files():
		if f.ends_with("/"):
			continue
		var name := f.get_file()   # nom seul : rien ne peut être écrit hors du dossier du jeu
		var dest := exe + ".new" if name.get_extension().to_lower() == "exe" else dir.path_join(name)
		var out := FileAccess.open(dest, FileAccess.WRITE)
		if out == null:
			zip.close()
			return "Impossible d'écrire %s." % dest
		out.store_buffer(zip.read_file(f))
		out.close()
		found = found or dest == exe + ".new"
	zip.close()
	DirAccess.remove_absolute(zip_path)
	if not found:
		return "L'archive ne contient pas le jeu."
	# Windows permet de renommer l'exécutable en cours d'utilisation, pas de l'écraser.
	if FileAccess.file_exists(exe + ".old"):
		DirAccess.remove_absolute(exe + ".old")
	if DirAccess.rename_absolute(exe, exe + ".old") != OK:
		DirAccess.remove_absolute(exe + ".new")
		return "Impossible de remplacer l'exécutable du jeu."
	if DirAccess.rename_absolute(exe + ".new", exe) != OK:
		DirAccess.rename_absolute(exe + ".old", exe)   # on remet l'ancienne version en place
		DirAccess.remove_absolute(exe + ".new")
		return "Impossible d'installer la nouvelle version."
	return ""


static func _sha256(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		ctx.update(f.get_buffer(1 << 20))
	f.close()
	return ctx.finish().hex_encode()


## Relance le nouvel exécutable avec les mêmes arguments, puis ferme celui-ci.
func _restart() -> void:
	var args := Array(OS.get_cmdline_args())
	args.append("--")
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--apres-maj="):
			args.append(a)
	args.append("--apres-maj=" + _tag)
	OS.create_process(OS.get_executable_path(), PackedStringArray(args))
	get_tree().quit()


func _fail(msg: String) -> void:
	_downloading = false
	if _http != null:
		_http.cancel_request()
	var zip_path := OS.get_executable_path().get_base_dir().path_join(ZIP_NAME)
	for p in [zip_path, OS.get_executable_path() + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	visible = true
	if _title.text == "":
		_title.text = "Mise à jour"
	_bar.visible = false
	_status.text = msg + "\nLe jeu continue avec la version actuelle."
	_status.add_theme_color_override("font_color", Color("#ff9a50"))
	_btn.text = "Continuer"
	_btn.visible = true
	_btn.grab_focus()


func _close() -> void:
	finished.emit()
	queue_free()
