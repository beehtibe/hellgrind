class_name Hotbar
extends Control
## Barra inferior: coracao de vida, habilidades 1-6 e coracao de mana.
## Clique num espaco abre a lista de habilidades; arrastar troca, coloca ou tira da barra.

const SLOT := 50.0
const STEP := SLOT + 6.0
const SPAN := Hero.BAR_SLOTS * STEP - 6.0     # largura da fileira de habilidades
const SIDE := 95.0                            # espaco de cada coracao
const HEART := 90.0
# Cabe inteira entre as grades do bau (esquerda) e da mochila (direita) numa tela de 1600.
const MOUSE_GAP := 16.0                       # separacao entre as habilidades e os dois botoes do mouse
const SIZE := Vector2(SPAN + SIDE * 2.0 + MOUSE_GAP + 2.0 * (SLOT + 6.0), 104)
const CHOICE := 58.0          # lado de cada habilidade na lista
const CHOICE_STEP := 68.0
const DRAG_AFTER := 8.0       # pixels com o botao preso ate virar arrasto

var hero: Hero
var inventory: Inventory
var active := ""              # habilidade em uso
var over_panels := false       # com janelas abertas, os coracoes ficam por cima das bordas
var picker := -1              # espaco com a lista aberta (-1 = fechada)

var _heart_life: Texture2D = load("res://assets/ui/hud/coracao_vida.png")
var _heart_mana: Texture2D = load("res://assets/ui/hud/coracao_mana.png")
var ignore_point := Callable()   # (ponto) -> true quando outro painel (botoes do mouse) cuida do clique
var _flask_art := {}
var _seen := {}               # habilidade -> dano medio da ultima vez que olhei (para mostrar o ganho)
var _last_hover := ""
var _hover_avg := {}
var _message := ""
var _message_time := 0.0
var _press_id := ""           # habilidade sob o botao preso
var _press_slot := -1         # espaco de origem (-1 = veio da lista ou da arvore)
var _press_at := Vector2.ZERO
var _pressing := false
var _dragging := false
var _ghost := Control.new()   # habilidade presa no mouse, desenhada acima das janelas


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.z_index = 50
	_ghost.draw.connect(_draw_ghost)
	add_child(_ghost)


func notify(text: String) -> void:
	_message = text
	_message_time = 2.0


## A barra fica sempre no mesmo lugar, no meio da tela.
func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(Vector2((view.x - SIZE.x) * 0.5, view.y - SIZE.y - 10.0).floor(), SIZE)


func is_over(point: Vector2) -> bool:
	return panel_rect().has_point(point) or (picker >= 0 and picker_rect().has_point(point))


func slot_rect(index: int) -> Rect2:
	return Rect2(panel_rect().position + Vector2(SIDE + index * STEP, 40), Vector2(SLOT, SLOT))


## Quadro de um dos botoes do mouse ("esq" ou "dir"), na mesma fileira das habilidades.
func mouse_slot_rect(which: String) -> Rect2:
	var x := SIDE + SPAN + MOUSE_GAP + (0.0 if which == "esq" else STEP)
	return Rect2(panel_rect().position + Vector2(x, 40), Vector2(SLOT, SLOT))


func slot_at(point: Vector2) -> int:
	for i in Hero.BAR_SLOTS:
		if slot_rect(i).has_point(point):
			return i
	return -1


# ------------------------------------------------------------ lista de habilidades

## Todas as habilidades ativas da classe, na ordem das arvores.
func choices() -> Array:
	var list := []
	for tree in Skills.CLASSES[hero.class_id]:
		for id in tree.skills:
			if Skills.INFO[id].kind == "ativa":
				list.append(id)
	return list


func picker_rect() -> Rect2:
	var bar := panel_rect()
	var width := (choices().size() + 1) * CHOICE_STEP + 14.0
	return Rect2(Vector2(bar.get_center().x - width * 0.5, bar.position.y - 112.0), Vector2(width, 112))


func choice_rect(index: int) -> Rect2:
	return Rect2(picker_rect().position + Vector2(12 + index * CHOICE_STEP, 34), Vector2(CHOICE, CHOICE))


## O X no fim da lista: tira a habilidade do espaco aberto.
func clear_rect() -> Rect2:
	return choice_rect(choices().size())


func _choice_at(point: Vector2) -> String:
	if picker >= 0:
		var list := choices()
		for i in list.size():
			if choice_rect(i).has_point(point):
				return list[i]
	return ""


## Habilidade da lista sob o mouse, para tambem aceitar as teclas 1 a 6.
func hovered() -> String:
	return _choice_at(get_viewport().get_mouse_position())


func close_picker() -> void:
	picker = -1


# ---------------------------------------------------------------- arrastar e soltar

## Comeca a segurar uma habilidade; a arvore tambem usa para o arrasto ate a barra.
func hold(id: String, from_slot: int, at: Vector2) -> void:
	_pressing = true
	_dragging = false
	_press_id = id
	_press_slot = from_slot
	_press_at = at


func _let_go() -> void:
	_pressing = false
	_dragging = false
	_press_id = ""
	_press_slot = -1


func _assign(slot: int, id: String) -> void:
	if hero.level_of(id) == 0:
		var reason := hero.lock_reason(id)
		notify(reason if reason != "" else "Aprenda a habilidade na árvore (T)")
		return
	hero.assign(slot, id)


func _drop(point: Vector2) -> void:
	var target := slot_at(point)
	if _press_slot >= 0:
		if target >= 0:
			var other: String = hero.bar[target]
			hero.bar[target] = hero.bar[_press_slot]
			hero.bar[_press_slot] = other
		elif not is_over(point):
			hero.bar[_press_slot] = ""      # soltou fora: tira da barra
	elif target >= 0:
		_assign(target, _press_id)
		close_picker()


## Botao solto sem arrastar.
func _click(point: Vector2) -> void:
	if _press_slot >= 0:
		if slot_at(point) == _press_slot:
			picker = -1 if picker == _press_slot else _press_slot
	elif picker >= 0 and _choice_at(point) == _press_id:
		var slot := picker
		_assign(slot, _press_id)
		if hero.bar[slot] == _press_id:
			close_picker()


func _input(event: InputEvent) -> void:
	if not visible or not inventory.held.is_empty():
		return
	if event is InputEventMouseMotion:
		if _pressing and not _dragging and _press_id != "" and event.position.distance_to(_press_at) > DRAG_AFTER:
			_dragging = true
		return
	if not event is InputEventMouseButton:
		return
	if ignore_point.is_valid() and ignore_point.call(event.position):
		return
	if not event.pressed:
		if _pressing and event.button_index == MOUSE_BUTTON_LEFT:
			if _dragging:
				_drop(event.position)
			else:
				_click(event.position)
			_let_go()
		return
	var slot := slot_at(event.position)
	if event.button_index == MOUSE_BUTTON_LEFT:
		if picker >= 0 and clear_rect().has_point(event.position):
			hero.bar[picker] = ""
			close_picker()
		elif slot >= 0:
			hold(hero.bar[slot], slot, event.position)
		elif _choice_at(event.position) != "":
			hold(_choice_at(event.position), -1, event.position)
		elif not is_over(event.position):
			if picker < 0:
				return
			close_picker()       # clicar fora fecha a lista, sem mandar o boneco andar
	elif event.button_index == MOUSE_BUTTON_RIGHT and slot >= 0:
		hero.bar[slot] = ""
	elif not is_over(event.position):
		return
	get_viewport().set_input_as_handled()


# ------------------------------------------------------------------------ desenho

var _redraw_wait := 0.0
var _mouse_seen := Vector2.ZERO


func _process(delta: float) -> void:
	_message_time -= delta
	z_index = 1 if over_panels else 0
	# O botao foi solto fora da janela do jogo: desiste do arrasto.
	if _pressing and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_let_go()
	# 60 vezes por segundo bastam; mexeu o mouse, responde na hora.
	var mouse := get_viewport().get_mouse_position()
	_redraw_wait -= delta
	if _redraw_wait <= 0.0 or mouse != _mouse_seen:
		_redraw_wait = 1.0 / 60.0
		_mouse_seen = mouse
		queue_redraw()
		_ghost.queue_redraw()


func _draw() -> void:
	var area := panel_rect()
	var origin := area.position
	var font := ThemeDB.fallback_font
	var bronze := Color(0.55, 0.4, 0.22)
	var mouse := get_viewport().get_mouse_position()
	var back := Rect2(origin + Vector2(52, 34), Vector2(SIZE.x - 104.0, 70))
	draw_rect(back, Color(0.05, 0.04, 0.035, 0.88))
	draw_rect(back, bronze, false, 2.0)

	# Barra de experiencia sob as habilidades.
	var experience := Rect2(origin + Vector2(SIDE, 95), Vector2(SPAN, 4))
	draw_rect(experience, Color(0, 0, 0, 0.8))
	draw_rect(Rect2(experience.position, Vector2(SPAN * hero.xp / hero.xp_needed(), 4)), Color(0.85, 0.65, 0.2))

	_draw_heart(font, _heart_life, Rect2(origin + Vector2(0, 12), Vector2(HEART, HEART)), hero.life, hero.max_life())
	if hero.max_es() > 0.0:
		_draw_energy(font, Rect2(origin + Vector2(0, 12), Vector2(HEART, HEART)))
	_draw_heart(font, _heart_mana, Rect2(origin + Vector2(SIZE.x - HEART, 12), Vector2(HEART, HEART)), hero.mana, hero.max_mana())

	for i in Hero.BAR_SLOTS:
		var rect := slot_rect(i)
		var id: String = hero.bar[i]
		draw_rect(rect, Color(0, 0, 0, 0.7))
		if id != "":
			var tint := Color.WHITE
			if hero.level_of(id) == 0:
				tint = Color(0.28, 0.28, 0.28)
			elif hero.mana < hero.cost_to_start(id):
				tint = Color(0.45, 0.4, 0.75)
			if _dragging and _press_slot == i:
				tint.a = 0.35
			draw_texture_rect(Skills.icon(id), rect.grow(-2), false, tint)
			if hero.cooldowns.has(id):
				var part: float = minf(hero.cooldowns[id] / maxf(hero.cooldown(id), 0.01), 1.0)
				draw_rect(Rect2(rect.position, Vector2(SLOT, SLOT * part)), Color(0, 0, 0, 0.72))
				_text(font, rect.get_center() + Vector2(0, 8), str(ceili(hero.cooldowns[id])), 22, Color.WHITE)
			if (id in ["escudo", "fumaca"] and hero.shield_left > 0.0) or (id == "nova_a" and hero.aura_on):
				draw_rect(rect.grow(-3), Color(1.0, 0.85, 0.35), false, 2.0)
			_text(font, rect.end - Vector2(12, 4), str(hero.level_of(id)), 15, Color(1.0, 0.85, 0.35))
		var lit := (id != "" and id == active) or picker == i or (_dragging and rect.has_point(mouse))
		draw_rect(rect, Color(1.0, 0.9, 0.45) if lit else bronze, false, 3.0 if lit else 1.5)
		_text(font, rect.position + Vector2(10, 16), str(i + 1), 15, Color.WHITE)

	_draw_flask(font, "vida", origin + Vector2(SIDE, -22), "Q")
	_draw_flask(font, "mana", origin + Vector2(SIZE.x - SIDE - SLOT, -22), "E")
	_draw_skill_tip(font, mouse)
	if picker >= 0:
		_draw_picker(font, mouse)
	else:
		_text(font, origin + Vector2(SIZE.x * 0.5, 24), _message if _message_time > 0.0 else "Nível %d  ·  T: habilidades" % hero.level + (" (%d pts)" % hero.points if hero.points > 0 else ""), 16 if _message_time > 0.0 else 13,
				Color(1.0, 0.5, 0.4) if _message_time > 0.0 else Color(0.7, 0.62, 0.48))


## Frasco de vida (Q) ou de mana (E): cheio enquanto ha carga, vazio sem elas.
func _flask_icon(name: String) -> Texture2D:
	if not _flask_art.has(name):
		var file := "res://assets/ui/icones/%s.png" % name
		_flask_art[name] = load(file) if ResourceLoader.exists(file) else null
	return _flask_art[name]


func _draw_flask(font: Font, kind: String, at: Vector2, key: String) -> void:
	var rect := Rect2(at, Vector2(SLOT, SLOT))
	var charges: int = hero.flasks[kind]
	var wait: float = hero.flask_wait[kind]
	draw_rect(rect, Color(0, 0, 0, 0.7))
	var icon := _flask_icon("frasco_%s%s" % [kind, "" if charges > 0 else "_vazio"])
	if icon != null:
		draw_texture_rect(icon, rect.grow(-3), false)
	else:
		draw_circle(rect.get_center(), 14.0, Color(0.85, 0.2, 0.2) if kind == "vida" else Color(0.25, 0.45, 0.95))
	if wait > 0.0:
		draw_rect(Rect2(rect.position, Vector2(SLOT, SLOT * wait / Hero.FLASK_COOLDOWN)), Color(0, 0, 0, 0.7))
		_text(font, rect.get_center() + Vector2(0, 8), str(ceili(wait)), 20, Color.WHITE)
	draw_rect(rect, Color(0.55, 0.4, 0.22), false, 1.5)
	_text(font, rect.position + Vector2(10, 16), key, 15, Color.WHITE)
	_text(font, rect.end - Vector2(12, 4), str(charges), 15, Color(1.0, 0.85, 0.35) if charges > 0 else Color(1.0, 0.4, 0.35))


## Passar o mouse numa habilidade da barra mostra o dano de agora; depois de trocar de arma,
## olhar de novo mostra quanto subiu ou caiu desde a ultima vez.
func _draw_skill_tip(font: Font, mouse: Vector2) -> void:
	var slot := slot_at(mouse) if picker < 0 and not _dragging else -1
	var id: String = hero.bar[slot] if slot >= 0 else ""
	if id != _last_hover:
		if _last_hover != "" and _hover_avg.has(_last_hover):
			_seen[_last_hover] = _hover_avg[_last_hover]
		_last_hover = id
	if id == "" or hero.level_of(id) == 0:
		return
	var range_now: Array = hero.skill_damage_range(id)
	var extra: Array = []
	if not range_now.is_empty():
		var average: float = (range_now[0] + range_now[1]) * 0.5
		var text := "Dano agora: %d" % range_now[0] if range_now[0] == range_now[1] else "Dano agora: %d – %d" % [range_now[0], range_now[1]]
		extra.append([text, 17, Color(1.0, 0.9, 0.55)])
		if _seen.has(id) and absf(_seen[id] - average) >= 0.5:
			var diff: float = average - _seen[id]
			extra.append(["%s%d desde a última vez" % ["▲ +" if diff > 0 else "▼ ", roundi(diff)], 14, Color(0.5, 1.0, 0.55) if diff > 0 else Color(1.0, 0.45, 0.4)])
		_hover_avg[id] = average
	var rows := SkillMenu.tip_rows(font, hero, id, extra)
	var size := SkillMenu.tip_size(rows)
	var x := clampf(slot_rect(slot).get_center().x - size.x * 0.5, 6.0, get_viewport_rect().size.x - size.x - 6.0)
	SkillMenu.draw_tip(self, font, rows, Vector2(x, maxf(panel_rect().position.y - 30.0 - size.y, 4.0)))


func _draw_picker(font: Font, mouse: Vector2) -> void:
	var box := picker_rect()
	var bronze := Color(0.55, 0.4, 0.22)
	draw_rect(box, Color(0.045, 0.036, 0.034, 0.97))
	draw_rect(box, bronze, false, 2.0)
	var warning := _message_time > 0.0
	_text(font, box.position + Vector2(box.size.x * 0.5, 22), _message if warning else "Espaço %d: clique ou arraste" % (picker + 1), 14,
			Color(1.0, 0.5, 0.4) if warning else Color(0.93, 0.8, 0.5))
	var list := choices()
	var pointed := ""
	for i in list.size():
		var id: String = list[i]
		var rect := choice_rect(i)
		var known := hero.level_of(id) > 0
		draw_rect(rect.grow(2), Color.BLACK)
		draw_texture_rect(Skills.icon(id), rect, false, Color.WHITE if known else Color(0.28, 0.25, 0.25))
		var over := rect.has_point(mouse)
		draw_rect(rect.grow(1), Color(1.0, 0.9, 0.45) if over else bronze, false, 2.0 if over else 1.0)
		var slot := hero.bar.find(id)
		if slot >= 0:
			_text(font, rect.position + Vector2(10, 16), str(slot + 1), 15, Color(0.6, 0.85, 1.0))
		if over:
			pointed = id
	var clear := clear_rect()
	draw_rect(clear.grow(2), Color.BLACK)
	draw_rect(clear, Color(0.12, 0.05, 0.05))
	_text(font, clear.get_center() + Vector2(0, 14), "X", 40, Color(0.95, 0.3, 0.25))
	draw_rect(clear.grow(1), Color(1.0, 0.9, 0.45) if clear.has_point(mouse) else bronze, false, 2.0 if clear.has_point(mouse) else 1.0)
	if clear.has_point(mouse):
		_text(font, Vector2(box.get_center().x, box.position.y - 12.0), "Tirar a habilidade deste espaço", 14, Color(0.95, 0.8, 0.45))
	if pointed != "":
		var level := hero.level_of(pointed)
		var detail: String = Skills.summary(pointed, level) if level > 0 else (hero.lock_reason(pointed) if hero.lock_reason(pointed) != "" else "Ainda não aprendida (T)")
		var at := Vector2(box.get_center().x, box.position.y - 30.0)
		var width := maxf(font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 220.0) + 24.0
		var tip := Rect2(at - Vector2(width * 0.5, 22), Vector2(width, 48))
		draw_rect(tip, Color(0.02, 0.015, 0.015, 0.97))
		draw_rect(tip, bronze, false, 1.5)
		_text(font, at + Vector2(0, -3), Skills.INFO[pointed].name, 16, Color(0.95, 0.8, 0.45))
		_text(font, at + Vector2(0, 17), detail, 13, Color.WHITE)


func _draw_ghost() -> void:
	if _dragging:
		var rect := Rect2(get_viewport().get_mouse_position() - Vector2(SLOT, SLOT) * 0.5, Vector2(SLOT, SLOT))
		_ghost.draw_texture_rect(Skills.icon(_press_id), rect, false, Color(1, 1, 1, 0.85))
		_ghost.draw_rect(rect, Color(1.0, 0.9, 0.45), false, 2.0)


## O coracao enche de baixo para cima: com metade do valor, fica cheio ate a metade.
func _draw_heart(font: Font, texture: Texture2D, box: Rect2, value: float, maximum: float) -> void:
	var ratio := minf(box.size.x / texture.get_width(), box.size.y / texture.get_height())
	var drawn := texture.get_size() * ratio
	var rect := Rect2(box.get_center() - drawn * 0.5, drawn)
	draw_texture_rect(texture, rect, false, Color(0.2, 0.2, 0.22))
	var fill := clampf(value / maximum, 0.0, 1.0)
	if fill > 0.0:
		var source_height := texture.get_height() * fill
		draw_texture_rect_region(texture,
				Rect2(rect.position.x, rect.end.y - rect.size.y * fill, rect.size.x, rect.size.y * fill),
				Rect2(0, texture.get_height() - source_height, texture.get_width(), source_height))
	_text(font, box.get_center() + Vector2(0, 5), "%d/%d" % [ceili(value) if value >= 1.0 else 0, roundi(maximum)], 15, Color.WHITE)


## Escudo de energia: um veu azul sobre o coracao e o valor logo acima dele.
func _draw_energy(font: Font, box: Rect2) -> void:
	var ratio := minf(box.size.x / _heart_life.get_width(), box.size.y / _heart_life.get_height())
	var drawn := _heart_life.get_size() * ratio
	var rect := Rect2(box.get_center() - drawn * 0.5, drawn)
	var fill := clampf(hero.es / hero.max_es(), 0.0, 1.0)
	if fill > 0.0:
		var source_height := _heart_life.get_height() * fill
		draw_texture_rect_region(_heart_life,
				Rect2(rect.position.x, rect.end.y - rect.size.y * fill, rect.size.x, rect.size.y * fill),
				Rect2(0, _heart_life.get_height() - source_height, _heart_life.get_width(), source_height), Color(0.3, 1.6, 2.4, 0.5))
	_text(font, Vector2(box.get_center().x, box.position.y), "%d/%d" % [ceili(hero.es), roundi(hero.max_es())], 14, Color(0.55, 0.88, 1.0))


func _text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := center - Vector2(width * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
