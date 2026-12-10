class_name Minimap
extends Control
## Mapa redondo no canto superior direito. Usa o que o Automap ja descobriu.
## Na linha do nome da area vai a dificuldade: a caveira do Monumento, pequena, e o nome na cor dela.

const RADIUS := 104.0
const SIZE := Vector2(RADIUS, RADIUS) * 2.0
const LABEL := 26.0                     # faixa do nome da area, embaixo do circulo
const MARGIN := 16.0
const FACTOR := 0.42                    # em relacao ao mapa grande
const REDRAW := 1.0 / 20.0              # nao precisa redesenhar a cada quadro
const SKULL := 18.0                     # altura da caveira da dificuldade
const SKULLS := ["normal", "dificil", "pesadelo", "calvario", "inferno"]

var automap: Automap
var inventory: Inventory

var _mask := Control.new()              # o circulo que recorta o mapa
var _map := Control.new()
var _frame := Control.new()
var _wait := 0.0
var _skulls: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mask.size = SIZE
	_map.size = SIZE
	for node in [_mask, _map, _frame]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mask)
	_mask.add_child(_map)
	add_child(_frame)
	_mask.draw.connect(func(): _mask.draw_circle(SIZE * 0.5, RADIUS, Color.WHITE))
	_map.draw.connect(_draw_map)
	_frame.draw.connect(_draw_frame)
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR     # a caveira e reduzida
	for skull in SKULLS:
		_skulls.append(load("res://assets/ui/dificuldade/caveira_%s.png" % skull))


## Area ocupada na tela (circulo e nome).
func panel_rect() -> Rect2:
	return Rect2(Vector2(get_viewport_rect().size.x - SIZE.x - MARGIN, MARGIN), SIZE + Vector2(0, LABEL))


func center() -> Vector2:
	return panel_rect().position + SIZE * 0.5


func is_over(point: Vector2) -> bool:
	return visible and point.distance_to(center()) <= RADIUS + 5.0


# Clicar no minimapa nao faz o boneco andar.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and is_over(event.position) and inventory.held.is_empty():
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_wait -= delta
	if not visible or _wait > 0.0:
		return
	_wait = REDRAW
	_mask.position = panel_rect().position
	_map.queue_redraw()
	_frame.queue_redraw()


func _draw_map() -> void:
	_map.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.015, 0.035, 0.05, 0.82))
	var player := automap.player
	var here := Vector2(player.pos.x, player.pos.z) * Automap.SCALE
	_map.draw_set_transform((SIZE * 0.5 - here * FACTOR).round(), 0.0, Vector2.ONE * FACTOR)
	automap.draw_land(_map, 1.0 / FACTOR, 0.55)
	for mark in automap.marks:
		if automap.is_seen(mark[0]):
			_map.draw_circle(Vector2(mark[0].x, mark[0].z) * Automap.SCALE, 4.0 / FACTOR, mark[1])
	for monster in automap.bestiary.monsters:
		if Iso.flat(monster.pos, player.pos) < Automap.SIGHT:
			var color := Color(1.0, 0.65, 0.15) if monster.champion else Color(0.95, 0.2, 0.15)
			var radius := (4.0 if monster.champion else 2.2) / FACTOR
			_map.draw_circle(Vector2(monster.pos.x, monster.pos.z) * Automap.SCALE, radius, color)
	_map.draw_set_transform(Vector2.ZERO)
	# Companheiro fora do alcance do minimapa fica preso na borda, apontando o rumo.
	for other: RemoteHero in automap.party_here():
		var away := (Vector2(other.pos.x, other.pos.z) * Automap.SCALE - here) * FACTOR
		var at := SIZE * 0.5 + away.limit_length(RADIUS - 8.0)
		_map.draw_circle(at, 5.5, Color(0, 0, 0, 0.85))
		_map.draw_circle(at, 4.0, Automap.FRIEND)
	# Objetivo da missao: sempre aparece, preso na borda quando esta longe.
	for mark in automap.marks:
		if mark.size() > 3:
			var away := (Vector2(mark[0].x, mark[0].z) * Automap.SCALE - here) * FACTOR
			var at := SIZE * 0.5 + away.limit_length(RADIUS - 8.0)
			_map.draw_circle(at, 6.5, Color(0, 0, 0, 0.85))
			_map.draw_circle(at, 5.0, mark[1])
	automap.draw_arrow(_map, SIZE * 0.5, 0.65)


func _draw_frame() -> void:
	var middle := center()
	var bronze := Color(0.55, 0.4, 0.22)
	_frame.draw_arc(middle, RADIUS + 3.5, 0.0, TAU, 96, Color(0, 0, 0, 0.9), 3.0)
	_frame.draw_arc(middle, RADIUS + 0.5, 0.0, TAU, 96, bronze, 4.0)
	_frame.draw_arc(middle, RADIUS - 2.5, 0.0, TAU, 96, Color(0, 0, 0, 0.7), 2.0)
	# Quatro cravos no aro.
	for i in 4:
		var rivet := middle + Vector2.RIGHT.rotated(TAU * i / 4.0) * (RADIUS + 1.0)
		_frame.draw_circle(rivet, 5.5, Color(0, 0, 0, 0.9))
		_frame.draw_circle(rivet, 3.8, Color(0.86, 0.68, 0.38))
	var font := ThemeDB.fallback_font
	var zone := Progress.zone(automap.player.pos)
	_draw_label(font, "·  %s  ·  Nv %d" % [zone[2], zone[1]])


## "[caveira] Pesadelo  ·  Vila  ·  Nv 1", centrado embaixo do circulo.
func _draw_label(font: Font, place: String) -> void:
	var mode := Progress.mode()
	var skull: Texture2D = _skulls[Progress.difficulty]
	var icon := Vector2(skull.get_width() * SKULL / skull.get_height(), SKULL)
	var level: String = mode.name + "  "
	var level_width := font.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var total := icon.x + 4.0 + level_width + font.get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var at := Vector2(minf(center().x - total * 0.5, get_viewport_rect().size.x - total - 6.0), panel_rect().end.y - 4).round()
	_frame.draw_texture_rect(skull, Rect2(at + Vector2(0, -14), icon), false)
	at.x += icon.x + 4.0
	for part in [[level, mode.color], [place, Color(0.93, 0.82, 0.55)]]:
		_frame.draw_string_outline(font, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
		_frame.draw_string(font, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, part[1])
		at.x += level_width
