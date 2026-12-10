extends Control
## "Seus personagens": uma carta por vaga, com o boneco vestido do jeito que foi salvo,
## classe, nivel, experiencia e lugar. Os itens aparecem so no corpo do boneco.
## As molduras vem do ChatGPT (ferramentas/recortar_molduras.py, na raiz).
## Sem class_name de proposito: o titulo carrega este arquivo com preload.

signal chosen(number: int, filled: bool)
signal closed

const STAGE := Vector2(1600, 900)
const CARD := Vector2(280, 746)     # o dobro da arte
const GAP := 40.0
const TOP := 90.0
const HERO_SCALE := 5.0
const FEET := Vector2(140, 474)       # em cima do pedestal
const RED := Color(0.95, 0.5, 0.42)
const DULL := Color(0.72, 0.66, 0.54)

var _stage := Control.new()
var _cards: Array = []
var _confirm: Control          # a pergunta de exclusao, quando aberta
var _leaving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.012, 0.03, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	resized.connect(_center)
	_center()

	var heading := Label.new()
	heading.text = "Seus personagens"
	heading.position = Vector2(0, 24)
	heading.size = Vector2(STAGE.x, 56)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(heading, 40, TitleScreen.GOLD, 8)
	_stage.add_child(heading)

	var back := TitleScreen._button(_stage, "Voltar", func(): closed.emit(), 21, 44)
	_place(back, Rect2(STAGE.x * 0.5 - 120.0, 848, 240, 44))
	_build_cards()


## Esc: fecha a pergunta de exclusao. false = nao havia pergunta aberta.
func cancel() -> bool:
	if _confirm == null:
		return false
	_confirm.queue_free()
	_confirm = null
	return true


func _center() -> void:
	_stage.position = ((size - STAGE) * 0.5).round()


static func _place(control: Control, rect: Rect2) -> void:
	control.custom_minimum_size = rect.size
	control.position = rect.position
	control.size = rect.size


func _build_cards() -> void:
	for card: Card in _cards:
		_stage.remove_child(card)
		card.queue_free()
	_cards.clear()
	var left := (STAGE.x - SaveGame.SLOTS * CARD.x - (SaveGame.SLOTS - 1) * GAP) * 0.5
	for number in range(1, SaveGame.SLOTS + 1):
		var card := Card.new(number, SaveGame.peek(number))
		card.position = Vector2(left + (number - 1) * (CARD.x + GAP), TOP)
		_stage.add_child(card)
		_cards.append(card)
		if card.info.is_empty():
			card.button = TitleScreen._button(card, "Criar personagem", _pick.bind(card), 19, 48)
			_place(card.button, Rect2(36, 638, 208, 48))
			card.gui_input.connect(_click_empty.bind(card))
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			card.button = TitleScreen._button(card, "Jogar", _pick.bind(card), 23, 48)
			_place(card.button, Rect2(36, 638, 134, 48))
			var erase := TitleScreen._button(card, "Excluir", _ask_delete.bind(card), 15, 48)
			erase.add_theme_color_override("font_color", RED)
			_place(erase, Rect2(176, 638, 68, 48))


func _click_empty(event: InputEvent, card: Card) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_pick(card)


func _pick(card: Card) -> void:
	if _leaving:
		return
	var filled := not card.info.is_empty()
	if filled:
		_leaving = true
		card.button.text = "Carregando..."
	chosen.emit(card.number, filled)


# ------------------------------------------------------------------- exclusao

func _ask_delete(card: Card) -> void:
	if _leaving or _confirm != null:
		return
	_confirm = ColorRect.new()
	_confirm.color = Color(0, 0, 0, 0.7)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.z_index = 10
	add_child(_confirm)
	var panel := PanelContainer.new()
	var box := TitleScreen._box(Color(0.07, 0.05, 0.04, 0.98), TitleScreen.BRONZE)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", box)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(middle)
	middle.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Excluir personagem?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(title, 28, TitleScreen.GOLD, 6)
	column.add_child(title)
	var about := Label.new()
	about.text = "%s, nível %d\nEle será apagado para sempre, com itens e baú.\nNão dá para desfazer." % [
			Skills.CLASS_NAMES.get(card.info["class"], "Paladino"), card.info.level]
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(about, 19, TitleScreen.PARCHMENT, 5)
	column.add_child(about)
	var erase := TitleScreen._button(column, "Excluir para sempre", _delete_now.bind(card.number), 22, 56)
	erase.add_theme_color_override("font_color", RED)
	TitleScreen._button(column, "Cancelar", func(): cancel(), 21, 46)


func _delete_now(number: int) -> void:
	SaveGame.delete(number)
	cancel()
	_build_cards()


# ---------------------------------------------------------------------- carta

class Card extends Control:
	var number := 1
	var info := {}               # SaveGame.peek; vazio = vaga livre
	var button: Button
	var _hero: HeroSprite
	var _frame: Texture2D        # moldura da classe (ou a apagada, na vaga vazia)
	var _tone := TitleScreen.BRONZE
	var _clock := 0.0
	var _lit := 0.0

	func _init(slot_number: int, data: Dictionary) -> void:
		number = slot_number
		info = data
		size = CARD
		var art := "vazia" if info.is_empty() else str(info["class"])
		_frame = load("res://assets/ui/personagens/%s.png" % art)
		if info.is_empty():
			return
		var equipped: Dictionary = info.equipped
		var id: String = info["class"]
		_tone = ClassMedallion.TONE.get(id, TitleScreen.GOLD)
		_hero = HeroSprite.new(true)
		_hero.set_class(id)
		for layer: String in HeroSprite.LAYERS:
			var look := HeroSprite.look_of(equipped.get(layer, {}))
			_hero.wear(layer, look[0], look[1], look[2])
		_hero.position = FEET
		_hero.scale = Vector2.ONE * HERO_SCALE
		add_child(_hero)

	func _process(delta: float) -> void:
		_clock += delta
		var over := Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		_lit = move_toward(_lit, 1.0 if over else 0.0, delta * 6.0)
		if _hero != null:
			# Com o mouse em cima o boneco anda no lugar.
			var anim := "walk" if over else "idle"
			_hero.show_frame(anim, 0.0, int(_clock * float(_hero.sheet.anims[anim].fps)) % _hero.frames(anim))
		queue_redraw()

	func _draw() -> void:
		# A carta sob o mouse acende.
		var light := lerpf(0.84, 1.12, _lit)
		draw_texture_rect(_frame, Rect2(Vector2.ZERO, size), false, Color(light, light, light))
		if info.is_empty():
			_draw_empty()
		else:
			_draw_filled()

	func _draw_empty() -> void:
		write(self, Vector2(0, 139), size.x, "Vaga %d" % number, 24, TitleScreen.PARCHMENT)
		var middle := Vector2(size.x * 0.5, 345)
		var color := TitleScreen.BRONZE.lerp(TitleScreen.GOLD, _lit)
		draw_arc(middle, 42.0 + _lit * 4.0, 0.0, TAU, 40, color, 3.0)
		draw_rect(Rect2(middle - Vector2(20, 3), Vector2(40, 6)), color)
		draw_rect(Rect2(middle - Vector2(3, 20), Vector2(6, 40)), color)
		write(self, Vector2(0, 596), size.x, "Nenhum herói aqui ainda", 16, DULL)

	func _draw_filled() -> void:
		var id: String = info["class"]
		write(self, Vector2(0, 140), size.x, Skills.CLASS_NAMES.get(id, "Paladino"), 28, _tone)
		if info.selling:
			# Lojinha deste personagem aberta no servidor.
			var board := Rect2(46, 154, 188, 34)
			draw_rect(board.grow(2.0), Color(0.36, 0.2, 0.07))
			draw_rect(board, Color(0.95, 0.87, 0.66))
			draw_texture_rect(preload("res://assets/ui/icones/ouro.png"), Rect2(board.position + Vector2(8, 5), Vector2(24, 24)), false)
			draw_string(ThemeDB.fallback_font, board.position + Vector2(34, 23), "VENDA ATIVA", HORIZONTAL_ALIGNMENT_CENTER, 148, 17, Color(0.2, 0.11, 0.05))

		var level: int = info.level
		var share := 1.0 if level >= Hero.MAX_LEVEL else clampf(float(info.xp) / Hero.xp_for(level), 0.0, 1.0)
		write(self, Vector2(40, 567), 200.0, "Nível %d" % level, 21, TitleScreen.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		write(self, Vector2(40, 567), 200.0, "XP %d%%" % floori(share * 100.0), 13, DULL, HORIZONTAL_ALIGNMENT_RIGHT)
		var bar := Rect2(40, 574, 200, 8)
		draw_rect(bar, Color(0, 0, 0, 0.7))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), Color(0.85, 0.65, 0.22))
		draw_rect(bar, TitleScreen.BRONZE, false, 1.0)

		write(self, Vector2(34, 604), 212.0, info.place, 15, TitleScreen.PARCHMENT)
		var totals := Items.totals(info.equipped)
		write(self, Vector2(34, 625), 212.0, "Dano %d · %s %d · Ouro %d" % [totals.damage, "Escudo" if totals.es > totals.defense else "Armadura", maxi(totals.es, totals.defense), info.gold], 12, DULL)

	## Texto com contorno, alinhado dentro de `width` a partir de `at` (linha de base).
	static func write(on: CanvasItem, at: Vector2, width: float, text: String, size_px: int, color: Color,
			align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
		var font := ThemeDB.fallback_font
		on.draw_string_outline(font, at, text, align, width, size_px, 5, Color(0.05, 0.02, 0.01))
		on.draw_string(font, at, text, align, width, size_px, color)
