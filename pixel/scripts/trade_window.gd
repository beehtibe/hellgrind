class_name TradeWindow
extends Control
## Negociacao entre dois jogadores. O que voce oferece SAI da mochila na hora e fica seguro aqui:
## volta se a troca for cancelada. A troca so acontece quando os dois confirmam a mesma oferta.

const MAX_ITEMS := 20
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const FRIEND := Color(0.55, 1.0, 0.6)

var main: Node2D

var _offered: Array = []          # meus itens na mesa
var _my_gold := 0                 # meu ouro na mesa
var _their: Array = []
var _their_gold := 0
var _rev := 0
var _my_ok := false
var _their_ok := false
var _partner := ""
var _locked_rev := -1             # confirmei esta versao: nao mexo nela enquanto o servidor nao responder
var _leaving := false             # pedi para cancelar e espero o servidor

var _title: Label
var _mine := GridContainer.new()
var _theirs := GridContainer.new()
var _bag := GridContainer.new()
var _gold_box := SpinBox.new()
var _their_gold_label: Label
var _status: Label
var _confirm: Button
var _tip := Control.new()
var _pointed := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP       # o mundo nao recebe cliques com a mesa aberta
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := OnlineHud.frame()
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	panel.add_child(page)
	_title = OnlineHud.text("", 22, GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_title)

	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 24)
	page.add_child(sides)
	var left := _side(sides, "Sua oferta", _mine)
	var right := _side(sides, "Oferta dele(a)", _theirs)
	var money := HBoxContainer.new()
	money.add_child(OnlineHud.text("Ouro:", 16, PARCHMENT))
	_gold_box.step = 1
	_gold_box.custom_minimum_size = Vector2(150, 0)
	_gold_box.value_changed.connect(_change_gold)
	money.add_child(_gold_box)
	left.add_child(money)
	_their_gold_label = OnlineHud.text("", 16, PARCHMENT)
	right.add_child(_their_gold_label)

	page.add_child(OnlineHud.text("Sua mochila (clique para oferecer)", 16, GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 220)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bag.columns = 11
	scroll.add_child(_bag)
	page.add_child(scroll)

	_status = OnlineHud.text("", 15, FRIEND)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	page.add_child(buttons)
	_confirm = OnlineHud.button("Confirmar troca", func():
		_gold_box.apply()        # ouro digitado sem Enter entra na oferta antes (e pede confirmar de novo)
		_locked_rev = _rev
		Net.trade_confirm(_rev)
		_refresh(), 18)
	buttons.add_child(_confirm)
	buttons.add_child(OnlineHud.button("Cancelar", ask_cancel, 18))

	_tip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.draw.connect(func():
		if not _pointed.is_empty():
			main.inventory.draw_preview(_tip, _pointed, _tip.get_viewport().get_mouse_position()))
	add_child(_tip)

	Net.trade_opened.connect(_open)
	Net.trade_state.connect(_on_state)
	Net.trade_done.connect(_on_done)
	Net.trade_cancelled.connect(func(reason):
		if visible:
			_give_back()
			main.hotbar.notify(reason))


func _side(row: HBoxContainer, title: String, grid: GridContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(350, 0)
	box.add_child(OnlineHud.text(title, 16, GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(350, 190)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid.columns = 5
	scroll.add_child(grid)
	box.add_child(scroll)
	row.add_child(box)
	return box


func _open(partner: String) -> void:
	_partner = partner
	main._close_windows()
	main.sheet.visible = false
	main.skill_menu.visible = false
	if main.inventory.visible:
		main.inventory.toggle()
	main.player.stop()
	main._holding = false
	main._repeat_id = ""
	_offered = []
	_their = []
	_my_gold = 0
	_their_gold = 0
	_rev = 0
	_my_ok = false
	_their_ok = false
	_locked_rev = -1
	_leaving = false
	_title.text = "Negociação com %s" % partner
	_gold_box.set_value_no_signal(0)
	visible = true
	_refresh()


## Cancelar pelo botao: so devolve quando o servidor confirma. Se a troca fechou no meio do caminho,
## devolver na hora duplicaria os itens.
func ask_cancel() -> void:
	if visible and not _leaving:
		_leaving = true
		Net.trade_cancel()
		_refresh()
		_status.text = "Cancelando..."


## Cancela ja (viagem, morte, saida do jogo): devolve o que estava na mesa e avisa o outro.
func cancel() -> void:
	if not visible:
		return
	Net.trade_cancel()
	_give_back()


func _give_back() -> void:
	visible = false
	for item: Dictionary in _offered:
		_keep(item)
	_offered = []
	main.inventory.gold += _my_gold
	_my_gold = 0


func _keep(item: Dictionary) -> void:
	main.keep_item(item)


func _offer(entry: Dictionary) -> void:
	if _locked() or _offered.size() >= MAX_ITEMS or not entry in main.inventory.bag:
		return
	main.inventory.bag.erase(entry)
	_offered.append(entry.item)
	_send()


## Depois de confirmar a oferta fica presa: mexer nela com a troca ja fechada no servidor sumia com
## itens ou os duplicava.
func _locked() -> bool:
	return _leaving or _locked_rev == _rev


func _withdraw(item: Dictionary) -> void:
	if _locked():
		return
	if not main.inventory.add(item):
		main.hotbar.notify("Mochila cheia")
		return
	_offered.erase(item)
	_send()


func _change_gold(value: float) -> void:
	if _locked():
		_gold_box.set_value_no_signal(_my_gold)
		return
	var wanted := clampi(int(value), 0, main.inventory.gold + _my_gold)
	main.inventory.gold += _my_gold - wanted
	_my_gold = wanted
	_send()


func _send() -> void:
	_my_ok = false
	Net.trade_offer(_offered, _my_gold)
	_refresh()


func _on_state(rev: int, items: Array, gold: int, mine: bool, theirs: bool) -> void:
	_rev = rev
	_their = items
	_their_gold = gold
	_my_ok = mine
	_their_ok = theirs
	_refresh()


func _on_done(items: Array, gold: int) -> void:
	visible = false
	_offered = []
	_my_gold = 0
	for item: Dictionary in items:
		_keep(item)
	main.inventory.gold += gold
	main.hotbar.notify("Troca feita com %s" % _partner)
	main._save_game()


func _refresh() -> void:
	_pointed = {}
	_fill(_mine, _offered, func(item): _withdraw(item))
	_fill(_theirs, _their, Callable())
	var entries: Array = main.inventory.bag
	_fill(_bag, entries.map(func(e): return e.item), func(item):
		for entry in main.inventory.bag:
			if is_same(entry.item, item):
				_offer(entry)
				return)
	_gold_box.max_value = main.inventory.gold + _my_gold
	_their_gold_label.text = "Ouro: %d" % _their_gold
	var room: bool = main.inventory.can_receive(_their)
	_gold_box.editable = not _locked()
	_confirm.disabled = _my_ok or _locked() or not room
	if not room:
		_status.text = "Sua mochila não tem espaço para receber tudo"
	elif _my_ok:
		_status.text = "Esperando %s confirmar..." % _partner
	elif _their_ok:
		_status.text = "%s já confirmou" % _partner
	else:
		_status.text = "Se alguém mudar a oferta, os dois precisam confirmar de novo"


func _fill(grid: GridContainer, items: Array, pick: Callable) -> void:
	for node in grid.get_children():
		grid.remove_child(node)
		node.queue_free()
	for item: Dictionary in items:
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
		for state in ["normal", "hover", "pressed"]:
			slot.add_theme_stylebox_override(state, box)
		slot.mouse_entered.connect(func(): _pointed = item)
		slot.mouse_exited.connect(func():
			if is_same(_pointed, item):
				_pointed = {})
		if pick.is_valid():
			# adiado: o botao nao pode ser apagado enquanto ainda trata o proprio clique
			slot.pressed.connect(func(): pick.call_deferred(item))
		grid.add_child(slot)


func _process(_delta: float) -> void:
	if visible:
		_tip.queue_redraw()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		ask_cancel()
		get_viewport().set_input_as_handled()
