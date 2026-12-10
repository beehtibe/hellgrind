class_name Bots
extends Node
## Jogadores de mentira que moram no servidor (filho do Net, so quando ele e o servidor).
## Para os jogadores eles sao bonecos como os outros: o servidor manda o mesmo aviso de chegada
## (_c_peer_here), de posicao (_c_peer_state) e de saida (_c_peer_gone) que manda de uma pessoa.
##
## - Tres moram na vila: passeiam, param no mercador, na forja, batem no boneco de treino e, de
##   tempos em tempos, saem para um mapa (ficam fora uns minutos e voltam as vezes com um nivel a mais).
## - Quando o Chefe Mundial abre, os da vila e mais uns de fora (dez ao todo) entram no portal.
##   La dentro correm ate o chefe e batem nele de verdade: o golpe vai para quem simula a luta
##   (o "act" de sempre). A posicao e a vida do chefe saem dos avisos "mobs" que esse jogador ja manda.

const BASE_ID := -1000000            # numeros dos bots (as lojinhas usam -1, -2...)
const SEND_EVERY := 1.0 / 15.0       # avisos de posicao por segundo: 15, como os jogadores
const WALK := 1.9                    # metros por segundo na vila (o mesmo do Player)
const RUN := 4.6                     # no Chefe Mundial
const STRIDE := {"walk": 1.55, "run": 2.7}
const GRID := 0.4                    # a grade do caminho na vila, em metros
const BODY := 0.45                   # folga dos obstaculos
## Onde param na vila: na frente de cada lugar do mapa salvo (o editor F4 move os lugares).
const STOPS := {
	"poco": ["@WELL", Vector3(0.0, 0, 1.6)], "forja": ["@FORGE", Vector3(0.0, 0, 1.1)], "mercador": ["@MERCHANT", Vector3(0.0, 0, 1.0)],
	"sacerdotisa": ["@PRIESTESS", Vector3(0.0, 0, 1.0)], "mestre": ["@MASTER", Vector3(0.0, 0, 1.0)], "bau": ["@CHEST", Vector3(0.0, 0, 0.9)],
	"monumento": ["@MONUMENT", Vector3(0.0, 0, 1.3)], "boneco": ["@DUMMY", Vector3(-0.9, 0, 0.7)], "waypoint": ["@WAYPOINT", Vector3.ZERO],
}
const VILLAGERS := [["Rafinha", "paladino", 24], ["Lunna", "mago", 31], ["Tetê", "arqueiro", 19]]
const VISITORS := [["Brunão", "paladino", 52], ["Kaio_BR", "ladino", 47], ["Mii", "mago", 58], ["Nando", "arqueiro", 44],
		["Pietra", "ladino", 61], ["Grimm", "paladino", 39], ["Juju", "arqueiro", 55]]
const EVENT_SIZE := 10               # quantos bots vao ao Chefe Mundial
const MAP_TIME := Vector2(240, 540)  # segundos fora, num mapa
const TOWN_TIME := Vector2(90, 240)  # segundos na vila antes de sair de novo
const LEVEL_CAP := 70
## O Chefe Mundial: onde a estrada comeca e o centro da arena (dungeon.gd: o mapa fica em ORIGIN).
const ROAD := Vector3(Dungeon.ORIGIN.x + Dungeon.WORLD_START.x + 0.6, 0, Dungeon.ORIGIN.y + Dungeon.WORLD_START.y)
const ARENA := Vector3(Dungeon.ORIGIN.x + Dungeon.WORLD_START.x + Dungeon.WORLD_ROAD + Dungeon.WORLD_ARENA, 0,
		Dungeon.ORIGIN.y + Dungeon.WORLD_START.y)
const BOSS_SLOT := 0
const HIT_SHARE := 0.00018           # cada golpe de um bot tira isto da vida inteira do chefe (dez bots, sozinhos, levam ~10 min)
const HURT := Vector2(0.12, 0.22)    # parte da vida que um golpe do chefe tira de um bot
const REVIVE := 8.0

var _bots: Array = []                # {id, name, class, level, look, key, area, pos, path, anim, facing, frame, ...}
var _next := 0
var _send_in := 0.0
var _boss_id := -1
var _boss_pos := Vector3.INF
var _boss_life := 0.0
var _boss_max := 0.0
var _boss_seen := -99.0
var _clock := 0.0
var _spots := {}                     # "@FORGE" -> onde esta no mapa salvo
var _walls: Array = []               # obstaculos da vila: Rect2
var _posts: Array = []               # e circulos: [centro, raio]
var _grid := AStarGrid2D.new()


func _ready() -> void:
	_read_village()
	for spec: Array in VILLAGERS:
		var bot := _make(spec, true)
		_place(bot, "vila", "vila", _stop(STOPS.keys().pick_random()))
		bot.wait = randf_range(2.0, 10.0)
		bot.town_left = randf_range(TOWN_TIME.x, TOWN_TIME.y)


func has(id: int) -> bool:
	return _bots.any(func(bot): return bot.id == id)


func names() -> Array:
	return _bots.map(func(bot): return bot.name)


## A lista de quem esta online (_flush_roster).
func roster(list: Dictionary) -> void:
	for bot: Dictionary in _bots:
		list[bot.id] = {"name": bot.name, "class": bot["class"], "level": bot.level, "area": bot.area, "party": 0}


## Quantos bots estao no lugar `key` (o placar do Chefe Mundial conta eles como herois na arena).
func count(key: String) -> int:
	return _bots.filter(func(bot): return bot.key == key).size()


## Um jogador acabou de chegar em `key`: mostra os bots que estao la.
func greet(peer: int, key: String) -> void:
	for bot: Dictionary in _bots:
		if bot.key == key:
			Net._c_peer_here.rpc_id(peer, bot.id, _card(bot))


## Um monstro do dono do lugar acertou o bot.
func struck(id: int) -> void:
	for bot: Dictionary in _bots:
		if bot.id == id and not bot.dead:
			bot.life -= randf_range(HURT.x, HURT.y)
			if bot.life <= 0.0:
				bot.life = 0.0
				bot.dead = true
				bot.dead_for = 0.0
				bot.path = []


## Os avisos "mobs" de quem simula o Chefe Mundial: [numero, x, z, direcao, vida, golpeando, efeitos] por bicho.
func read_mobs(packet: PackedFloat32Array) -> void:
	for start in range(0, packet.size() - Monster.SNAPSHOT + 1, Monster.SNAPSHOT):
		if int(packet[start]) != BOSS_SLOT:
			continue
		_boss_pos = Vector3(packet[start + 1], 0, packet[start + 2])
		_boss_life = packet[start + 4]
		_boss_max = maxf(_boss_max, _boss_life)
		_boss_seen = _clock


# ------------------------------------------------------------------ o tempo passando

func _process(delta: float) -> void:
	_clock += delta
	var boss_open: bool = Net._boss.get("state", "") == "aberto"
	if Net._boss.get("id", -1) != _boss_id:
		_boss_id = Net._boss.get("id", -1)
		_boss_max = 0.0
		_boss_pos = Vector3.INF
		if boss_open:
			_call_to_event()
	for bot: Dictionary in _bots.duplicate():
		match bot.key:
			"vila":
				_in_village(bot, delta)
			"mundo":
				_in_arena(bot, delta, boss_open)
			_:
				_away(bot, delta, boss_open)
		bot.life = minf(bot.life + delta * 0.04, 1.0) if not bot.dead else bot.life
	_send_in -= delta
	if _send_in <= 0.0:
		_send_in = SEND_EVERY
		for bot: Dictionary in _bots:
			if bot.key != "":
				var state := _state(bot)
				for peer: int in _watchers(bot.key):
					Net._c_peer_state.rpc_id(peer, bot.id, state)


## Abriu o Chefe Mundial: os da vila vao, e chegam visitantes ate dar EVENT_SIZE.
func _call_to_event() -> void:
	var visitors := VISITORS.duplicate()
	visitors.shuffle()
	while _bots.size() < EVENT_SIZE and not visitors.is_empty():
		var bot := _make(visitors.pop_back(), false)
		bot.event_in = randf_range(15.0, 120.0)
		_bots.append(bot)
	for bot: Dictionary in _bots:
		bot.event_in = minf(bot.get("event_in", 99999.0), randf_range(10.0, 90.0))
	Net._send_roster()


# ------------------------------------------------------------------ vila

func _in_village(bot: Dictionary, delta: float) -> void:
	var boss_open: bool = Net._boss.get("state", "") == "aberto"
	if boss_open and bot.goal != "evento":
		bot.event_in -= delta
		if bot.event_in <= 0.0:
			# Vai ate o portal do lado do monumento e entra.
			bot.goal = "evento"
			_walk_to(bot, _spots["@MONUMENT"] + WorldBoss.BESIDE_MONUMENT + Vector3(randf_range(-0.4, 0.4), 0, randf_range(0.3, 0.8)))
	if _step(bot, delta, WALK, "walk"):
		return
	match bot.goal:
		"evento":
			_place(bot, "mundo", Net.BOSS_AREA, ROAD + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.5, 1.5)))
			return
		"mapa":
			_leave_to_map(bot)
			return
		"boneco":
			# Treina no boneco: golpes com pausas.
			bot.train -= delta
			_swing(bot, delta, _spots["@DUMMY"], false)
			if bot.train > 0.0:
				return
			bot.goal = ""
	bot.town_left -= delta
	bot.wait -= delta
	if bot.wait > 0.0:
		if bot.face != Vector3.INF:
			bot.facing = atan2(bot.face.x - bot.pos.x, bot.face.z - bot.pos.z)
			bot.face = Vector3.INF
		_idle(bot, delta)
		return
	if bot.town_left <= 0.0 and not boss_open:
		bot.goal = "mapa"
		_walk_to(bot, _stop("waypoint"))
		return
	var stop: String = STOPS.keys().pick_random()
	bot.goal = "boneco" if stop == "boneco" else ""
	bot.face = _spots[STOPS[stop][0]] if stop != "waypoint" else Vector3.INF     # chegando, vira para o lugar
	bot.train = randf_range(6.0, 14.0)
	bot.wait = randf_range(3.0, 12.0)
	_walk_to(bot, _stop(stop) + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.2, 0.3)))


## O caminho pela grade da vila (desvia de casas, barracas e enfeites), sem os degraus da grade.
func _walk_to(bot: Dictionary, to: Vector3) -> void:
	var from := _cell(bot.pos)
	var goal := _cell(to)
	var cells := _grid.get_id_path(from, goal, true)
	var points: Array = []
	for cell: Vector2i in cells:
		points.append(_point(cell))
	if not points.is_empty():
		points[-1] = to if _open(to) else points[-1]
	# Tira os pontos do meio que dao para pular em linha reta.
	var path: Array = []
	var here: Vector3 = bot.pos
	var k := 0
	while k < points.size():
		var far := k
		while far + 1 < points.size() and _clear(here, points[far + 1]):
			far += 1
		path.append(points[far])
		here = points[far]
		k = far + 1
	bot.path = path


func _leave_to_map(bot: Dictionary) -> void:
	var maps: Array = Campaign.ORDER.filter(func(id): return Campaign.level_of(id) <= bot.level + 2)
	if maps.is_empty():
		maps = [Campaign.ORDER[0]]
	var area: String = maps[-1] if maps.size() == 1 or randf() < 0.6 else maps[-2]
	_place(bot, "", area, Vector3.ZERO)
	bot.goal = ""
	bot.away = randf_range(MAP_TIME.x, MAP_TIME.y)


# ------------------------------------------------------------------ fora (num mapa)

func _away(bot: Dictionary, delta: float, boss_open: bool) -> void:
	if boss_open and bot.event_in < 99999.0:
		bot.event_in -= delta
		if bot.event_in <= 0.0:
			_place(bot, "mundo", Net.BOSS_AREA, ROAD + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.5, 1.5)))
		return
	if not bot.home:
		return
	bot.away -= delta
	if bot.away > 0.0:
		return
	if randf() < 0.6:
		bot.level = mini(bot.level + 1, LEVEL_CAP)
	_back_home(bot)


func _back_home(bot: Dictionary) -> void:
	_place(bot, "vila", "vila", _stop("waypoint") + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.3, 0.3)))
	bot.wait = randf_range(1.0, 4.0)
	bot.town_left = randf_range(TOWN_TIME.x, TOWN_TIME.y)


# ------------------------------------------------------------------ Chefe Mundial

func _in_arena(bot: Dictionary, delta: float, boss_open: bool) -> void:
	if not boss_open:
		# Acabou: os visitantes vao embora, os da vila voltam.
		bot.done_in -= delta
		if bot.done_in > 0.0:
			if bot.dead:
				_lie(bot, delta)
			else:
				_idle(bot, delta)
			return
		if bot.home:
			_back_home(bot)
		else:
			_place(bot, "", "", Vector3.ZERO)
			_bots.erase(bot)
			Net._send_roster()
		return
	bot.done_in = randf_range(6.0, 20.0)
	if bot.dead:
		_lie(bot, delta)
		bot.dead_for += delta
		if bot.dead_for >= REVIVE:
			# Volta do comeco da estrada, como quem reviveu.
			bot.dead = false
			bot.life = 1.0
			bot.pos = ROAD + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.5, 1.5))
		return
	var known := _clock - _boss_seen < 3.0 and _boss_life > 0.0
	var boss := _boss_pos if known else ARENA
	var reach: float = bot.reach
	var away := Vector3(bot.pos.x - boss.x, 0.0, bot.pos.z - boss.z)
	if away.length() < 0.1:
		away = Vector3(1, 0, 0)
	if bot.path.is_empty() and absf(away.length() - reach) > 1.2:
		# Para no seu lugar em volta do chefe, um pouco de lado de onde vinha.
		var angle := atan2(away.z, away.x) + randf_range(-0.5, 0.5)
		bot.path = [boss + Vector3(cos(angle), 0, sin(angle)) * reach]
	if _step(bot, delta, RUN, "run"):
		return
	if not known:
		_idle(bot, delta)
		return
	if _swing(bot, delta, boss, true) and randf() < 0.12:
		# De vez em quando troca de lugar na roda, para nao ficar parado como estatua.
		var side := atan2(away.z, away.x) + randf_range(-0.9, 0.9)
		bot.path = [boss + Vector3(cos(side), 0, sin(side)) * reach]


## Um golpe a cada tanto, virado para `target`. No chefe o golpe vale de verdade. True quando um golpe acabou.
func _swing(bot: Dictionary, delta: float, target: Vector3, real: bool) -> bool:
	var to: Vector3 = target - bot.pos
	bot.facing = atan2(to.x, to.z)
	bot.swing += delta
	var anim := "cast" if bot["class"] == "mago" else ("attack2" if bot["class"] == "ladino" and bot.flip else "attack")
	var length := 0.55
	if bot.swing < length:
		bot.anim = anim
		bot.frame = clampi(int(bot.swing / length * (7 if anim == "cast" else 8)), 0, 7)
		if not bot.landed and bot.swing >= length * 0.45:
			bot.landed = true
			if real:
				_hit_boss(bot, target)
		return false
	_idle(bot, delta)
	if bot.swing >= length + bot.pause:
		bot.swing = 0.0
		bot.landed = false
		bot.flip = not bot.flip
		bot.pause = randf_range(0.5, 1.0)
		return true
	return false


func _hit_boss(bot: Dictionary, target: Vector3) -> void:
	var place: Dictionary = Net._places.get("mundo", {})
	var host: int = place.get("host", 0)
	if host == 0 or not host in place.get("members", []) or _boss_max <= 0.0:
		return
	var amount := maxi(roundi(_boss_max * HIT_SHARE * randf_range(0.8, 1.25)), 1)
	Net._c_world.rpc_id(host, bot.id, "act", [BOSS_SLOT, "hurt", [amount, bot.pos]])
	var who: String = bot.name
	Net._boss_damage[who] = Net._boss_damage.get(who, 0) + amount
	Net._boss_dirty = true
	# Arqueiro e mago: o disparo aparece para todos.
	if bot["class"] in ["arqueiro", "mago"]:
		var from: Vector3 = bot.pos + Vector3.UP * 1.2
		var aim := target + Vector3.UP * 1.6
		var archer: bool = bot["class"] == "arqueiro"
		var shot := [from, aim, from.distance_to(aim) / (22.0 if archer else 14.0), Color(1.0, 0.85, 0.5) if archer else Color(1.0, 0.5, 0.15),
				archer, false, false, not archer, false, Color(0, 0, 0, 0), "", ""]
		for peer: int in _watchers("mundo"):
			Net._c_world_fast.rpc_id(peer, bot.id, "orb", shot)


# ------------------------------------------------------------------ andar e posar

## Anda pelo caminho. True enquanto ainda esta andando.
func _step(bot: Dictionary, delta: float, speed: float, anim: String) -> bool:
	if bot.path.is_empty():
		return false
	var goal: Vector3 = bot.path[0]
	var to := Vector3(goal.x - bot.pos.x, 0.0, goal.z - bot.pos.z)
	var move := speed * delta
	if to.length() <= move:
		bot.pos = goal
		bot.path.pop_front()
	else:
		bot.pos += to.normalized() * move
		bot.facing = atan2(to.x, to.z)
	# A passada anda junto com o chao, como no Player (o pe nao desliza).
	bot.walked += move * sqrt(Iso.stretch(Vector3(sin(bot.facing), 0, cos(bot.facing))))
	bot.anim = anim
	bot.frame = int(bot.walked / STRIDE[anim] * 8.0) % 8
	return true


func _idle(bot: Dictionary, _delta: float) -> void:
	bot.anim = "idle"
	bot.frame = posmod(int(_clock * 4.0) + bot.id, 4)


func _lie(bot: Dictionary, delta: float) -> void:
	bot.dead_anim = bot.get("dead_anim", 0.0) + delta if bot.dead else 0.0
	bot.anim = "death"
	bot.frame = mini(int(bot.dead_anim * 10.0), 7)


# ------------------------------------------------------------------ rede

## Muda o bot de lugar: some de quem o via e aparece para quem esta no lugar novo.
func _place(bot: Dictionary, key: String, area: String, at: Vector3) -> void:
	if bot.key != "":
		for peer: int in _watchers(bot.key):
			Net._c_peer_gone.rpc_id(peer, bot.id)
	bot.key = key
	bot.area = area
	bot.pos = at
	bot.path = []
	bot.dead = false
	bot.life = 1.0
	bot.dead_anim = 0.0
	bot.goal = ""
	bot.event_in = 99999.0
	_idle(bot, 0.0)
	if key != "":
		for peer: int in _watchers(key):
			Net._c_peer_here.rpc_id(peer, bot.id, _card(bot))
	Net._send_roster()


## Os jogadores de verdade que estao no lugar.
func _watchers(key: String) -> Array:
	var peers := multiplayer.get_peers()
	return Net._places.get(key, {}).get("members", []).filter(func(id): return id in peers)


func _card(bot: Dictionary) -> Dictionary:
	return {"name": bot.name, "class": bot["class"], "level": bot.level, "look": bot.look, "state": _state(bot), "shop": ""}


## O mesmo formato do Online.state_now (RemoteHero.apply).
func _state(bot: Dictionary) -> Array:
	return [bot.pos, 0.0, bot.anim, bot.facing, bot.frame, false, bot.dead, false,
			[0.0, 0, 0.0, Color.WHITE, 2.2, Color.WHITE, 0.0, snappedf(bot.life, 0.01), 0.0, -1.0, 1.0]]


## O lugar `key` do STOPS, no mapa salvo, em ponto livre.
func _stop(key: String) -> Vector3:
	var spot: Array = STOPS[key]
	var at: Vector3 = _spots.get(spot[0], Village.CENTER) + spot[1]
	return at if _open(at) else _point(_nearest_open(_cell(at)))


## Le o mapa da vila (o mesmo que o jogo desenha) e monta os obstaculos como o World._file_decor.
func _read_village() -> void:
	var layout: Variant = null
	if FileAccess.file_exists(Village.FILE):
		layout = JSON.parse_string(FileAccess.get_file_as_string(Village.FILE))
	if not layout is Array:
		layout = Village.default_layout()
	for key: String in Village.SPOTS:
		_spots[key] = Village.CENTER + Village.SPOTS[key].home
	for item: Dictionary in layout:
		var at := Village.CENTER + Vector3(item.x, 0, item.z)
		if Village.SPOTS.has(item.s):
			_spots[item.s] = at
			var spot: Dictionary = Village.SPOTS[item.s]
			for box: Rect2 in spot.get("rects", []):
				_walls.append(Rect2(box.position + Vector2(at.x, at.z), box.size))
			for round_one: Array in spot.get("circles", []):
				_posts.append([round_one[0] + Vector2(at.x, at.z), round_one[1]])
			continue
		if item.s == "vila/casa":
			_walls.append(Rect2(at.x - 2.0, at.z - 2.3, 4.0, 2.4))
			continue
		if not VillageDecor.ITEMS.has(item.s):
			continue
		var radius: float = VillageDecor.ITEMS[item.s][2]
		if radius > 0.0:
			_posts.append([Vector2(at.x, at.z - (0.2 if item.s.begins_with("vila/") else 0.0)), radius])
	var floor_rect := Village.FLOOR
	_grid.region = Rect2i(0, 0, ceili(floor_rect.size.x / GRID), ceili(floor_rect.size.y / GRID))
	_grid.cell_size = Vector2.ONE
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			_grid.set_point_solid(Vector2i(x, y), not _open(_point(Vector2i(x, y))))


func _cell(at: Vector3) -> Vector2i:
	var cell := Vector2i(floori((at.x - Village.FLOOR.position.x) / GRID), floori((at.z - Village.FLOOR.position.y) / GRID))
	cell = cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	return _nearest_open(cell)


func _point(cell: Vector2i) -> Vector3:
	return Vector3(Village.FLOOR.position.x + (cell.x + 0.5) * GRID, 0, Village.FLOOR.position.y + (cell.y + 0.5) * GRID)


func _nearest_open(cell: Vector2i) -> Vector2i:
	for ring in 12:
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				var near := cell + Vector2i(dx, dy)
				if _grid.region.has_point(near) and not _grid.is_point_solid(near):
					return near
	return cell


## Da para ficar aqui? (dentro do chao da vila e longe dos obstaculos)
func _open(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	if not Village.FLOOR.grow(-BODY).has_point(p):
		return false
	for wall: Rect2 in _walls:
		if p.distance_squared_to(p.clamp(wall.position, wall.end)) < BODY * BODY:
			return false
	for post: Array in _posts:
		if p.distance_to(post[0]) < post[1] + BODY:
			return false
	return true


## A linha reta de `a` a `b` passa livre?
func _clear(a: Vector3, b: Vector3) -> bool:
	var steps := ceili(a.distance_to(b) / (GRID * 0.5))
	for k in steps + 1:
		if not _open(a.lerp(b, float(k) / maxf(steps, 1))):
			return false
	return true


func _make(spec: Array, home: bool) -> Dictionary:
	var bot := {"id": BASE_ID - _next, "name": spec[0], "class": spec[1], "level": spec[2] + randi_range(-2, 2), "look": {}, "key": "", "area": "",
			"pos": Vector3.ZERO, "path": [], "anim": "idle", "facing": randf_range(-PI, PI), "frame": 0, "walked": 0.0,
			"home": home, "goal": "", "wait": 0.0, "town_left": 0.0, "away": 0.0, "train": 0.0, "event_in": 99999.0, "done_in": 10.0,
			"life": 1.0, "dead": false, "dead_for": 0.0, "dead_anim": 0.0, "swing": randf(), "pause": 0.8, "landed": false, "flip": false,
			"reach": 0.0, "face": Vector3.INF}
	_next += 1
	bot.look = _dress(bot["class"], bot.level)
	bot.reach = randf_range(2.4, 3.6) if bot["class"] in ["paladino", "ladino"] else randf_range(6.5, 9.5)
	if home:
		_bots.append(bot)
	return bot


## A roupa: pecas do material do nivel, a arma da classe.
func _dress(class_id: String, level: int) -> Dictionary:
	var best := 3 if level >= 10 else (2 if level >= 6 else (1 if level >= 3 else 0))
	var look := {}
	for slot: String in Armor.PIECES:
		var rank := clampi(best - (1 if randf() < 0.3 else 0), 0, 3)
		look[slot] = [Items.MATERIAL_ORDER[rank], slot, ""]
	var weapon: String = {"paladino": ["arma", "machado", "martelo", "maca"].pick_random(), "ladino": "adaga", "arqueiro": "arco", "mago": "cajado"}[class_id]
	look["arma"] = [Items.MATERIAL_ORDER[best], weapon, ""]
	look["arma2"] = [Items.MATERIAL_ORDER[best], "adaga", ""] if class_id == "ladino" else ["", "arma", ""]
	return look
