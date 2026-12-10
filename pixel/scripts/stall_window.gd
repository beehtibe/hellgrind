extends Control
## A lojinha do jogador, so no online. Tres telas: montar (itens e precos), vendendo (o boneco fica
## sentado, AFK) e comprar na loja de outro. O que esta a venda SAI da mochila e vai para o servidor,
## que continua vendendo mesmo com o dono fora. A lista fica em inventory.stall (na partida salva) so
## para o acerto: quando o servidor fecha a loja, os vendidos viram pagamento e o resto volta.
## Quem compra paga na hora e recebe de volta se o item ja tiver saido.

enum Mode { OFF, SETUP, SELLING, BUY }

const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const FRIEND := Color(0.55, 1.0, 0.6)
const BAD := Color(1.0, 0.48, 0.38)
## pecas das janelas (arte do ChatGPT): [arquivo, margens que nao esticam, folga do conteudo], em x e y
const ART := "res://assets/ui/loja_%s.png"

var main: Node2D
static var title := ""             # nome da minha loja aberta

var _mode := Mode.OFF
var _closing := false              # pedi para fechar e espero o servidor
## a conexao caiu comigo sentado vendendo: ao reconectar, a loja segue aberta
static var _keep_selling := false
var _log: Array = []               # as vendas que chegaram nesta sessao
var _draft: Array = []             # montando: {"entry" (da mochila), "price", "coin"}
var _name := ""
var _seller := 0                   # de quem e a loja que estou olhando
var _seller_title := ""
var _goods: Array = []
var _payment: Array = []           # [moeda, quanto] ja tirados, esperando o servidor

var _shade := ColorRect.new()
var _holder := Control.new()
var _tip := Control.new()
var _pointed := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_shade.color = Color(0, 0, 0, 0.55)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_tip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.draw.connect(func():
		if not _pointed.is_empty():
			main.inventory.draw_preview(_tip, _pointed, _tip.get_viewport().get_mouse_position()))
	add_child(_tip)
	Net.shop_goods.connect(_on_goods)
	Net.shop_sold.connect(_on_sold)
	Net.shop_bought.connect(_on_bought)
	Net.shop_refused.connect(_on_refused)
	Net.shop_closed.connect(_on_closed)
	Net.shop_resumed.connect(_on_resumed)
	Net.welcomed.connect(_resume)
	# Aceitou negociar enquanto montava ou comprava: a mesa de troca toma o lugar.
	Net.trade_opened.connect(func(_who):
		if blocking():
			_hide())


func selling() -> bool:
	return _mode == Mode.SELLING


## Montando ou comprando, o mundo nao recebe comandos.
func blocking() -> bool:
	return _mode == Mode.SETUP or _mode == Mode.BUY


func paying() -> bool:
	return not _payment.is_empty()


# ------------------------------------------------------------------ abrir e fechar

func setup() -> void:
	if _mode == Mode.SELLING:
		ask_close()
		return
	if _mode == Mode.SETUP:
		_hide()
		return
	if main.loading.busy() or main.player.state == Player.State.DEAD or main.online.hud.trade.visible:
		return
	if not main.inventory.stall.is_empty():
		main.hotbar.notify("Você ainda tem uma lojinha aberta em outro servidor")
		return
	if Net.area != "vila" or main.here() != "vila":
		main.hotbar.notify("A lojinha só pode ser aberta na vila")
		return
	_clear_the_screen()
	_draft = []
	_mode = Mode.SETUP
	_build()


func visit(seller: int) -> void:
	if _mode != Mode.OFF:
		return
	_clear_the_screen()
	_seller = seller
	_seller_title = ""
	_goods = []
	_mode = Mode.BUY
	_build()
	Net.shop_look(seller)


func _clear_the_screen() -> void:
	main._close_windows()
	main.sheet.visible = false
	main.skill_menu.visible = false
	main.automap.visible = false
	main.debug_menu.visible = false
	main.hud_menu.close()
	main.hotbar.close_picker()
	if main.inventory.visible:
		main.inventory.toggle()
	main.player.stop()
	main._holding = false
	main._repeat_id = ""
	main.bestiary.target = null


func _open_shop() -> void:
	var inventory: Inventory = main.inventory
	_draft = _draft.filter(func(d): return d.entry in inventory.bag)
	if _draft.is_empty():
		_build()
		return
	var goods: Array = []
	for i in _draft.size():
		var draft: Dictionary = _draft[i]
		inventory.bag.erase(draft.entry)
		goods.append({"id": i + 1, "item": draft.entry.item, "price": draft.price, "coin": draft.coin})
	_draft = []
	inventory.stall = goods
	var mine: String = Net.roster.get(Net.my_id(), {}).get("name", Net.my_name)
	title = _name.strip_edges() if _name.strip_edges() != "" else "Loja de %s" % mine
	inventory.stall_key = "%d-%d" % [int(Time.get_unix_time_from_system()), randi()]
	inventory.stall_server = Net.server_id
	_log = []
	_closing = false
	_mode = Mode.SELLING
	main.player.cancel()
	if not main.player.sitting:
		main.player.toggle_sit()
	var state: Array = main.online.state_now()
	state[2] = "sit"
	state[4] = 99            # o ultimo quadro: ja sentado
	Net.shop_open(inventory.stall_key, title, goods, state)
	main._save_game()
	_build()


func ask_close() -> void:
	if _mode != Mode.SELLING or _closing:
		return
	_closing = true
	Net.shop_close(main.inventory.stall_key)
	_build()


## Viagem: o que esta aberto fecha.
func leaving() -> void:
	if _mode == Mode.SELLING:
		ask_close()
	else:
		_hide()


## Saindo do jogo ou sem conexao: a loja fica no servidor, vendendo.
func detach() -> void:
	_keep_selling = _mode == Mode.SELLING and not _closing
	if paying():
		main.inventory.give_coin(_payment[0], _payment[1])
		_payment = []
	_hide()


## Entrou no servidor com uma loja deste personagem la: acerta as contas.
func _resume() -> void:
	var inventory: Inventory = main.inventory
	var keep: bool = _keep_selling and main.player.sitting
	_keep_selling = false
	if not inventory.stall.is_empty() and inventory.stall_server == Net.server_id:
		Net.shop_resume(inventory.stall_key, keep)


func _give_back() -> void:
	for entry: Dictionary in main.inventory.stall:
		main.keep_item(entry.item)
	main.inventory.stall = []


func _hide() -> void:
	_mode = Mode.OFF
	_pointed = {}
	visible = false


# ------------------------------------------------------------------ respostas do servidor

func _on_closed(key: String, reason: String, sales: Array) -> void:
	if key != main.inventory.stall_key:
		return
	var had: int = main.inventory.stall.size()
	var sold := _settle(sales)
	var left: int = main.inventory.stall.size()
	_give_back()
	if _mode == Mode.SELLING:
		_hide()
		if main.player.sitting:
			main.player.toggle_sit()
	main._save_game()
	Net.shop_ack(key)
	if had == 0 and sold == 0 and reason == "":
		return
	if reason == "":
		reason = "Lojinha fechada: %d vendido(s), %d item(ns) de volta" % [sold, left] if left > 0 else "Vendeu tudo! Lojinha fechada"
	main.hotbar.notify(reason)


func _on_resumed(key: String, sales: Array) -> void:
	if key != main.inventory.stall_key:
		return
	_settle(sales)
	title = title if title != "" else "Minha loja"
	_closing = false
	_mode = Mode.SELLING
	main._save_game()
	_build()


## Paga o que foi vendido e ainda esta na minha lista (o mesmo aviso pode chegar duas vezes).
func _settle(sales: Array) -> int:
	var count := 0
	for sale: Dictionary in sales:
		if _paid(sale.id, sale.buyer):
			count += 1
	return count


func _paid(listing: int, buyer: String) -> bool:
	for entry: Dictionary in main.inventory.stall:
		if entry.id == listing:
			main.inventory.stall.erase(entry)
			main.inventory.give_coin(entry.coin, entry.price)
			var line := "%s comprou %s por %s" % [buyer, _named(entry.item), price_text(entry.coin, entry.price)]
			_log.push_front(line)
			main.hotbar.notify(line)
			return true
	return false


func _on_sold(listing: int, buyer: String) -> void:
	if _paid(listing, buyer):
		main._save_game()
		if _mode == Mode.SELLING:
			_build()


func _on_goods(seller: int, shop_title: String, goods: Array) -> void:
	if _mode != Mode.BUY or seller != _seller:
		return
	if shop_title == "":
		_hide()
		main.hotbar.notify("A lojinha fechou")
		return
	_seller_title = shop_title
	_goods = goods
	_build()


func _buy(entry: Dictionary) -> void:
	if paying():
		return
	var inventory: Inventory = main.inventory
	if not inventory.take_coin(entry.coin, entry.price):
		main.hotbar.notify("Você não tem %s" % price_text(entry.coin, entry.price))
		return
	if not inventory.can_receive([entry.item]):
		inventory.give_coin(entry.coin, entry.price)
		main.hotbar.notify("Mochila cheia")
		return
	_payment = [entry.coin, entry.price]
	Net.shop_buy(_seller, entry.id, entry.price, entry.coin)
	_build()


func _on_bought(item: Dictionary) -> void:
	_payment = []
	main.keep_item(item)
	main.hotbar.notify("Comprado: %s" % _named(item))
	main._save_game()
	if _mode == Mode.BUY:
		_build()


func _on_refused(reason: String) -> void:
	if paying():
		main.inventory.give_coin(_payment[0], _payment[1])
		_payment = []
	main.hotbar.notify(reason)
	if _mode == Mode.BUY:
		Net.shop_look(_seller)


# ------------------------------------------------------------------ moedas

static func coins() -> Array:
	return Net.SHOP_COINS.filter(func(c): return (c != "orbe_destino" or Items.fate_ready()) and (c != "orbe_selo" or Items.seal_ready()) and (c != "orbe_criacao" or Items.add_ready()))


static func coin_name(coin: String) -> String:
	return "Ouro" if coin == "ouro" else Items.from_key(coin).name


static func coin_icon(coin: String) -> Texture2D:
	return load("res://assets/ui/icones/ouro.png") if coin == "ouro" else Items.icon(Items.from_key(coin))


static func price_text(coin: String, amount: int) -> String:
	if coin == "ouro":
		return "%s de ouro" % Inventory.thousands(amount)
	return "%d × %s" % [amount, coin_name(coin)]


static func _named(item: Dictionary) -> String:
	var count := int(item.get("stack", 1))
	return Items.title(item) if count <= 1 else "%s (x%d)" % [Items.title(item), count]


# ------------------------------------------------------------------ desenho das telas

func _build() -> void:
	_pointed = {}
	for node in _holder.get_children():
		_holder.remove_child(node)
		node.queue_free()
	visible = _mode != Mode.OFF
	_shade.visible = blocking()
	mouse_filter = Control.MOUSE_FILTER_STOP if blocking() else Control.MOUSE_FILTER_IGNORE
	if _mode == Mode.OFF:
		return
	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frame := _skin("janela", Vector2(60, 84), Vector2(54, 50))
	frame.content_margin_top = 92        # abaixo das franjas
	panel.add_theme_stylebox_override("panel", frame)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	panel.add_child(page)
	if _mode == Mode.SELLING:
		_holder.add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		_build_selling(page)
		return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(center)
	center.add_child(panel)
	if _mode == Mode.SETUP:
		_build_setup(page)
	else:
		_build_buy(page)


static func _skin(piece: String, margin: Vector2, padding: Vector2, tint := Color.WHITE) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(ART % piece)
	box.texture_margin_left = margin.x
	box.texture_margin_right = margin.x
	box.texture_margin_top = margin.y
	box.texture_margin_bottom = margin.y
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	box.modulate_color = tint
	return box


## Campo de digitar ou escolher: couro escuro com filete dourado.
func _field(control: Control) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.09, 0.055, 0.035)
		box.border_color = Color(1.0, 0.8, 0.35) if state in ["hover", "focus"] else Color(0.62, 0.44, 0.18)
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		box.set_content_margin_all(8)
		box.draw_center = state != "focus"
		control.add_theme_stylebox_override(state, box)
	control.add_theme_color_override("font_color", PARCHMENT)


## Cartao de couro com o que vai dentro numa linha.
func _card(parent: Control, width := 0.0) -> HBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _skin("cartao", Vector2(28, 24), Vector2(24, 16)))
	card.custom_minimum_size = Vector2(width, 0)
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	parent.add_child(card)
	return row


## Botao vermelho com borda dourada (cinza quando nao da para usar).
func _button(caption: String, pressed: Callable, size_px := 17, width := 150.0) -> Button:
	var made := OnlineHud.button(caption, pressed, size_px)
	made.custom_minimum_size = Vector2(width, 46)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var narrow := width < 80.0
	var margin := Vector2(14, 12) if narrow else Vector2(32, 14)
	var padding := Vector2(8, 4) if narrow else Vector2(24, 6)
	made.add_theme_stylebox_override("normal", _skin("botao", margin, padding))
	made.add_theme_stylebox_override("hover", _skin("botao", margin, padding, Color(1.35, 1.25, 1.15)))
	made.add_theme_stylebox_override("pressed", _skin("botao", margin, padding, Color(0.75, 0.7, 0.7)))
	made.add_theme_stylebox_override("disabled", _skin("botao_apagado", margin, padding))
	made.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	made.add_theme_color_override("font_hover_color", Color.WHITE)
	made.add_theme_color_override("font_disabled_color", Color(0.62, 0.57, 0.5))
	made.add_theme_color_override("font_outline_color", Color.BLACK)
	made.add_theme_constant_override("outline_size", 5)
	return made


func _heading(page: VBoxContainer, content: String) -> void:
	var label := OnlineHud.text(content, 28, GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(label)


func _build_setup(page: VBoxContainer) -> void:
	_heading(page, "Montar sua lojinha")
	var named := HBoxContainer.new()
	named.alignment = BoxContainer.ALIGNMENT_CENTER
	named.add_theme_constant_override("separation", 10)
	named.add_child(OnlineHud.text("Nome no balão:", 16, PARCHMENT))
	var box := LineEdit.new()
	box.text = _name
	box.max_length = 24
	box.placeholder_text = "Loja de %s" % Net.my_name
	box.custom_minimum_size = Vector2(300, 0)
	box.text_changed.connect(func(value): _name = value)
	_field(box)
	named.add_child(box)
	page.add_child(named)

	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	page.add_child(sides)

	var left := VBoxContainer.new()
	sides.add_child(left)
	left.add_child(OnlineHud.text("Mochila (clique para vender)", 17, GOLD))
	var grid := GridContainer.new()
	grid.columns = 6
	left.add_child(_scroller(grid, Vector2(420, 430)))
	for entry: Dictionary in main.inventory.bag:
		if _draft.any(func(d): return is_same(d.entry, entry)):
			continue
		var slot := _slot(entry.item)
		slot.pressed.connect(func(): _list.call_deferred(entry))
		grid.add_child(slot)

	var right := VBoxContainer.new()
	sides.add_child(right)
	right.add_child(OnlineHud.text("À venda: %d de %d" % [_draft.size(), Net.SHOP_MAX], 17, GOLD))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	right.add_child(_scroller(rows, Vector2(700, 430)))
	if _draft.is_empty():
		rows.add_child(OnlineHud.text("Clique num item da mochila e escolha o preço.", 15, PARCHMENT))
	var boxes: Array = []
	for draft: Dictionary in _draft:
		_draft_row(rows, draft, boxes)

	var note := OnlineHud.text("O boneco senta e vende sozinho, mesmo se você sair do jogo.", 15, FRIEND)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(note)
	var buttons := _buttons(page)
	var open := _button("Abrir loja", func():
		for spin: SpinBox in boxes:
			spin.apply()        # preco digitado sem Enter tambem vale
		_open_shop.call_deferred(), 19, 190)
	open.disabled = _draft.is_empty()
	buttons.add_child(open)
	buttons.add_child(_button("Cancelar", func(): _hide.call_deferred(), 19, 190))


func _list(entry: Dictionary) -> void:
	if _draft.size() >= Net.SHOP_MAX:
		main.hotbar.notify("A lojinha está cheia")
		return
	# Comeca na moeda usada por ultimo; o preco em ouro sugere o do mercador vezes 3.
	var coin: String = "ouro" if _draft.is_empty() else _draft.back().coin
	var price := clampi(Items.price(entry.item) * 3, 1, Net.SHOP_PRICE_MAX) if coin == "ouro" else 1
	_draft.append({"entry": entry, "price": price, "coin": coin})
	_build()


func _draft_row(rows: VBoxContainer, draft: Dictionary, boxes: Array) -> void:
	var row := _card(rows)
	var item: Dictionary = draft.entry.item
	row.add_child(_slot(item))
	row.add_child(_item_label(item, 220))
	var price := SpinBox.new()
	price.min_value = 1
	price.max_value = Net.SHOP_PRICE_MAX
	price.value = draft.price
	price.custom_minimum_size = Vector2(110, 0)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.value_changed.connect(func(value): draft.price = int(value))
	boxes.append(price)
	_field(price.get_line_edit())
	row.add_child(price)
	var coin := OptionButton.new()
	coin.focus_mode = Control.FOCUS_NONE
	coin.custom_minimum_size = Vector2(190, 40)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.add_theme_constant_override("icon_max_width", 26)
	coin.get_popup().add_theme_constant_override("icon_max_width", 26)
	_field(coin)
	var list := coins()
	for i in list.size():
		coin.add_icon_item(coin_icon(list[i]), coin_name(list[i]), i)
	coin.selected = list.find(draft.coin)
	coin.item_selected.connect(func(index): draft.coin = list[index])
	row.add_child(coin)
	row.add_child(_button("X", func():
		_draft.erase(draft)
		_build.call_deferred(), 16, 46))


func _build_selling(page: VBoxContainer) -> void:
	_heading(page, title)
	var state := OnlineHud.text("Fechando..." if _closing else "Vendendo: pode sair do jogo", 15, FRIEND)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(state)
	var rows := VBoxContainer.new()
	var count: int = main.inventory.stall.size()
	page.add_child(_scroller(rows, Vector2(440, clampf(count * 104.0, 104.0, 330.0))))
	for entry: Dictionary in main.inventory.stall:
		var row := _card(rows)
		row.add_child(_slot(entry.item))
		var about := VBoxContainer.new()
		about.alignment = BoxContainer.ALIGNMENT_CENTER
		about.add_child(_item_label(entry.item, 300))
		about.add_child(_price_tag(entry.coin, entry.price, GOLD))
		row.add_child(about)
	if not _log.is_empty():
		page.add_child(OnlineHud.text("Vendas", 17, GOLD))
		var sales := VBoxContainer.new()
		page.add_child(_scroller(sales, Vector2(440, 90)))
		for line: String in _log:
			var label := OnlineHud.text(line, 14, FRIEND)
			label.custom_minimum_size = Vector2(420, 0)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sales.add_child(label)
	var close := _button("Fechar loja (L)", func(): ask_close.call_deferred(), 18, 210)
	close.disabled = _closing
	_buttons(page).add_child(close)


func _build_buy(page: VBoxContainer) -> void:
	_heading(page, _seller_title if _seller_title != "" else "Abrindo a lojinha...")
	var purse_line := _buttons(page)
	var purse := _card(purse_line)
	purse.add_theme_constant_override("separation", 20)
	purse.add_child(OnlineHud.text("Você tem:", 16, PARCHMENT))
	for coin: String in coins():
		purse.add_child(_price_tag(coin, main.inventory.coin_count(coin), PARCHMENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	var lines := ceili(_goods.size() / 2.0)
	page.add_child(_scroller(grid, Vector2(952, clampf(lines * 116.0, 116.0, 468.0))))
	for entry: Dictionary in _goods:
		var row := _card(grid, 464)
		row.add_child(_slot(entry.item))
		var about := VBoxContainer.new()
		about.alignment = BoxContainer.ALIGNMENT_CENTER
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		about.add_child(_item_label(entry.item, 200))
		var enough: bool = main.inventory.coin_count(entry.coin) >= entry.price
		about.add_child(_price_tag(entry.coin, entry.price, GOLD if enough else BAD))
		row.add_child(about)
		var buy := _button("Comprar", func(): _buy.call_deferred(entry), 17, 130)
		buy.disabled = not enough or paying()
		if not enough:
			buy.tooltip_text = "Falta %s" % price_text(entry.coin, entry.price - main.inventory.coin_count(entry.coin))
		row.add_child(buy)
	_buttons(page).add_child(_button("Fechar", func(): _hide.call_deferred(), 18, 190))


func _scroller(content: Control, size_px: Vector2) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = size_px
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return scroll


func _buttons(page: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	page.add_child(row)
	return row


## O quadradinho do item, com a dica ao passar o mouse.
func _slot(item: Dictionary) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(64, 64)
	slot.focus_mode = Control.FOCUS_NONE
	slot.icon = Items.icon(item)
	slot.expand_icon = true
	slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if item.get("stack", 1) > 1:
		slot.text = str(item.stack)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.12, 0.09, 0.07)
	box.border_color = item.color
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed"]:
		slot.add_theme_stylebox_override(state, box)
	slot.mouse_entered.connect(func(): _pointed = item)
	slot.mouse_exited.connect(func():
		if is_same(_pointed, item):
			_pointed = {})
	return slot


func _item_label(item: Dictionary, width: float) -> Label:
	var label := OnlineHud.text(_named(item), 15, item.color)
	label.custom_minimum_size = Vector2(width, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _price_tag(coin: String, amount: int, color: Color) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.tooltip_text = coin_name(coin)
	var icon := TextureRect.new()
	icon.texture = coin_icon(coin)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(icon)
	var label := OnlineHud.text(Inventory.thousands(amount), 17, color)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(label)
	return box


func _process(_delta: float) -> void:
	if not visible:
		return
	_tip.queue_redraw()
	# Levantou (andou, usou uma habilidade, apanhou): a loja fecha.
	if _mode == Mode.SELLING and not _closing and (not main.player.sitting or main.player.state != Player.State.FREE):
		ask_close()


func _input(event: InputEvent) -> void:
	if blocking() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		_hide()
		get_viewport().set_input_as_handled()
