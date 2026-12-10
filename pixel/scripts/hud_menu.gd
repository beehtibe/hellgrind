class_name HudMenu
extends Control
## Menu hamburguer ao lado da barra: as tres linhas viram um X e o painel sobe.
## As entradas vem de main.gd (_build_actions): marque uma acao com "menu" para ela aparecer aqui.

const BUTTON := Vector2(54, 54)
const ROW := 44.0
const WIDTH := 272.0
const HEADER := 40.0
const PAD := 8.0
const OPENING := 0.16         # segundos para abrir ou fechar

const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)

var hotbar: Hotbar
var inventory: Inventory
var actions: Array = []      # {"name", "key", "code", "run", "menu"}
var open := false
var points_waiting := false  # ha pontos de habilidade: mostra a setinha
var on_points := Callable()  # clicar na setinha

var _progress := 0.0         # 0 fechado, 1 aberto
var _hover := 0.0            # realce do botao
var _sheet := Control.new()  # o painel, num no proprio para aparecer deslizando
var _box := _style(Color(0.055, 0.042, 0.038, 0.97), BRONZE, 10, 2, 14)
var _button_box := _style(Color(0.075, 0.055, 0.045, 0.96), BRONZE, 12, 2, 8)
var _row_box := _style(Color(0.36, 0.2, 0.08, 0.85), Color(0.98, 0.8, 0.42, 0.55), 7, 1, 0)
var _key_box := _style(Color(0.02, 0.016, 0.016, 0.9), Color(0.55, 0.4, 0.22, 0.8), 5, 1, 0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)


static func _style(fill: Color, border: Color, radius: int, width: int, shadow: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_corner_radius_all(radius)
	box.set_border_width_all(width)
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = shadow
	return box


func button_rect() -> Rect2:
	var bar := hotbar.panel_rect()
	return Rect2(Vector2(maxf(bar.position.x - BUTTON.x - 12.0, 8.0), bar.end.y - BUTTON.y - 2.0), BUTTON)


## A setinha de "tem ponto para gastar", colada no botao do menu.
func points_rect() -> Rect2:
	var button := button_rect()
	var left := button.position.x - BUTTON.x - 8.0
	# Tela estreita: sem espaco a esquerda, ela sobe.
	return Rect2(Vector2(left, button.position.y) if left >= 4.0 else button.position - Vector2(0, BUTTON.y + 8.0), BUTTON)


func _on_arrow(point: Vector2) -> bool:
	return points_waiting and not open and points_rect().has_point(point)


func _listed() -> Array:
	return actions.filter(func(a): return a.menu)


## Lugar do painel aberto, acima do botao.
func _sheet_rect() -> Rect2:
	var button := button_rect()
	var size_now := Vector2(WIDTH, HEADER + _listed().size() * ROW + PAD)
	var left := clampf(button.position.x, 8.0, get_viewport_rect().size.x - WIDTH - 8.0)
	return Rect2(Vector2(left, button.position.y - 10.0 - size_now.y), size_now)


func _row_rect(index: int) -> Rect2:
	var sheet := _sheet_rect()
	return Rect2(sheet.position + Vector2(PAD, HEADER + index * ROW), Vector2(WIDTH - PAD * 2.0, ROW - 3.0))


## Linhas clicaveis: {"rect", "action"}.
func _rows() -> Array:
	if not open:
		return []
	var listed := _listed()
	var found := []
	for i in listed.size():
		found.append({"rect": _row_rect(i), "action": listed[i]})
	return found


func panel_rect() -> Rect2:
	return button_rect().merge(_sheet_rect()) if open else button_rect()


func is_over(point: Vector2) -> bool:
	return button_rect().has_point(point) or _on_arrow(point) or (open and _sheet_rect().has_point(point))


func close() -> void:
	open = false


func _input(event: InputEvent) -> void:
	if not visible or not inventory.held.is_empty() or not event is InputEventMouseButton or not event.pressed:
		return
	if not is_over(event.position):
		if open and event.button_index == MOUSE_BUTTON_LEFT:
			close()      # clicar fora recolhe o menu, sem mandar o boneco andar
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _on_arrow(event.position):
		hotbar.close_picker()
		on_points.call()
		return
	if button_rect().has_point(event.position):
		open = not open
		hotbar.close_picker()
		return
	for row in _rows():
		if row.rect.has_point(event.position):
			close()
			row.action.run.call()
			return


var _drawn: Array = []


func _process(delta: float) -> void:
	_progress = move_toward(_progress, 1.0 if open else 0.0, delta / OPENING)
	var over := button_rect().has_point(get_viewport().get_mouse_position())
	_hover = move_toward(_hover, 1.0 if over or open else 0.0, delta / 0.12)
	var eased := ease(_progress, 0.4)
	_sheet.visible = _progress > 0.0
	_sheet.modulate.a = eased
	_sheet.position = Vector2(0, (1.0 - eased) * 16.0)
	# So redesenha quando algo muda: abrindo, mouse mexendo ou a setinha pulsando.
	var state := [_progress, _hover, get_viewport().get_mouse_position(), points_waiting, button_rect(),
			Time.get_ticks_msec() / 33 if points_waiting else 0]
	if state != _drawn:
		_drawn = state
		_sheet.queue_redraw()
		queue_redraw()


## O botao: tres linhas que se cruzam num X quando o menu abre.
func _draw() -> void:
	if points_waiting and not open:
		_draw_arrow()
	var button := button_rect()
	_button_box.border_color = BRONZE.lerp(GOLD, _hover)
	_button_box.bg_color = Color(0.075, 0.055, 0.045, 0.96).lerp(Color(0.19, 0.115, 0.06, 0.98), _hover)
	draw_style_box(_button_box, button)
	var middle := button.get_center()
	var turn := ease(_progress, -2.0)
	var color := PARCHMENT.lerp(GOLD, _hover)
	for side in [-1.0, 1.0]:
		var from := Vector2(-13, side * 9.0).lerp(Vector2(-10, side * 10.0), turn)
		var to := Vector2(13, side * 9.0).lerp(Vector2(10, -side * 10.0), turn)
		_bar(middle + from, middle + to, color)
	if turn < 1.0:
		var half := 13.0 * (1.0 - turn)
		_bar(middle - Vector2(half, 0), middle + Vector2(half, 0), Color(color, 1.0 - turn))


## Seta dourada para cima que sobe e desce de leve.
func _draw_arrow() -> void:
	var rect := points_rect()
	var over := rect.has_point(get_viewport().get_mouse_position())
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	_button_box.border_color = GOLD if over else BRONZE.lerp(GOLD, pulse)
	_button_box.bg_color = Color(0.19, 0.115, 0.06, 0.98) if over else Color(0.075, 0.055, 0.045, 0.96)
	draw_style_box(_button_box, rect)
	var middle := rect.get_center() + Vector2(0, roundf(2.0 - 4.0 * pulse))
	var shape := PackedVector2Array([Vector2(0, -15), Vector2(14, 0), Vector2(6, 0), Vector2(6, 13),
			Vector2(-6, 13), Vector2(-6, 0), Vector2(-14, 0)])
	draw_colored_polygon(Transform2D(0.0, middle + Vector2(0, 2)) * shape, Color(0, 0, 0, 0.6))
	var arrow := Transform2D(0.0, middle) * shape
	draw_colored_polygon(arrow, Color.WHITE if over else GOLD)
	arrow.append(arrow[0])
	draw_polyline(arrow, Color(0.35, 0.2, 0.06), 1.5, true)


## Linha grossa de pontas redondas, com sombra.
func _bar(from: Vector2, to: Vector2, color: Color) -> void:
	for pass_data in [[Vector2(0, 2), Color(0, 0, 0, 0.6 * color.a)], [Vector2.ZERO, color]]:
		var shift: Vector2 = pass_data[0]
		draw_line(from + shift, to + shift, pass_data[1], 4.0, true)
		draw_circle(from + shift, 2.0, pass_data[1], true, -1.0, true)
		draw_circle(to + shift, 2.0, pass_data[1], true, -1.0, true)


func _draw_sheet() -> void:
	var font := ThemeDB.fallback_font
	var sheet := _sheet_rect()
	var mouse := get_viewport().get_mouse_position()
	_sheet.draw_style_box(_box, sheet)
	var title := "M E N U"
	var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_write(font, sheet.position + Vector2((WIDTH - wide) * 0.5, 25), title, 14, GOLD)
	# Filetes dos dois lados do titulo.
	for side in [-1.0, 1.0]:
		var near := Vector2(sheet.get_center().x + side * (wide * 0.5 + 12.0), sheet.position.y + 20)
		var far := Vector2(sheet.get_center().x + side * (WIDTH * 0.5 - 18.0), near.y)
		_sheet.draw_polyline_colors(PackedVector2Array([near, far]), PackedColorArray([BRONZE, Color(BRONZE, 0.0)]), 1.5)
		_sheet.draw_colored_polygon(PackedVector2Array([near + Vector2(0, -3), near + Vector2(3, 0), near + Vector2(0, 3), near + Vector2(-3, 0)]), BRONZE)

	var listed := _listed()
	for i in listed.size():
		var rect := _row_rect(i)
		var over := open and rect.has_point(mouse)
		if over:
			_sheet.draw_style_box(_row_box, rect)
		elif i > 0:
			_sheet.draw_line(rect.position + Vector2(12, -1.5), Vector2(rect.end.x - 12, rect.position.y - 1.5), Color(BRONZE, 0.22), 1.0)
		var mark := Vector2(rect.position.x + (20.0 if over else 16.0), rect.get_center().y)
		_sheet.draw_colored_polygon(PackedVector2Array([mark + Vector2(0, -5), mark + Vector2(5, 0), mark + Vector2(0, 5), mark + Vector2(-5, 0)]), GOLD if over else BRONZE)
		_write(font, Vector2(mark.x + 16.0, rect.get_center().y + 6), listed[i].name, 16, Color.WHITE if over else PARCHMENT)
		var key: String = listed[i].key
		if key == "":
			continue
		var key_wide := maxf(font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0, 26.0)
		var badge := Rect2(Vector2(rect.end.x - key_wide - 10.0, rect.get_center().y - 11), Vector2(key_wide, 22))
		_sheet.draw_style_box(_key_box, badge)
		var text_wide := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_write(font, Vector2(badge.get_center().x - text_wide * 0.5, badge.get_center().y + 5), key, 13, GOLD if over else Color(0.72, 0.64, 0.5))


func _write(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	_sheet.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0, 0, 0, 0.85))
	_sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
