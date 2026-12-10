class_name Iso
extends RefCounted
## O jogo pensa em metros (x, z no chao, y para cima); aqui isso vira pixels na tela.
## As medidas sao as mesmas usadas para desenhar as artes (ferramentas/motor.py).

const PPM := 28.0                    # pixels por metro, na horizontal
const PPZ := 28.0 * 0.5735764        # 1 m "para baixo" no chao
const PPY := 28.0 * 0.8191520        # 1 m de altura


const PACE := 0.86                   # passo na tela, em relacao a andar de lado sem correcao


## A camera achata o chao na vertical. Este fator acelera quem anda para cima ou para baixo
## (e segura um pouco quem anda de lado) para a velocidade na tela ser a mesma em todas as direcoes.
static func stretch(direction: Vector3) -> float:
	var seen := Vector2(direction.x, direction.z * PPZ / PPM).length()
	var whole := Vector2(direction.x, direction.z).length()
	if seen < 0.0001:
		return 1.0
	return PACE * whole / seen


static func to_screen(p: Vector3) -> Vector2:
	return Vector2(p.x * PPM, p.z * PPZ - p.y * PPY)


static func to_ground(s: Vector2) -> Vector3:
	return Vector3(s.x / PPM, 0.0, s.y / PPZ)


static var grain := 3.0              # pixels do monitor por pixel do mundo (a camera atualiza)


static func snap(screen: Vector2) -> Vector2:
	return (screen * grain).round() / grain


## Posicao de um no, encaixada na grade da tela para o desenho nao tremer.
static func place(p: Vector3) -> Vector2:
	return snap(to_screen(p))


## Direcao do desenho (0 = de frente para a camera) para um angulo do jogo.
static func direction(angle: float, count: int) -> int:
	return posmod(roundi(angle / (TAU / count)), count)


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Mancha redonda de luz em degraus, para brilhos com cara de pixel art.
static func spot(width: int, height: int, color: Color, steps := 5) -> ImageTexture:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for x in width:
		for y in height:
			var d := Vector2((x + 0.5) / width * 2.0 - 1.0, (y + 0.5) / height * 2.0 - 1.0).length()
			var strength := ceilf(clampf(1.0 - d, 0.0, 1.0) * steps) / steps
			image.set_pixel(x, y, Color(color, color.a * strength))
	return ImageTexture.create_from_image(image)


static var _frames := {}


## Os 4 quadros de um efeito animado (assets/efeitos/<nome>_0..3.png).
## Ficam guardados: textura carregada dentro de um _draw e solta em seguida aparece como um retangulo branco.
static func frames(name: String) -> Array[Texture2D]:
	if not _frames.has(name):
		var list: Array[Texture2D] = []
		for i in 4:
			list.append(load("res://assets/efeitos/%s_%d.png" % [name, i]))
		_frames[name] = list
	return _frames[name]


static func additive() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return material
