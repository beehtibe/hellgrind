extends Node
## O online (autoload "Net"). O mesmo arquivo faz o servidor e o cliente, porque as chamadas pela rede
## precisam existir dos dois lados.
##
## O servidor so cuida de quem esta conectado, dos grupos e de quem esta em cada lugar, e repassa as
## mensagens. Os monstros de um mapa sao simulados no computador de UM jogador de la (o "dono"); os outros
## do grupo recebem as posicoes e mandam os golpes para ele. O personagem continua salvo no PC de cada um.

const PORT := 7777
const VERSION := 15             # aumente quando as mensagens mudarem: versoes diferentes nao se conectam
const MAX_PLAYERS := 32
const STATUS_PORT := 7778       # o servidor responde aqui se esta ligado e quantos jogam (lista do Jogar Online)
const STATUS_ASK := "HELLGRIND?"
const PARTY_MAX := 4
const CONNECT_TIMEOUT := 8.0
const GROUND_MAX := 150         # itens no chao por lugar; o mais antigo some
const TRADE_MAX := 20
const SHOP_MAX := 20            # itens na lojinha de um jogador
const SHOP_PRICE_MAX := 9999999
const SHOP_LIMIT := 100         # lojinhas guardadas no servidor
const SHOP_FILE := "user://lojas.save"
## as moedas que uma lojinha aceita: ouro ou um dos orbes
const SHOP_COINS := ["ouro", "orbe_corrompido", "orbe_engaste", "orbe_destino", "orbe_exaltacao", "orbe_purificacao", "orbe_selo", "orbe_criacao"]
const ROSTER_EVERY := 0.25      # a lista de quem esta online sai junta, no maximo 4 vezes por segundo
# Queda sem aviso (PC travou, internet caiu): em quantos ms a outra ponta desiste.
const DEAD_MIN := 6000
const DEAD_MAX := 15000
## Chefe Mundial: abre um portal na vila a cada hora cheia; quem entra divide o mesmo mapa (sem grupo).
const BOSS_AREA := "mundial"
const BOSS_LASTS := 1800.0      # segundos ate o chefe fugir
const BOSS_RANKING := 10        # quantos aparecem no placar

# ------------------------------------------------------------------ avisos (cliente)
signal connected
signal failed(reason: String)
signal dropped
signal roster_changed
signal party_changed
signal invited(from: int, who: String)
signal notice(text: String)
signal placed(info: Dictionary)              # {"area", "seed", "dead", "host"}
signal host_changed(host: int)
signal portals_changed
signal peer_here(id: int, data: Dictionary)
signal peer_gone(id: int)
signal peer_state(id: int, data: Array)
signal peer_look(id: int, look: Dictionary)
signal world_message(from: int, kind: String, data: Array)
signal ground_added(uid: int, area: String, item: Dictionary, at: Vector3)
signal ground_gone(uid: int)
signal ground_taken(uid: int, item: Dictionary)
signal trade_asked(from: int, who: String)
signal trade_opened(who: String)
signal trade_state(rev: int, items: Array, gold: int, mine: bool, theirs: bool)
signal trade_done(items: Array, gold: int)
signal trade_cancelled(reason: String)
signal shop_sign(id: int, title: String)       # "" = a lojinha fechou
signal shop_goods(seller: int, title: String, goods: Array)
signal shop_sold(listing: int, buyer: String)
signal shop_bought(item: Dictionary)
signal shop_refused(reason: String)
## a MINHA lojinha fechou: `sales` = [{"id", "buyer"}] vendidos; o resto volta
signal shop_closed(key: String, reason: String, sales: Array)
signal shop_resumed(key: String, sales: Array)   # voltei e ela continua aberta
signal welcomed
## o Chefe Mundial mudou: abriu, mudou o placar, morreu ou fugiu (ver `boss`)
signal boss_changed
# ------------------------------------------------------------------ avisos (servidor)
signal server_log(text: String)

var is_server := false
var status := "off"             # "off", "connecting", "on"
var my_name := "Herói"
var roster := {}                # id -> {"name", "class", "level", "area", "party"}
var party := {}                 # {} ou {"leader", "members": [ids]}
var area := ""                  # o lugar pedido por ultimo ("vila" ou id do mapa)
var host := 0                   # quem simula os monstros do lugar
var portals := {}               # companheiro de grupo -> {"area", "at", "seed"} do portal que ele abriu
var server_id := ""             # qual servidor e este (as lojinhas ficam guardadas nele)
var server_name := ""           # o nome dele na lista do Jogar Online ("Mascote")
var _status := PacketPeerUDP.new()
## Chefe Mundial, como o servidor contou: {"id", "state" ("aberto", "derrotado", "fugiu"), "level", "ends" (relogio
## deste PC, em segundos), "ranking" [[nome, dano]], "inside" (quantos estao la)}. {} = nunca abriu.
var boss := {}

var _wait := 0.0
var _address := ""              # o ultimo servidor, para reconectar
var _roster_dirty := false
var _roster_in := 0.0

# servidor
var _players := {}              # id -> {"name", "class", "level", "look", "state", "party", "key", "area"}
var _parties := {}              # numero -> {"members": [], "leader", "instances": {area: {"seed", "dead"}}}
var _places := {}               # chave -> {"members": [], "host", "record"}
var _invites := {}              # convidado -> {quem convidou: true}
var _next_party := 1
var _ground := {}               # chave do lugar -> {numero: [item, onde]}
var _next_uid := 1
# lojinhas: continuam depois que o dono sai, e vao para o disco
var _stalls := {}               # chave -> {"seller", "owner", "title", "goods", "sales", "card", "closed", "viewers"}
var _next_seller := -1          # o boneco de quem saiu tem numero negativo
var _trade_asks := {}           # convidado -> quem pediu
var _trades := {}               # jogador -> mesa (a mesma para os dois)
# Chefe Mundial (servidor)
var _boss := {}                 # {"id", "state", "level", "ends" (unix), "record" {"seed", "dead", "difficulty"}}
var _boss_damage := {}          # nome -> dano no chefe desta vez
var _boss_hour := -1            # a hora cheia que ja abriu
var _boss_dirty := false
var _boss_tick := 0.0
var _bots: Bots                 # jogadores de mentira (so no servidor)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _give_up("Não consegui falar com o servidor"))
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.peer_connected.connect(func(id):
		if is_server:
			_set_patience(id))


func online() -> bool:
	return status == "on" and not is_server


func my_id() -> int:
	return multiplayer.get_unique_id()


func in_party(id: int) -> bool:
	return not party.is_empty() and id in party.members


# ------------------------------------------------------------------ ligar e desligar

func start_server(port := PORT) -> String:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS)
	if error != OK:
		return "Não abriu a porta %d (%s). Já há um servidor ligado?" % [port, error_string(error)]
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	_status.bind(STATUS_PORT)
	is_server = true
	status = "on"
	_load_stalls()
	_bots = Bots.new()
	add_child(_bots)
	return ""


## `address` pode ser "ip", "nome" ou "ip:porta".
func join(address: String, player_name: String) -> void:
	leave()
	var port := PORT
	var host_name := address.strip_edges()
	if host_name.count(":") == 1:
		port = host_name.get_slice(":", 1).to_int()
		host_name = host_name.get_slice(":", 0)
	my_name = player_name.strip_edges()
	_address = address
	var peer := ENetMultiplayerPeer.new()
	if host_name == "" or peer.create_client(host_name, port) != OK:
		failed.emit("Endereço inválido")
		return
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	status = "connecting"
	_wait = CONNECT_TIMEOUT


## Tenta de novo o ultimo servidor.
func rejoin() -> void:
	join(_address, my_name)


func _set_patience(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null and peer.get_peer(id) != null:
		peer.get_peer(id).set_timeout(32, DEAD_MIN, DEAD_MAX)


## Quem pergunta "HELLGRIND?" recebe o nome do servidor, quantos jogam e a versao das mensagens.
func _answer_status() -> void:
	while _status.is_bound() and _status.get_available_packet_count() > 0:
		var ask := _status.get_packet().get_string_from_utf8()
		if ask != STATUS_ASK:
			continue
		_status.set_dest_address(_status.get_packet_ip(), _status.get_packet_port())
		_status.put_packet(JSON.stringify({"nome": server_name, "jogadores": _players.size(), "max": MAX_PLAYERS,
				"versao": VERSION}).to_utf8_buffer())


func leave() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	status = "off"
	roster = {}
	party = {}
	portals = {}
	area = ""
	host = 0
	boss = {}


func _process(delta: float) -> void:
	if is_server:
		_answer_status()
		_expire_village()
		_boss_clock(delta)
		_roster_in -= delta
		if _roster_dirty and _roster_in <= 0.0:
			_roster_dirty = false
			_roster_in = ROSTER_EVERY
			_flush_roster()
	if status == "connecting":
		_wait -= delta
		if _wait <= 0.0:
			_give_up("O servidor não respondeu")


func _give_up(reason: String) -> void:
	leave()
	failed.emit(reason)


func _on_connected() -> void:
	status = "on"
	_set_patience(1)
	connected.emit()


func _on_server_lost() -> void:
	leave()
	dropped.emit()


# ------------------------------------------------------------------ pedidos do cliente

func hello(class_id: String, level: int, look: Dictionary) -> void:
	if online():
		_s_hello.rpc_id(1, VERSION, my_name, class_id, level, look)


func enter(next: String, seed_value := 0, dead: Array = [], fresh := false, difficulty := 0) -> void:
	area = next
	host = 0
	if online():
		_s_enter.rpc_id(1, next, seed_value, dead, fresh, difficulty)


func send_state(data: Array) -> void:
	if online():
		_s_state.rpc_id(1, data)


func send_look(class_id: String, look: Dictionary) -> void:
	if online():
		_s_look.rpc_id(1, class_id, look)


## O portal que eu abri ({} = nenhum): o grupo pode usar.
func share_portal(data: Dictionary) -> void:
	if online():
		_s_portal.rpc_id(1, data)


func send_level(level: int) -> void:
	if online():
		_s_level.rpc_id(1, level)


func invite(target: int) -> void:
	if online():
		_s_invite.rpc_id(1, target)


func answer(from: int, yes: bool) -> void:
	if online():
		_s_answer.rpc_id(1, from, yes)


func leave_party() -> void:
	if online():
		_s_leave_party.rpc_id(1)


## Mensagem para quem esta no mesmo lugar (`to` = 0) ou para um so.
func send_world(kind: String, data: Array, to := 0) -> void:
	if online():
		_s_world.rpc_id(1, to, kind, data)


## O mesmo, para o que e so desenho ou se repete o tempo todo e pode se perder.
func send_world_fast(kind: String, data: Array) -> void:
	if online():
		_s_world_fast.rpc_id(1, kind, data)


func drop_item(where: String, item: Dictionary, at: Vector3) -> void:
	if online():
		_s_drop.rpc_id(1, where, item, at)


func take_item(uid: int) -> void:
	if online():
		_s_take.rpc_id(1, uid)


func trade_ask(target: int) -> void:
	if online():
		_s_trade_ask.rpc_id(1, target)


func trade_answer(from: int, yes: bool) -> void:
	if online():
		_s_trade_answer.rpc_id(1, from, yes)


func trade_offer(items: Array, gold: int) -> void:
	if online():
		_s_trade_offer.rpc_id(1, items, gold)


func trade_confirm(rev: int) -> void:
	if online():
		_s_trade_confirm.rpc_id(1, rev)


func trade_cancel() -> void:
	if online():
		_s_trade_cancel.rpc_id(1)


## Abre a minha lojinha. goods = [{"id", "item", "price", "coin"}]; state = o boneco sentado.
func shop_open(key: String, title: String, goods: Array, state: Array) -> void:
	if online():
		_s_shop_open.rpc_id(1, key, title, goods, state)


func shop_close(key: String) -> void:
	if online():
		_s_shop_close.rpc_id(1, key)


## Voltei: `keep` = continuo sentado vendendo (a conexao so caiu).
func shop_resume(key: String, keep: bool) -> void:
	if online():
		_s_shop_resume.rpc_id(1, key, keep)


## Ja recebi o acerto: o servidor pode esquecer a loja.
func shop_ack(key: String) -> void:
	if online():
		_s_shop_ack.rpc_id(1, key)


func shop_look(seller: int) -> void:
	if online():
		_s_shop_look.rpc_id(1, seller)


## O preco vai junto: se a oferta nao for mais aquela, a compra e recusada.
func shop_buy(seller: int, listing: int, price: int, coin: String) -> void:
	if online():
		_s_shop_buy.rpc_id(1, seller, listing, price, coin)


# ------------------------------------------------------------------ servidor

func _sender() -> int:
	return multiplayer.get_remote_sender_id() if is_server else 0


func _known() -> int:
	var id := _sender()
	return id if _players.has(id) else 0


@rpc("any_peer", "call_remote", "reliable")
func _s_hello(version: int, player_name: String, class_id: String, level: int, look: Dictionary) -> void:
	var id := _sender()
	if id == 0:
		return
	if version != VERSION:
		_c_refused.rpc_id(id, "Versão do jogo diferente da do servidor")
		return
	var clean := player_name.strip_edges().replace("\n", " ").left(16)
	if clean == "":
		clean = "Herói"
	var wanted := clean
	var number := 2
	var bot_names: Array = _bots.names() if _bots != null else []
	while _players.values().any(func(p): return p.name == wanted) or wanted in bot_names:
		wanted = "%s %d" % [clean, number]
		number += 1
	if _players.has(id):
		_depart(id)
		_release_stall(id)
		_drop_from_party(id)
	_players[id] = {"name": wanted, "class": class_id, "level": level, "look": look, "state": [], "party": 0, "key": "", "area": "", "portal": {}, "stall": ""}
	server_log.emit("%s entrou (%d online)" % [wanted, _players.size()])
	_c_welcome.rpc_id(id, server_id)
	if not _boss.is_empty():
		_c_boss.rpc_id(id, _boss_card())
	_send_roster()


func _on_peer_left(id: int) -> void:
	if not is_server or not _players.has(id):
		return
	var who: String = _players[id].name
	_depart(id)
	_release_stall(id)
	_drop_from_party(id)
	for key: String in _ground.keys():
		if key.begins_with("s%d:" % id):
			_ground.erase(key)
	_trade_asks.erase(id)
	_players.erase(id)
	_invites.erase(id)
	for pending: Dictionary in _invites.values():
		pending.erase(id)
	server_log.emit("%s saiu (%d online)" % [who, _players.size()])
	_send_roster()


func _key_for(id: int, where: String) -> String:
	if where == "vila":
		return "vila"
	if where == BOSS_AREA:
		return "mundo"              # o chefe mundial e um lugar so para todo o servidor
	var group: int = _players[id].party
	return "g%d:%s" % [group, where] if group > 0 else "s%d:%s" % [id, where]


@rpc("any_peer", "call_remote", "reliable")
func _s_enter(where: String, seed_value: int, dead: Array, fresh: bool, difficulty: int) -> void:
	var id := _known()
	if id == 0 or where.length() > 40 or dead.size() > 2000:
		return
	var player: Dictionary = _players[id]
	var key := _key_for(id, where)
	_depart(id)
	if where != "vila" and player.stall != "":
		_close_stall(player.stall)      # saiu da vila andando: a loja nao vai junto
	if not _places.has(key):
		_places[key] = {"members": [], "host": id, "record": {}}
	var place: Dictionary = _places[key]
	if where == BOSS_AREA:
		place.record = _boss.get("record", {"seed": seed_value, "dead": {}, "difficulty": 0})
	elif where != "vila":
		# O lugar sorteado do grupo e lembrado enquanto o grupo existir, mesmo vazio.
		var group: int = player.party
		var record: Dictionary = _parties[group].instances.get(where, {}) if group > 0 else place.record
		# Com alguem dentro, quem chega entra na dificuldade do lugar; vazio, vale a de quem entra.
		difficulty = clampi(difficulty, 0, Progress.DIFFICULTIES.size() - 1)
		if record.is_empty() or (place.members.is_empty() and (fresh or record.difficulty != difficulty)):
			record = {"seed": seed_value, "dead": {}, "difficulty": difficulty}
			if fresh:
				_ground.erase(key)      # sorteio novo: o que estava no chao se perde
		if record.seed == seed_value:
			for slot in dead:
				record.dead[slot] = true
		place.record = record
		if group > 0:
			_parties[group].instances[where] = record
			_move_ground("s%d:%s" % [id, where], key)
	if place.members.is_empty():
		place.host = id
	place.members.append(id)
	_boss_dirty = _boss_dirty or key == "mundo"
	player.key = key
	player.area = where
	var info := {"area": where, "seed": place.record.get("seed", 0), "dead": place.record.get("dead", {}).keys(), "host": place.host, "difficulty": place.record.get("difficulty", 0),
			"level": _boss.get("level", 1) if where == BOSS_AREA else 0}
	_c_placed.rpc_id(id, info)
	for uid: int in _ground.get(key, {}):
		var drop: Array = _ground[key][uid]
		_c_ground.rpc_id(id, uid, where, drop[0], drop[1])
	for other: int in place.members:
		if other != id:
			_c_peer_here.rpc_id(id, other, _card(other))
			_c_peer_here.rpc_id(other, id, _card(id))
	if where == "vila":
		for stall: Dictionary in _stalls.values():
			if stall.owner == 0 and not stall.closed:
				_c_peer_here.rpc_id(id, stall.seller, _doll(stall))
	if _bots != null:
		_bots.greet(id, key)
	_send_roster()


func _card(id: int) -> Dictionary:
	var p: Dictionary = _players[id]
	return {"name": p.name, "class": p["class"], "level": p.level, "look": p.look, "state": p.state if p.key != "" else [], "shop": _stalls.get(p.stall, {}).get("title", "")}


## Tira o jogador do lugar onde esta; se era o dono dos monstros, passa a vez.
func _depart(id: int) -> void:
	_cancel_trade(id, "A negociação foi cancelada")
	var key: String = _players[id].key
	_players[id].key = ""
	_players[id].state = []
	if not _places.has(key):
		return
	var place: Dictionary = _places[key]
	place.members.erase(id)
	_boss_dirty = _boss_dirty or key == "mundo"
	for other: int in place.members:
		_c_peer_gone.rpc_id(other, id)
	if place.members.is_empty():
		_places.erase(key)
	elif place.host == id:
		place.host = place.members[0]
		for other: int in place.members:
			_c_host.rpc_id(other, place.host)


func _others(id: int) -> Array:
	var place: Dictionary = _places.get(_players[id].key, {})
	return place.get("members", []).filter(func(other): return other != id)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _s_state(data: Array) -> void:
	var id := _known()
	# Um aviso torto seria repassado e daria erro na tela de todos.
	if id == 0 or data.size() != 9 or not data[0] is Vector3 or not data[8] is Array or data[8].size() < 9:
		return
	_players[id].state = data
	for other: int in _others(id):
		_c_peer_state.rpc_id(other, id, data)


@rpc("any_peer", "call_remote", "reliable")
func _s_look(class_id: String, look: Dictionary) -> void:
	var id := _known()
	if id == 0:
		return
	_players[id]["class"] = class_id
	_players[id].look = look
	for other: int in _others(id):
		_c_peer_look.rpc_id(other, id, _card(id))


@rpc("any_peer", "call_remote", "reliable")
func _s_level(level: int) -> void:
	var id := _known()
	if id != 0:
		_players[id].level = level
		_send_roster()


func _send_roster() -> void:
	_roster_dirty = true


func _flush_roster() -> void:
	var list := {}
	for id: int in _players:
		var p: Dictionary = _players[id]
		list[id] = {"name": p.name, "class": p["class"], "level": p.level, "area": p.area, "party": p.party}
	if _bots != null:
		_bots.roster(list)
	for id: int in _players:
		_c_roster.rpc_id(id, list)


@rpc("any_peer", "call_remote", "reliable")
func _s_portal(data: Dictionary) -> void:
	var id := _known()
	if id == 0 or data.size() > 4 or (not data.is_empty() and (not data.get("area") is String or not data.get("at") is Vector3 or data.area.length() > 40)):
		return
	_players[id].portal = data
	_send_portals(_players[id].party)


## Cada um do grupo recebe os portais dos outros.
func _send_portals(group: int) -> void:
	if not _parties.has(group):
		return
	for member: int in _parties[group].members:
		var list := {}
		for other: int in _parties[group].members:
			if other != member and not _players[other].portal.is_empty():
				list[other] = _players[other].portal
		_c_portals.rpc_id(member, list)


# --- grupos

@rpc("any_peer", "call_remote", "reliable")
func _s_invite(target: int) -> void:
	var id := _known()
	if id == 0 or target == id or not _players.has(target):
		return
	var group: int = _players[id].party
	if _players[target].party > 0:
		var same: bool = _players[target].party == group
		_c_notice.rpc_id(id, "%s já está %s" % [_players[target].name, "no seu grupo" if same else "em outro grupo"])
		return
	if group > 0 and _parties[group].members.size() >= PARTY_MAX:
		_c_notice.rpc_id(id, "O grupo está cheio (%d)" % PARTY_MAX)
		return
	if not _invites.has(target):
		_invites[target] = {}
	_invites[target][id] = true
	_c_invited.rpc_id(target, id, _players[id].name)
	_c_notice.rpc_id(id, "Convite enviado para %s" % _players[target].name)


@rpc("any_peer", "call_remote", "reliable")
func _s_answer(from: int, yes: bool) -> void:
	var id := _known()
	if id == 0 or not _invites.get(id, {}).has(from):
		return
	_invites[id].erase(from)
	if not _players.has(from):
		return
	if not yes:
		_c_notice.rpc_id(from, "%s recusou o convite" % _players[id].name)
		return
	if _players[id].party > 0:
		return
	var group: int = _players[from].party
	if group == 0:
		group = _next_party
		_next_party += 1
		_parties[group] = {"members": [from], "leader": from, "instances": {}}
		_players[from].party = group
	if _parties[group].members.size() >= PARTY_MAX:
		_c_notice.rpc_id(id, "O grupo está cheio")
		return
	_parties[group].members.append(id)
	_players[id].party = group
	_send_party(group)
	for member: int in _parties[group].members:
		_c_notice.rpc_id(member, "%s entrou no grupo" % _players[id].name)
	_send_roster()


@rpc("any_peer", "call_remote", "reliable")
func _s_leave_party() -> void:
	var id := _known()
	if id != 0:
		_drop_from_party(id)
		_send_roster()


func _drop_from_party(id: int) -> void:
	var group: int = _players[id].party
	if group == 0:
		return
	var team: Dictionary = _parties[group]
	team.members.erase(id)
	_players[id].party = 0
	if id in multiplayer.get_peers():        # pode ter sido a queda dele que desfez o grupo
		_c_party.rpc_id(id, {})
	for member: int in team.members:
		_c_notice.rpc_id(member, "%s saiu do grupo" % _players[id].name)
	if team.members.size() < 2:
		# O chao dos mapas do grupo fica com quem sobrou.
		for key: String in _ground.keys():
			if key.begins_with("g%d:" % group) and not team.members.is_empty():
				_move_ground(key, "s%d:%s" % [team.members[0], key.get_slice(":", 1)])
		for member: int in team.members:
			_players[member].party = 0
			_c_party.rpc_id(member, {})
		_parties.erase(group)
		return
	if team.leader == id:
		team.leader = team.members[0]
	_send_party(group)


func _send_party(group: int) -> void:
	var team: Dictionary = _parties[group]
	for member: int in team.members:
		_c_party.rpc_id(member, {"leader": team.leader, "members": team.members})
	_send_portals(group)


# --- itens no chao: quem manda e o servidor, entao dois nunca pegam o mesmo

func _move_ground(from: String, to: String) -> void:
	if not _ground.has(from):
		return
	if not _ground.has(to):
		_ground[to] = {}
	_ground[to].merge(_ground[from])
	_ground.erase(from)


## Na vila o item largado no chao some depois de um tempo (nos mapas, nao).
func _expire_village() -> void:
	var drops: Dictionary = _ground.get("vila", {})
	var limit := Time.get_ticks_msec() - int(Loot.VILLAGE_LIFE * 1000.0)
	for uid: int in drops.keys():
		if drops[uid][2] > limit:
			continue
		drops.erase(uid)
		for member: int in _places.get("vila", {}).get("members", []):
			_c_ground_gone.rpc_id(member, uid)


@rpc("any_peer", "call_remote", "reliable")
func _s_drop(where: String, item: Dictionary, at: Vector3) -> void:
	var id := _known()
	if id == 0 or where.length() > 40 or not item.has("name"):
		return
	var key := _key_for(id, where)
	if not _ground.has(key):
		_ground[key] = {}
	var uid := _next_uid
	_next_uid += 1
	_ground[key][uid] = [item, at, Time.get_ticks_msec()]
	var members: Array = _places.get(key, {}).get("members", [])
	for member: int in members:
		_c_ground.rpc_id(member, uid, where, item, at)
	if _ground[key].size() > GROUND_MAX:
		var oldest: int = _ground[key].keys()[0]
		_ground[key].erase(oldest)
		for member: int in members:
			_c_ground_gone.rpc_id(member, oldest)


@rpc("any_peer", "call_remote", "reliable")
func _s_take(uid: int) -> void:
	var id := _known()
	if id == 0:
		return
	var drops: Dictionary = _ground.get(_players[id].key, {})
	if not drops.has(uid):
		_c_ground_gone.rpc_id(id, uid)
		return
	var item: Dictionary = drops[uid][0]
	drops.erase(uid)
	_c_ground_taken.rpc_id(id, uid, item)
	for other: int in _others(id):
		_c_ground_gone.rpc_id(other, uid)


# --- negociacao

@rpc("any_peer", "call_remote", "reliable")
func _s_trade_ask(target: int) -> void:
	var id := _known()
	if id == 0 or target == id or not _players.has(target):
		return
	if _players[target].key != _players[id].key:
		_c_notice.rpc_id(id, "Vocês precisam estar no mesmo lugar")
	elif _players[id].stall != "" or _players[target].stall != "":
		_c_notice.rpc_id(id, "Não dá para negociar com a lojinha aberta")
	elif _trades.has(id) or _trades.has(target):
		_c_notice.rpc_id(id, "%s está ocupado(a) em outra negociação" % _players[target].name)
	else:
		_trade_asks[target] = id
		_c_trade_asked.rpc_id(target, id, _players[id].name)
		_c_notice.rpc_id(id, "Pedido de negociação enviado para %s" % _players[target].name)


@rpc("any_peer", "call_remote", "reliable")
func _s_trade_answer(from: int, yes: bool) -> void:
	var id := _known()
	if id == 0 or _trade_asks.get(id, 0) != from:
		return
	_trade_asks.erase(id)
	if not _players.has(from):
		return
	if not yes:
		_c_notice.rpc_id(from, "%s não quis negociar" % _players[id].name)
		return
	if _trades.has(id) or _trades.has(from) or _players[from].key != _players[id].key:
		_c_notice.rpc_id(id, "Não deu para abrir a negociação")
		return
	var table := {"sides": [from, id], "items": {from: [], id: []}, "gold": {from: 0, id: 0}, "ok": {}, "rev": 0}
	_trades[from] = table
	_trades[id] = table
	_c_trade_open.rpc_id(from, _players[id].name)
	_c_trade_open.rpc_id(id, _players[from].name)


func _send_trade(table: Dictionary) -> void:
	for side: int in table.sides:
		var other: int = table.sides[1] if side == table.sides[0] else table.sides[0]
		_c_trade_state.rpc_id(side, table.rev, table.items[other], table.gold[other], table.ok.has(side), table.ok.has(other))


@rpc("any_peer", "call_remote", "reliable")
func _s_trade_offer(items: Array, gold: int) -> void:
	var id := _known()
	if id == 0 or not _trades.has(id) or items.size() > TRADE_MAX:
		return
	var table: Dictionary = _trades[id]
	table.items[id] = items
	table.gold[id] = maxi(gold, 0)
	table.ok = {}
	table.rev += 1
	_send_trade(table)


@rpc("any_peer", "call_remote", "reliable")
func _s_trade_confirm(rev: int) -> void:
	var id := _known()
	if id == 0 or not _trades.has(id):
		return
	var table: Dictionary = _trades[id]
	if rev != table.rev:      # confirmou uma oferta que ja mudou
		_send_trade(table)
		return
	table.ok[id] = true
	if table.ok.size() < 2:
		_send_trade(table)
		return
	var a: int = table.sides[0]
	var b: int = table.sides[1]
	_trades.erase(a)
	_trades.erase(b)
	_c_trade_done.rpc_id(a, table.items[b], table.gold[b])
	_c_trade_done.rpc_id(b, table.items[a], table.gold[a])


@rpc("any_peer", "call_remote", "reliable")
func _s_trade_cancel() -> void:
	var id := _known()
	if id != 0:
		_cancel_trade(id, "%s cancelou a negociação" % _players[id].name)


func _cancel_trade(id: int, reason: String) -> void:
	if not _trades.has(id):
		return
	var table: Dictionary = _trades[id]
	for side: int in table.sides:
		_trades.erase(side)
		if side in multiplayer.get_peers():
			_c_trade_cancel.rpc_id(side, reason)


# --- lojinhas: ficam no servidor, mesmo com o dono fora; ele decide quem comprou primeiro

func _load_stalls() -> void:
	var data: Variant = null
	if FileAccess.file_exists(SHOP_FILE):
		data = FileAccess.open(SHOP_FILE, FileAccess.READ).get_var()
	if data is Dictionary:
		server_id = data.id
		_stalls = data.stalls
		_next_seller = data.next
		for stall: Dictionary in _stalls.values():
			stall.owner = 0
			stall.viewers = {}
	else:
		server_id = "%d-%d" % [int(Time.get_unix_time_from_system()), randi()]
		_save_stalls()


func _save_stalls() -> void:
	# Grava ao lado e so depois troca, para uma queda no meio nao perder os itens.
	var file := FileAccess.open(SHOP_FILE + ".tmp", FileAccess.WRITE)
	if file == null:
		server_log.emit("Não consegui gravar as lojinhas")
		return
	file.store_var({"id": server_id, "stalls": _stalls, "next": _next_seller})
	file.close()
	DirAccess.rename_absolute(SHOP_FILE + ".tmp", SHOP_FILE)


## O boneco de uma loja cujo dono saiu.
func _doll(stall: Dictionary) -> Dictionary:
	var card: Dictionary = stall.card.duplicate()
	card["shop"] = stall.title
	return card


func _village() -> Array:
	return _places.get("vila", {}).get("members", []).filter(func(m): return m in multiplayer.get_peers())


## O dono saiu do jogo: o boneco dele fica na vila, vendendo.
func _release_stall(id: int) -> void:
	var stall: Dictionary = _stalls.get(_players[id].stall, {})
	_players[id].stall = ""
	if stall.is_empty() or stall.closed or stall.owner != id:
		return
	stall.owner = 0
	for member: int in _village():
		if member != id:
			_c_peer_here.rpc_id(member, stall.seller, _doll(stall))


## A loja que o vendedor `seller` (jogador, ou boneco de quem saiu) tem aberta; {} = nenhuma.
func _stall_of(seller: int) -> Dictionary:
	for stall: Dictionary in _stalls.values():
		if not stall.closed and (stall.owner == seller if seller > 0 else stall.seller == seller and stall.owner == 0):
			return stall
	return {}


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_open(key: String, title: String, goods: Array, state: Array) -> void:
	var id := _known()
	if id == 0 or key.length() > 40:
		return
	var listed := {}
	if goods.size() <= SHOP_MAX:
		for entry in goods:
			if not entry is Dictionary or not entry.get("id") is int or not entry.get("price") is int or not entry.get("coin") is String \
					or not entry.get("item") is Dictionary or not entry.item.has("name") or not entry.item.has("kind") \
					or entry.price < 1 or entry.price > SHOP_PRICE_MAX or not entry.coin in SHOP_COINS:
				listed = {}
				break
			listed[entry.id] = entry
	var player: Dictionary = _players[id]
	if listed.is_empty() or player.key != "vila" or player.stall != "" or _stalls.has(key) or _stalls.size() >= SHOP_LIMIT \
			or _trades.has(id) or state.size() != 9 or not state[0] is Vector3 or not state[8] is Array or state[8].size() < 9:
		_c_shop_closed.rpc_id(id, key, "Não deu para abrir a lojinha aqui", [])
		return
	var clean := title.strip_edges().replace("\n", " ").left(24)
	if clean == "":
		clean = "Loja de %s" % player.name
	_stalls[key] = {"seller": _next_seller, "owner": id, "title": clean, "goods": listed, "sales": [], "closed": false, "viewers": {},
			"card": {"name": player.name, "class": player["class"], "level": player.level, "look": player.look, "state": state}}
	_next_seller -= 1
	player.stall = key
	for other: int in _others(id):
		_c_shop_sign.rpc_id(other, id, clean)
	_save_stalls()
	server_log.emit("%s abriu uma lojinha" % player.name)


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_close(key: String) -> void:
	var id := _known()
	if id == 0:
		return
	var stall: Dictionary = _stalls.get(key, {})
	if stall.is_empty():
		_c_shop_closed.rpc_id(id, key, "", [])
	elif stall.closed:
		_c_shop_closed.rpc_id(id, key, "", stall.sales)
	elif stall.owner == id or stall.owner == 0:
		stall.owner = id
		_close_stall(key)


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_resume(key: String, keep: bool) -> void:
	var id := _known()
	if id == 0:
		return
	var stall: Dictionary = _stalls.get(key, {})
	if stall.is_empty() or stall.closed:
		_c_shop_closed.rpc_id(id, key, "", stall.get("sales", []))
		return
	# Tira o boneco que ficou (ou a conexao velha, que o servidor ainda nao deu por perdida).
	if stall.owner == 0:
		for member: int in _village():
			_c_peer_gone.rpc_id(member, stall.seller)
	elif stall.owner != id and _players.has(stall.owner):
		_players[stall.owner].stall = ""
	stall.owner = id
	_players[id].stall = key
	if keep and _players[id].key == "vila":
		for other: int in _others(id):
			_c_shop_sign.rpc_id(other, id, stall.title)
		_c_shop_resumed.rpc_id(id, key, stall.sales)
	else:
		_close_stall(key)


## Fecha a loja. Ela so some do disco quando o dono confirmar que recebeu o acerto.
func _close_stall(key: String) -> void:
	var stall: Dictionary = _stalls.get(key, {})
	if stall.is_empty() or stall.closed:
		return
	var owner: int = stall.owner
	stall.closed = true
	stall.owner = 0
	var here := multiplayer.get_peers()
	for member: int in _village():
		if owner == 0:
			_c_peer_gone.rpc_id(member, stall.seller)
		elif member != owner:
			_c_shop_sign.rpc_id(member, owner, "")
	for viewer: int in stall.viewers:
		if viewer in here:
			_c_shop_goods.rpc_id(viewer, stall.viewers[viewer], "", [])
	stall.viewers = {}
	if _players.has(owner):
		_players[owner].stall = ""
		if owner in here:
			_c_shop_closed.rpc_id(owner, key, "", stall.sales)
	_save_stalls()


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_ack(key: String) -> void:
	if _known() != 0 and _stalls.get(key, {}).get("closed", false):
		_stalls.erase(key)
		_save_stalls()


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_look(seller: int) -> void:
	var id := _known()
	if id == 0 or id == seller:
		return
	var stall := _stall_of(seller)
	if stall.is_empty() or _players[id].key != "vila":
		_c_shop_goods.rpc_id(id, seller, "", [])
		return
	stall.viewers[id] = seller        # o numero pelo qual ele conhece este vendedor
	_c_shop_goods.rpc_id(id, seller, stall.title, stall.goods.values())


@rpc("any_peer", "call_remote", "reliable")
func _s_shop_buy(seller: int, listing: int, price: int, coin: String) -> void:
	var id := _known()
	if id == 0:
		return
	var stall: Dictionary = _stall_of(seller) if id != seller and _players[id].key == "vila" else {}
	var entry: Dictionary = stall.get("goods", {}).get(listing, {})
	if entry.is_empty() or entry.price != price or entry.coin != coin:
		_c_shop_refused.rpc_id(id, "Esse item já foi vendido")
		return
	stall.goods.erase(listing)
	var sale := {"id": listing, "buyer": _players[id].name}
	stall.sales.append(sale)
	_save_stalls()
	if stall.owner in multiplayer.get_peers():
		_c_shop_sold.rpc_id(stall.owner, listing, sale.buyer)
	_c_shop_bought.rpc_id(id, entry.item)
	for viewer: int in stall.viewers:
		if viewer in _village():
			_c_shop_goods.rpc_id(viewer, stall.viewers[viewer], stall.title, stall.goods.values())
	if stall.goods.is_empty():
		_close_stall(_stalls.find_key(stall))


# --- repasse das mensagens do mundo

@rpc("any_peer", "call_remote", "reliable")
func _s_world(to: int, kind: String, data: Array) -> void:
	var id := _known()
	if id == 0 or not _places.has(_players[id].key):
		return
	var place: Dictionary = _places[_players[id].key]
	if to < 0 and _bots != null and _bots.has(to):
		if kind == "hurt":
			_bots.struck(to)          # um bicho de quem simula o lugar acertou um bot
		return
	# Quem caiu fica anotado, para quem chegar depois nao ver o bicho de novo.
	if kind == "dead" and place.host == id and not place.record.is_empty() and data.size() >= 1:
		place.record.dead[data[0]] = true
	for other: int in _others(id):
		if to == 0 or to == other:
			_c_world.rpc_id(other, id, kind, data)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _s_world_fast(kind: String, data: Array) -> void:
	var id := _known()
	if id == 0:
		return
	if kind == "mobs" and _bots != null and _players[id].key == "mundo" and _places.mundo.host == id and data.size() == 1 \
			and data[0] is PackedFloat32Array:
		_bots.read_mobs(data[0])      # os bots sabem onde o Chefe Mundial esta e quanta vida tem
	for other: int in _others(id):
		_c_world_fast.rpc_id(other, id, kind, data)


# ------------------------------------------------------------------ respostas ao cliente

@rpc("authority", "call_remote", "reliable")
func _c_refused(reason: String) -> void:
	_give_up.call_deferred(reason)


@rpc("authority", "call_remote", "reliable")
func _c_roster(list: Dictionary) -> void:
	roster = list
	roster_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _c_party(team: Dictionary) -> void:
	party = team
	party_changed.emit()
	if team.is_empty() and not portals.is_empty():
		portals = {}
		portals_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _c_portals(list: Dictionary) -> void:
	portals = list
	portals_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _c_invited(from: int, who: String) -> void:
	invited.emit(from, who)


@rpc("authority", "call_remote", "reliable")
func _c_notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_remote", "reliable")
func _c_placed(info: Dictionary) -> void:
	if info.area != area:
		return           # resposta de um pedido antigo
	host = info.host
	placed.emit(info)


@rpc("authority", "call_remote", "reliable")
func _c_host(next: int) -> void:
	host = next
	host_changed.emit(next)


@rpc("authority", "call_remote", "reliable")
func _c_peer_here(id: int, data: Dictionary) -> void:
	peer_here.emit(id, data)


@rpc("authority", "call_remote", "reliable")
func _c_peer_gone(id: int) -> void:
	peer_gone.emit(id)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _c_peer_state(id: int, data: Array) -> void:
	peer_state.emit(id, data)


@rpc("authority", "call_remote", "reliable")
func _c_peer_look(id: int, data: Dictionary) -> void:
	peer_look.emit(id, data)


@rpc("authority", "call_remote", "reliable")
func _c_world(from: int, kind: String, data: Array) -> void:
	world_message.emit(from, kind, data)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _c_world_fast(from: int, kind: String, data: Array) -> void:
	world_message.emit(from, kind, data)


@rpc("authority", "call_remote", "reliable")
func _c_ground(uid: int, where: String, item: Dictionary, at: Vector3) -> void:
	ground_added.emit(uid, where, item, at)


@rpc("authority", "call_remote", "reliable")
func _c_ground_gone(uid: int) -> void:
	ground_gone.emit(uid)


@rpc("authority", "call_remote", "reliable")
func _c_ground_taken(uid: int, item: Dictionary) -> void:
	ground_taken.emit(uid, item)


@rpc("authority", "call_remote", "reliable")
func _c_trade_asked(from: int, who: String) -> void:
	trade_asked.emit(from, who)


@rpc("authority", "call_remote", "reliable")
func _c_trade_open(who: String) -> void:
	trade_opened.emit(who)


@rpc("authority", "call_remote", "reliable")
func _c_trade_state(rev: int, items: Array, gold: int, mine: bool, theirs: bool) -> void:
	trade_state.emit(rev, items, gold, mine, theirs)


@rpc("authority", "call_remote", "reliable")
func _c_trade_done(items: Array, gold: int) -> void:
	trade_done.emit(items, gold)


@rpc("authority", "call_remote", "reliable")
func _c_trade_cancel(reason: String) -> void:
	trade_cancelled.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _c_shop_sign(id: int, title: String) -> void:
	shop_sign.emit(id, title)


@rpc("authority", "call_remote", "reliable")
func _c_shop_goods(seller: int, title: String, goods: Array) -> void:
	shop_goods.emit(seller, title, goods)


@rpc("authority", "call_remote", "reliable")
func _c_shop_sold(listing: int, buyer: String) -> void:
	shop_sold.emit(listing, buyer)


@rpc("authority", "call_remote", "reliable")
func _c_shop_bought(item: Dictionary) -> void:
	shop_bought.emit(item)


@rpc("authority", "call_remote", "reliable")
func _c_shop_refused(reason: String) -> void:
	shop_refused.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _c_shop_closed(key: String, reason: String, sales: Array) -> void:
	shop_closed.emit(key, reason, sales)


@rpc("authority", "call_remote", "reliable")
func _c_shop_resumed(key: String, sales: Array) -> void:
	shop_resumed.emit(key, sales)


@rpc("authority", "call_remote", "reliable")
func _c_welcome(id: String) -> void:
	server_id = id
	welcomed.emit()


# ------------------------------------------------------------------ Chefe Mundial

## Cliente: o dano que fiz no chefe desde o ultimo aviso.
func boss_hit(amount: int) -> void:
	if online() and amount > 0:
		_s_boss_hit.rpc_id(1, amount)


## Cliente: o chefe caiu no meu mapa.
func boss_down(event: int) -> void:
	if online():
		_s_boss_down.rpc_id(1, event)


## Cliente (ferramenta de teste): abre o chefe agora, sem esperar a hora cheia.
func boss_force() -> void:
	if online():
		_s_boss_force.rpc_id(1)


## Segundos ate o chefe fugir (ou ate a proxima hora cheia, sem chefe aberto).
func boss_left() -> float:
	if boss.get("state", "") == "aberto":
		return maxf(boss.ends - Time.get_ticks_msec() / 1000.0, 0.0)
	var now := Time.get_datetime_dict_from_system()
	return 3600.0 - now.minute * 60 - now.second


## Servidor: confere a hora, a fuga e manda o placar de tanto em tanto.
func _boss_clock(delta: float) -> void:
	_boss_tick -= delta
	if _boss_tick > 0.0:
		return
	_boss_tick = 1.0
	var now := Time.get_datetime_dict_from_system()
	if now.minute == 0 and now.hour != _boss_hour and _boss.get("state", "") != "aberto" and not _players.is_empty():
		_boss_hour = now.hour
		_open_boss()
	if _boss.get("state", "") == "aberto" and Time.get_unix_time_from_system() >= _boss.ends:
		_close_boss("fugiu")
	if _boss_dirty:
		_boss_dirty = false
		_send_boss()


func _open_boss() -> void:
	var total := 0
	for p: Dictionary in _players.values():
		total += int(p.level)
	var level := clampi(roundi(float(total) / maxi(_players.size(), 1)), 1, 99)
	_boss = {"id": _boss.get("id", 0) + 1, "state": "aberto", "level": level, "ends": Time.get_unix_time_from_system() + BOSS_LASTS,
			"record": {"seed": randi() & 0x7FFFFFFF, "dead": {}, "difficulty": 0}}
	_boss_damage = {}
	server_log.emit("Chefe Mundial aberto (nível %d, %d min)" % [level, int(BOSS_LASTS / 60)])
	# Quem ficou dentro do mapa do chefe anterior vai para o sorteio novo.
	if _places.has("mundo"):
		var place: Dictionary = _places.mundo
		place.record = _boss.record
		for id: int in place.members:
			_c_placed.rpc_id(id, {"area": BOSS_AREA, "seed": _boss.record.seed, "dead": [], "host": place.host, "difficulty": 0, "level": level})
	_send_boss()


func _close_boss(how: String) -> void:
	_boss.state = how
	_boss.record.dead[0] = true          # quem entrar depois nao acha o chefe de pe (fugiu ou caiu)
	server_log.emit("Chefe Mundial %s" % ("derrotado" if how == "derrotado" else "fugiu"))
	_send_boss()


func _boss_card() -> Dictionary:
	var ranking: Array = []
	for who: String in _boss_damage:
		ranking.append([who, _boss_damage[who]])
	ranking.sort_custom(func(a, b): return a[1] > b[1])
	var inside: int = _places.get("mundo", {}).get("members", []).size() + (_bots.count("mundo") if _bots != null else 0)
	return {"id": _boss.id, "state": _boss.state, "level": _boss.level, "left": maxf(_boss.ends - Time.get_unix_time_from_system(), 0.0),
			"ranking": ranking.slice(0, BOSS_RANKING), "inside": inside}


func _send_boss() -> void:
	if _boss.is_empty():
		return
	var card := _boss_card()
	for id: int in _players:
		_c_boss.rpc_id(id, card)


@rpc("any_peer", "call_remote", "reliable")
func _s_boss_hit(amount: int) -> void:
	var id := _known()
	if id == 0 or _boss.get("state", "") != "aberto" or _players[id].key != "mundo":
		return
	var who: String = _players[id].name
	_boss_damage[who] = _boss_damage.get(who, 0) + clampi(amount, 0, 50000000)
	_boss_dirty = true


@rpc("any_peer", "call_remote", "reliable")
func _s_boss_down(event: int) -> void:
	var id := _known()
	if id == 0 or _boss.get("state", "") != "aberto" or _boss.id != event or _players[id].key != "mundo":
		return
	_close_boss("derrotado")


@rpc("any_peer", "call_remote", "reliable")
func _s_boss_force() -> void:
	if _known() != 0 and _boss.get("state", "") != "aberto":
		_open_boss()


@rpc("authority", "call_remote", "reliable")
func _c_boss(card: Dictionary) -> void:
	card.ends = Time.get_ticks_msec() / 1000.0 + float(card.get("left", 0.0))
	boss = card
	boss_changed.emit()
