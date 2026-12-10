class_name DaggerOrbit
extends Node2D
## Tempestade de Laminas: adagas que voam sozinhas em volta do heroi. Filho do Player.
## Aqui so se desenha e se calcula onde cada adaga esta; quem fere e o main.

const SPEED := 3.4          # radianos por segundo
const RADIUS := 1.45        # metros
const HEIGHT := 1.0         # metros do chao

var count := 0
var left := 0.0
var angle := 0.0
var tint := Color(0.86, 0.9, 0.96)

var _clock := 0.0
var _show := 0.0


func _ready() -> void:
	z_index = 1
	visible = false


func active() -> bool:
	return left > 0.0 and count > 0


## Onde esta a adaga i, em relacao ao heroi (no chao).
func offset(i: int) -> Vector3:
	var a := angle + TAU * i / maxi(count, 1)
	return Vector3(cos(a), 0.0, sin(a)) * RADIUS


func _process(delta: float) -> void:
	_clock += delta
	if left > 0.0:
		left -= delta
		angle += SPEED * delta
	_show = move_toward(_show, 1.0 if active() else 0.0, delta * 4.0)
	visible = _show > 0.01
	queue_redraw()


func _draw() -> void:
	var art := Iso.frames("adaga_sombra")
	var poisoned := tint.g > tint.r + 0.2
	var shade := Color(0.7, 1.35, 0.55, _show) if poisoned else Color(1.15, 1.15, 1.2, _show)
	for i in count:
		var a := angle + TAU * i / maxi(count, 1)
		var bob := sin(_clock * 4.0 + i * 1.7) * 0.07
		var lift := Vector2(0, -(HEIGHT + bob) * Iso.PPY)
		var heading := Iso.to_screen(Vector3(-sin(a), 0.0, cos(a))).angle()
		var blade: Texture2D = art[(i + int(_clock * 14.0)) % 4]
		draw_set_transform((Iso.to_screen(offset(i)) + lift).round(), heading, Vector2(1.0, -1.0 if absf(heading) > PI * 0.5 else 1.0))
		draw_texture(blade, Vector2(-blade.get_width() + 12.0, -blade.get_height() * 0.5), shade)
	draw_set_transform(Vector2.ZERO)
