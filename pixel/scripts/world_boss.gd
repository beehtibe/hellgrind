class_name WorldBoss
extends Node
## O Chefe Mundial no lado de quem joga: o portal na vila, o aviso no topo da tela, o placar de dano
## e o bau pessoal. Quem abre, fecha e soma o dano de todos e o servidor (net.gd, "Chefe Mundial").

const BESIDE_MONUMENT := Vector3(-4.3, 0, 0.3)    # o portal fica a esquerda do Monumento da Provacao
const PORTAL_SIZE := 1.6
const COLOR := Color(0.55, 1.0, 0.3)
const SEND_EVERY := 1.0           # de quanto em quanto o dano vai para o servidor
const NEWS_FOR := 25.0            # quanto tempo o aviso de fim fica no topo
## A arena se desfaz conforme a vida do chefe cai: em cada marca, mais rachaduras de lava e escombros.
const RUIN_MARKS := [0.85, 0.7, 0.55, 0.4, 0.25, 0.1]
const RUIN_AIR := Color(0.78, 0.36, 0.26)      # o ar da arena no fim, avermelhado
const LAVA := Color(1.0, 0.42, 0.08)

var main: Node

var _portal: Node2D               # o vortice verde, maior que o portal comum
var _portal_light: Node
var _layer := CanvasLayer.new()
var _banner := Control.new()
var _board := Control.new()
var _send := 0.0
var _dealt := {}                  # evento -> dano que eu fiz (decide quem ganha bau)
var _seen_state := ""
var _seen_id := -1
var _news := ""                   # "derrotado" / "fugiu" do ultimo evento
var _news_left := 0.0
var ruin := 0.0                   # 0 = arena inteira, 1 = em ruinas (main escurece o ar com isso)
var _ruin_stage := 0
var _ruin_shown := 0.0
var _scars: Array = []            # crateras, rachaduras e brasas desenhadas na arena
var _scar_seed := -1


func _ready() -> void:
	_layer.layer = 6
	add_child(_layer)
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.draw.connect(_draw_banner)
	_layer.add_child(_banner)
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	_layer.add_child(_board)
	Net.boss_changed.connect(_on_changed)


func _process(delta: float) -> void:
	_send -= delta
	if _send <= 0.0:
		_send = SEND_EVERY
		if Monster.world_damage > 0:
			var event: int = Net.boss.get("id", -1)
			_dealt[event] = _dealt.get(event, 0) + Monster.world_damage
			Net.boss_hit(Monster.world_damage)
			Monster.world_damage = 0
	_news_left = maxf(_news_left - delta, 0.0)
	_update_ruin(delta)
	_update_portal()
	_banner.queue_redraw()
	_board.queue_redraw()


func is_open() -> bool:
	return Net.online() and Net.boss.get("state", "") == "aberto"


## Ganha o bau quem acertou o chefe deste evento.
func earned() -> bool:
	return _dealt.get(Net.boss.get("id", -1), 0) > 0 or my_rank() > 0


## Minha posicao no placar (0 = fora dele).
func my_rank() -> int:
	var me: String = Net.roster.get(Net.my_id(), {}).get("name", Net.my_name)
	var ranking: Array = Net.boss.get("ranking", [])
	for i in ranking.size():
		if ranking[i][0] == me:
			return i + 1
	return 0


## O chefe caiu neste computador: avisa o servidor (ele conta uma vez so por evento).
func on_died(monster: Monster) -> void:
	Net.boss_down(Net.boss.get("id", -1))
	main.hotbar.notify("%s caiu! Abra o baú do chefe para pegar seu prêmio." % monster.info.name)


## O que o bau pessoal da a mais, pela posicao no placar: [itens raros, unico garantido].
func bonus() -> Array:
	var rank := my_rank()
	if rank == 1:
		return [2, true]
	if rank in [2, 3]:
		return [1, true]
	if rank > 0 and rank <= 10:
		return [1, false]
	return [0, false]


func _on_changed() -> void:
	var state: String = Net.boss.get("state", "")
	var id: int = Net.boss.get("id", -1)
	if id == _seen_id and state == _seen_state:
		return
	var fresh := id != _seen_id
	_seen_id = id
	_seen_state = state
	match state:
		"aberto":
			if fresh:
				main.hotbar.notify("%s despertou! Um portal se abriu na vila (nível %d)." % [Campaign.AREAS.mundial.boss[1], Net.boss.level])
		"derrotado":
			_news = state
			_news_left = NEWS_FOR
			var ranking: Array = Net.boss.get("ranking", [])
			var best: String = (" Maior dano: %s." % ranking[0][0]) if not ranking.is_empty() else ""
			main.hotbar.notify("%s foi derrotado!%s" % [Campaign.AREAS.mundial.boss[1], best])
		"fugiu":
			_news = state
			_news_left = NEWS_FOR
			main.hotbar.notify("O tempo acabou: %s fugiu, sem deixar prêmio." % Campaign.AREAS.mundial.boss[1])
			# Quem esta na arena ve o chefe sumir.
			if main.here() == Net.BOSS_AREA and main.dungeon != null and not main.dungeon.dead.has(main.dungeon.boss_slot):
				main.bestiary.bury([main.dungeon.boss_slot])
				main.journey.place(Net.BOSS_AREA).chest = true       # fugiu: nao ha bau


# --------------------------------------------------------------------- portal da vila

func _update_portal() -> void:
	var show := is_open()
	if show and _portal == null:
		_portal = Node2D.new()
		_portal.position = Iso.to_screen(_portal_at()).round()
		_portal.scale = Vector2.ONE * PORTAL_SIZE
		_portal.modulate = Color(1.0, 1.15, 0.7)
		var swirl := TownPortal.new()
		swirl.green = true
		_portal.add_child(swirl)
		main.world.stage.add_child(_portal)
		_portal_light = main.world.add_light(Vector3.ZERO, COLOR, 5.0, 1.1, _portal)
		main._mark_map()
	elif not show and _portal != null:
		_portal.queue_free()
		_portal = null
		main._mark_map()


func _portal_at() -> Vector3:
	return Village.MONUMENT + BESIDE_MONUMENT


func portal_at(screen: Vector2) -> bool:
	return _portal != null and main.region == "vila" and (main._near_on_screen(_portal_at() + Vector3.UP * 1.4, screen, 30)
			or main._near_on_screen(_portal_at() + Vector3.UP * 0.4, screen, 24))


func go_portal() -> void:
	if main.player.state == Player.State.DEAD or not is_open():
		return
	main._walk_to(_portal_at() + Vector3(0.9, 0, 0.6), func():
		if is_open():
			main.travel(Net.BOSS_AREA, "entrada"))


## Etiqueta flutuante do portal: [texto, ponto, cor] ou [].
func label(mouse: Vector2) -> Array:
	if _portal == null or main.region != "vila":
		return []
	var text := "Portal: %s\nNível %d  ·  fecha em %s" % [Campaign.AREAS.mundial.boss[1], Net.boss.level, clock(Net.boss_left())]
	if portal_at(mouse):
		text += "\nClique: entrar na arena"
	return [text, _portal_at() + Vector3.UP * 3.6, COLOR]


## Marca no mapa da vila.
func mark() -> Array:
	return [_portal_at(), COLOR, "Chefe Mundial"] if _portal != null else []


static func clock(seconds: float) -> String:
	var s := int(ceilf(seconds))
	return "%02d:%02d" % [s / 60, s % 60]


# --------------------------------------------------------------------- aviso e placar

## Faixa no topo da tela: o portal aberto (para todos online) ou como terminou.
func _draw_banner() -> void:
	if main == null or main.loading.busy():
		return
	var text := ""
	var sub := ""
	var tone := COLOR
	if is_open():
		if main.here() == Net.BOSS_AREA:
			text = "%s  ·  foge em %s" % [Campaign.AREAS.mundial.boss[1].to_upper(), clock(Net.boss_left())]
			sub = "%d herói(s) na arena  ·  ele ignora %d%% do dano" % [int(Net.boss.get("inside", 0)),
					roundi(Monster.world_guard(main.bestiary.crowd) * 100.0)]
		else:
			text = "CHEFE MUNDIAL: PORTAL ABERTO NA VILA"
			sub = "%s  ·  nível %d  ·  fecha em %s  ·  %d herói(s) lutando" % [Campaign.AREAS.mundial.boss[1], Net.boss.level,
					clock(Net.boss_left()), int(Net.boss.get("inside", 0))]
	elif _news_left > 0.0:
		if _news == "derrotado":
			text = "%s FOI DERROTADO!" % Campaign.AREAS.mundial.boss[1].to_upper()
			tone = Color(1.0, 0.82, 0.35)
		else:
			text = "%s FUGIU" % Campaign.AREAS.mundial.boss[1].to_upper()
			tone = Color(1.0, 0.45, 0.35)
		sub = "Próximo despertar em %s" % clock(Net.boss_left())
	else:
		return
	var font := ThemeDB.fallback_font
	var view := _banner.size
	var width := maxf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 70.0
	var box := Rect2(view.x * 0.5 - width * 0.5, 8, width, 52)
	var pulse := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 400.0))
	_banner.draw_rect(box.grow(3), Color(0, 0, 0, 0.85))
	_banner.draw_rect(box, Color(0.07, 0.09, 0.05, 0.94))
	_banner.draw_rect(box, Color(tone, pulse), false, 2.0)
	_banner.draw_rect(box.grow(-4), Color(tone, 0.25), false, 1.0)
	for side in [-1, 1]:          # dois losangos nas pontas
		var c := Vector2(box.get_center().x + side * (width * 0.5 - 18.0), box.get_center().y)
		_banner.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(7, 0), c + Vector2(0, 8), c + Vector2(-7, 0)]), Color(tone, pulse))
	_centered(_banner, font, Vector2(box.get_center().x, box.position.y + 25), text, 20, tone)
	_centered(_banner, font, Vector2(box.get_center().x, box.position.y + 44), sub, 14, Color(0.9, 0.88, 0.8))


## Placar de dano, so dentro da arena.
func _draw_board() -> void:
	if main == null or main.loading.busy() or main.here() != Net.BOSS_AREA or Net.boss.is_empty():
		return
	var ranking: Array = Net.boss.get("ranking", [])
	var font := ThemeDB.fallback_font
	var rows := maxi(ranking.size(), 1)
	var box := Rect2(14, 150, 250, 40 + rows * 20)
	_board.draw_rect(box.grow(2), Color(0, 0, 0, 0.8))
	_board.draw_rect(box, Color(0.06, 0.07, 0.05, 0.9))
	_board.draw_rect(box, Color(COLOR, 0.7), false, 1.5)
	_board.draw_string(font, box.position + Vector2(12, 22), "PLACAR DE DANO", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COLOR)
	if ranking.is_empty():
		_board.draw_string(font, box.position + Vector2(12, 46), "Ninguém acertou ainda", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.7, 0.65))
		return
	var top: int = maxi(int(ranking[0][1]), 1)
	var mine := my_rank()
	for i in ranking.size():
		var y := box.position.y + 34 + i * 20
		var share := float(ranking[i][1]) / top
		_board.draw_rect(Rect2(box.position.x + 8, y, (box.size.x - 16) * share, 16), Color(COLOR, 0.18 if i + 1 != mine else 0.35))
		var tone: Color = [Color(1.0, 0.82, 0.3), Color(0.85, 0.88, 0.95), Color(0.85, 0.6, 0.35)][i] if i < 3 else Color(0.85, 0.85, 0.8)
		_board.draw_string(font, Vector2(box.position.x + 12, y + 13), "%d. %s" % [i + 1, ranking[i][0]], HORIZONTAL_ALIGNMENT_LEFT, 160, 13, tone)
		_board.draw_string(font, Vector2(box.position.x + 12, y + 13), str(ranking[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 24, 13, tone)


func _centered(canvas: Control, font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	canvas.draw_string_outline(font, at - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0, 0, 0, 0.9))
	canvas.draw_string(font, at - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


# --------------------------------------------------------------------- a arena em ruinas

func _update_ruin(delta: float) -> void:
	var dungeon: Dungeon = main.dungeon
	var here: bool = main.here() == Net.BOSS_AREA and dungeon != null and dungeon.world_boss
	if not here or dungeon.seed_value != _scar_seed:
		_clear_scars()
		if not here:
			return
		_scar_seed = dungeon.seed_value
	var stage := _ruin_stage
	if not dungeon.dead.has(dungeon.boss_slot):
		var boss: Monster = main.bestiary.by_slot(dungeon.boss_slot)
		if boss != null and not boss.dead:
			var left: float = boss.life / maxf(boss.info.life, 1.0)
			stage = RUIN_MARKS.filter(func(mark): return left <= mark).size()
	# Quem entra com a luta no meio ve a arena ja quebrada, sem os tremores de cada etapa.
	var late := _ruin_stage == 0 and stage > 1
	while _ruin_stage < stage:
		_ruin_stage += 1
		_crumble(_ruin_stage, not late)
	_ruin_shown = move_toward(_ruin_shown, float(_ruin_stage) / RUIN_MARKS.size(), delta * 0.25)
	ruin = _ruin_shown


## Uma etapa da ruina: o chao treme, racha em lava e solta brasas.
func _crumble(stage: int, loud: bool) -> void:
	var dungeon: Dungeon = main.dungeon
	var center: Vector3 = dungeon.arena
	var reach: float = dungeon.arena_radius
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([dungeon.seed_value, stage])     # a mesma ruina para todo o grupo
	if loud:
		main.hotbar.notify(["A arena treme sob os golpes do Devorador.", "O chão começa a rachar em lava!",
				"As colunas estão cedendo!", "A arena está desmoronando!", "Lava por toda parte!", "Não resta nada de pé!"][stage - 1])
	for i in 3 + stage:
		var at: Vector3 = center + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(4.0, reach - 1.0)
		_scar_crack(at, rng.randf() * TAU, rng.randf_range(4.0, 6.0 + stage), rng)
		if loud and i < 3:
			main.fx.hush(true)
			main.fx.slam(at, 2.4)
			main.fx.hush(false)
	for i in 2:
		var at: Vector3 = center + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(3.0, reach - 2.0)
		var sparks := SkillFx.embers()
		sparks.amount = 14
		sparks.emission_rect_extents = Vector2(40, 16)
		sparks.position = Iso.to_screen(at)
		main.world.add_child(sparks)
		_scars.append(sparks)


## Rachadura de lava permanente (so enfeite: o que mata sao as fissuras do chefe). Usa a arte da fissura.
func _scar_crack(at: Vector3, angle: float, length: float, rng: RandomNumberGenerator) -> void:
	var dir := Vector3(cos(angle), 0, sin(angle))
	var points := PackedVector3Array([at])
	var steps := maxi(roundi(length / 3.0), 1)
	for k in steps:
		var side := Vector3(-dir.z, 0, dir.x) * rng.randf_range(-0.4, 0.4)
		points.append(at + dir * (length * (k + 1) / steps) + side)
	var crack := LavaFissure.new()
	crack.points = points
	crack.width = 0.9
	crack.still = true
	crack.position = Iso.to_screen(at)
	crack.modulate = Color(0.9, 0.85, 0.8)
	main.world.add_child(crack)
	_scars.append(crack)


## O soco do chefe: uma cratera de pedra quebrada (arte do ChatGPT) que fica ate o fim da luta.
func crater(at: Vector3, radius: float) -> void:
	if main.here() != Net.BOSS_AREA:
		return
	var pit := Sprite2D.new()
	pit.texture = load("res://assets/cenario/fissura/cratera_%d.png" % (absi(hash([at.x, at.z])) % 3))
	pit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pit.position = Iso.to_screen(at).round()
	pit.z_index = -1
	var wide := radius * 2.5 * Iso.PPM
	pit.scale = Vector2.ONE * (wide / pit.texture.get_width())
	pit.flip_h = hash([at.z, at.x]) % 2 == 0
	main.world.add_child(pit)
	main.world.add_light(Vector3.ZERO, LAVA, 4.0, 0.85, pit)
	# Surge num estalo: grande e apagado, assenta no tamanho.
	var final := pit.scale
	pit.scale = final * 1.25
	pit.modulate = Color(2.0, 1.6, 1.2)
	var settle := pit.create_tween().set_parallel()
	settle.tween_property(pit, "scale", final, 0.25).set_ease(Tween.EASE_OUT)
	settle.tween_property(pit, "modulate", Color.WHITE, 0.6)
	_scars.append(pit)


func _clear_scars() -> void:
	for node in _scars:
		if is_instance_valid(node):
			node.queue_free()
	_scars.clear()
	_ruin_stage = 0
	_ruin_shown = 0.0
	ruin = 0.0
	_scar_seed = -1
