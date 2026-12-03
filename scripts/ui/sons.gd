extends Node
## Sons du jeu (autoload « Sons ») : bruitages et musiques d'ambiance en boucle, en fondu enchaîné.
##   Bruitages : res://assets/sons/<id>.wav   Musiques : res://assets/musiques/<id>.ogg
## Un fichier absent est ignoré sans erreur. Les bruitages déclenchés par la partie arrivent par
## Session.sounds_played ; chaque bouton de l'interface fait un petit clic.
## Réglages (volumes de 0 à 1, coupure) enregistrés dans user://reglages.cfg.

const SFX_DIR := "res://assets/sons/"
const MUSIC_DIR := "res://assets/musiques/"
const VOICES := 8           # bruitages simultanés
const STAGGER := 0.18       # écart entre bruitages d'une même action (s)
const FADE := 1.5           # fondu enchaîné des musiques (s)
const SILENT_DB := -50.0
## Bruitages fréquents ou de fond, joués moins fort (dB).
const GAIN := {"pas": -9.0, "clic": -8.0, "repos": -3.0}

## Fichier des réglages (les tests en utilisent un autre pour ne pas toucher à ceux du joueur).
var settings_path := "user://reglages.cfg"
var music_volume := 0.6
var sfx_volume := 0.8
var muted := false

var _cache := {}
var _voices: Array = []
var _next_voice := 0
var _music: Array = []      # deux lecteurs : celui qui joue et celui qui prend le relais
var _music_name := ""
var _tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus("Musique")
	_make_bus("Effets")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Effets"
		add_child(p)
		_voices.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Musique"
		m.volume_db = SILENT_DB
		add_child(m)
		_music.append(m)
	load_settings()
	Session.sounds_played.connect(play_list)
	get_tree().node_added.connect(_on_node_added)


func _make_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


# ---------------------------------------------------------------- bruitages

func play(id: String, delay: float = 0.0) -> void:
	var s := _stream(SFX_DIR + id + ".wav")
	if s == null:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var p: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	p.stream = s
	p.volume_db = GAIN.get(id, 0.0)
	p.pitch_scale = randf_range(0.94, 1.06)   # évite l'effet « disque rayé » sur les sons répétés
	p.play()


func play_list(ids: Array) -> void:
	for i in ids.size():
		play(ids[i], i * STAGGER)


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(play.bind("clic"))


# ---------------------------------------------------------------- musique

## Change de musique en fondu enchaîné ; "" coupe la musique. Sans effet si elle joue déjà.
func play_music(music_name: String) -> void:
	if music_name == _music_name:
		return
	_music_name = music_name
	var old: AudioStreamPlayer = _music[0]
	var new: AudioStreamPlayer = _music[1]
	_music.reverse()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(old, "volume_db", SILENT_DB, FADE)
	var s := _stream(MUSIC_DIR + music_name + ".ogg") if music_name != "" else null
	if s != null:
		if "loop" in s:
			s.loop = true
		new.stream = s
		new.volume_db = SILENT_DB
		new.play()
		_tween.tween_property(new, "volume_db", 0.0, FADE)
	else:
		new.stop()
	_tween.chain().tween_callback(old.stop)


func current_music() -> String:
	return _music_name


# ---------------------------------------------------------------- réglages

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply()


func set_muted(m: bool) -> void:
	muted = m
	_apply()


func _apply() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musique"), linear_to_db(maxf(music_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Effets"), linear_to_db(maxf(sfx_volume, 0.0001)))
	AudioServer.set_bus_mute(0, muted)
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	cfg.set_value("son", "musique", music_volume)
	cfg.set_value("son", "effets", sfx_volume)
	cfg.set_value("son", "coupe", muted)
	cfg.save(settings_path)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		music_volume = cfg.get_value("son", "musique", music_volume)
		sfx_volume = cfg.get_value("son", "effets", sfx_volume)
		muted = cfg.get_value("son", "coupe", muted)
	_apply()
