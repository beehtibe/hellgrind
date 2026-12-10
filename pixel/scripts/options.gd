class_name Options
extends RefCounted
## Escolhas do menu de configuracoes. Ficam em %APPDATA%\Godot\app_userdata\Hellgrind Pixel\opcoes.cfg

const PATH := "user://opcoes.cfg"
const DEFAULTS := {"tela_cheia": false, "fps": true, "ajuda": true, "zoom": 3.0, "nome": "", "servidor": "127.0.0.1",
		"volume": 100, "volume_drop": 100,
		"vida_monstros": "dano", "vida_heroi": "sempre"}     # "sempre", "dano" ou "nunca"

static var _values := {}
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if SaveGame.active and file.load(PATH) == OK:
		for key in DEFAULTS:
			if file.has_section_key("jogo", key):
				_values[key] = file.get_value("jogo", key)


## true se o jogador ja escolheu esse valor alguma vez.
static func chosen(key: String) -> bool:
	_load()
	return _values.has(key)


static func read(key: String) -> Variant:
	_load()
	return _values.get(key, DEFAULTS[key])


static func write(key: String, value: Variant) -> void:
	_load()
	# O salvamento automatico repete os mesmos valores: so vai ao disco o que mudou.
	if _values.has(key) and _values[key] == value:
		return
	_values[key] = value
	if not SaveGame.active:
		return
	var file := ConfigFile.new()
	for each in _values:
		file.set_value("jogo", each, _values[each])
	file.save(PATH)


static func fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


static func apply_fullscreen(wanted: bool) -> void:
	if wanted != fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wanted else DisplayServer.WINDOW_MODE_WINDOWED)


## Volume geral do jogo (0 a 100), no canal por onde saem todos os sons.
static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(int(read("volume")) / 100.0))


## A barra de vida deve aparecer? `key` e "vida_monstros" ou "vida_heroi".
static func shows_life(key: String, hurt: bool) -> bool:
	var mode: String = read(key)
	return mode == "sempre" or (mode == "dano" and hurt)
