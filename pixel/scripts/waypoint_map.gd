class_name WaypointMap
extends Control
## O mapa do waypoint: terreno pintado, a vila, os dez mapas de um ato e a DG de cada um.
## No Ato 1 a estrada vai em zigue-zague para a direita; no Ato 2 sobe em espiral ate a catedral no centro.
## Os atos ficam numa coluna a esquerda do mapa; o 2 destranca quando o ultimo chefe do 1 cai, e os que ainda nao existem ficam com cadeado.
## Os waypoints despertos acendem e levam o heroi; os outros ficam apagados.
## Arte (ChatGPT): assets/ui/waypoint_fundo.png e waypoint_fundo_ato2.png (terrenos) e assets/ui/waypoint/<dg>.png (a entrada de cada DG).

const SIZE := Vector2(1240.0, 637.0)
const FOLDER := "res://assets/ui/waypoint/"
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const BLUE := Color(0.4, 0.72, 1.0)
const GREY := Color(0.55, 0.55, 0.58)
const RED := Color(0.85, 0.22, 0.18)
const GREEN := Color(0.45, 0.9, 0.5)
const FRIEND := Color(0.45, 1.0, 0.55)    # os companheiros de grupo
const ICON := 34.0                # altura do botao de cada mapa, em pixels da janela de 1240
const ENTRANCE := 60.0            # altura do desenho de uma DG
const ACT_TABS := 5               # botoes de ato na lateral
const TAB := 96.0                 # largura de cada um
const SIDE := TAB + 12.0          # faixa reservada para eles, de cada lado da janela

var journey: Journey
var current := ""
var stone := ""                   # a pedra em uso: o id do mapa, ou "id:fim" na do final
var anchor := Vector3.INF         # afastar-se daqui fecha o mapa
var on_pick := Callable()         # recebe o id do destino
var target := ""                  # lugar onde a missao pede para ir (marcado no mapa)
var guide := false                # so mostrando o destino da missao: nao viaja
var act := 1                      # aba aberta

# Ato 2, em fracoes da janela e na ordem da campanha: [mapa, DG dele]. Cada ponto cai no bioma pintado.
const SPIRAL_VILLAGE := Vector2(0.125, 0.855)
const SPIRAL := [
	[Vector2(0.29, 0.80), Vector2(0.225, 0.90)],     # charneca
	[Vector2(0.52, 0.825), Vector2(0.635, 0.875)],   # floresta em brasas
	[Vector2(0.775, 0.775), Vector2(0.90, 0.875)],   # brejo
	[Vector2(0.855, 0.545), Vector2(0.94, 0.65)],    # tundra
	[Vector2(0.845, 0.32), Vector2(0.935, 0.215)],   # jardim da penumbra
	[Vector2(0.685, 0.265), Vector2(0.69, 0.135)],   # campos carmesins
	[Vector2(0.27, 0.27), Vector2(0.27, 0.125)],     # prismas
	[Vector2(0.115, 0.425), Vector2(0.07, 0.265)],   # cemiterio de ferro
	[Vector2(0.31, 0.52), Vector2(0.185, 0.64)],     # penhascos
	[Vector2(0.47, 0.645), Vector2(0.535, 0.37)],    # escadaria; a DG e a catedral
]

var _time := 0.0
var _backgrounds := {}            # ato -> terreno pintado
var _icons := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 8
	visible = false
	for which in [1, 2]:
		var file := "res://assets/ui/waypoint_fundo%s.png" % ("" if which == 1 else "_ato%d" % which)
		if ResourceLoader.exists(file):
			_backgrounds[which] = load(file)


func open(here: String, at: Vector3, pick: Callable, using := "") -> void:
	current = here
	stone = using if using != "" else here
	anchor = at
	on_pick = pick
	guide = false
	# Na vila abre no ato mais avancado; no campo, no ato onde o heroi esta.
	act = Campaign.act_of(here) if here != "vila" else (2 if unlocked(2) else 1)
	visible = true
	queue_redraw()


## Abre so para mostrar o destino da missao (sem viajar).
func open_guide(here: String, to: String) -> void:
	current = here
	stone = here
	target = to
	guide = true
	act = Campaign.act_of(to if to != "vila" else here)
	anchor = Vector3.INF
	on_pick = Callable()
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func panel_rect() -> Rect2:
	var view := get_viewport_rect().size
	var k := minf(1.0, minf((view.x - 24.0) / (SIZE.x + SIDE * 2.0), (view.y - 24.0) / SIZE.y))
	var fit := SIZE * k
	return Rect2(((view - fit) * Vector2(0.5, 0.45)).floor(), fit)


## Quanto a janela esta reduzida em relacao ao tamanho cheio.
func _k() -> float:
	return panel_rect().size.x / SIZE.x


func is_over(point: Vector2) -> bool:
	return visible and (panel_rect().has_point(point) or range(1, ACT_TABS + 1).any(func(which): return _tab(which).has_point(point)))


## O ato ja foi aberto? (chefe final do anterior derrubado, ou alguma pedra dele desperta)
func unlocked(which: int) -> bool:
	if which <= 1:
		return true
	if which > Campaign.ACTS:
		return false
	var last: String = Campaign.maps_of(which - 1)[-1]
	return journey.bosses.has(Campaign.AREAS[last].dg) or Campaign.maps_of(which).any(func(id): return awake(id))


## Botao de um ato: em coluna, do 1 (em cima) ao 5, a esquerda da janela.
func _tab(which: int) -> Rect2:
	var panel := panel_rect()
	var k := _k()
	var art := _icon("ato_normal")
	var size := Vector2(TAB, TAB * art.get_height() / art.get_width()) * k
	var step := size.y + 12.0 * k
	var top := (panel.size.y - step * ACT_TABS + 12.0 * k) * 0.5
	return Rect2((panel.position + Vector2(-SIDE * k, top + (which - 1) * step)).round(), size)


## Os nomes dos companheiros de grupo que estao neste lugar.
func friends_at(id: String) -> Array:
	var list: Array = []
	if Net.online() and not Net.party.is_empty():
		for peer: int in Net.party.members:
			var who: Dictionary = Net.roster.get(peer, {})
			if peer != Net.my_id() and who.get("area", "") == id:
				list.append(who.name)
	return list


## Todos os lugares do mapa: id, onde fica na tela, se e uma DG.
## No Ato 1 os mapas seguem em zigue-zague; no Ato 2, a espiral. Cada DG fica para fora, longe da estrada.
func places() -> Array:
	var list: Array = []
	var panel := panel_rect()
	var village := SPIRAL_VILLAGE if act == 2 else Vector2(0.078, 0.54)
	list.append({"id": "vila", "at": panel.position + village * panel.size, "dg": false})
	var maps: Array = Campaign.maps_of(act)
	for i in maps.size():
		var up := i % 2 == 0
		var spot: Vector2 = SPIRAL[i][0] if act == 2 else Vector2(0.195 + i * 0.0763, 0.47 if up else 0.62)
		var id: String = maps[i]
		list.append({"id": id, "at": panel.position + spot * panel.size, "dg": false})
		var out: Vector2 = SPIRAL[i][1] if act == 2 else Vector2(spot.x, 0.26 if up else 0.80)
		list.append({"id": Campaign.AREAS[id].dg, "at": panel.position + out * panel.size, "dg": true, "map": id})
	return list


func awake(id: String) -> bool:
	return journey.waypoints.has(id)


func _reach(place: Dictionary) -> float:
	return (ENTRANCE if place.dg else ICON) * 0.5 * _k() + (2.0 if place.dg else 6.0)


## O destino sob o ponteiro, ou "".
func place_at(point: Vector2) -> String:
	for place in places():
		if place.at.distance_to(point) <= _reach(place):
			return place.id
	return ""


func hovered_place(point: Vector2) -> Dictionary:
	for place in places():
		if place.at.distance_to(point) <= _reach(place):
			return place
	return {}


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or not event.pressed:
		return
	if not is_over(event.position):
		if event.button_index == MOUSE_BUTTON_LEFT:
			close()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	for which in range(1, ACT_TABS + 1):
		if _tab(which).has_point(event.position):
			if unlocked(which):
				act = which
				queue_redraw()
			return
	var id := _end_at(event.position)
	if id == "":
		id = place_at(event.position)
	if not guide and id != "" and id != stone and awake(id):
		close()
		if on_pick.is_valid():
			on_pick.call(id)


## O botaozinho da pedra do final, ao lado do mapa (so depois de despertada).
func _end_spot(place: Dictionary) -> Vector2:
	return place.at + Vector2(23.0, 10.0) * _k()


## "id:fim" sob o ponteiro, ou "".
func _end_at(point: Vector2) -> String:
	for place in places():
		if not place.dg and awake(place.id + ":fim") and _end_spot(place).distance_to(point) <= 11.0 * _k():
			return place.id + ":fim"
	return ""


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var file := FOLDER + name + ".png"
		_icons[name] = load(file) if ResourceLoader.exists(file) else null
	return _icons[name]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var panel := panel_rect()
	var k := _k()
	draw_rect(panel.grow(4), Color(0, 0, 0, 0.6))
	if _backgrounds.has(act):
		draw_texture_rect(_backgrounds[act], panel, false)
	else:
		draw_rect(panel, Color(0.06, 0.05, 0.05, 0.97))
		draw_rect(panel, BRONZE, false, 3.0)
	_centered(font, panel.position + Vector2(panel.size.x * 0.5, 74.0 * k), "Waypoint", int(36 * k), GOLD)
	_centered(font, panel.position + Vector2(panel.size.x * 0.5, 100.0 * k), ("Destino da missão" if guide else "Escolha o destino da pedra"), int(15 * k), PARCHMENT)
	var mouse := get_viewport().get_mouse_position()
	var spots := {}
	for place in places():
		spots[place.id] = place
	# estrada principal e ramais das DGs
	for which in range(1, ACT_TABS + 1):
		_draw_tab(font, which, mouse)
	var maps: Array = Campaign.maps_of(act)
	var road: Array = ["vila"] + maps
	var points: Array = road.map(func(id): return spots[id].at)
	for i in road.size() - 1:
		var lit := awake(road[i]) and awake(road[i + 1])
		if act == 2:
			_curve(points[maxi(i - 1, 0)], points[i], points[i + 1], points[mini(i + 2, points.size() - 1)], lit)
		else:
			_road(points[i], points[i + 1], lit, false)
	for id in maps:
		var from: Vector2 = spots[id].at
		var to: Vector2 = spots[Campaign.AREAS[id].dg].at
		if act == 2:
			_curve(from, from, to, to, awake(id) and awake(Campaign.AREAS[id].dg))       # com contorno, para aparecer na pintura escura
		else:
			_road(from, to, awake(id) and awake(Campaign.AREAS[id].dg), true)
	var pointed := hovered_place(mouse)
	# Quem esta embaixo e desenhado depois, para ficar na frente.
	var ordered: Array = places()
	ordered.sort_custom(func(a, b): return a.at.y < b.at.y)
	for place in ordered:
		var hover: bool = not pointed.is_empty() and pointed.id == place.id
		_place(font, place, hover)
	var end := _end_at(mouse)
	for place in ordered:
		if not place.dg and awake(place.id + ":fim"):
			var spot := _end_spot(place)
			var over: bool = end == place.id + ":fim"
			draw_circle(spot, 10.0 * k, Color(0, 0, 0, 0.7))
			draw_circle(spot, 8.0 * k, BLUE if over else BLUE.darkened(0.25))
			draw_arc(spot, 8.0 * k, 0.0, TAU, 20, GOLD if over else BRONZE, 2.0)
			_centered(font, spot + Vector2(0, 4.0 * k), "F", int(11 * k), Color.WHITE)
	# Por ultimo, para nada cobrir quem e do grupo.
	for place in ordered:
		_friends(font, place)
	_footer(font, pointed, end)


## Um botao de ato. O trancado fica apagado, com o cadeado do desenho no meio e o nome embaixo dele.
func _draw_tab(font: Font, which: int, mouse: Vector2) -> void:
	var tab := _tab(which)
	var k := _k()
	var label := "ATO %d" % which
	if not unlocked(which):
		draw_texture_rect(_icon("ato_trancado"), tab, false, Color(0.72, 0.72, 0.76, 0.92))
		_centered(font, Vector2(tab.get_center().x, tab.end.y - 12.0 * k), label, int(13 * k), GREY)
		return
	var chosen := which == act
	var over := tab.has_point(mouse)
	draw_texture_rect(_icon("ato_aceso" if chosen else "ato_normal"), tab, false, Color(1.25, 1.2, 1.15) if over and not chosen else Color.WHITE)
	_centered(font, tab.get_center() + Vector2(0, 8.0 * k), label, int(22 * k), GOLD if chosen or over else PARCHMENT)
	# Companheiro em outro ato: o bonequinho no botao dele diz onde procurar.
	if not chosen and (Campaign.maps_of(which).any(func(id): return not friends_at(id).is_empty() or not friends_at(Campaign.AREAS[id].dg).is_empty())):
		_pawn(Vector2(tab.end.x - 10.0 * k, tab.end.y - 4.0 * k), k * 0.9, FRIEND)


func _road(a: Vector2, b: Vector2, lit: bool, branch: bool) -> void:
	var color := Color(BLUE, 0.95) if lit else Color(0.95, 0.78, 0.4, 0.75 if not branch else 0.55)
	var length := a.distance_to(b)
	var step := 11.0 * _k()
	var count := maxi(int(length / step), 1)
	for i in range(1, count):
		draw_circle(a.lerp(b, float(i) / count), (2.0 if branch else 2.6) * _k(), color)


## Um trecho curvo de `a` ate `b`, suavizado pelos vizinhos: e o que faz a estrada girar em espiral.
func _curve(before: Vector2, a: Vector2, b: Vector2, after: Vector2, lit: bool) -> void:
	var color := Color(BLUE, 0.95) if lit else Color(0.95, 0.78, 0.4, 0.85)
	var count := maxi(int(a.distance_to(b) / (11.0 * _k())), 1)
	for i in range(1, count):
		var at := a.cubic_interpolate(b, before, after, float(i) / count)
		draw_circle(at, 3.6 * _k(), Color(0, 0, 0, 0.55))
		draw_circle(at, 2.6 * _k(), color)


## Uma DG: o desenho da entrada, colorido e com a gema azul quando o waypoint dela esta desperto;
## apagado, com a gema escura, quando nao. O visto verde diz que o chefe ja caiu. Devolve o topo do desenho.
func _entrance(place: Dictionary, hover: bool) -> float:
	var id: String = place.id
	var at: Vector2 = place.at
	var k := _k()
	var lit := awake(id)
	# As DGs do Ato 2 usam o desenho da DG parecida do Ato 1 (o mesmo `loot`).
	var art := _icon(Campaign.AREAS[id].get("loot", id))
	var high := ENTRANCE * k * (1.12 if hover else 1.0)
	var size := art.get_size() * (high / art.get_height())
	var corner := (at - size * 0.5).round()
	if lit:
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		draw_set_transform(at + Vector2(0, size.y * 0.25), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, size.x * (0.62 + 0.05 * pulse), Color(BLUE, 0.28))
		draw_arc(Vector2.ZERO, size.x * (0.62 + 0.05 * pulse), 0.0, TAU, 32, Color(BLUE, 0.9), 3.0 * k)
		draw_set_transform(Vector2.ZERO)
	var tint := Color.WHITE if lit else (Color(0.6, 0.6, 0.65) if hover else Color(0.36, 0.36, 0.44))
	draw_texture_rect(art, Rect2(corner, size), false, tint)
	var gem := Vector2(at.x, corner.y + size.y - 3.0 * k)
	var r := 8.0 * k
	draw_circle(gem, r + 3.0 * k, Color(0, 0, 0, 0.7))
	draw_circle(gem, r, (BLUE if hover else BLUE.darkened(0.2)) if lit else Color(0.07, 0.065, 0.07))
	if lit:
		draw_circle(gem + Vector2(-r * 0.25, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.45))
	draw_arc(gem, r + 1.0 * k, 0.0, TAU, 24, GOLD if (hover and lit) else (BRONZE if lit else Color(0.32, 0.28, 0.25)), 2.0)
	if journey.bosses.has(id):
		_badge(corner + Vector2(size.x - 3.0 * k, 6.0 * k), GREEN, k * 0.8, "check")
	return corner.y


## Um mapa (ou a vila): um botaozinho redondo. Escuro quando o waypoint nao foi pego; o bonequinho marca onde o heroi esta.
func _place(font: Font, place: Dictionary, hover: bool) -> void:
	var id: String = place.id
	var at: Vector2 = place.at
	var k := _k()
	var here := id == current
	var lit := id == "vila" or awake(id)
	var r := 14.0 * k
	var under := r              # quanto o desenho desce do centro (a placa do nome vem abaixo)
	if place.dg:
		r = at.y - _entrance(place, hover)
		under = r + 6.0 * k
	else:
		draw_circle(at + Vector2(0, 2.0 * k), r + 3.0 * k, Color(0, 0, 0, 0.6))
		draw_circle(at, r + 2.0 * k, Color(0.3, 0.22, 0.12) if lit else Color(0.14, 0.12, 0.11))
		draw_circle(at, r, (BLUE.darkened(0.25) if not hover else BLUE) if lit else Color(0.07, 0.065, 0.07))
		if lit:
			draw_circle(at + Vector2(-r * 0.25, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.35))
		draw_arc(at, r + 2.0 * k, 0.0, TAU, 28, GOLD if (hover and lit) else (BRONZE if lit else Color(0.25, 0.22, 0.2)), 2.0)
	if here:
		_pawn(at + Vector2(0, -r - 4.0 * k + 2.0 * k * sin(_time * 3.0)), k)
	if id == target:
		var bounce := 3.0 * sin(_time * 4.0)
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_arc(at, (r if not place.dg else r + 4.0 * k) + (6.0 + 6.0 * pulse) * k, 0.0, TAU, 32, Color(GOLD, 0.9 - 0.5 * pulse), 2.5)
		var tip := at + Vector2(0, -r - 8.0 * k + bounce)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -14) * k, tip + Vector2(9, -14) * k]), Color(0.05, 0.03, 0.03))
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -2 * k), tip + Vector2(-6.5, -12.5) * k, tip + Vector2(6.5, -12.5) * k]), Color(0.95, 0.25, 0.2))
		_centered(font, tip + Vector2(0, -20.0 * k), "MISSÃO", int(12 * k), Color(1.0, 0.88, 0.5))
	if hover:
		var label := Campaign.name_of(id)
		var size_px := int(14 * k)
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + 22.0 * k
		var plate := Rect2(Vector2(at.x - width * 0.5, at.y + under + 8.0 * k), Vector2(width, 22.0 * k))
		draw_rect(plate.grow(2), Color(0, 0, 0, 0.55))
		draw_rect(plate, Color(0.09, 0.065, 0.05, 0.94))
		draw_rect(plate, GOLD, false, 2.0)
		draw_string(font, plate.position + Vector2(11.0 * k, 16.0 * k), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, PARCHMENT)


## Um bonequinho verde com o nome para cada companheiro, aos lados do lugar (o meio e o meu).
func _friends(font: Font, place: Dictionary) -> void:
	var names := friends_at(place.id)
	var k := _k()
	var side := ENTRANCE * 0.5 if place.dg else ICON * 0.5
	for i in names.size():
		var way := -1.0 if i % 2 == 0 else 1.0
		var bob := 2.0 * sin(_time * 3.0 + i + 1.0)
		var foot: Vector2 = place.at + Vector2(way * (side + 6.0 + 4.0 * (i / 2)), 4.0 - 28.0 * (i / 2) + bob) * k
		_pawn(foot, k, FRIEND)
		_centered(font, foot + Vector2(way * 6.0, 14.0) * k, names[i], int(12 * k), FRIEND)


## Bonequinho em cima do botao: a base do corpo fica em `foot`.
func _pawn(foot: Vector2, k: float, color := GOLD) -> void:
	var ink := Color(0.05, 0.03, 0.03)
	var body := PackedVector2Array([foot, foot + Vector2(-6, -13) * k, foot + Vector2(6, -13) * k])
	draw_circle(foot + Vector2(0, -19) * k, 6.5 * k, ink)
	draw_circle(foot + Vector2(0, -19) * k, 5.0 * k, color)
	draw_colored_polygon(PackedVector2Array([foot + Vector2(0, 1.5) * k, foot + Vector2(-8, -13) * k, foot + Vector2(8, -13) * k]), ink)
	draw_colored_polygon(body, color)


func _diamond(at: Vector2, s: float, color: Color, lit: bool, pulse: float) -> void:
	if lit:
		draw_circle(at, s * (1.6 + 0.4 * pulse), Color(color, 0.18))
	var shape := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)])
	draw_colored_polygon(shape, color if lit else Color(0.4, 0.4, 0.43))
	shape.append(shape[0])
	draw_polyline(shape, Color(0.9, 0.97, 1.0) if lit else Color(0.2, 0.2, 0.22), 1.6)


func _badge(at: Vector2, color: Color, k: float, glyph: String) -> void:
	var r := 11.0 * k
	draw_circle(at, r + 2.0, Color(0, 0, 0, 0.7))
	draw_circle(at, r, Color(color, 0.95))
	var ink := Color(0.08, 0.04, 0.03)
	match glyph:
		"lock":
			draw_rect(Rect2(at + Vector2(-4, -1) * k, Vector2(8, 6) * k), ink)
			draw_arc(at + Vector2(0, -1) * k, 3.2 * k, PI, TAU, 10, ink, 1.8)
		"check":
			draw_polyline(PackedVector2Array([at + Vector2(-4, 0) * k, at + Vector2(-1, 3) * k, at + Vector2(5, -4) * k]), ink, 2.4)
		"home":
			draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 0) * k, at + Vector2(0, -6) * k, at + Vector2(6, 0) * k]), ink)
			draw_rect(Rect2(at + Vector2(-4, 0) * k, Vector2(8, 5) * k), ink)


func _footer(font: Font, pointed: Dictionary, end: String) -> void:
	var panel := panel_rect()
	var k := _k()
	var at := panel.position + Vector2(panel.size.x * 0.5, panel.size.y * 0.935)
	var text := "Passe o mouse sobre um lugar"
	if end != "":
		text = "%s  ·  pedra do final" % Campaign.name_of(end.get_slice(":", 0))
		text += "  ·  você está nela" if end == stone else ("" if guide else "  ·  clique para ir")
	elif not pointed.is_empty():
		var id: String = pointed.id
		var spec: Dictionary = Campaign.AREAS.get(id, {})
		if id == "vila":
			text = "Vila  ·  lugar seguro" + ("" if id == current else "  ·  clique para ir")
		else:
			if pointed.dg:
				text = "%s  ·  nível %d  ·  chefe: %s" % [spec.name, Progress.scaled_level(Campaign.level_of(id)), spec.boss[1]]
			else:
				text = "%s  ·  monstros nível %d" % [spec.name, Progress.scaled_level(Campaign.level_of(id))]
			if id == stone:
				text += "  ·  você está aqui"
			elif awake(id):
				text += "  ·  clique para ir"
			else:
				text += "  ·  passe pela pedra para despertá-la"
		if Campaign.resist_need(id) > 0:
			text += "  ·  pede %d%% de resistência" % Campaign.resist_need(id)
	var size_px := int(16 * k)
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var strip := Rect2(at - Vector2((text_width + 60.0 * k) * 0.5, 16.0 * k), Vector2(text_width + 60.0 * k, 32.0 * k))
	draw_rect(strip, Color(0.78, 0.62, 0.38, 0.97))
	draw_rect(strip, Color(0.35, 0.22, 0.1), false, 2.0)
	draw_string(font, at + Vector2(-text_width * 0.5, 6.0 * k), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.2, 0.12, 0.05))


func _centered(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
