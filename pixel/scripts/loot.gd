class_name Loot
extends Node
## Itens caidos no chao, com nome clicavel. Os nomes se empilham para nao se sobrepor.
## Com o ponteiro no nome ou no brilho, aparece a previa do item.

signal clicked(drop: Dictionary)

const VILLAGE_LIFE := 120.0      # segundos: so na vila o item largado no chao some

var drops: Array = []      # {"item", "at", "node", "label"}
var inventory: Inventory
var world: World
var share := Callable()      # online: (item, ponto) vai para o servidor, que devolve para todos
var preview := Control.new()      # entra na camada da interface, posta pelo main

var _layer := CanvasLayer.new()
var _sounds: Array = []      # um tocador por nivel de raridade, de pixel/ferramentas/sons.py
var _last_played := {}       # nivel -> quando tocou (ms)
var _quiet_until := 0


func _ready() -> void:
	_layer.layer = 1
	add_child(_layer)
	preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.z_index = 6          # por cima da barra de habilidades e dos frascos
	preview.draw.connect(_draw_preview)
	for level in range(1, 7):
		var player := AudioStreamPlayer.new()
		# Lido direto do wav: o jogo roda sem o editor, que e quem importaria o arquivo.
		player.stream = AudioStreamWAV.load_from_file("res://assets/audio/drop_%d.wav" % level)
		player.max_polyphony = 3
		add_child(player)
		_sounds.append(player)


## Nivel do som de queda: pedras, orbes, fragmentos e itens unicos (6) tocam. 0 = cai calado.
static func sound_level(item: Dictionary) -> int:
	if item.quality == "unico":
		return 6
	match item.kind:
		"gema", "reliquia":
			return [1, 2, 3, 5][item.grade]
		"runa":
			return 2
		"orbe":
			if item.icon == "orbe_exaltacao":
				return 6
			return 4 if item.icon in ["orbe_engaste", "orbe_destino", "orbe_purificacao", "orbe_selo", "orbe_criacao"] else 3
		"fragmento":
			return 1
		"nucleo", "essencia":
			return 4
	return 0


## Cala o que ja estava no chao de um lugar e o servidor manda de novo na chegada.
func hush(seconds := 2.0) -> void:
	_quiet_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func _play_drop(item: Dictionary) -> void:
	var level := sound_level(item)
	var now := Time.get_ticks_msec()
	# Varios iguais no mesmo instante (bau, chefe) tocam uma vez so.
	if level == 0 or now < _quiet_until or now - _last_played.get(level, -1000) < 80:
		return
	_last_played[level] = now
	_sounds[level - 1].volume_linear = int(Options.read("volume_drop")) / 100.0
	_sounds[level - 1].play()


## Online quem tira o item e o servidor (net.gd); aqui so os que sao deste jogo.
func _process(delta: float) -> void:
	for drop in drops.duplicate():
		if not drop.has("uid") and Village.contains(drop.at):
			drop["age"] = drop.get("age", 0.0) + delta
			if drop.age >= VILLAGE_LIFE:
				remove(drop)


## `restored` = o item ja estava no chao e so esta sendo recolocado, sem som.
func spawn(item: Dictionary, point: Vector3, restored := false) -> void:
	if share.is_valid():
		share.call(item, point)
	else:
		put(item, point, 0, restored)


## Desenha o item no chao daqui. `uid` > 0 = item compartilhado, guardado no servidor.
func put(item: Dictionary, point: Vector3, uid := 0, restored := false) -> void:
	if not restored:
		_play_drop(item)
	var at := Vector3(point.x, 0, point.z)
	var node := DropFx.new()
	node.setup(item, not restored and Time.get_ticks_msec() >= _quiet_until)
	node.position = Iso.place(at)
	world.stage.add_child(node)

	var label := Button.new()
	# Com pedra presa, o nome ganha os engastes desenhados ao lado (com a gema dentro).
	var gems: int = item.sockets if not item.get("fill", []).is_empty() else 0
	label.text = "%s [%d]" % [Items.title(item), item.sockets] if item.sockets > 0 and gems == 0 else Items.title(item)
	if item.get("stack", 1) > 1:
		label.text = "%dx %s" % [item.stack, label.text]
	label.focus_mode = Control.FOCUS_NONE
	label.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	label.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT     # pegar o item vale com qualquer botao
	label.add_theme_font_size_override("font_size", 18 if node.rank >= 5 else 16)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		label.add_theme_color_override(state, item.color)
	var room := gems * PIP + 4.0 if gems > 0 else 0.0
	# Do raro para cima o nome ganha moldura; o unico tem ainda o fundo na cor dele.
	var fill := Color(item.color.darkened(0.82), 0.92) if node.rank >= 5 else Color(0, 0, 0, 0.72)
	var border: Color = item.color if gems > 0 or node.rank >= 3 else Color(0, 0, 0, 0)
	label.add_theme_stylebox_override("normal", _box(fill, border, room))
	label.add_theme_stylebox_override("hover", _box(Color(0.12, 0.1, 0.28, 0.92), item.color, room))
	label.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.16, 0.4, 0.95), item.color, room))
	if gems > 0:
		label.draw.connect(_draw_gems.bind(label, item))
	_layer.add_child(label)

	var drop := {"item": item, "at": at, "node": node, "label": label}
	if uid > 0:
		drop["uid"] = uid
	label.pressed.connect(func(): clicked.emit(drop))
	drops.append(drop)
	_place_label(drop, [])


func remove(drop: Dictionary) -> void:
	drops.erase(drop)
	drop.node.queue_free()
	drop.label.queue_free()


const PIP := 20.0          # lado de cada engaste desenhado no nome
const SOCKET: Texture2D = preload("res://assets/ui/icones/engaste.png")


func _draw_gems(label: Button, item: Dictionary) -> void:
	for i in int(item.sockets):
		var area := Rect2(Vector2(label.size.x - 4.0 - (item.sockets - i) * PIP, (label.size.y - PIP) * 0.5).round(), Vector2.ONE * PIP)
		label.draw_texture_rect(SOCKET, area, false)
		if i < item.fill.size():
			var stone: Dictionary = item.fill[i]
			label.draw_circle(area.get_center(), PIP * 0.42, Color(stone.color, 0.45))
			label.draw_texture_rect(Items.icon(stone), area.grow(-3), false)


func _box(fill: Color, border: Color, room := 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.content_margin_left = 8
	box.content_margin_right = 8 + room
	box.content_margin_top = 1
	box.content_margin_bottom = 2
	return box


func _place_label(drop: Dictionary, placed: Array) -> void:
	var label: Button = drop.label
	var anchor := get_viewport().get_canvas_transform() * Iso.to_screen(drop.at + Vector3.UP * 0.35)
	# Fora da tela nao ha o que arrumar.
	if not get_viewport().get_visible_rect().grow(120).has_point(anchor):
		label.visible = false
		return
	if not drop.has("size"):
		drop["size"] = label.get_combined_minimum_size()
	var size: Vector2 = drop.size
	var rect := Rect2((anchor - Vector2(size.x * 0.5, size.y)).round(), size)
	var moved := true
	while moved:
		moved = false
		for other in placed:
			if rect.intersects(other):
				rect.position.y = other.position.y - size.y - 2.0
				moved = true
	placed.append(rect)
	label.position = rect.position
	label.size = size
	label.visible = not inventory.covers(rect)


## Chamado depois que a camera se move.
func arrange() -> void:
	var placed: Array = []
	var ordered := drops.duplicate()
	ordered.sort_custom(func(a, b): return a.at.z > b.at.z)
	for drop in ordered:
		_place_label(drop, placed)
	preview.queue_redraw()


## Item sob o ponteiro: primeiro pelo nome, depois pelo brilho no chao.
func _drop_at(mouse: Vector2) -> Dictionary:
	if inventory.covers(Rect2(mouse, Vector2.ONE)):
		return {}
	for drop in drops:
		if drop.label.visible and drop.label.get_rect().has_point(mouse):
			return drop
	var camera := get_viewport().get_canvas_transform()
	var zoom := camera.get_scale()
	var best := {}
	var nearest := INF
	for drop in drops:
		var spot := camera * Iso.to_screen(drop.at)
		if Rect2(spot + Vector2(-18, -30) * zoom, Vector2(36, 40) * zoom).has_point(mouse):
			var distance := spot.distance_squared_to(mouse)
			if distance < nearest:
				nearest = distance
				best = drop
	return best


func _draw_preview() -> void:
	# Com algo preso no mouse a atencao e dele.
	if not inventory.held.is_empty():
		return
	var mouse := preview.get_viewport().get_mouse_position()
	var drop := _drop_at(mouse)
	if not drop.is_empty():
		inventory.draw_preview(preview, drop.item, mouse)
