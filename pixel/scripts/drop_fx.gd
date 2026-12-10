class_name DropFx
extends Node2D
## Efeito do item no chao: cada degrau de raridade ganha mais coisa que o anterior.
## 0 comum, 1 material, 2 magico, 3 raro, 4 conjunto, 5 unico.
## Tudo e desenhado em blocos de 1 pixel do mundo, para ficar com cara de pixel art.

const FLAT := 0.5736          # o chao visto pela camera (o mesmo de Iso.PPZ / Iso.PPM)
const BURST := 0.7            # segundos da explosao de queda

# Por degrau: altura e largura do facho, raio do halo, fagulhas, estrelas e raios no chao.
const TALL := [0, 0, 36, 58, 82, 128]
const WIDE := [0, 0, 7, 9, 11, 15]
const HALO := [9, 12, 15, 19, 23, 30]
const MOTES := [0, 0, 3, 7, 12, 22]
const STARS := [0, 0, 0, 2, 4, 7]
const RAYS := [0, 0, 0, 0, 6, 10]

static var _halos := {}
static var _beams := {}

var rank := 0
var color := Color.WHITE

var _age := 100.0
var _time := randf() * 10.0
var _floor := Node2D.new()      # no chao, atras de quem passa por cima
var _body := Node2D.new()       # corpo do facho em cor cheia: aparece mesmo em piso claro
var _light := Node2D.new()      # luz somada por cima


## Quanto o item chama atencao no chao.
static func rank_of(item: Dictionary) -> int:
	if item.quality == "unico" or item.has("runeword"):
		return 5
	match item.kind:
		"gema", "reliquia":
			return [1, 2, 3, 5][item.grade]
		"runa":
			return 2
		"fragmento":
			return 1
		"nucleo", "essencia":
			return 4
		"orbe":
			if item.icon == "orbe_exaltacao":
				return 5
			return 4 if item.icon in ["orbe_engaste", "orbe_destino", "orbe_purificacao", "orbe_selo", "orbe_criacao"] else 3
	match item.quality:
		"conjunto":
			return 4
		"raro":
			return 3
		"magico":
			return 2
	return 1 if item.get("sockets", 0) > 0 else 0


## `fresh` = acabou de cair: toca a explosao.
func setup(item: Dictionary, fresh: bool) -> void:
	rank = rank_of(item)
	color = item.color
	if fresh and rank >= 2:
		_age = 0.0


func _ready() -> void:
	_floor.z_index = -1
	_floor.material = Iso.additive()
	_light.material = Iso.additive()
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_body.material = unshaded
	for layer in [_floor, _body, _light]:
		add_child(layer)
	_floor.draw.connect(_draw_floor)
	_body.draw.connect(_draw_body)
	_light.draw.connect(_draw_light)


func _process(delta: float) -> void:
	_time += delta
	_age += delta
	_floor.queue_redraw()
	_body.queue_redraw()
	_light.queue_redraw()


## 0 -> 1 enquanto o facho sobe, passando um pouco do tamanho antes de assentar.
func _rise() -> float:
	var t := clampf(_age / 0.35, 0.0, 1.0) - 1.0
	return 1.0 + t * t * (2.7 * t + 1.7)


func _dot(layer: Node2D, at: Vector2, tint: Color, size := 1.0) -> void:
	layer.draw_rect(Rect2((at - Vector2.ONE * floorf(size * 0.5)).round(), Vector2.ONE * size), tint)


## Anel deitado no chao. `dashes` > 0 = tracejado, girando por `turn`.
func _ring(radius: float, tint: Color, dashes := 0, turn := 0.0, size := 1.0) -> void:
	var count := int(radius * 5.0)
	for i in count:
		var along := float(i) / count
		if dashes > 0 and fposmod(along * dashes, 1.0) > 0.55:
			continue
		var angle := along * TAU + turn
		_dot(_floor, Vector2(cos(angle), sin(angle) * FLAT) * radius, tint, size)


func _draw_floor() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)
	var radius: float = HALO[rank] * (1.0 + 0.12 * pulse)
	var halo := _halo(HALO[rank])
	var size := Vector2(radius, radius * FLAT) * 2.0
	var strength: float = [0.28, 0.55, 0.65, 0.75, 0.85, 0.95][rank]
	_floor.draw_texture_rect(halo, Rect2(-size * 0.5, size), false, Color(color, strength))

	# Raios girando devagar (conjunto e unico).
	for i in RAYS[rank]:
		var angle: float = TAU * i / RAYS[rank] + _time * 0.5
		var reach: float = HALO[rank] * (1.55 if i % 2 == 0 else 1.15) * (0.9 + 0.2 * pulse) * minf(_rise(), 1.2)
		var way := Vector2(cos(angle), sin(angle) * FLAT)
		for step in range(7, int(reach)):
			var fade := 1.0 - step / reach
			_dot(_floor, way * step, Color(color, fade * 0.9), 2.0 if fade > 0.55 else 1.0)

	if rank >= 3:
		_ring(HALO[rank] * 0.72, Color(color, 0.75), 4 + rank, _time * 1.1)
	if rank >= 4:
		_ring(HALO[rank] * 1.05, Color(color, 0.45), 14, -_time * 0.7)
	# Ondas que saem do item.
	if rank >= 5:
		for i in 2:
			var wave := fposmod(_time * 0.6 + i * 0.5, 1.0)
			_ring(8.0 + wave * 38.0, Color(color.lerp(Color.WHITE, 0.3), (1.0 - wave) * 0.8))

	# Explosao de queda.
	if _age < BURST:
		var t := _age / BURST
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		_ring(6.0 + out * rank * 13.0, Color(color.lerp(Color.WHITE, 0.5), 1.0 - t), 0, 0.0, 2.0)
		if rank >= 4:
			_ring(3.0 + out * rank * 8.0, Color(color, 1.0 - t), 0, 0.0, 2.0)


func _draw_body() -> void:
	if rank < 2:
		return
	var tall: float = TALL[rank] * _rise()
	var wide: float = WIDE[rank]
	var beam := _beam(WIDE[rank], TALL[rank])
	_body.draw_texture_rect(beam, Rect2(-ceilf(wide * 0.5), -tall, wide, tall), false, Color(color, 0.55))


func _draw_light() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)
	var white := color.lerp(Color.WHITE, 0.65)

	if rank >= 2:
		var tall: float = TALL[rank] * _rise()
		var wide: float = WIDE[rank] + roundf(pulse * 2.0)
		var beam := _beam(WIDE[rank], TALL[rank])
		_light.draw_texture_rect(beam, Rect2(-ceilf(wide * 0.5), -tall, wide, tall), false, Color(color, 0.65 + 0.35 * pulse))
		# Miolo claro dentro do facho.
		var thin := 1.0 if rank < 4 else 3.0
		_light.draw_texture_rect(beam, Rect2(-ceilf(thin * 0.5), -tall * 0.85, thin, tall * 0.85), false, Color(white, 0.9))
		# Aura larga e fraca em volta (unico).
		if rank >= 5:
			_light.draw_texture_rect(beam, Rect2(-wide, -tall * 0.75, wide * 2.0, tall * 0.75), false, Color(color, 0.3))

	# Fagulhas subindo em volta do facho.
	for i in MOTES[rank]:
		var speed := 0.35 + _noise(i, 1) * 0.45
		var life := fposmod(_time * speed + _noise(i, 2), 1.0)
		var side: float = (_noise(i, 3) * 2.0 - 1.0) * HALO[rank] * 0.75
		var at := Vector2(side + sin(_time * 2.0 + i) * 2.0, (_noise(i, 4) - 0.5) * 8.0 - life * TALL[rank] * 0.85)
		var fade := sin(life * PI)
		_dot(_light, at, Color(white if i % 3 == 0 else color, fade), 2.0 if i % 4 == 0 else 1.0)

	# Estrelas em cruz piscando.
	for i in STARS[rank]:
		var clock: float = _time * 0.9 + float(i) / STARS[rank]
		var blink := fposmod(clock, 1.0)
		if blink > 0.5:
			continue
		var seed_at: int = i * 31 + int(clock)
		var at := Vector2((_noise(seed_at, 5) * 2.0 - 1.0) * HALO[rank], -_noise(seed_at, 6) * TALL[rank] * 0.65)
		_star(at.round(), 1 + int(sin(blink * 2.0 * PI) * (2.0 if rank >= 5 else 1.4)), white)

	# Duas luzes girando em volta do item (unico).
	if rank >= 5:
		for i in 2:
			for tail in 7:
				var angle := _time * 3.0 + PI * i - tail * 0.17
				var at := Vector2(cos(angle) * 16.0, sin(angle) * 16.0 * FLAT - 9.0)
				_dot(_light, at, Color(white if tail == 0 else color, 1.0 - tail / 7.0), 2.0 if tail < 3 else 1.0)

	# Ponto que marca o item.
	if rank == 0:
		_dot(_light, Vector2(0, -1), Color(color, 0.7), 2.0)
		if fposmod(_time, 1.8) < 0.3:
			_star(Vector2(0, -1), 2, color)
	else:
		_light.draw_rect(Rect2(-3, -2, 6, 3), Color(color, 0.9))
		_light.draw_rect(Rect2(-2, -3, 4, 5), Color(color, 0.9))
		_light.draw_rect(Rect2(-1, -2, 2, 3), Color.WHITE)
		if rank >= 4:
			_star(Vector2(0, -1), 5 + int(pulse * (rank - 2)), Color(white, 0.85))

	# Clarao e estilhacos da queda.
	if _age < BURST:
		var t := _age / BURST
		var out := 1.0 - (1.0 - t) * (1.0 - t)
		if t < 0.4:
			_star(Vector2(0, -2), int(rank * 5 * (1.0 - t / 0.4)) + 2, Color(white, 1.0 - t / 0.4))
		for i in rank * 7:
			var angle := _noise(i, 7) * TAU
			var reach := (0.4 + _noise(i, 8) * 0.6) * rank * 11.0
			var hop := sin(t * PI) * (6.0 + _noise(i, 9) * rank * 7.0)
			var at := Vector2(cos(angle), sin(angle) * FLAT) * reach * out - Vector2(0, hop)
			_dot(_light, at, Color(white if i % 2 == 0 else color, 1.0 - t), 2.0 if i % 3 == 0 else 1.0)


func _star(at: Vector2, arm: int, tint: Color) -> void:
	for i in range(-arm, arm + 1):
		var faded := Color(tint, tint.a * (1.0 - absf(i) / (arm + 1.0)))
		_light.draw_rect(Rect2(at + Vector2(i, 0), Vector2.ONE), faded)
		if i != 0:
			_light.draw_rect(Rect2(at + Vector2(0, i), Vector2.ONE), faded)


## Numero fixo de 0 a 1 para cada fagulha, sem sortear a cada quadro.
static func _noise(i: int, channel: int) -> float:
	return fposmod(sin(i * 12.9898 + channel * 78.233) * 43758.5453, 1.0)


static func _halo(radius: int) -> ImageTexture:
	if not _halos.has(radius):
		_halos[radius] = Iso.spot(radius * 2, int(radius * 2 * FLAT), Color.WHITE, 5)
	return _halos[radius]


## Facho branco em degraus (a cor vem na hora de desenhar): forte no meio e embaixo.
static func _beam(wide: int, tall: int) -> ImageTexture:
	var key := Vector2i(wide, tall)
	if not _beams.has(key):
		var image := Image.create(wide, tall, false, Image.FORMAT_RGBA8)
		for x in wide:
			for y in tall:
				var side := 1.0 - absf((x + 0.5) / wide * 2.0 - 1.0)
				var up := pow((y + 1.0) / tall, 0.9)
				var strength := ceilf(minf(side * 1.5, 1.0) * up * 6.0) / 6.0
				image.set_pixel(x, y, Color(1, 1, 1, strength))
		_beams[key] = ImageTexture.create_from_image(image)
	return _beams[key]
