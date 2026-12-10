class_name ForgeFx
extends Node2D
## O que se mexe na forja da vila, de leve: fumaca na chamine, brasas saltando da boca do forno e o
## brilho do fogo respirando. E filho do desenho dela: as posicoes sao em pixels a partir da ancora.
## Com `fire` desligado fica so a fumaca (as chamines das casas).

const MOUTH := Vector2(-2, -40)

var fire := true
var chimney := Vector2(14, -79)

var _glow: Sprite2D
var _puff: Texture2D
var _spark: Texture2D
var _clock := 0.0
var _smoke_in := 0.0
var _ember_in := 0.0


func _ready() -> void:
	var round_puff := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		for x in 9:
			var far := Vector2(x - 4, y - 4).length()
			if far <= 4.2:
				round_puff.set_pixel(x, y, Color(1, 1, 1, 1.0 if far <= 2.6 else 0.55))
	_puff = ImageTexture.create_from_image(round_puff)
	var dot := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	_spark = ImageTexture.create_from_image(dot)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	var soft := GradientTexture2D.new()
	soft.gradient = fade
	soft.width = 34
	soft.height = 28
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	_glow = Sprite2D.new()
	_glow.texture = soft
	_glow.material = Iso.additive()
	_glow.position = MOUTH
	add_child(_glow)
	_glow.visible = fire


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	var breath := 0.2 + 0.05 * sin(_clock * 3.1) + 0.035 * sin(_clock * 7.7)
	_glow.modulate = Color(1.0, 0.5, 0.14, breath)
	_smoke_in -= delta
	if _smoke_in <= 0.0:
		_smoke_in = randf_range(0.45, 0.7) * (1.0 if fire else 1.8)
		_smoke()
	_ember_in -= delta
	if fire and _ember_in <= 0.0:
		_ember_in = randf_range(0.25, 0.9)
		_ember()


func _smoke() -> void:
	var puff := Sprite2D.new()
	puff.texture = _puff
	puff.position = chimney + Vector2(randf_range(-2.0, 2.0), 0.0)
	var shade := randf_range(0.42, 0.55)
	puff.modulate = Color(shade, shade, shade + 0.03, 0.0)
	puff.scale = Vector2.ONE * 0.7
	add_child(puff)
	var seconds := randf_range(2.6, 3.4)
	var rise := puff.create_tween()
	rise.tween_property(puff, "position", puff.position + Vector2(randf_range(8.0, 18.0), randf_range(-38.0, -28.0)), seconds)
	rise.parallel().tween_property(puff, "scale", Vector2.ONE * randf_range(1.5, 2.0), seconds)
	var fade := puff.create_tween()
	fade.tween_property(puff, "modulate:a", 0.34, seconds * 0.2)
	fade.tween_property(puff, "modulate:a", 0.0, seconds * 0.8)
	fade.tween_callback(puff.queue_free)


func _ember() -> void:
	var ember := Sprite2D.new()
	ember.texture = _spark
	ember.material = Iso.additive()
	ember.position = MOUTH + Vector2(randf_range(-7.0, 7.0), randf_range(0.0, 6.0)).round()
	ember.modulate = Color(1.0, randf_range(0.55, 0.8), 0.2, 0.95)
	add_child(ember)
	var seconds := randf_range(0.5, 1.1)
	var fly := ember.create_tween()
	fly.tween_property(ember, "position", ember.position + Vector2(randf_range(-9.0, 9.0), randf_range(-20.0, -7.0)), seconds)
	fly.parallel().tween_property(ember, "modulate:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	fly.tween_callback(ember.queue_free)
