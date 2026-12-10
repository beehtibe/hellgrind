extends Control
## Configuracoes: som, barras de vida e tela. Abre pelo menu do Esc e pelo menu inicial.
## Cada escolha de barra mostra um exemplo com os desenhos do proprio jogo.
## Sem class_name de proposito: quem usa carrega este arquivo com preload.

signal changed
signal closed

const BOARD := Vector2(1100, 800)
const ZOOMS := [2.0, 3.0, 4.0, 5.0]
const SOUNDS := [["volume", "Volume geral"], ["volume_drop", "Som dos itens que caem"]]
const BARS := [["vida_monstros", "VIDA DOS MONSTROS"], ["vida_heroi", "VIDA EM CIMA DO MEU PERSONAGEM"]]
const MODES := [["sempre", "Sempre mostrar"], ["dano", "Só com dano"], ["nunca", "Nunca mostrar"]]
const CARD := Vector2(330, 178)
const SCALE := 2.0                 # tamanho dos bonecos de exemplo
const FEET := 162.0                # altura dos pes dentro da carta
const SPOTS := [95.0, 235.0]       # o inteiro e o ferido

const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const DULL := Color(0.62, 0.56, 0.46)

var _board := Control.new()
var _dragging := ""                # o volume sendo arrastado
var _sample := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_board.size = BOARD
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	_sample.stream = AudioStreamWAV.load_from_file("res://assets/audio/drop_4.wav")
	add_child(_sample)


func open() -> void:
	if _board.get_child_count() == 0:
		_build_examples()          # so na primeira vez que alguem abre
	visible = true
	_dragging = ""


func close() -> void:
	visible = false
	_dragging = ""
	closed.emit()


## Dois bonecos por carta: o da esquerda inteiro, o da direita ferido.
func _build_examples() -> void:
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Monster.FOLDER + "monstros.json"))
	var imp: Dictionary = sheet.diabrete
	for row in BARS.size():
		for column in MODES.size():
			for x in SPOTS:
				var figure: Sprite2D
				if row == 0:
					figure = Sprite2D.new()
					figure.texture = load(Monster.FOLDER + "diabrete.png")
					figure.centered = false
					figure.region_enabled = true
					figure.region_rect = Rect2(0, 0, imp.celula[0], imp.celula[1])
					figure.offset = -Vector2(imp.ancora[0], imp.ancora[1])
				else:
					var hero := HeroSprite.new(true)
					for layer: String in HeroSprite.CLOTHES:
						hero.wear(layer, "ferro", layer)
					figure = hero
				figure.position = _card(row, column).position + Vector2(x, FEET)
				figure.scale = Vector2(SCALE, SCALE)
				figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_board.add_child(figure)


# --------------------------------------------------------------------- lugares

func _slider(index: int) -> Rect2:
	return Rect2(390, 108 + index * 46, 570, 18)


func _card(row: int, column: int) -> Rect2:
	return Rect2(Vector2(40 + column * (CARD.x + 15), 232 + row * (CARD.y + 40)), CARD)


func _toggle(index: int) -> Rect2:
	return Rect2(40 + index * 345, 680, CARD.x, 46)


func _back() -> Rect2:
	return Rect2(BOARD.x * 0.5 - 130, 742, 260, 44)


# --------------------------------------------------------------------- comandos

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_click(_local(event.position))
		elif _dragging != "":
			_dragging = ""
			_sample.volume_linear = int(Options.read("volume_drop")) / 100.0
			_sample.play()          # solta o botao e ouve como ficou
	elif event is InputEventMouseMotion and _dragging != "":
		_drag(_local(event.position))


func _local(point: Vector2) -> Vector2:
	return _board.get_global_transform_with_canvas().affine_inverse() * point


func _click(at: Vector2) -> void:
	for i in SOUNDS.size():
		if _slider(i).grow_individual(14, 12, 14, 12).has_point(at):
			_dragging = SOUNDS[i][0]
			_drag(at)
			return
	for row in BARS.size():
		for column in MODES.size():
			if _card(row, column).has_point(at):
				_write(BARS[row][0], MODES[column][0])
				return
	if _toggle(0).has_point(at):
		_write("tela_cheia", not Options.read("tela_cheia"))
		Options.apply_fullscreen(Options.read("tela_cheia"))
	elif _toggle(1).has_point(at):
		_write("fps", not Options.read("fps"))
	elif _toggle(2).has_point(at):
		_write("zoom", ZOOMS[(ZOOMS.find(Options.read("zoom")) + 1) % ZOOMS.size()])
	elif _back().has_point(at):
		close()


func _drag(at: Vector2) -> void:
	var rect := _slider(0 if _dragging == SOUNDS[0][0] else 1)
	_write(_dragging, roundi(clampf((at.x - rect.position.x) / rect.size.x, 0.0, 1.0) * 20.0) * 5)
	Options.apply_volume()


func _write(key: String, value: Variant) -> void:
	Options.write(key, value)
	changed.emit()


# --------------------------------------------------------------------- desenho

func _process(_delta: float) -> void:
	if not visible:
		return
	# Pela tela, e nao pelo proprio tamanho: dentro do menu do Esc o pai tem tamanho zero.
	var view := get_viewport_rect().size
	var fit := minf(1.0, minf(view.x / BOARD.x, view.y / BOARD.y))
	_board.scale = Vector2(fit, fit)
	_board.position = ((view - BOARD * fit) * 0.5).floor()
	queue_redraw()
	_board.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.01, 0.008, 0.02, 0.85))


func _draw_board() -> void:
	var font := ThemeDB.fallback_font
	var mouse := _local(get_viewport().get_mouse_position())
	var whole := Rect2(Vector2.ZERO, BOARD)
	_board.draw_rect(whole, Color(0.065, 0.048, 0.04, 0.99))
	_board.draw_rect(whole, BRONZE, false, 3.0)
	_board.draw_rect(whole.grow(-7), Color(BRONZE, 0.45), false, 1.0)
	_text(font, Vector2(BOARD.x * 0.5, 50), "Configurações", 32, GOLD)

	_heading(font, 84, "SOM")
	for i in SOUNDS.size():
		var rect := _slider(i)
		var value := int(Options.read(SOUNDS[i][0]))
		_left(font, Vector2(60, rect.position.y + 16), SOUNDS[i][1], 20, PARCHMENT)
		_board.draw_rect(rect, Color(0.02, 0.015, 0.01))
		_board.draw_rect(Rect2(rect.position, Vector2(rect.size.x * value / 100.0, rect.size.y)), Color(0.85, 0.55, 0.15))
		_board.draw_rect(rect, BRONZE, false, 2.0)
		var knob := Rect2(rect.position.x + rect.size.x * value / 100.0 - 7, rect.position.y - 6, 14, rect.size.y + 12)
		_board.draw_rect(knob, GOLD)
		_board.draw_rect(knob, Color.BLACK, false, 2.0)
		_text(font, Vector2(1015, rect.position.y + 17), "Mudo" if value == 0 else "%d%%" % value, 20, Color.WHITE)

	for row in BARS.size():
		_heading(font, _card(row, 0).position.y - 14, BARS[row][1])
		for column in MODES.size():
			_draw_card(font, row, column, mouse)

	var yes := func(value: bool): return "Sim" if value else "Não"
	var labels := ["Tela cheia:  %s" % yes.call(Options.read("tela_cheia")), "Mostrar FPS:  %s" % yes.call(Options.read("fps")),
			"Zoom da câmera:  %dx" % int(Options.read("zoom"))]
	for i in labels.size():
		_button(font, _toggle(i), labels[i], mouse)
	_button(font, _back(), "Voltar", mouse)


func _draw_card(font: Font, row: int, column: int, mouse: Vector2) -> void:
	var rect := _card(row, column)
	var mode: String = MODES[column][0]
	var picked: bool = Options.read(BARS[row][0]) == mode
	var over := rect.has_point(mouse)
	_board.draw_rect(rect, Color(0.27, 0.17, 0.07) if picked else (Color(0.17, 0.115, 0.065) if over else Color(0.11, 0.08, 0.055)))
	_board.draw_rect(rect, GOLD if picked else (PARCHMENT if over else Color(BRONZE, 0.7)), false, 4.0 if picked else 2.0)
	_text(font, Vector2(rect.get_center().x, rect.position.y + 28), MODES[column][1], 20, GOLD if picked else PARCHMENT)
	var height: float = (Monster.KINDS.diabrete.height + 0.45 if row == 0 else 2.75) * Iso.PPY * SCALE
	for i in SPOTS.size():
		var hurt := i == 1
		if mode == "nunca" or (mode == "dano" and not hurt):
			continue
		var share := 0.45 if hurt else 1.0
		var bar := Rect2((rect.position + Vector2(SPOTS[i] - 32, FEET - height)).round(), Vector2(64, 7))
		_board.draw_rect(bar.grow(2), Color(0, 0, 0, 0.9))
		var color := Color(0.85, 0.14, 0.09) if row == 0 else (Color(0.3, 0.85, 0.3) if not hurt else Color(0.95, 0.72, 0.2))
		_board.draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), color)


func _heading(font: Font, baseline: float, text: String) -> void:
	_left(font, Vector2(40, baseline), text, 17, GOLD)
	var from := 52.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_board.draw_line(Vector2(from, baseline - 6), Vector2(BOARD.x - 40, baseline - 6), Color(BRONZE, 0.6), 2.0)


func _button(font: Font, rect: Rect2, text: String, mouse: Vector2) -> void:
	var over := rect.has_point(mouse)
	_board.draw_rect(rect, Color(0.32, 0.19, 0.08) if over else Color(0.12, 0.085, 0.05))
	_board.draw_rect(rect, GOLD if over else BRONZE, false, 2.0)
	_text(font, rect.get_center() + Vector2(0, 7), text, 19, Color.WHITE if over else PARCHMENT)


func _left(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	_board.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	_board.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	_left(font, center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0), text, size_px, color)
