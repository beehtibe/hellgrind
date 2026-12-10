class_name Inventory
extends Control
## Inventario em grade, estilo Diablo: arrastar e soltar, ou clicar para pegar e clicar para colocar.

signal equipment_changed(slot: String)

var _totals := {}
var _totals_frame := -1
signal drop_requested(item: Dictionary)    # o jogador largou de proposito
signal homeless(item: Dictionary)          # nao coube na mochila (o main manda para o bau)
signal stash_changed(is_open: bool)
signal recycled                      # o martelinho quebrou uma peca: hora de salvar
signal scroll_used            # botao direito num pergaminho da mochila

const SPLIT_SIZE := Vector2(220, 128)
const SPLIT_LESS := Rect2(36, 40, 36, 32)
const SPLIT_MORE := Rect2(148, 40, 36, 32)
const SPLIT_OK := Rect2(14, 84, 92, 32)
const SPLIT_CANCEL := Rect2(114, 84, 92, 32)
const PANEL := Vector2(600, 900)
const CELL := 48.0
const COLS := 10
const BAG_ROWS := 6
const STASH_ROWS := 12
const BAG_GRID := Vector2(60, 524)
const STASH_GRID := Vector2(60, 164)
const TABS := 7                  # abas do bau; as tres ultimas guardam em pilhas, cada coisa no seu lugar
const GEM_TAB := TABS - 3        # gemas e runas
const RELIC_TAB := TABS - 2      # reliquias de atributo
const USE_TAB := TABS - 1        # consumiveis
const TAB_FIRST := Vector2(57, 118)
const TAB_SIZE := Vector2(34, 34)
const TAB_STEP := 37.0
const STORE_ALL := Rect2(90, 704, 420, 34)
## Janela do mercador: abas Comprar, Vender e Recomprar; comprar e recomprar usam uma grade grande, como o bau.
const SHOP_TABS := [Rect2(60, 174, 150, 30), Rect2(225, 174, 150, 30), Rect2(390, 174, 150, 30)]
const SHOP_NAMES := ["Comprar", "Vender", "Recomprar"]
## Venda em lote: [nome, raridades, desenho no encaixe, cor, pede segundo clique]
const SELL_BUTTONS := [
	["Vender comuns", ["comum"], "arma_ferro", Color(0.94, 0.95, 1.0), false],
	["Vender mágicos", ["magico"], "elmo_dourada", Color(0.5, 0.68, 1.0), false],
	["Vender raros", ["raro"], "peitoral_dourada", Color(1.0, 0.86, 0.25), true],
	["Vender únicos", ["unico"], "unico_coroa", Color(1.0, 0.5, 0.2), true],
	["Comuns e mágicos", ["comum", "magico"], "ouro", Color(0.98, 0.84, 0.5), false],
]
const BACK_GRID := Vector2(69, 280)
const BACK_SLOT := 66.0
const BACK_COLS := 7
const BACK_MAX := 49             # 7 colunas x 7 linhas

## Posicao de cada espaco de equipamento dentro do painel.
const SLOTS := {
	"elmo": Rect2(252, 134, 96, 96),
	"peitoral": Rect2(252, 244, 96, 144),
	"calcas": Rect2(252, 400, 96, 96),
	"arma": Rect2(84, 184, 96, 192),
	"arma2": Rect2(420, 184, 96, 192),
	"anel1": Rect2(188, 268, 56, 56),
	"anel2": Rect2(356, 268, 56, 56),
	"amuleto": Rect2(356, 150, 56, 56),
	"luvas": Rect2(84, 396, 96, 96),
	"botas": Rect2(420, 396, 96, 96),
}
const SLOT_NAMES := {"elmo": "Elmo", "peitoral": "Peitoral", "calcas": "Calças", "arma": "Arma", "arma2": "2ª arma", "luvas": "Luvas", "botas": "Botas", "anel1": "Anel", "anel2": "Anel", "anel": "Anel", "amuleto": "Amuleto", "engaste": "Engaste", "consumivel": "Consumível"}

var bag: Array = []        # {"item": Dictionary, "cell": Vector2i}
var equipped := {}         # slot -> item
var held := {}             # item preso no mouse
var _using := {}                     # entrada da mochila: orbe ativado com o botao direito
var hammer := false                  # o martelinho da forja esta na mao: clique recicla a peca
var _hammer_press := Vector2.ZERO    # onde foi pego, para saber se foi arrastado
var _split := {}                     # janelinha de dividir pilha: entry, entries, box, count
var tabs: Array = [[], [], [], []]   # conteudo das abas comuns do bau
var pouch := {}            # abas de pedras e de consumiveis: chave (nome do icone) -> quantas
var tab := 0               # aba aberta
var stash_open := false
var shop_open := false
var gold := 0
var stall: Array = []       # o que esta na lojinha online: {"id", "item", "price", "coin"}
var stall_key := ""         # qual lojinha e esta no servidor
var stall_server := ""      # em qual servidor ela ficou
var dust := 0               # po de forja
var _shop_opened_bag := false    # a mochila estava fechada quando a loja abriu
var _stash_opened_bag := false   # idem para o bau
var forge_pick := Callable()     # com a forja aberta: um clique num equipamento o leva para a bigorna
var anvil: Dictionary = {}       # a peca na bigorna da forja: sai do inventario enquanto esta la
var anvil_from: Dictionary = {}  # de onde ela saiu, para voltar quando a forja fechar
var _held_from: Dictionary = {}  # de onde saiu o que esta no mouse, para poder voltar
var scrolls: int:               # pergaminhos de portal: agora sao itens da mochila
	get:
		return _scroll_total()
	set(value):
		_scroll_set(value)
var _sell_ask := -1         # venda em lote esperando o segundo clique (-1 = nenhuma)
var shop_tab := 0           # aba do mercador: 0 comprar, 1 vender, 2 recomprar, 3 reciclar
var stock: Array = []       # itens basicos a venda
var bought: Array = []      # o que ja saiu da vitrine; o mercador repoe quando um chefe cai
var stock_for := ""         # material da vitrine ja sorteada ("" = sortear na proxima visita)
var wares := "ferro"        # material do estoque; melhora com a jornada
var sold: Array = []        # o que foi vendido agora ha pouco, para recomprar
var hero                     # o Hero (para conferir o nivel pedido pela base)
var others: Array = []      # outras janelas na tela (ficha, habilidades, barra)

var _background: Texture2D = load("res://assets/ui/inventario.png")
var _chest_background: Texture2D = load("res://assets/ui/bau.png")
var _shop_background: Texture2D = load("res://assets/ui/mercador.png")
var _coin: Texture2D = load("res://assets/ui/icones/ouro.png")
var _scroll: Texture2D = load("res://assets/ui/icones/pergaminho.png")
var _sell_plate: Texture2D = load("res://assets/ui/placa_venda.png")
var _socket_icon: Texture2D = load("res://assets/ui/icones/engaste.png")
var _seal: Texture2D = load("res://assets/ui/icones/selo_corrompido.png")
var _hammer_icon: Texture2D = load("res://assets/ui/icones/forja_martelo.png")
var _plate_icons := {}            # guardados: imagem solta no desenho vira quadrado branco


func _kept_icon(name: String) -> Texture2D:
	if not _plate_icons.has(name):
		_plate_icons[name] = load("res://assets/ui/icones/%s.png" % name)
	return _plate_icons[name]
var _press := Vector2.ZERO
var _picked_now := false
var _message := ""
var _message_time := 0.0


var _top := Control.new()


var _equip_sound := AudioStreamPlayer.new()
var _socket_sound := AudioStreamPlayer.new()      # pedra presa ou engaste aberto


var _trade_sounds := {}      # "compra" / "venda" / "reciclar" -> tocador


func _ready() -> void:
	for sound_name in ["compra", "venda", "reciclar"]:
		var sound := AudioStreamPlayer.new()
		sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/%s.wav" % sound_name)
		add_child(sound)
		_trade_sounds[sound_name] = sound
	# Lido direto do wav, como os sons de queda (loot.gd).
	_equip_sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/equipar.wav")
	add_child(_equip_sound)
	_socket_sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/engaste.wav")
	add_child(_socket_sound)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.z_index = 5
	_top.draw.connect(_draw_top)
	add_child(_top)


func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(Vector2(view.x - PANEL.x, (view.y - PANEL.y) * 0.5), PANEL)


func stash_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(Vector2(0, (view.y - PANEL.y) * 0.5), PANEL)


## Alguma janela cobre esta area?
func covers(rect: Rect2) -> bool:
	if visible and (rect.intersects(panel_rect()) or (left_open() and rect.intersects(stash_rect()))):
		return true
	return others.any(func(o): return o.visible and rect.intersects(o.panel_rect()))


func is_over(point: Vector2) -> bool:
	return visible and (panel_rect().has_point(point) or (left_open() and stash_rect().has_point(point)))


## Bau ou mercador ocupando a esquerda.
func left_open() -> bool:
	return stash_open or shop_open


func open_shop() -> void:
	close_stash()
	if not shop_open:
		_shop_opened_bag = not visible
	visible = true
	shop_open = true
	shop_tab = 0
	_sell_ask = -1
	# A vitrine e sorteada uma vez e fica igual ate um mapa ser concluido (ou o material melhorar).
	if stock_for != wares:
		stock = Items.shop_stock(wares).filter(func(item): return _shop_key(item) not in bought)
		stock_for = wares


## Mapa concluido: na proxima visita o mercador tem tudo de novo, com outros sorteios.
func restock() -> void:
	bought.clear()
	stock_for = ""


func _shop_key(item: Dictionary) -> String:
	return "%s:%s" % [item.kind, item.base]


## Sair da loja devolve a mochila como estava: se foi a loja que abriu, ela fecha junto.
func close_shop() -> void:
	if not shop_open:
		return
	shop_open = false
	if _shop_opened_bag and visible:
		toggle()


func open_stash() -> void:
	close_shop()
	if not stash_open:
		_stash_opened_bag = not visible
	visible = true
	if not stash_open:
		stash_open = true
		stash_changed.emit(true)


func close_stash() -> void:
	if stash_open:
		stash_open = false
		stash_changed.emit(false)
		if _stash_opened_bag and visible:
			toggle()


func toggle() -> void:
	visible = not visible
	_using = {}
	_split = {}
	hammer = false
	if not visible:
		close_stash()
		close_shop()
	if not visible and not held.is_empty():
		if not add(held):
			homeless.emit(held)
		held = {}


func notify(text: String) -> void:
	_message = text
	_message_time = 3.5


## Aviso em caixa com fundo e moldura, centrado em `center` sem sair da tela. Os avisos ficam no alto
## das janelas ou junto do mouse: no rodape a barra de vida e habilidades os escondia.
static func banner(on: CanvasItem, text: String, center: Vector2, color: Color, size_px := 17) -> void:
	var font := ThemeDB.fallback_font
	var screen := on.get_viewport_rect().size
	var box := Rect2(Vector2.ZERO, Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 28.0, size_px + 18.0))
	box.position = (center - box.size * 0.5).clamp(Vector2(6, 6), screen - box.size - Vector2(6, 6)).round()
	on.draw_rect(box, Color(0.04, 0.025, 0.02, 0.97))
	on.draw_rect(box, Color(1.0, 0.75, 0.32), false, 2.0)
	var at := box.position + Vector2(14.0, size_px + 6.0)
	on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


## Guarda o item no primeiro espaco livre da mochila. false = inventario cheio.
func add(item: Dictionary) -> bool:
	if item.kind in ["orbe", "gema", "runa", "reliquia", "fragmento", "nucleo", "essencia"]:
		var count: int = item.get("stack", 1)
		for entry in bag:
			if entry.item.kind == item.kind and entry.item.icon == item.icon and entry.item.get("stack", 1) + count <= _stack_limit(item):
				entry.item.stack = entry.item.get("stack", 1) + count
				return true
	return _add_to(bag, BAG_ROWS, item)


## Devolve um item que estava fora (lojinha): mochila e, se cheia, o bau. false = nao coube em nada.
func take_back(item: Dictionary) -> bool:
	return add(item) or tabs.any(func(list): return _add_to(list, STASH_ROWS, item))


## Quanto se tem de uma moeda ("ouro" ou um orbe, somando a mochila e a aba de consumiveis).
func coin_count(coin: String) -> int:
	if coin == "ouro":
		return gold
	var total: int = pouch.get(coin, 0)
	for entry in bag:
		if entry.item.get("icon", "") == coin:
			total += int(entry.item.get("stack", 1))
	return total


func take_coin(coin: String, amount: int) -> bool:
	if coin_count(coin) < amount:
		return false
	if coin == "ouro":
		gold -= amount
		return true
	for entry in bag.duplicate():
		if amount > 0 and entry.item.get("icon", "") == coin:
			var have := int(entry.item.get("stack", 1))
			var used := mini(have, amount)
			amount -= used
			if used == have:
				bag.erase(entry)
			else:
				entry.item.stack = have - used
	if amount > 0:
		pouch[coin] -= amount
		if pouch[coin] <= 0:
			pouch.erase(coin)
	return true


## Orbe que nao cabe na mochila vai para a aba de consumiveis do bau.
func give_coin(coin: String, amount: int) -> void:
	if coin == "ouro":
		gold += amount
		return
	while amount > 0:
		var orb := Items.from_key(coin)
		orb.stack = mini(amount, Items.ORB_STACK)
		amount -= int(orb.stack)
		if not add(orb):
			store_stone(orb)


func has_room(item: Dictionary) -> bool:
	return can_receive([item])


## Cabe tudo isto na mochila? Experimenta numa copia, sem mudar nada.
func can_receive(items: Array) -> bool:
	var kept := bag
	bag = kept.map(func(e): return {"item": e.item.duplicate(), "cell": e.cell})
	var fits := items.all(func(item): return add(item.duplicate()))
	bag = kept
	return fits


## Quantos cabem num espaco, para o que empilha.
func _stack_limit(item: Dictionary) -> int:
	return {"orbe": Items.ORB_STACK, "pergaminho": Items.SCROLL_STACK, "gema": Items.STONE_STACK, "runa": Items.STONE_STACK, "reliquia": Items.STONE_STACK, "fragmento": Items.SHARD_STACK, "nucleo": Items.CORE_STACK, "essencia": Items.ESSENCE_STACK}.get(item.kind, 1)


func _add_to(list: Array, rows: int, item: Dictionary) -> bool:
	for x in COLS:
		for y in rows:
			var cell := Vector2i(x, y)
			if _fits(cell, item.size, rows) and _overlapping(list, cell, item.size).is_empty():
				list.append({"item": item, "cell": cell})
				return true
	return false


## Partida salva com o cajado em outro formato: o que agora sai da grade ou cobre outro item muda
## de lugar (na mesma grade ou, se estiver cheia, em outra).
func reseat_staffs() -> void:
	var grids: Array = [[bag, BAG_ROWS]]
	for tab: Array in tabs:
		grids.append([tab, STASH_ROWS])
	for grid in grids:
		for entry in grid[0].duplicate():
			if entry.item.kind != "cajado":
				continue
			grid[0].erase(entry)
			if _fits(entry.cell, entry.item.size, grid[1]) and _overlapping(grid[0], entry.cell, entry.item.size).is_empty():
				grid[0].append(entry)
			elif not ([grid] + grids).any(func(g): return _add_to(g[0], g[1], entry.item)):
				grid[0].append(entry)      # tudo cheio: fica onde estava


func take_equipped(slot: String) -> Dictionary:
	var item: Dictionary = equipped.get(slot, {})
	if not item.is_empty():
		equipped.erase(slot)
		equipment_changed.emit(slot)
	return item


# ------------------------------------------------------------------- consultas

## Soma dos atributos de tudo o que esta equipado.
## A soma e pedida dezenas de vezes por quadro: calcula uma vez e guarda ate o proximo quadro
## ou ate trocar uma peca. Quem recebe so le, nunca altera.
func totals() -> Dictionary:
	var frame := Engine.get_process_frames()
	if frame != _totals_frame or _totals.is_empty():
		_totals_frame = frame
		_totals = Items.totals(equipped)
	return _totals


func forget_totals() -> void:
	_totals = {}


func _init() -> void:
	# Ligado primeiro: quem ouvir a troca de peca depois ja ve a conta nova.
	equipment_changed.connect(func(_slot): forget_totals())


## Grades visiveis: mochila e, se aberto, o bau.
func _grids() -> Array:
	var list := [{"entries": bag, "rows": BAG_ROWS, "origin": panel_rect().position + BAG_GRID}]
	if stash_open and tab < GEM_TAB:
		list.append({"entries": tabs[tab], "rows": STASH_ROWS, "origin": stash_rect().position + STASH_GRID})
	return list


# ------------------------------------------------------------------ mercador

## Vende um item que ja saiu da mochila (ou da mao).
func sell(item: Dictionary) -> void:
	var value := Items.price(item)
	gold += value
	_trade_sounds.venda.play()
	sold.push_front(item)
	if sold.size() > BACK_MAX:
		sold.pop_back()
	notify("%s vendido: +%d de ouro" % [item.name, value])


## Em que botao de venda a peca entra. A de conjunto nao tem botao proprio: com ate 2 afixos sai
## junto das magicas; com 3 ou mais, junto das raras.
static func _sale_rank(item: Dictionary) -> String:
	if item.quality != "conjunto":
		return item.quality
	return "magico" if item.mods.size() <= 2 else "raro"


## O que a venda em lote leva: so equipamento daquelas raridades. Pecas com engaste, runicas,
## corrompidas, obras-primas e temperadas ficam.
func _sellable(qualities: Array) -> Array:
	return bag.filter(func(e): return Forge.is_gear(e.item) and _sale_rank(e.item) in qualities and e.item.get("sockets", 0) == 0 			and not e.item.has("runeword") and not e.item.get("corrupted", false) and not e.item.has("exalted") and not e.item.has("implicit") and not e.item.has("sealed") and not Forge.is_forged(e.item) and e.item.get("temper", 0) == 0)


func sell_all(qualities: Array) -> int:
	var chosen := _sellable(qualities)
	var total := 0
	for entry in chosen:
		total += Items.price(entry.item)
		bag.erase(entry)
		sell(entry.item)
	notify("%d item(ns) vendido(s): +%d de ouro" % [chosen.size(), total] if chosen.size() > 0 else "Nada para vender")
	return total


func _sell_rect(index: int) -> Rect2:
	return Rect2(stash_rect().position + Vector2(60, 250 + index * 94), Vector2(480, 88))


## Botao de venda em lote. Raros, unicos e qualquer lote com peca de conjunto so saem no segundo clique.
func _sell_press(index: int) -> void:
	var button: Array = SELL_BUTTONS[index]
	var chosen := _sellable(button[1])
	var risky: bool = button[4] or chosen.any(func(e): return e.item.quality == "conjunto")
	if risky and not chosen.is_empty() and _sell_ask != index:
		_sell_ask = index
		return
	_sell_ask = -1
	sell_all(button[1])


func _draw_sell(font: Font) -> void:
	var origin := stash_rect().position
	var mouse := get_viewport().get_mouse_position()
	_text(font, origin + Vector2(300, 232), "Botão direito num item da mochila (ou arraste até aqui)", 15, Color(0.9, 0.82, 0.65))
	for i in SELL_BUTTONS.size():
		var button: Array = SELL_BUTTONS[i]
		var rect := _sell_rect(i)
		var chosen := _sellable(button[1])
		var total := 0
		for entry in chosen:
			total += Items.price(entry.item)
		var live := not chosen.is_empty()
		var over := live and rect.has_point(mouse)
		var tint: Color = button[3]
		draw_texture_rect(_sell_plate, rect, false, Color(1.35, 1.25, 1.1) if over else (Color.WHITE if live else Color(0.55, 0.52, 0.52)))
		var slot := Rect2(rect.position + Vector2(36, 20), Vector2(52, 48))
		draw_rect(slot, Color(tint, 0.22 if live else 0.08))
		_draw_icon(_kept_icon(button[2]), slot.grow(-2), self, Color.WHITE if live else Color(0.45, 0.42, 0.42))
		_text_left(font, rect.position + Vector2(112, 41), button[0], 20, tint if live else Color(tint, 0.45))
		if _sell_ask == i and live:
			_text_left(font, rect.position + Vector2(112, 66), "Clique de novo para confirmar", 15, Color(1.0, 0.45, 0.35))
		else:
			var amount := "nenhuma na mochila" if not live else ("1 peça" if chosen.size() == 1 else "%d peças" % chosen.size())
			var sets := chosen.filter(func(e): return e.item.quality == "conjunto").size()
			if sets > 0:
				amount += "  ·  %d de conjunto" % sets
			_text_left(font, rect.position + Vector2(112, 66), amount, 15, Color(0.85, 0.78, 0.64) if live else Color(0.55, 0.5, 0.43))
		if live:
			var value := thousands(total)
			var wide := _width(font, value, 20)
			_text_left(font, rect.position + Vector2(440 - wide, 52), value, 20, Color(1.0, 0.85, 0.35))
			_draw_icon(load("res://assets/ui/icones/ouro.png"), Rect2(rect.position + Vector2(408 - wide, 32), Vector2(26, 26)))
	_text(font, origin + Vector2(300, 744), "Ficam guardadas: peças com engaste, rúnicas, corrompidas,", 14, Color(0.7, 0.63, 0.5))
	_text(font, origin + Vector2(300, 764), "obras-primas e temperadas", 14, Color(0.7, 0.63, 0.5))
	_text(font, origin + Vector2(300, 796), "O que vender pode ser comprado de volta em Recomprar", 14, Color(0.9, 0.82, 0.65))


func _text_left(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func buy_back(index: int) -> void:
	if index < 0 or index >= sold.size():
		return
	var item: Dictionary = sold[index]
	var value := Items.price(item)
	if gold < value:
		notify("Ouro insuficiente para recomprar")
	elif not add(item):
		notify("Inventário cheio")
	else:
		gold -= value
		sold.remove_at(index)
		_trade_sounds.compra.play()
		notify("%s recomprado" % item.name)


func _back_rect(index: int) -> Rect2:
	return Rect2(stash_rect().position + BACK_GRID + Vector2(index % BACK_COLS, index / BACK_COLS) * BACK_SLOT, Vector2.ONE * (BACK_SLOT - 4.0))


func buy(index: int) -> void:
	if index < 0 or index >= stock.size():
		return
	var item: Dictionary = stock[index]
	var cost := Items.shop_price(item)
	if gold < cost:
		notify("Ouro insuficiente: faltam %d" % (cost - gold))
		return
	if item.kind == "pergaminho":
		var count: int = item.get("stack", 1)
		if not can_hold_scrolls(count):
			notify("Inventário cheio")
			return
		gold -= cost
		scrolls += count
		_trade_sounds.compra.play()
		notify("+%d pergaminho(s) de portal" % count)
		return
	var copy: Dictionary = item.duplicate(true)
	if not add(copy):
		notify("Inventário cheio")
	else:
		gold -= cost
		bought.append(_shop_key(item))
		stock.remove_at(index)
		_trade_sounds.compra.play()
		notify("%s comprado" % item.name)


# ------------------------------------------------------------------ reciclagem

## Por que isto nao pode ser desmanchado ("" = pode). So equipamento.
func recycle_refusal(item: Dictionary) -> String:
	return "" if Forge.is_gear(item) else "Só equipamento pode ser desmanchado"


## Os que pedem confirmacao (Shift), porque nao ha como desfazer.
func precious(item: Dictionary) -> bool:
	return item.quality in ["unico", "conjunto"] or item.has("runeword") or item.get("corrupted", false) or item.has("exalted") or item.has("implicit") or item.has("sealed") 			or Forge.is_forged(item) or item.get("temper", 0) > 0 or not item.get("fill", []).is_empty()


## Desmancha um item que ja saiu da mochila: po de forja e 1 fragmento por engaste.
## As gemas, reliquias e runas presas se desfazem junto com a peca.
func recycle(item: Dictionary) -> void:
	var made_dust := Forge.dust_from(item)
	var count: int = item.get("sockets", 0)
	dust += made_dust
	_trade_sounds.reciclar.play()
	_give(Items.make_shard(1), count)
	var text := "%s: +%d pó" % [item.name, made_dust]
	if count > 0:
		text += ", +%d fragmento%s" % [count, "s" if count > 1 else ""]
		if _forge_orbs() > 0:
			text += " · Orbe de Engaste criado!"
	notify(text)


func take_hammer(point: Vector2) -> void:
	hammer = true
	_hammer_press = point
	_using = {}


## Martelada na peca da mochila sob o ponteiro.
func _hammer_hit(point: Vector2, sure: bool) -> void:
	var grid := _grid_at(point)
	if grid.is_empty() or not is_same(grid.entries, bag):
		return
	var entry := _entry_at(grid, point)
	if entry.is_empty():
		return
	var why := recycle_refusal(entry.item)
	if why != "":
		notify(why)
	elif precious(entry.item) and not sure:
		notify("Item valioso: Shift + clique para desmanchar")
	else:
		bag.erase(entry)
		recycle(entry.item)
		recycled.emit()


## Poe `count` copias de um item empilhavel na mochila; o que nao couber vai para o bau.
func _give(unit: Dictionary, count: int) -> void:
	for i in count:
		var one: Dictionary = unit.duplicate(true)
		if not add(one):
			homeless.emit(one)


## Quantos Fragmentos de Engaste ha na mochila e nas abas do bau.
func count_shards() -> int:
	var total := int(pouch.get("fragmento_engaste", 0))
	for list: Array in [bag] + tabs:
		for entry in list:
			if entry.item.kind == "fragmento":
				total += int(entry.item.get("stack", 1))
	return total


## Junta os fragmentos em Orbes de Engaste. Devolve quantos sairam.
func _forge_orbs() -> int:
	var made := 0
	while count_shards() >= Items.SHARD_COST:
		spend_shards(Items.SHARD_COST)
		_give(Items.make_socket_orb(1), 1)
		made += 1
	return made


## Gasta fragmentos: primeiro os da mochila, depois os do bau.
func spend_shards(count: int) -> void:
	count -= _spend_pouch_after("fragmento_engaste", count, count_shards())
	for list: Array in [bag] + tabs:
		for entry in list.duplicate():
			if count > 0 and entry.item.kind == "fragmento":
				var have := int(entry.item.get("stack", 1))
				var take := mini(have, count)
				count -= take
				if take == have:
					list.erase(entry)
				else:
					entry.item.stack = have - take


func _scroll_total() -> int:
	var total := 0
	for entry in bag:
		if entry.item.kind == "pergaminho":
			total += entry.item.get("stack", 1)
	return total


## Cabem `count` pergaminhos na mochila (completando pilhas e usando espacos livres)?
func can_hold_scrolls(count: int) -> bool:
	var copy := bag.duplicate()
	return _put_scrolls(copy, count) == 0


## Poe pergaminhos numa lista de mochila; devolve quantos nao couberam.
func _put_scrolls(list: Array, count: int) -> int:
	for entry in list:
		if count > 0 and entry.item.kind == "pergaminho" and entry.item.get("stack", 1) < Items.SCROLL_STACK:
			var room: int = Items.SCROLL_STACK - entry.item.get("stack", 1)
			var give := mini(room, count)
			entry.item = entry.item.duplicate(true)
			entry.item.stack = entry.item.get("stack", 1) + give
			count -= give
	while count > 0:
		var give := mini(count, Items.SCROLL_STACK)
		if not _add_to(list, BAG_ROWS, Items.make_scroll(give)):
			break
		count -= give
	return count


func _scroll_set(value: int) -> void:
	var now := _scroll_total()
	if value > now:
		var left := _put_scrolls(bag, value - now)
		if left > 0:
			notify("Mochila cheia: %d pergaminho(s) perdido(s)" % left)
	elif value < now:
		var remove := now - value
		for entry in bag.duplicate():
			if remove > 0 and entry.item.kind == "pergaminho":
				var have: int = entry.item.get("stack", 1)
				var take := mini(have, remove)
				remove -= take
				if take == have:
					bag.erase(entry)
				else:
					entry.item = entry.item.duplicate(true)
					entry.item.stack = have - take


func shop_slot(index: int) -> Rect2:
	return _back_rect(index)


func _stock_at(point: Vector2) -> int:
	if shop_open and shop_tab == 0:
		for i in stock.size():
			if _back_rect(i).has_point(point):
				return i
	return -1


func _back_at(point: Vector2) -> int:
	if shop_open and shop_tab == 2:
		for i in sold.size():
			if _back_rect(i).has_point(point):
				return i
	return -1


## Clique na janela do mercador: botoes e recompra. true = o ponto e dela.
func _shop_click(point: Vector2) -> bool:
	if not (shop_open and stash_rect().has_point(point)):
		return false
	var origin := stash_rect().position
	for i in SHOP_TABS.size():
		if Rect2(origin + SHOP_TABS[i].position, SHOP_TABS[i].size).has_point(point):
			shop_tab = i
			_sell_ask = -1
			return true
	if shop_tab == 0:
		buy(_stock_at(point))
		return true
	if shop_tab == 1:
		for i in SELL_BUTTONS.size():
			if _sell_rect(i).has_point(point):
				_sell_press(i)
				return true
		_sell_ask = -1
		return true
	buy_back(_back_at(point))
	return true


# ------------------------------------------------------------ abas e pedras

func _tab_rect(index: int) -> Rect2:
	return Rect2(stash_rect().position + TAB_FIRST + Vector2(index * TAB_STEP, 0), TAB_SIZE)


func _tab_at(point: Vector2) -> int:
	if stash_open:
		for i in TABS:
			if _tab_rect(i).has_point(point):
				return i
	return -1


## Cada gema e cada runa tem o seu lugar fixo na aba: chave -> area na tela.
func _pouch_slots() -> Dictionary:
	var origin := stash_rect().position
	var found := {}
	if tab == USE_TAB:
		var shown: Array = Items.CONSUMABLES.filter(func(k): return k != "essencia_ascensao" or Items.essence_ready())
		for i in shown.size():
			# Tres colunas e ate quatro linhas, acima do aviso e do botao de baixo.
			found[shown[i]] = Rect2(origin + Vector2(95 + (i % 3) * 165, 178 + (i / 3) * 118), Vector2(80, 80))
		return found
	if tab == RELIC_TAB:
		var line := 0
		for attribute in Items.RELICS:
			for grade in Items.GRADES.size():
				found["reliquia_%s_%d" % [attribute, grade]] = Rect2(origin + Vector2(190 + grade * 84, 196 + line * 96), Vector2(76, 76))
			line += 1
		return found
	var row := 0
	var gems := Items.gem_ids()
	var step := 82 if gems.size() <= 6 else 72
	for gem in gems:
		for grade in Items.GRADES.size():
			found["gema_%s_%d" % [gem, grade]] = Rect2(origin + Vector2(52 + grade * 70, 190 + row * step), Vector2(66, 66))
		row += 1
	var index := 0
	for rune in Items.RUNES:
		found["runa_" + rune.to_lower()] = Rect2(origin + Vector2(352 + (index % 2) * 92, 190 + (index / 2) * 104), Vector2(66, 66))
		index += 1
	return found


## Pedra da aba sob o ponteiro ("" se nenhuma).
func _pouch_at(point: Vector2) -> String:
	if stash_open and tab >= GEM_TAB:
		var slots := _pouch_slots()
		for key in slots:
			if slots[key].has_point(point):
				return key
	return ""


func store_stone(stone: Dictionary) -> void:
	var key := Items.key_of(stone)
	pouch[key] = pouch.get(key, 0) + int(stone.get("stack", 1))


## Tira uma pedra da pilha. {} se acabou.
func _take_stone(key: String) -> Dictionary:
	if pouch.get(key, 0) <= 0:
		return {}
	pouch[key] -= 1
	if pouch[key] == 0:
		pouch.erase(key)
	return Items.from_key(key)


## Junta REFINE_COST gemas iguais da aba numa do grau seguinte. `every` repete enquanto der. Devolve quantas saíram.
func refine(key: String, every := false) -> int:
	var parts := key.split("_")
	if parts[0] not in ["gema", "reliquia"] or int(parts[2]) >= Items.GRADES.size() - 1:
		return 0
	var better := "%s_%s_%d" % [parts[0], parts[1], int(parts[2]) + 1]
	var made := 0
	while pouch.get(key, 0) >= Items.REFINE_COST:
		pouch[key] -= Items.REFINE_COST
		if pouch[key] == 0:
			pouch.erase(key)
		pouch[better] = pouch.get(better, 0) + 1
		made += 1
		if not every:
			break
	if made > 0:
		notify("%d × %s" % [made, Items.from_key(better).name])
	return made


## A setinha no canto da gema: aparece quando ha iguais o bastante para refinar.
func _refine_rect(slot: Rect2) -> Rect2:
	return Rect2(slot.position + Vector2(slot.size.x - 21, 2), Vector2(19, 19))


func _can_refine(key: String) -> bool:
	return (key.begins_with("gema_") or key.begins_with("reliquia_")) and int(key.split("_")[2]) < Items.GRADES.size() - 1 and pouch.get(key, 0) >= Items.REFINE_COST


func _refine_button(point: Vector2) -> bool:
	var key := _pouch_at(point)
	if key == "" or not _can_refine(key) or not _refine_rect(_pouch_slots()[key]).has_point(point):
		return false
	refine(key, Input.is_key_pressed(KEY_SHIFT))
	return true


func store_all_stones() -> int:
	var moved := bag.filter(func(e): return e.item.slot == "engaste")
	var total := 0
	for entry in moved:
		total += int(entry.item.get("stack", 1))
		store_stone(entry.item)
		bag.erase(entry)
	return total


## A aba aberta e uma das de pilhas e este item mora nela?
func _pouch_takes(item: Dictionary) -> bool:
	return (tab == GEM_TAB and item.slot == "engaste" and item.kind != "reliquia") or (tab == RELIC_TAB and item.kind == "reliquia") or (tab == USE_TAB and item.slot == "consumivel")


func _tab_refusal() -> String:
	return {GEM_TAB: "Essa aba é só para gemas e runas", RELIC_TAB: "Essa aba é só para relíquias"}.get(tab, "Essa aba é só para consumíveis")


## Tira da aba para o mouse: uma unidade, ou uma pilha cheia com Shift.
func _take_pile(key: String) -> Dictionary:
	var item := _take_stone(key)
	if item.is_empty() or not Input.is_key_pressed(KEY_SHIFT):
		return item
	var count := 1
	while count < _stack_limit(item) and not _take_stone(key).is_empty():
		count += 1
	item["stack"] = count
	return item


func store_all_consumables() -> int:
	var total := 0
	for entry in bag.filter(func(e): return e.item.slot == "consumivel"):
		total += int(entry.item.get("stack", 1))
		store_stone(entry.item)
		bag.erase(entry)
	return total


## Clique nos botoes da aba de pedras. true = resolvido.
func _store_button(point: Vector2) -> bool:
	if not (stash_open and tab >= GEM_TAB and Rect2(stash_rect().position + STORE_ALL.position, STORE_ALL.size).has_point(point)):
		return false
	if tab == USE_TAB:
		var used := store_all_consumables()
		notify("%d consumível(is) guardado(s)" % used if used > 0 else "Nenhum consumível na mochila")
	else:
		var count := store_all_stones()
		notify("%d pedra(s) guardada(s)" % count if count > 0 else "Nenhuma pedra na mochila")
	return true


func _grid_at(point: Vector2, margin := 0.0) -> Dictionary:
	for grid in _grids():
		if Rect2(grid.origin, Vector2(COLS, grid.rows) * CELL).grow(margin).has_point(point):
			return grid
	return {}


func _fits(cell: Vector2i, item_size: Vector2i, rows: int) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x + item_size.x <= COLS and cell.y + item_size.y <= rows


func _overlapping(list: Array, cell: Vector2i, item_size: Vector2i) -> Array:
	var area := Rect2i(cell, item_size)
	return list.filter(func(e): return area.intersects(Rect2i(e.cell, e.item.size)))


func _slot_at(point: Vector2) -> String:
	var local := point - panel_rect().position
	for slot in SLOTS:
		if SLOTS[slot].has_point(local):
			return slot
	return ""


func _kind_of(slot: String) -> String:
	if slot.begins_with("anel"):
		return "anel"
	return "arma" if slot == "arma2" else slot


## Para onde vai um item equipado com o botao direito: o primeiro espaco livre do tipo.
func _slot_for(item: Dictionary) -> String:
	# Arma de duas maos vai na principal; e quem a segura troca por ela.
	if item.slot == "arma" and (Items.two_handed(item) or Items.two_handed(equipped.get("arma", {}))):
		return "arma"
	# Adaga so combina com adaga: se a arma da mao principal e de outro tipo, a nova a substitui.
	if item.slot == "arma" and not equipped.has("arma2") and equipped.has("arma") and _mixes(item, equipped.arma):
		return "arma"
	var options: Array = SLOTS.keys().filter(func(s): return _kind_of(s) == item.slot)
	for slot in options:
		if not equipped.has(slot):
			return slot
	return "" if options.is_empty() else options[0]


## Adaga com outra arma (espada, machado...) na outra mao: nao pode.
func _mixes(a: Dictionary, b: Dictionary) -> bool:
	return (a.get("kind", "") == "adaga") != (b.get("kind", "") == "adaga")


## Essa arma nao pode ir para `slot` porque a outra mao tem um tipo que nao combina.
func _mix_blocked(slot: String, item: Dictionary) -> bool:
	if item.slot != "arma" or slot not in ["arma", "arma2"]:
		return false
	var other: Dictionary = equipped.get("arma2" if slot == "arma" else "arma", {})
	return not other.is_empty() and _mixes(item, other)


## Espaco de arma que precisa esvaziar para `item` entrar em `slot`. "" se nenhum.
func _conflict(slot: String, item: Dictionary) -> String:
	if slot == "arma" and Items.two_handed(item) and equipped.has("arma2"):
		return "arma2"
	if slot == "arma2" and Items.two_handed(equipped.get("arma", {})):
		return "arma"
	return ""


## Prende a pedra que esta no mouse no item sob o ponteiro. true = o clique ja foi resolvido.
func _socket(point: Vector2) -> bool:
	if held.slot != "engaste":
		return false
	var slot := _slot_at(point)
	var host: Dictionary = {}
	if slot != "":
		host = equipped.get(slot, {})
	else:
		var grid := _grid_at(point)
		if not grid.is_empty():
			host = _entry_at(grid, point).get("item", {})
	# De uma pilha de pedras entra uma so; o resto continua no mouse.
	var one := held.duplicate(true)
	one.erase("stack")
	var over := _filled_socket_at(point)
	if over >= 0:
		var old: Dictionary = host.fill[over]
		if not Items.replace_stone(host, over, one):
			notify("Essa pedra já está nesse engaste")
			return true
		notify("%s no lugar de %s" % [one.name, old.name])
	elif host.is_empty() or not Items.insert(host, one):
		if slot != "":
			notify("Clique em cima da pedra que quer trocar" if not host.get("fill", []).is_empty() else "Pedras só entram num item com engaste")
			return true
		return false
	elif host.has("runeword"):
		notify("Palavra rúnica: " + host.runeword)
	_spend_one()
	_socket_sound.play()
	if slot != "":
		equipment_changed.emit(slot)
	return true


## Engaste ocupado sob o ponteiro: o indice da pedra no item, ou -1.
func _filled_socket_at(point: Vector2) -> int:
	var item: Dictionary = {}
	var rect := Rect2()
	var slot := _slot_at(point)
	if slot != "":
		item = equipped.get(slot, {})
		rect = SLOTS[slot]
		rect.position += panel_rect().position
	else:
		var grid := _grid_at(point)
		if not grid.is_empty():
			var entry := _entry_at(grid, point)
			if not entry.is_empty():
				item = entry.item
				rect = _entry_rect(grid, entry)
	if item.is_empty():
		return -1
	var areas := _socket_areas(item.get("sockets", 0), rect)
	for i in mini(areas.size(), item.get("fill", []).size()):
		if areas[i].grow(2.0).has_point(point):
			return i
	return -1


## Tira um da pilha presa no mouse.
func _spend_one() -> void:
	if held.get("stack", 1) > 1:
		held.stack -= 1
	else:
		held = {}


## Botao direito com uma pilha no mouse: deixa um so no lugar apontado (espaco vazio, pilha igual,
## aba de pedras ou, no caso de pedra, num engaste livre).
func _drop_one(point: Vector2) -> void:
	if _stack_limit(held) <= 1 or _tab_at(point) >= 0 or others.any(func(o): return o.visible and o.is_over(point)):
		return
	var one := held.duplicate(true)
	one.stack = 1
	if left_open() and stash_rect().has_point(point):
		# No mercador o botao direito nao vende, para nao vender sem querer.
		if shop_open:
			return
		if tab >= GEM_TAB:
			if _pouch_takes(held):
				store_stone(one)
				_spend_one()
			return
	var grid := _grid_at(point)
	if grid.is_empty():
		if held.slot == "engaste" and _slot_at(point) != "":
			_socket(point)
		return
	var entry := _entry_at(grid, point)
	if entry.is_empty():
		var cell := _target_cell(grid, point, held.size)
		if _overlapping(grid.entries, cell, held.size).is_empty():
			grid.entries.append({"item": one, "cell": cell})
			_spend_one()
	elif entry.item.kind == held.kind and entry.item.icon == held.icon:
		if entry.item.get("stack", 1) < _stack_limit(held):
			entry.item = entry.item.duplicate(true)
			entry.item.stack = entry.item.get("stack", 1) + 1
			_spend_one()
	elif held.slot == "engaste" and (Items.free_sockets(entry.item) > 0 or _filled_socket_at(point) >= 0):
		_socket(point)


## Usa o orbe que esta no mouse no item sob o ponteiro. true = o clique ja foi resolvido.
func _corrupt(point: Vector2) -> bool:
	if held.kind != "orbe" or not _use_orb(point, held):
		return false
	if held.stack <= 0:
		held = {}
	return true


## Gasta um orbe da pilha `orb` no equipamento sob o ponteiro. false = nao ha equipamento ali.
func _use_orb(point: Vector2, orb: Dictionary) -> bool:
	var slot := _slot_at(point)
	var host: Dictionary = {}
	if slot != "":
		host = equipped.get(slot, {})
	else:
		var grid := _grid_at(point)
		if not grid.is_empty():
			host = _entry_at(grid, point).get("item", {})
	if host.is_empty() or host.kind == "orbe":
		return false
	if orb.icon == "orbe_destino":
		notify("Leve a peça à forja e use o orbe num afixo")
		return true
	if orb.icon == "orbe_criacao":
		var refusal := Items.why_not_add(host)
		if refusal != "":
			notify(refusal)
			return true
		var added := Items.add_affix(host)
		notify("Novo afixo: " + Items.MOD_TEXT[added] % host.mods[added])
		_socket_sound.play()
		orb.stack -= 1
		if slot != "":
			equipment_changed.emit(slot)
		return true
	if orb.icon == "orbe_selo":
		var why := Items.why_not_seal(host)
		if why != "":
			notify(why)
			return true
		var id: String = Items.sealable_affixes(host).pick_random()     # o jogador nao escolhe
		Items.seal(host, id)
		notify("Afixo selado para sempre: " + Items.MOD_TEXT[id] % host.mods[id])
		_socket_sound.play()
		orb.stack -= 1
		if slot != "":
			equipment_changed.emit(slot)
		return true
	if orb.icon == "orbe_engaste":
		if not Items.can_add_socket(host):
			notify("Esse item não aceita mais engastes")
			return true
		host.sockets += 1
		_socket_sound.play()
		notify("%s: +1 engaste" % host.name)
		orb.stack -= 1
		if slot != "":
			equipment_changed.emit(slot)
		return true
	if orb.icon == "orbe_exaltacao":
		if not Items.can_exalt(host):
			if host.get("corrupted", false):
				notify("Item corrompido: purifique antes")
			else:
				notify("Esse item já tem um afixo exaltado" if host.has("exalted") else "Isso não pode ser exaltado")
			return true
		notify(Items.exalt(host))
		_socket_sound.play()
		orb.stack -= 1
		if slot != "":
			equipment_changed.emit(slot)
		return true
	if orb.icon == "orbe_purificacao":
		if not Items.can_cleanse(host):
			notify("Esse item não está corrompido")
			return true
		Items.cleanse(host)
		notify("%s: corrupção removida" % host.name)
		_socket_sound.play()
		orb.stack -= 1
		if slot != "":
			equipment_changed.emit(slot)
		return true
	if not Items.can_corrupt(host):
		notify("Esse item já está corrompido" if host.get("corrupted", false) else "Isso não pode ser corrompido")
		return true
	notify(Items.corrupt(host))
	orb.stack -= 1
	if slot != "":
		equipment_changed.emit(slot)
	return true


## Junta a pilha do mouse com a pilha igual sob o ponteiro. true = o clique ja foi resolvido.
func _merge(point: Vector2) -> bool:
	if _stack_limit(held) <= 1:
		return false
	var grid := _grid_at(point)
	if grid.is_empty():
		return false
	var entry := _entry_at(grid, point)
	if entry.is_empty() or entry.item.kind != held.kind or entry.item.icon != held.icon:
		return false
	var moved := mini(held.get("stack", 1), _stack_limit(held) - int(entry.item.get("stack", 1)))
	if moved <= 0:
		return false
	entry.item = entry.item.duplicate(true)
	entry.item.stack = entry.item.get("stack", 1) + moved
	held.stack = held.get("stack", 1) - moved
	if held.stack <= 0:
		held = {}
	return true


# ------------------------------------------------------------ orbe em uso

## Botao esquerdo com um orbe ativado: corrompe o item clicado. Com Shift, o orbe continua ativo.
func _apply_using(point: Vector2, keep: bool) -> void:
	if not bag.any(func(e): return is_same(e, _using)) or not _use_orb(point, _using.item):
		_using = {}
		return
	if _using.item.stack <= 0:
		bag.erase(_using)
		_using = {}
	elif not keep:
		_using = {}


# ----------------------------------------------------------- dividir pilha

## Shift + clique numa pilha abre a janelinha de quantidade. false = nao ha pilha ali.
func _open_split(point: Vector2) -> bool:
	var grid := _grid_at(point)
	if grid.is_empty():
		return false
	var entry := _entry_at(grid, point)
	if entry.is_empty() or entry.item.get("stack", 1) < 2:
		return false
	var cell := _entry_rect(grid, entry)
	var box := Rect2(Vector2(cell.get_center().x - SPLIT_SIZE.x * 0.5, cell.position.y - SPLIT_SIZE.y - 6.0), SPLIT_SIZE)
	box.position = box.position.clamp(Vector2.ONE * 4.0, get_viewport_rect().size - SPLIT_SIZE - Vector2.ONE * 4.0).round()
	_split = {"entry": entry, "entries": grid.entries, "box": box, "count": int(entry.item.stack) / 2}
	return true


func _split_rect(part: Rect2) -> Rect2:
	return Rect2(_split.box.position + part.position, part.size)


func _split_step(step: int) -> void:
	_split.count = clampi(_split.count + step, 1, _split.entry.item.stack - 1)


## Tira a quantidade escolhida da pilha e a prende no mouse.
func _confirm_split() -> void:
	var entry: Dictionary = _split.entry
	if _split.entries.any(func(e): return is_same(e, entry)):
		held = entry.item.duplicate(true)
		held.stack = _split.count
		entry.item = entry.item.duplicate(true)
		entry.item.stack -= _split.count
	_split = {}


## A janelinha aberta fica com todos os cliques.
func _split_click(event: InputEventMouseButton) -> void:
	if not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_split_step(1)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_split_step(-1)
	elif event.button_index != MOUSE_BUTTON_LEFT or not _split.box.has_point(event.position):
		_split = {}
	elif _split_rect(SPLIT_LESS).has_point(event.position):
		_split_step(-1)
	elif _split_rect(SPLIT_MORE).has_point(event.position):
		_split_step(1)
	elif _split_rect(SPLIT_OK).has_point(event.position):
		_confirm_split()
	elif _split_rect(SPLIT_CANCEL).has_point(event.position):
		_split = {}


func _draw_split(font: Font) -> void:
	var mouse := get_viewport().get_mouse_position()
	var box: Rect2 = _split.box
	_top.draw_rect(box, Color(0.04, 0.03, 0.02, 0.98))
	_top.draw_rect(box, Color(0.75, 0.56, 0.28), false, 2.0)
	_text_on(_top, font, box.position + Vector2(box.size.x * 0.5, 24), "Separar da pilha de %d" % _split.entry.item.stack, 15, Color(0.95, 0.85, 0.62))
	_text_on(_top, font, box.position + Vector2(box.size.x * 0.5, 64), str(_split.count), 24, Color.WHITE)
	for button in [[SPLIT_LESS, "-"], [SPLIT_MORE, "+"], [SPLIT_OK, "Separar"], [SPLIT_CANCEL, "Cancelar"]]:
		var rect := _split_rect(button[0])
		_top.draw_rect(rect, Color(0.3, 0.19, 0.08) if rect.has_point(mouse) else Color(0.12, 0.085, 0.05))
		_top.draw_rect(rect, Color(0.55, 0.4, 0.22), false, 2.0)
		_text_on(_top, font, rect.get_center() + Vector2(0, 6), button[1], 16, Color(0.95, 0.85, 0.62))


func _entry_at(grid: Dictionary, point: Vector2) -> Dictionary:
	for e in grid.entries:
		if _entry_rect(grid, e).has_point(point):
			return e
	return {}


func _entry_rect(grid: Dictionary, entry: Dictionary) -> Rect2:
	return Rect2(grid.origin + Vector2(entry.cell) * CELL, Vector2(entry.item.size) * CELL)


## Celula onde o item preso no mouse cairia.
func _target_cell(grid: Dictionary, point: Vector2, item_size: Vector2i) -> Vector2i:
	var cell := Vector2i(((point - grid.origin) / CELL - Vector2(item_size) * 0.5).round())
	return cell.clamp(Vector2i.ZERO, Vector2i(COLS, grid.rows) - item_size)


# ----------------------------------------------------------------------- mouse

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if hammer:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			hammer = false
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton:
			# Cada clique martela; arrastar do botao ate a peca tambem. Botao direito ou clique fora guarda.
			var left_button: bool = event.button_index == MOUSE_BUTTON_LEFT
			var dragged: bool = left_button and not event.pressed and event.position.distance_to(_hammer_press) > 8.0
			if (event.pressed and left_button and is_over(event.position)) or dragged:
				_hammer_hit(event.position, event.shift_pressed)
				_hammer_press = event.position
			elif event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				hammer = false
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not (_split.is_empty() and _using.is_empty()):
		if event.keycode == KEY_ESCAPE:
			_split = {}
			_using = {}
			get_viewport().set_input_as_handled()
		elif not _split.is_empty() and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_confirm_split()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton:
		return
	var point: Vector2 = event.position
	var inside := is_over(point)
	if not _split.is_empty():
		_split_click(event)
		get_viewport().set_input_as_handled()
		return
	var click: bool = event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	if click and not _using.is_empty():
		if event.button_index == MOUSE_BUTTON_LEFT and inside:
			_apply_using(point, event.shift_pressed)
		else:
			_using = {}
		get_viewport().set_input_as_handled()
		return
	# Ctrl + botao esquerdo com o bau aberto: o item vai direto para a aba que esta aberta (e volta, se estiver no bau).
	if click and event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed and stash_open and held.is_empty() \
			and inside and _tab_at(point) < 0:
		var slot := _slot_at(point)
		if slot != "":
			_store_equipped(slot)
		else:
			_quick_swap(point)
		get_viewport().set_input_as_handled()
		return
	if click and event.shift_pressed and held.is_empty() and inside and _open_split(point):
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not held.is_empty():
				_place(point)
			elif inside:
				_grab(point)
				_press = point
				_picked_now = not held.is_empty()
			else:
				return
			get_viewport().set_input_as_handled()
		else:
			# Soltar depois de arrastar coloca o item; um clique parado o mantem no mouse.
			if _picked_now and not held.is_empty() and point.distance_to(_press) > 8.0:
				_place(point)
				get_viewport().set_input_as_handled()
			elif _picked_now and forge_pick.is_valid() and Forge.is_gear(held):
				# Forja aberta: o clique parado manda a peca para a bigorna.
				forge_pick.call()
				get_viewport().set_input_as_handled()
			elif inside:
				get_viewport().set_input_as_handled()
			_picked_now = false
	elif inside:
		if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if held.is_empty():
				_quick_swap(point)
			else:
				_drop_one(point)
		get_viewport().set_input_as_handled()


func _grab(point: Vector2) -> void:
	if _shop_click(point):
		return
	var chosen := _tab_at(point)
	if chosen >= 0:
		tab = chosen
		return
	if _store_button(point) or _refine_button(point):
		return
	var key := _pouch_at(point)
	if key != "":
		held = _take_pile(key)
		return
	_held_from = {}
	var slot := _slot_at(point)
	if slot != "":
		held = take_equipped(slot)
		_held_from = {"slot": slot}
		return
	var grid := _grid_at(point)
	if grid.is_empty():
		return
	var entry := _entry_at(grid, point)
	if not entry.is_empty():
		_held_from = {"cell": entry.cell, "bag": is_same(grid.entries, bag)}
		grid.entries.erase(entry)
		held = entry.item


## Devolve o que esta no mouse para onde estava (ou para a mochila).
func return_held() -> void:
	if held.is_empty():
		return
	var item := held
	held = {}
	_put_back(item, _held_from)
	_held_from = {}


func _put_back(item: Dictionary, from: Dictionary) -> void:
	var slot: String = from.get("slot", "")
	if slot != "" and not equipped.has(slot) and _conflict(slot, item) == "" and not _mix_blocked(slot, item):
		equipped[slot] = item
		equipment_changed.emit(slot)
	elif from.get("bag", false) and _overlapping(bag, from.cell, item.size).is_empty():
		bag.append({"item": item, "cell": from.cell})
	elif not add(item):
		homeless.emit(item)


## Gasta da aba de consumiveis so o que a mochila e as outras abas nao cobrem. Devolve quanto saiu dela.
## `total` e tudo o que existe, ja contando a aba.
func _spend_pouch_after(key: String, count: int, total: int) -> int:
	var stored := int(pouch.get(key, 0))
	var used := clampi(count - (total - stored), 0, stored)
	if used > 0:
		pouch[key] = stored - used
		if pouch[key] == 0:
			pouch.erase(key)
	return used


## Quantos orbes deste desenho o heroi tem, na mochila e no bau.
func count_orbs(icon: String) -> int:
	var total := int(pouch.get(icon, 0))
	for list: Array in [bag] + tabs:
		for entry in list:
			if entry.item.kind == "orbe" and entry.item.icon == icon:
				total += int(entry.item.get("stack", 1))
	return total


## Gasta um orbe: primeiro da mochila, depois do bau. false = nao ha nenhum.
func spend_orb(icon: String) -> bool:
	for list: Array in [bag] + tabs:
		for entry in list:
			if entry.item.kind == "orbe" and entry.item.icon == icon:
				entry.item.stack = int(entry.item.get("stack", 1)) - 1
				if entry.item.stack <= 0:
					list.erase(entry)
				return true
	return _spend_pouch_after(icon, 1, count_orbs(icon)) == 1


## Quantos Nucleos de Chefe ha na mochila e nas abas do bau.
func count_cores() -> int:
	var total := int(pouch.get("forja_nucleo", 0))
	for list: Array in [bag] + tabs:
		for entry in list:
			if entry.item.kind == "nucleo":
				total += int(entry.item.get("stack", 1))
	return total


## Gasta nucleos: primeiro os da mochila, depois os do bau.
func spend_cores(count: int) -> void:
	count -= _spend_pouch_after("forja_nucleo", count, count_cores())
	for list: Array in [bag] + tabs:
		for entry in list.duplicate():
			if count > 0 and entry.item.kind == "nucleo":
				var have := int(entry.item.get("stack", 1))
				var take := mini(have, count)
				count -= take
				if take == have:
					list.erase(entry)
				else:
					entry.item.stack = have - take


## Quantas Essencias de Ascensao ha na mochila e no bau.
func count_essences() -> int:
	var total := int(pouch.get("essencia_ascensao", 0))
	for list: Array in [bag] + tabs:
		for entry in list:
			if entry.item.kind == "essencia":
				total += int(entry.item.get("stack", 1))
	return total


func spend_essences(count: int) -> void:
	count -= _spend_pouch_after("essencia_ascensao", count, count_essences())
	for list: Array in [bag] + tabs:
		for entry in list.duplicate():
			if count > 0 and entry.item.kind == "essencia":
				var have := int(entry.item.get("stack", 1))
				var take := mini(have, count)
				count -= take
				if take == have:
					list.erase(entry)
				else:
					entry.item.stack = have - take


func add_essences(count: int) -> void:
	_give(Items.make_essence(), count)


## Poe nucleos na mochila; o que nao couber vai para o chao.
func add_cores(count: int) -> void:
	_give(Items.make_core(), count)


## O que esta no mouse vai para a bigorna; a peca que ja estava la volta para o lugar dela.
func put_on_anvil() -> void:
	var item := held
	var from := _held_from
	held = {}
	_held_from = {}
	clear_anvil()
	anvil = item
	anvil_from = from


## Tira a peca da bigorna e devolve para onde estava.
func clear_anvil() -> void:
	if anvil.is_empty():
		return
	var item := anvil
	var from := anvil_from
	anvil = {}
	anvil_from = {}
	_put_back(item, from)


## Pega a peca da bigorna com o mouse, para arrastar de volta.
func drag_from_anvil(point: Vector2) -> void:
	held = anvil
	_held_from = anvil_from
	anvil = {}
	anvil_from = {}
	_press = point
	_picked_now = true


## O heroi e da classe do item e tem o nivel que a base pede? Avisa quando nao.
func can_wear(item: Dictionary) -> bool:
	var only := Items.class_of(item)
	if hero != null and only != "" and hero.class_id != only:
		notify("Só %s pode equipar" % Skills.CLASS_NAMES[only])
		return false
	var need: int = item.get("req", 0)
	if hero == null or hero.level >= need:
		return true
	notify("Requer nível %d" % need)
	return false


func _place(point: Vector2) -> void:
	for other in others:
		if other.is_over(point):
			return
	if not is_over(point):
		drop_requested.emit(held)
		held = {}
		return
	# Soltar em cima do mercador vende.
	if shop_open and stash_rect().has_point(point):
		sell(held)
		held = {}
		return
	var chosen := _tab_at(point)
	if chosen >= 0:
		tab = chosen
		return
	# Na aba de pedras tanto faz onde soltar: a pedra vai para o lugar dela.
	if stash_open and tab >= GEM_TAB and stash_rect().has_point(point):
		if _pouch_takes(held):
			store_stone(held)
			held = {}
		else:
			notify(_tab_refusal())
		return
	if _merge(point) or _corrupt(point) or _socket(point):
		return
	var slot := _slot_at(point)
	if slot != "":
		if held.slot != _kind_of(slot):
			notify("Esse item não vai em " + SLOT_NAMES[slot])
			return
		if not can_wear(held):
			return
		if slot == "arma2" and Items.two_handed(held):
			notify("Arma de duas mãos vai na mão principal")
			return
		if _mix_blocked(slot, held):
			notify("Adaga só combina com adaga")
			return
		var other := _conflict(slot, held)
		if other != "":
			if not add(equipped[other]):
				notify("Sem espaço na mochila para a outra arma")
				return
			take_equipped(other)
		var old: Dictionary = equipped.get(slot, {})
		equipped[slot] = held
		held = old
		_equip_sound.play()
		equipment_changed.emit(slot)
		return
	var grid := _grid_at(point, 16.0)
	if grid.is_empty():
		return
	var cell := _target_cell(grid, point, held.size)
	var under := _overlapping(grid.entries, cell, held.size)
	if under.size() > 1:
		return
	var next := {}
	if under.size() == 1:
		next = under[0].item
		grid.entries.erase(under[0])
	grid.entries.append({"item": held, "cell": cell})
	held = next


## Tira a peca do corpo e guarda direto no bau.
func _store_equipped(slot: String) -> void:
	var item: Dictionary = equipped.get(slot, {})
	if item.is_empty():
		return
	if tab >= GEM_TAB:
		notify(_tab_refusal())
	elif _add_to(tabs[tab], STASH_ROWS, item):
		take_equipped(slot)
	else:
		notify("Baú cheio")


## Botao direito: equipa ou guarda. Com o bau aberto, passa itens entre mochila e bau.
func _quick_swap(point: Vector2) -> void:
	if _shop_click(point):
		return
	if _store_button(point) or _refine_button(point):
		return
	var key := _pouch_at(point)
	if key != "":
		var pile := _take_pile(key)
		if not pile.is_empty() and not add(pile):
			store_stone(pile)
			notify("Inventário cheio")
		return
	var slot := _slot_at(point)
	if slot != "":
		var item: Dictionary = equipped.get(slot, {})
		if item.is_empty():
			return
		if add(item):
			take_equipped(slot)
		else:
			notify("Inventário cheio")
		return
	var grid := _grid_at(point)
	if grid.is_empty():
		return
	var entry := _entry_at(grid, point)
	if entry.is_empty():
		return
	var new_item: Dictionary = entry.item
	# Pergaminho de portal: o botao direito abre o portal (a nao ser que se esteja vendendo ou guardando).
	if new_item.kind == "pergaminho" and not shop_open and not stash_open:
		scroll_used.emit()
		return
	# Com o mercador aberto, o botao direito vende.
	if shop_open:
		grid.entries.erase(entry)
		sell(new_item)
		return
	if stash_open:
		var from_bag: bool = is_same(grid.entries, bag)
		# Pedras vao direto para a pilha delas, qualquer que seja a aba aberta.
		if from_bag and new_item.slot == "engaste":
			store_stone(new_item)
			grid.entries.erase(entry)
			notify(new_item.name + " guardada na aba de pedras")
			return
		if from_bag and new_item.slot == "consumivel":
			store_stone(new_item)
			grid.entries.erase(entry)
			notify(new_item.name + " guardado na aba de consumíveis")
			return
		if from_bag and tab >= GEM_TAB:
			notify(_tab_refusal())
			return
		if _add_to(tabs[tab], STASH_ROWS, new_item) if from_bag else add(new_item):
			grid.entries.erase(entry)
		else:
			notify("Baú cheio" if from_bag else "Inventário cheio")
		return
	if new_item.kind == "nucleo":
		notify("Use na forja: ela gasta os núcleos da mochila e do baú")
		return
	if new_item.kind == "essencia":
		notify("Leve ao Mestre Aldo: ele usa as da mochila e do baú")
		return
	if new_item.kind == "fragmento":
		if _forge_orbs() > 0:
			notify("Orbe de Engaste criado!")
		else:
			notify("Faltam %d fragmentos para um Orbe de Engaste" % (Items.SHARD_COST - count_shards()))
		return
	if new_item.kind == "orbe":
		_using = entry
		var does: String = {"orbe_engaste": "abrir um engaste", "orbe_exaltacao": "exaltar", "orbe_purificacao": "purificar", "orbe_selo": "selar um afixo", "orbe_criacao": "acrescentar um afixo"}.get(new_item.icon, "corromper")
		notify("Clique no item para %s (Shift: vários)" % does)
		return
	var destination := _slot_for(new_item)
	if destination == "":
		notify("Pegue a pedra e clique num item com engaste")
		return
	if not can_wear(new_item):
		return
	if _mix_blocked(destination, new_item):
		notify("Adaga só combina com adaga")
		return
	# O que sai volta para a mochila; se nao couber, nada muda.
	var old: Dictionary = equipped.get(destination, {})
	var other := _conflict(destination, new_item)
	var before := bag.duplicate()
	bag.erase(entry)
	var back: Array = []
	if not old.is_empty():
		back.append(old)
	if other != "":
		back.append(equipped[other])
	for item in back:
		if is_same(item, old) and _fits(entry.cell, item.size, BAG_ROWS) and _overlapping(bag, entry.cell, item.size).is_empty():
			bag.append({"item": item, "cell": entry.cell})
		elif not add(item):
			bag.assign(before)
			notify("Inventário cheio")
			return
	if other != "":
		take_equipped(other)
	equipped[destination] = new_item
	_equip_sound.play()
	equipment_changed.emit(destination)


# --------------------------------------------------------------------- desenho

func _process(delta: float) -> void:
	_message_time -= delta
	if visible:
		queue_redraw()
		_top.queue_redraw()


func _draw() -> void:
	var origin := panel_rect().position
	var mouse := get_viewport().get_mouse_position()
	var font := ThemeDB.fallback_font
	var bronze := Color(0.55, 0.4, 0.22)
	draw_texture_rect(_background, panel_rect(), false)
	_text(font, origin + Vector2(300, 112), "INVENTÁRIO", 24, Color(0.9, 0.76, 0.45))

	for slot in SLOTS:
		var rect: Rect2 = SLOTS[slot]
		rect.position += origin
		draw_rect(rect, Color(0, 0, 0, 0.55))
		var accepts: bool = (not held.is_empty() and held.slot == _kind_of(slot)) or _takes_stone(equipped.get(slot, {}))
		if equipped.has(slot):
			_draw_backing(equipped[slot], rect)
			_draw_item(equipped[slot], rect)
		else:
			_draw_icon(Items.empty_icon(_kind_of(slot)), rect.grow(-4))
			if rect.size.x > 60:
				_text(font, Vector2(rect.get_center().x, rect.end.y - 6), SLOT_NAMES[slot], 12, Color(0.66, 0.57, 0.42, 0.75))
		draw_rect(rect, Color(0.35, 0.9, 0.35) if accepts else bronze, false, 2.0)

	if stash_open:
		draw_texture_rect(_chest_background, stash_rect(), false)
		var name_of: String = {GEM_TAB: "GEMAS E RUNAS", RELIC_TAB: "RELÍQUIAS", USE_TAB: "CONSUMÍVEIS"}.get(tab, "BAÚ")
		_text(font, stash_rect().position + Vector2(400 if tab >= GEM_TAB else 300, 143), name_of, 20 if tab >= GEM_TAB else 24, Color(1.0, 0.82, 0.42))
		_draw_tabs(font, bronze)
		if tab == GEM_TAB or tab == RELIC_TAB:
			_draw_pouch(font, bronze)
		elif tab == USE_TAB:
			_draw_consumables(font, bronze)
		_text(font, stash_rect().position + Vector2(300, 780), "Botão direito passa o item entre baú e mochila", 15, Color(0.8, 0.72, 0.55))
	_draw_gold(font, origin)
	if shop_open:
		_draw_shop(font, bronze)

	for grid in _grids():
		for x in COLS:
			for y in grid.rows:
				var cell := Rect2(grid.origin + Vector2(x, y) * CELL, Vector2(CELL, CELL))
				draw_rect(cell, Color(0, 0, 0, 0.5))
				draw_rect(cell, Color(bronze, 0.55), false, 1.0)
		for entry in grid.entries:
			var rect := _entry_rect(grid, entry)
			_draw_backing(entry.item, rect)
			_draw_item(entry.item, rect)
			if _takes_stone(entry.item):
				draw_rect(rect.grow(-2), Color(0.35, 0.9, 0.35), false, 2.0)
			if is_same(entry, _using):
				draw_rect(rect.grow(-1), Color(1.0, 0.8, 0.35), false, 2.0)

	if not held.is_empty():
		var grid := _grid_at(mouse, 16.0)
		if not grid.is_empty() and not _takes_stone(_entry_at(grid, mouse).get("item", {})):
			var cell := _target_cell(grid, mouse, held.size)
			var free := _overlapping(grid.entries, cell, held.size).size() <= 1
			var color := Color(0.3, 0.9, 0.3, 0.28) if free else Color(1, 0.2, 0.2, 0.35)
			draw_rect(Rect2(grid.origin + Vector2(cell) * CELL, Vector2(held.size) * CELL), color)


## Item preso no mouse e dica: num no proprio, acima da barra de habilidades.
func _draw_top() -> void:
	var mouse := get_viewport().get_mouse_position()
	var font := ThemeDB.fallback_font
	if _message_time > 0.0:
		banner(_top, _message, panel_rect().position + Vector2(300, 62), Color(1.0, 0.9, 0.62))
	if not _split.is_empty():
		_draw_split(font)
	elif hammer:
		var under_hammer := _item_at(mouse)
		if not under_hammer.is_empty():
			_draw_tooltip(font, under_hammer, mouse)
		_draw_icon(_hammer_icon, Rect2(mouse - Vector2(10, 34), Vector2.ONE * 44.0), _top)
	elif not _using.is_empty():
		# O orbe ativado acompanha o ponteiro, ao lado dele.
		_draw_icon(Items.icon(_using.item), Rect2(mouse + Vector2(6, 6), Vector2.ONE * 36.0), _top)
		var target := _item_at(mouse)
		if _takes_stone(target):
			_draw_tooltip(font, target, mouse)
	elif held.is_empty():
		var hovered := _item_at(mouse)
		if not hovered.is_empty():
			_draw_tooltip(font, hovered, mouse)
	else:
		var item_size := Vector2(held.size) * CELL
		_draw_item(held, Rect2(mouse - item_size * 0.5, item_size), _top)
		# Segurando uma pedra sobre um item que a aceita, mostra a dica dele.
		var under := _item_at(mouse)
		if _takes_stone(under):
			_draw_tooltip(font, under, mouse)


func _draw_tabs(font: Font, bronze: Color) -> void:
	const NUMBERS := ["I", "II", "III", "IV"]
	for i in TABS:
		var rect := _tab_rect(i)
		var open := i == tab
		draw_rect(rect, Color(0.24, 0.16, 0.08, 0.98) if open else Color(0.05, 0.035, 0.025, 0.95))
		draw_rect(rect, Color(1.0, 0.8, 0.35) if open else bronze, false, 2.0)
		if i == GEM_TAB:
			_draw_icon(Items.icon(Items.from_key("gema_rubi_1")), rect.grow(-3))
		elif i == RELIC_TAB:
			_draw_icon(Items.icon(Items.from_key("reliquia_forca_1")), rect.grow(-3))
		elif i == USE_TAB:
			_draw_icon(Items.icon(Items.from_key("pergaminho")), rect.grow(-4))
		else:
			_text(font, rect.get_center() + Vector2(0, 6), NUMBERS[i], 17, Color.WHITE if open else Color(0.7, 0.6, 0.44))
			# Um ponto avisa que a aba tem coisas guardadas.
			if not tabs[i].is_empty():
				draw_circle(rect.position + Vector2(rect.size.x - 5, 5), 2.5, Color(1.0, 0.75, 0.3))


## Numero com ponto separando os milhares: 59375 -> "59.375".
static func thousands(value: int) -> String:
	var digits := str(absi(value))
	var at := digits.length() - 3
	while at > 0:
		digits = digits.insert(at, ".")
		at -= 3
	return ("-" if value < 0 else "") + digits


## Numero abreviado: 950, 7k, 7,5k, 120k, 1M, 2,3M, 1B. Uma casa depois da virgula so abaixo de 100.
static func short(value: float) -> String:
	var units := [[1e9, "B"], [1e6, "M"], [1e3, "k"]]
	for unit: Array in units:
		if absf(value) >= unit[0] * 0.9995:      # 999.999 vira 1M, nao 1000k
			var shown: float = value / unit[0]
			var text: String = str(roundi(shown)) if absf(shown) >= 100.0 else String.num(snappedf(shown, 0.1), 1)
			return text.trim_suffix(".0").replace(".", ",") + unit[1]
	return str(roundi(value))


## Ouro em letra pequena embaixo das luvas.
func _draw_gold(font: Font, origin: Vector2) -> void:
	var gloves: Rect2 = SLOTS.luvas
	var amount := thousands(gold)
	var length := _width(font, amount, 14)
	var at := origin + Vector2(gloves.get_center().x - (22.0 + length) * 0.5, gloves.end.y + 20.0)
	_draw_icon(_coin, Rect2(at.x, at.y - 15, 18, 18))
	_text(font, at + Vector2(22.0 + length * 0.5, 0), amount, 14, Color(1.0, 0.84, 0.35))


func _shop_button(font: Font, bronze: Color, rect: Rect2, text: String, lit := false) -> void:
	var over := rect.has_point(get_viewport().get_mouse_position())
	draw_rect(rect, Color(0.36, 0.22, 0.08) if lit else (Color(0.28, 0.17, 0.07) if over else Color(0.1, 0.07, 0.04)))
	draw_rect(rect, Color(1.0, 0.8, 0.35) if lit else bronze, false, 2.0)
	_text(font, rect.get_center() + Vector2(0, 6), text, 16, Color(0.95, 0.85, 0.62))


func _draw_shop(font: Font, bronze: Color) -> void:
	var origin := stash_rect().position
	draw_texture_rect(_shop_background, stash_rect(), false)
	_text(font, origin + Vector2(300, 119), "MERCADOR", 23, Color(1.0, 0.82, 0.42))
	for i in SHOP_TABS.size():
		var label: String = SHOP_NAMES[i]
		if i == 2 and not sold.is_empty():
			label += " (%d)" % sold.size()
		_shop_button(font, bronze, Rect2(origin + SHOP_TABS[i].position, SHOP_TABS[i].size), label, i == shop_tab)
	if shop_tab == 1:
		_draw_sell(font)
		_draw_gold(font, origin + Vector2(300, 849))
		return
	var buying := shop_tab == 0
	var shown: Array = stock if buying else sold
	for i in BACK_MAX:
		var rect := _back_rect(i)
		draw_rect(rect, Color(0, 0, 0, 0.5))
		if i < shown.size():
			_draw_backing(shown[i], rect)
			_draw_item(shown[i], rect.grow_individual(-2, -2, -2, -14.0))
			var cost := Items.shop_price(shown[i]) if buying else Items.price(shown[i])
			_text(font, Vector2(rect.get_center().x, rect.end.y - 3), str(cost), 13, Color(1.0, 0.84, 0.35) if cost <= gold else Color(0.9, 0.4, 0.3))
		draw_rect(rect, Color(bronze, 0.6), false, 1.5)
	if not buying and sold.is_empty():
		_text(font, origin + Vector2(300, 440), "Nada vendido ainda", 17, Color(0.68, 0.61, 0.49))
	_text(font, origin + Vector2(300, 770), "Clique num item para comprar" if buying else "Clique num item para recomprar pelo mesmo preço", 14, Color(0.68, 0.61, 0.49))
	_draw_gold(font, origin + Vector2(300, 849))


func _draw_pouch(font: Font, bronze: Color) -> void:
	var slots := _pouch_slots()
	for key in slots:
		var rect: Rect2 = slots[key]
		var count: int = pouch.get(key, 0)
		var sample := Items.from_key(key)
		draw_rect(rect, Color(sample.color, 0.16) if count > 0 else Color(0, 0, 0, 0.55))
		draw_rect(rect, Color(sample.color, 0.8) if count > 0 else Color(bronze, 0.5), false, 1.5)
		var area := rect.grow(-9)
		if sample.quality == "reliquia":
			area = rect.grow(-8)
		if sample.quality == "gema":
			area = rect.grow(-13 if sample.grade == Items.DIVINE else -17)
		_draw_icon(Items.icon(sample), area, self, Color.WHITE if count > 0 else Color(0.3, 0.27, 0.25, 0.7))
		if count > 0 and _is_divine(sample):
			_draw_sparkle(sample.color, rect, self)
		if count > 0:
			_text(font, rect.end - Vector2(13, 5), str(count), 17, Color.WHITE)
		if sample.slot == "engaste" and sample.quality == "runa":
			_text(font, Vector2(rect.get_center().x, rect.end.y + 17), sample.rune, 14, Color(0.85, 0.72, 0.5))
		if _can_refine(key):
			var badge := _refine_rect(rect)
			var over := badge.has_point(get_viewport().get_mouse_position())
			draw_rect(badge, Color(0.4, 0.26, 0.08) if over else Color(0.1, 0.07, 0.04, 0.95))
			draw_rect(badge, Color(1.0, 0.8, 0.35), false, 1.5)
			var middle := badge.get_center()
			draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -5), middle + Vector2(5, 4), middle + Vector2(-5, 4)]), Color(1.0, 0.84, 0.35))
	var origin := stash_rect().position
	_text(font, origin + Vector2(300, 692), "Seta: %d iguais viram 1 melhor (Shift: todas)" % Items.REFINE_COST, 14, Color(0.72, 0.65, 0.52))
	var relics := tab == RELIC_TAB
	for i in Items.GRADES.size():
		_text(font, origin + Vector2(228 + i * 84 if relics else 85 + i * 70, 187 if relics else 181), Items.GRADES[i] + "a", 12, Color(0.7, 0.62, 0.46))
	if relics:
		var line := 0
		for attribute in Items.RELICS:
			_text(font, origin + Vector2(122, 232 + line * 96), Items.RELICS[attribute].name, 15, Items.RELICS[attribute].color)
			_text(font, origin + Vector2(122, 251 + line * 96), Items.ATTRIBUTES[attribute].name, 12, Color(0.72, 0.65, 0.52))
			line += 1
	_draw_store_all(font, bronze, "Guardar todas as pedras da mochila")


func _draw_store_all(font: Font, bronze: Color, text: String) -> void:
	var button := Rect2(stash_rect().position + STORE_ALL.position, STORE_ALL.size)
	draw_rect(button, Color(0.28, 0.17, 0.07) if button.has_point(get_viewport().get_mouse_position()) else Color(0.1, 0.07, 0.04))
	draw_rect(button, bronze, false, 2.0)
	_text(font, button.get_center() + Vector2(0, 6), text, 16, Color(0.95, 0.85, 0.62))


func _draw_consumables(font: Font, bronze: Color) -> void:
	var slots := _pouch_slots()
	for key in slots:
		var rect: Rect2 = slots[key]
		var count: int = pouch.get(key, 0)
		var sample := Items.from_key(key)
		draw_rect(rect, Color(sample.color, 0.16) if count > 0 else Color(0, 0, 0, 0.55))
		draw_rect(rect, Color(sample.color, 0.8) if count > 0 else Color(bronze, 0.5), false, 1.5)
		_draw_icon(Items.icon(sample), rect.grow(-16), self, Color.WHITE if count > 0 else Color(0.3, 0.27, 0.25, 0.7))
		if count > 0:
			_text(font, rect.end - Vector2(18, 7), str(count), 19, Color.WHITE)
		_text(font, Vector2(rect.get_center().x, rect.end.y + 20), sample.name, 15, Color(0.95, 0.85, 0.62) if count > 0 else Color(0.62, 0.55, 0.42))
	_text(font, stash_rect().position + Vector2(300, 672), "Clique: pega 1  ·  Shift: pilha  ·  Botão direito: vai para a mochila", 14, Color(0.72, 0.65, 0.52))
	_draw_store_all(font, bronze, "Guardar todos os consumíveis da mochila")


## Item sob o ponteiro, equipado ou numa grade. {} se nao houver.
func _item_at(point: Vector2) -> Dictionary:
	var offered := _stock_at(point)
	if offered >= 0:
		return stock[offered]
	var back := _back_at(point)
	if back >= 0:
		return sold[back]
	var key := _pouch_at(point)
	if key != "":
		if pouch.get(key, 0) <= 0:
			return {}
		var sample := Items.from_key(key)
		if sample.slot == "consumivel":
			sample["stack"] = pouch[key]
		return sample
	var slot := _slot_at(point)
	if slot != "":
		return equipped.get(slot, {})
	var grid := _grid_at(point)
	if grid.is_empty():
		return {}
	return _entry_at(grid, point).get("item", {})


## O que esta no mouse (pedra ou orbe) pode ser usado neste item?
func _takes_stone(item: Dictionary) -> bool:
	if not _using.is_empty():
		return Items.orb_fits(_using.item, item)
	if not held.is_empty() and held.kind == "orbe":
		return Items.orb_fits(held, item)
	return not held.is_empty() and held.slot == "engaste" and not item.is_empty() and item.get("sockets", 0) > 0


## Fundo e moldura na cor da raridade. So equipamento tem: pedras, pergaminhos e orbes ficam no fundo escuro,
## para uma cor no inventario querer dizer sempre raridade.
func _draw_backing(item: Dictionary, rect: Rect2, on: CanvasItem = self) -> void:
	if item.slot in ["engaste", "consumivel"]:
		return
	var plain: bool = item.quality == "comum" and not item.has("runeword")
	var tone: Color = Color(0.62, 0.62, 0.66) if plain else item.color
	var area := rect.grow(-2)
	on.draw_rect(area, Color(tone, 0.08 if plain else 0.2))
	# Luz subindo do pe do item.
	var middle := area.position.y + area.size.y * 0.4
	var glow := Color(tone, 0.16 if plain else 0.42)
	on.draw_polygon(PackedVector2Array([Vector2(area.position.x, middle), Vector2(area.end.x, middle), area.end, Vector2(area.position.x, area.end.y)]),
			PackedColorArray([Color(tone, 0.0), Color(tone, 0.0), glow, glow]))
	on.draw_rect(area.grow(-1), Color(tone, 0.55 if plain else 1.0), false, 2.0)
	if item.get("corrupted", false):
		_draw_corruption(rect, on)


## Item corrompido: sangue escorrendo de cima, veias nas bordas e moldura vermelha pulsando
## por fora da moldura da raridade. O selo do olho vai por cima de tudo, em _draw_item.
func _draw_corruption(rect: Rect2, on: CanvasItem) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 320.0)
	var blood := Color(0.85, 0.02, 0.1)
	var inner := rect.grow(-3)
	var low := inner.position.y + inner.size.y * 0.65
	on.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x, low), Vector2(inner.position.x, low)]),
			PackedColorArray([Color(blood, 0.62), Color(blood, 0.62), Color(blood, 0.0), Color(blood, 0.0)]))
	# Veias: riscos quebrados em blocos de 2 pixels, saindo das bordas para dentro.
	var vein := Color(1.0, 0.2, 0.25, 0.75 + 0.25 * pulse)
	var count := maxi(int(inner.size.y / 22.0), 3)
	for i in count:
		var left := i % 2 == 0
		var at := Vector2(inner.position.x if left else inner.end.x - 2.0, inner.position.y + inner.size.y * (i + 0.7) / (count + 0.4)).floor()
		for step in 8:
			on.draw_rect(Rect2(at, Vector2(2, 2)), Color(vein, vein.a * (1.0 - step / 10.0)))
			at += Vector2(2.0 if left else -2.0, [0.0, -2.0, 0.0, 2.0, 2.0, 0.0][(step + i) % 6])
	on.draw_rect(rect.grow(-1), Color(blood.lerp(Color(1.0, 0.3, 0.25), pulse), 1.0), false, 2.0)


func _is_divine(item: Dictionary) -> bool:
	return item.quality in ["gema", "reliquia"] and item.grade == Items.DIVINE


## Faiscas em cruz piscando sobre a gema divina.
func _draw_sparkle(color: Color, rect: Rect2, on: CanvasItem) -> void:
	var spots := [Vector2(-0.24, -0.2), Vector2(0.24, 0.02), Vector2(-0.1, 0.24)]
	var time := Time.get_ticks_msec() / 1500.0
	for i in spots.size():
		var phase := fmod(time + i / 3.0, 1.0)
		if phase > 0.5:
			continue
		var strength := sin(phase / 0.5 * PI)
		var at: Vector2 = (rect.get_center() + spots[i] * rect.size.x).round()
		var arm := roundf(2.0 + 4.0 * strength)
		var light := Color(color.lerp(Color.WHITE, 0.75), strength)
		on.draw_rect(Rect2(at - Vector2(arm, 1), Vector2(arm * 2.0, 2)), light)
		on.draw_rect(Rect2(at - Vector2(1, arm), Vector2(2, arm * 2.0)), light)


func _draw_item(item: Dictionary, rect: Rect2, on: CanvasItem = self) -> void:
	var icon := Items.icon(item)
	var area := rect.grow(-4)
	# Gema e pequena: no tamanho do proprio desenho, sem esticar ate encher o espaco.
	if item.quality in ["gema", "reliquia"]:
		area = Rect2((rect.get_center() - icon.get_size() * 0.5).round(), icon.get_size())
	_draw_icon(icon, area, on)
	if _is_divine(item):
		_draw_sparkle(item.color, rect, on)
	elif Items.is_masterpiece(item):
		_draw_sparkle(Color(1.0, 0.7, 0.25), rect, on)
	if item.get("stack", 1) > 1:
		var font := ThemeDB.fallback_font
		var label := str(item.stack)
		var at := rect.end - Vector2(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 5.0, 5.0)
		on.draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		on.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.35))
	_draw_sockets(item, rect, on)
	if item.get("corrupted", false):
		_draw_seal(rect, on)


## Olho no canto de cima do item corrompido, com um halo que pulsa.
func _draw_seal(rect: Rect2, on: CanvasItem) -> void:
	var size := _seal.get_size()
	var at := Vector2(rect.end.x - size.x + 1.0, rect.position.y - 1.0).round()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 320.0)
	on.draw_circle(at + size * 0.5, size.x * (0.56 + 0.12 * pulse), Color(1.0, 0.25, 0.2, 0.45 + 0.35 * pulse))
	on.draw_texture_rect(_seal, Rect2(at, size), false)


func _socket_areas(count: int, rect: Rect2) -> Array:
	var areas: Array = []
	if count <= 0:
		return areas
	# O desenho e o mesmo equipado e na mochila; no espaco estreito os engastes so ficam um pouco menores.
	var columns := 1 if count == 1 else 2
	var largest := 15.0 if rect.size.x < CELL * 1.5 else 18.0
	var rows := ceili(count / float(columns))
	var side := floorf(minf(largest, minf(rect.size.x / columns - 4.0, rect.size.y / rows - 4.0)))
	var step := Vector2(minf(side * 1.9, rect.size.x / columns), minf(side * 2.0, rect.size.y / rows))
	for i in count:
		var row := i / columns
		var in_row := mini(columns, count - row * columns)       # a sobra fica no meio
		var center := (rect.get_center() + Vector2((i % columns - (in_row - 1) * 0.5) * step.x, (row - (rows - 1) * 0.5) * step.y)).round()
		areas.append(Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side))
	return areas


## Engastes espalhados sobre a peca, em colunas alinhadas e centradas (duas, e a sobra no meio).
## Sao pequenos, com folga entre eles, para a peca continuar aparecendo: um disco escuro com aro fino
## de ouro; com pedra, o aro pega a cor dela.
func _draw_sockets(item: Dictionary, rect: Rect2, on: CanvasItem) -> void:
	var count: int = item.sockets
	if count <= 0:
		return
	var areas := _socket_areas(count, rect)
	for i in count:
		var area: Rect2 = areas[i]
		var center := area.get_center()
		var side := area.size.x
		var filled: bool = i < item.fill.size()
		on.draw_circle(center, side * 0.5, Color(0.03, 0.02, 0.03, 0.72))
		_draw_icon(_socket_icon, area.grow(-2), on)
		on.draw_arc(center, side * 0.5, 0.0, TAU, 24, item.fill[i].color if filled else Color(0.93, 0.76, 0.42), 1.5, true)
		if filled:
			_draw_icon(Items.icon(item.fill[i]), area.grow(-2), on)


func _draw_icon(icon: Texture2D, area: Rect2, on: CanvasItem = self, tint := Color.WHITE) -> void:
	var ratio := minf(area.size.x / icon.get_width(), area.size.y / icon.get_height())
	var drawn := icon.get_size() * ratio
	on.draw_texture_rect(icon, Rect2(area.get_center() - drawn * 0.5, drawn), false, tint)


## Previa de um item caido no chao: versao curta da dica (sem titulos de bloco nem explicacoes),
## em letra menor e com o desenho pequeno.
func draw_preview(on: CanvasItem, item: Dictionary, mouse: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var lines := Items.describe(item, equipped, hero.level if hero != null else 0, false,
			hero.class_id if hero != null else "").filter(func(line): return line.size() < 3 or line[2] != Items.HEADER)
	var title := Items.title(item)
	var kind: String = SLOT_NAMES[item.slot] + " · " + item.rarity
	var width := maxf(_width(font, title, 14), _width(font, kind, 11))
	for line in lines:
		width = maxf(width, _width(font, line[0], 12))
	width = maxf(width + 18.0, 150.0)
	var box := Rect2(mouse + Vector2(-width - 12, 12), Vector2(width, 98 + lines.size() * 15))
	if box.position.x < 4:
		box.position.x = mouse.x + 16
	box.position.y = clampf(box.position.y, 4.0, maxf(get_viewport_rect().size.y - box.size.y - 4, 4.0))
	on.draw_rect(box, Color(0.03, 0.025, 0.02, 0.96))
	on.draw_rect(box, Color(item.color, 0.8), false, 1.5)
	var middle := width * 0.5
	_text_on(on, font, box.position + Vector2(middle, 17), title, 14, item.color)
	_text_on(on, font, box.position + Vector2(middle, 32), kind, 11, Color(0.65, 0.6, 0.52))
	var frame := Rect2((box.position + Vector2(middle - 28, 37)).round(), Vector2(56, 50))
	_draw_icon(Items.icon(item), frame, on)
	for i in lines.size():
		_text_on(on, font, box.position + Vector2(middle, 101 + i * 15), lines[i][0], 12, lines[i][1])


func _draw_tooltip(font: Font, item: Dictionary, mouse: Vector2, on: CanvasItem = _top) -> void:
	var lines := Items.describe(item, equipped, hero.level if hero != null else 0, Input.is_key_pressed(KEY_ALT),
			hero.class_id if hero != null else "")
	if shop_open and on == _top:
		if _stock_at(mouse) >= 0:
			lines.append(["Preço: %d de ouro" % Items.shop_price(item), Color(1.0, 0.84, 0.35)])
		else:
			var verb := "Recomprar" if _back_at(mouse) >= 0 else "Vale"
			lines.append(["%s: %d de ouro" % [verb, Items.price(item)], Color(1.0, 0.84, 0.35)])
	var kind: String = SLOT_NAMES[item.slot] + " · " + item.rarity
	if item.name != item.base and item.quality != "magico":
		kind += " · " + item.base
	var shown_name := Items.title(item)
	var width := maxf(_width(font, shown_name, 18), _width(font, kind, 14))
	for line in lines:
		var hint: String = line[2] if line.size() > 2 and line[2] != Items.HEADER else ""
		width = maxf(width, _width(font, line[0], 15) + (_width(font, hint, 12) + 10.0 if hint != "" else 0.0))
	width = maxf(width + 28.0, 240.0)
	var box := Rect2(mouse + Vector2(-width - 14, 14), Vector2(width, 62 + lines.size() * 21))
	if box.position.x < 4:
		box.position.x = mouse.x + 18
	box.position.y = clampf(box.position.y, 4.0, maxf(get_viewport_rect().size.y - box.size.y - 4, 4.0))
	on.draw_rect(box, Color(0.03, 0.025, 0.02, 0.96))
	on.draw_rect(box, Color(item.color, 0.8), false, 1.5)
	var middle := width * 0.5
	_text_on(on, font, box.position + Vector2(middle, 26), shown_name, 18, item.color)
	_text_on(on, font, box.position + Vector2(middle, 50), kind, 14, Color(0.65, 0.6, 0.52))
	for i in lines.size():
		var line: Array = lines[i]
		var at := box.position + Vector2(middle, 72 + i * 21)
		if line.size() < 3:
			_text_on(on, font, at, line[0], 15, line[1])
		elif line[2] == Items.HEADER:
			# Titulo do bloco com um risco de cada lado.
			_text_on(on, font, at, line[0], 12, line[1])
			var half := _width(font, line[0], 12) * 0.5 + 8.0
			var rule := Color(line[1], 0.4)
			on.draw_line(Vector2(box.position.x + 12, at.y - 4), Vector2(at.x - half, at.y - 4), rule, 1.0)
			on.draw_line(Vector2(at.x + half, at.y - 4), Vector2(box.end.x - 12, at.y - 4), rule, 1.0)
		else:
			# O bonus e, ao lado e apagado, para que ele serve.
			var main_width := _width(font, line[0], 15)
			var hint_width := _width(font, line[2], 12)
			var left := at.x - (main_width + 10.0 + hint_width) * 0.5
			_text_on(on, font, Vector2(left + main_width * 0.5, at.y), line[0], 15, line[1])
			_text_on(on, font, Vector2(left + main_width + 10.0 + hint_width * 0.5, at.y), line[2], 12, Color(0.62, 0.58, 0.52))


func _width(font: Font, text: String, size_px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x


## Texto centralizado no ponto.
func _text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	_text_on(self, font, center, text, size_px, color)


func _text_on(on: CanvasItem, font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var position_text := center - Vector2(width * 0.5, 0)
	on.draw_string_outline(font, position_text, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0, 0, 0, color.a))
	on.draw_string(font, position_text, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
