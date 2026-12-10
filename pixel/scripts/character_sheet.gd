class_name CharacterSheet
extends Control
## Ficha do personagem (tecla C): vida, armadura, escudo de energia, dano e resistencias somadas dos itens.

const PANEL := Vector2(600, 900)

var inventory: Inventory
var hero: Hero

var _background: Texture2D = load("res://assets/ui/ficha.png")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func panel_rect() -> Rect2:
	return Rect2(Vector2(0, (get_viewport_rect().size.y - PANEL.y) * 0.5), PANEL)


func is_over(point: Vector2) -> bool:
	return visible and panel_rect().has_point(point)


# Cliques sobre a ficha nao fazem o boneco andar.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and is_over(event.position):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var origin := panel_rect().position
	var font := ThemeDB.fallback_font
	var title := Color(0.9, 0.76, 0.45)
	var faded := Color(0.68, 0.61, 0.49)
	draw_texture_rect(_background, panel_rect(), false)
	_center(font, origin + Vector2(300, 160), "PERSONAGEM", 24, title)
	_center(font, origin + Vector2(300, 188), "%s  ·  nível %d" % [Skills.CLASS_NAMES[hero.class_id], hero.level], 18, faded)

	var totals := inventory.totals()
	var maximum := hero.max_life()
	_center(font, origin + Vector2(300, 234), "VIDA", 16, faded)
	_bar(Rect2(origin + Vector2(100, 244), Vector2(400, 28)), hero.life / maximum, Color(0.62, 0.06, 0.05))
	_center(font, origin + Vector2(300, 265), "%d / %d" % [ceili(hero.life), roundi(maximum)], 17, Color.WHITE)

	# Atributos: uma fileira de cinco; o mouse em cima de um mostra o que ele faz.
	var mouse := get_viewport().get_mouse_position()
	var explain := ""
	var column := 0
	for id in Items.ATTRIBUTES:
		var info: Dictionary = Items.ATTRIBUTES[id]
		var box := Rect2(origin + Vector2(100 + column * 82, 282), Vector2(72, 44))
		draw_rect(box, Color(0, 0, 0, 0.55))
		draw_rect(box, Color(0.55, 0.4, 0.22), false, 1.5)
		_center(font, box.position + Vector2(36, 17), info.short, 14, faded)
		_center(font, box.position + Vector2(36, 38), str(totals[id]), 18, Color.WHITE)
		if box.has_point(mouse):
			explain = "%s: %s" % [info.name, info.does.to_lower()]
		column += 1

	var rows := [
		["Mana", "%d / %d" % [floori(hero.mana), roundi(hero.max_mana())]],
		["Escudo de energia", "%d / %d" % [ceili(hero.es), roundi(hero.max_es())]],
		["Dano físico", "%d a %d" % [hero.damage(), hero.damage() * 2]],
		["Dano mágico", "%d a %d" % [hero.damage(true), hero.damage(true) * 2]],
		["Armadura", str(hero.defense())],
		["Redução de dano físico", "%d%%" % roundi(hero.physical_reduction() * 100.0)],
		["Velocidade de ataque", "+%d%%" % roundi((hero.attack_speed() - 1.0) * 100.0)],
		["Velocidade de conjuração", "+%d%%" % roundi((hero.cast_speed() - 1.0) * 100.0)],
		["Chance / dano crítico", "%d%%  /  %d%%" % [roundi(hero.crit_chance() * 100.0), roundi(hero.crit_multiplier() * 100.0)]],
		["Esquiva", "%d%%" % roundi(hero.dodge_chance() * 100.0)],
		["Roubo de vida / Movimento", "%d%%  /  +%d%%" % [totals.roubo, totals.movimento]],
		["Chance de achar itens", "+%d%%" % hero.find_bonus()],
	]
	for i in rows.size():
		var y := 348.0 + i * 21.0
		_left(font, origin + Vector2(100, y), rows[i][0], 15, faded)
		_right(font, origin + Vector2(500, y), rows[i][1], 16, Color.WHITE)
		draw_line(origin + Vector2(100, y + 5), origin + Vector2(500, y + 5), Color(0.55, 0.4, 0.22, 0.35), 1.0)

	_center(font, origin + Vector2(300, 622), "RESISTÊNCIAS", 20, title)
	var index := 0
	for id in Items.ELEMENTS:
		var element: Dictionary = Items.ELEMENTS[id]
		var raw := hero.resist_total(id)
		var value := mini(raw, Hero.RESIST_CAP)
		var y := 648.0 + index * 32.0
		_left(font, origin + Vector2(100, y), element.name, 15, element.color)
		var text := "%d%%" % value
		if raw > Hero.RESIST_CAP:
			text += "  (total: %d%%)" % raw
		var short := hero.exposure(id)
		if short > 0.0:
			text += "  (+%d%% de dano aqui)" % roundi(short * 100.0)
		_right(font, origin + Vector2(500, y), text, 15, Color(1.0, 0.4, 0.3) if short > 0.0 else Color.WHITE)
		_bar(Rect2(origin + Vector2(100, y + 6), Vector2(400, 8)), value / float(Hero.RESIST_CAP), element.color)
		index += 1

	_center(font, origin + Vector2(300, 782), explain if explain != "" else "Resistência máxima: %d%%" % Hero.RESIST_CAP + ("  ·  este lugar pede %d%%" % hero.hostility if hero.hostility > 0 else ""), 15, title if explain != "" else faded)
	_center(font, origin + Vector2(300, 806), "H simula um ataque    C fecha", 15, faded)


func _bar(rect: Rect2, fill: float, color: Color) -> void:
	draw_rect(rect, Color(0, 0, 0, 0.65))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(fill, 0.0, 1.0), rect.size.y)), color)
	draw_rect(rect, Color(0.55, 0.4, 0.22), false, 1.5)


func _left(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _right(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_left(font, at - Vector2(width, 0), text, size_px, color)


func _center(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_left(font, at - Vector2(width * 0.5, 0), text, size_px, color)
