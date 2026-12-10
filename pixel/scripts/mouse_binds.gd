class_name MouseBinds
extends Control
## Os dois botoes do mouse, na fileira da barra de habilidades: cada um pode ser "Andar",
## "Ataque comum" ou uma habilidade ativa. Clicar num quadro abre a mesma lista da barra.

const CHOICE := 58.0
const CHOICE_STEP := 68.0
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(1.0, 0.9, 0.45)
const WALK := "mover"
const ATTACK := "atacar"
const STROLL := "andar"        # so anda: clicar num monstro nao ataca

var hero: Hero
var hotbar: Hotbar
var inventory: Inventory
var picking := ""             # "esq" ou "dir" com a lista aberta; "" = fechada


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2
	process_priority = -100       # ouve o clique antes da barra e das janelas


func slot_rect(which: String) -> Rect2:
	return hotbar.mouse_slot_rect(which)


func options() -> Array:
	var list: Array = [WALK, STROLL, ATTACK]
	list.append_array(hotbar.choices())
	list.append("")                  # o X: tira o que estava no botao
	return list


func _list_rect() -> Rect2:
	var bar := hotbar.panel_rect()
	var width := options().size() * CHOICE_STEP + 14.0
	var anchor := slot_rect(picking)
	var x := clampf(anchor.get_center().x - width * 0.5, 6.0, get_viewport_rect().size.x - width - 6.0)
	return Rect2(Vector2(x, bar.position.y - 112.0), Vector2(width, 112))


func _tile_rect(index: int) -> Rect2:
	return Rect2(_list_rect().position + Vector2(12 + index * CHOICE_STEP, 34), Vector2(CHOICE, CHOICE))


func is_over(point: Vector2) -> bool:
	return visible and (slot_rect("esq").has_point(point) or slot_rect("dir").has_point(point) or (picking != "" and _list_rect().has_point(point)))


func _input(event: InputEvent) -> void:
	if not visible or not inventory.held.is_empty() or not event is InputEventMouseButton or not event.pressed:
		return
	var point: Vector2 = event.position
	if event.button_index != MOUSE_BUTTON_LEFT:
		if is_over(point):
			get_viewport().set_input_as_handled()
		return
	for which in ["esq", "dir"]:
		if slot_rect(which).has_point(point):
			picking = "" if picking == which else which
			hotbar.close_picker()
			get_viewport().set_input_as_handled()
			return
	if picking == "":
		return
	var list := options()
	for i in list.size():
		if _tile_rect(i).has_point(point):
			_choose(picking, list[i])
			get_viewport().set_input_as_handled()
			return
	picking = ""
	if _list_rect().has_point(point):
		get_viewport().set_input_as_handled()


func _choose(which: String, id: String) -> void:
	if id != "" and id != WALK and id != STROLL and id != ATTACK and hero.level_of(id) == 0:
		var reason := hero.lock_reason(id)
		hotbar.notify(reason if reason != "" else "Aprenda a habilidade na árvore (T)")
		return
	hero.mouse[which] = id
	var other := "dir" if which == "esq" else "esq"
	# Sempre sobra um botao para andar.
	if not _walks(hero.mouse[which]) and not _walks(hero.mouse[other]):
		hero.mouse[other] = WALK
	picking = ""


func _walks(id: String) -> bool:
	return id == WALK or id == STROLL


func _process(_delta: float) -> void:
	if hotbar.picker >= 0:
		picking = ""
	queue_redraw()


func _name_of(id: String) -> String:
	return "Nada (tirar)" if id == "" else "Andar e atacar" if id == WALK else "Só andar" if id == STROLL else ("Atacar parado" if id == ATTACK else Skills.INFO[id].name)


func _detail_of(id: String) -> String:
	if id == "":
		return "Deixa este botão sem função"
	if id == STROLL:
		return "Só anda até o clique: não ataca nem fala com ninguém"
	if id == WALK:
		return "Anda até o clique, ataca o monstro clicado e fala com quem estiver ali"
	if id == ATTACK:
		return "Um golpe da arma na direção do mouse, sem sair do lugar"
	var level := hero.level_of(id)
	return Skills.summary(id, level) if level > 0 else (hero.lock_reason(id) if hero.lock_reason(id) != "" else "Ainda não aprendida (T)")


## Desenho de cada opcao que nao e habilidade: usa a arte das botas e da arma que o jogo ja tem.
func _picture(id: String) -> Texture2D:
	if id == "":
		return null
	if id == STROLL:
		return Items.icon(Items.make("botas", "ferro", "comum", 1, 1, "armadura"))       # botinha: so anda
	if id == WALK:
		return Items.icon(Items.make("arma", "ferro"))        # espadinha: clicar anda e ataca
	if id == ATTACK:
		return Items.icon(Items.make("machado", "ferro"))
	return Skills.icon(id)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var mouse := get_viewport().get_mouse_position()
	var left := slot_rect("esq")
	var line_x := left.position.x - 9.0
	draw_line(Vector2(line_x, left.position.y + 4), Vector2(line_x, left.end.y - 4), Color(BRONZE, 0.7), 1.5)
	for which in ["esq", "dir"]:
		var rect := slot_rect(which)
		var id: String = hero.mouse[which]
		draw_rect(rect, Color(0, 0, 0, 0.7))
		if id != "":
			draw_texture_rect(_picture(id), rect.grow(-2), false)
		var lit: bool = rect.has_point(mouse) or picking == which
		draw_rect(rect, GOLD if lit else BRONZE, false, 3.0 if lit else 1.5)
		_text(font, rect.position + Vector2(12, 16), "ESQ" if which == "esq" else "DIR", 12, Color(1.0, 0.55, 0.45))
	if picking != "":
		_draw_list(font, mouse)


func _draw_list(font: Font, mouse: Vector2) -> void:
	var box := _list_rect()
	draw_rect(box, Color(0.045, 0.036, 0.034, 0.97))
	draw_rect(box, BRONZE, false, 2.0)
	_text(font, Vector2(box.get_center().x, box.position.y + 22), "Botão %s do mouse: escolha" % ("esquerdo" if picking == "esq" else "direito"), 14, Color(0.93, 0.8, 0.5))
	var list := options()
	var pointed := ""
	for i in list.size():
		var id: String = list[i]
		var tile := _tile_rect(i)
		var known: bool = id == WALK or id == STROLL or id == ATTACK or hero.level_of(id) > 0
		draw_rect(tile.grow(2), Color.BLACK)
		if id == "":
			draw_rect(tile, Color(0.12, 0.05, 0.05))
			_text(font, tile.get_center() + Vector2(0, 14), "X", 40, Color(0.95, 0.3, 0.25))
		else:
			draw_texture_rect(_picture(id), tile, false, Color.WHITE if known else Color(0.28, 0.25, 0.25))
		var over: bool = tile.has_point(mouse)
		var chosen: bool = hero.mouse[picking] == id
		draw_rect(tile.grow(1), GOLD if (over or chosen) else BRONZE, false, 2.0 if (over or chosen) else 1.0)
		if over:
			pointed = id
	if pointed != "":
		var detail := _detail_of(pointed)
		var at := Vector2(box.get_center().x, box.position.y - 30.0)
		var width := maxf(font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 220.0) + 24.0
		var tip := Rect2(at - Vector2(width * 0.5, 22), Vector2(width, 48))
		draw_rect(tip, Color(0.02, 0.015, 0.015, 0.97))
		draw_rect(tip, BRONZE, false, 1.5)
		_text(font, at + Vector2(0, -3), _name_of(pointed), 16, Color(0.95, 0.8, 0.45))
		_text(font, at + Vector2(0, 17), detail, 13, Color.WHITE)


func _text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
