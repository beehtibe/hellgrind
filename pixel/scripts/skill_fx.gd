class_name SkillFx
extends RefCounted
## Efeitos das habilidades: poeira, rachaduras, onda de choque, chamas e a redoma do escudo.

var player                  # o Player daqui ou o RemoteHero de outro jogador
var echo := Callable()      # online: (nome, argumentos) repete o efeito na tela dos outros
var _quiet := 0             # dentro de um efeito composto, as partes nao sao repetidas a parte
var _traps := {}            # onde -> desenho da armadilha
var _props := {}            # objetos das habilidades no mundo (balestra, estandarte, falcao...): chave -> no
var aura := 0.0             # raio da Nova Arcana ligada (0 = desligada)
var _aura_nodes: Array = []
var _plates: Array = []      # placas da Barreira Arcana
var _glow := 0.0
var hero: Hero
var world: World

var _dome_back := Node2D.new()
var _dome := Node2D.new()
var _clock := 0.0
var _strength := 0.0
var ghost_tint := Color(0.65, 0.75, 1.3, 0.5)
var _ghost_in := 0.0


func setup() -> void:
	_dome_back.material = Iso.additive()
	_dome_back.z_index = -1
	_dome.material = Iso.additive()
	_dome.z_index = 2
	world.add_child(_dome_back)
	world.add_child(_dome)
	_dome_back.draw.connect(func(): _draw_ground_ring(_dome_back))
	_dome.draw.connect(func(): _draw_dome(_dome))


func advance(delta: float) -> void:
	_clock += delta
	_ghost_in -= delta
	# Nos ultimos instantes a redoma pisca, avisando que vai acabar.
	var wanted := 1.0 if hero.shield_left > 0.0 else 0.0
	if hero.shield_left > 0.0 and hero.shield_left < 1.5 and fmod(_clock, 0.24) < 0.1:
		wanted = 0.35
	_strength = move_toward(_strength, wanted, delta * 6.0)
	_dome.position = player.position
	_dome_back.position = player.position
	_dome.queue_redraw()
	_dome_back.queue_redraw()
	_update_aura(delta)
	_update_plates()
	_update_props()


# ------------------------------------------------------------------ investida

## Repete na tela dos outros.
func _tell(what: String, args: Array) -> void:
	if echo.is_valid() and _quiet == 0:
		echo.call(what, args)


func hush(on: bool) -> void:
	_quiet += 1 if on else -1


## Tira o que e desta pessoa (outro jogador que saiu).
func dispose() -> void:
	for node in [_dome, _dome_back] + _traps.values() + _props.values():
		if is_instance_valid(node):
			node.queue_free()
	_traps.clear()
	_props.clear()
	_drop(_aura_nodes)
	_drop(_plates)


func dash_started() -> void:
	_ghost_in = 0.0
	dust(player.pos, 14)


## Chamado a cada quadro da investida: deixa vultos e poeira para tras.
func dash_step() -> void:
	if _ghost_in > 0.0:
		return
	_ghost_in = 0.035
	ghost(ghost_tint)
	dust(player.pos, 5)


## Um vulto do boneco, parado onde ele esta agora.
func ghost(tint: Color) -> void:
	_tell("ghost", [tint])
	var body: HeroSprite = player.body
	var shade := Sprite2D.new()
	shade.texture = body.texture
	shade.material = body.material
	shade.centered = false
	shade.offset = body.offset
	shade.region_enabled = true
	shade.region_rect = body.region_rect
	shade.position = player.position
	shade.modulate = tint
	world.stage.add_child(shade)
	var fade := shade.create_tween()
	fade.tween_property(shade, "modulate:a", 0.0, 0.28)
	fade.tween_callback(shade.queue_free)


func spark(at: Vector3) -> void:
	_tell("spark", [at])
	var burst := _particles(Iso.to_screen(at), 14, 0.3, Color(1.0, 0.95, 0.7), Color(1.0, 0.55, 0.2, 0.0), true)
	burst.initial_velocity_min = 50.0
	burst.initial_velocity_max = 120.0
	burst.spread = 180.0
	burst.scale_amount_max = 2.0


## Poeira escura saindo dos pes.
func dust(at: Vector3, amount: int) -> void:
	_tell("dust", [at, amount])
	var puff := _particles(Iso.to_screen(at + Vector3.UP * 0.08), amount, 0.55, Color(0.2, 0.16, 0.12, 0.8), Color(0.12, 0.1, 0.08, 0.0), false)
	puff.direction = Vector2(0, -1)
	puff.spread = 100.0
	puff.initial_velocity_min = 12.0
	puff.initial_velocity_max = 34.0
	puff.damping_min = 30.0
	puff.damping_max = 55.0
	puff.scale_amount_min = 2.0
	puff.scale_amount_max = 4.0


# ---------------------------------------------------------------------- salto

## A queda: rachaduras, onda de choque, pedras e poeira.
func slam(at: Vector3, radius: float) -> void:
	_tell("slam", [at, radius])
	hush(true)
	var hit := _ground("impacto", at, radius, 0.45)
	# As rachaduras ficam um tempo no chao depois do estouro.
	var scar := _art("impacto_0", hit.position, -1)
	scar.scale = hit.scale
	var heal := scar.create_tween()
	heal.tween_interval(2.0)
	heal.tween_property(scar, "modulate:a", 0.0, 1.2)
	heal.tween_callback(scar.queue_free)
	_wave(at, radius, Color(1.0, 0.72, 0.3), 0.38)
	dust(at, 46)
	var stones := _particles(Iso.to_screen(at), 22, 0.6, Color(0.35, 0.29, 0.22), Color(0.25, 0.2, 0.16, 0.0), false)
	stones.direction = Vector2(0, -1)
	stones.spread = 70.0
	stones.initial_velocity_min = 60.0
	stones.initial_velocity_max = 130.0
	stones.gravity = Vector2(0, 340)
	stones.scale_amount_min = 1.0
	stones.scale_amount_max = 3.0
	_flash(at, Color(1.0, 0.65, 0.3), radius * 2.0, 1.4, 0.4)
	hush(false)


## Anel que se abre pelo chao.
func _wave(at: Vector3, radius: float, color: Color, seconds: float) -> void:
	var node := Node2D.new()
	node.position = Iso.to_screen(at)
	node.z_index = -1
	node.material = Iso.additive()
	var grow := [0.15]
	node.draw.connect(func():
		var reach: float = radius * grow[0]
		var points := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			points.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * reach))
		var left: float = 1.0 - grow[0]
		node.draw_polyline(points, Color(color, 0.25 + 0.6 * left), 2.0 + 5.0 * left))
	world.add_child(node)
	var spread := func(value: float):
		grow[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(spread, 0.15, 1.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(node, "modulate:a", 0.0, 0.2)
	tween.tween_callback(node.queue_free)


# ------------------------------------------------------------- itens unicos

## Estouro redondo: anel, fagulhas e um clarao da cor pedida.
func blast(at: Vector3, radius: float, color: Color) -> void:
	_tell("blast", [at, radius, color])
	_wave(at, radius, color, 0.3)
	var burst := _particles(Iso.to_screen(at + Vector3.UP * 0.5), 34, 0.45, color.lightened(0.5), Color(color, 0.0), true)
	burst.spread = 180.0
	burst.initial_velocity_min = radius * 20.0
	burst.initial_velocity_max = radius * 55.0
	burst.damping_min = 60.0
	burst.damping_max = 110.0
	burst.scale_amount_min = 1.0
	burst.scale_amount_max = 3.0
	_flash(at, color, radius * 2.2, 1.3, 0.35)


## Chao em chamas por alguns segundos.
func burning_ground(at: Vector3, radius: float, seconds: float) -> void:
	_tell("burning_ground", [at, radius, seconds])
	var fire := embers()
	fire.position = Iso.to_screen(at)
	fire.amount = int(radius * 34.0)
	fire.emission_rect_extents = Vector2(radius * Iso.PPM * 0.9, radius * Iso.PPM * 0.45)
	fire.scale_amount_max = 3.0
	world.add_child(fire)
	fire.emitting = true
	var light := world.add_light(at + Vector3.UP * 0.5, Color(1.0, 0.45, 0.1), radius * 1.8, 0.9)
	var life := fire.create_tween()
	life.tween_interval(seconds)
	life.tween_callback(func():
		fire.emitting = false
		light.queue_free())
	life.tween_interval(1.0)
	life.tween_callback(fire.queue_free)


# --------------------------------------------------------------------- chamas

## Brasas que sobem de um bicho em chamas (ligadas e desligadas por ele).
static func embers() -> CPUParticles2D:
	var fire := CPUParticles2D.new()
	fire.amount = 16
	fire.lifetime = 0.55
	fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fire.emission_rect_extents = Vector2(7, 11)
	fire.direction = Vector2(0, -1)
	fire.spread = 20.0
	fire.gravity = Vector2(0, -30)
	fire.initial_velocity_min = 8.0
	fire.initial_velocity_max = 24.0
	fire.scale_amount_min = 1.0
	fire.scale_amount_max = 2.5
	fire.color_ramp = _ramp(Color(1.0, 0.75, 0.25), Color(0.8, 0.12, 0.02, 0.0))
	fire.material = Iso.additive()
	fire.z_index = 1
	return fire


# --------------------------------------------------------------------- escudo

func shield_burst(at = null) -> void:
	var spot: Vector3 = player.pos if at == null else at
	_tell("shield_burst", [spot])
	_wave(spot, 2.2, Color(1.0, 0.85, 0.4), 0.45)
	var motes := _particles(Iso.to_screen(spot + Vector3.UP * 0.2), 30, 0.8, Color(1.0, 0.95, 0.65), Color(1.0, 0.7, 0.2, 0.0), true)
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(20, 8)
	motes.direction = Vector2(0, -1)
	motes.spread = 10.0
	motes.initial_velocity_min = 30.0
	motes.initial_velocity_max = 75.0
	motes.scale_amount_max = 2.0
	_flash(spot, Color(1.0, 0.85, 0.45), 5.0, 1.5, 0.6)


## Subiu de nivel: ondas douradas no chao, coluna de luz subindo e brilho.
func level_up_burst(at = null) -> void:
	var spot: Vector3 = player.pos if at == null else at
	_tell("level_up_burst", [spot])
	_wave(spot, 1.6, Color(1.0, 0.9, 0.45), 0.5)
	_wave(spot, 3.2, Color(1.0, 0.75, 0.25), 0.9)
	var column := _particles(Iso.to_screen(spot + Vector3.UP * 0.1), 70, 1.3, Color(1.0, 0.97, 0.7), Color(1.0, 0.7, 0.15, 0.0), true)
	column.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	column.emission_rect_extents = Vector2(16, 4)
	column.direction = Vector2(0, -1)
	column.spread = 6.0
	column.initial_velocity_min = 70.0
	column.initial_velocity_max = 150.0
	column.scale_amount_min = 1.5
	column.scale_amount_max = 3.0
	var sparks := _particles(Iso.to_screen(spot + Vector3.UP * 0.8), 40, 0.9, Color(1.0, 0.9, 0.5), Color(1.0, 0.6, 0.1, 0.0), true)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 110.0
	_flash(spot, Color(1.0, 0.9, 0.5), 7.0, 2.2, 0.9)


## Poco da vila: a agua sobe em jato, cai em gotas e ondas azuis abrem na boca do poco.
func well_splash(at: Vector3) -> void:
	_tell("well_splash", [at])
	_wave(at, 1.2, Color(0.5, 0.85, 1.0), 0.5)
	_wave(at, 2.4, Color(0.35, 0.7, 1.0), 0.9)
	var jet := _particles(Iso.to_screen(at + Vector3.UP * 0.9), 60, 0.9, Color(0.75, 0.95, 1.0), Color(0.3, 0.6, 1.0, 0.0), true)
	jet.direction = Vector2(0, -1)
	jet.spread = 28.0
	jet.initial_velocity_min = 70.0
	jet.initial_velocity_max = 150.0
	jet.gravity = Vector2(0, 260)
	jet.scale_amount_min = 1.5
	jet.scale_amount_max = 3.0
	_flash(at + Vector3.UP * 0.8, Color(0.55, 0.85, 1.0), 4.5, 1.6, 0.8)


## Cor do escudo: dourada para o paladino, roxa (fumaca) para o ladino.
func _tone() -> Color:
	return {"paladino": Color(1.0, 0.75, 0.25), "arqueiro": Color(0.5, 0.9, 0.4), "mago": Color(0.45, 0.62, 1.0)}.get(hero.class_id, Color(0.62, 0.36, 0.92))


## Fumaca roxa que sobe de um ponto (some e aparece do Passo Sombrio).
func smoke_puff(at: Vector3) -> void:
	_tell("smoke_puff", [at])
	var puff := _particles(Iso.to_screen(at + Vector3.UP * 0.5), 26, 0.8, Color(0.34, 0.2, 0.44, 0.9), Color(0.12, 0.08, 0.18, 0.0), false)
	puff.spread = 180.0
	puff.initial_velocity_min = 20.0
	puff.initial_velocity_max = 60.0
	puff.damping_min = 40.0
	puff.damping_max = 70.0
	puff.scale_amount_min = 3.0
	puff.scale_amount_max = 7.0


## Nuvem da Bomba de Fumaca: fica no chao pelo tempo pedido e some devagar.
func smoke_cloud(at: Vector3, radius: float, seconds: float) -> void:
	_tell("smoke_cloud", [at, radius, seconds])
	var art := Iso.frames("fumaca")
	for i in int(radius * 7.0):
		var angle := i * 2.4
		var reach := radius * 0.85 * sqrt((i + 0.5) / int(radius * 7.0))
		var puff := Sprite2D.new()
		puff.texture = art[1]
		puff.position = Iso.to_screen(at + Vector3(cos(angle) * reach, randf_range(0.2, 0.9), sin(angle) * reach)).round()
		puff.flip_h = i % 2 == 0
		puff.z_index = 2
		puff.modulate.a = 0.0
		var size := randf_range(1.1, 1.7)
		puff.scale = Vector2.ONE * size * 0.4
		world.add_child(puff)
		var show := puff.create_tween()
		show.tween_property(puff, "modulate:a", 0.78, 0.25)
		show.parallel().tween_property(puff, "scale", Vector2.ONE * size, 0.3)
		# Revolve: alterna os quadros cheios enquanto a nuvem dura.
		var beat := randf_range(0.2, 0.34)
		var churn := puff.create_tween().set_loops()
		for k in [1, 2, 0]:
			churn.tween_callback(func(): puff.texture = art[k])
			churn.tween_property(puff, "position", puff.position + Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 2.0)).round(), beat)
		var end := puff.create_tween()
		end.tween_interval(seconds)
		end.tween_callback(churn.kill)
		end.tween_callback(func(): puff.texture = art[3])
		end.tween_property(puff, "modulate:a", 0.0, 0.5)
		end.tween_callback(puff.queue_free)
	_flash(at, Color(0.62, 0.36, 0.92), radius * 1.6, 0.7, 0.5)


## Armadilha de urso armada no chao (fica ate trap_gone ou trap_snap).
func trap_mark(at: Vector3) -> void:
	_tell("trap_mark", [at])
	var node := Node2D.new()
	node.position = Iso.to_screen(at).round()
	node.z_index = -1
	var shadow := Sprite2D.new()
	shadow.texture = Iso.spot(40, 20, Color(0, 0, 0, 0.55), 3)
	node.add_child(shadow)
	var jaws := Sprite2D.new()
	jaws.name = "jaws"
	jaws.texture = load("res://assets/efeitos/armadilha_aberta.png")
	jaws.position.y = -22
	node.add_child(jaws)
	world.add_child(node)
	_traps[at] = node
	# Cai no chao, quica e passa a reluzir de tempos em tempos.
	var fall := node.create_tween()
	fall.tween_property(jaws, "position:y", -6.0, 0.16).set_ease(Tween.EASE_IN)
	fall.tween_property(jaws, "position:y", -11.0, 0.07)
	fall.tween_property(jaws, "position:y", -6.0, 0.07)
	var glint := node.create_tween().set_loops()
	glint.tween_interval(1.4)
	glint.tween_property(jaws, "self_modulate", Color(1.9, 1.8, 1.4), 0.12)
	glint.tween_property(jaws, "self_modulate", Color.WHITE, 0.3)


## Objeto de chao de uma habilidade ("mina", "balestra_d", "balestra_e"): cai, quica e fica ate trap_gone.
func ground_prop(at: Vector3, kind: String) -> void:
	_tell("ground_prop", [at, kind])
	if _traps.has(at):
		_traps[at].queue_free()
	var node := Node2D.new()
	node.position = Iso.to_screen(at).round()
	node.z_index = -1 if kind == "mina" else 0
	var shadow := Sprite2D.new()
	shadow.texture = Iso.spot(40, 20, Color(0, 0, 0, 0.55), 3)
	node.add_child(shadow)
	var body := Sprite2D.new()
	body.name = "jaws"
	body.texture = load("res://assets/efeitos/%s.png" % kind)
	var rest := -body.texture.get_height() * 0.5 + (4.0 if kind == "mina" else 3.0)
	body.position.y = rest - 16.0
	node.add_child(body)
	world.add_child(node)
	_traps[at] = node
	var fall := node.create_tween()
	fall.tween_property(body, "position:y", rest, 0.16).set_ease(Tween.EASE_IN)
	fall.tween_property(body, "position:y", rest - 5.0, 0.07)
	fall.tween_property(body, "position:y", rest, 0.07)
	# A runa da mina pulsa; a balestra so reluz de vez em quando.
	var glint := node.create_tween().set_loops()
	glint.tween_interval(0.5 if kind == "mina" else 1.4)
	glint.tween_property(body, "self_modulate", Color(1.7, 1.4, 1.1) if kind == "mina" else Color(1.5, 1.4, 1.2), 0.2)
	glint.tween_property(body, "self_modulate", Color.WHITE, 0.4)


# ------------------------------------------------------------------ objetos das habilidades

## Poe no mundo o objeto de uma habilidade. art: nome do desenho em assets/efeitos ("balestra_2") ou da animacao
## ("falcao": usa falcao_0, falcao_1...). opts: "flat" (deitado no chao, ex.: rede), "lift" (pixels acima do chao,
## para o que voa), "scale", "alpha", "frames" (quantos quadros), "fps", "drop" (cai e quica), "shadow".
func prop(key: String, at: Vector3, art: String, opts := {}) -> void:
	_tell("prop", [key, at, art, opts])
	_free_prop(key)
	var node := Node2D.new()
	node.position = Iso.to_screen(at).round()
	var flat: bool = opts.get("flat", false)
	if opts.get("shadow", not flat):
		var shadow := Sprite2D.new()
		shadow.name = "shadow"
		shadow.texture = Iso.spot(int(opts.get("shadow_w", 34)), int(opts.get("shadow_w", 34)) / 2, Color(0, 0, 0, 0.45), 3)
		node.add_child(shadow)
	var body := Sprite2D.new()
	body.name = "body"
	var frames: int = opts.get("frames", 0)
	var first: String = art + "_0" if frames > 0 else art
	body.texture = load("res://assets/efeitos/%s.png" % first)
	var height: float = body.texture.get_height()
	body.offset = Vector2(0, 0 if flat else -height * 0.5 + 2.0)
	body.position.y = -float(opts.get("lift", 0.0))
	body.scale = opts.get("scale", Vector2.ONE)
	body.modulate.a = opts.get("alpha", 1.0)
	node.add_child(body)
	node.set_meta("art", art)
	node.set_meta("frames", frames)
	node.set_meta("fps", float(opts.get("fps", 8.0)))
	node.set_meta("first", 0)
	node.set_meta("born", _clock)
	if flat:
		node.z_index = -1
		world.add_child(node)
	else:
		world.stage.add_child(node)
	_props[key] = node
	if opts.get("drop", false):
		var rest := body.position.y
		body.position.y = rest - 16.0
		var fall := node.create_tween()
		fall.tween_property(body, "position:y", rest, 0.16).set_ease(Tween.EASE_IN)
		fall.tween_property(body, "position:y", rest - 5.0, 0.07)
		fall.tween_property(body, "position:y", rest, 0.07)
	else:
		body.modulate.a = 0.0
		node.create_tween().tween_property(body, "modulate:a", float(opts.get("alpha", 1.0)), 0.2)


func has_prop(key: String) -> bool:
	return _props.has(key)


## Troca o desenho (direcao da balestra) ou a animacao (o falcao passa a mergulhar: first = 4).
func prop_art(key: String, art: String, frames := 0, first := 0, fps := -1.0) -> void:
	var node: Node2D = _props.get(key)
	if node == null or (node.get_meta("art") == art and node.get_meta("first") == first and node.get_meta("frames") == frames):
		return
	_tell("prop_art", [key, art, frames, first, fps])
	node.set_meta("art", art)
	node.set_meta("frames", frames)
	node.set_meta("first", first)
	node.set_meta("born", _clock)
	if fps > 0.0:
		node.set_meta("fps", fps)
	var body: Sprite2D = node.get_node("body")
	body.texture = load("res://assets/efeitos/%s.png" % (art if frames == 0 else "%s_%d" % [art, first]))


## Move o objeto (o que acompanha o heroi, o falcao voando). lift < 0 = mantem a altura.
func prop_move(key: String, at: Vector3, lift := -1.0) -> void:
	var node: Node2D = _props.get(key)
	if node == null:
		return
	node.position = Iso.to_screen(at).round()
	if lift >= 0.0:
		node.get_node("body").position.y = -lift


## Vira o desenho para a esquerda (true) ou direita.
func prop_flip(key: String, left: bool) -> void:
	var node: Node2D = _props.get(key)
	if node:
		node.get_node("body").flip_h = left


## Tranco de quem dispara (balestra, clone).
func prop_kick(key: String) -> void:
	_tell("prop_kick", [key])
	var node: Node2D = _props.get(key)
	if node == null:
		return
	var body: Sprite2D = node.get_node("body")
	var base: Vector2 = body.scale.abs()
	var sign_x := -1.0 if body.scale.x < 0.0 else 1.0
	var kick := node.create_tween()
	kick.tween_property(body, "scale", Vector2(base.x * 0.9 * sign_x, base.y * 1.07), 0.05)
	kick.tween_property(body, "scale", Vector2(base.x * sign_x, base.y), 0.12)


## Tira o objeto, sumindo aos poucos.
func prop_gone(key: String, fade := 0.3) -> void:
	_tell("prop_gone", [key, fade])
	var node: Node2D = _props.get(key)
	if node == null:
		return
	_props.erase(key)
	if fade <= 0.0:
		node.queue_free()
		return
	var out := node.create_tween()
	out.tween_property(node, "modulate:a", 0.0, fade)
	out.tween_callback(node.queue_free)


func _free_prop(key: String) -> void:
	if _props.has(key) and is_instance_valid(_props[key]):
		_props[key].queue_free()
	_props.erase(key)


## Corrente do Desafio: os elos se estendem ate o alvo, o gancho prende e ela volta puxando.
func chain(from: Vector3, to: Vector3) -> void:
	_tell("chain", [from, to])
	var start := Iso.to_screen(from)
	var end := Iso.to_screen(to)
	var length := (end - start).length()
	var node := Node2D.new()
	node.position = start
	node.rotation = (end - start).angle()
	if cos(node.rotation) < 0.0:
		node.scale.y = -1.0          # o gancho continua para cima quando a corrente vai para a esquerda
	node.z_index = 3
	world.add_child(node)
	var link: Texture2D = load("res://assets/efeitos/corrente_elo.png")
	var hook_art: Texture2D = load("res://assets/efeitos/corrente_gancho.png")
	var links := Sprite2D.new()
	links.texture = link
	links.centered = false
	links.offset = Vector2(0, -link.get_height() * 0.5)
	links.region_enabled = true
	links.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	links.region_rect = Rect2(0, 0, 0, link.get_height())
	node.add_child(links)
	var hook := Sprite2D.new()
	hook.texture = hook_art
	hook.centered = false
	hook.offset = Vector2(0, -hook_art.get_height() * 0.5)
	node.add_child(hook)
	var reach := func(share: float) -> void:
		var span := maxf(length * share - hook_art.get_width(), 0.0)
		links.region_rect = Rect2(0, 0, span, link.get_height())
		hook.position.x = span
	reach.call(0.0)
	var throw := node.create_tween()
	throw.tween_method(reach, 0.0, 1.0, 0.13)
	throw.tween_interval(0.08)
	throw.tween_method(reach, 1.0, 0.0, 0.16)
	throw.tween_callback(node.queue_free)


## Passa os quadros das animacoes (4 quadros a partir de "first").
func _update_props() -> void:
	for key in _props.keys():
		var node: Node2D = _props[key]
		if not is_instance_valid(node):
			_props.erase(key)
			continue
		var frames: int = node.get_meta("frames")
		if frames <= 0:
			continue
		var step := int((_clock - float(node.get_meta("born"))) * float(node.get_meta("fps"))) % frames
		var name := "%s_%d" % [node.get_meta("art"), int(node.get_meta("first")) + step]
		var body: Sprite2D = node.get_node("body")
		if body.texture.resource_path.get_file().get_basename() != name:
			body.texture = load("res://assets/efeitos/%s.png" % name)


## A armadilha disparou: as mandibulas fecham, saltam e somem no chao.
func trap_snap(at: Vector3, radius: float) -> void:
	_tell("trap_snap", [at, radius])
	var node: Node2D = _traps.get(at)
	if node == null:
		return
	_traps.erase(at)
	var jaws: Sprite2D = node.get_node("jaws")
	jaws.texture = load("res://assets/efeitos/armadilha_fechada.png")
	jaws.self_modulate = Color(2.2, 2.0, 1.7)
	jaws.scale = Vector2(1.5, 1.2)
	node.z_index = 0
	var bite := node.create_tween()
	bite.tween_property(jaws, "position:y", -18.0, 0.08).set_ease(Tween.EASE_OUT)
	bite.parallel().tween_property(jaws, "scale", Vector2(1.15, 1.35), 0.08)
	bite.tween_property(jaws, "position:y", -7.0, 0.12).set_ease(Tween.EASE_IN)
	bite.parallel().tween_property(jaws, "scale", Vector2.ONE, 0.12)
	bite.parallel().tween_property(jaws, "self_modulate", Color.WHITE, 0.25)
	bite.tween_interval(0.9)
	bite.tween_property(node, "modulate:a", 0.0, 0.35)
	bite.tween_callback(node.queue_free)
	# Lascas de ferro e o anel do alcance (cada um desenha o seu: nao vai pela rede de novo).
	hush(true)
	dust(at, 18)
	shockwave(at, radius, Color(0.85, 0.6, 0.3))
	spark(at + Vector3.UP * 0.4)
	var shards := _particles(Iso.to_screen(at + Vector3.UP * 0.3), 22, 0.4, Color(1.0, 0.95, 0.8), Color(0.6, 0.45, 0.3, 0.0), false)
	shards.direction = Vector2(0, -1)
	shards.spread = 75.0
	shards.initial_velocity_min = 60.0
	shards.initial_velocity_max = 150.0
	shards.gravity = Vector2(0, 340)
	shards.scale_amount_min = 1.0
	shards.scale_amount_max = 2.0
	hush(false)


func trap_gone(at: Vector3) -> void:
	_tell("trap_gone", [at])
	if _traps.has(at):
		_traps[at].queue_free()
		_traps.erase(at)


func _draw_ground_ring(node: Node2D) -> void:
	if _strength <= 0.01:
		return
	var points := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		points.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * 0.85))
	node.draw_colored_polygon(points.slice(0, 40), Color(_tone(), 0.07 * _strength))
	node.draw_polyline(points, Color(_tone().lightened(0.1), 0.55 * _strength), 1.5)


func _draw_dome(node: Node2D) -> void:
	if _strength <= 0.01:
		return
	var middle := Vector2(0, -0.95 * Iso.PPY)
	var outline := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		outline.append(middle + Vector2(cos(a) * 25.0, sin(a) * 31.0))
	var pulse := 0.8 + 0.2 * sin(_clock * 5.0)
	node.draw_colored_polygon(outline.slice(0, 40), Color(_tone(), 0.07 * _strength))
	node.draw_polyline(outline, Color(_tone().lightened(0.1), 0.5 * _strength * pulse), 1.5)
	# Tres fagulhas girando em volta.
	for i in 3:
		var a := _clock * 2.6 + TAU * i / 3.0
		var at := middle + Vector2(cos(a) * 27.0, sin(a) * 10.0)
		node.draw_circle(at.round(), 3.5, Color(_tone(), 0.35 * _strength))
		node.draw_circle(at.round(), 1.5, Color(_tone().lightened(0.8), 0.95 * _strength))


# ------------------------------------------------------- magias e disparos

## Pontos de um raio em zigue-zague entre dois pontos da tela.
static func _bolt_points(a: Vector2, b: Vector2, amplitude: float) -> PackedVector2Array:
	var points := PackedVector2Array([a])
	var steps := maxi(int(a.distance_to(b) / 11.0), 4)
	var side := (b - a).normalized().orthogonal()
	for i in range(1, steps):
		var t := float(i) / steps
		points.append(a.lerp(b, t) + side * randf_range(-1.0, 1.0) * amplitude * sin(t * PI))
	points.append(b)
	return points


## Raio que pisca em zigue-zague de um ponto a outro (Relampago): nucleo branco, brilho colorido e ramos.
func lightning(from: Vector3, to: Vector3, color := Color(0.62, 0.8, 1.0)) -> void:
	_tell("lightning", [from, to, color])
	var a := Iso.to_screen(from)
	var b := Iso.to_screen(to)
	var node := Node2D.new()
	node.material = Iso.additive()
	node.z_index = 6
	var age := [0.0]
	node.draw.connect(func():
		var fade: float = 1.0 - age[0]
		var flicker: float = 0.6 + 0.4 * randf()
		var main_line := _bolt_points(a, b, 9.0)
		node.draw_polyline(main_line, Color(color, 0.22 * fade * flicker), 9.0)
		node.draw_polyline(main_line, Color(color, 0.7 * fade), 3.0)
		node.draw_polyline(main_line, Color(1, 1, 1, 0.95 * fade * flicker), 1.0)
		for k in 2:
			var start: Vector2 = main_line[randi_range(1, main_line.size() - 2)]
			var end := start + (b - a).normalized().rotated(randf_range(-1.1, 1.1)) * randf_range(14.0, 30.0)
			var branch := _bolt_points(start, end, 5.0)
			node.draw_polyline(branch, Color(color, 0.55 * fade), 2.0)
			node.draw_polyline(branch, Color(1, 1, 1, 0.7 * fade), 1.0))
	world.add_child(node)
	var run := func(value: float):
		age[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(run, 0.0, 1.0, 0.32)
	tween.tween_callback(node.queue_free)
	_flash(from.lerp(to, 0.5) - Vector3.UP * 0.4, color, 4.0, 1.5, 0.3)
	var burst := _art("estouro_raio", b, 7)
	burst.rotation = randf() * TAU
	burst.scale = Vector2.ONE * 0.5
	var pop := burst.create_tween()
	pop.tween_property(burst, "scale", Vector2.ONE * 1.1, 0.09)
	pop.tween_property(burst, "modulate:a", 0.0, 0.2)
	pop.tween_callback(burst.queue_free)
	hush(true)
	spark(to)
	hush(false)


## Ataque vindo do ceu: marca no chao que se enche ate o impacto, com um meteoro ("meteor") ou uma lanca de luz ("pillar") caindo nela.
func sky_strike(at: Vector3, radius: float, seconds: float, color: Color, kind: String) -> void:
	_tell("sky_strike", [at, radius, seconds, color, kind])
	var node := Node2D.new()
	node.position = Iso.to_screen(at)
	node.material = Iso.additive()
	node.z_index = 6
	var age := [0.0]
	node.draw.connect(func():
		var t: float = age[0]
		var ring := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			ring.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * radius))
			inner.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * radius * t))
		var pulse := 0.65 + 0.35 * sin(t * 40.0)
		node.draw_colored_polygon(ring.slice(0, 40), Color(color, 0.05 + 0.1 * t))
		node.draw_colored_polygon(inner.slice(0, 40), Color(color, 0.12 + 0.2 * t))
		node.draw_polyline(ring, Color(color, 0.45 + 0.4 * pulse), 2.0)
		node.draw_polyline(inner, Color(color.lightened(0.4), 0.9), 1.5)
		# Mira: quatro traços que giram devagar.
		for k in 4:
			var angle := t * 2.4 + k * PI * 0.5
			var near := Iso.to_screen(Vector3(cos(angle), 0, sin(angle)) * radius * 0.78)
			var far := Iso.to_screen(Vector3(cos(angle), 0, sin(angle)) * radius * 1.12)
			node.draw_line(near, far, Color(color.lightened(0.3), 0.85), 2.0)
		node.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 0.9))
		var from := Vector2(-110.0, -380.0)
		var head: Vector2 = from.lerp(Vector2(0, -2), t * t)
		var direction := (Vector2(0, -2) - from).normalized()
		if kind == "meteor":
			# Sombra no chao crescendo e o meteoro com cauda de fogo.
			node.draw_circle(Vector2.ZERO, 3.0 + 16.0 * t, Color(0, 0, 0, 0.0))
		)
	if kind != "meteor":
		var hammer := _anim("martelo", 0.28, 0)
		hammer.position = Iso.to_screen(at) + Vector2(0, -400.0)
		hammer.offset = Vector2(0, -Iso.frames("martelo")[0].get_height() * 0.5)
		hammer.scale = Vector2.ONE * 1.5
		hammer.z_index = 6
		var drop := hammer.create_tween()
		drop.tween_property(hammer, "position", Iso.to_screen(at), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_callback(hammer.queue_free)
	world.add_child(node)
	var run := func(value: float):
		age[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(run, 0.0, 1.0, seconds)
	tween.tween_callback(node.queue_free)
	_flash(at, color, radius * 1.4, 0.6, seconds)
	if kind == "meteor":
		# A pedra fica no canto de baixo a direita do desenho: e ela que acerta a marca.
		var rock := _art("meteoro", node.position + Vector2(-110.0, -380.0), 6)
		rock.offset = -rock.texture.get_size() * Vector2(0.22, 0.2)
		var fall := rock.create_tween()
		fall.tween_property(rock, "position", node.position + Vector2(0, -8.0), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.parallel().tween_property(rock, "scale", Vector2.ONE * 1.4, seconds).from(Vector2.ONE * 0.7)
		fall.tween_callback(rock.queue_free)


## Coluna de luz que sobe do chao no impacto.
func column(at: Vector3, color: Color, radius: float) -> void:
	_tell("column", [at, color, radius])
	var node := Node2D.new()
	node.position = Iso.to_screen(at)
	node.material = Iso.additive()
	node.z_index = 6
	var age := [0.0]
	node.draw.connect(func():
		var fade: float = 1.0 - age[0]
		var width: float = radius * Iso.PPM * (0.5 + 0.5 * fade)
		node.draw_rect(Rect2(-width * 0.5, -360.0, width, 360.0), Color(color, 0.22 * fade))
		node.draw_rect(Rect2(-width * 0.28, -360.0, width * 0.56, 360.0), Color(color.lightened(0.4), 0.45 * fade))
		node.draw_rect(Rect2(-width * 0.1, -360.0, width * 0.2, 360.0), Color(1, 1, 1, 0.8 * fade)))
	world.add_child(node)
	var run := func(value: float):
		age[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(run, 0.0, 1.0, 0.5).set_ease(Tween.EASE_OUT)
	tween.tween_callback(node.queue_free)
	_flash(at, color, radius * 3.0, 2.0, 0.5)


## Circulo de runas que gira no chao e se apaga (magias do mago e do paladino).
func rune_circle(at: Vector3, radius: float, color: Color, seconds := 0.7) -> void:
	_tell("rune_circle", [at, radius, color, seconds])
	var node := Node2D.new()
	node.position = Iso.to_screen(at)
	node.material = Iso.additive()
	node.z_index = -1
	var age := [0.0]
	node.draw.connect(func():
		var t: float = age[0]
		var fade: float = 1.0 - t
		var reach: float = radius * (0.55 + 0.45 * minf(t * 4.0, 1.0))
		for ring_scale in [1.0, 0.82]:
			var points := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				points.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * reach * ring_scale))
			node.draw_polyline(points, Color(color, 0.8 * fade), 1.5)
		for i in 12:
			var a := t * 1.5 + TAU * i / 12.0
			node.draw_line(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * reach * 0.82), Iso.to_screen(Vector3(cos(a), 0, sin(a)) * reach), Color(color.lightened(0.3), 0.9 * fade), 1.5)
		for k in 2:
			var star := PackedVector2Array()
			for i in 4:
				var a := -t * 1.1 + k * PI / 3.0 + TAU * i / 3.0
				star.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * reach * 0.7))
			node.draw_polyline(star, Color(color.lightened(0.2), 0.7 * fade), 1.0))
	world.add_child(node)
	var run := func(value: float):
		age[0] = value
		node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_method(run, 0.0, 1.0, seconds)
	tween.tween_callback(node.queue_free)


## Ondas seguidas (grito, terremoto, nova).
func shockwave(at: Vector3, radius: float, color: Color) -> void:
	_tell("shockwave", [at, radius, color])
	_wave(at, radius * 0.6, color, 0.25)
	for k in [1, 2]:
		world.get_tree().create_timer(0.1 * k).timeout.connect(func(): _wave(at, radius * (0.6 + 0.2 * k), color, 0.3))


## Explosao de gelo: o anel de geada abre no chao e as estacas brotam de dentro para fora.
func frost_nova(at: Vector3, radius: float) -> void:
	_tell("frost_nova", [at, radius])
	var ice := Color(0.55, 0.88, 1.0)
	_wave(at, radius, ice, 0.35)
	var frost := Sprite2D.new()
	frost.texture = load("res://assets/efeitos/geada.png")
	frost.position = Iso.to_screen(at).round()
	frost.z_index = -1
	frost.modulate = Color(0.9, 0.92, 0.95, 0.8)
	var full := Vector2.ONE * (radius * 2.0 * Iso.PPM / frost.texture.get_width())
	frost.scale = full * 0.2
	world.add_child(frost)
	var spread := frost.create_tween()
	spread.tween_property(frost, "scale", full, 0.18).set_ease(Tween.EASE_OUT)
	spread.tween_interval(0.75)
	spread.tween_property(frost, "modulate:a", 0.0, 0.35)
	spread.tween_callback(frost.queue_free)
	# [distancia (parte do raio), desenho, quantas num raio de 4 m]
	var rings := [[0.32, "gelo_pequeno", 5], [0.58, "gelo_medio", 7], [0.86, "gelo_grande", 9]]
	for k in rings.size():
		var art: Texture2D = load("res://assets/efeitos/%s.png" % rings[k][1])
		var count := maxi(roundi(rings[k][2] * radius / 4.0), 3)
		var turn := randf() * TAU
		for i in count:
			var angle := turn + TAU * i / count + randf_range(-0.2, 0.2)
			var spot: Vector3 = at + Vector3(cos(angle), 0, sin(angle)) * radius * (float(rings[k][0]) + randf_range(-0.07, 0.07))
			if world.blocks_shot(spot + Vector3.UP):
				continue
			_ice_spike(art, spot, 0.07 * k + randf() * 0.04)
	var snow := _particles(Iso.to_screen(at + Vector3.UP * 0.8), 24, 1.0, Color(0.61, 0.69, 0.77), Color(0.36, 0.53, 0.7, 0.0), false)
	snow.spread = 180.0
	snow.initial_velocity_min = radius * 8.0
	snow.initial_velocity_max = radius * 28.0
	snow.gravity = Vector2(0, 40)
	snow.scale_amount_max = 2.5
	_flash(at, ice, radius * 1.6, 0.6, 0.4)


## Uma estaca de gelo: sai do chao num estalo, fica um instante e afunda.
func _ice_spike(art: Texture2D, at: Vector3, delay: float) -> void:
	var spike := Sprite2D.new()
	spike.texture = art
	spike.position = Iso.to_screen(at).round()
	spike.offset = Vector2(0, -art.get_height() * 0.5 + 3.0)
	spike.flip_h = randf() < 0.5
	spike.scale = Vector2(1.0, 0.0)
	world.stage.add_child(spike)
	var rise_up := spike.create_tween()
	rise_up.tween_interval(delay)
	rise_up.tween_property(spike, "scale:y", 1.25, 0.07).set_ease(Tween.EASE_OUT)
	rise_up.tween_property(spike, "scale:y", 1.0, 0.08)
	rise_up.tween_interval(0.65)
	rise_up.tween_property(spike, "modulate:a", 0.0, 0.3)
	rise_up.parallel().tween_property(spike, "scale:y", 0.35, 0.3)
	rise_up.tween_callback(spike.queue_free)


## Um pulso da Nova Arcana ligada: a onda sai e o circulo no chao acende.
func aura_pulse(at: Vector3, radius: float) -> void:
	_tell("aura_pulse", [at, radius])
	_glow = 1.0
	_wave(at, radius, Color(0.72, 0.45, 1.0), 0.3)
	_flash(at, Color(0.72, 0.45, 1.0), radius * 1.5, 0.7, 0.3)


## O circulo e os cristais da Nova Arcana acompanham quem a ligou.
func _update_aura(delta: float) -> void:
	_glow = maxf(_glow - delta * 3.0, 0.0)
	if aura <= 0.0:
		_drop(_aura_nodes)
		return
	if _aura_nodes.is_empty():
		for i in 4:
			var sprite := Sprite2D.new()
			sprite.texture = load("res://assets/efeitos/%s.png" % ("circulo_arcano" if i == 0 else "cristal_arcano"))
			world.add_child(sprite)
			_aura_nodes.append(sprite)
	var ring: Sprite2D = _aura_nodes[0]
	ring.position = player.position
	ring.z_index = -1
	ring.scale = Vector2.ONE * (aura * 2.0 * Iso.PPM / ring.texture.get_width()) * (1.0 + 0.04 * _glow)
	ring.modulate = Color(1.0 + _glow, 1.0 + _glow * 0.7, 1.0 + _glow, 0.45 + 0.4 * _glow)
	for i in range(1, _aura_nodes.size()):
		var angle := _clock * 2.2 + TAU * i / (_aura_nodes.size() - 1)
		var crystal: Sprite2D = _aura_nodes[i]
		var around := Vector3(cos(angle), 0, sin(angle)) * 1.1
		crystal.position = (player.position + Iso.to_screen(around + Vector3.UP * (0.9 + 0.15 * sin(_clock * 4.0 + i)))).round()
		crystal.z_index = 2 if sin(angle) > 0.0 else -1


## Um desenho solto no mundo.
func _art(file: String, at: Vector2, z := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/efeitos/%s.png" % file)
	sprite.position = at.round()
	sprite.z_index = z
	world.add_child(sprite)
	return sprite


## O buraco que o meteoro deixa: fica um tempo no chao e some.
func crater(at: Vector3, radius: float) -> void:
	_tell("crater", [at, radius])
	var hole := _art("cratera", Iso.to_screen(at), -1)
	hole.scale = Vector2.ONE * (radius * 1.7 * Iso.PPM / hole.texture.get_width())
	var life := hole.create_tween()
	life.tween_interval(3.0)
	life.tween_property(hole, "modulate:a", 0.0, 1.2)
	life.tween_callback(hole.queue_free)


## Muralha de Fogo: labaredas que tremem num ponto do muro pelo tempo pedido.
func wall_flames(at: Vector3, seconds: float) -> void:
	_tell("wall_flames", [at, seconds])
	for k in 3:
		var art: Texture2D = load("res://assets/efeitos/%s.png" % ("labareda_alta" if k == 1 else "labareda_baixa"))
		var flame := Sprite2D.new()
		flame.texture = art
		flame.position = Iso.to_screen(at + Vector3(randf_range(-0.25, 0.25) + (k - 1) * 0.45, 0, randf_range(-0.3, 0.3))).round()
		flame.offset = Vector2(0, -art.get_height() * 0.5 + 3.0)
		flame.flip_h = k == 2
		flame.self_modulate = Color(1.5, 1.4, 1.3)     # fogo brilha por conta propria, mesmo no escuro
		flame.scale = Vector2(1.0, 0.0)
		world.stage.add_child(flame)
		var beat := randf_range(0.1, 0.15)
		var grow := flame.create_tween()
		grow.tween_property(flame, "scale:y", 1.0, 0.15)
		for i in int((seconds - 0.45) / (beat * 2.0)):
			grow.tween_property(flame, "scale", Vector2(0.9, 1.2), beat)
			grow.tween_property(flame, "scale", Vector2(1.08, 0.88), beat)
		grow.tween_property(flame, "scale:y", 0.0, 0.3)
		grow.tween_callback(flame.queue_free)


## Teleporte: o redemoinho arcano abre no chao, gira em forma de elipse e se fecha.
func vortex(at: Vector3) -> void:
	_tell("vortex", [at])
	var swirl := _art("vortice", Iso.to_screen(at), -1)
	swirl.scale = Vector2.ONE * 0.2
	var turn := swirl.create_tween()
	turn.tween_property(swirl, "scale", Vector2.ONE, 0.12)
	turn.tween_interval(0.3)
	turn.tween_property(swirl, "scale", Vector2(0.1, 0.1), 0.25)
	turn.parallel().tween_property(swirl, "modulate:a", 0.0, 0.25)
	turn.tween_callback(swirl.queue_free)
	_flash(at, Color(0.72, 0.45, 1.0), 3.0, 0.8, 0.45)


## Escudo Sagrado e Barreira Arcana: tres pecas giram em volta de quem se protege.
func _update_plates() -> void:
	if not hero.class_id in ["mago", "paladino"] or _strength <= 0.01:
		_drop(_plates)
		return
	if _plates.is_empty():
		for i in 3:
			_plates.append(_art("placa_arcana", player.position))
	for i in _plates.size():
		var angle := _clock * 2.6 + TAU * i / _plates.size()
		var plate: Sprite2D = _plates[i]
		if hero.class_id == "paladino":
			plate.texture = Iso.frames("escudo")[(int(_clock * 8.0) + i) % 4]
		plate.position = (player.position + Vector2(cos(angle) * 26.0, sin(angle) * 11.0 - 0.95 * Iso.PPY)).round()
		plate.z_index = 3 if sin(angle) > 0.0 else -1
		plate.modulate.a = _strength


func _drop(nodes: Array) -> void:
	for node in nodes:
		if is_instance_valid(node):
			node.queue_free()
	nodes.clear()


## Um sprite que toca os quadros de um efeito. `loops` = 0: fica repetindo ate alguem o apagar.
func _anim(name: String, seconds: float, loops := 1, parent: Node = null) -> AnimatedSprite2D:
	var sheet := SpriteFrames.new()
	for art in Iso.frames(name):
		sheet.add_frame("default", art)
	sheet.set_animation_loop("default", loops != 1)
	sheet.set_animation_speed("default", 4.0 / seconds)
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = sheet
	(parent if parent != null else world).add_child(sprite)
	sprite.play()
	if loops == 1:
		sprite.animation_finished.connect(sprite.queue_free)
	return sprite


## Estocada: o risco da perfuracao sai na direcao do golpe.
func thrust(at: Vector3, facing: float, reach: float) -> void:
	_tell("thrust", [at, facing, reach])
	var dir := Vector3(sin(facing), 0, cos(facing))
	var line := Iso.to_screen(dir * reach)
	var stab := _anim("estocada", 0.22)
	stab.position = (Iso.to_screen(at + Vector3.UP * 0.9) + line * 0.55).round()
	stab.rotation = line.angle()
	stab.flip_v = absf(stab.rotation) > PI * 0.5
	stab.scale = Vector2.ONE * maxf(line.length() * 1.15 / 66.0, 0.9)
	stab.z_index = 3


## Redemoinho: as laminas abrem um anel em volta.
func whirl(at: Vector3, radius: float) -> void:
	_tell("whirl", [at, radius])
	var ring := _anim("redemoinho", 0.3)
	ring.position = Iso.to_screen(at + Vector3.UP * 0.6).round()
	ring.flip_h = randf() < 0.5
	ring.z_index = 2
	var full := Vector2.ONE * (radius * 2.0 * Iso.PPM / 150.0)
	ring.scale = full * 0.6
	ring.create_tween().tween_property(ring, "scale", full * 1.05, 0.28).set_ease(Tween.EASE_OUT)


## Execucao: o corte em X em cima do alvo.
func execution(at: Vector3) -> void:
	_tell("execution", [at])
	var cross := _anim("execucao", 0.34)
	cross.position = Iso.to_screen(at + Vector3.UP * 0.9).round()
	cross.scale = Vector2.ONE * 1.3
	cross.z_index = 5
	_flash(at, Color(0.9, 0.2, 0.2), 3.0, 0.9, 0.3)


## Passo Sombrio: a sombra estoura onde se some e onde se reaparece.
func shadow_step(at: Vector3) -> void:
	_tell("shadow_step", [at])
	for i in 3:
		var puff := _anim("fumaca", randf_range(0.4, 0.55))
		puff.position = Iso.to_screen(at + Vector3(randf_range(-0.5, 0.5), 0.5 + i * 0.4, randf_range(-0.3, 0.3))).round()
		puff.flip_h = i == 1
		puff.scale = Vector2.ONE * randf_range(1.0, 1.35)
		puff.z_index = 2
	hush(true)
	smoke_puff(at)
	hush(false)


## Veneno e adrenalina: a aura sobe em volta de quem usou e o acompanha.
func buff(name: String, seconds: float) -> void:
	_tell("buff", [name, seconds])
	if not name in ["veneno", "adrenalina", "cura"]:
		return
	var aura_art := _anim("aura_" + name, 0.42, 0, player)
	aura_art.position = Vector2(0, -15)
	aura_art.scale = Vector2.ONE * 1.1
	aura_art.z_index = 1
	var life := aura_art.create_tween()
	life.tween_interval(seconds)
	life.tween_property(aura_art, "modulate:a", 0.0, 0.4)
	life.tween_callback(aura_art.queue_free)
	_flash(player.pos, {"veneno": Color(0.5, 1.0, 0.35), "cura": Color(0.6, 1.0, 0.5)}.get(name, Color(1.0, 0.7, 0.2)), 3.5, 0.9, 0.5)


## Frasco Acido: a poca que fica corroendo o chao.
func acid_pool(at: Vector3, radius: float, seconds: float) -> void:
	_tell("acid_pool", [at, radius, seconds])
	var pool := _anim("poca", 0.7, 0)
	pool.position = Iso.to_screen(at).round()
	pool.z_index = -1
	# Mancha escura e quase transparente, sem luz: marca a area sem esconder o chao (as pocas se sobrepoem).
	pool.modulate = Color(0.55, 0.75, 0.4, 0.28)
	var full := Vector2.ONE * (radius * 2.0 * Iso.PPM / 128.0)
	pool.scale = full * 0.3
	var life := pool.create_tween()
	life.tween_property(pool, "scale", full, 0.2).set_ease(Tween.EASE_OUT)
	life.tween_interval(seconds)
	life.tween_property(pool, "modulate:a", 0.0, 0.6)
	life.tween_callback(pool.queue_free)


## Um efeito que fica no chao pelo tempo pedido: abre, fica repetindo e some.
func _stay(sprite: CanvasItem, full: Vector2, seconds: float, at: Vector3, color: Color, radius: float) -> void:
	sprite.scale = full * 0.4
	var light := world.add_light(at + Vector3.UP * 0.5, color, radius * 1.4, 0.55)
	var life := sprite.create_tween()
	life.tween_property(sprite, "scale", full, 0.2).set_ease(Tween.EASE_OUT)
	life.tween_interval(seconds - 0.2)
	life.tween_callback(light.queue_free)
	life.tween_property(sprite, "modulate:a", 0.0, 0.5)
	life.tween_callback(sprite.queue_free)


## Consagracao: o selo de runas aceso no chao. So as linhas, somando luz: o piso aparece por baixo.
func consecration(at: Vector3, radius: float, seconds: float) -> void:
	_tell("consecration", [at, radius, seconds])
	var seal := _anim("consagracao", 1.4, 0)
	seal.position = Iso.to_screen(at).round()
	seal.z_index = -1
	seal.material = Iso.additive()
	seal.modulate = Color(1.0, 0.92, 0.75, 0.7)
	_stay(seal, Vector2.ONE * (radius * 2.0 * Iso.PPM / 168.0), seconds, at, Color(1.0, 0.82, 0.35), radius * 0.7)
	# Poucas fagulhas subindo de dentro do selo.
	for i in int(seconds * 5.0):
		var mote := _dot(Color(0.95, 0.78, 0.4, 0.0))
		var spot := Iso.to_screen(at + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8)) * radius).round()
		mote.position = spot
		var rise := mote.create_tween()
		rise.tween_interval(randf() * (seconds - 0.7))
		rise.tween_property(mote, "modulate:a", 0.8, 0.15)
		rise.parallel().tween_property(mote, "position", spot + Vector2(0, -22), 0.7)
		rise.tween_property(mote, "modulate:a", 0.0, 0.2)
		rise.tween_callback(mote.queue_free)


## Um ponto de 2x2.
func _dot(color: Color) -> Sprite2D:
	var dot := Sprite2D.new()
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	dot.texture = ImageTexture.create_from_image(image)
	dot.modulate = color
	world.add_child(dot)
	return dot


## O raio do desenho do Vortice nao passa disto; a area de verdade quem mostra sao as fagulhas puxadas.
const VORTEX_SEEN := 2.8


## Vortice Arcano: fios de energia girando no chao (so somam luz, o piso aparece por baixo) e fagulhas
## sendo sugadas da borda da area ate o nucleo.
func black_hole(at: Vector3, radius: float, seconds: float) -> void:
	_tell("black_hole", [at, radius, seconds])
	var seen := minf(radius, VORTEX_SEEN)
	var center := Iso.to_screen(at).round()
	# O chao e uma elipse: o pai achata e o filho gira.
	var ground := Node2D.new()
	ground.position = center
	ground.scale = Vector2(1.0, Iso.PPZ / Iso.PPM)
	ground.z_index = -1
	world.add_child(ground)
	var spiral := Sprite2D.new()
	spiral.texture = load("res://assets/efeitos/vortice_arcano.png")
	spiral.material = Iso.additive()
	spiral.modulate.a = 0.0
	ground.add_child(spiral)
	var full := Vector2.ONE * (seen * 2.0 * Iso.PPM / 180.0)
	spiral.scale = full * 1.2
	var light := world.add_light(at + Vector3.UP * 0.5, Color(0.62, 0.35, 0.95), seen, 0.35)
	spiral.create_tween().tween_property(spiral, "rotation", (seconds + 0.35) * 3.2, seconds + 0.35)
	var life := spiral.create_tween()
	life.tween_property(spiral, "modulate:a", 0.9, 0.2)
	life.parallel().tween_property(spiral, "scale", full, 0.2).set_ease(Tween.EASE_OUT)
	life.tween_interval(seconds - 0.2)
	life.tween_callback(light.queue_free)
	# No fim ele se fecha para dentro, junto com o estouro.
	life.tween_property(spiral, "scale", full * 0.2, 0.35).set_ease(Tween.EASE_IN)
	life.parallel().tween_property(spiral, "modulate:a", 0.0, 0.35)
	life.tween_callback(ground.queue_free)
	for i in int(seconds * 16.0):
		var mote := _dot(Color(0.85, 0.65, 1.0, 0.0))
		var angle := randf() * TAU
		var far := radius * randf_range(0.75, 1.0)
		var pull := mote.create_tween()
		pull.tween_interval(randf() * maxf(seconds - 0.6, 0.1))
		pull.tween_method(func(t: float):
			var turn := angle + t * 2.4
			var reach := far * (1.0 - t * t)
			mote.position = center + Vector2(cos(turn) * reach * Iso.PPM, sin(turn) * reach * Iso.PPZ).round()
			mote.modulate.a = minf(t * 4.0, 0.9), 0.0, 1.0, 0.6)
		pull.tween_callback(mote.queue_free)


## Nevasca: uma estaca de gelo despenca na diagonal e se despedaca; o granizo varre por cima.
func ice_fall(at: Vector3) -> void:
	_tell("ice_fall", [at])
	var ground := Iso.to_screen(at).round()
	var stake := Sprite2D.new()
	stake.texture = Iso.frames("estaca_nevasca")[randi() % 4]
	stake.offset = Vector2(11, -19)        # a ponta fica na posicao do no
	stake.position = ground + Vector2(95, -190)
	stake.z_index = 2
	world.add_child(stake)
	var fall := stake.create_tween()
	fall.tween_interval(randf() * 0.25)
	fall.tween_property(stake, "position", ground, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_callback(func():
		stake.queue_free()
		var hit := _anim("impacto_gelo", 0.5)
		hit.position = ground
		hit.offset = Vector2(7, -20)
		hit.z_index = 1
		dust(at, 4))
	var gust := Sprite2D.new()
	gust.texture = Iso.frames("granizo")[randi() % 4]
	gust.position = ground + Vector2(randf_range(-10.0, 50.0), randf_range(-110.0, -60.0))
	gust.modulate = Color(1.0, 1.0, 1.0, 0.0)
	gust.z_index = 3
	world.add_child(gust)
	var blow := gust.create_tween()
	blow.tween_property(gust, "modulate:a", 0.75, 0.12)
	blow.parallel().tween_property(gust, "position", gust.position + Vector2(-45, 75), 0.45)
	blow.tween_property(gust, "modulate:a", 0.0, 0.12)
	blow.tween_callback(gust.queue_free)


## Um espinho de sombra rompendo o chao.
func spike(at: Vector3) -> void:
	_tell("spike", [at])
	var thorn := _anim("espinho", 0.5)
	thorn.position = Iso.to_screen(at).round()
	thorn.offset = Vector2(0, -18)
	dust(at, 5)


## Um efeito de chao animado, na largura pedida (em metros de raio).
func _ground(name: String, at: Vector3, radius: float, seconds: float, z := -1) -> AnimatedSprite2D:
	var art := _anim(name, seconds)
	art.position = Iso.to_screen(at).round()
	art.scale = Vector2.ONE * (radius * 2.0 * Iso.PPM / Iso.frames(name)[0].get_width())
	art.z_index = z
	return art


## Nova Sagrada e Martelo Divino: o anel de luz com as cruzes se abre no chao.
func holy_burst(at: Vector3, radius: float) -> void:
	_tell("holy_burst", [at, radius])
	var ring := _ground("luz_sagrada", at, radius, 0.55, 1)
	var full := ring.scale
	ring.scale = full * 0.45
	ring.create_tween().tween_property(ring, "scale", full * 1.05, 0.3).set_ease(Tween.EASE_OUT)
	_flash(at, Color(1.0, 0.82, 0.35), radius * 1.8, 1.2, 0.5)


## Grito de Guerra: o anel de ar e poeira que empurra quem esta perto.
func war_cry(at: Vector3, radius: float) -> void:
	_tell("war_cry", [at, radius])
	var ring := _ground("grito", at, radius, 0.45, 1)
	var full := ring.scale
	ring.scale = full * 0.35
	ring.create_tween().tween_property(ring, "scale", full * 1.1, 0.42).set_ease(Tween.EASE_OUT)
	_flash(at, Color(1.0, 0.75, 0.4), radius * 1.4, 0.8, 0.35)


## Terremoto: estacas de rocha brotam em volta, no anel de cada onda.
func quake(at: Vector3, radius: float) -> void:
	_tell("quake", [at, radius])
	var count := maxi(roundi(radius * 2.6), 5)
	var turn := randf() * TAU
	for i in count:
		var angle := turn + TAU * i / count + randf_range(-0.15, 0.15)
		var spot := at + Vector3(cos(angle), 0, sin(angle)) * radius * randf_range(0.75, 0.95)
		if world.blocks_shot(spot + Vector3.UP):
			continue
		var rock := _anim("estaca", randf_range(0.6, 0.75), 1, world.stage)
		rock.position = Iso.to_screen(spot).round()
		rock.offset = Vector2(0, -Iso.frames("estaca")[0].get_height() * 0.5 + 8.0)
		rock.flip_h = i % 2 == 0


## Golpe Flamejante: a meia-lua de fogo varre a frente.
func flame_arc(at: Vector3, facing: float, reach: float) -> void:
	_tell("flame_arc", [at, facing, reach])
	var line := Iso.to_screen(Vector3(sin(facing), 0, cos(facing)) * reach)
	var sweep := _anim("corte_fogo", 0.34)
	sweep.position = (Iso.to_screen(at + Vector3.UP * 0.85) + line * 0.55).round()
	sweep.rotation = line.angle()
	sweep.scale = Vector2.ONE * (reach * Iso.PPM * 1.7 / Iso.frames("corte_fogo")[0].get_height())
	sweep.z_index = 1
	for i in 5:
		var angle := facing - 1.0 + 0.5 * i
		var point := at + Vector3(sin(angle), 0, cos(angle)) * reach * 0.8 + Vector3.UP * 0.5
		var fire := _particles(Iso.to_screen(point), 8, 0.6, Color(1.0, 0.67, 0.14), Color(0.55, 0.12, 0.03, 0.0), true)
		fire.direction = Vector2(0, -1)
		fire.spread = 35.0
		fire.initial_velocity_min = 12.0
		fire.initial_velocity_max = 42.0
		fire.scale_amount_max = 2.5
	_flash(at + Vector3(sin(facing), 0, cos(facing)) * 1.4, Color(1.0, 0.45, 0.1), 4.5, 1.3, 0.5)


## Investida: a onda dourada que vai na frente de quem dispara.
func charge(facing: float) -> void:
	_tell("charge", [facing])
	var line := Iso.to_screen(Vector3(sin(facing), 0, cos(facing)))
	var wave := _anim("choque", 0.2, 0, player)
	wave.position = (line.normalized() * 22.0 + Vector2(0, -22)).round()
	wave.rotation = line.angle()
	wave.scale = Vector2.ONE * 1.2
	wave.z_index = 1
	var life := wave.create_tween()
	life.tween_interval(0.32)
	life.tween_property(wave, "modulate:a", 0.0, 0.15)
	life.tween_callback(wave.queue_free)


## Flecha Estilhacante: o estouro de lascas no ponto do impacto.
func shatter_burst(at: Vector3) -> void:
	_tell("shatter_burst", [at])
	var burst := _anim("estilhacos", 0.4)
	burst.position = Iso.to_screen(at + Vector3.UP * 0.8).round()
	burst.scale = Vector2.ONE * 1.3
	burst.z_index = 3


## Ciclone de Flechas: o redemoinho de vento e flechas em volta do arqueiro.
func cyclone(at: Vector3, radius: float) -> void:
	_tell("cyclone", [at, radius])
	var ring := _anim("ciclone_vento", 0.28, 0)
	ring.position = Iso.to_screen(at + Vector3.UP * 0.7).round()
	ring.z_index = 2
	var full := Vector2.ONE * (radius * 2.0 * Iso.PPM / 150.0)
	ring.scale = full * 0.3
	var spin := ring.create_tween()
	spin.tween_property(ring, "scale", full, 0.3).set_ease(Tween.EASE_OUT)
	spin.tween_property(ring, "modulate:a", 0.0, 0.2)
	spin.tween_callback(ring.queue_free)


## Chuva de Flechas: a flecha que cai fica cravada um instante.
func arrow_stuck(at: Vector3) -> void:
	_tell("arrow_stuck", [at])
	var stuck := _anim("cravada", 0.75, 1, world.stage)
	var art := Iso.frames("cravada")[0]
	stuck.position = Iso.to_screen(Vector3(at.x, 0, at.z)).round()
	stuck.offset = Vector2(0, -art.get_height() * 0.5 + 5.0)
	stuck.flip_h = randf() < 0.5


## Recuo: a poeira que fica onde o arqueiro tomou impulso.
func leap_back(at: Vector3) -> void:
	_tell("leap_back", [at])
	for i in 2:
		var cloud := _anim("poeira", 0.45)
		cloud.position = Iso.to_screen(at).round() + Vector2(-14 + 28 * i, -7)
		cloud.flip_h = i == 1
		cloud.z_index = 1


## Explosao grande: clarao, fumaca subindo, brasas e pedacos voando.
func explosion(at: Vector3, radius: float, color: Color) -> void:
	_tell("explosion", [at, radius, color])
	hush(true)
	blast(at, radius, color)
	var size := radius * 2.0 * Iso.PPM / 96.0 * 1.1
	var boom := _anim("explosao", 0.55)
	boom.position = Iso.to_screen(at).round()
	boom.offset = Vector2(0, -Iso.frames("explosao")[0].get_height() * 0.5 + 12.0)
	boom.scale = Vector2.ONE * size
	boom.z_index = 3
	var embers := _particles(Iso.to_screen(at + Vector3.UP * 0.3), 28, 0.9, Color(1.0, 0.8, 0.35), Color(color, 0.0), true)
	embers.direction = Vector2(0, -1)
	embers.spread = 120.0
	embers.initial_velocity_min = 60.0
	embers.initial_velocity_max = 170.0
	embers.gravity = Vector2(0, 320)
	embers.scale_amount_max = 2.5
	dust(at, 14)
	hush(false)


## Particulas que sobem em volta de um ponto (cura, reforcos).
func rise(at: Vector3, color: Color, amount := 36) -> void:
	_tell("rise", [at, color, amount])
	_wave(at, 1.4, color, 0.5)
	var motes := _particles(Iso.to_screen(at + Vector3.UP * 0.1), amount, 1.0, color.lightened(0.6), Color(color, 0.0), true)
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(18, 6)
	motes.direction = Vector2(0, -1)
	motes.spread = 12.0
	motes.initial_velocity_min = 25.0
	motes.initial_velocity_max = 80.0
	motes.scale_amount_max = 2.5
	_flash(at, color, 4.0, 1.2, 0.6)


## Respingo de liquido (frasco acido): jato que sobe e cai em gotas.
func splash(at: Vector3, color: Color) -> void:
	_tell("splash", [at, color])
	var jet := _particles(Iso.to_screen(at + Vector3.UP * 0.3), 14, 0.5, Color(color.darkened(0.15), 0.8), Color(color, 0.0), false)
	jet.direction = Vector2(0, -1)
	jet.spread = 70.0
	jet.initial_velocity_min = 30.0
	jet.initial_velocity_max = 80.0
	jet.gravity = Vector2(0, 280)
	jet.scale_amount_max = 2.0
	_flash(at, color, 2.0, 0.35, 0.25)


# ---------------------------------------------------------------------- apoio

## Explosao unica de particulas que se apaga sozinha.
func _particles(at: Vector2, amount: int, life: float, from: Color, to: Color, glow: bool) -> CPUParticles2D:
	var node := CPUParticles2D.new()
	node.position = at
	node.one_shot = true
	node.explosiveness = 0.95
	node.amount = amount
	node.lifetime = life
	node.gravity = Vector2.ZERO
	node.color_ramp = _ramp(from, to)
	if glow:
		node.material = Iso.additive()
	node.z_index = 2 if glow else 1
	world.add_child(node)
	node.emitting = true
	node.create_tween().tween_callback(node.queue_free).set_delay(life + 0.3)
	return node


func _flash(at: Vector3, color: Color, radius: float, energy: float, seconds: float) -> void:
	var light := world.add_light(at + Vector3.UP * 0.5, color, radius, energy)
	var fade := light.create_tween()
	fade.tween_property(light, "energy", 0.0, seconds)
	fade.tween_callback(light.queue_free)


static func _ramp(from: Color, to: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	return gradient
