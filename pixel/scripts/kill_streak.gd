extends Control
## Matanca: abates em sequencia. Cada um da XP a mais, e a cada punhado cai um premio.

const WINDOW := 4.0            # segundos para emendar o proximo abate
const SHOW_FROM := 5           # abaixo disso nem aparece
const BONUS_MAX := 50          # % de XP no maximo (1% por abate)
const PRIZE_EVERY := 20        # abates entre um premio e outro
const BIG_EVERY := 3           # cada terceiro premio e raro
const TITLES := [[100, "MASSACRE INFERNAL"], [60, "CARNIFICINA"], [30, "CHACINA"], [0, "MATANÇA"]]
const COLORS := [[100, Color(1.0, 0.35, 0.9)], [60, Color(1.0, 0.3, 0.22)], [30, Color(1.0, 0.6, 0.2)], [0, Color(1.0, 0.86, 0.45)]]

var count := 0
var left := 0.0
var _pop := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Conta um abate. Devolve o premio que ele fechou: "" (nenhum), "magico" ou "raro".
func kill() -> String:
	count += 1
	left = WINDOW
	_pop = 1.0
	visible = count >= SHOW_FROM
	if count % PRIZE_EVERY != 0:
		return ""
	return "raro" if (count / PRIZE_EVERY) % BIG_EVERY == 0 else "magico"


func xp_factor() -> float:
	return 1.0 + (mini(count, BONUS_MAX) / 100.0 if count >= SHOW_FROM else 0.0)


func stop() -> void:
	count = 0
	left = 0.0
	visible = false


func _process(delta: float) -> void:
	if count == 0:
		return
	left -= delta
	_pop = maxf(_pop - delta * 6.0, 0.0)
	if left <= 0.0:
		stop()
	queue_redraw()


func _pick(table: Array) -> Variant:
	for row in table:
		if count >= row[0]:
			return row[1]
	return table[-1][1]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var color: Color = _pick(COLORS)
	var right := size.x - 24.0
	var top := size.y * 0.36
	var number := "x%d" % count
	var big := 40 + roundi(_pop * 10.0)
	_text(font, Vector2(right, top), _pick(TITLES), 18, color)
	_text(font, Vector2(right, top + 42.0), number, big, Color.WHITE.lerp(color, 1.0 - _pop))
	_text(font, Vector2(right, top + 72.0), "+%d%% XP" % mini(count, BONUS_MAX), 15, Color(0.7, 0.95, 0.65))
	# o tempo que resta para emendar o proximo
	var bar := Rect2(right - 130.0, top + 80.0, 130.0, 5.0)
	draw_rect(bar.grow(1), Color(0, 0, 0, 0.8))
	var fill := bar.size.x * clampf(left / WINDOW, 0.0, 1.0)
	draw_rect(Rect2(bar.end.x - fill, bar.position.y, fill, bar.size.y), color)
	_text(font, Vector2(right, top + 104.0), "prêmio em %d" % (PRIZE_EVERY - count % PRIZE_EVERY), 13, Color(0.85, 0.8, 0.68))


## Texto alinhado pela direita, com contorno.
func _text(font: Font, at: Vector2, text: String, points: int, color: Color) -> void:
	var from := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x, 0.0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 6, Color.BLACK)
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
