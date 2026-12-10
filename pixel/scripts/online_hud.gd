class_name OnlineHud
extends CanvasLayer
## Nomes em cima dos outros jogadores, o quadro do grupo, a lista de quem esta online (tecla P),
## o menu do botao direito, os pedidos (grupo e negociacao), a mesa de troca e as lojinhas.

const StallWindow := preload("res://scripts/stall_window.gd")
const PartyPanel := preload("res://scripts/party_panel.gd")

const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const FRIEND := Color(0.55, 1.0, 0.6)

var session: OnlineSession

var _names := Control.new()
var _coin: Texture2D = load("res://assets/ui/icones/ouro.png")
var _team := VBoxContainer.new()
var _list: PanelContainer
var _rows := VBoxContainer.new()
var trade := TradeWindow.new()
var inspect := InspectWindow.new()
var stall := StallWindow.new()
var _balloons := {}                  # vendedor -> area do balao na tela

var _invite: PanelContainer
var _invite_text := Label.new()
var _reply_to := Callable()          # recebe true (aceitar) ou false
var _menu := Control.new()           # menu do botao direito; clicar fora fecha


func _ready() -> void:
	layer = 4
	_names.set_anchors_preset(Control.PRESET_FULL_RECT)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.draw.connect(_draw_names)
	var under := CanvasLayer.new()        # os nomes ficam por baixo das janelas do jogo
	under.layer = 1
	add_child(under)
	under.add_child(_names)

	stall.main = session.main         # primeiro: os outros quadros ficam por cima dele
	add_child(stall)
	_team.position = Vector2(16, 90)
	_team.add_theme_constant_override("separation", 4)
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_team)

	_list = _panel(Vector2(560, 160), 480)
	_list.visible = false
	_list.get_child(0).add_child(_rows)

	_invite = _panel(Vector2(580, 90), 440)
	_invite.visible = false
	var box: VBoxContainer = _invite.get_child(0)
	_invite_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style(_invite_text, 18, GOLD)
	box.add_child(_invite_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(buttons)
	buttons.add_child(button("Aceitar", func(): _reply(true)))
	buttons.add_child(button("Recusar", func(): _reply(false)))

	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.visible = false
	_menu.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			close_menu())
	add_child(_menu)
	inspect.main = session.main
	add_child(inspect)
	trade.main = session.main
	add_child(trade)

	Net.roster_changed.connect(refresh)
	Net.invited.connect(func(from, who):
		_ask("%s convidou você para o grupo" % who, func(yes): Net.answer(from, yes)))
	Net.trade_asked.connect(func(from, who):
		_ask("%s quer negociar com você" % who, func(yes): Net.trade_answer(from, yes)))
	refresh()


func toggle_list() -> void:
	_list.visible = not _list.visible
	refresh()


func close_list() -> bool:
	if close_menu() or inspect.close():
		return true
	var was := _list.visible
	_list.visible = false
	return was


func _ask(question: String, reply: Callable) -> void:
	if _invite.visible and _reply_to.is_valid():
		_reply_to.call(false)
	_reply_to = reply
	_invite_text.text = question
	_invite.visible = true


func _reply(yes: bool) -> void:
	_invite.visible = false
	if _reply_to.is_valid():
		_reply_to.call(yes)
	_reply_to = Callable()


func open_menu(other: RemoteHero, screen: Vector2) -> void:
	close_menu()
	var panel := frame()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(text(other.display_name, 17, GOLD))
	var who := other.peer
	box.add_child(button("Inspecionar itens", func():
		session.inspect_player(who)
		close_menu()))
	var invite := button("Convidar para o grupo", func():
		Net.invite(who)
		close_menu())
	invite.disabled = Net.in_party(who)
	box.add_child(invite)
	box.add_child(button("Negociar", func():
		Net.trade_ask(who)
		close_menu()))
	box.add_child(button("Fechar", close_menu))
	_menu.add_child(panel)
	var view := _menu.get_viewport_rect().size
	panel.position = screen.min(view - Vector2(260, 230))
	_menu.visible = true


func close_menu() -> bool:
	var was := _menu.visible
	_menu.visible = false
	for node in _menu.get_children():
		node.queue_free()
	return was


func refresh() -> void:
	for node in _team.get_children() + _rows.get_children():
		node.get_parent().remove_child(node)
		node.queue_free()
	_team.add_child(text("Online: %d   (P)" % Net.roster.size(), 14, Color(0.72, 0.66, 0.54)))
	if not Net.party.is_empty():
		var panel := PartyPanel.new()
		panel.build(_follow)
		_team.add_child(panel)

	if not _list.visible:
		return
	_rows.add_child(text("Jogadores online", 22, GOLD))
	for id: int in Net.roster:
		var who: Dictionary = Net.roster[id]
		var line := HBoxContainer.new()
		var label := text("%s  ·  %s Nv %d  ·  %s" % [who.name, Skills.CLASS_NAMES.get(who["class"], ""), who.level,
				"" if who.area == "" else Campaign.name_of(who.area)], 15, FRIEND if Net.in_party(id) else PARCHMENT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		if id != Net.my_id() and not Net.in_party(id):
			line.add_child(button("Convidar", Net.invite.bind(id), 14))
		_rows.add_child(line)
	_rows.add_child(button("Fechar", toggle_list, 15))


func _follow(area: String) -> void:
	session.main.travel(area, "entrada")


func _process(_delta: float) -> void:
	_team.visible = not session.main.inventory.stash_open and not session.main.inventory.shop_open and not session.main.skill_menu.visible \
			and not session.main.sheet.visible and not session.main.pause_menu.visible and not session.main.wiki.visible and not stall.blocking()
	_names.queue_redraw()


## De quem e o balao de lojinha neste ponto da tela (0 = nenhum).
func balloon_at(screen: Vector2) -> int:
	for id: int in _balloons:
		if _balloons[id].has_point(screen):
			return id
	return 0


## Balaozinho de fala com a moeda e o nome da lojinha; a ponta fica em `tip`.
func _draw_balloon(font: Font, tip: Vector2, title: String, mouse: Vector2) -> Rect2:
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 38.0
	var box := Rect2((tip + Vector2(-width * 0.5, -31.0)).round(), Vector2(roundf(width), 24.0))
	var lit := box.grow(4.0).has_point(mouse)
	var paper := Color(1.0, 0.97, 0.86) if lit else Color(0.95, 0.88, 0.69)
	var edge := Color(0.36, 0.2, 0.07)
	var skin := StyleBoxFlat.new()
	skin.bg_color = paper
	skin.border_color = edge
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(12)
	skin.shadow_color = Color(0, 0, 0, 0.35)
	skin.shadow_size = 3
	_names.draw_style_box(skin, box)
	var low := box.end.y
	_names.draw_colored_polygon(PackedVector2Array([Vector2(tip.x - 6, low - 2), Vector2(tip.x + 6, low - 2), Vector2(tip.x, low + 6)]), paper)
	_names.draw_polyline(PackedVector2Array([Vector2(tip.x - 6, low - 1), Vector2(tip.x, low + 6), Vector2(tip.x + 6, low - 1)]), edge, 1.5, true)
	_names.draw_texture_rect(_coin, Rect2(box.position + Vector2(8, 3), Vector2(18, 18)), false)
	_names.draw_string(font, box.position + Vector2(29, 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.2, 0.11, 0.05))
	return box.grow(4.0)


func _draw_names() -> void:
	_balloons = {}
	if session.main.automap.visible or session.main.loading.busy():
		return
	var font := ThemeDB.fallback_font
	var mouse := _names.get_viewport().get_mouse_position()
	if stall.selling():
		var own: Vector2 = session.main.bestiary.on_screen(session.main.player.pos + Vector3.UP * 2.0).round()
		_draw_balloon(font, own, stall.title, mouse)
	for other: RemoteHero in session.avatars.values():
		if not other.ready_to_hunt():
			continue
		var at: Vector2 = session.main.bestiary.on_screen(other.pos + Vector3.UP * (2.9 if other.shop == "" else 2.1)).round()   # sentado: mais baixo
		# O nivel que muda chega pela lista de quem esta online (o boneco de quem saiu nao esta nela).
		var text := "%s  ·  Nv %d" % [other.display_name, Net.roster.get(other.peer, {}).get("level", other.level)]
		var lift := Vector2(0, 7 if other.es >= 0.0 else 0)       # a barra do escudo pede espaco sob o nome
		var place := at - lift - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, 0)
		_names.draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
		_names.draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, FRIEND if Net.in_party(other.peer) else PARCHMENT)
		if other.es >= 0.0:
			_thin_bar(at + Vector2(0, -2), other.es, Color(0.72, 0.92, 1.0))
		Bestiary.life_bar(_names, at + Vector2(0, 5), other.life)
		if other.mana >= 0.0:
			_thin_bar(at + Vector2(0, 12), other.mana, Color(0.28, 0.48, 1.0))
		if other.shop != "":
			_balloons[other.peer] = _draw_balloon(font, at - lift + Vector2(0, -14), other.shop, mouse)


## Escudo de energia e mana do companheiro, finas, junto da barra de vida.
func _thin_bar(at: Vector2, share: float, color: Color) -> void:
	var bar := Rect2((at - Vector2(23, 0)).round(), Vector2(46, 4))
	_names.draw_rect(bar.grow(1), Color(0, 0, 0, 0.85))
	_names.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), bar.size.y)), color)


func _panel(at: Vector2, width: float) -> PanelContainer:
	var panel := frame()
	panel.position = at
	panel.custom_minimum_size = Vector2(width, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	add_child(panel)
	return panel


static func frame() -> PanelContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.065, 0.048, 0.04, 0.97)
	box.border_color = Color(0.55, 0.4, 0.22)
	box.set_border_width_all(3)
	box.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", box)
	return panel


static func style(label: Label, size_px: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)


static func text(content: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = content
	style(label, size_px, color)
	return label


static func button(caption: String, pressed: Callable, size_px := 16) -> Button:
	var made := Button.new()
	made.text = caption
	made.focus_mode = Control.FOCUS_NONE
	made.add_theme_font_size_override("font_size", size_px)
	made.pressed.connect(pressed)
	return made
