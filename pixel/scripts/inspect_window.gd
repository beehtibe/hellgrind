class_name InspectWindow
extends Control
## O que o outro jogador esta usando (menu do botao direito nele). So olhar: nada muda de mao.

const SIZE := Vector2(480.0, 440.0)
const ORIGIN := Vector2(-60.0, -80.0)      # os espacos sao os mesmos do inventario, trazidos para o quadro
const GOLD := Color(0.98, 0.8, 0.42)
const BRONZE := Color(0.55, 0.4, 0.22)

var main: Node2D

var _peer := 0
var _title := ""
var _worn := {}
var _waiting := true


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func ask(other: RemoteHero) -> void:
	_peer = other.peer
	_title = "%s  ·  Nv %d" % [other.display_name, other.level]
	_worn = {}
	_waiting = true
	visible = true


func show_gear(from: int, worn: Dictionary) -> void:
	if visible and from == _peer:
		_worn = worn
		_waiting = false


func close() -> bool:
	var was := visible
	visible = false
	return was


func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(((view - SIZE) * Vector2(0.5, 0.4)).floor(), SIZE)


func _close_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(SIZE.x - 36, 8), Vector2(28, 28))


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed or not panel_rect().has_point(event.position):
		return
	get_viewport().set_input_as_handled()
	if _close_rect().has_point(event.position):
		close()


func _process(_delta: float) -> void:
	if visible:
		# Saiu do lugar: o quadro dele nao vale mais.
		if main.online == null or not main.online.avatars.has(_peer):
			close()
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var panel := panel_rect()
	var mouse := get_viewport().get_mouse_position()
	draw_rect(panel, Color(0.065, 0.048, 0.04, 0.97))
	draw_rect(panel, BRONZE, false, 3.0)
	_centered(font, panel.position + Vector2(SIZE.x * 0.5, 30), _title, 20, GOLD)
	draw_rect(_close_rect(), BRONZE, false, 2.0)
	_centered(font, _close_rect().get_center() + Vector2(0, 6), "X", 18, GOLD)
	if _waiting:
		_centered(font, panel.get_center(), "Olhando o equipamento...", 16, Color(0.8, 0.72, 0.55))
		return
	var inventory: Inventory = main.inventory
	var pointed := {}
	for slot: String in Inventory.SLOTS:
		var rect: Rect2 = Inventory.SLOTS[slot]
		rect.position += panel.position + ORIGIN
		draw_rect(rect, Color(0, 0, 0, 0.55))
		var item: Dictionary = _worn.get(slot, {})
		if item.is_empty():
			if rect.size.x > 60:
				_centered(font, Vector2(rect.get_center().x, rect.end.y - 6), Inventory.SLOT_NAMES[slot], 12, Color(0.66, 0.57, 0.42, 0.75))
		else:
			inventory._draw_backing(item, rect, self)
			inventory._draw_item(item, rect, self)
			if rect.has_point(mouse):
				pointed = item
		draw_rect(rect, BRONZE, false, 2.0)
	if not pointed.is_empty():
		inventory.draw_preview(self, pointed, mouse)


func _centered(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
