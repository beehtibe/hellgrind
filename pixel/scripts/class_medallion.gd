class_name ClassMedallion
extends Button
## Botao redondo de uma classe. O escolhido cresce, brilha na cor da classe e ganha pontos girando.
## A arte vem do ChatGPT (ferramentas/recortar_medalhoes.py).

const SIZE := Vector2(160, 160)
const CENTER := Vector2(80, 66)
const TONE := {"paladino": Color(1.0, 0.78, 0.32), "ladino": Color(0.93, 0.27, 0.38),
		"arqueiro": Color(0.45, 0.88, 0.38), "mago": Color(0.4, 0.65, 1.0)}

var id := ""
var picked := false
var _art: Texture2D
var _lift := 0.0           # 0 = parado, 1 = escolhido
var _clock := 0.0


func _init(class_id: String) -> void:
	id = class_id
	_art = load("res://assets/ui/classes/%s.png" % id)
	size = SIZE
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_clock += delta
	var goal := 1.0 if picked else (0.45 if is_hovered() else 0.0)
	_lift = move_toward(_lift, goal, delta * 5.0)
	queue_redraw()


func _draw() -> void:
	var tone: Color = TONE[id]
	var center := CENTER - Vector2(0, _lift * 8.0)
	var side := 104.0 + _lift * 24.0
	var radius := side * 0.5
	if picked:
		var pulse := 0.75 + 0.25 * sin(_clock * 5.0)
		for k in 6:
			draw_circle(center, radius + 2.0 + k * 4.0, Color(tone, 0.09 * pulse))
	draw_circle(center + Vector2(0, 6), radius - 1.0, Color(0, 0, 0, 0.5))
	draw_texture_rect(_art, Rect2((center - Vector2(radius, radius)).round(), Vector2(side, side).round()), false,
			Color.WHITE.darkened(0.45 * (1.0 - _lift)))
	if picked:
		for k in 4:
			var spot := center + Vector2.from_angle(_clock * 1.4 + TAU * k / 4.0) * (radius + 3.0)
			draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -7), spot + Vector2(6, 0), spot + Vector2(0, 7), spot + Vector2(-6, 0)]),
					Color(1.0, 0.93, 0.7))
	var font := get_theme_default_font()
	var size_px := 23 if picked else 19
	var at := Vector2(0, 152)
	draw_string_outline(font, at, Skills.CLASS_NAMES[id], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, size_px, 7, Color(0.05, 0.02, 0.01))
	draw_string(font, at, Skills.CLASS_NAMES[id], HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, size_px,
			TitleScreen.GOLD if picked else TitleScreen.PARCHMENT)
