class_name DeathNotice
extends Control
## Ao cair: "Você morreu", quem matou e com que tipo de dano. Some quando o heroi renasce.

const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const BRONZE := Color(0.55, 0.4, 0.22)

var killer := ""
var kind := ""
var kind_color := Color.WHITE
var _time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 12
	visible = false


func show_death(by: String, element: String) -> void:
	var info: Dictionary = Items.ELEMENTS.get(element, {"name": "Físico", "color": Color(0.9, 0.9, 0.9)})
	killer = by
	kind = info.name
	kind_color = info.color
	_time = 0.0
	visible = true


func hide_death() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	var fade := clampf(_time / 0.8, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.25, 0.0, 0.0, 0.5 * fade))
	var font := ThemeDB.fallback_font
	var middle := Vector2(view.x * 0.5, view.y * 0.36)
	var band := Rect2(0, middle.y - 62.0, view.x, 150.0)
	draw_rect(band, Color(0, 0, 0, 0.7 * fade))
	draw_line(band.position, Vector2(view.x, band.position.y), Color(BRONZE, fade), 2.0)
	draw_line(band.end, Vector2(0, band.end.y), Color(BRONZE, fade), 2.0)
	_centered(font, middle, "VOCÊ MORREU", 54, Color(0.85, 0.15, 0.12, fade))
	_centered(font, middle + Vector2(0, 40), "Morto por  %s" % killer, 22, Color(PARCHMENT, fade))
	_centered(font, middle + Vector2(0, 72), "Tipo de dano:  %s" % kind, 20, Color(kind_color, fade))


func _centered(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Color(0, 0, 0, color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
