class_name DebugMenu
extends Control
## Painel de testes (F2): abas de botoes, uma linha de estado e o aviso da ultima acao.
## Quem monta as abas e o DebugTools; aqui so se desenha e se clica.

const WIDTH := 600.0
const PAD := 14.0
const HEADER := 96.0
const TAB_H := 34.0
const BUTTON_H := 34.0
const GAP := 6.0
const COLUMNS := 3
const ROWS := 9                       # linhas de botoes reservadas, para o painel nao mudar de tamanho
const FOOTER := 30.0

const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const GREEN := Color(0.5, 0.95, 0.55)

var tabs: Array = []                  # {"name", "items": [{"label", "run", "state"}]}
var status := Callable()              # devolve as linhas de estado (Array de String)
var tab := 0
var scroll := 0                       # linhas roladas na aba (roda do mouse)

var _notice := ""
var _notice_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 9
	visible = false


## Um botao. `state` (opcional) devolve true/false e o botao vira uma chave ligada/desligada.
static func button(label: String, run: Callable, state := Callable()) -> Dictionary:
	return {"label": label, "run": run, "state": state}


func add_tab(title: String, items: Array) -> void:
	tabs.append({"name": title, "items": items})


func toggle() -> void:
	visible = not visible
	queue_redraw()


func say(text: String) -> void:
	_notice = text
	_notice_left = 4.0


func panel_rect() -> Rect2:
	var size_now := Vector2(WIDTH, HEADER + TAB_H + PAD + ROWS * (BUTTON_H + GAP) + FOOTER + PAD)
	var view := get_viewport_rect().size
	return Rect2(Vector2(18.0, maxf((view.y - size_now.y) * 0.5, 8.0)).floor(), size_now)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


func tab_rect(index: int) -> Rect2:
	var panel := panel_rect()
	var each := (WIDTH - PAD * 2.0) / maxf(tabs.size(), 1)
	return Rect2(panel.position + Vector2(PAD + index * each, HEADER), Vector2(each - 4.0, TAB_H))


func button_rect(index: int) -> Rect2:
	var panel := panel_rect()
	var each := (WIDTH - PAD * 2.0 - GAP * (COLUMNS - 1)) / COLUMNS
	var column := index % COLUMNS
	var row := index / COLUMNS
	return Rect2(panel.position + Vector2(PAD + column * (each + GAP), HEADER + TAB_H + PAD + row * (BUTTON_H + GAP)), Vector2(each, BUTTON_H))


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed:
		return
	if not panel_rect().has_point(event.position):
		return
	get_viewport().set_input_as_handled()
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		scroll = clampi(scroll + step, 0, maxi(_rows_of(tab) - ROWS, 0))
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	click(event.position)


## O que acontece com um clique no ponto (separado do evento para poder ser testado).
func click(point: Vector2) -> void:
	for i in tabs.size():
		if tab_rect(i).has_point(point):
			tab = i
			scroll = 0
			return
	var items: Array = tabs[tab].items
	for i in _shown():
		if button_rect(i - scroll * COLUMNS).has_point(point):
			var item: Dictionary = items[i]
			item.run.call()
			return


func _rows_of(index: int) -> int:
	return ceili(tabs[index].items.size() / float(COLUMNS))


## Os botoes da aba que cabem no painel agora.
func _shown() -> Array:
	return range(scroll * COLUMNS, mini((scroll + ROWS) * COLUMNS, tabs[tab].items.size()))


func _process(delta: float) -> void:
	if visible:
		_notice_left -= delta
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var panel := panel_rect()
	draw_rect(panel.grow(3), Color(0, 0, 0, 0.6))
	draw_rect(panel, Color(0.05, 0.04, 0.045, 0.96))
	draw_rect(panel, BRONZE, false, 3.0)
	draw_rect(panel.grow(-6), Color(BRONZE, 0.4), false, 1.0)
	_text(font, panel.position + Vector2(PAD + 4, 30), "DEBUG", 22, GOLD, 4)
	_text(font, panel.position + Vector2(panel.size.x - 150, 28), "F2: fechar", 14, Color(PARCHMENT, 0.6), 3)
	var lines: Array = status.call() if status.is_valid() else []
	for i in lines.size():
		_text(font, panel.position + Vector2(PAD + 4, 52 + i * 19), lines[i], 14, PARCHMENT, 3)
	var mouse := get_viewport().get_mouse_position()
	for i in tabs.size():
		var rect := tab_rect(i)
		var active := i == tab
		draw_rect(rect, Color(0.34, 0.2, 0.08) if active else Color(0.11, 0.08, 0.06))
		draw_rect(rect, GOLD if active else (Color(GOLD, 0.7) if rect.has_point(mouse) else BRONZE), false, 2.0)
		_center(font, rect, tabs[i].name, 16, Color.WHITE if active else PARCHMENT)
	var items: Array = tabs[tab].items
	for i in _shown():
		var item: Dictionary = items[i]
		var rect := button_rect(i - scroll * COLUMNS)
		var over := rect.has_point(mouse)
		var on := false
		if item.state.is_valid():
			on = item.state.call()
		var fill := Color(0.12, 0.085, 0.05)
		if on:
			fill = Color(0.1, 0.28, 0.14)
		if over:
			fill = fill.lightened(0.18)
		draw_rect(rect, fill)
		draw_rect(rect, GREEN if on else (GOLD if over else BRONZE), false, 2.0)
		var label: String = item.label
		if item.state.is_valid():
			label += "  ·  " + ("LIGADO" if on else "desligado")
		_center(font, rect, label, 14, Color.WHITE if over or on else PARCHMENT)
	if _rows_of(tab) > ROWS:
		_text(font, Vector2(panel.end.x - 190, panel.end.y - PAD - 6), "Roda do mouse: mais (%d/%d)" % [scroll + 1, _rows_of(tab) - ROWS + 1], 13, Color(PARCHMENT, 0.7), 3)
	if _notice_left > 0.0:
		_text(font, Vector2(panel.position.x + PAD + 4, panel.end.y - PAD - 6), _notice, 15, Color(GREEN, clampf(_notice_left, 0.0, 1.0)), 4)


func _center(font: Font, rect: Rect2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := rect.get_center() + Vector2(-width * 0.5, size_px * 0.35)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _text(font: Font, at: Vector2, text: String, size_px: int, color: Color, outline: int) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, outline, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
