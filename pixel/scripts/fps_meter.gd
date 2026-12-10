class_name FpsMeter
extends Label
## Mostrador de desempenho no canto inferior direito (F3 mostra ou esconde).

const INTERVAL := 0.5

var bestiary: Bestiary

var _time := 0.0
var _worst := 0.0


func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 6)
	text = "FPS ..."


func _process(delta: float) -> void:
	_time += delta
	_worst = maxf(_worst, delta)
	var view := get_viewport_rect().size
	position = view - size - Vector2(12, 8)
	if _time < INTERVAL:
		return
	var fps := Engine.get_frames_per_second()
	var near := bestiary.monsters.filter(func(m): return Iso.flat(m.pos, bestiary.player.pos) < Monster.SLEEP).size()
	text = "FPS %d\npior quadro %.1f ms\nmonstros ativos %d  (de %d)\ndesenhos %d" % [
			fps, _worst * 1000.0, near, bestiary.monsters.size(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	# O que se sente como engasgo e o pior quadro, nao a media.
	var color := Color(0.5, 1.0, 0.5)
	if fps < 55 or _worst > 0.033:
		color = Color(1.0, 0.4, 0.35)
	elif fps < 100 or _worst > 0.018:
		color = Color(1.0, 0.85, 0.35)
	add_theme_color_override("font_color", color)
	reset_size()
	_time = 0.0
	_worst = 0.0
