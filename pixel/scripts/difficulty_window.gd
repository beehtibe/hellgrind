extends Control
## A janela do Monumento: as dificuldades numa linha do tempo, cada uma com a sua caveira, e uma tabela do que muda.
## Artes (ChatGPT): assets/ui/dificuldade/ (ferramentas/recortar_dificuldade.py, na raiz).
## Sem class_name de proposito: o main carrega este arquivo com preload.

const SIZE := Vector2(1080.0, 720.0)
const FOLDER := "res://assets/ui/dificuldade/"
const SKULLS := ["normal", "dificil", "pesadelo", "calvario", "inferno"]
const COLORS := [Color(0.95, 0.89, 0.72), Color(1.0, 0.72, 0.28), Color(0.78, 0.55, 1.0), Color(0.45, 0.75, 1.0), Color(1.0, 0.38, 0.26)]
const PHRASES := [["A jornada", "como ela é."], ["Eles revidam", "com mais força."], ["Os mortos", "aprenderam a caçar."],
		["Cada passo", "cobra sangue."], ["Nada aqui", "perdoa."]]

# Tudo fica dentro da moldura: os braseiros ocupam os cantos de baixo (x < 100 e x > 990, abaixo de y 550)
# e as correntes os de cima.
const LABELS_X := 82.0                # os nomes das linhas ficam uma vez so, a esquerda
const LABELS_WIDE := 164.0
const COLUMN := 142.0                 # largura de cada dificuldade
const FIRST := 250.0                  # onde comeca a primeira
const STEP := 146.0
const TITLE_Y := 150.0
const LINE_Y := 228.0                 # a linha do tempo passa no meio das caveiras
const NAME_Y := 314.0
const CARD := Rect2(0, 324, COLUMN, 222)
const ROWS_Y := 370.0                 # primeira linha da tabela
const ROW := 25.0                     # 7 linhas cabem no cartao
const BUTTON := Rect2(10, 554, 122, 38)
const CLOSE := Rect2(962, 136, 48, 48)

var anchor := Vector3.INF             # afastar-se daqui fecha a janela
var journey: Journey
var on_pick := Callable()             # recebe a dificuldade escolhida

var _frame: Texture2D
var _close: Texture2D
var _padlock: Texture2D
var _skulls: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 8
	visible = false
	_frame = load(FOLDER + "moldura.png")
	_close = load(FOLDER + "fechar.png")
	_padlock = load("res://assets/ui/icones/forja_trancado.png")   # o mesmo cadeado da forja
	for skull in SKULLS:
		_skulls.append(load(FOLDER + "caveira_%s.png" % skull))


func open(from: Journey, at: Vector3, pick: Callable) -> void:
	journey = from
	anchor = at
	on_pick = pick
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func _k() -> float:
	var view := get_viewport_rect().size
	return minf(1.0, minf((view.x - 20.0) / SIZE.x, (view.y - 20.0) / SIZE.y))


func panel_rect() -> Rect2:
	var fit := SIZE * _k()
	return Rect2(((get_viewport_rect().size - fit) * 0.5).floor(), fit)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


func _column_x(which: int) -> float:
	return FIRST + which * STEP


## Area do botao, ja na tela.
func button_rect(which: int) -> Rect2:
	var k := _k()
	return Rect2(panel_rect().position + (BUTTON.position + Vector2(_column_x(which), 0)) * k, BUTTON.size * k)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed:
		return
	if not panel_rect().has_point(event.position):
		if event.button_index == MOUSE_BUTTON_LEFT:
			close()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _close_rect().has_point(event.position):
		close()
		return
	for which in Progress.DIFFICULTIES.size():
		if button_rect(which).has_point(event.position) and which <= journey.unlocked and which != journey.difficulty:
			close()
			if on_pick.is_valid():
				on_pick.call(which)
			return


func _close_rect() -> Rect2:
	var k := _k()
	return Rect2(panel_rect().position + CLOSE.position * k, CLOSE.size * k)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


# ------------------------------------------------------------------------ desenho

## As linhas da explicacao: [o que, valor nesta dificuldade].
func _facts(which: int) -> Array:
	var info: Dictionary = Progress.DIFFICULTIES[which]
	var more := func(factor: float): return "normal" if is_equal_approx(factor, 1.0) else "+%d%%" % roundi((factor - 1.0) * 100.0)
	var plus := func(value: int): return "normal" if value == 0 else "+%d%%" % value
	var last: int = Campaign.level_of(Progress.LAST_BOSS)
	return [
		["Nível dos monstros", "%d a %d" % [Progress.scaled_level(1, which), Progress.scaled_level(last, which)]],
		["Vida dos monstros", more.call(info.life)],
		["Dano dos monstros", more.call(info.damage)],
		["Resistência exigida", plus.call(info.resist)],
		["Achado de itens", plus.call(info.find)],
		["Poderes por elite", str(info.powers)],
		["Bichos por grupo", "+%d" % int(info.get("crowd", 0))],
	]


func _draw() -> void:
	var panel := panel_rect()
	var k := _k()
	var mouse := (get_viewport().get_mouse_position() - panel.position) / k
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.6))
	draw_set_transform(panel.position, 0.0, Vector2(k, k))     # daqui em diante, nas medidas de SIZE
	draw_texture_rect(_frame, Rect2(Vector2.ZERO, SIZE), false)
	_text(Vector2(SIZE.x * 0.5, TITLE_Y), "ESCOLHA A DIFICULDADE", 34, Color(1.0, 0.84, 0.46))

	# A linha do tempo: acesa ate onde ja foi liberado.
	for which in Progress.DIFFICULTIES.size() - 1:
		var from := Vector2(_column_x(which) + COLUMN * 0.5 + 62, LINE_Y)
		var to := Vector2(_column_x(which + 1) + COLUMN * 0.5 - 62, LINE_Y)
		var open_way: bool = which + 1 <= journey.unlocked
		var color: Color = COLORS[which + 1] if open_way else Color(0.42, 0.4, 0.42)
		draw_line(from, to - Vector2(8, 0), Color.BLACK, 10.0)
		draw_line(from, to - Vector2(8, 0), color, 5.0)
		draw_colored_polygon(PackedVector2Array([to, to + Vector2(-13, -10), to + Vector2(-13, 10)]), color)

	for which in Progress.DIFFICULTIES.size():
		_draw_column(which, mouse)

	var labels := _facts(0)
	for i in labels.size():
		var row := Rect2(LABELS_X, ROWS_Y + i * ROW, LABELS_WIDE, ROW - 1)
		draw_rect(row, Color(0.02, 0.015, 0.02, 0.94))
		draw_rect(row, Color(1, 1, 1, 0.07 if i % 2 == 0 else 0.025))
		_left(Vector2(row.position.x + 10, row.position.y + 18), labels[i][0], 15, Color(0.86, 0.83, 0.8))

	var over_close := CLOSE.has_point(mouse)
	draw_texture_rect(_close, CLOSE.grow(2.0) if over_close else CLOSE, false, Color(1.3, 1.15, 1.1) if over_close else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_column(which: int, mouse: Vector2) -> void:
	var color: Color = COLORS[which]
	var left := _column_x(which)
	var middle := left + COLUMN * 0.5
	var unlocked: bool = which <= journey.unlocked
	var picked: bool = which == journey.difficulty

	# O marco na linha: a caveira dentro de um circulo. A trancada aparece, so que mais apagada.
	var center := Vector2(middle, LINE_Y)
	if picked:
		draw_circle(center, 66.0 + 3.0 * sin(Time.get_ticks_msec() * 0.004), Color(color, 0.28))
	draw_circle(center, 60.0, Color.BLACK)
	draw_circle(center, 57.0, Color(0.1, 0.07, 0.09))
	draw_arc(center, 58.0, 0.0, TAU, 48, color if unlocked else Color(0.42, 0.4, 0.42), 4.0)
	var skull: Texture2D = _skulls[which]
	var size := skull.get_size() * 1.2
	draw_texture_rect(skull, Rect2((center - size * 0.5).round(), size), false, Color.WHITE if unlocked else Color(0.55, 0.52, 0.55))

	_text(Vector2(middle, NAME_Y), String(Progress.DIFFICULTIES[which].name).to_upper(), 24, color)

	var card := Rect2(CARD.position + Vector2(left, 0), CARD.size)
	draw_rect(card, Color(0.02, 0.015, 0.02, 0.94))
	draw_rect(card, color if picked else Color(color, 0.45), false, 3.0 if picked else 1.0)
	for line in 2:
		_text(Vector2(middle, card.position.y + 21 + line * 18), PHRASES[which][line], 13, Color(color, 0.95))
	var facts := _facts(which)
	for i in facts.size():
		var row := Rect2(card.position.x + 4, ROWS_Y + i * ROW, card.size.x - 8, ROW - 1)
		draw_rect(row, Color(1, 1, 1, 0.07 if i % 2 == 0 else 0.025))
		var value: String = facts[i][1]
		_text(Vector2(middle, row.position.y + 19), value, 16, Color(0.72, 0.72, 0.72) if value == "normal" else color)

	var button := Rect2(BUTTON.position + Vector2(left, 0), BUTTON.size)
	var over := unlocked and not picked and button.has_point(mouse)
	var fill := Color(0.12, 0.11, 0.12)
	var edge := Color(0.45, 0.42, 0.45)
	var caption := "TRANCADO"
	if picked:
		fill = Color(0.1, 0.36, 0.14)
		edge = Color(0.45, 0.95, 0.5)
		caption = "ESCOLHIDA"
	elif unlocked:
		fill = Color(color.darkened(0.45), 1.0) if over else Color(color.darkened(0.7), 1.0)
		edge = color
		caption = "ESCOLHER"
	draw_rect(button, fill)
	draw_rect(button, edge, false, 3.0)
	if unlocked:
		_text(button.get_center() + Vector2(0, 6), caption, 17, Color.WHITE)
	else:
		# Cadeado e palavra, centrados juntos no botao.
		var lock := _padlock.get_size()
		var wide := ThemeDB.fallback_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var start := button.get_center().x - (lock.x + 6.0 + wide) * 0.5
		draw_texture_rect(_padlock, Rect2(Vector2(start, button.get_center().y - lock.y * 0.5).round(), lock), false)
		_left(Vector2(start + lock.x + 6.0, button.get_center().y + 6.0), caption, 16, Color(0.72, 0.68, 0.72))
		_text(Vector2(middle, button.end.y + 15), "Derrote Azrael no", 12, Color(1.0, 0.78, 0.42))
		_text(Vector2(middle, button.end.y + 29), Progress.DIFFICULTIES[which - 1].name, 12, Color(1.0, 0.78, 0.42))


func _text(center: Vector2, text: String, size_px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	_left(center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0), text, size_px, color)


func _left(at: Vector2, text: String, size_px: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
