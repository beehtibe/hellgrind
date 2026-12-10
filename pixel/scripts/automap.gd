class_name Automap
extends Control
## Mapa por cima do jogo (Tab): as bordas do caminho vao aparecendo conforme o heroi explora.

const STEP := 0.4                       # metros entre amostras
const TOWN := Rect2(-14.0, -16.0, 94.0, 32.0)
const OLD_COLUMNS := 165                # largura do mapa antes de o jardim dobrar
const SIGHT := 12.0                     # ate onde o heroi descobre
const SCALE := Vector2(15.0, 11.0)      # pixels por metro (x, z)
const FRIEND := Color(0.4, 1.0, 0.5)    # bolinha de quem e do grupo

enum Kind { FREE, WALL, OBJECT, WATER }
const COLORS := {Kind.WALL: Color(0.52, 0.82, 0.95, 0.95), Kind.OBJECT: Color(0.78, 0.72, 0.9, 0.75), Kind.WATER: Color(0.25, 0.55, 1.0, 0.95)}
const WIDTHS := {Kind.WALL: 3.0, Kind.OBJECT: 1.3, Kind.WATER: 2.0}

## Quadrados em marcha: cantos solidos (1 = cima-esq, 2 = cima-dir, 4 = baixo-dir, 8 = baixo-esq) -> tracos.
const TOP := Vector2(0.5, 0.0)
const RIGHT := Vector2(1.0, 0.5)
const BOTTOM := Vector2(0.5, 1.0)
const LEFT := Vector2(0.0, 0.5)
const CASES := {
	1: [LEFT, TOP], 2: [TOP, RIGHT], 3: [LEFT, RIGHT], 4: [RIGHT, BOTTOM], 5: [LEFT, TOP, RIGHT, BOTTOM],
	6: [TOP, BOTTOM], 7: [LEFT, BOTTOM], 8: [BOTTOM, LEFT], 9: [TOP, BOTTOM], 10: [TOP, RIGHT, BOTTOM, LEFT],
	11: [RIGHT, BOTTOM], 12: [LEFT, RIGHT], 13: [TOP, RIGHT], 14: [LEFT, TOP],
}

var world: World
var player: Player
var bestiary: Bestiary
var seen := PackedByteArray()           # quadrados ja descobertos
var area := TOWN                        # o lugar desenhado: a masmorra ou a instancia
var marks: Array = []                   # [ponto, cor, nome] do que vale marcar aqui
var friends := Callable()               # online: os companheiros do grupo neste mapa
var pan := Vector2.ZERO                 # quanto as setas arrastaram o mapa

var _columns := 0
var _rows := 0
var _kinds := PackedByteArray()         # o que ha em cada amostra
var _lines := {}                        # tipo -> pontos (em pixels do mapa)
var _floor: Image
var _floor_texture: ImageTexture
var _last := Vector3.INF
var _walkable := 0
var _found := 0
var _clock := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	use(Village.area())


## Troca o lugar desenhado e comeca com ele todo escondido.
func use(place: Rect2) -> void:
	area = place
	_columns = int(area.size.x / STEP)
	_rows = int(area.size.y / STEP)
	_found = 0
	_walkable = 0
	_survey()
	seen = PackedByteArray()
	seen.resize(_columns * _rows)
	_reset_drawing()
	_last = Vector3.INF


## Anota uma vez o que e chao, muro, objeto ou agua.
func _survey() -> void:
	_kinds.resize((_columns + 1) * (_rows + 1))
	var inner: Array = []
	for room in [Rect2(-13, -13, 26, 26), Rect2(12, -2.2, 12, 4.4)]:
		inner.append(room.grow(-0.45))
	for y in _rows + 1:
		for x in _columns + 1:
			var p := area.position + Vector2(x, y) * STEP
			var kind := Kind.FREE
			if not world.is_free(Vector3(p.x, 0, p.y), 0.05):
				if p.x < Village.SPLIT:
					kind = Kind.OBJECT if Village.FLOOR.has_point(p) else Kind.WALL
				elif p.x >= Dungeon.SPLIT:
					kind = Kind.OBJECT if world.dungeon != null and world.dungeon.floor_at(p.x, p.y) else Kind.WALL
				elif Vector2(p.x - World.POND.x, p.y - World.POND.z).length() < World.POND_RADIUS + 0.2:
					kind = Kind.WATER
				elif inner.any(func(a): return a.has_point(p)):
					kind = Kind.OBJECT
				else:
					kind = Kind.WALL
			_kinds[y * (_columns + 1) + x] = kind
			if kind == Kind.FREE:
				_walkable += 1


func _reset_drawing() -> void:
	for kind in COLORS:
		_lines[kind] = PackedVector2Array()
	_floor = Image.create(_columns, _rows, false, Image.FORMAT_RGBA8)
	_floor_texture = ImageTexture.create_from_image(_floor)
	_found = 0


## Devolve o que foi descoberto numa partida salva.
func restore(saved: PackedByteArray) -> void:
	if area == TOWN and saved.size() == OLD_COLUMNS * _rows:
		# Partida antiga: a origem e a mesma, so o mapa ficou mais largo.
		var wider := PackedByteArray()
		wider.resize(_columns * _rows)
		for y in _rows:
			for x in OLD_COLUMNS:
				wider[y * _columns + x] = saved[y * OLD_COLUMNS + x]
		saved = wider
	if saved.size() != _columns * _rows:
		return
	_reset_drawing()
	seen = saved.duplicate()
	for y in _rows:
		for x in _columns:
			if seen[y * _columns + x] == 1:
				_uncover(x, y)
	_floor_texture.update(_floor)


func explored() -> float:
	return float(_found) / maxi(_walkable, 1)


func reveal() -> void:
	if Iso.flat(player.pos, _last) < 0.4:
		return
	_last = player.pos
	var center := Vector2(player.pos.x, player.pos.z)
	var reach := ceili(SIGHT / STEP)
	var cell := Vector2i(((center - area.position) / STEP).floor())
	var changed := false
	for y in range(maxi(cell.y - reach, 0), mini(cell.y + reach + 1, _rows)):
		for x in range(maxi(cell.x - reach, 0), mini(cell.x + reach + 1, _columns)):
			var i := y * _columns + x
			if seen[i] == 1 or (area.position + Vector2(x + 0.5, y + 0.5) * STEP).distance_to(center) > SIGHT:
				continue
			seen[i] = 1
			_uncover(x, y)
			changed = true
	if changed:
		_floor_texture.update(_floor)


## Acrescenta ao desenho o chao e as bordas de um quadrado.
func _uncover(x: int, y: int) -> void:
	var wide := _columns + 1
	var corners := [_kinds[y * wide + x], _kinds[y * wide + x + 1], _kinds[(y + 1) * wide + x + 1], _kinds[(y + 1) * wide + x]]
	if corners[0] == Kind.FREE:
		_found += 1
		_floor.set_pixel(x, y, Color(0.6, 0.75, 0.9, 0.13))
	var mask := 0
	var kind := Kind.FREE
	for i in 4:
		if corners[i] != Kind.FREE:
			mask |= 1 << i
			if kind == Kind.FREE or corners[i] == Kind.WATER or (corners[i] == Kind.WALL and kind == Kind.OBJECT):
				kind = corners[i]
	if not CASES.has(mask):
		return
	for point in CASES[mask]:
		_lines[kind].append((area.position + (Vector2(x, y) + point) * STEP) * SCALE)


func _process(delta: float) -> void:
	_clock += delta
	if player == null:
		return
	reveal()
	if visible:
		_slide(delta)
		queue_redraw()
	else:
		pan = Vector2.ZERO


const PAN_SPEED := 700.0                # pixels por segundo


## As setas deslizam o mapa, sem sair do que existe do lugar.
func _slide(delta: float) -> void:
	var way := Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	if way == Vector2.ZERO:
		return
	var here := Vector2(player.pos.x, player.pos.z) * SCALE
	pan = (pan + way * PAN_SPEED * delta).clamp(area.position * SCALE - here, area.end * SCALE - here)


## Os companheiros, no formato de quem chama o desenho (`FRIEND` = verde).
func party_here() -> Array:
	return friends.call() if friends.is_valid() else []


func _draw() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.0, 0.02, 0.05, 0.35))
	# O heroi fica sempre no meio; o mapa anda por baixo dele.
	var here := Vector2(player.pos.x, player.pos.z) * SCALE
	var shift := (view * 0.5 - here - pan).round()
	draw_set_transform(shift)
	draw_land(self)
	for mark in marks:
		if mark.size() > 3 or is_seen(mark[0]):      # o quarto valor marca objetivo de missao
			_mark(mark[0], mark[1], 8.0 if mark.size() > 3 else 6.0, mark[2])
	for monster in bestiary.monsters:
		if Iso.flat(monster.pos, player.pos) < SIGHT:
			if monster.champion:
				_mark(monster.pos, Color(1.0, 0.65, 0.15), 6.0, "")
			else:
				_mark(monster.pos, Color(0.95, 0.2, 0.15), 3.0, "")
	for other: RemoteHero in party_here():
		_mark(other.pos, FRIEND, 6.0, other.display_name)
	draw_set_transform(Vector2.ZERO)

	var middle := (view * 0.5 - pan).round()
	draw_circle(middle, 14.0 + sin(_clock * 4.0) * 2.0, Color(0.3, 0.7, 1.0, 0.22))
	draw_arrow(self, middle, 1.0)

	var zone := Progress.zone(player.pos)
	var font := ThemeDB.fallback_font
	var title: String = zone[2] if Village.contains(player.pos) else "%s  ·  nível %d" % [zone[2], zone[1]]
	var detail := "%d%% explorado      Setas: mover o mapa      Tab: fechar" % roundi(explored() * 100.0)
	_text(font, Vector2(view.x - 24, 36), title, 22, Color(0.93, 0.82, 0.55))
	_text(font, Vector2(view.x - 24, 62), detail, 15, Color(0.75, 0.82, 0.9))


## O chao e as bordas ja descobertos. `thick` compensa quando o desenho esta reduzido.
func draw_land(canvas: CanvasItem, thick := 1.0, weight := 1.0) -> void:
	canvas.draw_texture_rect(_floor_texture, Rect2(area.position * SCALE, Vector2(_columns, _rows) * STEP * SCALE), false)
	for kind in _lines:
		if _lines[kind].size() >= 2:
			canvas.draw_multiline(_lines[kind], Color(0, 0, 0, 0.6), (WIDTHS[kind] * weight + 1.5) * thick)
			canvas.draw_multiline(_lines[kind], COLORS[kind], WIDTHS[kind] * weight * thick)


## A seta que mostra o heroi e para onde ele olha.
func draw_arrow(canvas: CanvasItem, at: Vector2, size_factor: float) -> void:
	var ahead := (Vector2(sin(player.facing), cos(player.facing)) * SCALE).normalized()
	var side := ahead.orthogonal()
	var arrow := PackedVector2Array([at + ahead * 13.0 * size_factor, at + (side * 8.0 - ahead * 7.0) * size_factor,
			at - ahead * 3.0 * size_factor, at + (-side * 8.0 - ahead * 7.0) * size_factor])
	canvas.draw_colored_polygon(arrow, Color(0.95, 0.98, 1.0))
	canvas.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(0, 0, 0, 0.9), 1.5)


func is_seen(at: Vector3) -> bool:
	if not area.has_point(Vector2(at.x, at.z)):
		return false
	var cell := Vector2i(((Vector2(at.x, at.z) - area.position) / STEP).floor())
	return seen[cell.y * _columns + cell.x] == 1


func _mark(at: Vector3, color: Color, radius: float, label: String) -> void:
	var p := Vector2(at.x, at.z) * SCALE
	draw_circle(p, radius + 1.5, Color(0, 0, 0, 0.8))
	draw_circle(p, radius, color)
	if label != "":
		var font := ThemeDB.fallback_font
		draw_string_outline(font, p + Vector2(10, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
		draw_string(font, p + Vector2(10, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


## Texto alinhado pela direita.
func _text(font: Font, right: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := right - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
