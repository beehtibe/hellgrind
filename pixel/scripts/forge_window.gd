class_name ForgeWindow
extends Control
## A janela da forja, ao lado do inventario: um clique (ou arrastar) num equipamento o poe na bigorna.
## A peca sai do inventario enquanto esta la; volta com um clique, arrastando ou fechando a forja.
## As regras estao em forge.gd.

signal changed                        # a peca ou os materiais mudaram: hora de salvar

const PANEL := Vector2(600, 900)
const STRIKES := [0.16, 0.46, 0.76]    # instantes das tres marteladas
const WORK_TIME := 0.9
const SWING := 0.15                    # o martelo leva isto descendo ate a batida
const HAMMER_SIZE := 1.7               # escala dos quadros do martelo
const HAMMER_HIT := Vector2(65, 100)   # onde a cabeca bate, no quadro do martelo
const IMPACT_TIME := 0.36
const IMPACT_SIZE := 1.5
const IMPACT_BIG := 2.4                # a ultima martelada
const REVEAL := 0.13                   # cada afixo novo aparece este tanto depois do anterior
const GOLD := Color(0.95, 0.78, 0.45)
const FADED := Color(0.68, 0.6, 0.49)
const RED := Color(1.0, 0.42, 0.35)
const BRONZE := Color(0.55, 0.38, 0.22)
const FATE := "orbe_destino"           # a moeda que troca um afixo
const HAMMER := Rect2(100, 180, 100, 100)   # o martelinho de desmanchar
## Cor de cada tier, do T1 ao T5.
const TIER_COLORS := [Color(1.0, 0.5, 0.12), Color(0.85, 0.45, 1.0), Color(0.35, 0.65, 1.0), Color(0.4, 0.9, 0.5), Color(0.72, 0.7, 0.66)]

var inventory: Inventory
var hero: Hero

var _background: Texture2D = load("res://assets/ui/forja.png")
var _art := {}
var _sound := AudioStreamPlayer.new()
var _selected: Dictionary:            # a peca na bigorna (quem guarda e o inventario)
	get:
		return inventory.anvil
var _shown: Dictionary = {}           # a ultima peca vista, para perceber a troca
var _opened_bag := false              # a mochila estava fechada quando a forja abriu
var _from_anvil := false              # o que esta no mouse acabou de sair da bigorna
var _press := Vector2.ZERO
var _risky := ""                      # T1 que pediu o segundo clique para ser trocado
var _tip := ""                        # explicacao do botao sob o mouse
var _picks: Array = ["", ""]          # afixos escolhidos para a obra-prima ("" = sorteado)
var _picking := -1                    # qual escolha esta com a lista aberta (-1 = nenhuma)
var _locks: Array = []
var _buttons: Array = []              # [retangulo, acao]
var _confirm := false                 # desmanchar pede um segundo clique
var _message := ""
var _message_color := GOLD
var _message_time := 0.0
var _hint := ""                       # explicacao do que esta sob o mouse
var _front := Control.new()           # os avisos, por cima da janela e da barra de habilidades
var _work := -1.0                     # segundos desde que o martelo comecou (-1 = parado)
var _done := Callable()               # o que acontece na ultima martelada
var _struck := 0
var _reveal := 99.0                   # segundos desde que os afixos novos comecaram a aparecer
var _revealing: Array = []            # afixos que estao sendo revelados
var _sparks: Array = []               # {"at", "speed", "life", "color"}
var _flash := 0.0
var _anvil := Vector2.ZERO            # onde fica o desenho da peca escolhida
## A animacao das marteladas (arte do ChatGPT: ferramentas/recortar_forja.py).
var _hammer_frames: Array = []
var _impact_frames: Array = []
var _impacts: Array = []              # [segundos desde a batida, tamanho]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/engaste.wav")
	add_child(_sound)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.z_index = 8
	_front.draw.connect(_draw_front)
	add_child(_front)
	for i in 6:
		_hammer_frames.append(load("res://assets/ui/forja_anim/martelo_%d.png" % i))
		_impact_frames.append(load("res://assets/ui/forja_anim/impacto_%d.png" % i))
	visible = false


func open() -> void:
	if not visible:
		_opened_bag = not inventory.visible
	visible = true
	inventory.visible = true
	inventory.forge_pick = inventory.put_on_anvil
	_from_anvil = false
	_message_time = 0.0
	_confirm = false
	_picking = -1
	_work = -1.0
	_sparks.clear()
	_reveal = 99.0


func close() -> void:
	# Fechada, nao ha o que desfazer.
	if not visible:
		return
	# Fechar no meio das marteladas nao perde o que ja foi pago.
	if _work >= 0.0 and _done.is_valid():
		_done.call()
	_work = -1.0
	_done = Callable()
	visible = false
	inventory.forge_pick = Callable()
	inventory.hammer = false
	if not inventory.anvil.is_empty():
		inventory.clear_anvil()
		changed.emit()
	# Se foi a forja que abriu a mochila, ela fecha junto.
	if _opened_bag and inventory.visible:
		inventory.toggle()


func panel_rect() -> Rect2:
	return Rect2(Vector2(0, (get_viewport_rect().size.y - PANEL.y) * 0.5), PANEL)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


func _icon(name: String) -> Texture2D:
	if not _art.has(name):
		_art[name] = load("res://assets/ui/icones/%s.png" % name)
	return _art[name]


# ------------------------------------------------------------------------ entrada

func _anvil_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(244, 172), Vector2(112, 130))


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton:
		return
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	if not is_over(event.position):
		if left and not event.pressed:
			_from_anvil = false          # soltou fora: o inventario resolve
		return
	get_viewport().set_input_as_handled()
	if _work >= 0.0:
		return
	var on_hammer := Rect2(panel_rect().position + HAMMER.position, HAMMER.size).has_point(event.position)
	if inventory.hammer:
		# Clicar na forja guarda o martelinho; fora do botao dele, o clique segue normal.
		if not event.pressed:
			return
		inventory.hammer = false
		if on_hammer or not left:
			return
	elif on_hammer and event.pressed and left and inventory.held.is_empty():
		inventory.take_hammer(event.position)
		return
	if not inventory.held.is_empty():
		if not left:
			return
		if _from_anvil and not event.pressed and event.position.distance_to(_press) <= 8.0:
			inventory.return_held()      # clique parado na peca: volta para o inventario
			changed.emit()
		elif Forge.is_gear(inventory.held):
			inventory.put_on_anvil()
			changed.emit()
		else:
			_say("Só equipamento vai para a bigorna", RED)
		_from_anvil = false
		return
	if not event.pressed or not left:
		return
	if not _selected.is_empty() and _anvil_rect().has_point(event.position):
		_from_anvil = true
		_press = event.position
		_confirm = false
		inventory.drag_from_anvil(event.position)
		return
	for button in _buttons:
		if button[0].has_point(event.position):
			button[1].call()
			return


func _say(text: String, color := GOLD) -> void:
	_message = text
	_message_color = color
	_message_time = 3.5


## Confere o custo, paga e comeca as marteladas; o efeito sai na ultima.
func _start(cost: Dictionary, done: Callable) -> void:
	if not Forge.affords(inventory, cost):
		_say("Falta material: " + _cost_text(cost), RED)
		return
	Forge.pay(inventory, cost)
	_confirm = false
	_done = done
	_work = 0.0
	_struck = 0


func _master() -> void:
	var item := _selected
	var why := Forge.why_not_master(item)
	if why != "":
		_say(why, RED)
		return
	var locked := _locks.duplicate()
	var picked := _picked()
	_picking = -1
	_start(Forge.master_cost(locked.size()), func():
		Forge.master(item, picked, locked)
		var kept := Forge.kept(item, locked)
		_revealing = Forge.affixes_of(item).filter(func(id): return id not in kept)
		_reveal = 0.0
		var best := Forge.affixes_of(item).filter(func(id): return int(item.tiers[id]) == 1).size()
		_say("Obra-prima forjada!" + (" %d afixo%s T1!" % [best, "s" if best > 1 else ""] if best > 0 else ""), TIER_COLORS[0] if best > 0 else GOLD)
		changed.emit())


func _temper() -> void:
	var item := _selected
	var why := Forge.why_not_temper(item)
	if why != "":
		_say(why, RED)
		return
	_start(Forge.temper_cost(item), func():
		Forge.temper(item)
		_say("Têmpera máxima: a peça brilha!" if Items.is_masterpiece(item) else "Têmpera +%d" % item.temper)
		changed.emit())


func _improve(id: String) -> void:
	var item := _selected
	var why := Forge.why_not_improve(item)
	if why != "":
		_say(why, RED)
		return
	if Forge.is_perfect(item, id):
		_say("Este afixo já está perfeito")
		return
	var before := int(item.tiers[id])
	_start(Forge.affix_cost(item, id), func():
		Forge.improve(item, id)
		_revealing = [id]
		_reveal = 0.0
		var left := Forge.improves_left(item)
		_say(("Subiu para T%d!" % item.tiers[id] if int(item.tiers[id]) < before else "Valor polido") + "  ·  restam %d ajuste%s" % [left, "" if left == 1 else "s"])
		changed.emit())


## Orbe do Destino num afixo. Trocar um T1 pede um segundo clique.
func _reroll(id: String) -> void:
	var item := _selected
	var why := Forge.why_not_reroll(item)
	if why == "" and id == Forge.sealed_of(item):
		why = "Este afixo está selado: o destino não o troca"
	if why == "" and inventory.count_orbs(FATE) == 0:
		why = "Falta um Orbe do Destino na mochila ou no baú"
	if why == "" and Forge.reroll_pool(item, id).is_empty():
		why = "Não há outro afixo que caiba aqui"
	if why != "":
		_say(why, RED)
		return
	if int(item.tiers[id]) == 1 and _risky != id:
		_risky = id
		_say("Este afixo é T1: clique de novo para trocar", RED)
		return
	_risky = ""
	inventory.spend_orb(FATE)
	_start({"po": 0, "nucleo": 0, "ouro": 0}, func():
		var new_id := Forge.reroll(item, id)
		_locks.erase(id)
		_revealing = [new_id]
		_reveal = 0.0
		_say("O destino trocou o afixo: T%d" % item.tiers[new_id], TIER_COLORS[int(item.tiers[new_id]) - 1])
		changed.emit())


func _toggle_lock(id: String) -> void:
	if id == Forge.sealed_of(_selected):
		_say("Este afixo está selado: ele já fica na obra-prima")
		return
	if id in _locks:
		_locks.erase(id)
	elif _locks.size() >= Forge.MAX_LOCKS:
		_say("No máximo %d afixos travados" % Forge.MAX_LOCKS, RED)
	else:
		# Travar um afixo que estava escolhido libera a escolha.
		var slot := _picks.find(id)
		if slot >= 0:
			_picks[slot] = ""
		if Forge.fits_sides(Forge.kept(_selected, _locks) + _picked() + [id]):
			_locks.append(id)
		else:
			_say("Não cabe junto com os escolhidos", RED)


func _picked() -> Array:
	return _picks.filter(func(id): return id != "")


## Clicar de novo no que ja estava escolhido volta para o sorteio.
func _pick(id: String) -> void:
	_picks[_picking] = "" if _picks[_picking] == id else id
	_picking = -1


func _dismantle() -> void:
	if _selected.is_empty():
		return
	if inventory.anvil_from.has("slot"):
		_say("Peça que estava vestida: guarde na mochila antes", RED)
		return
	# So peca valiosa pede o segundo clique.
	if inventory.precious(_selected) and not _confirm:
		_confirm = true
		_say("Clique de novo para destruir %s" % Items.title(_selected), RED)
		return
	_confirm = false
	var item := _selected
	var dust := Forge.dust_from(item)
	inventory.anvil = {}
	inventory.anvil_from = {}
	inventory.recycle(item)
	_burst(_anvil, Color(1.0, 0.6, 0.2), 34)
	_sound.pitch_scale = 0.7
	_sound.play()
	_say("+%d de pó de forja" % dust)
	changed.emit()


# ------------------------------------------------------------------------ tempo

func _process(delta: float) -> void:
	if not visible:
		return
	_message_time -= delta
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_reveal += delta
	if _work >= 0.0:
		_work += delta
		while _struck < STRIKES.size() and _work >= STRIKES[_struck]:
			_struck += 1
			var last := _struck == STRIKES.size()
			_burst(_anvil + Vector2(0, 14), Color(1.0, 0.72, 0.25), 46 if last else 20)
			_impacts.append([0.0, IMPACT_BIG if last else IMPACT_SIZE])
			_flash = 1.0 if last else 0.45
			_sound.pitch_scale = 1.15 if last else 0.75 + 0.1 * _struck
			_sound.play()
		if _work >= WORK_TIME:
			_work = -1.0
			var done := _done
			_done = Callable()
			done.call()
	for impact in _impacts:
		impact[0] += delta
	_impacts = _impacts.filter(func(impact): return impact[0] < IMPACT_TIME)
	for spark in _sparks:
		spark.life -= delta
		spark.speed.y += 520.0 * delta
		spark.at += spark.speed * delta
	_sparks = _sparks.filter(func(s): return s.life > 0.0)
	# Outra peca (ou nenhuma) na bigorna: esquece cadeados e confirmacoes da anterior.
	if not is_same(_shown, _selected):
		_shown = _selected
		_locks.clear()
		_picks = ["", ""]
		_picking = -1
		_reveal = 99.0
		_confirm = false
		_risky = ""
	queue_redraw()
	_front.queue_redraw()


func _burst(at: Vector2, color: Color, count: int) -> void:
	for i in count:
		var angle := randf_range(-PI, 0.0)
		_sparks.append({"at": at, "speed": Vector2(cos(angle), sin(angle)) * randf_range(60.0, 260.0), "life": randf_range(0.25, 0.7),
				"color": color.lerp(Color.WHITE, randf() * 0.6)})


# ----------------------------------------------------------------------- desenho

func _draw() -> void:
	_buttons.clear()
	var o := panel_rect().position
	var font := ThemeDB.fallback_font
	var mouse := get_viewport().get_mouse_position()
	draw_texture_rect(_background, panel_rect(), false)
	_center(font, o + Vector2(300, 126), "FORJA", 24, GOLD)
	_resources(font, o + Vector2(300, 152))
	var hint := ""
	_tip = ""
	_draw_hammer(font, o, mouse)
	_draw_card(font, o, mouse)
	if not _selected.is_empty():
		_draw_temper(font, o, mouse)
		if _picking >= 0 and Forge.why_not_master(_selected) == "":
			_draw_choices(font, o, mouse)
		else:
			_draw_affixes(font, o, mouse)
		hint = _draw_picks(font, o, mouse)
		_draw_actions(font, o, mouse)
		if _anvil_rect().has_point(mouse):
			hint = "Clique ou arraste para devolver ao inventário"
		if _tip != "":
			hint = _tip
	if Rect2(o + HAMMER.position, HAMMER.size).has_point(mouse):
		hint = "Desmancha: pó e fragmentos (mais com engaste). Pedras presas se perdem"
	_hint = hint if is_over(mouse) else ""
	for spark in _sparks:
		var side := 4.0 if spark.life > 0.3 else 2.0
		draw_rect(Rect2(spark.at.round(), Vector2(side, side)), Color(spark.color, minf(spark.life * 3.0, 1.0)))


func _resources(font: Font, at: Vector2) -> void:
	var parts := [[_icon("forja_po"), str(inventory.dust), Color(1.0, 0.7, 0.3)], [_icon("forja_nucleo"), str(inventory.count_cores()), Color(1.0, 0.45, 0.3)],
			[_icon("ouro"), Inventory.thousands(inventory.gold), Color(1.0, 0.85, 0.35)]]
	if Items.fate_ready():
		parts.append([_icon(FATE), str(inventory.count_orbs(FATE)), Color(0.8, 0.65, 1.0)])
	var x := at.x - 50.0 * parts.size()
	for part in parts:
		_picture(part[0], Rect2(x, at.y - 14, 26, 26))
		_left(font, Vector2(x + 32, at.y + 5), part[1], 17, part[2])
		x += 104.0


## Resultado das acoes no alto da janela; explicacoes junto do mouse.
func _draw_front() -> void:
	var top := panel_rect().position + Vector2(300, 62)
	if _message_time > 0.0:
		Inventory.banner(_front, _message, top, _message_color)
	elif inventory.hammer:
		Inventory.banner(_front, "Clique nas peças para desmanchar  ·  botão direito guarda", top, GOLD, 16)
	if _hint != "" and not inventory.hammer and inventory.held.is_empty():
		Inventory.banner(_front, _hint, get_viewport().get_mouse_position() + Vector2(0, -34), Color.WHITE, 15)


## O botao do martelinho e, do outro lado da bigorna, quanto falta para o proximo Orbe de Engaste.
func _draw_hammer(font: Font, o: Vector2, mouse: Vector2) -> void:
	var box := Rect2(o + HAMMER.position, HAMMER.size)
	var lit := box.has_point(mouse) or inventory.hammer
	draw_rect(box, Color(0.26, 0.13, 0.05, 0.95) if lit else Color(0.09, 0.06, 0.045, 0.92))
	draw_rect(box, Color(1.0, 0.7, 0.2) if lit else BRONZE, false, 2.0)
	if not inventory.hammer:
		_picture(_icon("forja_martelo"), Rect2(box.position + Vector2(18, 8), Vector2(64, 64)))
	_center(font, box.position + Vector2(50, 90), "DESMANCHAR", 12, GOLD)
	var gauge := Rect2(o + Vector2(400, 180), HAMMER.size)
	draw_rect(gauge, Color(0.09, 0.06, 0.045, 0.92))
	draw_rect(gauge, BRONZE, false, 2.0)
	_picture(_icon("fragmento_engaste"), Rect2(gauge.position + Vector2(26, 8), Vector2(48, 48)))
	_center(font, gauge.position + Vector2(50, 74), "%d / %d" % [inventory.count_shards(), Items.SHARD_COST], 16, Color(0.45, 0.95, 0.85))
	_center(font, gauge.position + Vector2(50, 92), "p/ 1 orbe", 12, FADED)


## A bigorna: o espaco da peca escolhida, com o nome e os numeros dela embaixo.
func _draw_card(font: Font, o: Vector2, mouse: Vector2) -> void:
	var item := _selected
	var frame := _anvil_rect()
	_anvil = frame.get_center()
	draw_rect(frame, Color(0, 0, 0, 0.65))
	if item.is_empty():
		var waiting := not inventory.held.is_empty() and frame.has_point(mouse)
		draw_rect(frame, Color(1.0, 0.6, 0.2) if waiting else BRONZE, false, 2.0)
		_picture(_icon("forja_martelo"), frame.grow(-26), Color(1, 1, 1, 0.22))
		_center(font, o + Vector2(300, 344), "Clique num item do inventário", 18, GOLD)
		_center(font, o + Vector2(300, 370), "ou arraste-o até a bigorna", 15, FADED)
		return
	var shake := Vector2.ZERO
	if _work >= 0.0:
		for at in STRIKES:
			if _work >= at and _work < at + 0.1:
				shake = Vector2(randf_range(-3, 3), randf_range(0, 4))
	draw_rect(frame, Color(item.color, 0.2))
	var icon := Items.icon(item)
	var zoom := minf(floorf(minf(100.0 / icon.get_width(), 118.0 / icon.get_height())), 3.0)
	var drawn := icon.get_size() * maxf(zoom, 1.0)
	draw_texture_rect(icon, Rect2((_anvil - drawn * 0.5 + shake).round(), drawn), false)
	if _flash > 0.0:
		draw_rect(frame, Color(1.0, 0.75, 0.35, _flash * 0.55))
	if Items.is_masterpiece(item):
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		draw_rect(frame.grow(2), Color(1.0, 0.7, 0.2, 0.35 + 0.5 * pulse), false, 3.0)
	draw_rect(frame, Color(item.color, 0.8), false, 1.5)
	# O martelo desce em cada batida e a peca explode em faiscas.
	var hit := _anvil + Vector2(0, 12)
	if _work >= 0.0:
		var frame_index := 0
		for at: float in STRIKES:
			if _work >= at - SWING and _work < at:
				frame_index = clampi(int((_work - at + SWING) / SWING * 4.0), 0, 3)
			elif _work >= at and _work < at + 0.05:
				frame_index = 4
			elif _work >= at + 0.05 and _work < at + 0.13:
				frame_index = 5
		var hammer: Texture2D = _hammer_frames[frame_index]
		draw_texture_rect(hammer, Rect2((hit - HAMMER_HIT * HAMMER_SIZE).round(), hammer.get_size() * HAMMER_SIZE), false)
	for impact in _impacts:
		var picture: Texture2D = _impact_frames[mini(int(impact[0] / IMPACT_TIME * 6.0), 5)]
		var size: Vector2 = picture.get_size() * impact[1]
		draw_texture_rect(picture, Rect2((hit - Vector2(size.x * 0.5, size.y * 0.8)).round(), size), false)
	_center(font, o + Vector2(300, 322), Items.title(item), 18, item.color)
	_center(font, o + Vector2(300, 341), "%s · %s%s" % [item.rarity, item.base, "  ·  obra-prima" if Forge.is_forged(item) else ""], 13,
			GOLD if Forge.is_forged(item) else FADED)
	var values: Array = []
	if item.defense > 0 and Forge.is_armor(item):
		values.append("Armadura %d" % Items.tempered(item, item.defense))
	if item.get("es", 0) > 0:
		values.append("Escudo de energia %d" % Items.tempered(item, item.es))
	_center(font, o + Vector2(300, 364), "  ·  ".join(values), 16, Color.WHITE)
	if Forge.takes_affixes(item):
		var info := "Nível do item %d  ·  teto T%d" % [item.get("ilvl", 1), Forge.ceiling_of(item)]
		if not Forge.affixes_of(item).is_empty():
			info += "  ·  ajustes restantes %d de %d" % [maxi(Forge.improves_left(item), 0), Forge.MAX_IMPROVES]
			if Items.fate_ready() and item.quality != "unico":
				info += "  ·  orbe já usado" if item.get("rerolled", false) else "  ·  1 orbe disponível"
		_center(font, o + Vector2(300, 385), info, 12, TIER_COLORS[Forge.ceiling_of(item) - 1])


func _draw_temper(font: Font, o: Vector2, mouse: Vector2) -> void:
	var temper: int = _selected.get("temper", 0)
	_left(font, o + Vector2(84, 419), "TÊMPERA", 13, FADED)
	for i in Forge.MAX_TEMPER:
		var pip := Rect2(o + Vector2(150 + i * 15, 407), Vector2(12, 16))
		var hot := Color(1.0, 0.35, 0.1).lerp(Color(1.0, 0.85, 0.3), i / 9.0)
		draw_rect(pip, hot if i < temper else Color(0, 0, 0, 0.6))
		draw_rect(pip, Color(BRONZE, 0.7), false, 1.0)
	if Forge.why_not_temper(_selected) == "":
		var cost := Forge.temper_cost(_selected)
		_button(font, Rect2(o + Vector2(308, 401), Vector2(208, 28)), "+%d  ·  %s" % [temper + 1, _cost_text(cost)], mouse, Forge.affords(inventory, cost), _temper, 12)
	else:
		_left(font, o + Vector2(312, 420), Forge.why_not_temper(_selected), 12, FADED)


func _draw_affixes(font: Font, o: Vector2, mouse: Vector2) -> void:
	var item := _selected
	var ids := Forge.affixes_of(item)
	var shown := 0
	# Um raro exaltado pode ter 7 afixos: as linhas se apertam.
	var step := 32 if ids.size() <= 6 else 29
	for k in maxi(6, ids.size()):
		var row := Rect2(o + Vector2(84, 440 + k * step), Vector2(432, step - 2))
		draw_rect(row, Color(0, 0, 0, 0.42))
		if k >= ids.size():
			draw_rect(row, Color(BRONZE, 0.25), false, 1.0)
			continue
		var id: String = ids[k]
		var tier := int(item.tiers[id])
		var color: Color = TIER_COLORS[tier - 1]
		var delay := _revealing.find(id) * REVEAL
		var fresh := _reveal < 2.0 and id in _revealing
		if fresh and _reveal < delay:
			continue
		shown += 1
		if fresh and _reveal < delay + 0.35:
			var glow := 1.0 - (_reveal - delay) / 0.35
			draw_rect(row.grow(2.0 * glow), Color(color, 0.6 * glow))
		draw_rect(row, Color(color, 0.45), false, 1.0)
		var lock := Rect2(row.position + Vector2(3, 2), Vector2(26, 26))
		var locked := id in _locks
		var sealed := id == Forge.sealed_of(item)
		# O afixo selado mostra o cadeado fechado sempre; os outros, so antes da obra-prima.
		if sealed:
			_picture(_icon("forja_trancado"), lock, Items.QUALITIES.orbe_selo.color)
			if lock.has_point(mouse):
				_tip = "Selado pelo Orbe do Selo: fica na peça para sempre"
		elif Forge.why_not_master(item) == "":
			_picture(_icon("forja_trancado" if locked else "forja_aberto"), lock, Color.WHITE if locked or lock.has_point(mouse) else Color(1, 1, 1, 0.4))
			_buttons.append([lock, func(): _toggle_lock(id)])
		_left(font, row.position + Vector2(38, 20), "T%d" % tier, 14, color)
		var text: String = Items.MOD_TEXT[id] % item.mods[id]
		var span: Array = Items.TIERS[id][tier - 1]
		_left(font, row.position + Vector2(66, 20), text, 13, Color.WHITE)
		# A faixa do tier so aparece quando cabe antes do botao.
		var after := 72.0 + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var range_text := "(%d–%d)" % [span[0], span[1]]
		if after + font.get_string_size(range_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x < 306.0:
			_left(font, row.position + Vector2(after, 20), range_text, 11, FADED)
		if Items.fate_ready() and Forge.why_not_reroll(item) == "" and not sealed:
			var dice := Rect2(row.position + Vector2(310, 2), Vector2(28, 26))
			var has_orb := inventory.count_orbs(FATE) > 0
			_button(font, dice, "", mouse, has_orb, func(): _reroll(id))
			_picture(_icon(FATE), dice.grow(-2), Color.WHITE if has_orb else Color(1, 1, 1, 0.3))
			if dice.has_point(mouse):
				_tip = "Roletar este afixo: só 1 Orbe do Destino por peça"
		var button := Rect2(row.position + Vector2(342, 3), Vector2(88, 24))
		if Forge.is_perfect(item, id):
			_center(font, button.get_center() + Vector2(0, 5), "PERFEITO", 13, color)
		elif Forge.why_not_improve(item) == "":
			var cost := Forge.affix_cost(item, id)
			var label := "polir %d" % cost.po if tier <= Forge.ceiling_of(item) else "▲ T%d  %d%s" % [tier - 1, cost.po, " +N" if cost.nucleo > 0 else ""]
			_button(font, button, label, mouse, Forge.affords(inventory, cost), func(): _improve(id), 12)
	if ids.is_empty():
		_center(font, o + Vector2(300, 540), "Sem afixos forjáveis: faça uma obra-prima" if Forge.why_not_master(item) == "" else "Os bônus desta peça são fixos", 14, FADED)


## A lista de afixos, no lugar das linhas, para a escolha aberta.
func _draw_choices(font: Font, o: Vector2, mouse: Vector2) -> void:
	var other: String = _picks[1 - _picking]
	var taken: Array = Forge.kept(_selected, _locks) + ([other] if other != "" else [])
	var k := 0
	for id: String in Forge.choices(_selected, taken):
		var box := Rect2(o + Vector2(84 + (k % 3) * 145, 440 + (k / 3) * 28), Vector2(142, 26))
		var picked: bool = _picks[_picking] == id
		_button(font, box, Forge.SHORT[id], mouse, true, func(): _pick(id), 12, Color.WHITE if picked else GOLD)
		if picked:
			draw_rect(box, Color(1.0, 0.7, 0.2), false, 2.5)
		k += 1


## As duas escolhas da obra-prima. Devolve a explicacao do que esta sob o mouse.
func _draw_picks(font: Font, o: Vector2, mouse: Vector2) -> String:
	if Forge.why_not_master(_selected) != "":
		return ""
	var hint := ""
	for i in Forge.MAX_PICKS:
		var box := Rect2(o + Vector2(84 + i * 219, 650), Vector2(213, 60))
		var id: String = _picks[i]
		_button(font, box, "", mouse, true, func(): _picking = -1 if _picking == i else i)
		if _picking == i:
			draw_rect(box, Color(1.0, 0.7, 0.2), false, 2.5)
		_center(font, box.position + Vector2(106, 22), "AFIXO GARANTIDO %d" % (i + 1), 12, FADED)
		_center(font, box.position + Vector2(106, 45), Forge.SHORT[id] if id != "" else "+ escolher", 15, Color.WHITE if id != "" else GOLD)
		if box.has_point(mouse):
			hint = "Para tirar, abra e clique de novo no afixo marcado" if id != "" else "Escolha até %d afixos; o resto e os tiers são sorteados" % Forge.MAX_PICKS
	return hint


func _draw_actions(font: Font, o: Vector2, mouse: Vector2) -> void:
	var why := Forge.why_not_master(_selected)
	var main := Rect2(o + Vector2(84, 723), Vector2(432, 46))
	if why == "":
		var cost := Forge.master_cost(_locks.size())
		var can := Forge.affords(inventory, cost)
		_button(font, main, "", mouse, can, _master)
		_center(font, main.position + Vector2(216, 21), "FORJAR OBRA-PRIMA  ·  UMA VEZ SÓ", 17, Color(1.0, 0.85, 0.45) if can else FADED)
		_center(font, main.position + Vector2(216, 39), _cost_text(cost), 12, Color.WHITE if can else RED)
	else:
		draw_rect(main, Color(0, 0, 0, 0.4))
		_center(font, main.get_center() + Vector2(0, 5), why, 14, FADED)
	if not inventory.anvil_from.has("slot"):
		var label := "CONFIRMAR: DESTRUIR" if _confirm else "Desmanchar  ·  +%d pó" % Forge.dust_from(_selected)
		_button(font, Rect2(o + Vector2(190, 774), Vector2(220, 26)), label, mouse, true, _dismantle, 13, RED if _confirm else GOLD)


func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	if cost.po > 0:
		parts.append("%d pó" % cost.po)
	if cost.nucleo > 0:
		parts.append("%d núcleo%s" % [cost.nucleo, "s" if cost.nucleo > 1 else ""])
	if cost.ouro > 0:
		parts.append("%d ouro" % cost.ouro)
	return ", ".join(parts)


func _button(font: Font, rect: Rect2, text: String, mouse: Vector2, enabled: bool, action: Callable, size_px := 14, color := GOLD) -> void:
	var over := rect.has_point(mouse) and _work < 0.0
	draw_rect(rect, Color(0.26, 0.13, 0.05, 0.95) if over and enabled else Color(0.09, 0.06, 0.045, 0.92))
	draw_rect(rect, Color(1.0, 0.6, 0.2) if enabled and over else (BRONZE if enabled else Color(0.3, 0.26, 0.22)), false, 2.0)
	if text != "":
		_center(font, rect.get_center() + Vector2(0, size_px * 0.36), text, size_px, color if enabled else FADED)
	_buttons.append([rect, action])


func _picture(texture: Texture2D, area: Rect2, tint := Color.WHITE) -> void:
	var ratio := minf(area.size.x / texture.get_width(), area.size.y / texture.get_height())
	var drawn := texture.get_size() * ratio
	draw_texture_rect(texture, Rect2((area.get_center() - drawn * 0.5).round(), drawn), false, tint)


func _left(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _center(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_left(font, at - Vector2(width * 0.5, 0), text, size_px, color)
