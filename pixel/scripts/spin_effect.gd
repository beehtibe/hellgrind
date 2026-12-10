class_name SpinEffect
extends Node2D
## Rastro em arco atras da lamina e poeira escura saindo dos pes durante o giro.

const SWEEP := 3.9            # radianos de rastro
const SEGMENTS := 30
const BLADE := 1.6            # alcance da ponta da espada
const BLADE_Y := 1.2
const BLADE_ANGLE := -1.35    # a espada sai pelo lado direito

var player                    # o Player ou o RemoteHero de outro jogador
var color := Color(0.7, 0.82, 1.0)
var reach := 3.72             # raio da area atingida pelo giro

var _back := Node2D.new()
var _front := Node2D.new()
var _dust := Node2D.new()
var _puffs: Array = []        # [posicao, velocidade, idade, tamanho]
var _strength := 0.0
var _emit := 0.0


func setup(stage: Node2D) -> void:
	for node in [_back, _front]:
		node.material = Iso.additive()
	_back.z_index = -1
	_front.z_index = 2
	_dust.z_index = 1
	add_child(_back)
	add_child(_front)
	add_child(_dust)
	_back.draw.connect(func(): _draw_trail(_back, true))
	_front.draw.connect(func(): _draw_trail(_front, false))
	_dust.draw.connect(_draw_dust)
	stage.add_sibling(self)


func advance(delta: float) -> void:
	var spinning: bool = player.state == Player.State.SPIN
	_strength = move_toward(_strength, 1.0 if spinning else 0.0, delta * 5.0)
	if spinning:
		_emit += delta * 46.0
		while _emit >= 1.0:
			_emit -= 1.0
			var angle := randf() * TAU
			var out := Vector3(cos(angle), 0, sin(angle))
			_puffs.append([player.pos + out * randf_range(0.1, 0.3) + Vector3.UP * 0.05,
					out * randf_range(0.5, 1.2) + Vector3.UP * randf_range(0.1, 0.5), 0.0, randi_range(2, 4)])
	for puff in _puffs:
		puff[0] += puff[1] * delta
		puff[1] *= exp(-2.2 * delta)
		puff[2] += delta
	_puffs = _puffs.filter(func(p): return p[2] < 0.65)
	_back.queue_redraw()
	_front.queue_redraw()
	_dust.queue_redraw()


func _draw_dust() -> void:
	for puff in _puffs:
		var t: float = puff[2] / 0.65
		var size: float = puff[3] + roundf(t * 3.0)
		var at := Iso.to_screen(puff[0]).round() - Vector2(size, size * 0.6) * 0.5
		var shade := Color(0.12, 0.095, 0.07, 0.7 * (1.0 - t))
		_dust.draw_rect(Rect2(at, Vector2(size, roundf(size * 0.65))), shade)
		_dust.draw_rect(Rect2(at + Vector2(1, -1), Vector2(maxf(size - 2.0, 1.0), roundf(size * 0.65) + 2.0)), shade)


func _draw_trail(node: Node2D, behind: bool) -> void:
	if _strength <= 0.01:
		return
	var head: float = player.spin_angle + BLADE_ANGLE
	# Rastro forte junto a lamina; o anel de cortes marca o limite da area atingida.
	_arc(node, behind, head, BLADE * 0.5, BLADE, BLADE_Y - 0.07, BLADE_Y, 0.0, 0.6)
	if behind:
		var ring := Iso.frames("redemoinho")[int(Time.get_ticks_msec() / 70) % 4]
		var size := ring.get_size() * (reach * 2.0 * Iso.PPM / ring.get_width())
		var middle: Vector2 = Iso.to_screen(player.pos + Vector3.UP * 0.4)
		node.draw_texture_rect(ring, Rect2(middle - size * 0.5, size), false, Color(color, 0.55 * _strength))


## Faixa curva atras da lamina, de um raio ao outro, sumindo ao longo do rastro.
func _arc(node: Node2D, behind: bool, head: float, near: float, far: float, near_y: float, far_y: float, near_alpha: float, far_alpha: float) -> void:
	for i in SEGMENTS:
		var middle := head + SWEEP * (i + 0.5) / SEGMENTS
		if (cos(middle) < 0.0) != behind:
			continue
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		for corner in [[i, true], [i + 1, true], [i + 1, false], [i, false]]:
			var t := float(corner[0]) / SEGMENTS
			var angle := head + SWEEP * t
			var around := Vector3(sin(angle), 0, cos(angle))
			var outer: bool = corner[1]
			var height := (far_y if outer else near_y) - t * 0.12
			points.append(Iso.to_screen(player.pos + around * (far if outer else near) + Vector3.UP * height))
			colors.append(Color(color, pow(1.0 - t, 1.7) * _strength * (far_alpha if outer else near_alpha)))
		if Geometry2D.triangulate_polygon(points).size() > 0:
			node.draw_polygon(points, colors)
