class_name QuestLog
extends Control
## A missao atual, embaixo do mapa redondo. O medalhao (ou a tecla J) abre e fecha;
## aberta, "Ver no mapa" mostra para onde ir.

const WIDTH := 270.0
const PAD := 18.0
const CHIP := Vector2(270.0, 66.0)
const CELL := Vector2(54.0, 62.0)

var journey: Journey
var inventory: Inventory
var minimap: Minimap
var hero: Hero
var on_click := Callable()     # abre o mapa indicando o destino
var on_pause := Callable()     # "Deixar para depois"
var collapsed := true          # comeca minimizada
var _box := Rect2()
var _was_done := false
var _time := 0.0
var _toggle := Rect2()         # o medalhao
var _map_button := Rect2()
var _pause_button := Rect2()

var _prize_for := ""
var _prizes: Array = []
var _scroll: Texture2D = load("res://assets/ui/icones/pergaminho.png")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Onde a missao pede para ir: id de um lugar do mapa, ou "" se nao ha.
func target() -> String:
	if journey.finished() or journey.paused:
		return ""
	if journey.complete() or not journey.accepted or journey.talking():
		return "vila"
	return journey.stage().where


func toggle() -> void:
	collapsed = not collapsed


func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.pressed and _box.has_point(event.position):
		get_viewport().set_input_as_handled()
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if collapsed or _toggle.has_point(event.position):
			toggle()
		elif _map_button.has_point(event.position) and on_click.is_valid():
			on_click.call()
		elif _pause_button.has_point(event.position) and on_pause.is_valid():
			on_pause.call()


var _redraw_wait := 0.0
var _mouse_seen := Vector2.ZERO


func _process(delta: float) -> void:
	_time += delta
	var done := _done()
	if done and not _was_done:
		collapsed = false          # missao cumprida: abre sozinha para chamar a atencao
	_was_done = done
	visible = minimap.visible
	var mouse := get_viewport().get_mouse_position()
	_redraw_wait -= delta
	if visible and (_redraw_wait <= 0.0 or mouse != _mouse_seen):
		_redraw_wait = 1.0 / 30.0
		_mouse_seen = mouse
		queue_redraw()


func _can_pause() -> bool:
	return not journey.finished() and not journey.paused and not journey.complete()


func _done() -> bool:
	return not journey.finished() and journey.complete()


func _hunting() -> bool:
	return not journey.finished() and journey.accepted and not journey.complete() and journey.stage().has("count")


## O premio da missao atual (os desenhos das pecas sao montados uma vez por missao).
func _prize() -> Array:
	if journey.finished():
		return []
	var key := "%d %s" % [journey.quest, hero.class_id]
	if _prize_for != key:
		_prize_for = key
		_prizes = QuestArt.rewards(journey.current().reward, hero.class_id)
	return _prizes


func _draw() -> void:
	_pause_button = Rect2()
	if collapsed:
		_draw_chip()
	else:
		_draw_panel()


## O medalhao do diario, com um selo quando ha algo para fazer com a Ilda.
func _medallion(rect: Rect2) -> void:
	var over := rect.has_point(get_viewport().get_mouse_position())
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	if _done():
		draw_circle(rect.get_center(), rect.size.x * 0.56 + 4.0 * pulse, Color(QuestArt.GREEN, 0.2 + 0.2 * pulse))
	draw_texture_rect(QuestArt.tex("medalhao"), rect, false, Color(1.3, 1.3, 1.2) if over else Color.WHITE)
	if not journey.finished() and not journey.paused and (journey.complete() or not journey.accepted):
		var mark := QuestArt.tex("pergunta" if journey.complete() else "exclama")
		draw_texture(mark, (rect.position + Vector2(-4, -6 - 3.0 * pulse)).round())
	QuestArt.text(self, Vector2(rect.end.x - 8.0, rect.end.y - 3.0), "J", 12, QuestArt.PARCHMENT)


## Minimizada: o medalhao e, numa placa, a figura e o proximo passo.
func _draw_chip() -> void:
	var map := minimap.panel_rect()
	_box = Rect2(Vector2(map.end.x - CHIP.x, map.end.y + 10.0), CHIP)
	_toggle = Rect2(_box.end.x - 66.0, _box.position.y + 1.0, 66.0, 64.0)
	if journey.paused:       # guardada: so o medalhao, sem placa nem aviso
		_box = _toggle
		_medallion(_toggle)
		return
	var info := QuestArt.now(journey)
	var plate := Rect2(_box.position, Vector2(CHIP.x - 70.0, CHIP.y))
	var over := _box.has_point(get_viewport().get_mouse_position())
	QuestArt.nine(self, QuestArt.tex("moldura"), plate, Vector2(QuestArt.FRAME, QuestArt.FRAME), 0.75,
			Color(1.25, 1.25, 1.2) if over else Color.WHITE)
	QuestArt.icon(self, QuestArt.tex(info.icon), plate.position + Vector2(32, 33), 40.0)
	var middle := plate.position.x + 57.0 + (plate.size.x - 65.0) * 0.5
	var second: String = info.target
	if _hunting():
		second = "%d / %d" % [journey.kills, journey.stage().count]
	QuestArt.text(self, Vector2(middle, plate.position.y + 28), info.verb, 13,
			QuestArt.GREEN if _done() else QuestArt.GOLD, plate.size.x - 66.0)
	QuestArt.text(self, Vector2(middle, plate.position.y + 48), second, 13, QuestArt.PARCHMENT, plate.size.x - 66.0)
	_medallion(_toggle)


func _draw_panel() -> void:
	var font := ThemeDB.fallback_font
	var info := QuestArt.now(journey)
	var done := _done()
	var inner := WIDTH - PAD * 2.0
	var hint_h := font.get_multiline_string_size(info.hint, HORIZONTAL_ALIGNMENT_CENTER, inner, 13).y
	var rewards := _prize()
	var height := 56.0 + 90.0 + 46.0 + hint_h + 8.0 + (30.0 if _hunting() else 0.0) + (46.0 if info.step >= 0 else 0.0) \
			+ (CELL.y + 30.0 if not rewards.is_empty() else 0.0) + (46.0 if target() != "" else 0.0) + (38.0 if _can_pause() else 0.0) + 36.0
	var map := minimap.panel_rect()
	_box = Rect2(Vector2(map.end.x - WIDTH, map.end.y + 20.0), Vector2(WIDTH, height))
	QuestArt.nine(self, QuestArt.tex("moldura"), _box, Vector2(QuestArt.FRAME, QuestArt.FRAME), 1.0)
	var cx := _box.get_center().x
	var y := _box.position.y

	var banner := Rect2(_box.position.x + 10.0, y + 12.0, WIDTH - 76.0, 36.0)
	QuestArt.nine(self, QuestArt.tex("faixa"), banner, Vector2(QuestArt.BANNER, 0), 1.0)
	var heading := "MISSÃO CUMPRIDA!" if done else ("MISSÃO %d / %d" % [mini(journey.quest + 1, Campaign.QUESTS.size()), Campaign.QUESTS.size()])
	QuestArt.text(self, Vector2(banner.get_center().x, banner.position.y + 22.0), heading, 14,
			QuestArt.GREEN if done else QuestArt.GOLD, banner.size.x - 40.0)
	_toggle = Rect2(_box.end.x - 58.0, y + 6.0, 50.0, 48.0)
	_medallion(_toggle)
	y += 56.0

	QuestArt.icon(self, QuestArt.tex(info.icon), Vector2(cx, y + 42.0), 80.0)
	y += 90.0
	QuestArt.text(self, Vector2(cx, y + 16.0), info.verb, 18, QuestArt.GREEN if done else QuestArt.GOLD, inner)
	QuestArt.text(self, Vector2(cx, y + 38.0), info.target, 16, Color.WHITE, inner)
	y += 46.0
	draw_multiline_string(font, Vector2(_box.position.x + PAD, y + 13.0), info.hint, HORIZONTAL_ALIGNMENT_CENTER, inner, 13, -1, QuestArt.MUTED)
	y += hint_h + 8.0

	if _hunting():
		var total: int = journey.stage().count
		var share := clampf(float(journey.kills) / maxf(total, 1), 0.0, 1.0)
		var track := Rect2(_box.position.x + PAD, y + 2.0, inner, 20.0)
		draw_rect(track.grow(2), Color.BLACK)
		draw_rect(track, Color(0.1, 0.07, 0.05))
		draw_rect(Rect2(track.position, Vector2(track.size.x * share, track.size.y)), Color(0.75, 0.16, 0.12))
		draw_rect(track, QuestArt.GOLD, false, 1.5)
		QuestArt.text(self, track.get_center() + Vector2(0, 5), "%d / %d" % [journey.kills, total], 14, Color.WHITE)
		y += 30.0

	if info.step >= 0:
		QuestArt.steps(self, info.step, Rect2(_box.position.x + PAD, y + 4.0, inner, 40.0))
		y += 46.0

	if not rewards.is_empty():
		QuestArt.text(self, Vector2(cx, y + 18.0), "RECOMPENSA", 12, QuestArt.MUTED)
		QuestArt.slots(self, rewards, cx, y + 26.0, CELL, 4.0)
		y += CELL.y + 30.0

	_map_button = Rect2()
	if target() != "":
		_map_button = Rect2(_box.position.x + PAD, y + 6.0, inner, 36.0)
		QuestArt.button(self, _map_button, "Ver no mapa", false,
				_map_button.has_point(get_viewport().get_mouse_position()), QuestArt.tex("mapa"))
		y += 46.0

	if _can_pause():
		_pause_button = Rect2(_box.position.x + PAD, y + 2.0, inner, 30.0)
		QuestArt.button(self, _pause_button, "Deixar para depois", false,
				_pause_button.has_point(get_viewport().get_mouse_position()))
		y += 38.0

	QuestArt.icon(self, QuestArt.tex("ouro"), Vector2(_box.position.x + PAD + 22.0, y + 14.0), 20.0)
	draw_string(font, Vector2(_box.position.x + PAD + 38.0, y + 19.0), str(inventory.gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.84, 0.35))
	QuestArt.icon(self, _scroll, Vector2(cx + 30.0, y + 14.0), 20.0)
	draw_string(font, Vector2(cx + 46.0, y + 19.0), "%d  (B)" % inventory.scrolls, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.65, 0.8, 1.0))
