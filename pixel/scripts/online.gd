class_name OnlineSession
extends Node
## A parte do jogo que so existe jogando online: os outros jogadores, os monstros divididos e o grupo.

const STATE_EVERY := 1.0 / 15.0
const MOBS_EVERY := 1.0 / 12.0
const STATE_REPEAT := 3             # parado, o aviso ainda sai tantas vezes (pode se perder no caminho)...
const STILL_EVERY := 1.0            # ...e depois so de tanto em tanto tempo
const MOBS_FULL := 12               # a cada tantos envios vao todos os bichos; nos outros, so os que mudaram
const SYNC_REACH := 22.0           # so os bichos perto de algum jogador sao enviados
const PER_PACKET := 40              # cabe num pacote so (cada bicho sao 7 numeros)
const XP_BONUS := 0.5              # cada companheiro no mapa soma isto ao total antes de dividir
const PLACE_TIMEOUT := 6.0
## efeitos que um outro jogador pode mandar desenhar
const EFFECTS := ["ghost", "spark", "dust", "slam", "blast", "burning_ground", "flame_arc", "shield_burst", "level_up_burst", "well_splash",
		"smoke_puff", "smoke_cloud", "trap_mark", "trap_snap", "trap_gone", "ground_prop", "prop", "prop_art", "prop_kick", "prop_gone", "chain", "lightning", "sky_strike", "column", "rune_circle", "shockwave",
		"frost_nova", "explosion", "rise", "splash", "aura_pulse", "crater", "wall_flames", "vortex",
		"thrust", "whirl", "execution", "shadow_step", "buff", "acid_pool",
		"holy_burst", "war_cry", "quake", "charge",
		"shatter_burst", "cyclone", "arrow_stuck", "leap_back",
		"consecration", "black_hole", "ice_fall", "spike"]
const SAFE_REACH := 8.0            # fora da vila, o menu do jogador so abre sem monstro por perto

var main: Node2D
var hud: OnlineHud
var avatars := {}                  # id -> RemoteHero
var ground := {}                   # numero -> {"item", "at"}: o chao compartilhado do lugar

var _info := {}                    # resposta do servidor sobre o lugar pedido
var _asked_at := 0.0
var _state_in := 0.0
var _mobs_in := 0.0
var _level := 0
var _sent_portal := {}             # o ultimo portal avisado ao servidor
var _sent_state: Array = []
var _repeats := 0
var _still_for := 0.0
var _sent_mobs := {}               # numero do bicho -> o ultimo aviso enviado dele
var _mobs_round := 0


func _ready() -> void:
	hud = OnlineHud.new()
	hud.session = self
	add_child(hud)
	Net.placed.connect(_on_placed)
	Net.host_changed.connect(func(_host): _set_roles())
	Net.peer_here.connect(_on_peer_here)
	Net.peer_gone.connect(_on_peer_gone)
	Net.peer_state.connect(func(id, data):
		if avatars.has(id):
			avatars[id].apply(data))
	Net.peer_look.connect(func(id, data):
		if avatars.has(id):
			avatars[id].dress(data))
	Net.world_message.connect(_on_world)
	Net.shop_sign.connect(func(id, title):
		if avatars.has(id):
			avatars[id].shop = title)
	Net.notice.connect(func(text): main.hotbar.notify(text))
	Net.party_changed.connect(_on_party)
	Net.portals_changed.connect(_on_portals)
	Net.dropped.connect(_on_dropped)
	Net.failed.connect(func(reason): _on_dropped(reason))
	main.world.stage.child_entered_tree.connect(_on_stage_child)
	main.bestiary.link = _act_on_host
	main.bestiary.strike_remote.connect(_strike_remote)
	_level = main.hero.level
	Net.ground_added.connect(_on_ground_added)
	Net.ground_gone.connect(_on_ground_gone)
	Net.ground_taken.connect(_on_ground_taken)
	main.loot.share = _share_item
	main.fx.echo = _share_effect
	Net.hello(main.hero.class_id, main.hero.level, _look())
	share_portal(main.journey.portal)
	main.loot.hush()
	# Reconectando a pessoa pode estar num mapa, nao na vila.
	if main.here() == "vila":
		Net.enter("vila")
	else:
		Net.enter(main.here(), main.dungeon.seed_value, main.dungeon.dead.keys(), false, Progress.difficulty)


# ------------------------------------------------------------------ travessias

## Pede o lugar ao servidor antes da tela de carregamento.
func request(id: String, fresh: bool) -> void:
	hud.trade.cancel()
	hud.stall.leaving()
	hud.close_menu()
	_forget_peers()
	_forget_ground()
	main.loot.hush()
	_info = {}
	_asked_at = Time.get_ticks_msec() / 1000.0
	if id == "vila":
		Net.enter("vila")
		return
	var place: Dictionary = main.journey.place(id)
	if fresh:
		Net.enter(id, randi(), [], true, main.journey.difficulty)
	else:
		var dead: Array = main.dungeon.dead.keys() if main.journey.loaded == id and main.dungeon != null else place.dead
		Net.enter(id, place.seed, dead, false, main.journey.difficulty)


## A tela de carregamento espera isto.
func answered() -> bool:
	return Net.area == "vila" or not _info.is_empty() or Time.get_ticks_msec() / 1000.0 - _asked_at > PLACE_TIMEOUT


## Antes de montar o mapa: usa o sorteio e os mortos que o grupo ja tem la.
func prepare(id: String) -> void:
	if _info.get("area", "") != id:
		return
	var other := func(old: Dictionary): return old.seed != _info.seed or old.get("difficulty", 0) != _info.difficulty
	if main.journey.loaded == id and other.call(main.journey.place(id)):
		main._unload_area()
	var place: Dictionary = main.journey.place(id)
	if other.call(place):
		main.journey.renew(id)
		place = main.journey.place(id)
		place.seed = _info.seed
		place.difficulty = _info.difficulty
	if main.journey.loaded != id:
		for slot in _info.dead:
			if not slot in place.dead:
				place.dead.append(slot)


## Depois de montado: tira quem ja morreu e decide quem comanda os monstros.
func arrived() -> void:
	_sent_state = []
	_sent_mobs.clear()
	if _info.get("area", "") == main.here() and main.dungeon != null:
		main.bestiary.bury(_info.dead)
	main.loot.hush()
	_draw_ground()
	_set_roles()


func _on_placed(info: Dictionary) -> void:
	_info = info
	# Ja estava no mapa (entrou ou saiu de um grupo): acerta o lugar sem sair dele.
	if info.area != "vila" and main.here() == info.area and not main.loading.busy():
		if main.dungeon.seed_value == info.seed and Progress.difficulty == info.difficulty:
			main.bestiary.bury(info.dead)
		else:
			main.travel(info.area, "entrada")
			return
	_set_roles()


func _set_roles() -> void:
	main.bestiary.set_puppet(Net.area != "vila" and Net.host != 0 and Net.host != Net.my_id())


## Estou mesmo no mapa que o servidor acha que estou?
func _in_place() -> bool:
	return Net.area != "" and main.here() == Net.area and not main.loading.busy()


func _on_party() -> void:
	# O grupo mudou: o lugar passa a ser outro no servidor.
	if Net.area != "vila" and _in_place():
		_forget_peers()
		_forget_ground()
		main.loot.hush()
		Net.enter(Net.area, main.dungeon.seed_value, main.dungeon.dead.keys(), false, Progress.difficulty)
	hud.refresh()


## So avisa quando muda: avisar sempre faria um redesenho puxar o outro sem parar.
func share_portal(portal: Dictionary) -> void:
	if portal != _sent_portal:
		_sent_portal = portal.duplicate()
		Net.share_portal(portal)


func _on_portals() -> void:
	main._place_portal()


## Os companheiros do grupo que estao neste mapa, para o mapa do Tab e o minimapa.
func friends() -> Array:
	var list: Array = []
	for other: RemoteHero in avatars.values():
		if other.ready_to_hunt() and Net.in_party(other.peer):
			list.append(other)
	return list


# ------------------------------------------------------------------ os outros

func _on_peer_here(id: int, data: Dictionary) -> void:
	_on_peer_gone(id)
	var other := RemoteHero.new()
	other.peer = id
	main.world.stage.add_child(other)
	other.add_to_group("walkers")       # World.lift_walkers
	other.arm(main.world)
	other.dress(data)
	other.apply(data.state)
	avatars[id] = other
	# Quem acabou de chegar precisa ver tudo ja, mesmo o que esta parado.
	_sent_state = []
	_sent_mobs.clear()
	_share_hunters()
	main.quest_events.reshare()


func _on_peer_gone(id: int) -> void:
	if avatars.has(id):
		avatars[id].queue_free()
		avatars.erase(id)
		_share_hunters()


func _forget_peers() -> void:
	for id in avatars.keys():
		_on_peer_gone(id)


func _share_hunters() -> void:
	# A mesma lista e usada por todos os monstros: so troca o conteudo.
	var hunters: Array = main.bestiary.hunters
	hunters.clear()
	hunters.append(main.player)
	hunters.append_array(avatars.values())
	# Fora da vila so quem e do grupo divide o mapa: a vida e o drop sobem com quem esta nele.
	# No Chefe Mundial entra o servidor todo: a vida dele cresce com cada um que chega.
	var cap := Net.MAX_PLAYERS if Net.area == Net.BOSS_AREA else Net.PARTY_MAX
	main.bestiary.set_crowd(1 if Net.area == "vila" else mini(hunters.size(), cap))


func _look() -> Dictionary:
	var look := {}
	for slot: String in Array(Armor.PIECES) + main.WEAPON_SLOTS:
		look[slot] = HeroSprite.look_of(main.inventory.equipped.get(slot, {}))
	return look


func send_look() -> void:
	Net.send_look(main.hero.class_id, _look())


## Quanto de experiencia fica para mim: dividida entre o grupo que esta no mapa, com bonus por companhia.
func share_xp(amount: int) -> int:
	var mates := avatars.size() if Net.area != "vila" else 0
	if mates == 0:
		return amount
	return maxi(roundi(amount * (1.0 + XP_BONUS * mates) / (mates + 1)), 1)


## Abre o quadro com o equipamento do jogador e pede os itens a ele.
func inspect_player(id: int) -> void:
	if avatars.has(id):
		hud.inspect.ask(avatars[id])
		Net.send_world("inspect", [], id)


## O companheiro sob o ponteiro: vale o corpo inteiro, dos pes ao nome.
func _hero_under(screen: Vector2) -> RemoteHero:
	var found: RemoteHero = null
	var best: float = 16.0 * main._zoom_now
	for other: RemoteHero in avatars.values():
		if not other.ready_to_hunt():
			continue
		var feet: Vector2 = main.bestiary.on_screen(other.pos + Vector3.UP * 0.1)
		var head: Vector2 = main.bestiary.on_screen(other.pos + Vector3.UP * 2.2)
		var distance := Geometry2D.get_closest_point_to_segment(screen, feet, head).distance_to(screen)
		if distance < best:
			best = distance
			found = other
	return found


## Botao direito num jogador: abre o menu dele (grupo, negociar).
func right_click_player(screen: Vector2) -> bool:
	# No meio da luta o botao direito continua sendo a habilidade.
	if main.region != "vila" and not main.bestiary.within(main.player.pos, SAFE_REACH).is_empty():
		return false
	var other := _hero_under(screen)
	if other != null:
		main.player.stop()
		if other.peer < 0:       # boneco de quem saiu: so ha a lojinha
			hud.stall.visit(other.peer)
			return true
		hud.open_menu(other, screen)
		return true
	return false


## Clique no balao ou no boneco de quem esta vendendo: abre a lojinha dele.
func click_shop(screen: Vector2) -> bool:
	var seller := hud.balloon_at(screen)
	if seller == 0:
		var other := _hero_under(screen)
		if other == null or other.shop == "":
			return false
		seller = other.peer
	main.player.stop()
	hud.stall.visit(seller)
	return true


# ------------------------------------------------------------------ chao

func _share_item(item: Dictionary, point: Vector3) -> void:
	var where: String = "vila" if Village.contains(point) else main.journey.loaded
	Net.drop_item(where, item, Vector3(point.x, 0, point.z))


func take(uid: int) -> void:
	Net.take_item(uid)


## Quem sorteia o que os monstros deixam cair.
func rolls_loot() -> bool:
	return Net.area == "vila" or Net.host == 0 or Net.host == Net.my_id()


func _on_ground_added(uid: int, where: String, item: Dictionary, at: Vector3) -> void:
	if where != Net.area:
		return
	ground[uid] = {"item": item, "at": at}
	_draw_ground()


func _on_ground_gone(uid: int) -> void:
	ground.erase(uid)
	for drop in main.loot.drops.duplicate():
		if drop.get("uid", 0) == uid:
			main.loot.remove(drop)


func _on_ground_taken(uid: int, item: Dictionary) -> void:
	_on_ground_gone(uid)
	main.keep_item(item)


## Poe na tela o que falta (o mapa pode ter sido montado depois do aviso).
func _draw_ground() -> void:
	var there := {}
	for drop in main.loot.drops:
		there[drop.get("uid", 0)] = true
	for uid: int in ground:
		if not there.has(uid):
			main.loot.put(ground[uid].item, ground[uid].at, uid)


func _forget_ground() -> void:
	for uid in ground.keys():
		_on_ground_gone(uid)


# ------------------------------------------------------------------ envio

func _process(delta: float) -> void:
	if main.player.state == Player.State.DEAD:
		hud.trade.cancel()
	_state_in -= delta
	if _state_in <= 0.0:
		_state_in = STATE_EVERY
		if not main.loading.busy():
			_send_state(state_now())
		if main.hero.level != _level:
			_level = main.hero.level
			Net.send_level(_level)
	_mobs_in -= delta
	if _mobs_in <= 0.0:
		_mobs_in = MOBS_EVERY
		if Net.area != "vila" and Net.host == Net.my_id() and not avatars.is_empty() and _in_place():
			_send_mobs()


## O meu boneco como os outros o veem (RemoteHero.apply).
func state_now() -> Array:
	var player: Player = main.player
	var body: HeroSprite = player.body
	return [player.pos, -body.position.y / Iso.PPY, body.shown[0], body.shown[1], body.shown[2],
			body.gripping(), player.state == Player.State.DEAD, player.airborne(),
			[main.hero.shield_left, main.orbit.count if main.orbit.active() else 0, main.orbit.angle, main.orbit.tint,
			player.spin_turns, main.spin_effect.color, main.spin_effect.reach,
			snappedf(main.hero.life / main.hero.max_life(), 0.01), main.fx.aura,
			snappedf(main.hero.es / main.hero.max_es(), 0.01) if main.hero.max_es() > 0.0 else -1.0,
			snappedf(main.hero.mana / main.hero.max_mana(), 0.01)]]


## Parado, o boneco nao precisa ser avisado 15 vezes por segundo (a vila cheia pesava no servidor).
func _send_state(data: Array) -> void:
	if data != _sent_state:
		_sent_state = data
		_repeats = STATE_REPEAT
	elif _repeats > 0:
		_repeats -= 1
	else:
		_still_for += STATE_EVERY
		if _still_for < STILL_EVERY:
			return
	_still_for = 0.0
	Net.send_state(data)


func _send_mobs() -> void:
	_mobs_round = (_mobs_round + 1) % MOBS_FULL
	var packet := PackedFloat32Array()
	for monster: Monster in main.bestiary.monsters:
		if monster.slot < 0:
			continue
		if not main.bestiary.hunters.any(func(hunter): return Iso.flat(hunter.pos, monster.pos) < SYNC_REACH):
			continue
		var data := monster.snapshot()
		if _mobs_round != 0 and _sent_mobs.get(monster.slot) == data:
			continue
		_sent_mobs[monster.slot] = data
		packet.append_array(data)
		if packet.size() >= PER_PACKET * Monster.SNAPSHOT:
			Net.send_world_fast("mobs", [packet])
			packet = PackedFloat32Array()
	if not packet.is_empty():
		Net.send_world_fast("mobs", [packet])


## Um monstro caiu no computador do dono: avisa o grupo.
func monster_died(monster: Monster) -> void:
	if monster.slot >= 0 and Net.area != "vila" and Net.host == Net.my_id() and _in_place():
		Net.send_world("dead", [monster.slot, monster.pos])


## Um monstro daqui acertou o companheiro: ele aplica o dano no computador dele.
func _strike_remote(who: Node2D, damage: int, element: String, attacker: String) -> void:
	Net.send_world("hurt", [damage, element, attacker], who.peer)


## Golpe, atordoamento etc. de quem nao e o dono vao para o dono aplicar.
func _act_on_host(monster: Monster, what: String, args: Array) -> void:
	if monster.slot >= 0 and Net.host != 0 and _in_place():
		Net.send_world("act", [monster.slot, what, args], Net.host)


## Todo disparo criado aqui aparece tambem para os outros (so o desenho; o dano e de quem criou).
func _on_stage_child(node: Node) -> void:
	if not node is Orb or node.has_meta("net") or avatars.is_empty() or not _in_place():
		return
	var orb: Orb = node
	Net.send_world_fast("orb", [orb.from, orb.to, orb.duration, orb.color, orb.arrow, orb.holy, orb.dagger, orb.flame, orb.sparkle, orb.trail, orb.thrown, orb.style])


func _share_effect(what: String, args: Array) -> void:
	if not avatars.is_empty() and _in_place():
		Net.send_world("fx", [what, args])


# ------------------------------------------------------------------ recebimento

func _on_world(from: int, kind: String, data: Array) -> void:
	if not _in_place():
		# Quem cai durante a carga entra na lista de mortos, senao ficaria de pe aqui para sempre.
		if kind == "dead" and _info.has("dead"):
			_info.dead.append(data[0])
		return
	match kind:
		"mobs":
			if from == Net.host:
				var all: PackedFloat32Array = data[0]
				for start in range(0, all.size(), Monster.SNAPSHOT):
					var monster: Monster = main.bestiary.by_slot(int(all[start]))
					if monster != null and monster.puppet:
						monster.apply_snapshot(all.slice(start, start + Monster.SNAPSHOT))
		"dead":
			if from == Net.host:
				var monster: Monster = main.bestiary.by_slot(data[0])
				if monster != null:
					monster.fall(data[1])
				elif main.dungeon != null:
					main.dungeon.dead[data[0]] = true
		"act":
			if Net.host == Net.my_id():
				_apply_act(data)
		"hurt":
			if from == Net.host:
				main.bestiary.last_attacker = data[2]
				main._on_monster_attack(data[0], data[1])
		"orb":
			_show_orb(data)
		"evento":
			main.quest_events.remote(data)
		"inspect":
			Net.send_world("gear", [main.inventory.equipped], from)
		"gear":
			if data.size() == 1 and data[0] is Dictionary:
				hud.inspect.show_gear(from, data[0])
		"fx":
			if avatars.has(from) and data[0] in EFFECTS:
				avatars[from].fx.callv(data[0], data[1])


func _apply_act(data: Array) -> void:
	var monster: Monster = main.bestiary.by_slot(data[0])
	if monster == null:
		return
	var args: Array = data[2]
	Monster.relayed = true
	match data[1]:
		"hurt":
			monster.hurt(args[0], args[1])
		"stun":
			monster.stun(args[0])
		"knock":
			monster.knock(args[0], args[1])
		"burn":
			monster.burn(args[0], args[1])
		"poison":
			monster.poison(args[0], args[1])
	Monster.relayed = false


func _show_orb(data: Array) -> void:
	var orb := Orb.new()
	orb.set_meta("net", true)
	orb.from = data[0]
	orb.to = data[1]
	orb.duration = data[2]
	orb.color = data[3]
	orb.arrow = data[4]
	orb.holy = data[5]
	orb.dagger = data[6]
	orb.flame = data[7]
	orb.sparkle = data[8]
	orb.trail = data[9]
	orb.thrown = data[10] if data.size() > 10 else ""
	orb.style = data[11] if data.size() > 11 else ""
	main.world.stage.add_child(orb)
	if not orb.arrow and not orb.dagger and orb.thrown == "" and orb.style != "chakram":
		main.world.add_light(Vector3.ZERO, orb.color, 2.5, 0.8, orb)


func _on_dropped(message := "Conexão perdida: siga jogando, estou tentando reconectar") -> void:
	main.loot.share = Callable()
	main.fx.echo = Callable()
	hud.trade.cancel()
	hud.stall.detach()
	_forget_ground()
	_forget_peers()
	main.bestiary.set_puppet(false)
	main.hotbar.notify(message)
	main.online = null
	main._place_portal()
	queue_free()
