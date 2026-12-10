class_name Orb
extends Node2D
## Disparo que voa de um ponto a outro: bola de energia (raio sagrado, magos) ou flecha.

signal arrived

var color := Color(0.35, 0.65, 1.0)
var from := Vector3.ZERO
var to := Vector3.ZERO
var duration := 0.5
var arrow := false
var holy := false            # Raio Sagrado: nucleo dourado com estrela de luz em cruz
var dagger := false          # adaga girando (Leque de Adagas do ladino)
var flame := false           # bola de fogo: rastro de chamas tremulas
var sparkle := false         # energia arcana: faiscas girando em volta do nucleo
var trail := Color(0, 0, 0, 0)    # flecha com rastro colorido (fogo, gelo, poder)
var thrown := ""             # arremesso em arco, girando: "frasco", "bomba" ou "polvora"
var style := ""              # desenho da flecha ("flecha_fogo", "flecha_gelo"...) ou disparo proprio: "chakram", "orbe_arcano"

## Quadros do voo (apontando para a direita no arquivo).
const MISSILE: Array[Texture2D] = [preload("res://assets/efeitos/missil_0.png"), preload("res://assets/efeitos/missil_1.png"),
		preload("res://assets/efeitos/missil_2.png"), preload("res://assets/efeitos/missil_3.png")]
const FIREBALL: Array[Texture2D] = [preload("res://assets/efeitos/bola_fogo_0.png"), preload("res://assets/efeitos/bola_fogo_1.png"),
		preload("res://assets/efeitos/bola_fogo_2.png"), preload("res://assets/efeitos/bola_fogo_3.png")]
const FRAMES_PER_SECOND := 16.0

var _first := randi() % 4        # cada disparo comeca num quadro, para um leque nao bater junto
var _time := 0.0
var _core := Node2D.new()
var _height := 0.0


func _ready() -> void:
	# Bola de fogo e missil sao desenhos: levam a luz do cenario em vez de somar brilho.
	if not arrow and not dagger and not flame and not sparkle and not holy and thrown == "" and style == "":
		_core.material = Iso.additive()
	_core.draw.connect(_draw_core)
	add_child(_core)
	_move(0.0)


func _process(delta: float) -> void:
	_time += delta
	var t := clampf(_time / maxf(duration, 0.01), 0.0, 1.0)
	_move(t)
	if t >= 1.0:
		arrived.emit()
		queue_free()


## O no fica no chao (para a ordem de desenho); o brilho sobe ate a altura do voo.
func _move(t: float) -> void:
	var at := from.lerp(to, t)
	position = Iso.to_screen(Vector3(at.x, 0, at.z))
	_height = at.y * Iso.PPY + (sin(t * PI) * 42.0 if thrown != "" else 0.0)
	_core.queue_redraw()


func _draw_core() -> void:
	var back := (Iso.to_screen(from) - Iso.to_screen(to)).normalized()
	var at := Vector2(0, -_height)
	if thrown != "":
		var spin := Iso.frames(thrown)[(_first + int(_time * 14.0)) % 4]
		_core.draw_texture(spin, (at - spin.get_size() * 0.5).round())
		return
	if style == "chakram" or style == "orbe_arcano":
		# Gira (ou crepita) no lugar enquanto voa: o desenho nao vira para o rumo.
		var piece := Iso.frames(style)[(_first + int(_time * FRAMES_PER_SECOND)) % 4]
		_core.draw_texture(piece, (at - piece.get_size() * 0.5).round())
		return
	if dagger:
		# Faca de arremesso: voa de ponta, com o vento correndo atras.
		var knife := Iso.frames("faca")[(_first + int(_time * FRAMES_PER_SECOND)) % 4]
		var heading := (-back).angle()
		_core.draw_set_transform(at.round(), heading, Vector2(1.0, -1.0 if absf(heading) > PI * 0.5 else 1.0))
		_core.draw_texture(knife, Vector2(-knife.get_width() + 12.0, -knife.get_height() * 0.5))
		_core.draw_set_transform(Vector2.ZERO)
		return
	if flame:
		_draw_art(FIREBALL, at, back, Color(1.0, 0.75, 0.2), Color(0.77, 0.23, 0.05))
		return
	if sparkle:
		_draw_art(MISSILE, at, back, Color(0.85, 0.7, 1.0), Color(0.5, 0.31, 0.75))
		return
	if arrow:
		var shaft := Iso.frames(style if style != "" else "flecha")[(_first + int(_time * FRAMES_PER_SECOND)) % 4]
		var aim := (-back).angle()
		_core.draw_set_transform(at.round(), aim, Vector2(1.0, -1.0 if absf(aim) > PI * 0.5 else 1.0))
		_core.draw_texture(shaft, Vector2(-shaft.get_width() + 6.0, -shaft.get_height() * 0.5))
		_core.draw_set_transform(Vector2.ZERO)
		return
	if holy:
		_draw_art(Iso.frames("raio_sagrado"), at, back, Color(1.0, 0.9, 0.5), Color(0.84, 0.45, 0.1))
		return
	for i in range(6, 0, -1):
		_core.draw_circle((at + back * i * 3.0).round(), 4.0 - i * 0.5, Color(color, 0.1 + 0.05 * (6 - i)))
	var flicker := 1.0 + sin(_time * 50.0) * 0.12
	_core.draw_circle(at.round(), 7.0 * flicker, Color(color, 0.22))
	_core.draw_circle(at.round(), 4.0 * flicker, Color(color, 0.7))
	_core.draw_circle(at.round(), 2.0, Color(1, 1, 1, 0.9))


## Um disparo animado, virado para onde voa (a cabeca fica em `at`), com fagulhas ficando para tras.
func _draw_art(frames: Array[Texture2D], at: Vector2, back: Vector2, hot: Color, cold: Color) -> void:
	var art := frames[(_first + int(_time * FRAMES_PER_SECOND)) % frames.size()]
	var size := art.get_size()
	var side := back.orthogonal()
	for i in 7:
		var age := fposmod(_time * 3.2 + i / 7.0, 1.0)
		var spot := at + back * (12.0 + age * 34.0) + side * sin(i * 2.4 + _time * 11.0) * (2.0 + age * 7.0)
		var dot := 3.0 if age < 0.35 else 2.0
		_core.draw_rect(Rect2(spot.round(), Vector2(dot, dot)), Color(hot.lerp(cold, age), 1.0 - age))
	var angle := (-back).angle()
	var pulse := sin(_time * 30.0)
	# Voando para a esquerda o desenho espelha na vertical, para a luz continuar vindo de cima.
	_core.draw_set_transform(at.round(), angle, Vector2(1.0 + pulse * 0.07, (1.0 - pulse * 0.05) * (-1.0 if absf(angle) > PI * 0.5 else 1.0)))
	_core.draw_texture(art, Vector2(-size.x + 7.0, -size.y * 0.5))
	_core.draw_set_transform(Vector2.ZERO)
