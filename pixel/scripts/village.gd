class_name Village
extends RefCounted
## A vila: lugar seguro, sem bichos, onde fica o mercador. Chega-se pelo portal (tecla B).
## So gera dados; quem desenha e o World. As construcoes vem de assets/cenario/vila/.

const ORIGIN := Vector2(-308.0, -20.0)    # longe da masmorra, no mesmo mundo
const SIZE := Vector2(46.0, 40.0)
const SPLIT := -150.0                     # antes deste x, e dentro da vila
const CELL := 0.25
const FLOOR := Rect2(-305.0, -17.0, 40.0, 34.0)
const CENTER := Vector3(-285.0, 0, 0)

static var WELL := CENTER + Vector3(0.0, 0, 0.6)
static var FORGE := CENTER + Vector3(8.6, 0, 2.0)        # a bigorna, onde se forja armadura
const PORTAL := CENTER + Vector3(-14.0, 0, 2.0)     # o portal de volta
const ARRIVAL := PORTAL + Vector3(1.4, 0, 0.5)
static var STALL := CENTER + Vector3(7.5, 0, -5.0)
static var MERCHANT := CENTER + Vector3(6.9, 0, -3.6)    # na frente da barraca

static var WAYPOINT := CENTER + Vector3(0.6, 0, 6.0)
static var PRIESTESS := CENTER + Vector3(-5.5, 0, -3.0)
static var MASTER := CENTER + Vector3(-6.0, 0, 2.2)      # o mestre que desfaz habilidades
static var GATE := CENTER + Vector3(18.0, 0, -0.4)       # portao leste: comeco da jornada
static var GATE_ARRIVAL := GATE + Vector3(-1.8, 0, 0.3)
static var CHEST := CENTER + Vector3(2.0, 0, -6.5)
static var DUMMY := CENTER + Vector3(7.0, 0, 11.0)
const START := CENTER + Vector3(-2.0, 0, 4.0)       # onde a jornada comeca
static var MONUMENT := CENTER + Vector3(-5.5, 0, -11.0)  # onde se escolhe a dificuldade

const HOUSES := [Vector3(-13.0, 0, -9.0), Vector3(3.0, 0, -13.5), Vector3(12.0, 0, -9.5),
		Vector3(-12.5, 0, 12.5), Vector3(-5.0, 0, 14.0), Vector3(13.5, 0, 12.5)]
## O que o editor de mapa (F4) salva: casas, postes e enfeites. Sem o arquivo, vale o desenho abaixo.
const FILE := "res://mapas/vila.json"
const LAMPS := [Vector3(-3.4, 0, -2.8), Vector3(3.4, 0, 3.8), Vector3(-6.6, 0, 5.0), Vector3(-9.5, 0, -3.5), Vector3(6.0, 0, -8.0),
		Vector3(11.0, 0, 3.5), Vector3(14.5, 0, -3.0), Vector3(0.5, 0, 12.0), Vector3(-9.0, 0, 8.0)]
## Enfeites do desenho inicial, a partir do CENTER, todos fora das ruas.
const DECOR := {
	"vila/caixotes": [Vector3(10.4, 0, -5.4)],
	"vila/carroca": [Vector3(-11.0, 0, -5.4)],
	"vila/placa": [Vector3(14.8, 0, 1.8)],
	"vila/santuario": [Vector3(-10.4, 0, -12.6)],
	"vila/feno": [Vector3(16.4, 0, 9.4)],
	"vila/lenha": [Vector3(-16.4, 0, -7.4)],
	"vila/cestos": [Vector3(4.7, 0, -5.8)],
	"vila/cerca": [Vector3(-16.6, 0, 6.4), Vector3(-14.6, 0, 6.5), Vector3(9.0, 0, 10.6), Vector3(12.0, 0, 8.6)],
	"vila/flores": [Vector3(-2.6, 0, -7.8), Vector3(-8.2, 0, -6.6), Vector3(-9.4, 0, 4.6), Vector3(4.2, 0, 9.0), Vector3(-2.4, 0, 11.0), Vector3(12.8, 0, 6.2)],
	"vila/fogueira": [Vector3(-9.4, 0, 13.4)],
	"vila/bebedouro": [Vector3(9.2, 0, 13.4)],
	"vila/horta": [Vector3(-16.0, 0, 10.2)],
	"vila/varal": [Vector3(15.6, 0, -8.2)],
	"vila/mesa": [Vector3(6.6, 0, -12.6)],
	"vila/barril": [Vector3(11.8, 0, -4.8)],
}
## O que e unico na vila: o editor arrasta, mas nao apaga nem duplica. As luzes sao
## [de onde, cor, raio, forca, treme]; retangulos e circulos (o que barra) sao a partir da posicao.
const SPOTS := {
	"@WELL": {"n": "Poço", "s": "vila/poco", "home": Vector3(0.0, 0, 0.6), "shadow": 66, "circles": [[Vector2(0, -0.2), 0.95]]},
	"@STALL": {"n": "Barraca do mercador", "s": "vila/barraca", "home": Vector3(7.5, 0, -5.0), "shadow": 110, "some": true,
			"rects": [Rect2(-1.5, -1.1, 3.0, 1.2)]},
	"@MERCHANT": {"n": "Mercador", "s": "vila/mercador", "home": Vector3(6.9, 0, -3.6), "circles": [[Vector2.ZERO, 0.35]],
			"lights": [[Vector3(-1.0, 0, 0), Color(1.0, 0.75, 0.4), 5.0, 0.8, false]]},
	# A luz sai da boca do forno, fraca o bastante para nao lavar as pedras de laranja.
	"@FORGE": {"n": "Forja", "s": "vila/forja", "home": Vector3(8.6, 0, 2.0), "rects": [Rect2(-2.1, -1.4, 4.2, 1.5)],
			"lights": [[Vector3(-0.1, 0, -0.8), Color(1.0, 0.55, 0.2), 3.8, 0.7, true]]},
	"@MONUMENT": {"n": "Monumento", "s": "vila/monumento", "home": Vector3(-5.5, 0, -11.0), "shadow": 140,
			"rects": [Rect2(-1.9, -2.2, 3.8, 2.4)],     # as duas luzes sao os braseiros
			"lights": [[Vector3(-1.5, 0, 0.2), Color(1.0, 0.22, 0.14), 4.5, 1.0, true], [Vector3(1.5, 0, 0.2), Color(1.0, 0.22, 0.14), 4.5, 1.0, true]]},
	"@PRIESTESS": {"n": "Sacerdotisa Ilda", "s": "vila/sacerdotisa", "home": Vector3(-5.5, 0, -3.0), "shadow": 26,
			"circles": [[Vector2.ZERO, 0.35]], "lights": [[Vector3(0.5, 0, 0), Color(1.0, 0.82, 0.5), 3.0, 0.7, false]]},
	"@MASTER": {"n": "Mestre Aldo", "s": "vila/mestre", "home": Vector3(-6.0, 0, 2.2), "shadow": 26,
			"circles": [[Vector2.ZERO, 0.35]], "lights": [[Vector3(0.5, 0, 0), Color(0.55, 0.75, 1.0), 3.0, 0.8, false]]},
	"@GATE": {"n": "Portão", "s": "vila/portao_ferro", "home": Vector3(18.0, 0, -0.4), "shadow": 80, "some": true,
			"rects": [Rect2(-0.2, -0.5, 1.8, 0.6)], "lights": [[Vector3(-0.6, 0, 0.4), Color(1.0, 0.66, 0.3), 4.0, 0.8, true]]},
	"@CHEST": {"n": "Baú", "s": "bau", "home": Vector3(2.0, 0, -6.5), "rects": [Rect2(-0.55, -0.45, 1.1, 0.6)]},
	"@DUMMY": {"n": "Boneco de treino", "s": "espantalho", "home": Vector3(7.0, 0, 11.0), "circles": [[Vector2.ZERO, 0.3]]},
	"@WAYPOINT": {"n": "Waypoint", "s": "vila/waypoint_on", "home": Vector3(0.6, 0, 6.0)},
}
const DIRT := 0.55
const SEED := 20261205

var columns := int(SIZE.x / CELL)
var rows := int(SIZE.y / CELL)
var floor_cells := PackedByteArray()
var path_cells := PackedByteArray()
var props: Array = []                     # {"s", "x", "z", "some"}: a mata em volta
var tufts: Array = []                     # [qual desenho, x, z, virado]
var layout: Array = []                    # {"s", "x", "z", "f"}: x e z a partir do CENTER


static func area() -> Rect2:
	return Rect2(ORIGIN, SIZE)


static func contains(at: Vector3) -> bool:
	return at.x < SPLIT


func _init() -> void:
	var saved: Variant = null
	if FileAccess.file_exists(FILE):
		saved = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	layout = saved if saved is Array else default_layout()
	_settle()
	paint()
	if not saved is Array:
		_sprout(layout)
	_surround()


## Completa o mapa salvo com o que faltar dos lugares unicos e poe cada um na sua posicao.
func _settle() -> void:
	var found := {}
	for entry: Dictionary in layout:
		if SPOTS.has(entry.s):
			found[entry.s] = entry
	for key: String in SPOTS:
		if not found.has(key):
			found[key] = item(key, SPOTS[key].home)
			layout.append(found[key])
		move_spot(key, CENTER + Vector3(found[key].x, 0, found[key].z))


static func move_spot(key: String, at: Vector3) -> void:
	match key:
		"@WELL": WELL = at
		"@STALL": STALL = at
		"@MERCHANT": MERCHANT = at
		"@FORGE": FORGE = at
		"@MONUMENT": MONUMENT = at
		"@PRIESTESS": PRIESTESS = at
		"@MASTER": MASTER = at
		"@GATE":
			GATE = at
			GATE_ARRIVAL = at + Vector3(-1.8, 0, 0.3)
		"@CHEST": CHEST = at
		"@DUMMY": DUMMY = at
		"@WAYPOINT": WAYPOINT = at


## As ruas vao ate as casas e a grama foge delas: refeito quando o editor muda o mapa.
func paint() -> void:
	_paint_floor()
	tufts.clear()
	_grow()


static func item(sprite: String, offset: Vector3, flip := false, layer := 0) -> Dictionary:
	return {"s": sprite, "x": offset.x, "z": offset.z, "f": flip, "l": layer}


static func default_layout() -> Array:
	var made: Array = []
	for key: String in SPOTS:
		made.append(item(key, SPOTS[key].home))
	for house: Vector3 in HOUSES:
		made.append(item("vila/casa", house))
	for lamp: Vector3 in LAMPS:
		made.append(item("lampiao", lamp))
	for sprite: String in DECOR:
		for offset: Vector3 in DECOR[sprite]:
			made.append(item(sprite, offset))
	return made


## Moitas soltas pelo gramado do desenho inicial.
func _sprout(into: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	for i in 45:
		var p := Vector2(rng.randf_range(FLOOR.position.x, FLOOR.end.x), rng.randf_range(FLOOR.position.y, FLOOR.end.y))
		var cell := Vector2i(((p - ORIGIN) / CELL).floor())
		if path_cells[cell.y * columns + cell.x] == 0:
			into.append(item("samambaia%d" % rng.randi_range(0, 2), Vector3(p.x - CENTER.x, 0, p.y - CENTER.z), rng.randf() < 0.5))


static func save_layout(items: Array) -> bool:
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(items, "\t"))
	return true


## Chao inteiro dentro da cerca de arvores; praca no meio e ruas ate cada porta.
func _paint_floor() -> void:
	floor_cells.resize(columns * rows)
	path_cells.resize(columns * rows)
	var streets := [[CENTER, PORTAL], [CENTER, MERCHANT], [CENTER, GATE], [CENTER, WAYPOINT], [CENTER, PRIESTESS], [CENTER, MASTER], [CENTER, FORGE], [CENTER, MONUMENT + Vector3(0, 0, 0.8)]]
	for entry: Dictionary in layout:
		if entry.s == "vila/casa":
			streets.append([CENTER, CENTER + Vector3(entry.x + 0.4, 0, entry.z + 0.7)])
	for y in rows:
		for x in columns:
			var p := ORIGIN + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			var i := y * columns + x
			floor_cells[i] = 1 if FLOOR.has_point(p) else 0
			var paved := p.distance_to(Vector2(WELL.x, WELL.z)) < 3.4
			# Terra e pedra gastas em volta da forja, para o piso dela emendar no chao.
			if ((p - Vector2(FORGE.x, FORGE.z - 0.5)) / Vector2(3.1, 2.4)).length() < 1.0:
				paved = true
			for street in streets:
				var a := Vector2(street[0].x, street[0].z)
				var b := Vector2(street[1].x, street[1].z)
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < 0.8:
					paved = true
			path_cells[i] = 1 if paved else 0


## Arvores e arbustos em volta, fora do chao pisavel.
func _surround() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var outer := FLOOR.grow(2.6)
	var y := outer.position.y
	while y <= outer.end.y:
		var x := outer.position.x
		while x <= outer.end.x:
			var p := Vector2(x + rng.randf_range(-0.5, 0.5), y + rng.randf_range(-0.4, 0.4))
			if not FLOOR.grow(0.35).has_point(p):
				# Do lado de baixo so arbustos, para as copas nao taparem a vila.
				if p.y > FLOOR.end.y - 1.0:
					_put("arbusto%d" % rng.randi_range(0, 5), Vector3(p.x, 0, p.y))
				else:
					_put("arvore%d" % rng.randi_range(0, 3), Vector3(p.x, 0, p.y), true)
			x += 1.5
		y += 1.3


## Grama cheia fora das ruas.
func _grow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var outer := FLOOR.grow(1.5)
	while tufts.size() < 800:
		var p := Vector2(rng.randf_range(outer.position.x, outer.end.x), rng.randf_range(outer.position.y, outer.end.y))
		var cell := Vector2i(((p - ORIGIN) / CELL).floor())
		if path_cells[cell.y * columns + cell.x] == 1 or p.distance_to(Vector2(WAYPOINT.x, WAYPOINT.z)) < 1.7:
			continue
		var pick := rng.randf()
		tufts.append([0 if pick < 0.86 else (2 if pick < 0.95 else 3), p.x, p.y, rng.randf() < 0.5])


func _put(sprite: String, at: Vector3, some := false) -> void:
	props.append({"s": sprite, "x": at.x, "z": at.z, "some": some})
