class_name SaveGame
extends RefCounted
## Partida salva: personagem, habilidades, itens, bau, chao e janela.
## Fica em %APPDATA%\Godot\app_userdata\Hellgrind Pixel\partida.save

const VERSION := 1

const SLOTS := 4
static var path := "user://partida.save"


## Escolhe a vaga (1 a 4). A vaga 1 e o arquivo antigo, entao quem ja tinha personagem o mantem.
static func use_slot(number: int) -> void:
	path = "user://partida.save" if number == 1 else "user://partida_%d.save" % number


static func path_of(number: int) -> String:
	return "user://partida.save" if number == 1 else "user://partida_%d.save" % number


## Apaga o personagem da vaga, com as copias de seguranca.
static func delete(number: int) -> void:
	flush()
	var file_path := path_of(number)
	for extra in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(file_path + extra):
			DirAccess.remove_absolute(file_path + extra)


## Resumo de uma vaga ({} se vazia), sem mexer na copia de seguranca.
static func peek(number: int) -> Dictionary:
	flush()
	var file_path := path_of(number)
	if not active or not FileAccess.file_exists(file_path):
		return {}
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = file.get_var()
	if not (data is Dictionary and data.has("hero")):
		return {}
	var equipped: Dictionary = data.get("equipped", {})
	for item: Dictionary in equipped.values():
		Items.migrate(item)
	return {"class": data.hero.get("class", "paladino"), "level": data.hero.get("level", 1), "xp": data.hero.get("xp", 0),
			"gold": data.get("gold", 0), "equipped": equipped, "place": _place_of(data),
			"selling": not data.get("stall", []).is_empty() and data.get("stall_server", "") != ""}


## Id do lugar onde a vaga escolhida vai abrir ("vila" ou o mapa), para a tela de carregamento.
static func place_id() -> String:
	flush()
	if not active or not FileAccess.file_exists(path):
		return "vila"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "vila"
	var data: Variant = file.get_var()
	if not data is Dictionary or Village.contains(data.get("player", {}).get("at", Village.START)):
		return "vila"
	var id: String = data.get("journey", {}).get("loaded", "")
	return id if Campaign.AREAS.has(id) else "vila"


## Onde o personagem parou: a vila ou o lugar da jornada que estava montado.
static func _place_of(data: Dictionary) -> String:
	var at: Vector3 = data.get("player", {}).get("at", Village.START)
	if Village.contains(at):
		return "Na vila"
	var id: String = data.get("journey", {}).get("loaded", "")
	return Campaign.AREAS.get(id, {}).get("name", "Na vila")


## Nas conferencias sem janela nada e lido nem gravado, para nao mexer na partida de quem joga.
static var active := DisplayServer.get_name() != "headless"


static var _task := -1          # gravacao em segundo plano ainda em andamento


## Espera a gravacao em segundo plano terminar.
static func flush() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func write(data: Dictionary) -> bool:
	if not active:
		return false
	flush()
	data["version"] = VERSION
	return _store(data, path)


## Grava sem parar o jogo. Leva uma copia, que o jogo nao mexe enquanto o disco trabalha.
static func write_later(data: Dictionary) -> void:
	if not active:
		return
	flush()
	data["version"] = VERSION
	_task = WorkerThreadPool.add_task(_store.bind(data.duplicate(true), path))


static func _store(data: Dictionary, target: String) -> bool:
	# Grava ao lado e so depois troca, para uma queda no meio nao estragar a partida.
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(data)
	file.close()
	return DirAccess.rename_absolute(temporary, target) == OK


## Vazio se nao ha partida salva. Guarda uma copia (.bak) do que foi lido.
static func read() -> Dictionary:
	flush()
	if not active or not FileAccess.file_exists(path):
		return {}
	DirAccess.copy_absolute(path, path + ".bak")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = file.get_var()
	if data is Dictionary and data.get("version", 0) == VERSION:
		return data
	push_warning("Partida salva ilegivel; ha uma copia em " + path + ".bak")
	return {}


static func collect(hero: Hero, inventory: Inventory, loot: Loot, player: Player) -> Dictionary:
	return {
		"hero": {
			"class": hero.class_id, "level": hero.level, "xp": hero.xp, "life": hero.life, "mana": hero.mana,
			"flasks": hero.flasks.duplicate(), "points": hero.points, "levels": hero.levels.duplicate(), "bar": Array(hero.bar), "mouse": hero.mouse.duplicate(),
			"ascended": hero.ascended.duplicate(), "asc_quest": hero.asc_quest,
		},
		"bag": inventory.bag.duplicate(true),
		"stash_tabs": inventory.tabs.duplicate(true),
		"pouch": inventory.pouch.duplicate(),
		"gold": inventory.gold,
		"stall": inventory.stall.duplicate(true),
		"stall_key": inventory.stall_key,
		"stall_server": inventory.stall_server,
		"dust": inventory.dust,
		"shop_bought": inventory.bought.duplicate(),
		"shop_stock": inventory.stock.duplicate(true),
		"shop_for": inventory.stock_for,
		"equipped": inventory.equipped.duplicate(true),
		"held": inventory.held.duplicate(true),
		"anvil": inventory.anvil.duplicate(true),
		"anvil_from": inventory.anvil_from.duplicate(),
		"ground": loot.drops.filter(func(d): return not d.has("uid")).map(func(d): return {"item": d.item, "at": d.at}),
		"player": {"at": player.pos, "facing": player.facing, "running": player.running},
	}


## Devolve personagem e itens. O chao e recriado aqui; o visual do boneco fica com quem chamou.
static func apply(data: Dictionary, hero: Hero, inventory: Inventory, loot: Loot, player: Player) -> void:
	# Partidas de antes das raridades: converte os itens para o formato novo.
	# O bau de uma aba so vira a primeira das quatro.
	var tabs: Array = data.stash_tabs if data.has("stash_tabs") else [data.get("stash", []), [], [], []]
	for list in tabs + [data.bag]:
		for entry in list:
			Items.migrate(entry.item)
	for item in data.equipped.values() + [data.held, data.get("anvil", {})]:
		Items.migrate(item)
	for drop in data.ground:
		Items.migrate(drop.item)
	inventory.bag = data.bag
	inventory.tabs = tabs
	inventory.reseat_staffs()
	inventory.pouch = data.get("pouch", {})
	var carried: Array = data.equipped.values() + [data.held, data.get("anvil", {})]
	for list in tabs + [data.bag, data.ground]:
		carried.append_array(list.map(func(e): return e.item))
	for item: Dictionary in carried:
		for stone in Items.trim_sockets(item):
			inventory.store_stone(stone)
	inventory.gold = data.get("gold", 0)
	inventory.dust = data.get("dust", 0)
	inventory.bought = data.get("shop_bought", [])
	inventory.stock = data.get("shop_stock", [])
	inventory.stock_for = data.get("shop_for", "")
	if data.has("scrolls"):          # partida antiga: os pergaminhos eram um numero solto
		inventory.scrolls = data.scrolls
	inventory.equipped = data.equipped
	inventory.forget_totals()
	var saved: Dictionary = data.hero
	hero.class_id = saved.get("class", "paladino")
	hero.level = saved.level
	hero.xp = saved.xp
	hero.points = saved.points
	hero.flasks = saved.get("flasks", {"vida": Hero.FLASK_MAX, "mana": Hero.FLASK_MAX})
	hero.levels = saved.levels
	# Habilidades que deixaram de existir saem da ascensao.
	hero.ascended = {}
	for id: String in saved.get("ascended", {}):
		if Ascension.can_ascend(id):
			hero.ascended[id] = int(saved.ascended[id])
	hero.asc_quest = saved.get("asc_quest", "") if Ascension.can_ascend(saved.get("asc_quest", "")) else ""
	hero._asc_dirty = true
	hero.bar.assign(saved.bar)
	hero.default_mouse()
	if saved.has("mouse"):
		hero.mouse = saved.mouse
	hero.bar.resize(Hero.BAR_SLOTS)        # partidas com a barra de 5 ganham o sexto espaco
	hero.life = saved.life if saved.life > 0.0 else hero.max_life()
	hero.mana = saved.mana
	hero.es = hero.max_es()
	for drop in data.ground:
		loot.spawn(drop.item, drop.at, true)
	if not data.held.is_empty() and not inventory.take_back(data.held):
		loot.spawn(data.held, data.player.at, true)
	# Saiu do jogo com uma peca na bigorna: ela volta para o corpo ou para a mochila.
	var anvil: Dictionary = data.get("anvil", {})
	if not anvil.is_empty():
		var slot: String = data.get("anvil_from", {}).get("slot", "")
		if slot != "" and not inventory.equipped.has(slot):
			inventory.equipped[slot] = anvil
		elif not inventory.take_back(anvil):
			loot.spawn(anvil, data.player.at, true)
	# Saiu com a lojinha aberta: os itens estao no servidor, vendendo. Aqui fica a lista para o acerto.
	inventory.stall = data.get("stall", [])
	inventory.stall_key = data.get("stall_key", "")
	inventory.stall_server = data.get("stall_server", "")
	for entry: Dictionary in inventory.stall:
		Items.migrate(entry.item)
	if inventory.stall_server == "":
		for entry: Dictionary in inventory.stall:
			if not inventory.take_back(entry.item):
				loot.spawn(entry.item, data.player.at, true)
		inventory.stall = []
	player.pos = data.player.at
	player.face_now(data.player.facing)
	player.running = data.player.running
	player.sync()
