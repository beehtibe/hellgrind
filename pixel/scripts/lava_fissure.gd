class_name LavaFissure
extends Node2D
## A fenda de lava do Chefe Mundial (BossMechanics._fissures): o chao racha aos poucos durante o aviso,
## estoura em lava com jorros, ferve um tempo e esfria. A arte vem do ChatGPT (ferramentas/recortar_fissura.py):
## a fenda vista de cima, deitada sobre o chao em pedacos que seguem o zigue-zague.

const FOLDER := "res://assets/cenario/fissura/"
const OPENING := [0, 1, 2, 3]       # durante o aviso: so racha
const BURST := [4, 5]               # o estouro
const LOOP := [6, 7, 8, 9]          # a lava fervendo
const COOL := [10, 11]              # esfriando
const LOOP_FPS := 7.0
const JETS := 6                     # quadros do jorro de lava
const OVERLAP := 1.3                # cada pedaco passa um pouco do seguinte (as pontas afinam)
const PIECE := 5.0                  # comprimento de cada pedaco, em metros
const THICK := 1.6                  # o desenho e mais largo que a faixa que mata (as lascas da borda)

static var _frames: Array = []
static var _jets: Array = []

var points: PackedVector3Array
var width := 1.7
var warn := 2.0                     # segundos de aviso (o chao rachando)
var lasts := 7.0                    # segundos de lava aberta
var still := false                  # rachadura de enfeite (a arena em ruinas): ferve devagar e nao some

var _pieces: Array = []             # Sprite2D de cada pedaco
var _offsets: Array = []            # cada pedaco ferve num tempo proprio
var _age := 0.0
var _lights: Array = []


static func ready_art() -> bool:
	return ResourceLoader.exists(FOLDER + "fenda_00.png")


static func _load() -> void:
	if not _frames.is_empty():
		return
	for i in 12:
		_frames.append(load(FOLDER + "fenda_%02d.png" % i))
	for i in JETS:
		_jets.append(load(FOLDER + "jorro_%02d.png" % i))


func _ready() -> void:
	_load()
	z_index = -1
	var origin: Vector3 = points[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([origin.x, origin.z])
	var size: Vector2 = _frames[0].get_size()
	# Pedacos longos amostrados ao longo da fenda (nao um por quina): repete menos o desenho.
	var total := 0.0
	for i in points.size() - 1:
		total += Iso.flat(points[i], points[i + 1])
	var count := maxi(roundi(total / PIECE), 1)
	var step := total / count
	for k in count:
		var middle := _along(step * (k + 0.5))
		var ahead := _along(minf(step * (k + 1.0), total))
		var behind := _along(step * k)
		var dir := Vector3(ahead.x - behind.x, 0, ahead.z - behind.z).normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		var piece := Sprite2D.new()
		piece.texture = _frames[0]
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# Deita o desenho (visto de cima) no chao isometrico: o eixo x segue a fenda, o y atravessa.
		# Espelhado ao acaso nos dois eixos, para os pedacos vizinhos nao ficarem iguais.
		var flip_x := 1.0 if rng.randf() < 0.5 else -1.0
		var flip_y := 1.0 if rng.randf() < 0.5 else -1.0
		var x_axis := Iso.to_screen(dir * step * OVERLAP * flip_x) / size.x
		var y_axis := Iso.to_screen(side * width * THICK * flip_y) / size.y
		piece.transform = Transform2D(x_axis, y_axis, Iso.to_screen(middle - origin))
		add_child(piece)
		_pieces.append(piece)
		_offsets.append(rng.randf() * 10.0)
		var host := get_parent() as World
		if host != null and k % 2 == 0:
			var light: PointLight2D = host.add_light(Vector3.ZERO, Color(1.0, 0.45, 0.1), 3.4, 0.0, self)
			light.position = piece.position
			_lights.append(light)


## O ponto da fenda a `distance` do comeco.
func _along(distance: float) -> Vector3:
	var left := distance
	for i in points.size() - 1:
		var piece := Iso.flat(points[i], points[i + 1])
		if left <= piece or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf(left / maxf(piece, 0.001), 0.0, 1.0))
		left -= piece
	return points[-1]


func _process(delta: float) -> void:
	_age += delta
	if still:
		for k in _pieces.size():
			_pieces[k].texture = _frames[LOOP[int((_age + _offsets[k]) * 2.5) % LOOP.size()]]
		for light: PointLight2D in _lights:
			light.energy = 0.55 + 0.1 * sin(_age * 3.0)
		return
	var total := warn + lasts
	if _age >= total + 1.2:
		queue_free()
		return
	var glow := 0.0
	for k in _pieces.size():
		var piece: Sprite2D = _pieces[k]
		var frame: int
		if _age < warn:
			# Racha de uma ponta a outra conforme o aviso enche.
			var spread := clampf(_age / warn * 1.25 - float(k) / _pieces.size() * 0.25, 0.0, 0.999)
			frame = OPENING[int(spread * OPENING.size())]
			glow = 0.25
		elif _age < warn + 0.3:
			frame = BURST[0 if _age < warn + 0.15 else 1]
			glow = 1.3
		elif _age < total:
			frame = LOOP[int((_age + _offsets[k]) * LOOP_FPS) % LOOP.size()]
			glow = 0.9 + 0.15 * sin(_age * 6.0 + k)
		else:
			frame = COOL[0 if _age < total + 0.6 else 1]
			glow = 0.3
		piece.texture = _frames[frame]
	modulate.a = 1.0 if _age < total + 0.6 else clampf((total + 1.2 - _age) / 0.6, 0.0, 1.0)
	for light: PointLight2D in _lights:
		light.energy = glow


## O estouro: jorros de lava sobem ao longo da fenda.
func erupt(world: Node) -> void:
	_load()
	for i in range(0, points.size(), 2):
		var jet := AnimatedSprite2D.new()
		var frames := SpriteFrames.new()
		frames.set_animation_loop("default", false)
		frames.set_animation_speed("default", 14.0)
		for texture in _jets:
			frames.add_frame("default", texture)
		jet.sprite_frames = frames
		jet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var height: float = _jets[0].get_size().y
		jet.offset = Vector2(0, -height * 0.5)
		jet.scale = Vector2.ONE * (0.55 + 0.25 * ((i * 7) % 3) / 2.0)
		jet.position = Iso.to_screen(points[i])
		jet.z_index = 4
		world.add_child(jet)
		jet.play()
		jet.animation_finished.connect(jet.queue_free)
