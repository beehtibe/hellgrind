class_name BossMechanics
extends RefCounted
## Mecanicas dos chefes: cada um tem o proprio repertorio de ataques marcados no chao.
## Vermelho = vai doer ali; verde = o unico lugar seguro. A dificuldade sobe na ordem das DGs
## (menos tempo para reagir, menos pausa e mais dano). Abaixo de metade da vida o chefe aperta o passo.
## Alguns tem um golpe que toma a arena toda (BOSSES.final): a vida trava naquele ponto ate o golpe sair.
## Tambem cuida das auras, raios e explosoes dos elites. Cada computador cuida so do proprio heroi.

const AGGRO := 13.0           # so ataca com o heroi por perto
const RED := Color(1.0, 0.25, 0.15)
const SAFE := Color(0.25, 1.0, 0.45)
const AURA_TICK := 0.8
const AURA_SHARE := 0.35      # da pancada do bicho, a cada pulso da aura
const STORM_EVERY := 4.0

## Do mais facil ao mais dificil.
const ORDER := ["cripta", "toca", "lodacal", "ossario", "catacumba", "forja", "cristal", "escavacao", "calabouco", "salao",
		"tumulo", "vulcao", "ninho", "caverna_gelo", "abismo", "poco", "geodo", "fundicao", "olho", "catedral"]
const WARN_SCALE := Vector2(1.35, 0.8)    # tempo de aviso: do primeiro ao ultimo chefe
const PAUSE := Vector2(2.4, 0.9)          # folga entre um ataque e o proximo
const SHARE := Vector2(0.4, 1.05)         # dano de um golpe em vida maxima do heroi (as defesas ainda reduzem)
const RAGE_PAUSE := 0.65

## moves = o que o chefe faz, em rodizio. final = o golpe da arena toda:
## at = fracoes de vida em que ele sai; safe = raio do lugar seguro; warn = segundos para chegar la.
const BOSSES := {
	# ---------------------------------------------------------------- Ato 1
	"cripta": {"moves": ["mao", "pedra"]},
	"toca": {"moves": ["meteoros", "sopro"]},
	"lodacal": {"moves": ["pocas", "barrigada", "pedra"]},
	"ossario": {"moves": ["lancas", "nova"]},
	"catacumba": {"moves": ["raios", "cruz", "sumico"]},
	"forja": {"moves": ["ondas", "investida", "chuva"]},
	"cristal": {"moves": ["lancas", "prisao", "chuva"]},
	"escavacao": {"moves": ["fenda", "chuva", "investida"]},
	"calabouco": {"moves": ["correntes", "varredura", "prisao"]},
	"salao": {"moves": ["foice", "aureola", "chuva", "correntes"],
		"final": {"name": "Decreto da Coroa", "at": [0.4], "safe": 2.4, "warn": 5.0}},
	# ---------------------------------------------------------------- Ato 2
	"tumulo": {"moves": ["metades", "ondas", "pedra", "fenda"]},
	"vulcao": {"moves": ["giro", "pocas", "meteoros", "sopro"]},
	"ninho": {"moves": ["teia", "bote", "pocas", "chuva"]},
	"caverna_gelo": {"moves": ["investida", "nova", "bote", "lancas"]},
	"abismo": {"moves": ["sumico", "metades", "raios", "aureola"]},
	"poco": {"moves": ["correntes", "cruz", "barrigada", "pocas", "investida"]},
	"geodo": {"moves": ["giro", "grade", "teia", "prisao"]},
	"fundicao": {"moves": ["grade", "giro", "meteoros", "ondas", "investida"]},
	"olho": {"moves": ["raios", "aureola", "grade", "correntes", "giro"],
		"final": {"name": "Olho da Tempestade", "at": [0.5, 0.2], "safe": 2.0, "warn": 4.5}},
	"catedral": {"moves": ["foice", "teia", "aureola", "giro", "metades", "raios", "grade"],
		"final": {"name": "Juízo Final", "at": [0.75, 0.5, 0.25], "safe": 1.6, "warn": 4.2, "dash": true}},
	# ---------------------------------------------------------------- Chefe Mundial
	# soco = abre uma cratera e logo bate as duas maos na arena toda (so a cratera salva);
	# fissuras = o chao abre em lava: quem estiver na fenda morre na hora.
	"mundial": {"moves": ["soco", "fissuras", "metades", "meteoros", "bote", "fissuras", "correntes", "soco", "nova",
			"chuva", "fissuras", "investida", "grade"],
		"final": {"name": "Fome do Devorador", "at": [0.75, 0.5, 0.25], "safe": 2.4, "warn": 4.2}},
}
const WORLD_HARD := 1.0      # o quanto o Chefe Mundial aperta (0 = o primeiro chefe, 1 = o ultimo)
const WORLD_MIGHT := 2.0     # e o quanto os golpes dele doem a mais que os do ultimo chefe
const LAVA := Color(1.0, 0.42, 0.08)
const KILL := 25.0           # golpe que mata na hora: vezes a vida (e o escudo) do heroi

var bestiary: Bestiary
var player: Player
var hero: Hero
var world: World
var fx: SkillFx
var on_strike := Callable()   # (dano bruto, elemento, nome do chefe, pega ate quem esta no ar)
var on_call := Callable()     # (texto) aviso grande na tela
var scenery: Object           # WorldBoss: guarda as crateras da arena do Chefe Mundial
var on_quake := Callable()    # (segundos, forca em pixels) a tela treme

var _clock := {}              # chefe -> segundos ate o proximo ataque
var _count := {}              # chefe -> ataques ja feitos
var _stage := {}              # chefe -> quantos golpes finais ja sairam
var _channel := {}            # chefe -> segundos que o golpe final ainda dura
var _hard := 0.0              # dificuldade do chefe que esta atacando (0 a 1)
var _might := 1.0             # o quanto os golpes dele doem a mais (so o Chefe Mundial passa de 1)
var _aura_wait := 0.0
var _storm := {}              # elite tempestuoso -> segundos ate o proximo raio


func advance(delta: float) -> void:
	# Os golpes finais andam mesmo com o heroi caido: sao eles que soltam a vida do chefe.
	for monster in bestiary.monsters:
		if is_instance_valid(monster) and not monster.dead and monster.info.get("boss", false):
			_watch_final(monster, delta)
	if player.state == Player.State.DEAD:
		return
	_elites(delta)
	for monster in bestiary.monsters:
		if not is_instance_valid(monster) or monster.dead or not monster.info.get("boss", false):
			continue
		# O Chefe Mundial enxerga o dobro: a arena dele e grande.
		var aggro := AGGRO * (2.0 if monster.info.get("world", false) else 1.0)
		if _channel.get(monster, 0.0) > 0.0 or Iso.flat(monster.pos, player.pos) > aggro or not _in_arena(monster):
			continue
		var wait: float = _clock.get(monster, 1.8) - delta
		if wait > 0.0:
			_clock[monster] = wait
			continue
		var id := _id(monster)
		_hard = _difficulty(id)
		_might = WORLD_MIGHT if id == "mundial" else 1.0
		var moves: Array = BOSSES.get(id, BOSSES.cripta).moves
		var n: int = _count.get(monster, 0)
		_count[monster] = n + 1
		var angry: bool = monster.enraged()
		var lasts := _do(moves[n % moves.size()], monster, angry)
		_clock[monster] = lasts + lerpf(PAUSE.x, PAUSE.y, _hard) * (RAGE_PAUSE if angry else 1.0)


func _id(monster: Monster) -> String:
	if Campaign.AREAS.mundial.boss[1] == monster.info.name:
		return "mundial"
	for id in ORDER:
		if Campaign.AREAS[id].boss[1] == monster.info.name:
			return id
	return ""


func _difficulty(id: String) -> float:
	if id == "mundial":
		return WORLD_HARD
	return maxf(ORDER.find(id), 0.0) / (ORDER.size() - 1)


func _center(monster: Monster) -> Vector3:
	if world.dungeon != null and world.dungeon.arena != Vector3.INF:
		return world.dungeon.arena
	return monster.home


## Quem esta fora da sala do chefe nao leva golpe dele.
func _in_arena(monster: Monster) -> bool:
	return Iso.flat(player.pos, _center(monster)) <= _radius() + 0.2


func _radius() -> float:
	return world.dungeon.arena_radius if world.dungeon != null else Dungeon.ARENA_RADIUS


# ------------------------------------------------------------------- repertorio

## Faz um ataque e devolve quantos segundos ele leva.
func _do(move: String, m: Monster, angry: bool) -> float:
	var ref: WeakRef = weakref(m)
	match move:
		"mao":          # a mao desce na frente dele
			var t := _t(1.15)
			var at := m.pos + _toward(m.pos, player.pos) * minf(Iso.flat(m.pos, player.pos), 2.4)
			m.cast(t, at)
			_warn(m, _circle(at, 2.7), t, _raw(1.0), "", _boom.bind("terra", at, 2.7))
			return t
		"pedra":        # arremessa pedras onde o heroi esta
			var count := 3 if angry else 1
			var t := _t(1.2)
			var throw := func(who: Monster):
				var at := player.pos
				who.cast(t * 0.6, at)
				_rock(who.pos, at, t)
				_warn(who, _circle(at, 1.5), t, _raw(0.75), "fisico", _boom.bind("terra", at, 1.5))
			for i in count:
				_later(ref, 0.55 * i, throw)
			return t + 0.55 * (count - 1)
		"barrigada":
			var t := _t(1.5)
			m.cast(t, player.pos)
			_warn(m, _circle(m.pos, 4.2), t, _raw(1.0), "", _boom.bind("terra", m.pos, 4.2))
			return t
		"sopro":        # leque de fogo
			var t := _t(1.2)
			var dir := _toward(m.pos, player.pos)
			m.cast(t, m.pos + dir)
			_warn(m, _cone(m.pos, dir, deg_to_rad(48.0 if angry else 34.0), 8.0), t, _raw(0.9), "", _breath.bind(m.pos, dir, 8.0))
			return t
		"varredura":    # a corrente varre meia volta
			var t := _t(1.25)
			var dir := _toward(m.pos, player.pos)
			m.cast(t, m.pos + dir)
			_warn(m, _cone(m.pos, dir, deg_to_rad(100.0), 5.8), t, _raw(1.0), "", _boom.bind("terra", m.pos + dir * 3.0, 3.0))
			return t
		"meteoros":
			var count := 6 if angry else 4
			var t := _t(1.3)
			var fall := func(who: Monster, i: int):
				var at := player.pos if i % 2 == 0 else _near(player.pos, 3.5)
				fx.hush(true)
				fx.sky_strike(at, 1.7, t, Color(1.0, 0.45, 0.1), "meteor")
				fx.hush(false)
				_warn(who, _circle(at, 1.7), t, _raw(0.7), "fogo", _boom.bind("fogo", at, 1.7))
			for i in count:
				_later(ref, 0.4 * i, fall.bind(i))
			return t + 0.4 * (count - 1)
		"pocas":        # cuspe que deixa o chao envenenado
			var count := 4 if angry else 2
			var t := _t(1.2)
			var element: String = "fogo" if m.info.element == "fogo" else "maldito"
			var color := Color(1.0, 0.45, 0.1) if element == "fogo" else Color(0.45, 0.95, 0.25)
			m.cast(t, player.pos)
			for i in count:
				var at := player.pos if i == 0 else _near(player.pos, 4.0)
				var land := func():
					_boom("veneno", at, 2.0)
					_pool(at, 2.0, 6.0, element, color)
				_warn(m, _circle(at, 2.0), t, _raw(0.5), element, land)
			return t
		"lancas":       # estacas em linha, abertas em leque
			var count := 5 if angry else 3
			var t := _t(1.2)
			var aim := _toward(m.pos, player.pos)
			m.cast(t, m.pos + aim)
			for i in count:
				var dir := aim.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.45)
				_warn(m, _line(m.pos, dir, 12.0, 1.4), t, _raw(0.85), "", _spikes.bind(m.pos, dir, 12.0))
			return t
		"nova":         # so escapa quem fica colado nele
			var t := _t(1.8)
			m.cast(t, player.pos)
			_warn(m, _ring(m.pos, 3.0, 18.0), t, _raw(1.1), "", _boom.bind("gelo", m.pos, 8.0))
			_haven(m.pos, 3.0, t)
			return t
		"aureola":      # dentro e depois fora (ou o contrario)
			var t := _t(1.35)
			var inside_first := randf() < 0.5
			var wave := func(who: Monster, inside: bool):
				who.cast(t, player.pos)
				var shape: Dictionary = _circle(who.pos, 4.0) if inside else _ring(who.pos, 4.0, 18.0)
				_warn(who, shape, t, _raw(0.95), "", _boom.bind("sagrado", who.pos, 4.0 if inside else 8.0))
			_later(ref, 0.0, wave.bind(inside_first))
			_later(ref, t + 0.15, wave.bind(not inside_first))
			return t * 2.0 + 0.15
		"cruz":
			var t := _t(1.15)
			var turn := atan2(player.pos.z - m.pos.z, player.pos.x - m.pos.x)
			var arms := func(who: Monster, offset: float):
				who.cast(t, player.pos)
				for i in 4:
					var dir := _dir(turn + offset + PI * 0.5 * i)
					_warn(who, _line(who.pos, dir, 14.0, 1.8), t, _raw(0.9), "", _spikes.bind(who.pos, dir, 14.0))
			_later(ref, 0.0, arms.bind(0.0))
			if not angry:
				return t
			_later(ref, t + 0.1, arms.bind(PI * 0.25))
			return t * 2.0 + 0.1
		"raios":        # perseguem o heroi: nao pare
			var count := 8 if angry else 5
			var t := _t(0.95)
			var zap := func(who: Monster):
				var at := player.pos
				_warn(who, _circle(at, 1.5), t, _raw(0.55), "raio", _boom.bind("raio", at, 1.5))
			for i in count:
				_later(ref, 0.38 * i, zap)
			return t + 0.38 * (count - 1)
		"chuva":
			var count := 14 if angry else 9
			var t := _t(1.3)
			var center := _center(m)
			m.cast(t, player.pos)
			for i in count:
				var at := player.pos if i == 0 else center + _dir(randf() * TAU) * sqrt(randf()) * 8.0
				_warn(m, _circle(at, 1.6), t + 0.08 * i, _raw(0.7), "", _boom.bind("terra", at, 1.6))
			return t + 0.08 * count
		"ondas":        # aneis de dentro para fora: pise onde ja estourou
			var t := _t(1.05)
			var origin := m.pos
			var bands := [[0.0, 3.2], [3.2, 6.4], [6.4, 18.0]]
			var wave := func(who: Monster, i: int):
				var inner: float = bands[i][0]
				var outer: float = bands[i][1]
				var shape: Dictionary = _circle(origin, outer) if inner == 0.0 else _ring(origin, inner, outer)
				_warn(who, shape, t, _raw(0.9), "", _boom.bind("terra", origin, minf(outer, 8.0)))
			m.cast(t, player.pos)
			for i in bands.size():
				_later(ref, t * 0.75 * i, wave.bind(i))
			return t * 2.5
		"investida":
			var count := 3 if angry else 1
			var t := _t(1.1)
			var run := func(who: Monster):
				var from := who.pos
				var dir := _toward(from, player.pos)
				var length := clampf(Iso.flat(from, player.pos) + 3.0, 6.0, 13.0)
				who.cast(t, from + dir)
				var arrive := func():
					who.rush(_reach(who, from + dir * length), 0.18)
					_spikes(from, dir, length)
				_warn(who, _line(from, dir, length, 2.4), t, _raw(1.0), "fisico", arrive)
			for i in count:
				_later(ref, (t + 0.3) * i, run)
			return (t + 0.3) * count
		"bote":         # pula em cima do heroi
			var count := 3 if angry else 2
			var t := _t(1.15)
			var jump := func(who: Monster):
				var at := player.pos
				who.cast(t, at)
				var land := func():
					who.rush(_reach(who, at), 0.12)
					_boom("terra", at, 2.4)
					if who.info.get("world", false) and on_quake.is_valid():
						on_quake.call(0.45, 5.0)
				_warn(who, _circle(at, 2.4), t, _raw(0.9), "", land)
			for i in count:
				_later(ref, (t + 0.15) * i, jump)
			return (t + 0.15) * count
		"sumico":       # some, surge do lado do heroi e corta
			var t := _t(1.05)
			var spot := _reach(m, player.pos + _dir(randf() * TAU) * 2.2)
			fx.hush(true)
			fx.smoke_puff(m.pos)
			fx.smoke_puff(spot)
			fx.hush(false)
			m.rush(spot, 0.0)
			var dir := _toward(spot, player.pos)
			m.cast(t, spot + dir)
			_warn(m, _cone(spot, dir, deg_to_rad(65.0), 5.0), t, _raw(1.0), "", _boom.bind("sombra", spot + dir * 2.5, 2.5))
			return t
		"prisao":       # anel em volta do heroi: fique parado no meio
			var t := _t(1.3)
			var at := player.pos
			m.cast(t, at)
			_warn(m, _ring(at, 1.7, 5.5), t, _raw(1.0), "", _boom.bind("gelo", at, 4.0))
			_haven(at, 1.7, t)
			if angry:
				var inner := func(who: Monster):
					_warn(who, _circle(at, 1.7), _t(0.9), _raw(0.9), "", _boom.bind("gelo", at, 1.7))
				_later(ref, t + 0.1, inner)
				return t + 0.1 + _t(0.9)
			return t
		"fenda":        # o chao racha na direcao do heroi
			var cracks := 3 if angry else 1
			var t := _t(0.95)
			var origin := m.pos
			var aim := _toward(origin, player.pos)
			m.cast(t, origin + aim)
			var burst := func(who: Monster, at: Vector3):
				_warn(who, _circle(at, 1.5), t, _raw(0.8), "fisico", _boom.bind("terra", at, 1.5))
			for c in cracks:
				var dir := aim.rotated(Vector3.UP, (c - (cracks - 1) * 0.5) * 0.8)
				for i in 6:
					_later(ref, 0.16 * i, burst.bind(origin + dir * (1.8 + 1.8 * i)))
			return t + 0.8
		"correntes":    # linhas que cruzam a arena passando pelo heroi
			var count := 4 if angry else 2
			var t := _t(1.25)
			var turn := randf() * TAU
			m.cast(t, player.pos)
			for i in count:
				var dir := _dir(turn + PI * i / count)
				var from := player.pos - dir * 11.0
				_warn(m, _line(from, dir, 22.0, 1.5), t, _raw(0.85), "", _spikes.bind(from, dir, 22.0))
			return t
		"foice":        # tres fatias da arena, uma depois da outra
			var t := _t(1.15)
			var origin := m.pos
			var turn := atan2(player.pos.z - origin.z, player.pos.x - origin.x)
			var way := 1.0 if randf() < 0.5 else -1.0
			var slice := func(who: Monster, i: int):
				var dir := _dir(turn + way * TAU / 3.0 * i)
				who.cast(t, origin + dir)
				_warn(who, _cone(origin, dir, deg_to_rad(60.0), 18.0), t, _raw(0.95), "", _boom.bind("sombra", origin + dir * 4.0, 4.0))
			for i in 3:
				_later(ref, t * 0.8 * i, slice.bind(i))
			return t * 2.6
		"metades":      # uma mao de cada lado: troque de metade
			var t := _t(1.4)
			var origin := m.pos
			var side := _toward(origin, player.pos)
			var half := func(who: Monster, dir: Vector3):
				who.cast(t, origin + dir)
				_warn(who, _cone(origin, dir, deg_to_rad(90.0), 18.0), t, _raw(1.1), "", _boom.bind("terra", origin + dir * 4.5, 4.5))
			_later(ref, 0.0, half.bind(side))
			_later(ref, t + 0.1, half.bind(-side))
			return t * 2.0 + 0.1
		"teia":         # estrela de linhas, depois nos vaos
			var arms := 6
			var t := _t(1.2)
			var turn := randf() * TAU
			var star := func(who: Monster, offset: float):
				who.cast(t, player.pos)
				for i in arms:
					var dir := _dir(turn + offset + TAU * i / arms)
					_warn(who, _line(who.pos, dir, 15.0, 1.3), t, _raw(0.85), "", _spikes.bind(who.pos, dir, 15.0))
			_later(ref, 0.0, star.bind(0.0))
			_later(ref, t * 0.85, star.bind(PI / arms))
			return t * 1.85
		"grade":        # faixas alternadas na arena toda
			var t := _t(1.3)
			var center := _center(m)
			var along := _dir(randf() * TAU)
			var across := Vector3(-along.z, 0, along.x)
			var stripes := func(who: Monster, phase: int):
				who.cast(t, player.pos)
				for k in range(-4, 5):
					if posmod(k, 2) != phase:
						continue
					var from := center + across * (k * 2.2) - along * 10.0
					_warn(who, _line(from, along, 20.0, 2.2), t, _raw(0.9), "", _spikes.bind(from, along, 20.0))
			_later(ref, 0.0, stripes.bind(0))
			_later(ref, t + 0.1, stripes.bind(1))
			return t * 2.0 + 0.1
		"giro":         # feixes que rodam: ande junto ou atravesse com a esquiva
			var arms := 3 if angry else 2
			var t := _t(1.3)
			var spin := 4.0
			var speed := lerpf(0.55, 0.8, _hard) * (1.0 if randf() < 0.5 else -1.0)
			var start := atan2(player.pos.z - m.pos.z, player.pos.x - m.pos.x) + PI / arms
			var origin := m.pos
			m.cast(t + spin, player.pos)
			for i in arms:
				_warn(m, _line(origin, _dir(start + TAU * i / arms), 12.0, 1.2), t, _raw(0.6), "", Callable())
			var turn := func(who: Monster):
				_beams(who, origin, arms, start, speed, spin, _raw(0.6))
			_later(ref, t, turn)
			return t + spin
		"soco":
			return _punch(m, angry)
		"fissuras":
			return _fissures(m, angry)
	return 0.0


# ------------------------------------------------------------- Chefe Mundial

## Soco que arrebenta um pedaco da arena; logo depois as duas maos batem no chao
## e so quem estiver dentro da cratera escapa.
func _punch(m: Monster, angry: bool) -> float:
	var ref: WeakRef = weakref(m)
	var center := _center(m)
	var crater := 3.4
	var at := _reach(m, player.pos)
	var t := _t(1.5)
	# Ele avanca ate a beira do ponto antes de socar.
	var side := _toward(at, m.pos)
	m.rush(_reach(m, at + side * (crater + 1.6)), 0.55)
	m.cast(t, at)
	var smash := func():
		_boom("terra", at, crater)
		fx.hush(true)
		fx.slam(at, crater + 1.0)
		fx.column(at, LAVA, 1.4)
		fx.hush(false)
		if scenery != null:
			scenery.crater(at, crater)
		if on_quake.is_valid():
			on_quake.call(0.55, 6.0)              # o soco: um tranco seco
	_warn(m, _circle(at, crater), t, _raw(1.2), "fisico", smash)
	var warn := _t(2.8) * (0.85 if angry else 1.0)
	var both := func(who: Monster):
		if on_call.is_valid():
			on_call.call("Vorgrath ergue as duas mãos! Entre na cratera!")
		who.cast(warn, center)
		_haven(at, crater - 0.4, warn)
		if on_quake.is_valid():
			on_quake.call(warn, 1.5)              # o chao vibra enquanto ele ergue as maos
		var land := func():
			if on_quake.is_valid():
				on_quake.call(1.1, 11.0)          # as duas maos: o maior tremor da luta
			fx.hush(true)
			for i in 18:
				var spot := center + _dir(TAU * i / 18.0) * (_radius() * (0.35 if i % 2 == 0 else 0.75))
				if Iso.flat(spot, at) > crater + 1.0:
					fx.slam(spot, 2.6)
					fx.blast(spot, 2.4, LAVA)
			fx.hush(false)
		_warn(who, _all_but(center, at, crater - 0.4), warn, roundi((hero.max_life() + hero.max_es()) * 1.6), "fisico", land, true)
	_later(ref, t + 0.25, both)
	return t + 0.25 + warn + 0.3


## O chao abre em fendas de lava que cruzam a arena; uma delas passa por quem esta perto.
## A erupcao mata na hora (nem pulando), e a lava fica um tempo matando quem pisar.
func _fissures(m: Monster, angry: bool) -> float:
	var count := 5 if angry else 3
	var t := _t(2.1)
	var center := _center(m)
	var reach := _radius()
	m.cast(t, center)
	fx.hush(true)
	fx.rune_circle(m.pos, 3.0, LAVA, t)
	fx.hush(false)
	if on_call.is_valid():
		on_call.call("O chão está se abrindo! Saia das fendas!")
	var turn := randf() * TAU
	for k in count:
		# A primeira passa pelo heroi; as outras cortam a arena em outras direcoes.
		var dir := _dir(turn + PI * k / count + randf_range(-0.2, 0.2))
		var through := player.pos if k == 0 else center + _dir(randf() * TAU) * randf_range(0.0, reach * 0.5)
		var crack := _crack_points(center, through, dir, reach)
		# A arte (ChatGPT) racha durante o aviso; o estouro vem junto com o dano.
		var art := LavaFissure.new()
		art.points = crack
		art.width = 1.7
		art.warn = t
		art.lasts = 7.0
		art.position = Iso.to_screen(crack[0])
		_warn(m, _crack_shape(crack, 1.7), t, _kill(), "fogo", _erupt.bind(crack, 1.7, art), true)
		world.add_child(art)              # depois do aviso: a fenda desenhada fica por cima da faixa vermelha
		for i in 4:
			_later(weakref(m), t * (0.15 + 0.22 * i), func(_who): _crack_dust(crack))
	if on_quake.is_valid():
		on_quake.call(t, 2.5)
	return t + 0.4


## Poeira subindo de pontos da fenda enquanto ela racha.
func _crack_dust(points: PackedVector3Array) -> void:
	fx.hush(true)
	for i in 3:
		fx.dust(points[randi() % points.size()], 10)
	fx.hush(false)


## Pontos de uma fenda em zigue-zague, de parede a parede, passando por `through`.
func _crack_points(center: Vector3, through: Vector3, dir: Vector3, reach: float) -> PackedVector3Array:
	var side := Vector3(-dir.z, 0, dir.x)
	var offset := through - center
	offset.y = 0.0
	var b := offset.dot(dir)
	var root := sqrt(maxf(b * b - offset.length_squared() + reach * reach, 0.0))
	var start := through + dir * (-b - root)
	var length := root * 2.0
	var points := PackedVector3Array()
	var steps := maxi(int(length / 4.2), 2)
	for i in steps + 1:
		var wobble := 0.0 if i == 0 or i == steps else randf_range(-0.6, 0.6)
		points.append(start + dir * (length * i / steps) + side * wobble)
	return points


func _crack_shape(points: PackedVector3Array, width: float) -> Dictionary:
	var at: Vector3 = points[0]
	var quads := func(t: float):
		var list := []
		var last := int(ceilf((points.size() - 1) * t))
		for i in last:
			var a: Vector3 = points[i] - at
			var b: Vector3 = points[i + 1] - at
			var along := (b - a).normalized()
			var side := Vector3(-along.z, 0, along.x) * width * 0.5
			list.append(PackedVector2Array([Iso.to_screen(a + side), Iso.to_screen(b + side), Iso.to_screen(b - side), Iso.to_screen(a - side)]))
		return list
	var edge := PackedVector2Array()
	for p in points:
		edge.append(Iso.to_screen(p - at))
	# So uma faixa vermelha fraca por baixo da arte: o desenho da fenda rachando ja e o aviso.
	return {"at": at, "fill": func(_t: float): return quads.call(1.0) if _t >= 1.0 else [], "edges": [],
		"hit": func(p: Vector3): return _off_crack(points, p) <= width * 0.5}


## Distancia de um ponto ate a fenda.
func _off_crack(points: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	var flat := Vector2(p.x, p.z)
	for i in points.size() - 1:
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		best = minf(best, flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, a, b)))
	return best


## A fenda estoura em jorros de lava e fica aberta um tempo, matando quem pisar nela.
func _erupt(points: PackedVector3Array, width: float, art: LavaFissure) -> void:
	if is_instance_valid(art):
		art.erupt(world)
	fx.hush(true)
	for i in range(0, points.size(), 3):
		fx.dust(points[i], 14)
	fx.hush(false)
	if on_quake.is_valid():
		on_quake.call(0.7, 7.0)
	var node := Node.new()
	world.add_child(node)
	var lasts: float = art.lasts if is_instance_valid(art) else 7.0
	var next := [0.0]
	var burn := func(passed: float):
		if passed < next[0] or passed > lasts - 0.6:
			return
		next[0] = passed + 0.25
		if player.state != Player.State.DEAD and not player.airborne() and _off_crack(points, player.pos) <= width * 0.45 and on_strike.is_valid():
			on_strike.call(_kill(), "fogo", "Fissura de lava", false)
	var tween := node.create_tween()
	tween.tween_method(burn, 0.0, lasts, lasts)
	tween.tween_callback(node.queue_free)


# ------------------------------------------------------------ golpe da arena toda

func _watch_final(m: Monster, delta: float) -> void:
	var id := _id(m)
	var final: Dictionary = BOSSES.get(id, {}).get("final", {})
	if final.is_empty():
		return
	var left: float = _channel.get(m, 0.0)
	if left > 0.0:
		_channel[m] = left - delta
		if left - delta > 0.0:
			return
		_hold(m, final)
	var marks: Array = final.at
	if not _stage.has(m):
		# Quem chega com a luta no meio nao ve os golpes que ja passaram.
		var done := 0
		while done < marks.size() and m.life < m.info.life * marks[done] - 2.0:
			done += 1
		_stage[m] = done
		_hold(m, final)
	var stage: int = _stage[m]
	if stage >= marks.size() or m.life > m.info.life * marks[stage] + 1.0:
		return
	_stage[m] = stage + 1
	_hard = _difficulty(id)
	_might = WORLD_MIGHT if id == "mundial" else 1.0
	m.floor_life = m.life           # nada o machuca enquanto o golpe nao sai
	# O ultimo do Azrael sao dois seguidos, cada um num canto.
	var waves := 2 if final.get("dash", false) and stage == marks.size() - 1 else 1
	var warn: float = final.warn
	var lasts := (warn + 0.8) * waves
	_channel[m] = lasts
	_clock[m] = lasts + 1.5
	var ref: WeakRef = weakref(m)
	var strike := func(who: Monster, wave: int):
		_cataclysm(who, final, stage, wave)
	for wave in waves:
		_later(ref, (warn + 0.8) * wave, strike.bind(wave))


## A vida nao passa do ponto do proximo golpe final.
func _hold(m: Monster, final: Dictionary) -> void:
	var stage: int = _stage.get(m, 0)
	var marks: Array = final.at
	m.floor_life = m.info.life * float(marks[stage]) if stage < marks.size() else 0.0


func _cataclysm(m: Monster, final: Dictionary, stage: int, wave: int) -> void:
	var center := _center(m)
	var safe_radius: float = final.safe
	var warn: float = final.warn
	# O canto seguro sai do sorteio do mapa: e o mesmo para o grupo todo.
	var seed_value: int = world.dungeon.seed_value if world.dungeon != null else 0
	var first := posmod(hash([seed_value, m.slot, stage, wave]), 12)
	var refuge := center
	for i in 12:
		var spot := center + _dir(TAU * (first + i * 5) / 12.0) * 6.2
		if world.is_free(spot):
			refuge = spot
			break
	if on_call.is_valid():
		on_call.call("%s! Corra para o círculo verde!" % final.name)
	var across := _toward(center, refuge)
	across = Vector3(-across.z, 0, across.x)
	var from := _reach(m, center + across * 6.5)
	var to := _reach(m, center - across * 6.5)
	var dash: bool = final.get("dash", false)
	if dash:
		m.rush(from, 0.45)
	m.cast(warn, to if dash else player.pos)
	fx.hush(true)
	fx.rune_circle(m.pos, 4.0, SAFE.lerp(Color(1.0, 0.82, 0.25), 0.8), warn)
	fx.hush(false)
	_haven(refuge, safe_radius, warn)
	var color := Campaign.boss_color(m.info.name)
	var land := func():
		fx.hush(true)
		if dash:
			m.rush(to, 0.25)
			var dir := _toward(from, to)
			for i in 9:
				var at := from + dir * (1.6 * i)
				fx.column(at, color, 2.2)
				fx.slam(at, 2.0)
		for i in 14:
			var at := center + _dir(TAU * i / 14.0) * (4.0 if i % 2 == 0 else 7.5)
			if Iso.flat(at, refuge) > safe_radius + 1.0:
				fx.column(at, color, 1.6)
				fx.blast(at, 2.2, color)
		fx.column(center, color, 4.0)
		fx.hush(false)
	_warn(m, _all_but(center, refuge, safe_radius), warn, roundi((hero.max_life() + hero.max_es()) * 3.0), "", land, true)


# ------------------------------------------------------------------------ formas
# Cada forma diz onde fica, o que pintar (parte `t` de 0 a 1 ja cheia), o contorno e quem esta dentro.

func _circle(at: Vector3, radius: float) -> Dictionary:
	return {"at": at,
		"fill": func(t: float): return [_arc(radius * t, 0.0, TAU, 40, false)],
		"edges": [_arc(radius, 0.0, TAU, 40, true)],
		"hit": func(p: Vector3): return Iso.flat(p, at) <= radius}


func _ring(at: Vector3, inner: float, outer: float) -> Dictionary:
	var shown := minf(outer, 12.0)       # alem disso ja e parede
	return {"at": at,
		"fill": func(t: float): return _band(inner, lerpf(inner, shown, t)),
		"edges": [_arc(inner, 0.0, TAU, 40, true), _arc(shown, 0.0, TAU, 40, true)],
		"hit": func(p: Vector3):
			var d := Iso.flat(p, at)
			return d > inner and d <= outer}


func _cone(at: Vector3, dir: Vector3, half: float, reach: float) -> Dictionary:
	var middle := atan2(dir.z, dir.x)
	var shown := minf(reach, 11.0)
	var wedge := func(t: float):
		var points := PackedVector2Array([Vector2.ZERO])
		points.append_array(_arc(shown * t, middle - half, middle + half, 20, true))
		return points
	var edge: PackedVector2Array = wedge.call(1.0)
	edge.append(Vector2.ZERO)
	return {"at": at,
		"fill": func(t: float): return [wedge.call(t)],
		"edges": [edge],
		"hit": func(p: Vector3):
			var d := Vector3(p.x - at.x, 0, p.z - at.z)
			return d.length() <= reach and (d.length() < 0.5 or d.angle_to(dir) <= half)}


func _line(from: Vector3, dir: Vector3, length: float, width: float) -> Dictionary:
	var side := Vector3(-dir.z, 0, dir.x) * width * 0.5
	var box := func(t: float):
		var end := dir * length * t
		return PackedVector2Array([Iso.to_screen(side), Iso.to_screen(end + side), Iso.to_screen(end - side), Iso.to_screen(-side)])
	var edge: PackedVector2Array = box.call(1.0)
	edge.append(edge[0])
	return {"at": from,
		"fill": func(t: float): return [box.call(t)],
		"edges": [edge],
		"hit": func(p: Vector3):
			var d := Vector3(p.x - from.x, 0, p.z - from.z)
			var along := d.dot(dir)
			return along >= 0.0 and along <= length and absf(d.dot(Vector3(-dir.z, 0, dir.x))) <= width * 0.5}


## A arena inteira, menos o refugio.
func _all_but(center: Vector3, refuge: Vector3, radius: float) -> Dictionary:
	var offset := refuge - center
	var reach := _radius() + 0.6
	var band := func(t: float):
		var quads := []
		var last_in := Vector2.ZERO
		var last_out := Vector2.ZERO
		for i in 49:
			var dir := _dir(TAU * i / 48.0)
			var b := offset.dot(dir)
			var wall := -b + sqrt(maxf(b * b - offset.length_squared() + reach * reach, 0.0))
			var near := Iso.to_screen(offset + dir * radius)
			var far := Iso.to_screen(offset + dir * lerpf(radius, maxf(wall, radius + 0.1), t))
			if i > 0:
				quads.append(PackedVector2Array([last_in, last_out, far, near]))
			last_in = near
			last_out = far
		return quads
	return {"at": center,
		"fill": band,
		"edges": [_arc(reach, 0.0, TAU, 64, true)],
		"hit": func(p: Vector3): return Iso.flat(p, center) <= reach + 0.5 and Iso.flat(p, refuge) > radius}


func _arc(radius: float, from: float, to: float, steps: int, closed: bool) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in (steps + 1 if closed else steps):
		points.append(Iso.to_screen(_dir(lerpf(from, to, float(i) / steps)) * radius))
	return points


func _band(inner: float, outer: float) -> Array:
	var quads := []
	var wide := maxf(outer, inner + 0.05)
	for i in 40:
		var a := _dir(TAU * i / 40.0)
		var b := _dir(TAU * (i + 1) / 40.0)
		quads.append(PackedVector2Array([Iso.to_screen(a * inner), Iso.to_screen(a * wide), Iso.to_screen(b * wide), Iso.to_screen(b * inner)]))
	return quads


# -------------------------------------------------------------------- execucao

## Uma marca: a forma vai enchendo de vermelho; ao completar, estoura.
## `posthumous` = estoura mesmo com o dono morto. `pierce` = nem pulando se escapa.
func _warn(monster: Monster, shape: Dictionary, seconds: float, raw: int, element: String, impact: Callable, pierce := false, posthumous := false) -> void:
	var ref: WeakRef = weakref(monster)
	var kind: String = element if element != "" else monster.info.element
	var who: String = monster.info.name
	var node := _ground_node(shape.at)
	var fill := [0.0]
	node.draw.connect(func():
		for polygon in shape.fill.call(1.0):
			node.draw_colored_polygon(polygon, Color(RED, 0.13))
		if fill[0] > 0.04:
			for polygon in shape.fill.call(fill[0]):
				node.draw_colored_polygon(polygon, Color(RED, 0.26))
		var pulse := 0.6 + 0.4 * sin(fill[0] * 40.0)
		for edge in shape.edges:
			node.draw_polyline(edge, Color(1.0, 0.45, 0.3, pulse), 3.0))
	var grow := func(value: float):
		fill[0] = value
		node.queue_redraw()
	var burst := func():
		var owner: Monster = ref.get_ref()
		if not posthumous and (owner == null or owner.dead):
			return
		# Sem `impact` a marca e so o aviso (o dano vem depois).
		if not impact.is_valid():
			return
		impact.call()
		if player.state != Player.State.DEAD and shape.hit.call(player.pos) and (pierce or not player.airborne()) and on_strike.is_valid():
			on_strike.call(raw, kind, who, pierce)
	var tween := node.create_tween()
	tween.tween_method(grow, 0.0, 1.0, seconds)
	tween.tween_callback(burst)
	tween.tween_property(node, "modulate:a", 0.0, 0.25)
	tween.tween_callback(node.queue_free)


## O circulo verde do lugar seguro, com um facho para achar de longe.
func _haven(at: Vector3, radius: float, seconds: float) -> void:
	var node := _ground_node(at)
	node.z_index = 3
	node.material = Iso.additive()
	var age := [0.0]
	node.draw.connect(func():
		var pulse := 0.65 + 0.35 * sin(age[0] * seconds * 9.0)
		var ring := _arc(radius, 0.0, TAU, 40, true)
		node.draw_colored_polygon(_arc(radius, 0.0, TAU, 40, false), Color(SAFE, 0.2 * pulse))
		node.draw_polyline(ring, Color(SAFE, pulse), 3.0)
		node.draw_rect(Rect2(-5, -90, 10, 90), Color(SAFE, 0.16 * pulse))
		node.draw_rect(Rect2(-1, -90, 2, 90), Color(SAFE, 0.6 * pulse)))
	var run := func(value: float):
		age[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(run, 0.0, 1.0, seconds)
	tween.tween_callback(node.queue_free)


## Chao que continua ferindo quem pisa.
func _pool(at: Vector3, radius: float, seconds: float, element: String, color: Color) -> void:
	var node := _ground_node(at)
	var raw := _raw(0.14)
	var next := [0.3]
	node.draw.connect(func():
		node.draw_colored_polygon(_arc(radius, 0.0, TAU, 40, false), Color(color, 0.28))
		node.draw_polyline(_arc(radius, 0.0, TAU, 40, true), Color(color, 0.8), 2.0))
	var tick := func(passed: float):
		if passed < next[0]:
			return
		next[0] = passed + 0.5
		if player.state != Player.State.DEAD and not player.airborne() and Iso.flat(player.pos, at) <= radius and on_strike.is_valid():
			on_strike.call(raw, element, "Chão envenenado" if element == "maldito" else "Chão em chamas", false)
	var tween := node.create_tween()
	tween.tween_method(tick, 0.0, seconds, seconds)
	tween.tween_property(node, "modulate:a", 0.0, 0.4)
	tween.tween_callback(node.queue_free)


func _beams(m: Monster, origin: Vector3, arms: int, start: float, speed: float, seconds: float, raw: int) -> void:
	var ref: WeakRef = weakref(m)
	var element: String = m.info.element
	var who: String = m.info.name
	var color := Campaign.boss_color(who)
	var node := _ground_node(origin)
	node.z_index = 3
	node.material = Iso.additive()
	var angle := [start]
	var next := [0.0]
	node.draw.connect(func():
		for i in arms:
			var end := Iso.to_screen(_dir(angle[0] + TAU * i / arms) * 12.0)
			node.draw_line(Vector2.ZERO, end, Color(color, 0.3), 24.0)
			node.draw_line(Vector2.ZERO, end, Color(color, 0.75), 10.0)
			node.draw_line(Vector2.ZERO, end, Color(1, 1, 1, 0.9), 3.0))
	var turn := func(passed: float):
		var owner: Monster = ref.get_ref()
		node.visible = owner != null and not owner.dead
		if not node.visible:
			return
		angle[0] = start + speed * passed
		node.queue_redraw()
		if passed < next[0] or player.state == Player.State.DEAD or player.airborne() or player.state == Player.State.DASH:
			return
		var d := Vector3(player.pos.x - origin.x, 0, player.pos.z - origin.z)
		for i in arms:
			var dir := _dir(angle[0] + TAU * i / arms)
			if d.dot(dir) > 0.0 and d.length() <= 12.0 and absf(d.dot(Vector3(-dir.z, 0, dir.x))) <= 0.55:
				next[0] = passed + 0.8
				if on_strike.is_valid():
					on_strike.call(raw, element, who, false)
				return
	var tween := node.create_tween()
	tween.tween_method(turn, 0.0, seconds, seconds)
	tween.tween_callback(node.queue_free)


## A pedra voando em arco ate a marca.
func _rock(from: Vector3, to: Vector3, seconds: float) -> void:
	var node := Node2D.new()
	node.z_index = 6
	var shape := PackedVector2Array([Vector2(-9, -3), Vector2(-4, -9), Vector2(5, -8), Vector2(10, -1), Vector2(6, 8), Vector2(-4, 9)])
	node.draw.connect(func():
		node.draw_colored_polygon(shape, Color(0.42, 0.36, 0.3))
		node.draw_colored_polygon(PackedVector2Array([Vector2(-4, -9), Vector2(5, -8), Vector2(1, -1), Vector2(-9, -3)]), Color(0.58, 0.51, 0.43))
		var edge := shape.duplicate()
		edge.append(shape[0])
		node.draw_polyline(edge, Color(0.13, 0.1, 0.08), 2.0))
	node.position = Iso.to_screen(from + Vector3.UP * 2.0)
	world.add_child(node)
	var fly := func(t: float):
		var at := (from + Vector3.UP * 2.0).lerp(to, t)
		at.y += 4.0 * 2.2 * t * (1.0 - t)
		node.position = Iso.to_screen(at)
		node.rotation = t * 9.0
	var tween := node.create_tween()
	tween.tween_method(fly, 0.0, 1.0, seconds)
	tween.tween_callback(node.queue_free)


## O estouro de cada tipo. Os outros jogadores tem os proprios avisos: nada e repetido para eles.
func _boom(style: String, at: Vector3, radius: float) -> void:
	fx.hush(true)
	match style:
		"fogo":
			fx.explosion(at, radius, Color(1.0, 0.45, 0.1))
		"gelo":
			fx.frost_nova(at, radius)
		"raio":
			fx.lightning(at + Vector3.UP * 9.0, at)
			fx.blast(at, radius, Color(0.62, 0.8, 1.0))
		"sagrado":
			fx.holy_burst(at, radius)
		"veneno":
			fx.splash(at, Color(0.45, 0.95, 0.25))
			fx.blast(at, radius, Color(0.45, 0.95, 0.25))
		"sombra":
			fx.blast(at, radius, Color(0.68, 0.38, 1.0))
		_:
			fx.blast(at, radius, RED)
			fx.slam(at, radius)
	fx.hush(false)


## Estouros enfileirados ao longo de uma linha.
func _spikes(from: Vector3, dir: Vector3, length: float) -> void:
	fx.hush(true)
	var along := 1.2
	while along < length:
		var at := from + dir * along
		if not world.blocks_shot(at + Vector3.UP):
			fx.spike(at)
			fx.dust(at, 8)
		along += 1.4
	fx.hush(false)


func _breath(from: Vector3, dir: Vector3, reach: float) -> void:
	fx.hush(true)
	fx.flame_arc(from, atan2(dir.x, dir.z), reach)
	for i in 3:
		fx.explosion(from + dir.rotated(Vector3.UP, (i - 1) * 0.45) * reach * 0.6, 1.6, Color(1.0, 0.45, 0.1))
	fx.hush(false)


## Chama `what(chefe)` daqui a `delay` segundos, se o chefe ainda estiver de pe. Respeita a pausa do jogo.
func _later(ref: WeakRef, delay: float, what: Callable) -> void:
	var run := func():
		var m: Monster = ref.get_ref()
		if m != null and not m.dead:
			what.call(m)
	if delay <= 0.0:
		run.call()
		return
	var node := Node.new()
	world.add_child(node)
	var tween := node.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(run)
	tween.tween_callback(node.queue_free)


func _ground_node(at: Vector3) -> Node2D:
	var node := Node2D.new()
	node.position = Iso.to_screen(at)
	node.z_index = -1
	world.add_child(node)
	return node


func _t(seconds: float) -> float:
	return seconds * lerpf(WARN_SCALE.x, WARN_SCALE.y, _hard)


func _raw(factor: float) -> int:
	return roundi((hero.max_life() + hero.max_es()) * lerpf(SHARE.x, SHARE.y, _hard) * factor * _might)


## O que mata na hora, com qualquer defesa.
func _kill() -> int:
	return roundi((hero.max_life() + hero.max_es()) * KILL)


func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _toward(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0, to.z - from.z)
	return d.normalized() if d.length() > 0.05 else Vector3(0, 0, 1)


func _near(at: Vector3, spread: float) -> Vector3:
	return world.free_spot(at + Vector3(randf_range(-spread, spread), 0, randf_range(-spread, spread)))


## Um ponto livre dentro da sala, para onde o chefe pode pular.
func _reach(m: Monster, point: Vector3) -> Vector3:
	var center := _center(m)
	return world.free_spot(center + (point - center).limit_length(_radius() - 1.2))


# ----------------------------------------------------------------------- elites

## Auras e raios dos elites.
func _elites(delta: float) -> void:
	_aura_wait -= delta
	var pulse := _aura_wait <= 0.0
	if pulse:
		_aura_wait = AURA_TICK
	for monster in bestiary.monsters:
		if not is_instance_valid(monster) or monster.dead or monster.powers.is_empty():
			continue
		var distance := Iso.flat(monster.pos, player.pos)
		if distance > AGGRO:
			continue
		if pulse and not player.airborne() and distance <= Monster.AURA_RADIUS:
			for power in monster.powers:
				if Monster.AURAS.has(power) and on_strike.is_valid():
					on_strike.call(roundi(monster.info.damage.y * AURA_SHARE), Monster.AURAS[power][0], monster.info.name, false)
		if "tempestuoso" in monster.powers:
			var wait: float = _storm.get(monster, 1.5) - delta
			if wait <= 0.0:
				wait = STORM_EVERY
				_warn(monster, _circle(player.pos, 1.5), 1.1, monster.info.damage.y * 2, "raio", _boom.bind("terra", player.pos, 1.5))
			_storm[monster] = wait


## O elite explosivo estoura um instante depois de cair.
func fallen(monster: Monster) -> void:
	if "explosivo" in monster.powers:
		_warn(monster, _circle(monster.pos, 2.8), 1.2, monster.info.damage.y * 2, "fogo", _boom.bind("terra", monster.pos, 2.8), false, true)
