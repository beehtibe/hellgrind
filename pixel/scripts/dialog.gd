class_name Dialog
extends Control
## Janela de conversa e de escolha da sacerdotisa: retrato, fala, objetivo em figura e recompensa em quadrinhos.

const WIDTH := 660.0
const PAD := 40.0
const LINE := 17             # tamanho da letra
const BUTTON := 48.0
const PORTRAIT := Vector2(96.0, 144.0)
const HEADER := 108.0        # enfeite e faixa do titulo
const GOAL := 112.0
const CELL := Vector2(84.0, 80.0)

const FOLDER := "res://assets/"

var title := ""
var lines: Array = []         # paragrafos
var options: Array = []       # [texto, o que fazer]
var anchor := Vector3.INF     # afastar-se daqui fecha a janela
var goal := {}                # QuestArt.goal da missao (vazio: sem caixa)
var progress := ""            # "Feito: 3 / 15"
var rewards: Array = []       # QuestArt.rewards: o que se ganha
var rewards_title := "Recompensa"
var _portrait: Texture2D
var _plain := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 8
	visible = false
	_portrait = load(FOLDER + "cenario/vila/sacerdotisa.png")


## extra: "goal" (QuestArt.goal), "progress" (texto), "rewards" (QuestArt.rewards),
## "rewards_title" (padrao "Recompensa"), "portrait", "plain" (nenhum botao em destaque).
func open(heading: String, text: Array, choices: Array, at: Vector3, extra := {}) -> void:
	title = heading
	lines = text
	options = choices + [["Fechar", Callable()]]
	anchor = at
	goal = extra.get("goal", {})
	progress = extra.get("progress", "")
	_portrait = load(FOLDER + "cenario/vila/%s.png" % extra.get("portrait", "sacerdotisa"))
	rewards = extra.get("rewards", [])
	_plain = extra.get("plain", false)
	rewards_title = extra.get("rewards_title", "Recompensa")
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func _text_width() -> float:
	return WIDTH - PAD * 2.0 - PORTRAIT.x - 16.0


func _text_height() -> float:
	var font := ThemeDB.fallback_font
	var total := 0.0
	for paragraph in lines:
		total += font.get_multiline_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, _text_width(), LINE).y + 10.0
	return total


func _body_height() -> float:
	return maxf(_text_height(), PORTRAIT.y)


func _goal_height() -> float:
	return 0.0 if goal.is_empty() else GOAL + 12.0


func _rewards_height() -> float:
	return 0.0 if rewards.is_empty() else CELL.y + 36.0


func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	var height := HEADER + _body_height() + 14.0 + _goal_height() + _rewards_height() \
			+ options.size() * (BUTTON + 8.0) + 28.0
	var size_now := Vector2(WIDTH, height)
	return Rect2(((view - size_now) * Vector2(0.5, 0.5)).floor(), size_now)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


func option_rect(index: int) -> Rect2:
	var panel := panel_rect()
	var top := panel.end.y - 28.0 - (options.size() - index) * (BUTTON + 8.0) + 8.0
	return Rect2(panel.position.x + 150.0, top, WIDTH - 300.0, BUTTON)


func choose(index: int) -> void:
	var run: Callable = options[index][1]
	close()
	if run.is_valid():
		run.call()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed:
		return
	if not panel_rect().has_point(event.position):
		if event.button_index == MOUSE_BUTTON_LEFT:
			close()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.button_index == MOUSE_BUTTON_LEFT:
		for i in options.size():
			if option_rect(i).has_point(event.position):
				choose(i)
				return


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var panel := panel_rect()
	var cx := panel.get_center().x
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.35))
	QuestArt.nine(self, QuestArt.tex("moldura"), panel, Vector2(QuestArt.FRAME, QuestArt.FRAME), 2.0)
	var crest := QuestArt.tex("enfeite")
	draw_texture_rect(crest, Rect2(Vector2(roundf(cx - crest.get_width()), panel.position.y - 28.0), crest.get_size() * 2.0), false)
	var banner := Rect2(panel.position.x + 80.0, panel.position.y + 30.0, WIDTH - 160.0, 72.0)
	QuestArt.nine(self, QuestArt.tex("faixa"), banner, Vector2(QuestArt.BANNER, 0), 2.0)
	QuestArt.text(self, Vector2(cx, banner.position.y + 42.0), title, 24, QuestArt.GOLD, banner.size.x - 110.0)

	# Retrato (primeiro quadro da animacao) e fala.
	var top := panel.position.y + HEADER
	var frame_w := _portrait.get_width() / 4.0
	var portrait := Rect2(panel.position.x + PAD, top, PORTRAIT.x, PORTRAIT.y)
	draw_rect(portrait, Color(0.05, 0.035, 0.025))
	draw_rect(portrait, QuestArt.MUTED, false, 2.0)
	var crop := Rect2(7, 13, frame_w - 14, 54)       # so a figura, sem a folga do quadro
	var factor := minf((PORTRAIT.x - 8.0) / crop.size.x, (PORTRAIT.y - 8.0) / crop.size.y)
	var drawn := crop.size * factor
	draw_texture_rect_region(_portrait, Rect2(portrait.get_center() - drawn * 0.5, drawn), crop)
	var y := top
	for paragraph in lines:
		draw_multiline_string(font, Vector2(portrait.end.x + 16.0, y + LINE), paragraph, HORIZONTAL_ALIGNMENT_LEFT, _text_width(), LINE, -1, QuestArt.PARCHMENT)
		y += font.get_multiline_string_size(paragraph, HORIZONTAL_ALIGNMENT_LEFT, _text_width(), LINE).y + 10.0
	y = top + _body_height() + 14.0

	# Objetivo: a figura grande ao lado do que fazer e onde.
	if not goal.is_empty():
		var box := Rect2(panel.position.x + PAD, y, WIDTH - PAD * 2.0, GOAL)
		draw_rect(box, Color(0.02, 0.015, 0.012, 0.8))
		draw_rect(box, Color(QuestArt.GOLD, 0.7), false, 2.0)
		QuestArt.icon(self, QuestArt.tex(goal.icon), box.position + Vector2(60, GOAL * 0.5), 80.0)
		var middle := box.position.x + 116.0 + (box.size.x - 124.0) * 0.5
		var wide := box.size.x - 132.0
		QuestArt.text(self, Vector2(middle, box.position.y + 32.0), goal.verb, 22, QuestArt.GOLD, wide)
		QuestArt.text(self, Vector2(middle, box.position.y + 59.0), goal.target, 19, Color.WHITE, wide)
		QuestArt.text(self, Vector2(middle, box.position.y + 82.0), goal.hint, 14, QuestArt.MUTED, wide)
		if progress != "":
			QuestArt.text(self, Vector2(middle, box.position.y + 101.0), progress, 15, QuestArt.GREEN, wide)
		y += GOAL + 12.0

	# Recompensa: um quadrinho por premio.
	if not rewards.is_empty():
		QuestArt.text(self, Vector2(cx, y + 16.0), rewards_title.to_upper(), 14, QuestArt.GOLD)
		QuestArt.slots(self, rewards, cx, y + 26.0, CELL, 8.0)

	# Botoes: o primeiro, quando ha escolha, e a acao principal (verde).
	var mouse := get_viewport().get_mouse_position()
	for i in options.size():
		var rect := option_rect(i)
		QuestArt.button(self, rect, options[i][0], i == 0 and options.size() > 1 and not _plain, rect.has_point(mouse))
