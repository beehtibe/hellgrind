class_name Assets
extends RefCounted
## Carrega as artes em segundo plano logo que o jogo abre e as mantem na memoria.
## Assim equipar uma peca, abrir uma janela ou largar um item nao para o jogo para ler arquivo.

const FOLDERS := ["res://assets/ui/icones/", "res://assets/ui/hud/", "res://assets/monstros/", "res://assets/heroi/"]
# As telas de carregamento sao grandes: cada uma e lida so na hora de usar.

static var held := {}                 # caminho -> textura (guardar evita que o cache a solte)
static var _pending: Array = []
static var _started := false
static var _total := 0


static func start() -> void:
	if _started:
		return
	_started = true
	for folder in FOLDERS:
		for file in DirAccess.get_files_at(folder):
			var name: String = file.trim_suffix(".import").trim_suffix(".remap")
			if not name.ends_with(".png"):
				continue
			var path: String = folder + name
			if not held.has(path) and not _pending.has(path) and ResourceLoader.load_threaded_request(path) == OK:
				_pending.append(path)
	_total = _pending.size()


## Recolhe as artes que ja ficaram prontas, poucas por quadro (cada uma sobe para a placa de video).
static func poll(limit := 2) -> void:
	var taken := 0
	for path: String in _pending.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			held[path] = ResourceLoader.load_threaded_get(path)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pass
		else:
			continue
		_pending.erase(path)
		taken += 1
		if taken >= limit:
			return


## Quanto das artes ja chegou, de 0 a 1.
static func share() -> float:
	return 1.0 if _total == 0 else 1.0 - float(_pending.size()) / _total


static func ready() -> bool:
	return _started and _pending.is_empty()
