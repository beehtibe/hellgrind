class_name ClassSkills
extends RefCounted
## As habilidades novas das quatro classes (paladino, ladino, arqueiro e mago) e o tiro do ataque comum
## de quem usa arco ou cajado. Os numeros de cada uma estao em Skills.NUM.
## `main` e o Main do jogo: daqui saem os danos, os efeitos e a cobranca de mana.

const ARROW := Color(0.85, 0.8, 0.65)
const ARCANE := Color(0.72, 0.45, 1.0)
const FIRE := Color(1.0, 0.5, 0.15)
const ICE := Color(0.5, 0.88, 1.0)
const SPARK := Color(0.85, 0.92, 1.0)
const ACID := Color(0.5, 1.0, 0.35)
const HOLY := Color(1.0, 0.85, 0.4)
const WARNING := Color(1.0, 0.3, 0.2)

## Animacao de cada habilidade (a que nao esta aqui usa "cast").
const ANIMS := {
	"grito": "raise", "terremoto": "attack", "nova": "raise", "cura": "raise", "martelo_divino": "raise",
	"redemoinho": "attack", "execucao": "attack", "adrenalina": "raise", "frasco": "attack",
	"envenenada": "raise", "barreira": "raise", "gelo_f": "raise",
	"consagracao": "raise", "chakram": "attack", "espinhos": "attack", "singular": "raise", "nevasca": "raise",
	"demolidor": "attack", "desafio": "attack", "estandarte": "raise", "sangria": "attack", "mil_cortes": "attack", "marca": "attack",
	"teia": "attack", "clones": "raise", "falcao": "raise", "balestra": "raise", "estrelas": "raise", "trovoada": "raise",
}
const STEEL := Color(0.78, 0.8, 0.86)
const SHADOW := Color(0.55, 0.3, 0.85)
const BLOOD := Color(0.9, 0.12, 0.1)

var _cyclone_in := 0.0           # tempo ate a proxima volta do Ciclone ascendido (ligado)
var _sigils := {}                # Sentenca: monstros com selo -> geracao do selo (para espalhar)
var main                          # o Main (sem tipo, para chamar as funcoes dele)
var _zones: Array = []            # chao que fere de tempos em tempos: {"at", "radius", "left", "tick", "power", "kind"}
var _prop_serial := 0             # nomes unicos dos objetos das habilidades no mundo (fx.prop)
var _traps: Array = []            # armadilhas no chao: {"at", "radius", "power", "stun", "left", "node"}
var _aura_in := 0.0              # tempo ate o proximo pulso da Nova Arcana


func _level(id: String) -> int:
	return maxi(main.hero.level_of(id), 1)


## O numero da habilidade, ja com o que os itens unicos vestidos somam a ele.
const BOOSTED := {"power": "_dano", "heal": "_dano", "radius": "_area", "time": "_tempo", "stun": "_tempo", "range": "_alcance"}


func _n(id: String, key: String) -> float:
	var value := Skills.num(id, key, _level(id))
	return value * main.hero.boost(id + BOOSTED[key]) if BOOSTED.has(key) else value


## Quantos a mais (projeteis, golpes, saltos) os unicos dao.
func _extra(id: String) -> int:
	return int(main.hero.power(id + "_extra"))


## Um tiro, ou um leque deles quando um unico soma projeteis.
func _fan(id: String, origin: Vector3, forward: Vector3, spec: Dictionary) -> void:
	var count := 1 + _extra(id)
	for i in count:
		shoot(origin, forward.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.16), spec.duplicate())


## As direcoes de um leque a partir de `forward`: a normal e as copias que os unicos dao.
func _spread(forward: Vector3, count: int, angle: float) -> Array:
	return range(count).map(func(i): return forward.rotated(Vector3.UP, (i - (count - 1) * 0.5) * angle))


## Os pontos em volta de `center` onde caem as copias que os unicos dao.
func _around(center: Vector3, count: int, reach: float) -> Array:
	var spots: Array = [center]
	for i in count:
		spots.append(center + Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, TAU * i / maxi(count, 1) + 0.6))
	return spots


func _later(seconds: float, action: Callable) -> void:
	main.get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(main.player) and main.player.state != Player.State.DEAD:
			action.call())


## O ponto do chao pedido, no maximo `reach` metros do heroi.
func _spot(aim: Vector3, reach: float) -> Vector3:
	var to: Vector3 = aim - main.player.pos
	to.y = 0.0
	return main.world.free_spot(main.player.pos + to.limit_length(reach))


# ------------------------------------------------------------------ usar

## Chamado pelo Main quando uma habilidade nova e acionada. A mana e a recarga so saem se ela comecou.
func use(id: String, aim: Vector3, cost: float) -> void:
	var player: Player = main.player
	var hero: Hero = main.hero
	player.cancel()
	match id:
		"recuo":
			# Vai para o cursor mesmo, sem a ajuda de mira: esquivando, ninguem quer ser puxado para um bicho.
			var cursor: Vector3 = main._ground_point(main.get_viewport().get_mouse_position())
			main._run_over.clear()
			main._dash_id = "esquiva"
			var from: Vector3 = player.pos
			if player.dash(cursor, _n(id, "range")):
				hero.vanish_left = 0.3
				main._spent(id, cost)
				main.fx.dash_started()
				main.fx.leap_back(from)
		"teleporte":
			var spot: Vector3 = player.fenced(_spot(aim, _n(id, "range")))
			main.fx.smoke_puff(player.pos)
			main.fx.vortex(player.pos)
			player.face_toward(aim)
			player.blink(spot)
			main.fx.smoke_puff(spot)
			main.fx.vortex(spot)
			main.fx.blast(spot, 1.4, ARCANE)
			if hero.power("teleporte_dano") > 0.0:
				main.fx.shockwave(spot, 2.8, ARCANE)
				main._hit_area(spot, 2.8, hero.power("teleporte_dano") / 100.0, 4.0, 0.5, true)
			hero.vanish_left = 0.3
			main._spent(id, cost)
		"armadilha":
			for spot in _around(_spot(aim, 6.0), _extra(id), 1.8):
				_place_trap(main.world.free_spot(spot))
			main._spent(id, cost)
		"minas":
			var center := _spot(aim, 8.0)
			var count := 5 + _extra(id)
			for i in count:
				var ring := 0.7 + 0.8 * float(i % 3)
				var spot: Vector3 = center + Vector3(ring, 0, 0).rotated(Vector3.UP, TAU * i / count)
				_place_trap(main.world.free_spot(spot), true)
			main.fx.dust(center, 14)
			main._spent(id, cost)
		"costas":
			if _backstab(aim):
				main._spent(id, cost)
		_:
			var target: Vector3 = aim
			if player.act(ANIMS.get(id, "cast"), aim, func(): _release(id, target)):
				main._spent(id, cost)


## O instante do efeito, no meio da animacao.
func _release(id: String, aim: Vector3) -> void:
	var player: Player = main.player
	var hero: Hero = main.hero
	var origin: Vector3 = player.pos + player.forward() * 0.6 + Vector3.UP * 1.2
	var forward: Vector3 = player.forward()
	match id:
		# --- paladino
		"grito":
			var radius := _n(id, "radius")
			main.fx.war_cry(player.pos, radius)
			hero.cry_left = Skills.CRY_TIME
			main.fx.dust(player.pos, 24)
			main._hit_area(player.pos, radius, _n(id, "power"), 6.0, _n(id, "stun"))
		"terremoto":
			var center: Vector3 = player.pos
			for wave in 3 + _extra(id):
				_later(wave * 0.35, func():
					var radius := _n(id, "radius") + 1.2 * wave
					main.fx.slam(center, radius)
					main.fx.quake(center, radius)
					main._hit_area(center, radius, _n(id, "power"), 4.0, 0.6))
		"nova":
			# Estoura onde o mouse esta, ate 9 m de distancia.
			var radius := _n(id, "radius")
			var spots := _around(_spot(aim, 9.0), _extra(id), radius * 1.4)
			for i in spots.size():
				var spot: Vector3 = main.world.free_spot(spots[i])
				var burst := func():
					main.fx.holy_burst(spot, radius)
					main.fx.column(spot, HOLY, 1.4)
					main._hit_area(spot, radius, _n(id, "power"), 3.0, 0.0, true)
				if i == 0:
					burst.call()
				else:
					_later(0.15 * i, burst)
		"consagracao":
			var radius := _n(id, "radius")
			main.fx.consecration(player.pos, radius, _n(id, "time"))
			_zones.append({"at": player.pos, "radius": radius, "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "holy",
					"heal": _n(id, "heal"), "follow": hero.power("consagracao_segue") > 0.0})
		"cura":
			var amount := roundi(hero.max_life() * _n(id, "heal"))
			hero.life = minf(hero.life + amount, hero.max_life())
			main._damage_text("+" + Inventory.short(amount), player.pos + Vector3.UP * 1.9, Color(0.5, 1.0, 0.55))
			main.fx.buff("cura", 1.2)
		"martelo_divino":
			var strikes := _around(_spot(aim, 10.0), _extra(id), _n(id, "radius") * 1.3)
			for i in strikes.size():
				_delayed_strike(strikes[i], _n(id, "radius"), _n(id, "power"), _n(id, "stun"), HOLY, 0.7 + 0.18 * i, 0.0, "pillar")
		# --- ladino
		"redemoinho":
			var radius := _n(id, "radius")
			for hit in 2 + _extra(id):
				_later(hit * 0.22, func():
					main.fx.whirl(player.pos, radius)
					main._hit_area(player.pos, radius, _n(id, "power"), 3.0))
		"execucao":
			_execute()
		"chakram":
			_throw_chakram()
		"espinhos":
			_spikes()
		"adrenalina":
			hero.haste_left = _n(id, "time")
			main.fx.buff("adrenalina", 1.6)
		"frasco":
			for spot in _around(_spot(aim, 8.0), _extra(id), _n(id, "radius") * 1.4):
				_throw_acid(spot)
		# --- arqueiro
		"flecha":
			var pierce := hero.level_of("perfurante") > 0 or hero.power("flecha_perfura") > 0.0
			_fan(id, origin, forward, {"power": _n(id, "power") * (1.0 + 0.1 * hero.level_of("perfurante")), "pierce": pierce,
					"arrow": true, "color": ARROW, "speed": 22.0})
		"salva":
			var count := Skills.salvo_count(hero.level_of("saraivada")) + _extra(id)
			for i in count:
				shoot(origin, forward.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.13),
						{"power": _n(id, "power"), "arrow": true, "color": ARROW, "speed": 21.0, "pierce": hero.power("salva_perfura") > 0.0})
		"explosiva":
			_fan(id, origin, forward, {"power": _n(id, "power"), "arrow": true, "color": FIRE, "speed": 20.0, "trail": FIRE,
					"explode": _n(id, "radius"), "burn": 3.0, "fx": "fire", "style": "flecha_fogo", "magic": true,
					"split": 8 if hero.power("explosiva_estilhaca") > 0.0 else 0, "split_share": 0.3, "reach": 4.5})
		"poderoso":
			_fan(id, origin, forward, {"power": _n(id, "power"), "arrow": true, "color": Color(1.0, 0.95, 0.8), "speed": 28.0, "trail": Color(1.0, 0.85, 0.4),
					"pierce": true, "push": 7.0, "stun": 0.6, "range": 13.0, "style": "flecha_forte"})
		"glacial":
			shoot(origin, forward, {"power": _n(id, "power"), "arrow": true, "color": ICE, "speed": 20.0, "trail": ICE,
					"explode": _n(id, "radius"), "stun": _n(id, "stun"), "fx": "ice", "style": "flecha_gelo", "magic": true})
		"estilhaco":
			_fan(id, origin, forward, {"power": _n(id, "power"), "arrow": true, "color": Color(1.0, 0.85, 0.5), "speed": 21.0,
					"trail": Color(1.0, 0.75, 0.35), "explode": 1.4, "split": 12, "reach": _n(id, "radius")})
		"ciclone":
			_cyclone(_n(id, "power"), _n(id, "radius"), 16 + _extra(id))
		"granada":
			for spot in _around(_spot(aim, 9.0), _extra(id), _n(id, "radius") * 1.4):
				_throw_powder(spot)
		"chuva_f":
			var spot := _spot(aim, 10.0)
			main.fx.blast(spot, _n(id, "radius"), Color(ARROW, 0.6))
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "arrows",
					"follow": hero.power("chuva_f_segue") > 0.0})
		"envenenada":
			hero.venom_left = _n(id, "time")
			hero.venom_id = id
			main.fx.buff("veneno", 1.4)
		# --- mago
		"misseis":
			var count := Skills.missile_count(hero.level_of("salva_a")) + _extra(id)
			for i in count:
				shoot(origin, forward.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.17),
						{"power": _n(id, "power"), "color": ARCANE, "speed": 15.0, "sparkle": true, "pierce": hero.power("misseis_perfura") > 0.0})
		"bola":
			_fan(id, origin, forward, {"power": _n(id, "power"), "color": FIRE, "speed": 12.0, "flame": true, "explode": _n(id, "radius"), "burn": 3.0, "fx": "fire",
					"ground": 3.0 if hero.power("bola_chao") > 0.0 else 0.0})
		"gelo_f":
			var radius := _n(id, "radius")
			var frost := 1.0 + 0.1 * hero.level_of("frio")
			main.fx.frost_nova(player.pos, radius)
			main._hit_area(player.pos, radius, _n(id, "power") * frost, 2.0, _n(id, "stun") + 0.1 * hero.level_of("frio"), true)
		"raio_e":
			_chain(origin, aim)
		"orbe_a":
			for direction in _spread(forward, 1 + _extra(id), 0.45):
				_arcane_orb(origin, direction)
		"singular":
			var spot := _spot(aim, 9.0)
			main.fx.black_hole(spot, _n(id, "radius"), _n(id, "time"))
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "vortex"})
		"nevasca":
			var spot := _spot(aim, 10.0)
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "snow",
					"stun": _n(id, "stun"), "follow": hero.power("nevasca_segue") > 0.0})
		"barreira":
			hero.shield_power = _n(id, "block")
			hero.shield_left = _n(id, "time")
			hero.shield_id = id
			main._aura = 0.0
			main.fx.shield_burst()
		"muro":
			_fire_wall(aim)
		"meteoro":
			var falls := _around(_spot(aim, 10.0), _extra(id), _n(id, "radius") * 1.3)
			for i in falls.size():
				_delayed_strike(falls[i], _n(id, "radius"), _n(id, "power"), _n(id, "stun"), FIRE, 1.1 + 0.25 * i, 3.0, "meteor")
		_:
			_release_new(id, aim, origin, forward)


# ------------------------------------------------------------------ Nova Arcana

## Liga ou desliga. O primeiro pulso sai na hora.
func toggle_aura() -> void:
	if main.hero.aura_on:
		stop_aura("Nova Arcana desligada")
	elif main._weapon_kind() != "cajado":
		main.hotbar.notify("Nova Arcana: só com cajado equipado")
	elif main.hero.mana < main.hero.cost_to_start("nova_a"):
		main.hotbar.notify("Mana insuficiente")
	else:
		main.hero.aura_on = true
		_aura_in = 0.0
		main.hotbar.notify("Nova Arcana ligada")


func stop_aura(why := "") -> void:
	if not main.hero.aura_on:
		return
	main.hero.aura_on = false
	main.fx.aura = 0.0
	if why != "":
		main.hotbar.notify(why)


func _update_aura(delta: float) -> void:
	var hero: Hero = main.hero
	if not hero.aura_on:
		return
	if main.player.state == Player.State.DEAD or hero.level_of("nova_a") == 0 or main._weapon_kind() != "cajado":
		stop_aura()
		return
	main.fx.aura = _n("nova_a", "radius")
	_aura_in -= delta
	if _aura_in > 0.0:
		return
	# O unico que encurta o intervalo tambem barateia o pulso: a mana por segundo nao muda.
	var pace := 1.0 - minf(hero.power("nova_a_recarga"), 80.0) / 100.0
	var cost: float = hero.cost_to_start("nova_a") * pace
	if hero.mana < cost:
		stop_aura("Sem mana: Nova Arcana desligada")
		return
	hero.mana -= cost
	_aura_in = Skills.AURA_EVERY * pace
	main.fx.aura_pulse(main.player.pos, main.fx.aura)
	for monster in main.bestiary.within(main.player.pos, main.fx.aura):
		main.fx.spark(monster.pos + Vector3.UP * 0.8)
	main._hit_area(main.player.pos, main.fx.aura, _n("nova_a", "power"), 0.0, 0.3 if hero.power("nova_a_congela") > 0.0 else 0.0, true)


# ------------------------------------------------------------------ efeitos

## Um golpe do ceu: marca no chao, meteoro ou lanca de luz caindo e o impacto (Martelo Divino, Meteoro).
func _delayed_strike(aim: Vector3, radius: float, power: float, stun: float, color: Color, delay: float, burn: float, kind: String) -> void:
	var spot := _spot(aim, 10.0)
	main.fx.sky_strike(spot, radius, delay, color, kind)
	_later(delay, func():
		main.fx.slam(spot, radius)
		if kind == "meteor":
			main.fx.explosion(spot, radius * 1.2, color)
			main.fx.crater(spot, radius)
			main.fx.burning_ground(spot, radius * 0.7, 3.0)
		else:
			main.fx.column(spot, color, radius * 0.6)
			main.fx.holy_burst(spot, radius)
		main._hit_area(spot, radius, power, 4.0, stun, true)
		if burn > 0.0:
			for monster in main.bestiary.within(spot, radius):
				_burn(monster, burn)
			_burn_dummy(spot, radius, burn))


func _burn(monster: Monster, seconds: float) -> void:
	monster.burn(_burn_tick(), seconds + 0.3 * main.hero.level_of("queimadura"))


## O mesmo no boneco de treino, se ele estiver dentro do raio.
func _burn_dummy(at: Vector3, radius: float, seconds: float) -> void:
	if Iso.flat(main.DUMMY_POS, at) <= radius + 0.3:
		main.burn_dummy(_burn_tick(), seconds + 0.3 * main.hero.level_of("queimadura"))


func _burn_tick() -> int:
	var hero: Hero = main.hero
	return maxi(roundi(hero.damage(true) * 0.2 * (1.0 + 0.15 * hero.level_of("queimadura"))), 1)


## Disparo que acerta o boneco: dano e, se for de fogo, queimadura.
func _shot_dummy(amount: int, burn: float) -> void:
	main._hurt_dummy(amount, 0.3, 0.02)
	if burn > 0.0:
		_burn_dummy(main.DUMMY_POS, 0.0, burn)


## Execucao: avanca no inimigo mais proximo a frente; dano dobrado se ele esta quase morto.
func _execute() -> void:
	var player: Player = main.player
	var forward: Vector3 = player.forward()
	var prey: Monster = null
	var nearest := 4.2
	for monster in main.bestiary.monsters:
		if monster.dead:
			continue
		var to: Vector3 = monster.pos - player.pos
		to.y = 0.0
		if forward.dot(to.normalized()) > 0.5 and to.length() < nearest:
			nearest = to.length()
			prey = monster
	var dummy: Vector3 = main.DUMMY_POS - player.pos
	dummy.y = 0.0
	var on_dummy := forward.dot(dummy.normalized()) > 0.5 and dummy.length() < nearest
	if on_dummy:
		prey = null
		nearest = dummy.length()
	var lunge := 1.5 if prey == null and not on_dummy else maxf(nearest - 0.9, 0.0)
	player.pos = main.world.step(player.pos, forward * lunge, Player.RADIUS)
	player.sync()
	main.fx.dash_step()
	main.fx.thrust(player.pos, player.facing, 2.4)
	if on_dummy:
		main.fx.execution(main.DUMMY_POS)
		main._hurt_dummy(main._skill_damage(_n("execucao", "power")), 0.5, 0.0)
	if prey == null:
		return
	var power := _n("execucao", "power")
	if prey.life < prey.info.life * 0.35:
		power *= 2.0
		main._damage_text("EXECUÇÃO!", prey.pos + Vector3.UP * (prey.info.height + 0.5), Color(1.0, 0.35, 0.3))
	main.fx.execution(prey.pos)
	main._hurt_monster(prey, main._skill_damage(power))
	if prey.dead and main.hero.power("execucao_reinicia") > 0.0:
		main.hero.cooldowns.erase("execucao")


## Frasco Acido: estoura onde cai e deixa o chao corroendo.
func _throw_acid(aim: Vector3) -> void:
	var spot := _spot(aim, 8.0)
	var radius := _n("frasco", "radius")
	var seconds := _n("frasco", "time")
	var flask := Orb.new()
	flask.thrown = "frasco"
	flask.from = main.player.pos + Vector3.UP * 1.4
	flask.to = spot + Vector3.UP * 0.2
	flask.duration = 0.4
	main.world.stage.add_child(flask)
	_later(0.4, func():
		main.fx.splash(spot, ACID)
		main._hit_area(spot, radius, _n("frasco", "power"), 2.0, 0.0, true)
		for monster in main.bestiary.within(spot, radius):
			_burn(monster, 4.0)
		_burn_dummy(spot, radius, 4.0)
		main.fx.acid_pool(spot, radius, seconds)
		_zones.append({"at": spot, "radius": radius, "left": seconds, "tick": 0.5, "power": 0.2, "kind": "acid"}))


## Ciclone de Flechas: duas voltas, a segunda no meio das flechas da primeira.
func _cyclone(power: float, reach: float, count: int) -> void:
	for wave in 2:
		_later(wave * 0.18, func():
			var center: Vector3 = main.player.pos
			if wave == 0:
				main.fx.cyclone(center, reach * 0.55)
			for i in count:
				var direction := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * (i + wave * 0.5) / count)
				shoot(center + direction * 0.4 + Vector3.UP * 1.1, direction,
						{"power": power, "arrow": true, "color": ARROW, "speed": 19.0, "pierce": true, "range": reach, "trail": Color(1.0, 0.8, 0.4)}))


## Flecha Estilhacante: do ponto do impacto saem estilhacos em todas as direcoes.
func _shatter(at: Vector3, spec: Dictionary) -> void:
	var count: int = spec.split
	main.fx.shatter_burst(at)
	for i in count:
		var direction := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / count + 0.2)
		shoot(at + direction * 0.3 + Vector3.UP * 0.9, direction,
				{"power": spec.power * spec.get("split_share", 0.6), "arrow": true, "color": spec.color, "speed": 17.0, "pierce": true, "range": spec.reach})


## Granada de polvora: voa ate o ponto, explode e deixa o chao queimando.
func _throw_powder(aim: Vector3) -> void:
	var spot := _spot(aim, 9.0)
	var radius := _n("granada", "radius")
	var power := _n("granada", "power")
	var bomb := Orb.new()
	bomb.thrown = "polvora"
	bomb.from = main.player.pos + Vector3.UP * 1.6
	bomb.to = spot + Vector3.UP * 0.2
	bomb.duration = 0.4
	main.world.stage.add_child(bomb)
	_later(0.4, func():
		main.fx.explosion(spot, radius, FIRE)
		main.fx.slam(spot, radius)
		main.fx.burning_ground(spot, radius * 0.8, 2.5)
		main._hit_area(spot, radius, power, 5.0, 0.5, true)
		for monster in main.bestiary.within(spot, radius):
			_burn(monster, 3.0)
		_burn_dummy(spot, radius, 3.0)
		_zones.append({"at": spot, "radius": radius * 0.8, "left": 2.5, "tick": 0.5, "power": power * 0.12, "kind": "fire"}))


## Muralha de Fogo: uma fileira de chamas atravessada em relacao a quem lancou.
func _fire_wall(aim: Vector3) -> void:
	var spot := _spot(aim, 9.0)
	var along: Vector3 = (spot - main.player.pos)
	along.y = 0.0
	if along.length() < 0.1:
		along = main.player.forward()
	var side: Vector3 = along.normalized().cross(Vector3.UP)
	var seconds := _n("muro", "time")
	var damage := _n("muro", "power")
	for k in range(-2, 3):
		var point: Vector3 = main.world.free_spot(spot + side * k * 1.3)
		main.fx.burning_ground(point, 1.1, seconds)
		main.fx.wall_flames(point, seconds)
		main.fx.explosion(point, 1.0, FIRE)
		_zones.append({"at": point, "radius": 1.1, "left": seconds, "tick": 0.3, "power": damage, "kind": "fire"})


## Relampago: salta de inimigo em inimigo (o mais perto do mouse primeiro), perdendo forca a cada salto.
## Cada raio e um zigue-zague que pisca; os saltos acontecem em sequencia.
func _chain(origin: Vector3, aim: Vector3) -> void:
	var player: Player = main.player
	var first: Monster = null
	var best := 5.0
	for monster in main.bestiary.monsters:
		if monster.dead or Iso.flat(monster.pos, player.pos) > 12.0:
			continue
		var distance := Iso.flat(monster.pos, aim)
		if distance < best:
			best = distance
			first = monster
	if first == null:
		if Iso.flat(main.DUMMY_POS, aim) < 3.0 and Iso.flat(main.DUMMY_POS, player.pos) < 12.0:
			main.fx.lightning(origin, main.DUMMY_POS + Vector3.UP * 1.1)
			main._hurt_dummy(main._skill_damage(_n("raio_e", "power"), true), 0.3, 0.02)
		else:
			main.fx.lightning(origin, origin + player.forward() * 5.0)
		return
	var chain: Array = [first]
	var current: Monster = first
	var forked: bool = main.hero.power("raio_e_bifurca") > 0.0
	for jump in Skills.chain_jumps(main.hero.level_of("conduzir")) + _extra("raio_e") + (3 if forked else 0):
		var next: Monster = null
		var near := 5.5
		for monster in main.bestiary.monsters:
			if monster.dead or monster in chain:
				continue
			var gap := Iso.flat(monster.pos, current.pos)
			if gap < near:
				near = gap
				next = monster
		if next == null:
			break
		chain.append(next)
		current = next
	var power := _n("raio_e", "power")
	var from: Vector3 = origin
	for i in chain.size():
		var victim: Monster = chain[i]
		var start := from
		var amount: float = power * (1.0 if forked else pow(0.85, i))
		_later(0.09 * i, func():
			if not is_instance_valid(victim) or victim.dead:
				return
			var hit_at: Vector3 = victim.pos + Vector3.UP * 1.0
			main.fx.lightning(start, hit_at)
			main._hurt_monster(victim, main._skill_damage(amount, true))
			victim.stun(0.35))
		from = victim.pos + Vector3.UP * 1.0


# ------------------------------------------------------------------ Lamina Retornante, espinhos e orbe

## Parede de verdade. O boneco de treino e solido, mas laminas, espinhos e orbe passam por ele ferindo.
func _wall(point: Vector3) -> bool:
	return main.world.blocks_shot(point) and Iso.flat(point, main.DUMMY_POS) > 0.6


## Ate onde um tiro vai, parando na parede.
func _clear_length(origin: Vector3, direction: Vector3, reach: float) -> float:
	var length := 0.0
	while length < reach and not _wall(origin + direction * (length + 0.1)):
		length += 0.1
	return length


func _throw_chakram() -> void:
	for direction in _spread(main.player.forward(), 1 + _extra("chakram"), 0.35):
		_launch_chakram(direction)


func _launch_chakram(forward: Vector3) -> void:
	var from: Vector3 = main.player.pos + forward * 0.6 + Vector3.UP * 1.0
	var far: Vector3 = from + forward * _clear_length(from, forward, _n("chakram", "range"))
	var seconds := maxf(Iso.flat(from, far) / 14.0, 0.1)
	_blade(from, far, seconds)
	# A volta procura a mao de quem atirou, onde quer que ele esteja.
	_later(seconds, func():
		var hand: Vector3 = main.player.pos + Vector3.UP * 1.0
		_blade(far, hand, maxf(Iso.flat(far, hand) / 14.0, 0.1)))


## Um trecho do voo da lamina: fere cada um na hora em que passa por ele.
func _blade(from: Vector3, to: Vector3, seconds: float) -> void:
	var disc := Orb.new()
	disc.style = "chakram"
	disc.from = from
	disc.to = to
	disc.duration = seconds
	main.world.stage.add_child(disc)
	var line := to - from
	line.y = 0.0
	var length := maxf(line.length(), 0.1)
	var direction := line / length
	var amount: int = main._skill_damage(_n("chakram", "power"))
	for monster in main.bestiary.monsters:
		var rel: Vector3 = monster.pos - from
		rel.y = 0.0
		var ahead := rel.dot(direction)
		if not monster.dead and ahead > -0.3 and ahead < length + 0.3 and (rel - direction * ahead).length() < monster.info.radius + 0.5:
			var prey: Monster = monster
			_when(seconds * clampf(ahead / length, 0.0, 1.0), func(): _strike(prey, amount, {}, direction))
	var dummy: Vector3 = main.DUMMY_POS - from
	dummy.y = 0.0
	var along := dummy.dot(direction)
	if along > -0.3 and along < length + 0.3 and (dummy - direction * along).length() < 0.8:
		_when(seconds * clampf(along / length, 0.0, 1.0), func(): _shot_dummy(amount, 0.0))


## Espinhos em fileira, um depois do outro. Cada inimigo so e furado uma vez, mesmo com varias fileiras.
func _spikes() -> void:
	var from: Vector3 = main.player.pos
	var struck: Array = []
	var hit := {"dummy": false}
	var power := _n("espinhos", "power")
	var stun := _n("espinhos", "stun")
	for forward: Vector3 in _spread(main.player.forward(), 1 + _extra("espinhos"), 0.45):
		for i in int(_n("espinhos", "range") / 1.1):
			var point: Vector3 = from + forward * (1.2 + 1.1 * i)
			if _wall(point + Vector3.UP * 1.2):
				break
			_later(0.07 * i, func():
				main.fx.spike(point)
				for monster in main.bestiary.within(point, 0.9):
					if monster in struck:
						continue
					struck.append(monster)
					monster.stun(stun)
					main._hurt_monster(monster, main._skill_damage(power))
				if not hit.dummy and Iso.flat(main.DUMMY_POS, point) <= 1.2:
					hit.dummy = true
					main._hurt_dummy(main._skill_damage(power), 0.45, 0.0))


## Orbe Arcano: voa devagar soltando raios e estoura onde para.
func _arcane_orb(origin: Vector3, forward: Vector3) -> void:
	var speed := 4.5
	var length := _clear_length(origin, forward, _n("orbe_a", "range"))
	var orb := Orb.new()
	orb.style = "orbe_arcano"
	orb.color = ARCANE
	orb.from = origin
	orb.to = origin + forward * length
	orb.duration = maxf(length / speed, 0.1)
	var end := Vector3(orb.to.x, 0.0, orb.to.z)
	var power := _n("orbe_a", "power")
	orb.arrived.connect(func():
		main.fx.blast(end, 1.8, ARCANE)
		main._hit_area(end, 1.8, power * 2.0, 2.0, 0.0, true))
	main.world.stage.add_child(orb)
	main.world.add_light(Vector3.ZERO, ARCANE, 3.5, 1.1, orb)
	var after := 0.15
	while after < orb.duration:
		var at: Vector3 = origin + forward * (after * speed)
		_when(after, func(): _zap(at))
		after += 0.3


## Os raios do orbe: ate tres inimigos, os mais proximos.
func _zap(at: Vector3) -> void:
	var ground := Vector3(at.x, 0.0, at.z)
	var radius := _n("orbe_a", "radius")
	var power := _n("orbe_a", "power")
	var near: Array = main.bestiary.within(ground, radius)
	near.sort_custom(func(a, b): return Iso.flat(a.pos, ground) < Iso.flat(b.pos, ground))
	for monster in near.slice(0, 3):
		main.fx.lightning(at, monster.pos + Vector3.UP * 0.9)
		main._hurt_monster(monster, main._skill_damage(power, true))
	if Iso.flat(main.DUMMY_POS, ground) <= radius:
		main.fx.lightning(at, main.DUMMY_POS + Vector3.UP * 1.1)
		main._hurt_dummy(main._skill_damage(power, true), 0.3, 0.02)


# ------------------------------------------------------------------ tiros

## Um disparo (flecha ou energia). spec: power (fracao do dano) ou amount (dano fixo), color, arrow, speed,
## pierce (atravessa), explode (raio da explosao), burn (segundos), stun, push, range.
func shoot(origin: Vector3, direction: Vector3, spec: Dictionary) -> void:
	var world: World = main.world
	var bestiary: Bestiary = main.bestiary
	var pierce: bool = spec.get("pierce", false)
	var reach: float = spec.get("range", 11.0)
	var explode: float = spec.get("explode", 0.0)
	var length := 0.0
	var on_dummy := false
	while length < reach:
		var at: Vector3 = origin + direction * length
		if Iso.flat(at, main.DUMMY_POS) < 0.4:
			on_dummy = true
			if not pierce:
				break
		if world.blocks_shot(at):
			break
		length += 0.1
	var victims: Array = []
	if pierce:
		for monster in bestiary.monsters:
			var to: Vector3 = monster.pos - origin
			to.y = 0.0
			var ahead := to.dot(direction)
			if ahead > 0.0 and ahead < length and (to - direction * ahead).length() < monster.info.radius + 0.3:
				victims.append(monster)
	else:
		var prey: Array = bestiary.along(origin, direction, length)
		if not prey.is_empty():
			length = prey[1]
			on_dummy = false
			victims.append(prey[0])
	# Disparo de energia e magico; flecha e fisica, salvo as encantadas.
	var magic: bool = spec.get("magic", not spec.get("arrow", false))
	var amount: int = spec.amount if spec.has("amount") else main._skill_damage(spec.get("power", 1.0), magic)
	var bolt := Orb.new()
	bolt.from = origin
	bolt.to = origin + direction * length
	# Quanto mais velocidade de ataque / conjuracao, mais rapido o disparo voa.
	bolt.duration = maxf(length / (spec.get("speed", 14.0) * (main.hero.cast_speed() if magic else main.hero.attack_speed())), 0.05)
	bolt.color = spec.get("color", ARCANE)
	bolt.arrow = spec.get("arrow", false)
	bolt.style = spec.get("style", "")
	if bolt.arrow and bolt.style == "" and main.hero.venom_left > 0.0:
		bolt.style = "flecha_veneno"
	bolt.flame = spec.get("flame", false)
	bolt.sparkle = spec.get("sparkle", false)
	bolt.dagger = spec.get("dagger", false)
	bolt.holy = spec.get("holy", false)
	bolt.trail = spec.get("trail", Color(0, 0, 0, 0))
	var ground := Vector3(bolt.to.x, 0.0, bolt.to.z)
	if explode > 0.0:
		bolt.arrived.connect(func():
			match spec.get("fx", ""):
				"fire":
					main.fx.explosion(ground, explode, bolt.color)
				"ice":
					main.fx.frost_nova(ground, explode)
				_:
					main.fx.blast(ground, explode, bolt.color)
			for monster in bestiary.within(ground, explode):
				_strike(monster, amount, spec, direction)
			if Iso.flat(main.DUMMY_POS, ground) <= explode + 0.3:
				_shot_dummy(amount, spec.get("burn", 0.0)))
	elif pierce:
		# Quem atravessa fere cada um na hora em que passa por ele, nao so no fim do voo.
		if on_dummy:
			_when(bolt.duration * Iso.flat(origin, main.DUMMY_POS) / maxf(length, 0.1), func(): _shot_dummy(amount, spec.get("burn", 0.0)))
		for victim in victims:
			var to: Vector3 = victim.pos - origin
			to.y = 0.0
			_when(bolt.duration * to.dot(direction) / maxf(length, 0.1), func(): _strike(victim, amount, spec, direction))
	else:
		if on_dummy:
			bolt.arrived.connect(func(): _shot_dummy(amount, spec.get("burn", 0.0)))
		for victim in victims:
			bolt.arrived.connect(func(): _strike(victim, amount, spec, direction))
	if spec.get("split", 0) > 0:
		bolt.arrived.connect(func(): _shatter(ground, spec))
	if spec.get("ground", 0.0) > 0.0:
		# Bola de Fogo ascendida: o chao fica queimando onde ela estoura.
		bolt.arrived.connect(func():
			var seconds: float = spec.ground
			main.fx.burning_ground(ground, maxf(explode, 1.5), seconds)
			_zones.append({"at": ground, "radius": maxf(explode, 1.5), "left": seconds, "tick": 0.5, "power": spec.get("power", 1.0) * 0.15, "kind": "fire"}))
	world.stage.add_child(bolt)
	if not bolt.arrow:
		world.add_light(Vector3.ZERO, bolt.color, 3.0, 1.0, bolt)


## Faz algo daqui a pouco, mesmo que quem atirou caia no caminho (o disparo ja saiu).
func _when(seconds: float, action: Callable) -> void:
	main.get_tree().create_timer(maxf(seconds, 0.01), false).timeout.connect(action)


func _strike(victim: Monster, amount: int, spec: Dictionary, direction: Vector3) -> void:
	if not is_instance_valid(victim) or victim.dead:
		return
	if spec.get("fatal", false) and (victim.stunned() or victim.life >= victim.info.life * 0.9):
		amount *= 2
		main._damage_text("FATAL!", victim.pos + Vector3.UP * (victim.info.height + 0.5), Color(1.0, 0.85, 0.3))
	if spec.get("shatter", false):
		if victim.stunned():
			amount = roundi(amount * 2.5)
			main._damage_text("ESTILHAÇA!", victim.pos + Vector3.UP * (victim.info.height + 0.5), ICE)
			main.fx.frost_nova(victim.pos, 1.2)
		if main.hero.power("lanca_gelo_estilhaca") > 0.0:
			main.fx.frost_nova(victim.pos, 2.2)
			main._hit_area(victim.pos, 2.2, spec.get("power", 1.0) * 0.5, 0.0, 0.5, true)
	if spec.has("expose"):
		victim.expose(spec.expose[0], spec.expose[1])
	if spec.has("mark"):
		victim.marked_left = spec.mark
		victim.mark_power = spec.get("power", 1.0)
	main._hurt_monster(victim, amount)
	if spec.get("stun", 0.0) > 0.0:
		victim.stun(spec.stun)
	if spec.get("burn", 0.0) > 0.0:
		_burn(victim, spec.burn)
	if spec.get("push", 0.0) > 0.0:
		victim.knock(direction, spec.push)
	main.fx.spark(victim.pos + Vector3.UP * 0.8)


## O ataque comum de quem tem arco ou cajado: uma flecha ou um tiro de energia no alvo.
func basic_shot() -> void:
	var player: Player = main.player
	var direction: Vector3 = player.forward()
	var target = main.bestiary.target
	if target != null and is_instance_valid(target) and not target.dead:
		direction = target.pos - player.pos
		direction.y = 0.0
		direction = direction.normalized()
	var origin: Vector3 = player.pos + direction * 0.6 + Vector3.UP * 1.2
	var swing: int = main.hero.damage(player.ranged == "cajado")
	var spec := {"amount": randi_range(swing, swing * 2), "range": 11.0}
	if player.ranged == "arco":
		spec.merge({"arrow": true, "color": ARROW, "speed": 22.0})
	else:
		spec.merge({"color": ARCANE, "speed": 15.0})
	shoot(origin, direction, spec)


# ------------------------------------------------------------------ armadilhas e chao

func _place_trap(spot: Vector3, mine := false) -> void:
	var id := "minas" if mine else "armadilha"
	var same: Array = _traps.filter(func(t): return t.get("mine", false) == mine)
	var cap: int = (5 + _extra("minas")) * 3 if mine else 3 + _extra("armadilha")
	if same.size() >= cap:
		_remove_trap(same[0])
	var trap := {"at": spot, "radius": _n(id, "radius"), "left": 30.0 if mine else 60.0, "mine": mine, "rest": 0.0,
			"power": _n(id, "power") * (1.0 + 0.15 * main.hero.level_of("letais")), "stun": 0.3 if mine else _n(id, "stun"),
			"charges": 2 if not mine and main.hero.power("armadilha_rearma") > 0.0 else 1}
	if mine:
		main.fx.ground_prop(spot, "mina")
	else:
		main.fx.trap_mark(spot)
	_traps.append(trap)
	main.fx.dust(spot, 6)


## A armadilha (ou mina) dispara; a ascendida rearma uma vez.
func _spring(trap: Dictionary) -> void:
	if trap.mine:
		main.fx.explosion(trap.at, trap.radius, FIRE)
		main.fx.slam(trap.at, trap.radius)
		main._hit_area(trap.at, trap.radius + 0.6, trap.power, 5.0, trap.stun)
	else:
		main.fx.trap_snap(trap.at, trap.radius + 1.0)
		main._hit_area(trap.at, trap.radius + 1.0, trap.power, 4.0, trap.stun)
	trap.charges -= 1
	trap.rest = 0.8
	if trap.charges <= 0:
		_remove_trap(trap)
	elif not trap.mine:
		main.fx.trap_mark(trap.at)        # ascendida: arma de novo no mesmo lugar


func _remove_trap(trap: Dictionary) -> void:
	main.fx.trap_gone(trap.at)
	_traps.erase(trap)


## Todo quadro: chao que fere e armadilhas que disparam.
func update(delta: float) -> void:
	_update_aura(delta)
	_update_cyclone(delta)
	for zone in _zones:
		zone.left -= delta
		zone.tick -= delta
		if zone.get("follow", false) and main.player.state != Player.State.DEAD:
			zone.at = main.player.pos
			_follow_props(zone)
		if zone.kind == "hawk":
			_fly_hawk(zone, delta)
		if zone.tick > 0.0:
			continue
		zone.tick += {"arrows": 0.4, "snow": 0.4, "vortex": 0.3, "web": 0.4, "hawk": 0.6, "stars": 0.22, "storm": 0.35}.get(zone.kind, 0.5)
		if _tick_new(zone):
			continue
		if zone.kind == "holy" and zone.get("follow", false):
			main.fx.rune_circle(zone.at, zone.radius, HOLY, 0.5)
		if zone.kind == "arrows":
			for k in 4:
				var offset: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).limit_length(1.0) * float(zone.radius)
				var rain := Orb.new()
				rain.arrow = true
				rain.color = ARROW
				rain.from = zone.at + offset + Vector3(0.0, 7.0, 0.0)
				rain.to = zone.at + offset
				rain.duration = 0.25
				var landing: Vector3 = rain.to
				rain.arrived.connect(func(): main.fx.arrow_stuck(landing))
				main.world.stage.add_child(rain)
		if zone.kind == "snow":
			for k in 3:
				var fall: Vector3 = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).limit_length(1.0) * float(zone.radius)
				main.fx.ice_fall(zone.at + fall)
		elif zone.kind == "vortex":
			for monster in main.bestiary.within(zone.at, zone.radius * 1.2):
				var inward: Vector3 = zone.at - monster.pos
				inward.y = 0.0
				if inward.length() > 0.6:
					monster.knock(inward, minf(inward.length() * 3.0, 7.0))
		elif zone.kind == "holy" and main.player.state != Player.State.DEAD and Iso.flat(main.player.pos, zone.at) <= zone.radius:
			main.hero.life = minf(main.hero.life + main.hero.max_life() * zone.heal, main.hero.max_life())
		main._hit_area(zone.at, zone.radius, zone.power, 0.0, zone.get("stun", 0.0), zone.kind != "arrows")
	for zone in _zones:
		# O vortice se fecha num estouro.
		if zone.kind == "vortex" and zone.left <= 0.0:
			main.fx.blast(zone.at, minf(zone.radius * 0.7, 2.0), ARCANE)
			main._hit_area(zone.at, zone.radius * 0.7, zone.power * 3.0, 4.0, 0.0, true)
	for zone in _zones:
		if zone.left <= 0.0:
			_drop_props(zone)
	_zones = _zones.filter(func(zone): return zone.left > 0.0)
	for trap in _traps.duplicate():
		trap.left -= delta
		if trap.left <= 0.0:
			_remove_trap(trap)
			continue
		trap.rest -= delta
		if trap.rest > 0.0:
			continue
		var fired := false
		for monster in main.bestiary.monsters:
			if not monster.dead and Iso.flat(monster.pos, trap.at) < 1.0 + monster.info.radius:
				fired = true
				break
		# O boneco de treino da vila tambem dispara armadilhas.
		if not fired and main.region == "vila" and Iso.flat(main.DUMMY_POS, trap.at) < 1.3:
			fired = true
		if fired:
			_spring(trap)


## Ao trocar de mapa o que estava no chao some.
func clear() -> void:
	stop_aura()
	stop_cyclone()
	_sigils.clear()
	for zone in _zones:
		_drop_props(zone, 0.0)
	_zones.clear()
	for trap in _traps.duplicate():
		_remove_trap(trap)


# ------------------------------------------------------------------ habilidades novas (quarta coluna)

const HAWK_HIGH := 64.0          # px acima do chao em que o falcao circula
const HAWK_DIVE := 0.36          # segundos do mergulho (desce, agarra e sobe)
const CLOUD_HIGH := 4.2          # metros de altura da nuvem da Trovoada


func _prop_key(kind: String) -> String:
	_prop_serial += 1
	return "%s_%d" % [kind, _prop_serial]


## Quantos quadros a animacao tem nos arquivos (0 = desenho unico, sem _0).
func _frames(art: String, most := 4) -> int:
	var count := 0
	while count < 8 and ResourceLoader.exists("res://assets/efeitos/%s_%d.png" % [art, count]):
		count += 1
	return mini(count, most) if count > 0 else 0


## Direcao na tela de `from` para `to`, nos 8 desenhos da balestra: 0 baixo, 1 baixo-direita ... 7 baixo-esquerda.
func _dir8(from: Vector3, to: Vector3) -> int:
	var screen := Iso.to_screen(to) - Iso.to_screen(from)
	if screen.length() < 0.5:
		return 0
	return posmod(roundi((90.0 - rad_to_deg(screen.angle())) / 45.0), 8)


func _cloud_base(zone: Dictionary) -> Vector3:
	return zone.at + Vector3(randf_range(-0.8, 0.8), CLOUD_HIGH - 0.6, randf_range(-0.3, 0.3))


func _follow_props(zone: Dictionary) -> void:
	match zone.kind:
		"banner", "storm":
			main.fx.prop_move(zone.props[0], zone.at)
		"clones":
			for i in zone.props.size():
				main.fx.prop_move(zone.props[i], zone.at + zone.spots[i])


## O falcao circula sobre o heroi batendo as asas; no mergulho desce ate o alvo e volta a subir.
func _fly_hawk(zone: Dictionary, delta: float) -> void:
	var bird: String = zone.props[0]
	var spot: Vector3
	var lift := HAWK_HIGH
	if zone.dive > 0.0:
		zone.dive -= delta
		var t := 1.0 - clampf(zone.dive / HAWK_DIVE, 0.0, 1.0)
		var down := sin(t * PI)            # desce ate o alvo no meio do mergulho e sobe de novo
		spot = zone.dive_from.lerp(zone.dive_to, minf(t * 1.8, 1.0))
		lift = lerpf(HAWK_HIGH, 18.0, down)
		if zone.dive <= 0.0:
			main.fx.prop_art(bird, "falcao", 4, 0, 10.0)
	else:
		zone.angle += delta * 2.2
		spot = zone.at + Vector3(cos(zone.angle) * 1.7, 0.0, sin(zone.angle) * 1.7)
		spot = zone.bird.lerp(spot, minf(delta * 6.0, 1.0))
	main.fx.prop_flip(bird, Iso.to_screen(spot).x < Iso.to_screen(zone.bird).x - 0.05)
	zone.bird = spot
	main.fx.prop_move(bird, spot, lift)


func _drop_props(zone: Dictionary, fade := 0.4) -> void:
	for key: String in zone.get("props", []):
		main.fx.prop_gone(key, fade)

## O inimigo vivo mais perto de `aim`, ate `reach` metros do heroi e `near` do ponto ("" = nenhum).
func _prey_near(aim: Vector3, reach: float, near := 3.0) -> Monster:
	var best: Monster = null
	var best_gap := near
	for monster in main.bestiary.monsters:
		if monster.dead or Iso.flat(monster.pos, main.player.pos) > reach:
			continue
		var gap := Iso.flat(monster.pos, aim)
		if gap < best_gap:
			best_gap = gap
			best = monster
	return best


## O boneco de treino conta como alvo se estiver perto do ponto e ao alcance.
func _dummy_near(aim: Vector3, reach: float, near := 3.0) -> bool:
	return main.region == "vila" and Iso.flat(main.DUMMY_POS, aim) < near and Iso.flat(main.DUMMY_POS, main.player.pos) <= reach


## O inimigo mais perto a frente do heroi, ate `reach` metros.
func _front(reach: float) -> Monster:
	var player: Player = main.player
	var best: Monster = null
	var nearest := reach
	for monster in main.bestiary.monsters:
		if monster.dead:
			continue
		var to: Vector3 = monster.pos - player.pos
		to.y = 0.0
		var length: float = to.length() - monster.info.radius
		if length < nearest and (to.length() < 0.6 or player.forward().dot(to.normalized()) > 0.45):
			nearest = length
			best = monster
	return best


func _front_dummy(reach: float) -> bool:
	var to: Vector3 = main.DUMMY_POS - main.player.pos
	to.y = 0.0
	return main.region == "vila" and to.length() < reach + 0.4 and main.player.forward().dot(to.normalized()) > 0.45


## Quem esta no leque a frente (angulo em graus, de ponta a ponta).
func _cone(reach: float, degrees: float) -> Array:
	var player: Player = main.player
	var limit := cos(deg_to_rad(degrees * 0.5))
	return main.bestiary.within(player.pos, reach).filter(func(monster):
		var to: Vector3 = monster.pos - player.pos
		to.y = 0.0
		return to.length() < 0.8 or player.forward().dot(to.normalized()) >= limit)


func _cone_dummy(reach: float, degrees: float) -> bool:
	var to: Vector3 = main.DUMMY_POS - main.player.pos
	to.y = 0.0
	return main.region == "vila" and to.length() <= reach + 0.3 and main.player.forward().dot(to.normalized()) >= cos(deg_to_rad(degrees * 0.5))


func _release_new(id: String, aim: Vector3, origin: Vector3, forward: Vector3) -> void:
	var player: Player = main.player
	var hero: Hero = main.hero
	match id:
		# --- paladino
		"demolidor":
			var prey := _front(3.0)
			var at: Vector3 = prey.pos if prey else player.pos + forward * 1.6
			main.fx.slam(at, 1.5)
			main.fx.dust(at, 16)
			main.fx.execution(at)
			if prey:
				prey.expose(Skills.EXPOSE[id], _n(id, "time"))
				prey.stun(_n(id, "stun"))
				main._hurt_monster(prey, main._skill_damage(_n(id, "power")))
			elif _front_dummy(3.0):
				main._hurt_dummy(main._skill_damage(_n(id, "power")), 0.5, 0.0)
		"estandarte":
			var follow := hero.power("estandarte_segue") > 0.0
			for old in _zones.filter(func(z): return z.kind == "banner"):
				old.left = 0.0
			var spot: Vector3 = player.pos if follow else main.world.free_spot(player.pos + forward * 0.9)
			var banner := _prop_key("estandarte")
			main.fx.prop(banner, spot, "estandarte", {"frames": _frames("estandarte"), "fps": 7.0, "drop": true, "shadow_w": 26})
			main.fx.column(spot, Color(1.0, 0.55, 0.25), 0.6)
			main.fx.rune_circle(spot, _n(id, "radius"), Color(1.0, 0.5, 0.2), _n(id, "time"))
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"),
					"kind": "banner", "bonus": Skills.banner_bonus(_level(id)), "follow": follow, "props": [banner]})
		"desafio":
			var prey := _prey_near(aim, _n(id, "range"))
			if prey:
				main.fx.chain(origin, prey.pos + Vector3.UP * 1.0)
				var pull: Vector3 = player.pos - prey.pos
				pull.y = 0.0
				prey.knock(pull, minf(pull.length() * 3.2, 16.0))
				prey.stun(_n(id, "stun"))
				main._hurt_monster(prey, main._skill_damage(_n(id, "power")))
				main.fx.spark(prey.pos + Vector3.UP)
			elif _dummy_near(aim, _n(id, "range")):
				main.fx.chain(origin, main.DUMMY_POS + Vector3.UP * 1.1)
				main._hurt_dummy(main._skill_damage(_n(id, "power")), 0.5, 0.0)
			else:
				main.fx.chain(origin, origin + forward * 5.0)
		"lanca":
			for direction in _spread(forward, 1 + _extra(id), 0.2):
				shoot(origin, direction, {"power": _n(id, "power"), "color": HOLY, "holy": true, "speed": 22.0, "magic": true,
						"arrow": true, "style": "lanca_luz",
						"trail": HOLY, "expose": [Skills.EXPOSE[id], _n(id, "time")], "range": 12.0})
		"cruz":
			_holy_cross(_spot(aim, 9.0))
		"sentenca":
			var spot := _spot(aim, 9.0)
			main.fx.rune_circle(spot, _n(id, "radius"), HOLY, 0.8)
			for monster in main.bestiary.within(spot, _n(id, "radius")):
				_seal(monster, 0)
			if Iso.flat(main.DUMMY_POS, spot) <= _n(id, "radius") + 0.3 and main.region == "vila":
				main.fx.rune_circle(main.DUMMY_POS, 0.9, HOLY, 1.1)
				_later(1.1, func():
					main.fx.holy_burst(main.DUMMY_POS, 1.6)
					main._hurt_dummy(main._skill_damage(_n("sentenca", "power"), true), 0.4, 0.0))
		# --- ladino
		"sangria":
			var reach := _n(id, "radius")
			main.fx.whirl(player.pos + forward * reach * 0.45, reach * 0.55)
			main.fx.thrust(player.pos, player.facing, reach)
			var bleed := maxi(roundi(main._skill_damage(_n(id, "power")) * 0.35), 1)
			for monster in _cone(reach, 110.0):
				main._hurt_monster(monster, main._skill_damage(_n(id, "power")))
				monster.bleed(bleed, _n(id, "time"))
				main.fx.spark(monster.pos + Vector3.UP * 0.8)
			if _cone_dummy(reach, 110.0):
				main._hurt_dummy(main._skill_damage(_n(id, "power")), 0.4, 0.0)
				main.burn_dummy(bleed, _n(id, "time"))
		"mil_cortes":
			var cuts := 6 + _extra(id)
			for i in cuts:
				_later(0.09 * i, func():
					main.fx.thrust(player.pos, player.facing, 2.2)
					var power := _n("mil_cortes", "power") * (1.0 + 0.1 * i)
					var prey := _front(2.4)
					if prey:
						main._hurt_monster(prey, main._skill_damage(power))
						main.fx.spark(prey.pos + Vector3.UP * 0.9)
					elif _front_dummy(2.4):
						main._hurt_dummy(main._skill_damage(power), 0.2, 0.0))
		"marca":
			shoot(origin, forward, {"power": _n(id, "power"), "dagger": true, "color": SHADOW, "speed": 20.0, "trail": SHADOW,
					"expose": [Skills.EXPOSE[id], _n(id, "time")], "mark": _n(id, "time"), "range": 12.0})
		"teia":
			var spot := _spot(aim, 9.0)
			var net := _prop_key("rede")
			var wide: float = _n(id, "radius") * 2.0 * Iso.PPM / 98.0
			main.fx.prop(net, spot, "rede", {"flat": true, "scale": Vector2(wide, wide)})
			main.fx.dust(spot, 12)
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "web",
					"props": [net]})
		"clones":
			var count := 3 + _extra(id)
			var spots: Array = []
			for i in count:
				spots.append(Vector3(1.6, 0, 0).rotated(Vector3.UP, TAU * i / count + 0.4))
			var shades: Array = []
			for spot: Vector3 in spots:
				main.fx.shadow_step(player.pos + spot)
				var shade := _prop_key("clone")
				main.fx.prop(shade, player.pos + spot, "clone", {"frames": _frames("clone", 4), "fps": 6.0, "alpha": 0.85, "shadow_w": 22})
				main.fx.prop_flip(shade, spot.x < 0.0)
				shades.append(shade)
			_zones.append({"at": player.pos, "radius": 7.0, "left": _n(id, "time"), "tick": 0.2, "power": _n(id, "power"), "kind": "clones",
					"spots": spots, "follow": true, "props": shades})
		# --- arqueiro
		"rajada":
			for i in 5 + _extra(id):
				_later(0.085 * i, func():
					var from: Vector3 = main.player.pos + main.player.forward() * 0.6 + Vector3.UP * 1.2
					var to: Vector3 = aim - main.player.pos
					to.y = 0.0
					var direction: Vector3 = to.normalized() if to.length() > 0.2 else main.player.forward()
					shoot(from, direction.rotated(Vector3.UP, randf_range(-0.03, 0.03)), {"power": _n("rajada", "power"), "arrow": true, "color": ARROW, "speed": 24.0}))
		"fatal":
			_fan(id, origin, forward, {"power": _n(id, "power"), "arrow": true, "color": Color(1.0, 0.92, 0.7), "speed": 30.0,
					"trail": Color(1.0, 0.8, 0.3), "style": "flecha_forte", "fatal": true, "push": 3.0, "range": 13.0})
		"trovejante":
			_thunder_arrow(origin, forward)
		"falcao":
			for i in 1 + _extra(id):
				var bird := _prop_key("falcao")
				main.fx.prop(bird, player.pos, "falcao", {"frames": 4, "fps": 10.0, "lift": HAWK_HIGH, "shadow_w": 18})
				_zones.append({"at": player.pos, "radius": 10.0, "left": _n(id, "time"), "tick": 0.3 + 0.15 * i, "power": _n(id, "power"), "kind": "hawk",
						"prey": _prey_near(aim, 12.0, 4.0), "follow": true, "props": [bird], "angle": TAU * i / (1 + _extra(id)),
						"bird": player.pos, "dive": 0.0, "dive_from": player.pos, "dive_to": player.pos})
			main.fx.dust(player.pos, 8)
		"balestra":
			var spot: Vector3 = main.world.free_spot(player.pos + forward * 1.3)
			var turrets: Array = _zones.filter(func(z): return z.kind == "turret")
			if turrets.size() >= 1 + _extra(id):
				turrets[0].left = 0.0
			# Comeca virada para o mouse e depois gira para cada alvo.
			var crossbow := _prop_key("balestra")
			main.fx.prop(crossbow, spot, "balestra_%d" % _dir8(spot, aim), {"drop": true, "shadow_w": 36})
			main.fx.dust(spot, 10)
			_zones.append({"at": spot, "radius": 9.0, "left": _n(id, "time"), "tick": 0.3, "power": _n(id, "power"), "kind": "turret",
					"props": [crossbow]})
		# --- mago
		"sifao":
			_siphon(aim)
		"estrelas":
			_zones.append({"at": player.pos, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"),
					"kind": "stars", "follow": true})
		"implosao":
			var prey := _prey_near(aim, 10.0)
			var on_dummy := prey == null and _dummy_near(aim, 10.0)
			var at: Vector3 = prey.pos if prey else (main.DUMMY_POS if on_dummy else _spot(aim, 10.0))
			main.fx.rune_circle(at, 1.3, ARCANE, 0.6)
			main.fx.black_hole(at, 1.4, 0.6)
			_later(0.6, func():
				main.fx.blast(at, 1.6, ARCANE)
				if prey and is_instance_valid(prey) and not prey.dead:
					var heavy := 1.0 + prey.life / maxf(prey.info.life, 1.0)
					main._hurt_monster(prey, main._skill_damage(_n("implosao", "power") * heavy, true))
				elif on_dummy:
					main._hurt_dummy(main._skill_damage(_n("implosao", "power") * 2.0, true), 0.5, 0.0))
		"lanca_gelo":
			for direction in _spread(forward, 1 + _extra(id), 0.2):
				shoot(origin, direction, {"power": _n(id, "power"), "color": ICE, "speed": 20.0, "trail": ICE, "magic": true,
						"arrow": true, "style": "lanca_gelo",
						"shatter": true, "stun": _n(id, "stun"), "range": 12.0})
		"sopro":
			var reach := _n(id, "radius")
			for pulse in 6:
				_later(0.2 * pulse, func():
					main.fx.flame_arc(main.player.pos, main.player.facing, reach)
					for monster in _cone(reach, 75.0):
						main._hurt_monster(monster, main._skill_damage(_n("sopro", "power"), true))
						_burn(monster, 2.0)
					if _cone_dummy(reach, 75.0):
						main._hurt_dummy(main._skill_damage(_n("sopro", "power"), true), 0.2, 0.0)
						_burn_dummy(main.DUMMY_POS, 0.0, 2.0))
		"trovoada":
			var spot := _spot(aim, 10.0)
			main.fx.blast(spot, _n(id, "radius"), Color(0.3, 0.32, 0.45))
			var cloud := _prop_key("nuvem")
			var wide: float = clampf(_n(id, "radius") * 2.0 * Iso.PPM / 102.0, 0.8, 1.6)
			main.fx.prop(cloud, spot, "nuvem", {"frames": _frames("nuvem"), "fps": 6.0, "lift": CLOUD_HIGH * Iso.PPY, "scale": Vector2(wide, wide),
					"shadow_w": int(_n(id, "radius") * 2.0 * Iso.PPM)})
			_zones.append({"at": spot, "radius": _n(id, "radius"), "left": _n(id, "time"), "tick": 0.0, "power": _n(id, "power"), "kind": "storm",
					"follow": hero.power("trovoada_segue") > 0.0, "props": [cloud]})


## Golpe pelas Costas: aparece atras do alvo e crava a adaga (sempre critico). false = nao havia alvo.
func _backstab(aim: Vector3) -> bool:
	var player: Player = main.player
	var reach := _n("costas", "range")
	var prey := _prey_near(aim, reach, 3.5)
	var on_dummy := prey == null and _dummy_near(aim, reach, 3.5)
	if prey == null and not on_dummy:
		main.hotbar.notify("Golpe pelas Costas: nenhum inimigo perto do mouse")
		return false
	var target: Vector3 = prey.pos if prey else main.DUMMY_POS
	var behind: Vector3 = target - player.pos
	behind.y = 0.0
	behind = behind.normalized() if behind.length() > 0.1 else player.forward()
	main.fx.shadow_step(player.pos)
	player.blink(player.fenced(main.world.free_spot(target + behind * 1.0)))
	player.face_toward(target)
	main.fx.shadow_step(player.pos)
	main.fx.execution(target)
	main.hero.vanish_left = 0.25
	var amount := roundi(main._skill_damage(_n("costas", "power")) * main.hero.crit_multiplier())
	if prey:
		main._damage_text("CRÍTICO!", prey.pos + Vector3.UP * (prey.info.height + 0.5), Color(1.0, 0.85, 0.3))
		main._hurt_monster(prey, amount)
		if main.hero.power("costas_veneno") > 0.0:
			prey.poison(main._venom_tick(), 5.0)
	else:
		main._hurt_dummy(amount, 0.5, 0.0)
	return true


## Cruz Ardente: quatro bracos de luz a partir do centro (em cruz na tela).
func _holy_cross(center: Vector3) -> void:
	var struck: Array = []
	var hit := {"dummy": false}
	var power := _n("cruz", "power")
	var stun := _n("cruz", "stun")
	main.fx.column(center, HOLY, 0.9)
	main.fx.holy_burst(center, 1.4)
	for arm in [Vector3(1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1)]:
		var direction: Vector3 = arm.normalized()
		for i in int(_n("cruz", "range") / 0.9) + 1:
			var point: Vector3 = center + direction * 0.9 * i
			_later(0.05 * i, func():
				main.fx.holy_burst(point, 0.8)
				for monster in main.bestiary.within(point, 1.0):
					if monster in struck:
						continue
					struck.append(monster)
					monster.stun(stun)
					main._hurt_monster(monster, main._skill_damage(power, true))
				if not hit.dummy and main.region == "vila" and Iso.flat(main.DUMMY_POS, point) <= 1.2:
					hit.dummy = true
					main._hurt_dummy(main._skill_damage(power, true), 0.4, 0.0))


## Sentenca: o selo explode um instante depois; ascendida, quem morre passa o selo aos vizinhos.
func _seal(monster: Monster, generation: int) -> void:
	if _sigils.has(monster) or monster.dead:
		return
	_sigils[monster] = generation
	main.fx.rune_circle(monster.pos, 0.9, HOLY, 1.1)
	_when(1.1, func():
		_sigils.erase(monster)
		if not is_instance_valid(monster) or monster.dead:
			return
		var at: Vector3 = monster.pos
		main.fx.holy_burst(at, 1.6)
		main._hit_area(at, 1.6, _n("sentenca", "power"), 1.5, 0.0, true)
		if monster.dead and generation < 3 and main.hero.power("sentenca_espalha") > 0.0:
			for near in main.bestiary.within(at, 3.2):
				_seal(near, generation + 1))


## Flecha Trovejante: atravessa, solta raios no caminho e estoura no fim.
func _thunder_arrow(origin: Vector3, forward: Vector3) -> void:
	var reach := 12.0
	var length := _clear_length(origin, forward, reach)
	var power := _n("trovejante", "power")
	shoot(origin, forward, {"power": power, "arrow": true, "color": SPARK, "speed": 24.0, "pierce": true,
			"trail": Color(0.6, 0.8, 1.0), "range": reach})
	var seconds: float = length / (24.0 * main.hero.attack_speed())
	var along := 1.5
	while along < length:
		var at: Vector3 = origin + forward * along
		_when(seconds * along / maxf(length, 0.1), func(): _zap_near(at, _n("trovejante", "radius"), power * 0.6, 2, false))
		along += 1.5
	var end: Vector3 = origin + forward * length
	_when(seconds, func():
		var ground := Vector3(end.x, 0.0, end.z)
		main.fx.blast(ground, _n("trovejante", "radius"), SPARK)
		main.fx.lightning(ground + Vector3.UP * 6.0, ground)
		main._hit_area(ground, _n("trovejante", "radius"), power * 1.5, 3.0, 0.3))


## Raios em ate `count` inimigos perto de um ponto.
func _zap_near(at: Vector3, radius: float, power: float, count: int, magic := true) -> void:
	var ground := Vector3(at.x, 0.0, at.z)
	var near: Array = main.bestiary.within(ground, radius)
	near.sort_custom(func(a, b): return Iso.flat(a.pos, ground) < Iso.flat(b.pos, ground))
	for monster in near.slice(0, count):
		main.fx.lightning(at, monster.pos + Vector3.UP * 0.9)
		main._hurt_monster(monster, main._skill_damage(power, magic))
	if main.region == "vila" and Iso.flat(main.DUMMY_POS, ground) <= radius:
		main.fx.lightning(at, main.DUMMY_POS + Vector3.UP * 1.1)
		main._hurt_dummy(main._skill_damage(power, magic), 0.2, 0.0)


## Sifao Arcano: cinco pulsos no alvo, cada um devolve mana.
func _siphon(aim: Vector3) -> void:
	var prey := _prey_near(aim, 10.0)
	var on_dummy := prey == null and _dummy_near(aim, 10.0)
	var extra: Array = []
	if prey:
		var others: Array = main.bestiary.within(prey.pos, 4.0).filter(func(m): return m != prey)
		others.sort_custom(func(a, b): return Iso.flat(a.pos, prey.pos) < Iso.flat(b.pos, prey.pos))
		extra = others.slice(0, _extra("sifao"))
	for pulse in 5:
		_later(0.3 * pulse, func():
			var hand: Vector3 = main.player.pos + Vector3.UP * 1.3
			var power := _n("sifao", "power")
			var landed := false
			for victim in [prey] + extra:
				if victim != null and is_instance_valid(victim) and not victim.dead and Iso.flat(victim.pos, main.player.pos) < 12.0:
					main.fx.lightning(hand, victim.pos + Vector3.UP * 0.9, ARCANE)
					main._hurt_monster(victim, main._skill_damage(power, true))
					landed = true
			if on_dummy:
				main.fx.lightning(hand, main.DUMMY_POS + Vector3.UP * 1.1, ARCANE)
				main._hurt_dummy(main._skill_damage(power, true), 0.2, 0.0)
				landed = true
			if landed:
				main.hero.mana = minf(main.hero.mana + main.hero.max_mana() * 0.02, main.hero.max_mana()))


## Chao das habilidades novas. true = a zona ja foi tratada (nao fere em area por conta propria).
func _tick_new(zone: Dictionary) -> bool:
	var hero: Hero = main.hero
	match zone.kind:
		"banner":
			if main.player.state != Player.State.DEAD and Iso.flat(main.player.pos, zone.at) <= zone.radius:
				hero.rally_left = 0.7
				hero.rally_power = zone.bonus
			if zone.follow:
				main.fx.rune_circle(zone.at, zone.radius, Color(1.0, 0.5, 0.2), 0.5)
			main._hit_area(zone.at, zone.radius, zone.power, 0.0, 0.0)
			return true
		"web":
			var bleed := maxi(roundi(main._skill_damage(zone.power) * 0.5), 1)
			for monster in main.bestiary.within(zone.at, zone.radius):
				monster.bleed(bleed, 1.5)
			main._hit_area(zone.at, zone.radius, zone.power, 0.0, 0.45)
			return true
		"clones":
			var taken: Array = []
			for offset: Vector3 in zone.spots:
				var from: Vector3 = zone.at + offset
				var prey: Monster = null
				var best := 7.0
				# Cada sombra escolhe um alvo diferente, para espalhar as adagas pelo grupo.
				for monster in main.bestiary.monsters:
					if not monster.dead and monster not in taken and Iso.flat(monster.pos, from) < best:
						best = Iso.flat(monster.pos, from)
						prey = monster
				if prey:
					taken.append(prey)
				var target: Vector3 = prey.pos if prey else (main.DUMMY_POS if main.region == "vila" and Iso.flat(main.DUMMY_POS, from) < 7.0 else Vector3.INF)
				if target == Vector3.INF:
					continue
				var to: Vector3 = target - from
				to.y = 0.0
				var shade: String = zone.props[zone.spots.find(offset)]
				main.fx.prop_flip(shade, Iso.to_screen(target).x < Iso.to_screen(from).x)
				if _frames("clone") >= 8:
					main.fx.prop_art(shade, "clone", 4, 4, 12.0)
					_later(0.33, func(): main.fx.prop_art(shade, "clone", 4, 0, 6.0))
				shoot(from + Vector3.UP * 1.1, to.normalized(), {"power": zone.power, "dagger": true, "color": SHADOW, "speed": 18.0, "range": 8.0, "pierce": true})
			return true
		"turret":
			var near: Array = main.bestiary.within(zone.at, zone.radius)
			near.sort_custom(func(a, b): return Iso.flat(a.pos, zone.at) < Iso.flat(b.pos, zone.at))
			var targets: Array = near.slice(0, 2).map(func(m): return m.pos)
			if targets.is_empty() and main.region == "vila" and Iso.flat(main.DUMMY_POS, zone.at) < zone.radius:
				targets = [main.DUMMY_POS]
			if not targets.is_empty():
				main.fx.prop_art(zone.props[0], "balestra_%d" % _dir8(zone.at, targets[0]))
				main.fx.prop_kick(zone.props[0])
			for target: Vector3 in targets:
				var to: Vector3 = target - zone.at
				to.y = 0.0
				shoot(zone.at + Vector3.UP * 0.9 + to.normalized() * 0.5, to.normalized(), {"power": zone.power, "arrow": true, "color": ARROW, "speed": 24.0, "pierce": true, "range": zone.radius + 2.0})
			return true
		"hawk":
			var prey: Monster = zone.prey
			if prey == null or not is_instance_valid(prey) or prey.dead or Iso.flat(prey.pos, zone.at) > 12.0:
				prey = null
				var best: float = zone.radius
				for monster in main.bestiary.monsters:
					if not monster.dead and Iso.flat(monster.pos, zone.at) < best:
						best = Iso.flat(monster.pos, zone.at)
						prey = monster
				zone.prey = prey
			var target: Vector3 = prey.pos if prey else (main.DUMMY_POS if main.region == "vila" and Iso.flat(main.DUMMY_POS, zone.at) < zone.radius else Vector3.INF)
			if target == Vector3.INF:
				return true
			# O falcao mergulha de onde esta ate o alvo; o golpe entra quando ele chega.
			var amount: int = main._skill_damage(zone.power)
			zone.dive = HAWK_DIVE
			zone.dive_from = zone.bird
			zone.dive_to = target
			main.fx.prop_art(zone.props[0], "falcao", 4, 4, 4.0 / HAWK_DIVE)
			_later(HAWK_DIVE * 0.55, func():
				main.fx.spark(target + Vector3.UP * 0.9)
				if prey and is_instance_valid(prey) and not prey.dead:
					main._hurt_monster(prey, amount)
				elif prey == null:
					main._hurt_dummy(amount, 0.2, 0.0))
			return true
		"stars":
			var fall: Vector3 = main.world.free_spot(zone.at + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).limit_length(1.0) * float(zone.radius))
			# Duas em cada tres estrelas procuram um inimigo dentro da chuva.
			var under: Array = main.bestiary.within(zone.at, zone.radius)
			if not under.is_empty() and randf() < 0.67:
				fall = under.pick_random().pos
			var star := Orb.new()
			star.color = ARCANE
			star.sparkle = true
			star.from = fall + Vector3(1.5, 7.0, -1.0)
			star.to = fall
			star.duration = 0.3
			var power: float = zone.power
			star.arrived.connect(func():
				main.fx.blast(fall, 1.5, ARCANE)
				main._hit_area(fall, 1.5, power, 1.0, 0.0, true))
			main.world.stage.add_child(star)
			return true
		"storm":
			var near: Array = main.bestiary.within(zone.at, zone.radius)
			if near.is_empty():
				var dry: Vector3 = zone.at + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).limit_length(1.0) * float(zone.radius)
				if main.region == "vila" and Iso.flat(main.DUMMY_POS, zone.at) <= zone.radius:
					dry = main.DUMMY_POS
					main._hurt_dummy(main._skill_damage(zone.power, true), 0.2, 0.0)
				main.fx.lightning(_cloud_base(zone), dry + Vector3.UP * 0.2)
				return true
			for monster in [near.pick_random(), near.pick_random()]:
				main.fx.lightning(_cloud_base(zone), monster.pos + Vector3.UP * 0.9)
				main._hurt_monster(monster, main._skill_damage(zone.power, true))
				monster.stun(0.15)
			return true
	return false


## Um monstro caiu: a Marca da Morte explode (e, ascendida, salta para o vizinho).
func on_death(monster: Monster) -> void:
	if monster.marked_left <= 0.0:
		return
	var at: Vector3 = monster.pos
	main.fx.blast(at, 2.5, SHADOW)
	main.fx.smoke_puff(at)
	main._hit_area(at, 2.5, monster.mark_power, 3.0, 0.0)
	if main.hero.power("marca_salta") > 0.0:
		var next: Monster = null
		var best := 6.0
		for other in main.bestiary.monsters:
			if not other.dead and other != monster and Iso.flat(other.pos, at) < best:
				best = Iso.flat(other.pos, at)
				next = other
		if next:
			main.fx.lightning(at + Vector3.UP, next.pos + Vector3.UP, SHADOW)
			next.marked_left = monster.marked_left
			next.mark_power = monster.mark_power
			next.expose(monster.exposed, monster.exposed_left)


# ------------------------------------------------------------------ Ciclone ascendido (liga e desliga)

func toggle_cyclone() -> void:
	if main.hero.cyclone_on:
		stop_cyclone("Ciclone de Flechas desligado")
	elif main._weapon_kind() != "arco":
		main.hotbar.notify("Ciclone de Flechas: só com arco equipado")
	elif main.hero.mana < main.hero.cost_to_start("ciclone") * 0.4:
		main.hotbar.notify("Mana insuficiente")
	else:
		main.hero.cyclone_on = true
		_cyclone_in = 0.0
		main.hotbar.notify("Ciclone de Flechas ligado")


func stop_cyclone(why := "") -> void:
	if not main.hero.cyclone_on:
		return
	main.hero.cyclone_on = false
	if why != "":
		main.hotbar.notify(why)


func _update_cyclone(delta: float) -> void:
	var hero: Hero = main.hero
	if not hero.cyclone_on:
		return
	if main.player.state == Player.State.DEAD or hero.level_of("ciclone") == 0 or main._weapon_kind() != "arco" or hero.power("ciclone_ativo") <= 0.0:
		stop_cyclone()
		return
	_cyclone_in -= delta
	if _cyclone_in > 0.0:
		return
	var pace := 1.0 - minf(hero.power("ciclone_recarga"), 70.0) / 100.0
	var cost: float = hero.cost_to_start("ciclone") * 0.4 * pace
	if hero.mana < cost:
		stop_cyclone("Sem mana: Ciclone de Flechas desligado")
		return
	hero.mana -= cost
	_cyclone_in = 0.75 * pace / hero.attack_speed()
	var center: Vector3 = main.player.pos
	var count := 12 + _extra("ciclone")
	var turn := randf() * TAU
	main.fx.cyclone(center, _n("ciclone", "radius") * 0.4)
	for i in count:
		var direction := Vector3(0, 0, 1).rotated(Vector3.UP, turn + TAU * i / count)
		shoot(center + direction * 0.4 + Vector3.UP * 1.1, direction,
				{"power": _n("ciclone", "power"), "arrow": true, "color": ARROW, "speed": 19.0, "pierce": true, "range": _n("ciclone", "radius"),
				"trail": Color(1.0, 0.8, 0.4)})
