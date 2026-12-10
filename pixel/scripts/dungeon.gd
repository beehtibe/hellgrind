class_name Dungeon
extends RefCounted
## Um lugar da jornada (mapa ou DG), sorteado a partir de uma semente: a mesma semente
## monta sempre o mesmo lugar, entao o F5 nao perde nada. O que cada lugar tem esta em Campaign.
## So gera dados; quem desenha e o World, quem poe os bichos e o Bestiary.

const ORIGIN := Vector2(400.0, -30.0)     # longe da vila, no mesmo mundo
const SIZE := Vector2(150.0, 84.0)
const SPLIT := 380.0                      # a partir deste x, e dentro de um mapa
const CELL := 0.25
const ARENA_RADIUS := 9.0                 # a sala do chefe, fechada pela barreira (BossArena)
const OPEN_GAP := 2.0                     # vao minimo entre dois obstaculos soltos (o heroi tem 0,64 de largura)
const SET_GAP := 1.0                      # e entre as pecas de um conjunto arrumado (fileiras, covas)
const LINE_CLEAR := 2.2                   # faixa sem obstaculo de cada lado do meio do corredor
const WALL_CLEAR := 1.2                   # vao entre um obstaculo e a beirada do chao

## objeto -> [folga do obstaculo (0 = da para pisar), quantos desenhos, fica transparente na frente]
const OBJECTS := {
	"rocha": [0.7, 6, false], "estatua": [0.72, 1, true], "lapide": [0.28, 4, false], "seca": [0.3, 2, true],
	"toco": [0.4, 2, false], "arbusto": [0.38, 4, false], "ossada": [0.0, 3, false], "samambaia": [0.0, 3, false],
	"arvore": [0.0, 4, true], "seixo": [0.0, 4, false], "vila/anjo": [0.6, 1, true],
	"cristal": [0.42, 3, false], "gelo": [0.45, 3, false], "magma": [0.5, 3, false], "cogumelo": [0.0, 3, false],
	# As marcas de cada mapa (ferramentas/enfeites_mapas.py).
	"cruz": [0.35, 3, false], "cova": [0.8, 3, false], "raizes": [0.5, 3, false], "floresazuis": [0.0, 3, false],
	"taboa": [0.35, 3, false], "poca": [0.0, 3, false], "costela": [0.6, 3, true], "cranio": [0.5, 3, false],
	"coluna": [0.45, 3, true], "entulho": [0.0, 3, false], "tocaqueimada": [0.35, 3, true], "cinzas": [0.0, 3, false],
	"pinheiro": [0.35, 3, true], "neve": [0.0, 3, false], "vagonete": [0.6, 3, false], "trilho": [0.0, 3, false],
	"estandarte": [0.25, 3, true], "barricada": [0.55, 3, false], "pilhacranios": [0.5, 3, false], "velas": [0.0, 3, false],
	"menir": [0.45, 3, true], "fenda": [0.0, 3, false], "arvorechamas": [0.3, 3, true], "brasas": [0.0, 3, false],
	"casulo": [0.45, 3, false], "ovos": [0.0, 3, false], "totem": [0.3, 3, true], "presas": [0.6, 3, false],
	"arcoespinhos": [0.55, 3, true], "rosas": [0.0, 3, false], "gancho": [0.4, 3, true], "pocasangue": [0.0, 3, false],
	"prismaalto": [0.3, 3, true], "cacos": [0.0, 3, false], "engrenagem": [0.55, 3, false], "espadas": [0.35, 3, false],
	"pararaios": [0.35, 3, true], "runas": [0.0, 3, false], "candelabro": [0.3, 3, true], "penas": [0.0, 3, false],
}
## Obstaculos baixos: barram quem anda, mas flechas e disparos passam por cima.
const LOW := ["rocha", "lapide", "toco", "arbusto", "cristal", "gelo", "magma", "cruz", "raizes", "taboa", "costela",
		"cranio", "coluna", "tocaqueimada", "pinheiro", "vagonete", "estandarte", "barricada", "pilhacranios", "menir",
		"arvorechamas", "casulo", "totem", "presas", "arcoespinhos", "gancho", "prismaalto", "engrenagem", "espadas",
		"pararaios", "candelabro", "cova"]

## O que so aquele mapa (e a DG dele) tem: [peca grande, enfeite de chao, cor da luz de algumas pecas grandes ou null].
const SIGNATURE := {
	"cemiterio": ["cruz", "cova", null],
	"bosque": ["raizes", "floresazuis", null],
	"pantano": ["taboa", "poca", null],
	"ermo": ["costela", "cranio", null],
	"ruinas": ["coluna", "entulho", null],
	"vale": ["tocaqueimada", "cinzas", Color(1.0, 0.45, 0.15)],
	"geleira": ["pinheiro", "neve", null],
	"minas": ["vagonete", "trilho", Color(1.0, 0.75, 0.3)],
	"fortaleza": ["estandarte", "barricada", null],
	"trono": ["pilhacranios", "velas", Color(1.0, 0.6, 0.25)],
	"charneca": ["menir", "fenda", Color(0.35, 1.0, 0.75)],
	"queimada": ["arvorechamas", "brasas", Color(1.0, 0.5, 0.1)],
	"brejo": ["casulo", "ovos", Color(0.55, 1.0, 0.2)],
	"tundra": ["totem", "presas", Color(0.4, 0.85, 1.0)],
	"penumbra": ["arcoespinhos", "rosas", Color(0.7, 0.35, 1.0)],
	"matadouro": ["gancho", "pocasangue", null],
	"prismas": ["prismaalto", "cacos", Color(0.5, 0.9, 1.0)],
	"ferrugem": ["engrenagem", "espadas", null],
	"penhascos": ["pararaios", "runas", Color(0.35, 0.6, 1.0)],
	"ascensao": ["candelabro", "penas", Color(1.0, 0.82, 0.35)],
	"mundial": ["coluna", "runas", Color(0.5, 1.0, 0.3)],
}

const GRAVES := 12            # covas abertas num mapa do tamanho do inicial (vezes a escala)
const GRAVES_APART := 9.0     # distancia minima entre duas

const HUGE := ["colosso", "golem", "automato", "carniceiro"]

## Arena do Chefe Mundial: um caminho curto da chegada ate um circulo grande.
const WORLD_START := Vector2(9.0, 42.0)
const WORLD_ROAD := 16.0
const WORLD_ARENA := 31.0      # o dobro da primeira: cabem 10 ou mais herois

static var current := {}                  # o lugar montado, para o nome e o nivel de cada ponto

var id := ""
var spec: Dictionary
var interior := false                     # DG: paredes de pedra e breu em volta
var seed_value := 0
var theme: Dictionary
var length := SIZE.x                      # as DGs usam so parte da largura
var scale_up := SIZE.x * SIZE.y / (96.0 * 60.0)   # quantas vezes o mapa e maior que o do inicio do jogo
var columns := int(SIZE.x / CELL)
var rows := int(SIZE.y / CELL)
var floor_cells := PackedByteArray()      # 1 = chao
var path_cells := PackedByteArray()       # 1 = estradinha principal
var props: Array = []                     # {"s", "x", "z", "some"}
var circles: Array = []                   # [centro, raio] dos obstaculos
var lights: Array = []                    # {"at", "color", "radius", "energy", "flicker"}
var packs: Array = []                     # {"at", "kinds", "leader", "boss"}
var gates: Array = []                     # passagens: {"kind": "volta"|"avanco"|"dg"|"saida", "at"}
var arrivals := {}                        # "entrada", "fim", "dg", "waypoint" -> onde o heroi aparece
var waypoint := Vector3.INF               # mapas e DGs tem
var waypoint_end := Vector3.INF           # a segunda pedra, no fim do mapa (so os mapas)
var chest := Vector3.INF                  # so as DGs tem: o bau do chefe
var tufts: Array = []                     # [qual desenho, x, z, virado]
var arrival := Vector3.ZERO
var boss_slot := -1                       # numero do chefe da DG
var arena := Vector3.INF                  # so as DGs tem: o meio da sala do chefe
var arena_radius := ARENA_RADIUS          # o Chefe Mundial tem uma arena maior, e sem barreira
var world_boss := false                   # a arena do Chefe Mundial (Campaign.AREAS.mundial)
var dead := {}                            # numero do bicho -> true
var sites: Array = []                     # clareiras, da entrada para o fim: onde ficam as etapas das missoes
var seen := PackedByteArray()             # mapa ja descoberto

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _lines: Array = []                    # [a, b, raio] dos corredores (coordenadas locais)
var _road: Array = []                     # pontos do caminho principal
var _spots: Array = []                    # [centro, raio, e ponta de desvio]
var _keep: Array = []                     # pontos que obstaculo nenhum pode tapar


static func area() -> Rect2:
	return Rect2(ORIGIN, SIZE)


## [x inicial, nivel, nome] de um ponto do lugar montado: a metade do fim e um nivel mais forte.
static func zone(at: Vector3) -> Array:
	if current.is_empty():
		return [ORIGIN.x, 1, ""]
	var deep := 1 if at.x - ORIGIN.x > current.length * 0.55 and not current.get("world", false) else 0
	return [ORIGIN.x, current.level + deep, current.name]


func _init(from_seed: int, place := "cemiterio") -> void:
	id = place
	spec = Campaign.AREAS[place]
	interior = Campaign.is_dg(place)
	world_boss = spec.get("world", false)
	theme = spec.theme
	length = SIZE.x * (0.72 if interior else 1.0)
	if world_boss:
		length = WORLD_START.x + WORLD_ROAD + WORLD_ARENA * 2.0 + 4.0
		arena_radius = WORLD_ARENA - 2.5
	seed_value = from_seed
	_rng.seed = from_seed
	_noise.seed = from_seed & 0x7FFFFFFF
	_noise.frequency = 0.22
	current = {"id": place, "level": Progress.scaled_level(Campaign.level_of(place)), "name": spec.name, "length": length, "world": world_boss}
	floor_cells.resize(columns * rows)
	path_cells.resize(columns * rows)
	if world_boss:
		_arena_layout()
	else:
		_layout()
	_dig()
	if world_boss:
		_arena_features()
	else:
		_features()
	_furnish()
	_surround()
	_grow()
	_populate()


## A passagem daquele tipo (null se o lugar nao tem).
func gate_of(kind: String) -> Variant:
	for gate in gates:
		if gate.kind == kind:
			return gate
	return null


static func _world(p: Vector2) -> Vector3:
	return Vector3(ORIGIN.x + p.x, 0, ORIGIN.y + p.y)


# --------------------------------------------------------------------- tracado

## Um caminho que serpenteia da entrada ao trono, com desvios para cima e para baixo.
func _layout() -> void:
	var at := Vector2(9.0, _rng.randf_range(20.0, SIZE.y - 20.0))
	_road = [at]
	while at.x < length - 24.0:
		var next := Vector2(at.x + _rng.randf_range(8.5, 11.5), clampf(at.y + _rng.randf_range(-15.0, 15.0), 11.0, SIZE.y - 11.0))
		_lines.append([at, next, _rng.randf_range(3.9, 4.7)])
		_road.append(next)
		at = next
	var throne := Vector2(length - 12.0, clampf(at.y + _rng.randf_range(-10.0, 10.0), 13.0, SIZE.y - 13.0))
	_lines.append([at, throne, 4.4])
	_road.append(throne)
	for i in _road.size():
		var radius := _rng.randf_range(4.0, 6.0)
		if i == 0:
			radius = 5.5
		elif i == _road.size() - 1:
			radius = 9.5
		_spots.append([_road[i], radius, false])
	var roots := range(1, _road.size() - 1)
	var count := (_rng.randi_range(3, 4) if interior else _rng.randi_range(4, 6)) * 3 / 2
	for k in count:
		var root: Vector2 = _road[roots[(k * 3 + _rng.randi() % 2) % roots.size()]]
		var down := 1.0 if root.y < SIZE.y * 0.5 else -1.0
		if k % 2 == 1:
			down = -down
		var end := Vector2(clampf(root.x + _rng.randf_range(-7.0, 7.0), 8.0, length - 9.0),
				clampf(root.y + down * _rng.randf_range(12.0, 19.0), 8.0, SIZE.y - 8.0))
		if end.distance_to(root) < 8.0:
			continue
		var middle := (root + end) * 0.5 + Vector2(_rng.randf_range(-4.0, 4.0), 0)
		_lines.append([root, middle, _rng.randf_range(3.5, 4.1)])
		_lines.append([middle, end, _rng.randf_range(3.5, 4.1)])
		_spots.append([end, _rng.randf_range(4.5, 6.5), true])


## Chefe Mundial: a chegada, um corredor e a arena redonda.
func _arena_layout() -> void:
	var start := WORLD_START
	var center := start + Vector2(WORLD_ROAD + WORLD_ARENA, 0)
	_road = [start, start + Vector2(WORLD_ROAD * 0.5, 0), center]
	_lines.append([start, center, 4.6])
	_spots.append([start, 5.5, false])
	_spots.append([start + Vector2(WORLD_ROAD * 0.5, 0), 4.5, false])
	_spots.append([center, WORLD_ARENA, false])


func _arena_features() -> void:
	var start: Vector2 = _road[0]
	arrival = _world(start + Vector2(0.6, 0))
	arrivals = {"entrada": arrival}
	_gate("saida", _world(start + Vector2(-2.6, 0)), "")       # o vortice verde de volta para a vila
	arena = _world(_road[-1])
	chest = arena + Vector3(-4.5, 0, 1.5)
	circles.append([Vector2(chest.x, chest.z), 0.6])
	_keep += [arena, chest, chest + Vector3(-1.2, 0, 0)]
	# Colunas de pe em volta da arena, com fogo verde.
	for i in 20:
		var way := Vector2.RIGHT.rotated(TAU * (i + 0.5) / 20.0)
		var p: Vector2 = _road[-1] + way * (WORLD_ARENA - 1.6)
		if absf(way.angle_to(Vector2.LEFT)) < 0.25:
			continue                    # a boca do corredor fica livre
		_put("coluna", p, true, i % 3)
		if i % 2 == 0:
			lights.append({"at": _world(p), "color": theme.flame, "radius": 5.0, "energy": 0.9, "flicker": true})


## Abre o chao em volta dos corredores e das clareiras, com a beirada irregular.
func _dig() -> void:
	for line in _lines:
		for i in _brush(line[0], line[1], line[2], 0.8):
			floor_cells[i] = 1
	for spot in _spots:
		for i in _brush(spot[0], spot[0], spot[1], 1.4):
			floor_cells[i] = 1
	for k in _road.size() - 1:
		for i in _brush(_road[k], _road[k + 1], 0.95, 0.5):
			path_cells[i] = 1


## Numeros das celulas a ate `radius` do trecho a-b.
func _brush(a: Vector2, b: Vector2, radius: float, rough: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(radius + rough)
	for y in range(maxi(int(box.position.y / CELL), 2), mini(int(box.end.y / CELL) + 1, rows - 2)):
		for x in range(maxi(int(box.position.x / CELL), 2), mini(int(box.end.x / CELL) + 1, columns - 2)):
			var p := Vector2(x + 0.5, y + 0.5) * CELL
			var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
			if distance + _noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * rough * 1.6 < radius:
				found.append(y * columns + x)
	return found


# ---------------------------------------------------------------------- chao

func _floor_local(x: float, y: float) -> bool:
	var cx := floori(x / CELL)
	var cy := floori(y / CELL)
	return cx >= 0 and cy >= 0 and cx < columns and cy < rows and floor_cells[cy * columns + cx] == 1


## Ponto do mundo e chao da instancia?
func floor_at(x: float, z: float) -> bool:
	return _floor_local(x - ORIGIN.x, z - ORIGIN.y)


## Um corpo de raio `r` cabe no chao aqui?
func floor_free(x: float, z: float, r: float) -> bool:
	var lx := x - ORIGIN.x
	var ly := z - ORIGIN.y
	var d := r * 0.72
	return _floor_local(lx, ly) and _floor_local(lx - r, ly) and _floor_local(lx + r, ly) and _floor_local(lx, ly - r) \
			and _floor_local(lx, ly + r) and _floor_local(lx - d, ly - d) and _floor_local(lx + d, ly - d) \
			and _floor_local(lx - d, ly + d) and _floor_local(lx + d, ly + d)


## Distancia ate o meio do corredor mais proximo: obstaculo nenhum fecha a passagem.
func _from_lines(p: Vector2) -> float:
	var best := INF
	for line in _lines:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[0], line[1])))
	return best


# -------------------------------------------------------------------- objetos

func _put(kind: String, p: Vector2, blocks := true, drawing := -1) -> void:
	var info: Array = OBJECTS[kind]
	var number: int = _rng.randi() % info[1]
	if drawing >= 0:
		number = drawing
	if kind == "arbusto":
		number += 2 if not blocks else 1
	var name := kind if info[1] == 1 else "%s%d" % [kind, number]
	var at := _world(p)
	props.append({"s": name, "x": snappedf(at.x, 0.01), "z": snappedf(at.z, 0.01), "some": info[2]})
	if blocks and info[0] > 0.0:
		circles.append([Vector2(at.x, at.z), info[0], kind in LOW])


func _weighted(table: Dictionary) -> String:
	var total := 0
	for key in table:
		total += table[key]
	var roll := _rng.randi() % total
	for key in table:
		roll -= table[key]
		if roll < 0:
			return key
	return table.keys()[0]


## Cabe um obstaculo de raio `r` aqui sem atrapalhar?
func _room_for(p: Vector2, r: float, gap := OPEN_GAP) -> bool:
	if not _floor_local(p.x, p.y) or _from_lines(p) < r + LINE_CLEAR:
		return false
	var at := _world(p)
	if not floor_free(at.x, at.z, r + WALL_CLEAR):
		return false
	for point in _keep:
		if Iso.flat(point, at) < 3.2:
			return false
	return circles.all(func(c): return c[0].distance_to(Vector2(at.x, at.z)) > c[1] + r + gap)


## Passagens, waypoint e bau, nos lugares fixos do tracado.
func _features() -> void:
	var start: Vector2 = _road[0]
	var finish: Vector2 = _road[-1]
	arrival = _world(start + Vector2(-0.6, 0))
	arrivals = {"entrada": arrival}
	if interior:
		_gate("saida", _world(start + Vector2(-2.6, 0)), "")   # o World poe o vortice
		waypoint = _world(start + Vector2(1.2, 2.2))          # perto o bastante para despertar ao passar
		_keep.append(waypoint)
		arrivals["waypoint"] = waypoint + Vector3(0, 0, 0.7)
		chest = _world(finish + Vector2(5.8, 0))
		circles.append([Vector2(chest.x, chest.z), 0.6])
		_keep += [chest, chest + Vector3(-1.2, 0, 0)]
	else:
		_gate("volta", _world(start + Vector2(-2.8, 0)), "vila/portao_ferro")
		waypoint = _world(start + Vector2(1.8, 2.8))
		_keep.append(waypoint)
		arrivals["waypoint"] = waypoint + Vector3(0, 0, 0.7)
		waypoint_end = _world(finish + Vector2(2.6, 3.0))
		_keep.append(waypoint_end)
		arrivals["waypoint_fim"] = waypoint_end + Vector3(0, 0, 0.7)
		# A entrada da DG fica na ponta do desvio mais distante; no trono, no proprio fim.
		var door := finish + Vector2(2.0, -2.0)
		if Campaign.next_of(id) != "":
			var farthest := -1.0
			for spot in _spots:
				if spot[2] and spot[0].distance_to(start) > farthest:
					farthest = spot[0].distance_to(start)
					door = spot[0] + Vector2(0, -1.0)
			_gate("avanco", _world(finish + Vector2(6.6, 0)), "vila/portao_ferro")
			arrivals["fim"] = _world(finish + Vector2(4.8, 0))
		var at := _world(door)
		_gate("dg", at + Vector3(0, 0, 0.5), "vila/cripta")
		circles.append([Vector2(at.x, at.z - 0.9), 1.25])
		arrivals["dg"] = at + Vector3(0, 0, 2.0)
		_keep += [at, arrivals.dg]


func _gate(kind: String, at: Vector3, sprite: String) -> void:
	gates.append({"kind": kind, "at": at})
	_keep += [at, at + Vector3(1.4, 0, 0), at + Vector3(-1.4, 0, 0)]
	# O desenho da cripta apoia um pouco atras do ponto da porta.
	var back := 0.5 if kind == "dg" else 0.0
	if sprite != "":
		props.append({"s": sprite, "x": at.x, "z": at.z - back, "some": true})
	var color := Color(0.35, 1.0, 0.55) if kind == "saida" else Color(1.0, 0.66, 0.3)
	lights.append({"at": at, "color": color, "radius": 4.5, "energy": 0.9, "flicker": true})


func _lamp(kind: String, p: Vector2, color: Color, radius: float, flicker: bool) -> void:
	var at := _world(p)
	props.append({"s": kind, "x": at.x, "z": at.z, "some": false})
	circles.append([Vector2(at.x, at.z), 0.3 if flicker else 0.16])
	lights.append({"at": at, "color": color, "radius": radius, "energy": 0.9, "flicker": flicker})


## As marcas do mapa, antes do resto para pegarem os melhores lugares: beirando o caminho e soltas pelo chao.
func _signature() -> void:
	var marks: Array = SIGNATURE[spec.get("map", id)]
	var big: String = marks[0]
	var small: String = marks[1]
	var radius: float = OBJECTS[big][0]
	var lit := 0
	# Ao longo do caminho, para quem passa sempre ver.
	for i in _road.size() - 1:
		var along: Vector2 = (_road[i + 1] - _road[i]).normalized()
		for k in 6:
			var p: Vector2 = _road[i].lerp(_road[i + 1], _rng.randf()) + along.orthogonal() * (1.0 if k % 2 == 0 else -1.0) * _rng.randf_range(2.9, 4.4)
			if k < 3:
				if _room_for(p, radius):
					_put(big, p)
					lit = _glow(p, marks[2], lit)
			elif small != "cova" and _floor_local(p.x, p.y):
				_put(small, p, false)
	# E espalhadas pelas clareiras e desvios.
	var share := scale_up * (0.6 if interior else 1.0)
	for entry in [[big, int(35 * share)], [small, 0 if small == "cova" else int(65 * share)]]:
		var placed := 0
		for attempt in entry[1] * 20:
			if placed >= entry[1]:
				break
			var p := Vector2(_rng.randf_range(2.0, length - 2.0), _rng.randf_range(2.0, SIZE.y - 2.0))
			if entry[0] == small:
				if _floor_local(p.x, p.y):
					_put(small, p, false)
					placed += 1
			elif _room_for(p, radius):
				_put(big, p)
				lit = _glow(p, marks[2], lit)
				placed += 1


	if small == "cova":
		_graves(int(GRAVES * share))


## Cova e um buraco grande: poucas, longe umas das outras e sem dar para pisar.
func _graves(wanted: int) -> void:
	var placed: Array = []
	for attempt in wanted * 400:
		if placed.size() >= wanted:
			break
		var p := Vector2(_rng.randf_range(2.0, length - 2.0), _rng.randf_range(2.0, SIZE.y - 2.0))
		if _room_for(p, OBJECTS.cova[0]) and placed.all(func(other): return other.distance_to(p) > GRAVES_APART):
			_put("cova", p)
			placed.append(p)


## Uma em cada quatro pecas que brilham acende o chao em volta (poucas luzes, para nao pesar).
func _glow(p: Vector2, color: Variant, count: int) -> int:
	if color != null and count % 4 == 0:
		lights.append({"at": _world(p), "color": color, "radius": 3.0, "energy": 0.7, "flicker": false})
	return count + 1


func _furnish() -> void:
	# Lampioes marcam o caminho principal; nas DGs, braseiros da cor do lugar.
	for i in range(0, _road.size() - 1, 1 if interior else 2):
		var p: Vector2 = _road[i] + Vector2(0.5, -3.3)
		if _floor_local(p.x, p.y) and _keep.all(func(k): return Iso.flat(k, _world(p)) > 1.6):
			if interior:
				_lamp("braseiro", p, theme.flame, 5.5, true)
			else:
				_lamp("lampiao", p, Color("ffab52"), 5.5, false)
	# Braseiros cercam o fim do caminho.
	var finish: Vector2 = _road[-1]
	for offset in [Vector2(-3.5, -4.5), Vector2(-3.5, 4.5), Vector2(3.5, -4.5), Vector2(3.5, 4.5)]:
		_lamp("braseiro", finish + offset, theme.get("flame", Color("7dffa0")), 5.0, true)
	if world_boss:
		# A arena fica limpa para a luta: so runas e ossos no chao (da para pisar).
		for attempt in 900:
			var p: Vector2 = _road[-1] + Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(2.0, WORLD_ARENA - 1.0)
			if _floor_local(p.x, p.y):
				_put("runas" if attempt % 3 else "ossada", p, false)
		return
	if theme.get("clean", false):
		_cemetery()
		return
	_signature()
	# Fileiras de lapides em algumas clareiras.
	var yards := 0
	for spot in _spots.slice(1, _spots.size()):
		if yards >= theme.rows or not spot[2] and _rng.randf() < 0.6:
			continue
		yards += 1
		for i in range(-2, 3):
			for k in range(-1, 2):
				var p: Vector2 = spot[0] + Vector2(i * 2.4 + _rng.randf_range(-0.15, 0.15), k * 2.6 + _rng.randf_range(-0.2, 0.2))
				if _rng.randf() < 0.75 and _room_for(p, 0.28, SET_GAP):
					_put("lapide", p)
	# O resto, solto pelo chao.
	var placed := 0
	for attempt in int(2600 * scale_up):
		if placed >= int((110 if interior else 170) * scale_up * (0.8 if interior else 1.0)):
			break
		var p := Vector2(_rng.randf_range(2.0, length - 2.0), _rng.randf_range(2.0, SIZE.y - 2.0))
		var kind := _weighted(theme.inside)
		var radius: float = OBJECTS[kind][0]
		if radius == 0.0:
			if _floor_local(p.x, p.y):
				_put(kind, p, false)
				placed += 1
		elif _room_for(p, radius):
			_put(kind, p)
			placed += 1


# ------------------------------------------------------------------ cemiterio

## Decoracao arrumada em vez de sorteada solta: cruzes beirando a estrada, um conjunto por
## clareira (jazigos, monumento ou covas) e o meio livre para lutar.
func _cemetery() -> void:
	for i in _road.size() - 1:
		var side := 1.0 if i % 2 == 0 else -1.0
		var along: Vector2 = (_road[i + 1] - _road[i]).normalized()
		var placed := false
		for try_at in [[0.5, side], [0.5, -side], [0.3, side], [0.7, -side]]:
			var p: Vector2 = _road[i].lerp(_road[i + 1], try_at[0]) + along.orthogonal() * try_at[1] * 3.2
			if not placed and _room_for(p, OBJECTS.cruz[0]):
				_put("cruz", p)
				placed = true
	var yard := 0
	for n in range(1, _spots.size()):
		if n == _road.size() - 1:
			continue
		var middle: Vector2 = _spots[n][0]
		var reach: float = _spots[n][1]
		match yard % 3:
			0: _plot(_corner(middle, reach, [Vector2(-3.6, -1.2), Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(3.6, -1.2),
					Vector2(-3.6, 1.2), Vector2(-1.2, 1.2), Vector2(1.2, 1.2), Vector2(3.6, 1.2)], 0.28))
			1: _monument(_corner(middle, reach, [Vector2.ZERO, Vector2(-2.3, 0.4), Vector2(2.3, 0.4)], 0.65))
			2: _open_graves(_corner(middle, reach, [Vector2(-1.8, 0.6), Vector2(1.8, 0.6)], 0.8))
		yard += 1
	# Poucos ossos, so junto da beirada.
	var wanted := int(22 * scale_up)
	var placed := 0
	for attempt in wanted * 60:
		if placed >= wanted:
			break
		var p := Vector2(_rng.randf_range(2.0, length - 2.0), _rng.randf_range(2.0, SIZE.y - 2.0))
		var at := _world(p)
		if floor_free(at.x, at.z, 0.8) and not floor_free(at.x, at.z, 2.4) and _from_lines(p) > 1.6:
			_put("ossada", p, false)
			placed += 1


## O canto da clareira onde cabem mais pecas do conjunto; no empate, o mais alto (nada tapa quem anda).
func _corner(middle: Vector2, reach: float, pieces: Array, radius: float) -> Vector2:
	var best := middle
	var most := -1
	for far in [0.5, 0.7, 0.3]:
		for turn in [0.0, -0.8, 0.8, -1.6, 1.6, -2.4, 2.4, PI]:
			var head: Vector2 = middle + Vector2.UP.rotated(turn) * reach * far
			# Longe de lampiao e braseiro, para nao ficar um poste no meio do conjunto.
			var fit := pieces.filter(func(piece): return _room_for(head + piece, radius, SET_GAP) and lights.all(func(light): return Iso.flat(light.at, _world(head + piece)) > 2.0)).size()
			if fit > most:
				most = fit
				best = head
	return best


## Duas fileiras de lapides iguais, bem alinhadas.
func _plot(head: Vector2) -> void:
	var drawing := _rng.randi() % 3      # a quarta, quebrada, parece entulho em fileira
	for row in 2:
		for column in 4:
			var p := head + Vector2((column - 1.5) * 2.4, (row - 0.5) * 2.4)
			if _room_for(p, OBJECTS.lapide[0], SET_GAP):
				_put("lapide", p, true, drawing)


## Uma estatua com um par de cruzes de cada lado e uma luz fria.
func _monument(head: Vector2) -> void:
	var kind := "vila/anjo" if _rng.randf() < 0.5 else "estatua"
	if not _room_for(head, OBJECTS[kind][0], SET_GAP):
		return
	_put(kind, head)
	lights.append({"at": _world(head + Vector2(0, 0.8)), "color": Color(0.55, 0.65, 1.0), "radius": 3.5, "energy": 0.8, "flicker": false})
	for side in [-1.0, 1.0]:
		var p: Vector2 = head + Vector2(side * 2.3, 0.4)
		if _room_for(p, OBJECTS.lapide[0], SET_GAP):
			_put("lapide", p, true, 2)


## Duas covas abertas lado a lado, cada uma com a sua lapide na cabeceira.
func _open_graves(head: Vector2) -> void:
	for side in [-1.0, 1.0]:
		var p: Vector2 = head + Vector2(side * 1.8, 0.6)
		if _room_for(p, OBJECTS.cova[0], SET_GAP):
			_put("cova", p)
			var stone: Vector2 = p + Vector2(-0.3, -2.1)
			if _room_for(stone, OBJECTS.lapide[0], SET_GAP):
				_put("lapide", stone, true, 0)


## O desenho inteiro fica fora do chao? Apoiado em `p`, ocupa `half` para cada lado e sobe `up` metros.
func _clear_of_floor(p: Vector2, half: float, up: float) -> bool:
	var z := p.y - up
	while z <= p.y + 0.25:
		var x := p.x - half
		while x <= p.x + half + 0.01:
			if _floor_local(x, z):
				return false
			x += minf(0.5, half)
		z += 0.45
	return true


## Moldura do cemiterio: uma fileira de mato e pedra rente a beirada e arvores secas atras.
## Nada invade o chao, entao o que se ve livre e o que da para pisar.
func _frame() -> void:
	# [passo da grade, distancia entre vizinhos, folga ate a beirada, {tipo: peso}]
	for layer in [[0.45, 1.15, 0.6, {"arbusto": 11, "rocha": 1}], [0.9, 3.3, 2.6, {"seca": 6, "arbusto": 4, "rocha": 1}]]:
		var step: float = layer[0]
		var apart: float = layer[1]
		var slack: float = layer[2]
		var taken := {}
		var y := 0.7
		while y < SIZE.y:
			var x := 0.7
			while x < length + 2.0:
				var p := Vector2(x, y) + Vector2(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2))
				x += step
				if _floor_local(p.x, p.y):
					continue
				var kind := _weighted(layer[3])
				# [metade da largura, altura no chao] de cada desenho.
				var size: Vector2 = {"arbusto": Vector2(0.6, 1.8), "rocha": Vector2(1.0, 2.3), "seca": Vector2(0.8, 4.4)}[kind]
				# Longe de qualquer chao, ou perto demais: nao serve.
				if not _clear_of_floor(p, size.x, size.y) or _clear_of_floor(p, size.x + slack, size.y + slack):
					continue
				var cell := Vector2i((p / apart).floor())
				var crowded := false
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						for other: Vector2 in taken.get(cell + Vector2i(dx, dy), []):
							crowded = crowded or other.distance_to(p) < apart
				if crowded:
					continue
				if not taken.has(cell):
					taken[cell] = []
				taken[cell].append(p)
				_put(kind, p, false)
			y += step


## Mata, pedras e arvores em volta de tudo, onde o chao acaba.
func _surround() -> void:
	if theme.get("clean", false):
		_frame()
		return
	const STEP := 1.3
	var y := 0.7
	while y < SIZE.y:
		var x := 0.7
		while x < length + 2.0:
			var p := Vector2(x, y) + Vector2(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.45, 0.45))
			x += STEP
			if _floor_local(p.x, p.y):
				continue
			var near := _beside(p, 0.9)
			if not near and not (_beside(p, 2.1) and _rng.randf() < 0.75) and not (_beside(p, 3.8) and _rng.randf() < 0.3):
				continue
			var kind := _weighted(theme.edge)
			# Arvore alta logo abaixo do chao taparia quem anda ali: vira mato baixo.
			if kind in ["arvore", "seca"] and [1.2, 3.0, 4.8].any(func(up): return _floor_local(p.x, p.y - up) 					or _floor_local(p.x - 1.4, p.y - up) or _floor_local(p.x + 1.4, p.y - up)):
				kind = "arbusto"
			_put(kind, p, false)
		y += STEP


func _beside(p: Vector2, reach: float) -> bool:
	for i in 8:
		var q := p + Vector2.RIGHT.rotated(TAU * i / 8.0) * reach
		if _floor_local(q.x, q.y):
			return true
	return false


# --------------------------------------------------------------------- grama

## Tufos soltos (desenhados juntos pelo World) e moitas altas que o heroi atravessa.
func _grow() -> void:
	var wanted: int = theme.get("grass", 0)
	var tries := 0
	while tufts.size() < wanted and tries < wanted * 8:
		tries += 1
		var p := Vector2(_rng.randf_range(1.0, length), _rng.randf_range(1.0, SIZE.y - 1.0))
		var cell := Vector2i((p / CELL).floor())
		var i := cell.y * columns + cell.x
		if path_cells[i] == 1 or (floor_cells[i] == 0 and not _beside(p, 2.5)):
			continue
		# Em manchas: onde o ruido e alto a grama fecha.
		if _noise.get_noise_2d(p.x * 0.9 + 40.0, p.y * 0.9) < -0.12 and _rng.randf() < 0.8:
			continue
		var pick := _rng.randf()
		var which := 0 if pick < 0.62 else (2 if pick < 0.78 else (3 if pick < 0.88 else 1))
		var at := _world(p)
		tufts.append([which, at.x, at.z, _rng.randf() < 0.5])
	var tall: int = theme.get("tall", 0)
	var placed := 0
	for attempt in tall * 10:
		if placed >= tall:
			break
		var p := Vector2(_rng.randf_range(2.0, length - 2.0), _rng.randf_range(2.0, SIZE.y - 2.0))
		if _floor_local(p.x, p.y) and _from_lines(p) > 1.3:
			var at := _world(p)
			props.append({"s": "vila/grama1" if _rng.randf() < 0.7 else "vila/grama3", "x": at.x, "z": at.z, "some": false})
			placed += 1


# --------------------------------------------------------------------- bichos

func _populate() -> void:
	if world_boss:
		boss_slot = 0
		packs.append({"at": arena, "kinds": {spec.boss[0]: 1}, "leader": "", "boss": spec.boss[1]})
		return
	var places: Array = []
	for i in range(1, _spots.size()):
		if i != _road.size() - 1:
			places.append(_spots[i][0])
	# E alguns grupos no meio dos trechos do caminho.
	for i in _road.size() - 1:
		if _rng.randf() < (0.85 if interior else 0.65):
			places.append(_road[i].lerp(_road[i + 1], 0.5))
	# A posicao dentro do ato; no Ato 2 cada grupo ganha mais dois.
	var tier := Campaign.ORDER.find(spec.get("map", id)) % Campaign.PER_ACT
	for i in range(1, _spots.size()):
		if i != _road.size() - 1 and _spots[i][0].distance_to(_road[0]) >= 13.0:
			sites.append(_world(_spots[i][0]))
	sites.sort_custom(func(a, b): return a.x < b.x)
	var extra := (Campaign.act_of(id) - 1) * 2
	for place: Vector2 in places:
		if place.distance_to(_road[0]) < 13.0 or place.distance_to(_road[-1]) < 9.0:
			continue
		var deep := place.x > length * 0.5
		var races: Array = spec.races.duplicate()
		if deep or interior:
			races += spec.tough
		var kinds := {}
		var wanted := 4 + extra + tier * 2 / 3 + int(deep) + int(interior) + _rng.randi() % 4 + int(Progress.mode().get("crowd", 0))
		var chosen: Array = []
		for n in mini(_rng.randi_range(1, 3), races.size()):
			chosen.append(races.pop_at(_rng.randi() % races.size()))
		var total := 0
		while total < wanted:
			var kind: String = chosen[total % chosen.size()]
			# Os gigantes vem no maximo em dupla.
			if kind in HUGE and kinds.get(kind, 0) >= 2:
				var small: Array = spec.races.filter(func(r): return not r in HUGE)
				kind = small[0] if not small.is_empty() else "guerreiro"
			kinds[kind] = kinds.get(kind, 0) + 1
			total += 1
		var leader: String = chosen[0] if _rng.randf() < (0.65 if interior else 0.35) + 0.06 * Progress.difficulty else ""
		packs.append({"at": _world(place), "kinds": kinds, "leader": leader, "boss": ""})
	# No fim do caminho: o chefe da DG, ou a guarda do portao do mapa.
	var guard: String = spec.tough[-1]
	if interior:
		var kinds := {spec.boss[0]: 1}
		kinds[guard] = kinds.get(guard, 0) + 3 + tier / 2
		boss_slot = 0
		for pack in packs:
			for kind in pack.kinds:
				boss_slot += pack.kinds[kind]
		packs.append({"at": _world(_road[-1]), "kinds": kinds, "leader": "", "boss": spec.boss[1]})
		arena = _world(_road[-1])
	else:
		var kinds := {spec.races[0]: 4}
		kinds[guard] = kinds.get(guard, 0) + 2 + tier / 2
		packs.append({"at": _world(_road[-1] + Vector2(0, 1.0)), "kinds": kinds, "leader": guard, "boss": ""})
