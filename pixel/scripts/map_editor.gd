class_name MapEditor
extends Control
## Editor de mapa da vila (F4): escolhe um desenho no painel e clica no chao. Cada mudanca ja e salva
## em Village.FILE; ao sair, as ruas, a grama e os obstaculos sao refeitos.

const WIDTH := 348.0
const PAD := 12.0
const CELL := Vector2(104.0, 92.0)
const COLUMNS := 3
const GRID_TOP := 200.0
const LOOKS := ["Virar (F)", "Atrás (Q)", "Normal", "Frente (E)"]
const FOOTER := 208.0
const SNAP := 0.1
const SPEED := 12.0                   # metros por segundo andando com WASD
const UNDO_MAX := 80

const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)

var main                              # o main.gd (sem tipo, para nao criar dependencia circular)
var focus := Vector3.ZERO             # para onde a camera olha
var brush := ""                       # desenho escolhido; vazio = mover o que ja esta no mapa
var flip := false
var layer := 0                        # camada do proximo item colocado
var group := 0
var scroll := 0

var _ghost: Sprite2D
var _hover := {}
var _drag := {}
var _selected := {}                   # o ultimo item clicado: os botoes de virar e camada agem nele
var _grab := Vector3.ZERO
var _history: Array = []
var _notice := ""
var _notice_left := 0.0
var _confirm_reset := 0.0
var _thumbs := {}                     # guarda as miniaturas: textura solta no _draw vira um quadrado branco


## So na copia de quem desenvolve: o zip dos amigos nao leva a pasta "ferramentas".
static func allowed() -> bool:
	return DirAccess.dir_exists_absolute("res://ferramentas")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func open() -> void:
	focus = main.player.pos
	brush = ""
	flip = false
	layer = 0
	_history.clear()
	visible = true
	_say("Escolha um desenho ou arraste o que já está no mapa")


func close() -> void:
	_set_brush("")
	_point_at({})
	_drag = {}
	_selected = {}
	visible = false
	main.world.refresh_village()
	main.player.pos = main.world.free_spot(main.player.pos)
	main.player.sync()
	main.hotbar.notify("Vila salva")


func aim(camera: Camera2D) -> void:
	camera.position = Iso.to_screen(focus + Vector3.UP * 0.8).round()
	camera.force_update_scroll()


# ------------------------------------------------------------------ comandos

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		if event.physical_keycode == KEY_F11:
			return
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_key(event)
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_mouse(event)


func _key(event: InputEventKey) -> void:
	match event.physical_keycode:
		KEY_ESCAPE:
			if brush != "":
				_set_brush("")
			else:
				close()
		KEY_F4:
			close()
		KEY_F:
			_flip()
		KEY_Q:
			_set_layer(_layer_now() - 1)
		KEY_E:
			_set_layer(_layer_now() + 1)
		KEY_DELETE, KEY_BACKSPACE:
			_delete(_hover)
		KEY_Z:
			if event.ctrl_pressed:
				_undo()


func _mouse(event: InputEventMouseButton) -> void:
	var over_panel := _panel().has_point(event.position)
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not event.pressed:
			return
		var step := -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		if over_panel:
			scroll = clampi(scroll + step, 0, maxi(_rows() - _rows_shown(), 0))
		else:
			var zooms: Array = main.ZOOMS
			main.zoom = zooms[clampi(zooms.find(main.zoom) - step, 0, zooms.size() - 1)]
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if not _drag.is_empty():
				_drag = {}
				_save()
			return
		if over_panel:
			_click_panel(event.position)
		elif brush != "":
			_place(_offset_at(event.position))
		else:
			var found := _under(event.position)
			_selected = found
			if not found.is_empty():
				_remember()
				_drag = found
				_grab = Vector3(found.item.x, 0, found.item.z) - _offset_at(event.position)
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not over_panel:
		var found := _under(event.position)
		if not found.is_empty():
			_delete(found)
		else:
			_set_brush("")


func _process(delta: float) -> void:
	if not visible:
		return
	_notice_left -= delta
	_confirm_reset -= delta
	var way := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		way.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		way.z += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		way.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		way.x += 1.0
	focus += way.normalized() * SPEED * delta
	focus.x = clampf(focus.x, Village.FLOOR.position.x, Village.FLOOR.end.x)
	focus.z = clampf(focus.z, Village.FLOOR.position.y, Village.FLOOR.end.y)

	var mouse := get_viewport().get_mouse_position()
	var on_map := not _panel().has_point(mouse)
	if not _drag.is_empty():
		var to := _offset_at(mouse) + _grab
		main.world.move_decor(_drag, _inside(to))
	if _ghost != null:
		_ghost.visible = on_map
		_ghost.position = Iso.to_screen(Village.CENTER + _offset_at(mouse)).round()
	var pointed := _drag if not _drag.is_empty() else (_under(mouse) if on_map and brush == "" else {})
	_point_at(pointed if not pointed.is_empty() else _selected)
	queue_redraw()


# --------------------------------------------------------------------- mapa

## O ponto do chao sob o mouse, a partir do CENTER, preso dentro da vila.
func _offset_at(screen: Vector2) -> Vector3:
	return _inside(main._ground_point(screen) - Village.CENTER)


func _inside(offset: Vector3) -> Vector3:
	var floor_area := Village.FLOOR
	return Vector3(snappedf(clampf(offset.x, floor_area.position.x - Village.CENTER.x, floor_area.end.x - Village.CENTER.x), SNAP), 0,
			snappedf(clampf(offset.z, floor_area.position.y - Village.CENTER.z, floor_area.end.y - Village.CENTER.z), SNAP))


## O item sob o mouse: o da frente; se o clique passar raspando, o que tiver o pe mais perto.
func _under(screen: Vector2) -> Dictionary:
	var best := {}
	var front := -INF
	var near := {}
	var reach: float = 16.0 * main.zoom
	for record: Dictionary in main.world.placed:
		var node: Sprite2D = record.node
		if not node.visible:
			continue
		var to_screen := node.get_global_transform_with_canvas()
		var distance := screen.distance_to(to_screen.origin)
		if distance < reach:
			reach = distance
			near = record
		if node.is_pixel_opaque(to_screen.affine_inverse() * screen):
			var depth := node.z_index * 1000000.0 + node.position.y
			if depth > front:
				front = depth
				best = record
	return best if not best.is_empty() else near


func _point_at(record: Dictionary) -> void:
	if not _hover.is_empty() and is_instance_valid(_hover.node):
		_hover.node.self_modulate = Color.WHITE
	_hover = record
	if not _hover.is_empty():
		_hover.node.self_modulate = Color(1.7, 1.5, 0.9)


func _place(offset: Vector3) -> void:
	_remember()
	main.world.add_decor(Village.item(brush, offset, flip, layer))
	_save()


## Virar e camada valem para o pincel; sem pincel, para o item sob o mouse ou o ultimo clicado.
func _flip() -> void:
	if brush != "":
		flip = not flip
		_ghost.scale.x = -1.0 if flip else 1.0
		return
	if _hover.is_empty():
		_say("Clique em um item do mapa primeiro")
		return
	if Village.SPOTS.has(_hover.item.s):
		_say("%s só pode ser movido" % Village.SPOTS[_hover.item.s].n)
		return
	_remember()
	_hover.item.f = not _hover.item.f
	main.world.look_decor(_hover)
	_save()


func _layer_now() -> int:
	if brush != "":
		return layer
	return 0 if _hover.is_empty() else int(_hover.item.get("l", 0))


func _set_layer(to: int) -> void:
	to = clampi(to, -1, 1)
	var said: String = ["atrás: passa-se por cima", "normal: depende de onde se está", "frente: encobre o cenário em volta"][to + 1]
	if brush != "":
		layer = to
	elif _hover.is_empty():
		_say("Clique em um item do mapa primeiro")
		return
	elif Village.SPOTS.has(_hover.item.s):
		_say("%s só pode ser movido" % Village.SPOTS[_hover.item.s].n)
		return
	else:
		_remember()
		_hover.item.l = to
		main.world.look_decor(_hover)
		_save()
	_say("Camada " + said)


func _delete(record: Dictionary) -> void:
	if record.is_empty():
		return
	if Village.SPOTS.has(record.item.s):
		_say("%s não pode ser apagado, só movido" % Village.SPOTS[record.item.s].n)
		return
	_remember()
	_point_at({})
	_drag = {}
	_selected = {}
	_say("Apagado: " + VillageDecor.ITEMS[record.item.s][0])
	main.world.remove_decor(record)
	_save()


func _remember() -> void:
	_history.append(main.world.layout())
	if _history.size() > UNDO_MAX:
		_history.pop_front()


func _undo() -> void:
	if _history.is_empty():
		_say("Nada para desfazer")
		return
	_point_at({})
	_drag = {}
	_selected = {}
	main.world.set_layout(_history.pop_back())
	_save()
	_say("Desfeito")


func _reset() -> void:
	if _confirm_reset <= 0.0:
		_confirm_reset = 3.0
		_say("Clique de novo para voltar ao mapa original")
		return
	_confirm_reset = 0.0
	_remember()
	_point_at({})
	_selected = {}
	if FileAccess.file_exists(Village.FILE):
		DirAccess.remove_absolute(Village.FILE)
	main.world.set_layout(Village.new().layout)
	_save()
	_say("Mapa original de volta (Ctrl+Z desfaz)")


func _save() -> void:
	main.world.stack_front()
	if not Village.save_layout(main.world.layout()):
		_say("Não consegui salvar o mapa")


func _set_brush(sprite: String) -> void:
	brush = sprite
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if brush == "":
		return
	_point_at({})
	_selected = {}
	_ghost = main.world.sprite(brush)
	_ghost.modulate = Color(1, 1, 1, 0.65)
	_ghost.scale.x = -1.0 if flip else 1.0
	_ghost.z_index = 20
	_ghost.visible = false
	main.world.stage.add_child(_ghost)


func _say(text: String) -> void:
	_notice = text
	_notice_left = 4.0


# -------------------------------------------------------------------- painel

func _panel() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(view.x - WIDTH, 0, WIDTH, view.y)


func _names() -> Array:
	return VillageDecor.ITEMS.keys().filter(func(s): return VillageDecor.ITEMS[s][1] == VillageDecor.GROUPS[group])


func _rows() -> int:
	return ceili(_names().size() / float(COLUMNS))


func _rows_shown() -> int:
	return maxi(int((_panel().size.y - GRID_TOP - FOOTER) / CELL.y), 1)


func _tab_rect(index: int) -> Rect2:
	var each := (WIDTH - PAD * 2.0) / 3.0
	return Rect2(_panel().position + Vector2(PAD + (index % 3) * each, 82.0 + (index / 3) * 36.0), Vector2(each - 4.0, 32.0))


func _move_rect() -> Rect2:
	return Rect2(_panel().position + Vector2(PAD, 44.0), Vector2(WIDTH - PAD * 2.0 - 4.0, 32.0))


func _cell_rect(shown: int) -> Rect2:
	return Rect2(_panel().position + Vector2(PAD + (shown % COLUMNS) * (CELL.x + 4.0), GRID_TOP + (shown / COLUMNS) * CELL.y), CELL - Vector2(0, 4))


func _look_rect(index: int) -> Rect2:
	var each := (WIDTH - PAD * 2.0) / LOOKS.size()
	return Rect2(_panel().position + Vector2(PAD + index * each, 160.0), Vector2(each - 4.0, 32.0))


## 0 desfazer, 1 mapa original, 2 salvar e sair.
func _button_rect(index: int) -> Rect2:
	var panel := _panel()
	if index == 2:
		return Rect2(panel.position.x + PAD, panel.end.y - 48.0, WIDTH - PAD * 2.0 - 4.0, 38.0)
	var each := (WIDTH - PAD * 2.0) / 2.0
	return Rect2(panel.position.x + PAD + index * each, panel.end.y - 90.0, each - 4.0, 34.0)


func _click_panel(point: Vector2) -> void:
	if _move_rect().has_point(point):
		_set_brush("")
		return
	for i in VillageDecor.GROUPS.size():
		if _tab_rect(i).has_point(point):
			group = i
			scroll = 0
			return
	for i in LOOKS.size():
		if _look_rect(i).has_point(point):
			if i == 0:
				_flip()
			else:
				_set_layer(i - 2)
			return
	var names := _names()
	for shown in _rows_shown() * COLUMNS:
		var index := scroll * COLUMNS + shown
		if index < names.size() and _cell_rect(shown).has_point(point):
			_set_brush(names[index])
			return
	if _button_rect(0).has_point(point):
		_undo()
	elif _button_rect(1).has_point(point):
		_reset()
	elif _button_rect(2).has_point(point):
		close()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var panel := _panel()
	var mouse := get_viewport().get_mouse_position()
	draw_rect(panel, Color(0.05, 0.04, 0.045, 0.95))
	draw_rect(Rect2(panel.position, Vector2(3, panel.size.y)), BRONZE)
	_text(font, panel.position + Vector2(PAD, 30), "EDITOR DA VILA", 21, GOLD)
	_box(font, _move_rect(), "Mover / apagar", brush == "", mouse)
	for i in VillageDecor.GROUPS.size():
		_box(font, _tab_rect(i), VillageDecor.GROUPS[i], i == group, mouse)
	var targeting := brush != "" or not _hover.is_empty()
	for i in LOOKS.size():
		var on := flip and brush != "" if i == 0 else targeting and _layer_now() == i - 2
		_box(font, _look_rect(i), LOOKS[i], on, mouse)

	var names := _names()
	for shown in _rows_shown() * COLUMNS:
		var index := scroll * COLUMNS + shown
		if index >= names.size():
			break
		var sprite: String = names[index]
		var cell := _cell_rect(shown)
		var chosen := sprite == brush
		draw_rect(cell, Color(0.22, 0.34, 0.18) if chosen else Color(0.13, 0.2, 0.12))
		draw_rect(cell, GOLD if chosen or cell.has_point(mouse) else BRONZE, false, 2.0)
		if not _thumbs.has(sprite):
			_thumbs[sprite] = load(World.FOLDER + sprite + ".png")
		var texture: Texture2D = _thumbs[sprite]
		var frame := texture.get_size()
		frame.x /= float(main.world._data.sprites[sprite].quadros)
		var room := cell.size - Vector2(8, 22)
		var size_now := frame * minf(minf(room.x / frame.x, room.y / frame.y), 2.0)
		var at := cell.position + Vector2((cell.size.x - size_now.x) * 0.5, 4.0 + (room.y - size_now.y))
		draw_texture_rect_region(texture, Rect2(at.round(), size_now.round()), Rect2(Vector2.ZERO, frame))
		_center(font, Rect2(cell.position + Vector2(0, cell.size.y - 18), Vector2(cell.size.x, 16)), VillageDecor.ITEMS[sprite][0], 12, PARCHMENT)

	var y := panel.end.y - FOOTER + 14.0
	if _rows() > _rows_shown():
		_text(font, Vector2(panel.position.x + PAD, y), "Roda do mouse aqui: mais desenhos", 13, Color(PARCHMENT, 0.6))
	var help := ["Clique: colocar / arrastar     Direito: apagar", "Personagens e construções: arraste em Mover", "Ctrl+Z: desfazer     Esc: soltar o desenho", "WASD: andar pelo mapa     Roda: zoom"]
	for i in help.size():
		_text(font, Vector2(panel.position.x + PAD, y + 22.0 + i * 18.0), help[i], 13, PARCHMENT)
	_box(font, _button_rect(0), "Desfazer", false, mouse)
	_box(font, _button_rect(1), "Mapa original", _confirm_reset > 0.0, mouse)
	_box(font, _button_rect(2), "Salvar e sair (F4)", false, mouse)
	if _notice_left > 0.0:
		_text(font, Vector2(18, get_viewport_rect().size.y * 0.5 - 220.0), _notice, 17, Color(GOLD, clampf(_notice_left, 0.0, 1.0)))


func _box(font: Font, rect: Rect2, label: String, active: bool, mouse: Vector2) -> void:
	var over := rect.has_point(mouse)
	var fill := Color(0.34, 0.2, 0.08) if active else Color(0.12, 0.085, 0.05)
	draw_rect(rect, fill.lightened(0.18) if over else fill)
	draw_rect(rect, GOLD if active or over else BRONZE, false, 2.0)
	_center(font, rect, label, 14, Color.WHITE if active or over else PARCHMENT)


func _center(font: Font, rect: Rect2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := rect.get_center() + Vector2(-width * 0.5, size_px * 0.35)
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _text(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
