class_name World
extends Node2D
## O cenario (desenhado por ferramentas/cenario.py): chao, objetos, luzes, obstaculos e caminhos.

const FOLDER := "res://assets/cenario/"
const CELL := 0.25
const RADIUS := 0.33                  # folga usada ao tracar caminhos
const BOUNDS := Rect2(-13.0, -15.0, 92.0, 30.0)
const BUCKET := 2.0                   # tamanho dos quadros que agrupam os obstaculos
const PATHS_PER_FRAME := 2            # desvios calculados por quadro para os monstros
const START_X := 20.0                 # daqui para a frente e "la fora"
const GARDEN := Rect2(23.0, -15.0, 56.0, 30.0)
const POND := Vector3(41.0, 0, 7.0)
const POND_RADIUS := 3.0

var stage := Node2D.new()             # tudo que e ordenado pela profundidade

var _data: Dictionary
var _areas: Array[Rect2] = []
var _rects: Array[Rect2] = []
var _circles: Array = []              # [centro, raio]
var _walls_only: Array[Rect2] = []    # o que segura um disparo
var _near := {}                       # quadro -> [retangulos, circulos] que ficam perto dele
var _budget := PATHS_PER_FRAME
var _grid := AStarGrid2D.new()
var _animated: Array = []             # [sprite, quadros, fps, fase]
var _covering: Array = []             # sprites que ficam transparentes na frente do heroi
var _chunks := {}                     # Vector2i -> objetos parados daquele pedaco da tela
var _shown_around := Vector2i(1 << 30, 0)
var _air_wait := 0.0
const CHUNK := 256                    # px do mundo
const CHUNKS_SHOWN := Vector2i(4, 3)  # quantos pedacos para cada lado ficam desenhados (sobra para o zoom menor)
var _flames: Array = []               # [luz, forca]
var _clock := 0.0
var _water: Node2D
var _flies: Node2D
var _fly_seeds: Array = []
var _leaves: Node2D
var _center := Vector3.ZERO
var _mist := Color(0, 0, 0, 0)
var light_texture: Texture2D
var waypoint_sprites := {}            # "vila" e "campo" -> desenho da pedra
var village := Village.new()
var placed: Array = []                # o que o editor controla na vila: {"item", "node", "shadow", "light"}
var _village_land: Node2D
var _village_grass: Node2D
var _decor_walls: Array[Rect2] = []   # casas: seguram disparo
var _decor_circles: Array = []        # [centro, raio]
var _village_grid: AStarGrid2D
var dungeon: Dungeon                  # a instancia aberta (null = nenhuma)

var _instance_nodes: Array = []
var _instance_grid: AStarGrid2D
var _town := {}                       # quantos de cada lista sao da masmorra


func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "mapa.json"))
	light_texture = _soft_light()
	_build_ground()
	stage.y_sort_enabled = true
	add_child(stage)
	for entry in _data.props:
		_add_prop(entry)
	for entry in _data.areas:
		_areas.append(Rect2(entry[0], entry[1], entry[2], entry[3]))
	for entry in _data.colisores:
		if entry.has("ret"):
			var r := Rect2(entry.ret[0], entry.ret[1], entry.ret[2], entry.ret[3])
			_rects.append(r)
			_walls_only.append(r)
		else:
			_circles.append([Vector2(entry.circ[0], entry.circ[1]), float(entry.circ[2]), entry.get("agua", false)])
	for entry in _data.luzes:
		var light := add_light(Vector3(entry.x, 0.9, entry.z), Color(entry.cor), entry.raio, entry.forca)
		if entry.treme:
			_flames.append([light, float(entry.forca)])
	_build_village()
	_sort_obstacles()
	_file_decor()
	_build_grid()
	_village_grid = _make_grid(Village.area())
	_build_water()
	_build_fireflies()
	_build_leaves()


# ------------------------------------------------------------------- desenho

func _build_ground() -> void:
	var texture: Texture2D = load(FOLDER + "chao.png")
	var origin := Iso.to_screen(Vector3(_data.chao.x, 0, _data.chao.z))
	# Em pedacos: assim cada um recebe so as luzes que o alcancam.
	var size := 256
	for x in range(0, texture.get_width(), size):
		for y in range(0, texture.get_height(), size):
			var piece := Sprite2D.new()
			piece.texture = texture
			piece.centered = false
			piece.region_enabled = true
			piece.region_rect = Rect2(x, y, mini(size, texture.get_width() - x), mini(size, texture.get_height() - y))
			piece.position = origin + Vector2(x, y)
			piece.z_index = -10
			add_child(piece)


const GRASS_SHADER := """
shader_type canvas_item;

void vertex() {
	// So as pontas balancam com o vento, cada tufo no seu tempo.
	float tip = 1.0 - UV.y;
	VERTEX.x += sin(TIME * 1.7 + float(INSTANCE_ID) * 0.73) * 1.3 * tip + sin(TIME * 0.6 + float(INSTANCE_ID % 11)) * 0.7 * tip;
}
"""


## Milhares de tufos de uma vez: um desenho repetido por tipo, por baixo de quem anda.
func _grass(tufts: Array) -> Node2D:
	var holder := Node2D.new()
	holder.z_index = -5
	var shader := Shader.new()
	shader.code = GRASS_SHADER
	var sway := ShaderMaterial.new()
	sway.shader = shader
	var ordered := tufts.duplicate()
	ordered.sort_custom(func(a, b): return a[2] < b[2])
	for which in 4:
		var chosen := ordered.filter(func(t): return t[0] == which)
		if chosen.is_empty():
			continue
		var texture: Texture2D = load(FOLDER + "vila/grama%d.png" % which)
		var size := texture.get_size()
		var left := -floorf(size.x * 0.5)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(left, -size.y + 2), Vector2(left + size.x, -size.y + 2), Vector2(left + size.x, 2), Vector2(left, 2)])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_2D
		many.mesh = mesh
		many.instance_count = chosen.size()
		for i in chosen.size():
			var tuft: Array = chosen[i]
			var at := Iso.to_screen(Vector3(tuft[1], 0, tuft[2])).round()
			many.set_instance_transform_2d(i, Transform2D(Vector2(-1 if tuft[3] else 1, 0), Vector2(0, 1), at))
		var node := MultiMeshInstance2D.new()
		node.multimesh = many
		node.texture = texture
		node.material = sway
		holder.add_child(node)
	add_child(holder)
	return holder


## A pedra do waypoint, rente ao chao. `lit` = ja despertada.
func set_waypoint(where: String, at: Vector3, lit: bool) -> void:
	if not waypoint_sprites.has(where):
		var node := Sprite2D.new()
		node.z_index = -4
		node.position = Iso.to_screen(at).round()
		add_child(node)
		var light := add_light(Vector3.ZERO, Color(0.35, 0.62, 1.0), 4.0, 0.9, node)
		waypoint_sprites[where] = {"node": node, "light": light}
	var stone: Dictionary = waypoint_sprites[where]
	var texture: Texture2D = load(FOLDER + "vila/%s.png" % ("waypoint_on" if lit else "waypoint"))
	stone.node.texture = texture
	stone.node.offset = Vector2(0, -(texture.get_height() - 46) * 0.5)
	stone.light.visible = lit


## Cria o desenho de um objeto, com o ponto de apoio no chao como origem.
func sprite(name: String) -> Sprite2D:
	var info: Dictionary = _data.sprites[name]
	var node := Sprite2D.new()
	node.texture = load(FOLDER + name + ".png")
	node.centered = false
	node.hframes = int(info.quadros)
	node.offset = -Vector2(info.ancora[0], info.ancora[1])
	return node


func _add_prop(entry: Dictionary) -> Sprite2D:
	var node := sprite(entry.s)
	node.position = Iso.to_screen(Vector3(entry.x, 0, entry.z)).round()
	stage.add_child(node)
	if _underfoot(entry.s):
		node.z_index = -4           # rente ao chao: nunca passa na frente de quem anda
	_keep_near(node)
	var info: Dictionary = _data.sprites[entry.s]
	if info.fps > 0:
		_animated.append([node, int(info.quadros), float(info.fps), randf() * 10.0])
	if entry.get("some", false):
		_covering.append(node)
	return node


## Da para pisar em cima (mato, samambaia, ossos, pocas...) ou e buraco no chao. A arvore tambem nao
## barra, mas e alta: continua ordenada pela profundidade.
func _underfoot(name: String) -> bool:
	if name.begins_with("vila/grama") or name.begins_with("cova") or name == "vila/flores":
		return true
	var kind := name.rstrip("0123456789")
	return kind != "arvore" and Dungeon.OBJECTS.has(kind) and Dungeon.OBJECTS[kind][0] == 0.0


## Objeto parado: some quando o heroi esta longe, para o motor nao ordenar milhares fora da tela.
func _keep_near(node: Node2D) -> void:
	var cell := Vector2i((node.position / CHUNK).floor())
	if not _chunks.has(cell):
		_chunks[cell] = []
	_chunks[cell].append(node)
	node.visible = _near_cell(cell)


func _near_cell(cell: Vector2i) -> bool:
	return absi(cell.x - _shown_around.x) <= CHUNKS_SHOWN.x and absi(cell.y - _shown_around.y) <= CHUNKS_SHOWN.y


func _show_around(feet: Vector2) -> void:
	var here := Vector2i((feet / CHUNK).floor())
	if here == _shown_around:
		return
	_shown_around = here
	for cell: Vector2i in _chunks:
		var near := _near_cell(cell)
		for node: Node2D in _chunks[cell]:
			node.visible = near


## Ao fechar a masmorra: tira os objetos dela das listas.
func _forget_far_side() -> void:
	for cell: Vector2i in _chunks.keys():
		_chunks[cell] = _chunks[cell].filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
		if _chunks[cell].is_empty():
			_chunks.erase(cell)


# ----------------------------------------------------------------- instancia

const GROUND_SHADER := """
shader_type canvas_item;

uniform sampler2D mask : filter_linear;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform sampler2D grama : filter_nearest, repeat_enable;
uniform sampler2D terra : filter_nearest, repeat_enable;
uniform sampler2D calcada : filter_nearest, repeat_enable;
uniform vec2 origin;
uniform vec2 size;
uniform vec2 scale;
uniform float dirt;
uniform vec3 tint;
uniform bool stone;
uniform float edge_wobble = 0.9;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = floor(at) + 0.5;
	vec2 m = p / scale - origin;
	vec2 wobble = vec2(texture(noise, m / 23.0).r, texture(noise, m / 23.0 + 0.5).r) - 0.5;
	vec2 uv = (m + wobble * 0.9) / size;
	vec2 cell = texture(mask, uv).rg;
	float patch = texture(noise, m / 41.0 + 0.31).r * 0.75 + texture(noise, m / 9.0).r * 0.25;
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	vec3 color = texture(grama, p / 256.0).rgb;
	if (stone) color = texture(calcada, p / 256.0).rgb;
	if (patch > 1.0 - dirt * 0.85) color = texture(terra, p / 256.0).rgb;
	if (!stone && cell.g * inside > 0.2) color = texture(terra, p / 256.0).rgb;
	if (!stone && cell.g * inside > 0.55 && texture(noise, m / 5.0).r < 0.72) color = texture(calcada, p / 256.0).rgb;
	if (stone && cell.g * inside > 0.4) color *= 1.2;
	// Manchas claras e escuras, para o gramado nao parecer um tapete so.
	if (!stone) color *= 0.9 + 0.22 * floor(texture(noise, m / 17.0 + 0.7).r * 5.0) / 5.0;
	// A beirada escura pode ser desenhada sem tremor, para bater com o chao que da para pisar.
	float open = texture(mask, (m + wobble * edge_wobble) / size).r * inside;
	if (open < 0.5) color *= stone ? (open > 0.15 ? 0.35 : 0.07) : (open > 0.15 ? 0.6 : 0.38);
	COLOR = vec4(color * tint, 1.0);
}
"""


## Monta o chao, os objetos, as luzes e os caminhos de uma instancia.
func open_dungeon(next: Dungeon) -> void:
	close_dungeon()
	dungeon = next
	_town = {"circles": _circles.size()}
	_instance_nodes.append(_land(dungeon, Dungeon.area(), dungeon.columns, dungeon.rows, dungeon.seed_value,
			dungeon.theme.dirt, dungeon.theme.tint, dungeon.interior))
	if dungeon.theme.get("clean", false):
		(_instance_nodes[-1].get_child(0) as Polygon2D).material.set_shader_parameter("edge_wobble", 0.0)
	var grass := _grass(dungeon.tufts)
	grass.modulate = dungeon.theme.tint                         # a mesma luz do chao
	_instance_nodes.append(grass)
	if dungeon.waypoint != Vector3.INF:
		set_waypoint("campo", dungeon.waypoint, false)
	if dungeon.waypoint_end != Vector3.INF:
		set_waypoint("campo_fim", dungeon.waypoint_end, false)
	for circle in dungeon.circles:
		# o terceiro valor diz se o disparo passa por cima (objeto baixo)
		var entry := [circle[0], float(circle[1]), circle.size() > 2 and circle[2]]
		_circles.append(entry)
		_file(Rect2(entry[0], Vector2.ZERO).grow(entry[1]), 1, entry)
	for entry in dungeon.props:
		_instance_nodes.append(_add_prop(entry))
	for gate in dungeon.gates:
		if gate.kind == "saida":
			var portal := TownPortal.new()
			portal.green = true
			portal.position = Iso.to_screen(gate.at).round()
			stage.add_child(portal)
			_instance_nodes.append(portal)
	for entry in dungeon.lights:
		var light := add_light(entry.at + Vector3.UP * 0.9, entry.color, entry.radius, entry.energy)
		_instance_nodes.append(light)
		if entry.flicker:
			_flames.append([light, float(entry.energy)])
	_instance_grid = _make_grid(Dungeon.area())


## O obstaculo que esta neste ponto: quem o pediu pode tira-lo e devolve-lo (o bau do chefe).
func circle_at(at: Vector3) -> Array:
	for circle in _circles:
		if circle[0].is_equal_approx(Vector2(at.x, at.z)):
			return circle
	return []


func close_dungeon() -> void:
	if dungeon == null:
		return
	for node in _instance_nodes:
		node.queue_free()
	_instance_nodes.clear()
	for where in ["campo", "campo_fim"]:
		if waypoint_sprites.has(where):
			waypoint_sprites[where].node.queue_free()
			waypoint_sprites.erase(where)
	_forget_far_side()
	# Por validade e nao por tamanho: o editor da vila mexe nas mesmas listas com a masmorra aberta.
	_animated = _animated.filter(func(a): return _alive(a[0]))
	_covering = _covering.filter(_alive)
	_flames = _flames.filter(func(f): return _alive(f[0]))
	_circles.resize(_town.circles)
	for key: Vector2i in _near.keys():
		if key.x * BUCKET >= Dungeon.SPLIT:
			_near.erase(key)
	_instance_grid = null
	dungeon = null


var _shade: GradientTexture2D


## Mancha escura e macia no pe de um objeto, por cima da grama e por baixo de quem anda.
func _shadow(at: Vector2, width: float) -> Sprite2D:
	if _shade == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		fade.colors = PackedColorArray([Color(0.03, 0.02, 0.06, 0.55), Color(0.03, 0.02, 0.06, 0.34), Color(0.03, 0.02, 0.06, 0.0)])
		_shade = GradientTexture2D.new()
		_shade.gradient = fade
		_shade.width = 128
		_shade.height = 128
		_shade.fill = GradientTexture2D.FILL_RADIAL
		_shade.fill_from = Vector2(0.5, 0.5)
		_shade.fill_to = Vector2(1.0, 0.5)
	var node := Sprite2D.new()
	node.texture = _shade
	node.position = at + Vector2(width * 0.06, -1)
	node.scale = Vector2(width * 1.15, width * 0.46) / 128.0
	node.z_index = -4
	add_child(node)
	return node


## Folhas secas caindo devagar na vila.
func _build_leaves() -> void:
	_leaves = Node2D.new()
	_leaves.z_index = 5
	var seeds: Array = []
	for i in 22:
		seeds.append([Vector3(randf() * AIR_BOX.x, randf() * 3.0, randf() * AIR_BOX.y), randf() * 100.0])
	var colors := [Color(0.62, 0.42, 0.18), Color(0.45, 0.5, 0.2), Color(0.55, 0.26, 0.14)]
	_leaves.draw.connect(func():
		if not Village.contains(_center):
			return
		for i in seeds.size():
			var s: Array = seeds[i]
			var t: float = _clock + s[1]
			var height := fposmod(s[0].y - _clock * 0.28, 3.0)
			var drift := Vector3(_clock * 0.3 + sin(t * 1.3) * 0.5, 0, sin(t * 0.7) * 0.3)
			var at := Iso.to_screen(_near_hero(s[0] * Vector3(1, 0, 1) + drift) + Vector3.UP * height).round()
			var flat := sin(t * 4.0) > 0.0
			var color := Color(colors[i % 3], clampf(minf(height, 3.0 - height) * 2.0, 0.0, 0.9))
			_leaves.draw_rect(Rect2(at, Vector2(3, 1) if flat else Vector2(2, 2)), color))
	add_child(_leaves)


## As construcoes de servico sao fixas; casas, postes e enfeites vem do village.layout.
func _build_village() -> void:
	var names := ["mercador", "barraca", "casa", "poco", "sacerdotisa", "mestre", "cripta", "anjo", "portao_ferro", "grama1", "grama3", "bau_ouro", "bau_chefe", "forja", "monumento"]
	for sprite_name: String in VillageDecor.ITEMS:
		if sprite_name.begins_with("vila/") and not sprite_name.trim_prefix("vila/") in names:
			names.append(sprite_name.trim_prefix("vila/"))
	for name: String in names:
		var size := (load(FOLDER + "vila/%s.png" % name) as Texture2D).get_size()
		var person: bool = name in ["mercador", "sacerdotisa", "mestre"]  # NPCs: o boneco do heroi (ferramentas/npcs.py)
		var frames := 4 if person or name == "bau_chefe" else 1       # lado a lado: gente respirando, tampa abrindo
		# a forja traz o proprio piso: a ancora fica no pe da bigorna, com o resto das lajes para a frente
		var below := 16 if name == "forja" else (6 if person else 3)
		var info: Array = VillageDecor.ITEMS.get("vila/" + name, [])
		if not info.is_empty() and info[4] > 0.0:
			below = roundi(size.y * info[4])     # a base de terra e grama sobra para a frente
		_data.sprites["vila/" + name] = {"ancora": [int(size.x / frames / 2), int(size.y) - below], "quadros": frames, "fps": 3 if person else 0}
	_lay_village()
	for entry in village.props:
		_add_prop(entry).modulate = Color(0.72, 0.72, 0.8)      # esfria para combinar com o ar da vila
	for item: Dictionary in village.layout:
		add_decor(item)
	stack_front()
	_areas.append(Village.FLOOR)


func _lay_village() -> void:
	_village_land = _land(village, Village.area(), village.columns, village.rows, Village.SEED, Village.DIRT, Color(0.8, 0.78, 0.84))
	_village_grass = _grass(village.tufts)
	_village_grass.modulate = Color(0.8, 0.8, 0.84)      # a mesma luz do chao


# ------------------------------------------------------------ editor da vila

static func _alive(node: Variant) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion()


## Desenha um item do mapa da vila (desenho, sombra e luz). Quem barra o caminho e o _file_decor.
func add_decor(item: Dictionary) -> Dictionary:
	if Village.SPOTS.has(item.s):
		return _add_spot(item)
	if not VillageDecor.ITEMS.has(item.s):
		return {}
	var info: Array = VillageDecor.ITEMS[item.s]
	var at := Village.CENTER + Vector3(item.x, 0, item.z)
	var node := _add_prop({"s": item.s, "x": at.x, "z": at.z, "some": item.s.begins_with("arvore") or item.s in VillageDecor.TALL})
	node.modulate = VillageDecor.tint(item.s)
	if item.s == "vila/casa":
		var smoke := ForgeFx.new()
		smoke.fire = false
		smoke.chimney = Vector2(-24, -122)
		node.add_child(smoke)
	var record := {"item": item, "node": node, "shadow": null, "lights": [], "offset": node.offset}
	look_decor(record)
	if info[3] > 0:
		record.shadow = _shadow(node.position, info[3])
	if VillageDecor.LIGHTS.has(item.s):
		var glow: Array = VillageDecor.LIGHTS[item.s]
		_glow(record, at + glow[4], glow[0], glow[1], glow[2], glow[3])
	placed.append(record)
	return record


## Personagens, bau, waypoint e construcoes de servico: um de cada, criados uma vez so.
func _add_spot(item: Dictionary) -> Dictionary:
	var spot: Dictionary = Village.SPOTS[item.s]
	var at := Village.CENTER + Vector3(item.x, 0, item.z)
	var node: Sprite2D
	if item.s == "@WAYPOINT":
		set_waypoint("vila", at, true)
		node = waypoint_sprites.vila.node
	else:
		node = _add_prop({"s": spot.s, "x": at.x, "z": at.z, "some": spot.get("some", false)})
	match item.s:
		"@FORGE":
			node.modulate = Color(0.9, 0.87, 0.9)      # a arte dela ja e escura
			node.add_child(ForgeFx.new())
		"@MONUMENT":
			node.modulate = Color(0.85, 0.8, 0.85)
		"@WELL", "@STALL", "@GATE":
			node.modulate = Color(0.72, 0.72, 0.8)     # gente, bau e boneco ficam nas cores do heroi
	var record := {"item": item, "node": node, "shadow": null, "lights": []}
	if item.s != "@WAYPOINT":
		record["offset"] = node.offset
	if spot.has("shadow"):
		record.shadow = _shadow(node.position, spot.shadow)
	for glow: Array in spot.get("lights", []):
		_glow(record, at + glow[0], glow[1], glow[2], glow[3], glow[4])
	placed.append(record)
	return record


func _glow(record: Dictionary, at: Vector3, color: Color, radius: float, energy: float, flicker: bool) -> void:
	var light := add_light(at + Vector3.UP * 0.9, color, radius * 1.15, energy * 1.25)
	record.lights.append(light)
	if flicker:
		_flames.append([light, energy * 1.25])


## O desenho de um lugar unico (o bau e o boneco de treino sao mexidos pelo jogo).
func spot_node(key: String) -> Sprite2D:
	for record in placed:
		if record.item.s == key:
			return record.node
	return null


## Na vila, gente e desenhada na frente de tudo que e pequeno (postes, moitas, enfeites). So o que e grande
## (casa, arvore, monumento, poco...) ainda encobre quem esta atras. Fora da vila, ordem normal.
const BIG := Vector2(56, 62)          # largura e altura minimas, em px, para encobrir alguem


func lift_walkers(walkers: Array) -> void:
	var people: Array = walkers.duplicate()
	for key: String in ["@PRIESTESS", "@MASTER", "@MERCHANT"]:
		people.append(spot_node(key))
	var scenery: Array = []
	for record: Dictionary in placed:
		if not record.item.s in ["@PRIESTESS", "@MASTER", "@MERCHANT", "@WAYPOINT"]:
			scenery.append(record.node)
	scenery.append_array(_covering)      # inclui as arvores em volta da vila
	for walker: Node2D in people:
		var feet: Vector2 = walker.position
		var body := Rect2(feet + Vector2(-8, -42), Vector2(16, 40))
		var behind := false
		if Village.contains(Iso.to_ground(feet)):
			for node: Sprite2D in scenery:
				if node.position.y <= feet.y or not node.visible:
					continue
				var area := _drawn_area(node)
				if area.size.x >= BIG.x - 6.0 and area.size.y >= BIG.y - 6.0 and area.intersects(body):
					behind = true
					break
			walker.z_index = 0 if behind else 1
		else:
			walker.z_index = 0


## "Frente" e uma ordem fixa: o item e desenhado logo na frente do cenario que ele encobre, e quem anda
## continua passando na frente ou atras pela posicao. Folhagem solta (sem nada atras) fica rente ao chao.
const FRONT_REACH := 80.0             # px: ate quanto abaixo pode estar o pe do que se encobre


func stack_front() -> void:
	var scenery: Array = []              # [area na tela, y do pe]
	for record: Dictionary in placed:
		_unstack(record)
		if not record.has("offset") or int(record.item.get("l", 0)) == 1 or record.item.s in ["@PRIESTESS", "@MASTER", "@MERCHANT"]:
			continue
		var name: String = record.item.s
		if not _underfoot(name) and not name in VillageDecor.LEAVES:
			scenery.append([_drawn_area(record.node), record.node.position.y])
	for record: Dictionary in placed:
		if not record.has("offset") or int(record.item.get("l", 0)) != 1:
			continue
		var node: Sprite2D = record.node
		var area := _drawn_area(node)
		var real := node.position.y
		var base := -INF
		for other: Array in scenery:
			if other[1] - real <= FRONT_REACH and area.intersects(other[0]):
				base = maxf(base, other[1])
		if base == -INF:
			node.z_index = -3 if record.item.s in VillageDecor.LEAVES else 0
			continue
		node.z_index = 0
		_sink(node, record.offset, maxf(base + 1.0 - real, 0.0))


func _drawn_area(node: Sprite2D) -> Rect2:
	var size := Vector2(node.texture.get_width() / float(node.hframes), node.texture.get_height())
	return Rect2(node.position + node.offset, size).grow(-3.0)


## Desce o ponto que decide a ordem sem mexer no desenho.
func _sink(node: Sprite2D, offset: Vector2, by: float) -> void:
	node.position.y += by
	node.offset = offset - Vector2(0, by)
	for child: Node2D in node.get_children():
		child.position.y = -by


func _unstack(record: Dictionary) -> void:
	if not record.has("offset"):
		return
	var node: Sprite2D = record.node
	node.position = Iso.to_screen(Village.CENTER + Vector3(record.item.x, 0, record.item.z)).round()
	_sink(node, record.offset, 0.0)


## Virado e camada do item: -1 atras de tudo (passa-se por cima), 0 pela profundidade, 1 na frente de tudo.
func look_decor(record: Dictionary) -> void:
	var item: Dictionary = record.item
	var node: Sprite2D = record.node
	node.scale.x = -1.0 if item.f else 1.0
	var flat := _underfoot(item.s)
	match int(item.get("l", 0)):
		-1:
			node.z_index = -4 if flat else -3
		1:
			node.z_index = -3 if flat else 0       # o stack_front acerta a ordem
		_:
			node.z_index = -4 if flat else 0


func move_decor(record: Dictionary, offset: Vector3) -> void:
	_unstack(record)
	record.item.x = offset.x
	record.item.z = offset.z
	var at := Village.CENTER + offset
	var node: Sprite2D = record.node
	if Village.SPOTS.has(record.item.s):
		Village.move_spot(record.item.s, at)
	_unfile_node(node)
	var from := node.position
	node.position = Iso.to_screen(at).round()
	if record.item.s != "@WAYPOINT":
		_keep_near(node)
	if record.shadow != null:
		record.shadow.position += node.position - from
	for light: Node2D in record.lights:
		light.position += node.position - from


func remove_decor(record: Dictionary) -> void:
	var node: Sprite2D = record.node
	_unfile_node(node)
	_animated = _animated.filter(func(a): return a[0] != node)
	_covering.erase(node)
	node.queue_free()
	if record.shadow != null:
		record.shadow.queue_free()
	for light: Node2D in record.lights:
		_flames = _flames.filter(func(f): return f[0] != light)
		light.queue_free()
	placed.erase(record)


func _unfile_node(node: Node2D) -> void:
	var cell := Vector2i((node.position / CHUNK).floor())
	if _chunks.has(cell):
		_chunks[cell].erase(node)


func layout() -> Array:
	return placed.map(func(p): return p.item.duplicate())


func set_layout(items: Array) -> void:
	for record in placed.duplicate():
		if not Village.SPOTS.has(record.item.s):
			remove_decor(record)
	for item: Dictionary in items:
		if not Village.SPOTS.has(item.s):
			add_decor(item.duplicate())
			continue
		for record in placed:
			if record.item.s == item.s:
				move_decor(record, Vector3(item.x, 0, item.z))


func _file_decor() -> void:
	_decor_walls.clear()
	_decor_circles.clear()
	for record in placed:
		var item: Dictionary = record.item
		var at := Village.CENTER + Vector3(item.x, 0, item.z)
		if Village.SPOTS.has(item.s):
			var spot: Dictionary = Village.SPOTS[item.s]
			for box: Rect2 in spot.get("rects", []):
				var wall := Rect2(box.position + Vector2(at.x, at.z), box.size)
				_decor_walls.append(wall)
				_file(wall, 0, wall)
			for round_one: Array in spot.get("circles", []):
				var post := [round_one[0] + Vector2(at.x, at.z), round_one[1]]
				_decor_circles.append(post)
				_file(Rect2(post[0], Vector2.ZERO).grow(post[1]), 1, post)
			continue
		if item.s == "vila/casa":
			var rect := Rect2(at.x - 2.0, at.z - 2.3, 4.0, 2.4)
			_decor_walls.append(rect)
			_file(rect, 0, rect)
			continue
		var radius: float = VillageDecor.ITEMS[item.s][2]
		if radius > 0.0:
			var lift := 0.2 if item.s.begins_with("vila/") else 0.0
			var circle := [Vector2(at.x, at.z - lift), radius]
			_decor_circles.append(circle)
			_file(Rect2(circle[0], Vector2.ZERO).grow(radius), 1, circle)


## Depois de editar: ruas, grama, obstaculos e caminhos da vila de novo.
func refresh_village() -> void:
	village.layout = layout()
	village.paint()
	_village_land.queue_free()
	_village_grass.queue_free()
	_lay_village()
	for key: Vector2i in _near.keys():
		if key.x * BUCKET < Village.SPLIT:
			_near.erase(key)
	_file_decor()
	_village_grid = _make_grid(Village.area())


## Chao pintado por mascara (grama, terra e calcada), usado pelas instancias e pela vila.
func _land(place: RefCounted, bounds: Rect2, columns: int, rows: int, from_seed: int, dirt: float, tint: Color, stone := false) -> Node2D:
	var cells := PackedByteArray()
	cells.resize(columns * rows * 2)
	for i in columns * rows:
		cells[i * 2] = place.floor_cells[i] * 255
		cells[i * 2 + 1] = place.path_cells[i] * 255
	var mask := ImageTexture.create_from_image(Image.create_from_data(columns, rows, false, Image.FORMAT_RG8, cells))
	var noise := FastNoiseLite.new()
	noise.seed = from_seed & 0x7FFFFFFF
	noise.frequency = 0.03
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("mask", mask)
	material.set_shader_parameter("noise", ImageTexture.create_from_image(noise.get_seamless_image(256, 256)))
	for tile in ["grama", "terra", "calcada"]:
		material.set_shader_parameter(tile, load(FOLDER + "tile_%s.png" % tile))
	material.set_shader_parameter("origin", bounds.position)
	material.set_shader_parameter("size", bounds.size)
	material.set_shader_parameter("scale", Vector2(Iso.PPM, Iso.PPZ))
	material.set_shader_parameter("dirt", dirt)
	material.set_shader_parameter("stone", stone)
	material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	# Em pedacos, para cada um receber so as luzes que o alcancam.
	var ground := Node2D.new()
	ground.z_index = -10
	var area := bounds.grow(24.0)
	const PIECE := 9.0
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var piece := Polygon2D.new()
			var from := Iso.to_screen(Vector3(x, 0, y))
			var to := Iso.to_screen(Vector3(x + PIECE, 0, y + PIECE))
			piece.polygon = PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
			piece.material = material
			ground.add_child(piece)
			x += PIECE
		y += PIECE
	add_child(ground)
	return ground


func add_light(at: Vector3, color: Color, radius: float, energy: float, parent: Node = null) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = light_texture
	light.color = color
	light.energy = energy
	light.texture_scale = radius * Iso.PPM * 2.0 / light_texture.get_width()
	light.scale = Vector2(1.0, 0.75)
	if parent == null:
		light.position = Iso.to_screen(at)
		add_child(light)
	else:
		parent.add_child(light)
	return light


func _soft_light() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.62, 0.62, 0.62, 1), Color(0.2, 0.2, 0.2, 1), Color(0, 0, 0, 1)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Reflexos que piscam na agua.
func _build_water() -> void:
	_water = Node2D.new()
	_water.z_index = -9
	var seeds: Array = []
	for i in 26:
		var angle := randf() * TAU
		var reach := sqrt(randf()) * POND_RADIUS * 0.8
		seeds.append([POND + Vector3(cos(angle) * reach, 0, sin(angle) * reach), randf() * TAU, randi_range(2, 6)])
	_water.draw.connect(func():
		for s in seeds:
			var glint := sin(_clock * 1.7 + s[1])
			if glint > 0.55:
				var at := Iso.to_screen(s[0]).round() + Vector2(roundf(sin(_clock + s[1]) * 2.0), 0)
				_water.draw_rect(Rect2(at, Vector2(s[2], 1)), Color(0.55, 0.85, 0.85, (glint - 0.55) * 1.6)))
	add_child(_water)


const AIR_BOX := Vector2(32.0, 20.0)     # vagalumes e nevoa vivem numa caixa em volta do heroi


## O ponto fixo do mundo, repetido de caixa em caixa, mais perto do heroi.
func _near_hero(p: Vector3) -> Vector3:
	return Vector3(_center.x + fposmod(p.x - _center.x + AIR_BOX.x * 0.5, AIR_BOX.x) - AIR_BOX.x * 0.5, p.y,
			_center.z + fposmod(p.z - _center.z + AIR_BOX.y * 0.5, AIR_BOX.y) - AIR_BOX.y * 0.5)


func _build_fireflies() -> void:
	_flies = Node2D.new()
	_flies.z_index = 5
	_flies.material = Iso.additive()
	for i in 70:
		_fly_seeds.append([Vector3(randf() * AIR_BOX.x, randf_range(0.4, 1.7), randf() * AIR_BOX.y), randf() * 100.0])
	var puff := Iso.spot(150, 54, Color.WHITE, 7)
	_flies.draw.connect(func():
		# Nevoa baixa, na cor do lugar.
		if _mist.a > 0.0:
			for i in 26:
				var s: Array = _fly_seeds[i]
				var drift := Vector3(_clock * (0.22 + (i % 5) * 0.05), 0, sin(_clock * 0.2 + i) * 0.5)
				var at := Iso.to_screen(_near_hero(s[0] * Vector3(1, 0, 1) + drift)).round()
				var size := puff.get_size() * (0.8 + (i % 4) * 0.22)
				_flies.draw_texture_rect(puff, Rect2(at - size * 0.5, size), false, Color(_mist, 0.045 + 0.025 * sin(_clock * 0.5 + i * 1.7)))
		for s in _fly_seeds:
			var t: float = _clock * 0.35 + s[1]
			var blink := clampf(sin(t * 5.0) + 0.3, 0.0, 1.0)
			if blink <= 0.0:
				continue
			var at := Iso.to_screen(_near_hero(s[0]) + Vector3(sin(t) * 0.7, sin(t * 2.3) * 0.2, cos(t * 1.4) * 0.7)).round()
			_flies.draw_rect(Rect2(at, Vector2(1, 1)), Color(0.8, 1.0, 0.4, blink))
			_flies.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color(0.5, 0.8, 0.2, blink * 0.18)))
	add_child(_flies)


func update(delta: float, hero_at: Vector3) -> void:
	_clock += delta
	_center = hero_at
	_mist = Color(0, 0, 0, 0)
	if hero_at.x >= Dungeon.SPLIT and dungeon != null and dungeon.theme.has("mist"):
		_mist = dungeon.theme.mist
	_budget = PATHS_PER_FRAME
	var feet := Iso.to_screen(hero_at)
	_show_around(feet)
	for a in _animated:
		if a[0].visible:
			var frame: int = int((_clock + a[3]) * a[2]) % a[1]
			if frame != a[0].frame:
				a[0].frame = frame
	for i in _flames.size():
		_flames[i][0].energy = _flames[i][1] + sin(_clock * 11.0 + i * 2.0) * 0.07 + sin(_clock * 23.0 + i) * 0.05
	# Arvore, pilar ou estatua na frente do heroi fica transparente.
	var body := Rect2(feet + Vector2(-8, -42), Vector2(16, 40))
	for node in _covering:
		if not node.visible:
			continue
		var area: Rect2 = Rect2(node.position + node.offset, Vector2(node.texture.get_width(), node.texture.get_height()))
		var hides: bool = node.position.y > feet.y and area.grow(-3).intersects(body)
		node.modulate.a = move_toward(node.modulate.a, 0.38 if hides else 1.0, delta * 4.0)
	# Agua e vagalumes a 60 por segundo bastam.
	_air_wait -= delta
	if _air_wait <= 0.0:
		_air_wait = maxf(_air_wait + 1.0 / 60.0, 0.0)
		_water.queue_redraw()
		_flies.queue_redraw()
		_leaves.queue_redraw()


# ------------------------------------------------------------------ passagem

## Da para um corpo de raio `r` estar neste ponto do chao?
func is_free(point: Vector3, r := RADIUS) -> bool:
	var px := point.x
	var pz := point.z
	var inside := false
	if px >= Dungeon.SPLIT:
		inside = dungeon != null and dungeon.floor_free(px, pz, r)
	else:
		for area in _areas:
			if px >= area.position.x + r and px <= area.end.x - r and pz >= area.position.y + r and pz <= area.end.y - r:
				inside = true
				break
	if not inside:
		return false
	# So olha os obstaculos vizinhos, nao o mapa inteiro.
	var close: Variant = _near.get(Vector2i(floori(px / BUCKET), floori(pz / BUCKET)))
	if close == null:
		return true
	var p := Vector2(px, pz)
	for rect: Rect2 in close[0]:
		if p.distance_squared_to(p.clamp(rect.position, rect.end)) < r * r:
			return false
	for c: Array in close[1]:
		if p.distance_squared_to(c[0]) < (c[1] + r) * (c[1] + r):
			return false
	return true


## Distribui os obstaculos pelos quadros que eles alcancam.
func _sort_obstacles() -> void:
	for rect in _rects:
		_file(rect, 0, rect)
	for c in _circles:
		_file(Rect2(c[0], Vector2.ZERO).grow(c[1]), 1, c)


func _file(bounds: Rect2, kind: int, what: Variant) -> void:
	var reach := bounds.grow(0.8)
	for x in range(floori(reach.position.x / BUCKET), floori(reach.end.x / BUCKET) + 1):
		for y in range(floori(reach.position.y / BUCKET), floori(reach.end.y / BUCKET) + 1):
			var key := Vector2i(x, y)
			if not _near.has(key):
				_near[key] = [[], []]
			_near[key][kind].append(what)


## Um disparo na altura do peito bate aqui?
func blocks_shot(point: Vector3) -> bool:
	var p := Vector2(point.x, point.z)
	if p.x >= Dungeon.SPLIT:
		if dungeon == null or (not dungeon.floor_at(p.x, p.y) and not _crack(p)):
			return true
	elif not _areas.any(func(a): return a.has_point(p)):
		return true
	if _walls_only.any(func(r): return r.has_point(p)):
		return true
	if p.x < Village.SPLIT and (_decor_walls.any(func(r): return r.has_point(p)) or _decor_circles.any(func(c): return p.distance_to(c[0]) < c[1])):
		return true
	return _circles.any(func(c): return not c[2] and p.distance_to(c[0]) < c[1])


## Fenda estreita no chao (ha chao dos dois lados): o disparo voa por cima dela.
func _crack(p: Vector2) -> bool:
	for axis: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(0.71, 0.71), Vector2(0.71, -0.71)]:
		if _floor_toward(p, axis) and _floor_toward(p, -axis):
			return true
	return false


func _floor_toward(p: Vector2, way: Vector2) -> bool:
	for i in range(1, 9):
		var q := p + way * (i * 0.25)
		if dungeon.floor_at(q.x, q.y):
			return true
	return false


## Anda `offset`; encostando em algo, escorrega pela borda.
func step(from: Vector3, offset: Vector3, r := RADIUS) -> Vector3:
	if offset.length_squared() < 0.0000001:
		return from
	if is_free(from + offset, r) or not is_free(from, r):
		return from + offset
	for angle in [0.5, -0.5, 1.0, -1.0, 1.4, -1.4]:
		var turned := offset.rotated(Vector3.UP, angle) * cos(angle)
		if is_free(from + turned, r):
			return from + turned
	return from


func _build_grid() -> void:
	_grid = _make_grid(BOUNDS)


func _make_grid(bounds: Rect2) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, int(bounds.size.x / CELL), int(bounds.size.y / CELL))
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = bounds.position + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			var at := grid.get_point_position(Vector2i(x, y))
			if not is_free(Vector3(at.x, 0, at.y)):
				grid.set_point_solid(Vector2i(x, y))
	return grid


## A grade de caminhos do lugar onde o ponto esta.
func _grid_for(point: Vector3) -> AStarGrid2D:
	if Village.contains(point):
		return _village_grid
	return _instance_grid if point.x >= Dungeon.SPLIT and _instance_grid != null else _grid


func _cell(point: Vector3, grid: AStarGrid2D) -> Vector2i:
	var corner := grid.offset - Vector2(CELL, CELL) * 0.5
	var cell := Vector2i(((Vector2(point.x, point.z) - corner) / CELL).floor())
	return cell.clamp(Vector2i.ZERO, grid.region.size - Vector2i.ONE)


## Celula livre mais proxima.
func _open_cell(point: Vector3, grid: AStarGrid2D) -> Vector2i:
	var start := _cell(point, grid)
	if not grid.is_point_solid(start):
		return start
	var goal := Vector2(point.x, point.z)
	for ring in range(1, 60):
		var best := Vector2i(-1, -1)
		var nearest := INF
		for dx in range(-ring, ring + 1):
			for dy in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var c := start + Vector2i(dx, dy)
				if not grid.is_in_boundsv(c) or grid.is_point_solid(c):
					continue
				var d := grid.get_point_position(c).distance_squared_to(goal)
				if d < nearest:
					nearest = d
					best = c
		if best.x >= 0:
			return best
	return start


## O ponto livre mais proximo.
func free_spot(point: Vector3) -> Vector3:
	var flat := Vector3(point.x, 0, point.z)
	if is_free(flat):
		return flat
	var grid := _grid_for(flat)
	var at := grid.get_point_position(_open_cell(flat, grid))
	return Vector3(at.x, 0, at.y)


## Da para ir em linha reta?
func sight(a: Vector3, b: Vector3) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / 0.16), 1)
	for i in range(1, steps + 1):
		if not is_free(a.lerp(b, float(i) / steps), RADIUS - 0.005):
			return false
	return true


## Os monstros dividem os calculos de desvio entre os quadros, para nao engasgar.
func take_budget() -> bool:
	if _budget <= 0:
		return false
	_budget -= 1
	return true


## Caminho ate o destino (ou o ponto livre mais perto dele). O primeiro ponto e a origem.
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var goal := free_spot(to)
	var result := PackedVector3Array([from])
	if sight(from, goal):
		result.append(goal)
		return result
	var grid := _grid_for(from)
	var cells := grid.get_point_path(_open_cell(from, grid), _open_cell(goal, grid), true)
	var points: Array[Vector3] = []
	for c in cells:
		points.append(Vector3(c.x, 0, c.y))
	if not points.is_empty() and points.back().distance_to(goal) < CELL * 1.5:
		points.append(goal)
	# Estica o barbante: pula pontos enquanto der para ir em linha reta.
	var anchor := from
	var i := 0
	while i < points.size():
		var reach := i
		for j in range(i + 1, mini(points.size(), i + 28)):
			if sight(anchor, points[j]):
				reach = j
			elif j - reach > 3:
				break
		anchor = points[reach]
		result.append(anchor)
		i = reach + 1
	return result
