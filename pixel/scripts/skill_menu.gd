class_name SkillMenu
extends Control
## Arvore de habilidades (tecla T): duas colunas de nodos ligados, liberados por nivel.

const PANEL := Vector2(980, 776)
const TREE := Vector2(462, 640)
const TREE_X := [20.0, 498.0]
const TREE_Y := 74.0
const COLUMN_X := [92.0, 189.0, 286.0, 383.0]   # centro de cada coluna dentro da arvore (a quarta tem as habilidades novas)
const FIRST_ROW := 98.0
const ROW := 114.0
const NODE := 62.0
const RESET := Rect2(784, 728, 170, 30)
const ASC_BUTTON := Rect2(598, 728, 170, 30)
const ASC_ROW := 124.0
const ASC_TOP := 92.0
const ASC_CARD := Vector2(100, 112)
const ASC_FIRST := 330.0
const ASC_COLOR := Color(0.55, 0.85, 1.0)

var asc_view := false            # mostrando a ascensao no lugar das arvores

var hero: Hero
var hotbar: Hotbar


var _upgrade_sound := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# Lido direto do wav, como os sons de queda (loot.gd).
	_upgrade_sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/habilidade.wav")
	_upgrade_sound.max_polyphony = 3
	add_child(_upgrade_sound)


func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(Vector2((view.x - PANEL.x) * 0.5, maxf((view.y - 900.0) * 0.5, 0.0) + 6.0), PANEL)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


## Habilidade sob o mouse, para atribuir a uma tecla ou mostrar a descricao.
func hovered() -> String:
	if asc_view:
		return ""
	var local := get_viewport().get_mouse_position() - panel_rect().position
	var trees: Array = Skills.CLASSES[hero.class_id]
	for t in trees.size():
		for id in trees[t].skills:
			if _node_rect(t, id).has_point(local):
				return id
	return ""


## Habilidade cujo "+" esta sob o mouse ("" = nenhum).
func _hovered_plus() -> String:
	var local := get_viewport().get_mouse_position() - panel_rect().position
	var trees: Array = Skills.CLASSES[hero.class_id]
	for t in trees.size():
		for id in trees[t].skills:
			if hero.can_upgrade(id) and _plus_rect(t, id).grow(3).has_point(local):
				return id
	return ""


func _node_rect(tree: int, id: String) -> Rect2:
	var cell: Vector2i = Skills.INFO[id].cell
	var center := Vector2(TREE_X[tree] + COLUMN_X[cell.x], TREE_Y + FIRST_ROW + cell.y * ROW)
	return Rect2(center - Vector2(NODE, NODE) * 0.5, Vector2(NODE, NODE))


func _plus_rect(tree: int, id: String) -> Rect2:
	var node := _node_rect(tree, id)
	return Rect2(node.position + Vector2(NODE + 4.0, -2.0), Vector2(24, 24))


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed or not is_over(event.position):
		return
	if hotbar.picker >= 0 and hotbar.is_over(event.position):
		return      # a lista da barra fica por cima da arvore
	var spot: Vector2 = event.position - panel_rect().position
	if event.button_index == MOUSE_BUTTON_LEFT and (asc_view or ASC_BUTTON.has_point(spot)):
		if ASC_BUTTON.has_point(spot):
			asc_view = not asc_view
		else:
			var picked := _asc_card_at(spot)
			if picked != "" and hero.asc_buy(picked):
				_upgrade_sound.play()
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position - panel_rect().position
		var trees: Array = Skills.CLASSES[hero.class_id]
		for t in trees.size():
			for id in trees[t].skills:
				if _plus_rect(t, id).grow(3).has_point(local):
					if hero.can_upgrade(id):
						hero.upgrade(id)
						_upgrade_sound.play()
				elif _node_rect(t, id).has_point(local) and Skills.INFO[id].kind == "ativa" and hero.level_of(id) > 0:
					hotbar.hold(id, -1, event.position)      # arrastar ate a barra
		if RESET.has_point(local):
			hero.reset_skills()
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var origin := panel_rect().position
	var local := get_viewport().get_mouse_position() - origin
	var font := ThemeDB.fallback_font
	var title := Color(0.93, 0.8, 0.5)
	var faded := Color(0.66, 0.58, 0.46)
	var bronze := Color(0.45, 0.32, 0.18)

	draw_rect(panel_rect(), Color(0.045, 0.036, 0.034, 0.98))
	draw_rect(panel_rect(), bronze, false, 3.0)
	draw_rect(panel_rect().grow(-6), Color(bronze, 0.4), false, 1.0)
	_center(font, origin + Vector2(490, 34), "HABILIDADES DO " + Skills.CLASS_NAMES[hero.class_id].to_upper(), 22, title)
	_center(font, origin + Vector2(490, 60), "Nível %d   ·   experiência %d / %d   ·   pontos: %d" % [hero.level, hero.xp, hero.xp_needed(), hero.points], 16, Color.WHITE)
	var asc_button := ASC_BUTTON
	asc_button.position += origin
	var asc_lit := ASC_BUTTON.has_point(local) or asc_view
	draw_rect(asc_button, Color(0.08, 0.2, 0.3) if asc_lit else Color(0.05, 0.08, 0.11))
	draw_rect(asc_button, ASC_COLOR, false, 1.5)
	var free := hero.asc_points()
	_center(font, asc_button.get_center() + Vector2(0, 5), ("◄ ÁRVORE" if asc_view else "ASCENSÃO") + ("  (%d)" % free if free > 0 else ""), 14, ASC_COLOR if not asc_view else Color.WHITE)
	if asc_view:
		_draw_ascension(font, origin, local)
		return

	var trees: Array = Skills.CLASSES[hero.class_id]
	for t in trees.size():
		var area := Rect2(origin + Vector2(TREE_X[t], TREE_Y), TREE)
		draw_rect(area, Color(0.02, 0.016, 0.016, 0.95))
		draw_rect(area, Color(bronze, 0.6), false, 1.5)
		var plate := Rect2(area.position + Vector2(70, 8), Vector2(TREE.x - 140, 32))
		draw_rect(plate, Color(0.1, 0.075, 0.06))
		draw_rect(plate, bronze, false, 2.0)
		_center(font, plate.get_center() + Vector2(0, 7), trees[t].name, 19, title)
		for row in Skills.ROW_LEVELS.size():
			var y := FIRST_ROW + row * ROW
			var open: bool = hero.level >= Skills.ROW_LEVELS[row]
			_left(font, area.position + Vector2(8, y + 5), "Nv %d" % Skills.ROW_LEVELS[row], 13, title if open else Color(0.45, 0.25, 0.2))
		# Ligacoes primeiro, para ficarem atras dos nodos.
		for id in trees[t].skills:
			var need: String = Skills.INFO[id].need
			if need == "":
				continue
			var from := _node_rect(t, need)
			var to := _node_rect(t, id)
			var lit := hero.level_of(need) > 0
			draw_line(origin + from.get_center() + Vector2(0, NODE * 0.5), origin + to.get_center() - Vector2(0, NODE * 0.5),
					Color(0.8, 0.28, 0.12) if lit else Color(0.28, 0.12, 0.09), 3.0, true)
		for id in trees[t].skills:
			_draw_node(font, origin, t, id)

	var reset := RESET
	reset.position += origin
	draw_rect(reset, Color(0.22, 0.1, 0.08) if RESET.has_point(local) else Color(0.09, 0.06, 0.05))
	draw_rect(reset, bronze, false, 1.5)
	_center(font, reset.get_center() + Vector2(0, 5), "Redefinir pontos", 14, Color.WHITE)
	_left(font, origin + Vector2(26, 748), "Arraste uma habilidade ativa até a barra (ou mouse sobre ela + 1 a 6)   ·   P: subir nível   ·   U: aprender tudo", 14, faded)

	var mouse := get_viewport().get_mouse_position()
	var plus := _hovered_plus()
	if plus != "":
		_draw_tooltip(font, tip_rows(font, hero, plus, [], true), mouse)
		return
	var id := hovered()
	if id != "":
		_draw_tooltip(font, tip_rows(font, hero, id), mouse)


func _draw_node(font: Font, origin: Vector2, tree: int, id: String) -> void:
	var info: Dictionary = Skills.INFO[id]
	var rect := _node_rect(tree, id)
	rect.position += origin
	var level := hero.level_of(id)
	var locked := hero.lock_reason(id) != ""
	var tint := Color.WHITE
	if level == 0:
		tint = Color(0.28, 0.24, 0.24) if locked or info.kind == "breve" else Color(0.6, 0.55, 0.55)
	draw_rect(rect.grow(3), Color(0, 0, 0))
	draw_texture_rect(Skills.icon(id), rect, false, tint)
	var border := Color(0.95, 0.72, 0.25) if level > 0 else Color(0.38, 0.3, 0.22)
	draw_rect(rect.grow(2), border, false, 2.0 if info.kind != "passiva" else 1.0)

	var badge := Rect2(rect.position + Vector2(-12, NODE - 10), Vector2(30, 21))
	draw_rect(badge, Color(0.04, 0.03, 0.035))
	draw_rect(badge, Color(0.45, 0.42, 0.45), false, 1.0)
	var number := Color(0.55, 0.52, 1.0) if level > 0 else Color(0.6, 0.6, 0.6)
	if level == Skills.MAX_LEVEL:
		number = Color(1.0, 0.5, 0.2)
	_center(font, badge.get_center() + Vector2(0, 6), str(level), 15, number)

	var slot := hero.bar.find(id)
	if slot >= 0:
		_center(font, rect.position + Vector2(NODE + 14, NODE - 4), "[%d]" % (slot + 1), 13, Color(0.6, 0.85, 1.0))
	if hero.can_upgrade(id):
		var plus := _plus_rect(tree, id)
		plus.position += origin
		draw_rect(plus, Color(0.42, 0.25, 0.05))
		draw_rect(plus, Color(1.0, 0.75, 0.25), false, 2.0)
		_center(font, plus.get_center() + Vector2(0, 8), "+", 24, Color(1.0, 0.9, 0.55))


# ------------------------------------------------------------------ dica de habilidade
# Usada pela arvore e pela barra. Blocos: tipo, o que faz, tags, agora / proximo nivel e o que aumenta o dano.

const TIP_WIDTH := 400.0
const _TIP_GOLD := Color(0.95, 0.8, 0.45)
const _TIP_GREY := Color(0.65, 0.6, 0.52)
const _TIP_GREEN := Color(0.55, 1.0, 0.55)
const _TIP_ORANGE := Color(1.0, 0.72, 0.35)


## "Ataque físico", "Magia de fogo", "Passiva"...
static func _type_of(id: String) -> String:
	if Skills.INFO[id].kind == "passiva":
		return "Passiva"
	var tags: Array = Skills.TAGS.get(id, [])
	if "Magia" in tags:
		for element in ["Fogo", "Gelo", "Raio", "Sagrado", "Arcano", "Veneno"]:
			if element in tags:
				return "Magia  ·  " + element
		return "Magia"
	if "Ataque" in tags:
		return "Ataque físico"
	return "Habilidade física" if "Físico" in tags else "Suporte"


## Quebra o texto em linhas que cabem na dica.
static func _wrap(font: Font, text: String, size_px: int) -> Array:
	var lines: Array = []
	var line := ""
	for word in text.split(" ", false):
		var longer: String = word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > TIP_WIDTH - 32.0:
			lines.append(line)
			line = word
		else:
			line = longer
	if line != "":
		lines.append(line)
	return lines


static func _add(rows: Array, font: Font, text: String, size_px: int, color: Color) -> void:
	for line in _wrap(font, text, size_px):
		rows.append({"text": line, "size": size_px, "color": color, "height": size_px + 7.0})


static func _head(rows: Array, title: String) -> void:
	rows.append({"head": title, "height": 24.0})


## Quanto um numero do texto muda de um nivel para o outro: "Dano 110%" e "Dano 121%" -> "+11%".
static func _gain(now: String, next: String) -> String:
	var number := RegEx.create_from_string("-?[0-9]+(?:[.][0-9]+)?")
	var before := number.search_all(now)
	var after := number.search_all(next)
	if before.size() != after.size():
		return "→ " + next
	var gains: Array = []
	for i in after.size():
		var old := before[i].get_string()
		var new := after[i].get_string()
		var diff := new.to_float() - old.to_float()
		if is_zero_approx(diff):
			continue
		var decimals := new.get_slice(".", 1).length() if "." in new else 0
		var unit := "%" if next.substr(after[i].get_end(), 1) == "%" else ""
		gains.append(("+" if diff > 0 else "-") + String.num(absf(diff), decimals) + unit)
	return ", ".join(gains)


## As linhas da dica. `extra` entra logo depois do "o que faz": [texto, tamanho, cor].
## Com `preview` (mouse no "+") a dica e a mesma, com o ganho do proximo ponto na frente de cada numero.
static func tip_rows(font: Font, hero: Hero, id: String, extra: Array = [], preview := false) -> Array:
	var info: Dictionary = Skills.INFO[id]
	var level := hero.level_of(id)
	var rows: Array = []
	_add(rows, font, info.name, 18, _TIP_GOLD)
	_add(rows, font, "%s  ·  nível %d de %d" % [_type_of(id), level, Skills.MAX_LEVEL], 13, _TIP_GREY)
	if preview:
		rows.back()["gain"] = "+1"

	_head(rows, "O QUE FAZ")
	_add(rows, font, info.desc, 13, Color.WHITE)
	for line in extra:
		_add(rows, font, line[0], line[1], line[2])

	var tags: Array = Skills.TAGS.get(id, []).filter(func(tag): return tag not in ["Ataque", "Magia"])
	if not tags.is_empty():
		_head(rows, "TAGS")
		rows.append({"chips": tags, "height": 24.0})

	# Os numeros, um por linha; no proximo nivel mostra so o que muda.
	var now := Skills.summary(id, maxi(level, 1)).split(" · ", false)
	_head(rows, "NÍVEL %d" % level if level > 0 else "AO APRENDER (NÍVEL 1)")
	var upcoming := Skills.summary(id, level + 1).split(" · ", false) if preview else PackedStringArray()
	for i in now.size():
		var part: String = now[i]
		if preview and level == 0:
			# Habilidade nova: tudo e ganho.
			_add(rows, font, part if part.begins_with("+") else "+ " + part, 13, _TIP_GREEN)
			continue
		_add(rows, font, part, 13, Color(0.75, 0.87, 1.0))
		if preview and i < upcoming.size() and upcoming[i] != part:
			rows.back()["gain"] = _gain(part, upcoming[i])
	if not preview and level > 0 and level < Skills.MAX_LEVEL:
		var next := Skills.summary(id, level + 1).split(" · ", false)
		_head(rows, "PRÓXIMO NÍVEL (%d)" % (level + 1))
		var changed := false
		for i in next.size():
			if i >= now.size() or next[i] != now[i]:
				changed = true
				_add(rows, font, next[i] if i >= now.size() else "%s  →  %s" % [now[i], next[i]], 13, _TIP_GREEN)
		if not changed:
			_add(rows, font, "Os números mostrados não mudam neste nível", 13, _TIP_GREY)

	var scales := Skills.scaling_text(id)
	if scales != "":
		_head(rows, "AUMENTA COM")
		_add(rows, font, scales, 13, _TIP_ORANGE)
	var reason := hero.lock_reason(id)
	if reason != "":
		_add(rows, font, reason, 14, Color(1.0, 0.4, 0.3))
	return rows


static func tip_size(rows: Array) -> Vector2:
	var height := 20.0
	for row in rows:
		height += row.height
	return Vector2(TIP_WIDTH, height)


static func _tip_text(on: CanvasItem, font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var place := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	on.draw_string_outline(font, place.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	on.draw_string(font, place.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


static func draw_tip(on: CanvasItem, font: Font, rows: Array, at: Vector2) -> void:
	var box := Rect2(at.round(), tip_size(rows))
	on.draw_rect(box, Color(0.02, 0.015, 0.015, 0.97))
	on.draw_rect(box, Color(0.7, 0.5, 0.25), false, 1.5)
	var middle := box.get_center().x
	var y := box.position.y + 10.0
	for row in rows:
		var base: float = y + row.height - 6.0
		if row.has("head"):
			var half: float = font.get_string_size(row.head, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5 + 8.0
			var rule := Color(0.45, 0.34, 0.2)
			on.draw_line(Vector2(box.position.x + 16, base - 4), Vector2(middle - half, base - 4), rule, 1.0)
			on.draw_line(Vector2(middle + half, base - 4), Vector2(box.end.x - 16, base - 4), rule, 1.0)
			_tip_text(on, font, Vector2(middle, base), row.head, 11, Color(0.75, 0.6, 0.35))
		elif row.has("chips"):
			var widths: Array = row.chips.map(func(tag): return font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0)
			var total: float = 4.0 * (widths.size() - 1)
			for width in widths:
				total += width
			var x := middle - total * 0.5
			for i in widths.size():
				var chip := Rect2(Vector2(x, y + 3).round(), Vector2(widths[i], 19))
				on.draw_rect(chip, Color(0.18, 0.11, 0.05))
				on.draw_rect(chip, Color(0.55, 0.4, 0.22), false, 1.0)
				_tip_text(on, font, Vector2(chip.get_center().x, chip.position.y + 14), row.chips[i], 12, _TIP_ORANGE)
				x += widths[i] + 4.0
		elif row.has("gain"):
			# O texto de sempre e, ao lado, o ganho em verde.
			var gain: String = "  " + row.gain
			var left: float = font.get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, row.size).x
			var right: float = font.get_string_size(gain, HORIZONTAL_ALIGNMENT_LEFT, -1, row.size).x
			_tip_text(on, font, Vector2(middle - right * 0.5, base), row.text, row.size, row.color)
			_tip_text(on, font, Vector2(middle + left * 0.5, base), gain, row.size, _TIP_GREEN)
		else:
			_tip_text(on, font, Vector2(middle, base), row.text, row.size, row.color)
		y += row.height


func _draw_tooltip(font: Font, rows: Array, mouse: Vector2) -> void:
	var size := tip_size(rows)
	var view := get_viewport_rect().size
	var at := mouse + Vector2(22, 16)
	if at.x + size.x > view.x - 4:
		at.x = mouse.x - size.x - 18
	at.y = maxf(minf(at.y, view.y - size.y - 4), 4.0)
	draw_tip(self, font, rows, at)


func _left(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _center(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_left(font, at - Vector2(width * 0.5, 0), text, size_px, color)


# ------------------------------------------------------------------ ascensao

## As habilidades ascendidas, na ordem da arvore (no maximo cinco cabem na tela).
func _asc_list() -> Array:
	var list: Array = []
	for tree in Skills.CLASSES[hero.class_id]:
		for id: String in tree.skills:
			if hero.ascended.has(id):
				list.append(id)
	return list.slice(0, 5)


func _asc_card(row: int, step: int) -> Rect2:
	return Rect2(Vector2(ASC_FIRST + step * (ASC_CARD.x + 6.0), ASC_TOP + row * ASC_ROW), ASC_CARD)


## Habilidade cujo proximo degrau esta sob o ponto ("" = nenhuma).
func _asc_card_at(local: Vector2) -> String:
	var list := _asc_list()
	for row in list.size():
		var id: String = list[row]
		var step := int(hero.ascended[id])
		if step < Ascension.TIERS.size() and _asc_card(row, step).has_point(local):
			return id
	return ""


func _draw_ascension(font: Font, origin: Vector2, local: Vector2) -> void:
	var list := _asc_list()
	_center(font, origin + Vector2(490, 84), "Pontos de ascensão: %d livres de %d   ·   um ponto a cada 5 níveis, do 35 ao 60" % [hero.asc_points(), hero.asc_points_total()], 15, ASC_COLOR)
	if list.is_empty():
		var box := Rect2(origin + Vector2(140, 200), Vector2(700, 330))
		draw_rect(box, Color(0.02, 0.04, 0.06, 0.95))
		draw_rect(box, Color(ASC_COLOR, 0.7), false, 2.0)
		_center(font, box.position + Vector2(350, 60), "NENHUMA HABILIDADE ASCENDIDA", 22, ASC_COLOR)
		var lines := ["A partir do nível %d, o Mestre Aldo, na vila, ensina a Ascensão." % Ascension.QUEST_LEVEL,
				"Escolha uma habilidade ativa e entregue as Essências de Ascensão que ele pedir",
				"(caem de monstros, muito mais de campeões e chefes) e o ouro.",
				"A ascensão muda o jeito da habilidade e abre seis degraus:",
				"nível 35, 40, 45, 50, 55 e 60. Cada degrau custa um ponto de ascensão."]
		if hero.asc_quest != "":
			lines.append("")
			lines.append("Em andamento: %s" % Skills.INFO[hero.asc_quest].name)
		for i in lines.size():
			_center(font, box.position + Vector2(350, 120 + i * 30), lines[i], 16, Color.WHITE if i != 6 else Color(1.0, 0.85, 0.45))
		return
	for row in list.size():
		var id: String = list[row]
		var top := ASC_TOP + row * ASC_ROW
		var band := Rect2(origin + Vector2(20, top - 4), Vector2(940, ASC_CARD.y + 8))
		draw_rect(band, Color(0.02, 0.035, 0.05, 0.95))
		draw_rect(band, Color(ASC_COLOR, 0.45), false, 1.5)
		var icon := Rect2(origin + Vector2(34, top + 10), Vector2(72, 72))
		draw_rect(icon.grow(4), ASC_COLOR)
		draw_rect(icon.grow(2), Color.BLACK)
		draw_texture_rect(Skills.icon(id), icon, false)
		_left(font, origin + Vector2(122, top + 26), Skills.INFO[id].name, 18, Color(0.95, 0.85, 0.55))
		var base: String = Ascension.base_of(id)[0]
		var words := _wrap_narrow(font, base, 13, 198.0)
		for i in mini(words.size(), 4):
			_left(font, origin + Vector2(122, top + 48 + i * 17), words[i], 13, ASC_COLOR)
		var nodes := Ascension.nodes_of(id)
		var step := int(hero.ascended[id])
		for i in nodes.size():
			var card := _asc_card(row, i)
			card.position += origin
			var bought := i < step
			var next := i == step
			var open := next and hero.asc_lock(id) == ""
			var fill := Color(0.1, 0.22, 0.3) if bought else (Color(0.08, 0.2, 0.08) if open else Color(0.04, 0.04, 0.05))
			if open and card.has_point(local + origin):
				fill = Color(0.14, 0.34, 0.14)
			draw_rect(card, fill)
			draw_rect(card, ASC_COLOR if bought else (Color(0.5, 1.0, 0.5) if open else Color(0.3, 0.3, 0.34)), false, 2.0 if bought or open else 1.0)
			var tier: int = Ascension.TIERS[i]
			_center(font, card.position + Vector2(ASC_CARD.x * 0.5, 20), "Nv %d" % tier, 15, Color.WHITE if hero.level >= tier else Color(0.55, 0.3, 0.25))
			var text := Ascension.node_text(nodes[i][0], nodes[i][1])
			var parts := _wrap_narrow(font, text, 13, ASC_CARD.x - 10)
			for k in mini(parts.size(), 4):
				_center(font, card.position + Vector2(ASC_CARD.x * 0.5, 44 + k * 16), parts[k], 13, Color(0.85, 0.92, 1.0) if bought or open else Color(0.5, 0.5, 0.55))
			if bought:
				_center(font, card.position + Vector2(ASC_CARD.x * 0.5, ASC_CARD.y - 8), "✔", 15, ASC_COLOR)
			elif open:
				_center(font, card.position + Vector2(ASC_CARD.x * 0.5, ASC_CARD.y - 8), "clique: +1", 12, Color(0.6, 1.0, 0.6))
			elif next:
				_center(font, card.position + Vector2(ASC_CARD.x * 0.5, ASC_CARD.y - 8), hero.asc_lock(id).replace("Requer ", ""), 11, Color(0.8, 0.45, 0.35))
	if hero.ascended.size() > list.size():
		_center(font, origin + Vector2(490, 716), "+%d habilidades ascendidas não cabem aqui" % (hero.ascended.size() - list.size()), 13, Color(0.66, 0.58, 0.46))


func _wrap_narrow(font: Font, text: String, size_px: int, width: float) -> Array:
	var lines: Array = []
	var line := ""
	for word in text.split(" ", false):
		var longer: String = word if line == "" else line + " " + word
		if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			lines.append(line)
			line = word
		else:
			line = longer
	if line != "":
		lines.append(line)
	return lines
