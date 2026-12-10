extends Node2D
## Monta o mundo, a camera, as janelas e os controles.

# Variaveis porque o editor da vila muda o boneco e o bau de lugar.
var DUMMY_POS: Vector3:
	get: return Village.DUMMY
var CHEST_POS: Vector3:
	get: return Village.CHEST
const SAVE_EVERY := 5.0
const LEAP_REACH := 7.0
const HOLY := Color(1.0, 0.85, 0.4)
const COMET := Color(0.4, 0.65, 1.0)
const WEAPON_SLOTS := ["arma", "arma2"]
const ZOOMS := [2.0, 3.0, 4.0, 5.0]

var world: World
var player: Player
var camera: Camera2D
var loot: Loot
var inventory: Inventory
var sheet: CharacterSheet
var forge: ForgeWindow
var skill_menu: SkillMenu
var hotbar: Hotbar
var hud_menu: HudMenu
var actions: Array = []             # tudo o que o menu e o teclado fazem
var debug_menu: DebugMenu
var map_editor: MapEditor
var debug_tools := DebugTools.new()
var online: OnlineSession          # null jogando sozinho
var dungeon: Dungeon               # o lugar montado (continua vivo enquanto se visita a vila)
var journey := Journey.new()
var region := "vila"                # o mapa desenhado: "vila" ou "campo"
var loading: LoadingScreen
var dialog: Dialog
var pause_menu: PauseMenu
var wiki: Wiki
var waypoint_map: WaypointMap
const DifficultyWindow := preload("res://scripts/difficulty_window.gd")
var difficulty_window: DifficultyWindow
var quest_log: QuestLog
const QuestEvents := preload("res://scripts/quest_events.gd")
var quest_events: QuestEvents
var death_notice: DeathNotice
var mouse_binds: MouseBinds
var _quest_mark: TextureRect
var boss_mechanics: BossMechanics
var buff_bar: BuffBar
var _village_seen := PackedByteArray()
var _portal_nodes: Array = []        # os portais desenhados (o meu e os do grupo)
var _portal_goal := Vector3.INF      # onde se sai ao atravessar o portal da vila
var _overlay := Control.new()        # a barra de vida do heroi
var _boss_chest: Sprite2D           # so existe depois do chefe cair e ate ser esvaziado
var _chest_circle: Array = []       # o obstaculo dele, tirado do caminho enquanto nao ha bau
var _chest_opening := false
const BossArena := preload("res://scripts/boss_arena.gd")
var boss_arena := BossArena.new()
var _quakes: Array = []              # tremores da tela valendo agora: [segundos, forca em pixels]
var world_boss := WorldBoss.new()    # o Chefe Mundial: portal na vila, aviso no topo, placar e bau
var _tags: Array = []               # etiquetas flutuantes
var _quest_ready := false
var _fires: Array = []              # chao em chamas: {"at", "radius", "left", "tick"}
var _aura := 0.0                    # tempo ate o proximo pulso do Escudo vivo
var _storm := 0.0                   # angulo dos raios soltos no giro
var spin_effect: SpinEffect
var fx := SkillFx.new()
var class_skills := ClassSkills.new()      # habilidades novas das quatro classes e o tiro do arco / cajado
var bestiary: Bestiary
var automap: Automap
var minimap: Minimap
var fps: FpsMeter
var hero := Hero.new()
var dummy: Sprite2D
var chest: Sprite2D
const KillStreak := preload("res://scripts/kill_streak.gd")
const BURST_WAIT := 0.8        # tempo para sair de perto do que vai estourar
var streak := KillStreak.new()
var hud: Label

var zoom := 3.0
var _zoom_now := 3.0
var _spin_key := KEY_NONE
var _repeat_id := ""                 # habilidade da barra que continua sendo usada enquanto a tecla segura
var _repeat_key := KEY_NONE
const BUFFER := 0.4                   # por quanto tempo um toque dado cedo demais ainda vale
var _next_id := ""                    # habilidade (ou "esquiva") apertada com o heroi ocupado
var _next_key := KEY_NONE
var _next_left := 0.0
var _run_over: Array = []             # alvos ja atingidos pela investida atual
var _dash_id := "investida"
var _dodge_wait := 0.0         # recarga do dash do espaco
const DODGE_RANGE := 3.4
const DODGE_COOLDOWN := 1.1
var _cast_id := "raio"
var orbit: DaggerOrbit
var _orbit_hits := {}                # bicho -> segundos ate poder ser cortado de novo
var _smokes: Array = []              # nuvens de fumaca: {"at", "radius", "left", "tick"}
var _air: CanvasModulate
var _torch: PointLight2D
var _zone := ""
var _chase := 0.0
var _since_hit := 99.0
var _flinch := 0.0
var _revive_in := 0.0
var _holding := false
var _save_in := SAVE_EVERY
var _restarting := false
var _repath := 0.0
var _look_at := Vector2.ZERO
var _texts: Array = []              # [rotulo, ponto no mundo, idade]
var _text_layer := CanvasLayer.new()
var _lid: Tween
var _wobble: Tween
var _flask_sounds := {}      # "vida" / "mana" -> tocador


func _ready() -> void:
	Assets.start()
	_air = CanvasModulate.new()
	add_child(_air)
	world = World.new()
	add_child(world)
	_build_props()

	player = Player.new()
	player.world = world
	world.stage.add_child(player)
	orbit = DaggerOrbit.new()
	player.add_child(orbit)
	player.attack_landed.connect(_on_attack_landed)
	player.cast_released.connect(_cast_bolts)
	player.spin_hit.connect(_on_spin_hit)
	for kind in ["vida", "mana"]:
		var sound := AudioStreamPlayer.new()
		# Lido direto do wav, como os sons de queda (loot.gd).
		sound.stream = AudioStreamWAV.load_from_file("res://assets/audio/frasco_%s.wav" % kind)
		add_child(sound)
		_flask_sounds[kind] = sound
	player.dash_moved.connect(_on_dash_moved)
	player.dash_ended.connect(_on_dash_ended)
	player.leap_landed.connect(_on_leap_landed)
	player.flame_struck.connect(_on_flame)
	player.shield_raised.connect(_on_shield)
	spin_effect = SpinEffect.new()
	spin_effect.player = player
	spin_effect.setup(world.stage)
	fx.player = player
	fx.hero = hero
	fx.world = world
	fx.setup()
	class_skills.main = self
	boss_arena.main = self
	add_child(boss_arena)
	world_boss.main = self
	add_child(world_boss)
	boss_mechanics = BossMechanics.new()
	boss_mechanics.player = player
	boss_mechanics.hero = hero
	boss_mechanics.world = world
	boss_mechanics.fx = fx
	boss_mechanics.scenery = world_boss
	boss_mechanics.on_quake = quake
	boss_mechanics.on_strike = func(raw, element, who, pierce):
		bestiary.last_attacker = who
		_on_monster_attack(raw, element, false, pierce)
	boss_mechanics.on_call = func(text): hotbar.notify(text)
	_torch = world.add_light(Vector3.ZERO, Color(1.0, 0.82, 0.62), 5.0, 0.8)

	camera = Camera2D.new()
	add_child(camera)
	camera.make_current()

	_build_inventory()
	_build_bestiary()
	_build_automap()
	_build_hud()
	loading = LoadingScreen.new()
	add_child(loading)
	if not _load_game():
		for slot in Array(Armor.PIECES) + WEAPON_SLOTS:
			_on_equipment_changed(slot)
		player.pos = Village.START
		player.sync()
		_scatter_start_loot()
	# Online todo mundo chega pela vila.
	if Net.online() and not Village.contains(player.pos):
		player.pos = world.free_spot(Village.START)
		player.sync()
	_sync_region()
	_place_portal()
	_zone = Progress.zone(player.pos)[2]
	if Net.online():
		_start_online()
		Net.connected.connect(_start_online)
		Net.dropped.connect(_keep_trying)
	_apply_options()
	_update_camera(1.0)
	_update_daylight()
	# So mostra o jogo com tudo carregado e os quadros lisos.
	loading.cover(here(), Assets.share)
	# Por ultimo na arvore: com o editor aberto, ele recebe o mouse e o teclado antes de todos.
	var editor_layer := CanvasLayer.new()
	editor_layer.layer = 20
	add_child(editor_layer)
	map_editor = MapEditor.new()
	map_editor.main = self
	editor_layer.add_child(map_editor)


const RETRY_EVERY := 5.0
const RETRIES := 24                  # dois minutos tentando

var _retry: Timer
var _retries := 0


func _start_online() -> void:
	if online != null:
		return
	if _retry != null:
		_retry.stop()
		hotbar.notify("Reconectado (o grupo precisa ser refeito)")
	online = OnlineSession.new()
	online.main = self
	add_child(online)


## Caiu a conexao: segue jogando e tenta voltar sozinho.
func _keep_trying() -> void:
	if _retry == null:
		_retry = Timer.new()
		_retry.wait_time = RETRY_EVERY
		_retry.process_mode = Node.PROCESS_MODE_ALWAYS
		_retry.timeout.connect(func():
			if Net.status != "off" or loading.busy():
				return
			_retries -= 1
			if _retries < 0:
				_retry.stop()
				hotbar.notify("Não deu para reconectar: volte pelo menu")
				return
			Net.rejoin())
		add_child(_retry)
	_retries = RETRIES
	_retry.start()


func _build_automap() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	automap = Automap.new()
	automap.world = world
	automap.player = player
	automap.bestiary = bestiary
	automap.friends = func(): return [] if online == null else online.friends()
	layer.add_child(automap)
	minimap = Minimap.new()
	minimap.automap = automap
	minimap.inventory = inventory
	layer.add_child(minimap)
	inventory.others.append(minimap)
	quest_log = QuestLog.new()
	quest_log.journey = journey
	quest_log.inventory = inventory
	quest_log.hero = hero
	quest_log.minimap = minimap
	quest_log.on_click = _show_quest_target
	quest_log.on_pause = pause_quest
	layer.add_child(quest_log)
	quest_events = QuestEvents.new()
	quest_events.main = self
	layer.add_child(quest_events)
	death_notice = DeathNotice.new()
	layer.add_child(death_notice)
	var top := CanvasLayer.new()
	top.layer = 3
	add_child(top)
	fps = FpsMeter.new()
	fps.bestiary = bestiary
	top.add_child(fps)


## O que foi escolhido no menu de configuracoes vale por cima da partida salva.
func _apply_options() -> void:
	Options.apply_volume()
	if Options.chosen("zoom"):
		zoom = Options.read("zoom")
		_zoom_now = zoom
	if Options.chosen("fps"):
		fps.visible = Options.read("fps")
	if Options.chosen("tela_cheia"):
		Options.apply_fullscreen(Options.read("tela_cheia"))


## O contrario: mudancas feitas pelas teclas aparecem nas configuracoes.
func _keep_options() -> void:
	Options.write("zoom", zoom)
	Options.write("fps", fps.visible)
	Options.write("tela_cheia", Options.fullscreen())


# ------------------------------------------------------------ partida e reinicio

func _load_game() -> bool:
	var data := SaveGame.read()
	if data.is_empty():
		return false
	# Entrar de novo na partida comeca com o chao vazio, tenha ela sido fechada como for. So o F5 mantem.
	if not data.get("keep_ground", false):
		data.ground = []
		for place in data.get("journey", {}).get("places", {}).values():
			place.drops = []
	SaveGame.apply(data, hero, inventory, loot, player)
	_restore_journey(data)
	var removed := _remove_foreign_gear()
	for slot in Array(Armor.PIECES) + WEAPON_SLOTS:
		_on_equipment_changed(slot)
	var swept := 0
	if not data.get("journey", {}).get("swept", false):
		swept = _sweep_village()
	var window: Dictionary = data.get("window", {})
	if not window.is_empty():
		zoom = window.zoom
		_zoom_now = zoom
		DisplayServer.window_set_mode(window.mode)
		if window.mode == DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(window.size)
			DisplayServer.window_set_position(window.position)
	hotbar.notify("Partida carregada" if swept == 0 else "Chão da vila limpo: %d itens apagados" % swept)
	if removed > 0:
		hotbar.notify("Itens de outra classe foram para a mochila: %d" % removed)
	return true


## Tira do corpo o que e de outra classe (vestido antes da regra); sem espaco na mochila, fica.
func _remove_foreign_gear() -> int:
	var count := 0
	for slot: String in inventory.equipped.keys():
		var item: Dictionary = inventory.equipped[slot]
		if not Items.class_of(item) in ["", hero.class_id] and inventory.add(item):
			inventory.take_equipped(slot)
			count += 1
	return count


func _save_game(keep_ground := false, background := false) -> bool:
	# Com itens na mesa de negociacao eles nao estao na mochila: espera a mesa fechar para salvar.
	# Pagamento de uma compra a caminho: idem.
	if online != null and (online.hud.trade.visible or online.hud.stall.paying()):
		return false
	_keep_options()
	var data := SaveGame.collect(hero, inventory, loot, player)
	data["keep_ground"] = keep_ground
	_note_area()
	data["journey"] = journey.save()
	data["window"] = {
		"zoom": zoom, "mode": DisplayServer.window_get_mode(),
		"size": DisplayServer.window_get_size(), "position": DisplayServer.window_get_position(),
	}
	if background:
		SaveGame.write_later(data)
		return true
	return SaveGame.write(data)


## Remonta a jornada salva. Partidas de antes da campanha comecam na vila, com tudo o que tinham.
func _restore_journey(data: Dictionary) -> void:
	journey = Journey.from(data.get("journey", {}))
	quest_log.journey = journey
	Progress.difficulty = journey.difficulty
	if journey.loaded != "":
		var id: String = journey.loaded
		journey.loaded = ""
		if id != Net.BOSS_AREA:          # a arena do Chefe Mundial so existe enquanto o servidor a mantem aberta
			_load_area(id)
	var lost := func(at: Vector3): return not Village.contains(at) and (at.x < Dungeon.SPLIT or dungeon == null)
	if lost.call(player.pos):
		player.pos = world.free_spot(Village.START)
		player.sync()
	if Village.contains(player.pos):
		Progress.difficulty = journey.difficulty
	hero.hostility = 0 if Village.contains(player.pos) else Campaign.resist_need(journey.loaded)
	for drop in loot.drops.duplicate():
		if lost.call(drop.at):
			loot.remove(drop)
			loot.spawn(drop.item, world.free_spot(Village.START + Vector3(randf_range(-3.0, 3.0), 0, randf_range(0.6, 3.0))), true)


## Monta no mundo o lugar `id` da jornada, guardando o que estava montado antes.
func _load_area(id: String) -> void:
	if dungeon != null and journey.loaded == id:
		return
	_unload_area()
	var place := journey.place(id)
	Progress.difficulty = place.get("difficulty", 0)
	dungeon = Dungeon.new(place.seed, id)
	for slot in place.dead:
		dungeon.dead[slot] = true
	dungeon.seen = place.seen
	world.open_dungeon(dungeon)
	journey.loaded = id
	bestiary.populate(dungeon)
	for drop in place.drops:
		loot.spawn(drop.item, drop.at, true)
	place.drops = []
	if dungeon.waypoint != Vector3.INF:
		world.set_waypoint("campo", dungeon.waypoint, journey.waypoints.has(id))
	if dungeon.waypoint_end != Vector3.INF:
		world.set_waypoint("campo_fim", dungeon.waypoint_end, journey.waypoints.has(id + ":fim"))
	_chest_circle = world.circle_at(dungeon.chest)
	_solid_chest(false)
	boss_arena.build(dungeon)
	quest_events.refresh()


## Anota no diario da jornada como esta o lugar montado.
func _note_area() -> void:
	if dungeon == null:
		return
	var place := journey.place(journey.loaded)
	place.dead = dungeon.dead.keys()
	place.seen = automap.seen.duplicate() if region == "campo" else dungeon.seen


func _unload_area() -> void:
	if dungeon == null:
		return
	_note_area()
	_show_region("vila")
	var place := journey.place(journey.loaded)
	place.drops = []
	for drop in loot.drops.duplicate():
		if drop.at.x >= Dungeon.SPLIT:
			if not drop.has("uid"):          # o compartilhado fica no servidor
				place.drops.append({"item": drop.item, "at": drop.at})
			loot.remove(drop)
	quest_events.clear()
	bestiary.clear()
	_fires.clear()
	class_skills.clear()
	_remove_boss_chest()
	_chest_circle = []
	boss_arena.clear()
	player.fence = Vector3.INF
	dungeon = null
	world.close_dungeon()
	journey.loaded = ""


## Troca o mapa desenhado (vila ou campo), guardando o que ja foi descoberto no outro.
func _show_region(next: String) -> void:
	if next == region:
		return
	if region == "campo":
		dungeon.seen = automap.seen.duplicate()
	else:
		_village_seen = automap.seen.duplicate()
	region = next
	if region == "campo":
		automap.use(Dungeon.area())
		automap.restore(dungeon.seen)
	else:
		automap.use(Village.area())
		automap.restore(_village_seen)
	_mark_map()


func _region_of(at: Vector3) -> String:
	return "campo" if dungeon != null and at.x >= Dungeon.SPLIT else "vila"


func _sync_region() -> void:
	_show_region(_region_of(player.pos))


## O lugar onde o heroi esta: "vila" ou o id do mapa ou da DG.
func here() -> String:
	return "vila" if region == "vila" else journey.loaded


## Passagens, waypoint, portal e gente marcados no mapa.
func _mark_map() -> void:
	var marks: Array = []
	for gate in _gates_here():
		marks.append([gate.at, Color(0.35, 1.0, 0.55), _gate_name(gate)])
	if region == "vila":
		marks.append([Village.WAYPOINT, Color(0.4, 0.7, 1.0), "Waypoint"])
		marks.append([Village.MERCHANT, Color(1.0, 0.8, 0.25), "Mercador"])
		marks.append([Village.PRIESTESS, Color(1.0, 0.95, 0.75), "Ilda"])
		marks.append([Village.MASTER, Color(0.6, 0.78, 1.0), "Mestre"])
		marks.append([Village.CHEST, Color(0.9, 0.65, 0.2), "Baú"])
		marks.append([Village.FORGE, Color(1.0, 0.55, 0.2), "Forja"])
		marks.append([Village.MONUMENT, Color(1.0, 0.3, 0.25), "Monumento"])
		if not world_boss.mark().is_empty():
			marks.append(world_boss.mark())
	elif dungeon != null:
		for stone in _waypoints_here():
			marks.append([stone.at, Color(0.4, 0.7, 1.0), "Waypoint"])
		if _boss_chest != null:
			marks.append([dungeon.chest, Color(1.0, 0.8, 0.25), "Baú do chefe"])
	for portal in _portals_here():
		marks.append([portal.at, Color(0.35, 0.65, 1.0), "Portal" if online == null else "Portal de " + portal.name])
	marks.append_array(quest_events.marks())
	automap.marks = marks


# -------------------------------------------------------------------- travessias

## Vai para outro lugar, com a tela de carregamento. `how` diz por onde se chega.
func travel(id: String, how: String, fresh := false) -> void:
	if loading.busy() or player.state == Player.State.DEAD:
		return
	_close_windows()
	player.cancel()
	player.stop()
	bestiary.target = null
	_holding = false
	loading.hold = Callable()
	if online != null:
		online.request(id, fresh)
		loading.hold = online.answered
	loading.start(id, _arrive.bind(id, how, fresh))


func _arrive(id: String, how: String, fresh: bool) -> void:
	var to := Village.START
	if id == "vila":
		to = {"portao": Village.GATE_ARRIVAL, "portal": Village.ARRIVAL,
				"waypoint": Village.WAYPOINT + Vector3(0, 0, 0.6)}.get(how, Village.START)
	else:
		if fresh:
			if journey.loaded == id:
				_unload_area()
			journey.renew(id)
		if online != null:
			online.prepare(id)
		elif journey.place(id).get("difficulty", 0) != journey.difficulty:
			# Mapa herdado do grupo em outra dificuldade: sozinho, e sorteado de novo na sua.
			if journey.loaded == id:
				_unload_area()
			journey.renew(id)
		_load_area(id)
		if how == "portal" and _portal_goal != Vector3.INF:
			to = _portal_goal + Vector3(0, 0, 0.9)
		else:
			to = dungeon.arrivals.get(how, dungeon.arrival)
	if id == "vila":
		hero.refill_flasks()
	Progress.difficulty = journey.difficulty if id == "vila" else int(journey.place(id).get("difficulty", 0))
	_teleport(to)
	if online != null:
		online.arrived()
	_place_portal()
	_zone = Progress.zone(player.pos)[2]
	var arrived := ("Novo sorteio: %s" if fresh else "%s") % Campaign.name_of(here())
	hero.hostility = Campaign.resist_need(here())
	if Campaign.elements_of(here()).any(func(element): return hero.exposure(element) > 0.0):
		arrived = Campaign.hostile_text(here())
	if Progress.difficulty > 0 and id != "vila":
		arrived = "%s  ·  %s" % [Progress.mode().name, arrived]
	hotbar.notify(arrived)
	_save_game()


func _teleport(to: Vector3) -> void:
	player.cancel()
	player.stop()
	_close_windows()
	bestiary.target = null
	_holding = false
	player.fence = Vector3.INF
	player.pos = world.free_spot(to)
	player.sync()
	_sync_region()
	_update_camera(1.0)
	_update_daylight()


func _close_windows() -> void:
	inventory.close_stash()
	inventory.close_shop()
	dialog.close()
	difficulty_window.close()
	waypoint_map.close()
	forge.close()


# ------------------------------------------------------------------- passagens

## As passagens do lugar onde o heroi esta.
func _gates_here() -> Array:
	if region == "vila":
		return [{"kind": "leste", "at": Village.GATE}]
	return [] if dungeon == null else dungeon.gates


## Para onde uma passagem leva: [lugar, por onde se chega].
func _gate_target(gate: Dictionary) -> Array:
	var id := here()
	match gate.kind:
		"leste":
			return [Campaign.ORDER[0], "entrada"]
		"volta":
			var before: String = Campaign.previous_of(id)
			return [before, "portao" if before == "vila" else "fim"]
		"avanco":
			return [Campaign.next_of(id), "entrada"]
		"dg":
			return [Campaign.AREAS[id].dg, "entrada"]
	if Campaign.AREAS[id].get("world", false):
		return ["vila", "portal"]
	return [Campaign.AREAS[id].map, "dg"]


func _gate_name(gate: Dictionary) -> String:
	return Campaign.name_of(_gate_target(gate)[0])


func _gate_locked(gate: Dictionary) -> bool:
	return gate.kind == "avanco" and not journey.unlocked_after(here())


func _gate_at(screen: Vector2) -> Dictionary:
	for gate in _gates_here():
		var middle: Vector3 = gate.at + Vector3.UP * (1.2 if gate.kind == "saida" else 1.5)
		if _near_on_screen(middle, screen, 34 if gate.kind == "dg" else 28):
			return gate
	return {}


## Anda ate a passagem e atravessa. `fresh` (Ctrl + clique direito) sorteia o destino de novo.
func go_gate(gate: Dictionary, fresh := false) -> void:
	if player.state == Player.State.DEAD:
		return
	var through := func():
		if _gate_locked(gate):
			var dg: Dictionary = Campaign.AREAS[Campaign.AREAS[here()].dg]
			hotbar.notify("Selado: derrote %s na %s" % [dg.boss[1], dg.name])
			return
		var target := _gate_target(gate)
		travel(target[0], target[1], fresh and target[0] != "vila")
	var side := Vector3(0, 0, 1.0)
	match gate.kind:
		"leste", "avanco":
			side = Vector3(-1.3, 0, 0.4)
		"volta":
			side = Vector3(1.3, 0, 0.4)
	if Iso.flat(player.pos, gate.at) < 2.2:
		player.stop()
		through.call()
	else:
		_walk_to(gate.at + side, through)


## Anda ate um ponto para fazer algo la.
func _walk_to(point: Vector3, then: Callable) -> void:
	player.cancel()
	bestiary.target = null
	_holding = false
	player.move_to(world.free_spot(point), then)


# -------------------------------------------------------------------- waypoints

## As pedras do lugar: {"at", "key" (como fica guardada na jornada), "sprite"}. Os mapas tem uma em cada ponta.
func _waypoints_here() -> Array:
	if region == "vila":
		return [{"at": Village.WAYPOINT, "key": "vila", "sprite": "vila"}]
	if dungeon == null or dungeon.waypoint == Vector3.INF:
		return []
	var stones: Array = [{"at": dungeon.waypoint, "key": journey.loaded, "sprite": "campo"}]
	if dungeon.waypoint_end != Vector3.INF:
		stones.append({"at": dungeon.waypoint_end, "key": journey.loaded + ":fim", "sprite": "campo_fim"})
	return stones


## Passar perto ja desperta a pedra.
func _wake_waypoint() -> void:
	if region != "campo" or loading.busy():
		return
	for stone in _waypoints_here():
		if not journey.waypoints.has(stone.key) and Iso.flat(player.pos, stone.at) < 2.4:
			journey.waypoints[stone.key] = true
			world.set_waypoint(stone.sprite, stone.at, true)
			fx.shield_burst()
			hotbar.notify("Waypoint despertado: %s" % Campaign.name_of(journey.loaded))


## Espaco: um dash curto na direcao do mouse, com recarga. Nao fere ninguem.
func _dodge() -> void:
	if player.state == Player.State.DEAD or _dodge_wait > BUFFER:
		return
	# Cedo demais (recarregando, no meio de outro avanco ou de uma habilidade): sai assim que der.
	if _dodge_wait > 0.0 or not (player.state == Player.State.FREE or player.interruptible() or player.state == Player.State.SPIN):
		_remember("esquiva", KEY_SPACE)
		return
	player.stop_spin()
	player.cancel()
	_run_over.clear()
	_dash_id = "esquiva"
	if player.dash(_aim_at(get_viewport().get_mouse_position()), DODGE_RANGE):
		_dodge_wait = DODGE_COOLDOWN
		fx.dash_started()


## "?" (missao cumprida) ou "!" (missao nova) grande, pulando em cima da cabeca da sacerdotisa.
func _show_quest_mark(mark: String) -> void:
	if _quest_mark == null:
		_quest_mark = TextureRect.new()
		_quest_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_quest_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_text_layer.add_child(_quest_mark)
	_quest_mark.visible = mark != "" and region == "vila" and not automap.visible
	if not _quest_mark.visible:
		return
	_quest_mark.texture = QuestArt.tex("pergunta" if mark == "?" else "exclama")
	var t := Time.get_ticks_msec() / 1000.0
	var bounce := absf(sin(t * 3.5)) * 14.0
	var tag := bestiary.on_screen(Village.PRIESTESS + Vector3.UP * 3.6)
	_quest_mark.size = _quest_mark.texture.get_size() * 2.0
	_quest_mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_quest_mark.pivot_offset = _quest_mark.size * 0.5
	_quest_mark.scale = Vector2.ONE * (1.0 + 0.08 * sin(t * 7.0))
	_quest_mark.position = tag - Vector2(_quest_mark.size.x * 0.5, _quest_mark.size.y * 0.5 + bounce)


## "Ver no mapa" da missao: o mapa com o destino marcado.
func _show_quest_target() -> void:
	if waypoint_map.visible and waypoint_map.guide:
		waypoint_map.close()
		return
	waypoint_map.journey = journey
	waypoint_map.open_guide(here(), quest_log.target())


func go_waypoint(stone: Dictionary) -> void:
	if player.state == Player.State.DEAD:
		return
	var at: Vector3 = stone.at
	var use := func():
		dialog.close()
		waypoint_map.journey = journey
		waypoint_map.target = quest_log.target()
		waypoint_map.open(here(), at, func(key: String):
			travel(key.get_slice(":", 0), "waypoint_fim" if key.ends_with(":fim") else "waypoint"), stone.key)
	if Iso.flat(player.pos, at) < 1.4:
		player.stop()
		use.call()
	else:
		_walk_to(at + Vector3(0, 0, 0.5), use)


# ------------------------------------------------------------------ vila e portal

func _make_portal(at: Vector3) -> TownPortal:
	var node := TownPortal.new()
	node.position = Iso.to_screen(at).round()
	world.stage.add_child(node)
	world.add_light(Vector3.ZERO, Color(0.35, 0.6, 1.0), 3.5, 0.9, node)
	return node


## Redesenha os portais daqui: o meu, conforme o diario da jornada, e os dos companheiros de grupo.
func _place_portal() -> void:
	for node in _portal_nodes:
		node.queue_free()
	_portal_nodes.clear()
	for portal in _portals_here():
		_portal_nodes.append(_make_portal(portal.at))
	if online != null:
		online.share_portal(journey.portal)
	_mark_map()


## Onde ficam, na vila, as pontas dos portais dos companheiros (a minha e a do meio).
const PARTY_PORTALS := [Vector3(0, 0, -2.4), Vector3(0, 0, 2.4), Vector3(-2.2, 0, 0)]


## Os portais do lugar onde o heroi esta: {"owner" (0 = eu), "name", "area" (o mapa dele), "at", "to", "seed"}.
func _portals_here() -> Array:
	var all: Array = []
	if not journey.portal.is_empty():
		var mine: String = Net.roster.get(Net.my_id(), {}).get("name", Net.my_name) if online != null else "Você"
		all.append({"owner": 0, "name": mine, "data": journey.portal})
	if online != null:
		var others: Array = Net.portals.keys()
		others.sort()
		for id: int in others:
			all.append({"owner": id, "name": Net.roster.get(id, {}).get("name", "Companheiro"), "data": Net.portals[id]})
	var list: Array = []
	var slot := 0
	for entry in all:
		var data: Dictionary = entry.data
		var at: Vector3 = data.at
		if region == "vila":
			at = Village.PORTAL
			if entry.owner != 0:
				at += PARTY_PORTALS[slot % PARTY_PORTALS.size()]
				slot += 1
		elif data.area != journey.loaded:
			continue
		list.append({"owner": entry.owner, "name": entry.name, "area": data.area, "at": at, "to": data.at, "seed": data.get("seed", 0)})
	return list


## Tecla B: gasta um pergaminho e abre o portal para a vila um passo a frente.
func open_portal() -> void:
	if player.state == Player.State.DEAD or loading.busy():
		return
	if region == "vila":
		hotbar.notify("Você já está na vila")
		return
	if inventory.scrolls <= 0:
		hotbar.notify("Sem pergaminhos de portal: o mercador vende na vila")
		return
	if player.fence != Vector3.INF:
		hotbar.notify("A barreira não deixa abrir portal")
		return
	if player.state != Player.State.FREE and not player.interruptible():
		return
	player.cancel()
	player.stop()
	_holding = false
	var at := world.free_spot(player.pos + player.forward() * 1.6)
	if not world.sight(player.pos, at):
		at = player.pos
	inventory.scrolls -= 1
	journey.portal = {"area": journey.loaded, "at": at, "seed": dungeon.seed_value}
	_place_portal()
	fx.shield_burst()
	hotbar.notify("Portal para a vila aberto (restam %d pergaminhos)" % inventory.scrolls)


func _portal_at(screen: Vector2) -> Dictionary:
	for portal in _portals_here():
		if _near_on_screen(portal.at + Vector3.UP * 0.8, screen, 15):
			return portal
	return {}


## Anda ate o portal e atravessa. Sem dizer qual: o primeiro daqui (o meu, se houver).
func go_portal(portal := {}) -> void:
	if portal.is_empty():
		var here_now := _portals_here()
		if here_now.is_empty():
			return
		portal = here_now[0]
	if player.state == Player.State.DEAD:
		return
	if Iso.flat(player.pos, portal.at) < 1.6:
		player.stop()
		cross_portal(portal)
	else:
		_walk_to(portal.at + Vector3(0, 0, 0.9), cross_portal.bind(portal))


func cross_portal(portal: Dictionary) -> void:
	if player.fence != Vector3.INF:
		hotbar.notify("A barreira não deixa atravessar o portal")
		return
	if region == "campo":
		_portal_goal = Vector3.INF
		travel("vila", "portal")
		return
	_portal_goal = portal.to
	# Portal de companheiro: entra no mesmo sorteio de quem abriu.
	if portal.owner != 0 and portal.seed != 0 and journey.loaded != portal.area:
		var place := journey.place(portal.area)
		if place.seed != portal.seed:
			place.merge({"seed": portal.seed, "dead": [], "seen": PackedByteArray(), "drops": []}, true)
	travel(portal.area, "portal")


func _merchant_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.MERCHANT + Vector3.UP * 0.8, screen, 18)
			or _near_on_screen(Village.MERCHANT + Vector3.UP * 1.5, screen, 12))


func _well_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.WELL + Vector3.UP * 0.7, screen, 26)
			or _near_on_screen(Village.WELL + Vector3.UP * 1.4, screen, 16))


## Poco da vila: encher os frascos de novo.
func go_well() -> void:
	if player.state == Player.State.DEAD:
		return
	var drink := func():
		player.face(Village.WELL)
		if hero.flasks.vida >= Hero.FLASK_MAX and hero.flasks.mana >= Hero.FLASK_MAX:
			hotbar.notify("Seus frascos já estão cheios")
			return
		hero.refill_flasks()
		fx.well_splash(Village.WELL)
		_damage_text("Frascos cheios!", player.pos + Vector3.UP * 2.2, Color(0.55, 0.85, 1.0))
		hotbar.notify("Frascos reabastecidos no poço")
	if Iso.flat(player.pos, Village.WELL) < 1.9:
		player.stop()
		drink.call()
	else:
		_walk_to(Village.WELL + Vector3(0, 0, 1.4), drink)


func go_merchant() -> void:
	if player.state == Player.State.DEAD:
		return
	var open := func():
		player.face(Village.MERCHANT)
		sheet.visible = false
		skill_menu.visible = false
		forge.close()
		dialog.close()
		inventory.wares = "sombria" if journey.bosses.has("forja") else ("dourada" if journey.bosses.has("toca") else ("ferro" if journey.bosses.has("cripta") else "pano"))
		inventory.open_shop()
	if Iso.flat(player.pos, Village.MERCHANT) < 2.0:
		player.stop()
		open.call()
	else:
		_walk_to(Village.MERCHANT + Vector3(-0.2, 0, 1.2), open)


# ------------------------------------------------------------------------- forja

func _forge_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.FORGE + Vector3.UP * 0.6, screen, 26)
			or _near_on_screen(Village.FORGE + Vector3.UP * 1.6, screen, 18))


func go_forge() -> void:
	if player.state == Player.State.DEAD:
		return
	var open := func():
		player.face(Village.FORGE)
		sheet.visible = false
		skill_menu.visible = false
		dialog.close()
		inventory.close_shop()
		inventory.close_stash()
		forge.open()
	if Iso.flat(player.pos, Village.FORGE) < 2.2:
		player.stop()
		open.call()
	else:
		_walk_to(Village.FORGE + Vector3(-0.4, 0, 1.3), open)


## A forja mexeu numa peca ou nos materiais: a partida e gravada.
func _on_forged() -> void:
	_save_game(false, true)


# --------------------------------------------------------------- monumento (dificuldade)

func _monument_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.MONUMENT + Vector3.UP * 1.0, screen, 40)
			or _near_on_screen(Village.MONUMENT + Vector3.UP * 3.0, screen, 24)
			or _near_on_screen(Village.MONUMENT + Vector3.UP * 5.0, screen, 16))


func go_monument() -> void:
	if player.state == Player.State.DEAD:
		return
	var use := func():
		player.face(Village.MONUMENT)
		inventory.close_shop()
		inventory.close_stash()
		forge.close()
		waypoint_map.close()
		dialog.close()
		difficulty_window.open(journey, Village.MONUMENT, set_difficulty)
	if Iso.flat(player.pos, Village.MONUMENT) < 3.0:
		player.stop()
		use.call()
	else:
		_walk_to(Village.MONUMENT + Vector3(0.4, 0, 1.8), use)


# ----------------------------------------------------------------------- missoes

func _priestess_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.PRIESTESS + Vector3.UP * 0.8, screen, 18)
			or _near_on_screen(Village.PRIESTESS + Vector3.UP * 1.6, screen, 12))


func go_priestess() -> void:
	if player.state == Player.State.DEAD:
		return
	var talk := func():
		player.face(Village.PRIESTESS)
		inventory.close_shop()
		forge.close()
		_talk()
	if Iso.flat(player.pos, Village.PRIESTESS) < 2.0:
		player.stop()
		talk.call()
	else:
		_walk_to(Village.PRIESTESS + Vector3(0.4, 0, 1.1), talk)


# --------------------------------------------------------------- mestre (desfazer habilidades)

const RESET_PRICE := 300          # ouro por ponto distribuido


func _master_at(screen: Vector2) -> bool:
	return region == "vila" and (_near_on_screen(Village.MASTER + Vector3.UP * 0.8, screen, 18)
			or _near_on_screen(Village.MASTER + Vector3.UP * 1.6, screen, 12))


func go_master() -> void:
	if player.state == Player.State.DEAD:
		return
	var talk := func():
		player.face(Village.MASTER)
		inventory.close_shop()
		forge.close()
		_master_talk()
	if Iso.flat(player.pos, Village.MASTER) < 2.0:
		player.stop()
		talk.call()
	else:
		_walk_to(Village.MASTER + Vector3(0.4, 0, 1.1), talk)


## Conversa do Mestre Aldo: esquecer habilidades e, do nivel 30 em diante, a Ascensao.
func _master_talk(said := "") -> void:
	var text: Array = [said] if said != "" else ["Toda técnica tem um limite. Algumas, poucas, podem ser levadas além dele."]
	var choices: Array = []
	if hero.level >= Ascension.QUEST_LEVEL:
		var done := hero.ascended.keys().map(func(id): return Skills.INFO[id].name)
		if not done.is_empty():
			text.append("Ascendidas: %s
Pontos de ascensão livres: %d (aperte T e depois ASCENSÃO)" % [", ".join(done), hero.asc_points()])
		choices.append(["Ascensão de habilidade", func(): _ascension_talk()])
	else:
		text.append("Volte quando chegar ao nível %d: aí posso ensinar a Ascensão de uma habilidade." % Ascension.QUEST_LEVEL)
	choices.append(["Esquecer habilidades", func(): _offer_reset()])
	dialog.open("Mestre Aldo", text, choices, Village.MASTER, {"portrait": "mestre"})


## O que a ascensao pede agora (essencias, ou fragmentos enquanto a essencia nao tem desenho) e o ouro.
func _ascension_price() -> Dictionary:
	var done := hero.ascended.size()
	var ready := Items.essence_ready()
	return {"count": Ascension.essence_cost(done) * (1 if ready else 3), "gold": Ascension.gold_cost(done),
			"name": "Essências de Ascensão" if ready else "Fragmentos de Engaste",
			"have": inventory.count_essences() if ready else inventory.count_shards()}


func _ascension_talk(page := 0) -> void:
	var title := "Mestre Aldo · Ascensão"
	var extra := {"portrait": "mestre"}
	if hero.asc_quest != "":
		var id := hero.asc_quest
		var price := _ascension_price()
		var text: Array = ["Para ascender %s, traga-me o que a técnica consome." % Skills.INFO[id].name,
				"%s: %d / %d
Ouro: %d / %d" % [price.name, mini(price.have, price.count), price.count, mini(inventory.gold, price.gold), price.gold],
				"Ao ascender: %s." % Ascension.base_of(id)[0]]
		var choices: Array = []
		if price.have >= price.count and inventory.gold >= price.gold:
			choices.append(["Entregar e ascender", func(): _complete_ascension()])
		else:
			text.append("As essências caem de monstros quando você já passou do nível %d: muitas mais dos campeões e dos chefes." % (Ascension.QUEST_LEVEL - 1))
		choices.append(["Escolher outra habilidade", func():
			hero.asc_quest = ""
			_ascension_talk()])
		dialog.open(title, text, choices, Village.MASTER, extra)
		return
	var options: Array = []
	for tree in Skills.CLASSES[hero.class_id]:
		for id: String in tree.skills:
			if Ascension.can_ascend(id) and hero.level_of(id) > 0 and not hero.ascended.has(id):
				options.append(id)
	if options.is_empty():
		dialog.open(title, ["Aprenda uma habilidade ativa primeiro. Só se leva além aquilo que já se domina."], [], Village.MASTER, extra)
		return
	var per_page := 5
	var pages := ceili(options.size() / float(per_page))
	page = page % pages
	var choices: Array = []
	for id: String in options.slice(page * per_page, page * per_page + per_page):
		var skill := id
		choices.append([Skills.INFO[id].name, func():
			hero.asc_quest = skill
			_save_game()
			_ascension_talk()])
	if pages > 1:
		choices.append(["Mais habilidades (%d/%d)" % [page + 1, pages], func(): _ascension_talk(page + 1)])
	dialog.open(title, ["Qual técnica você quer levar além? Escolha com calma: depois cada ascensão custa mais.",
			"A ascensão muda o jeito da habilidade e abre seis degraus, um a cada 5 níveis (35 a 60)."], choices, Village.MASTER, extra)


func _complete_ascension() -> void:
	var id := hero.asc_quest
	var price := _ascension_price()
	if id == "" or price.have < price.count or inventory.gold < price.gold:
		return
	if Items.essence_ready():
		inventory.spend_essences(price.count)
	else:
		inventory.spend_shards(price.count)
	inventory.gold -= price.gold
	hero.ascend(id)
	hero.asc_quest = ""
	fx.level_up_burst()
	_save_game()
	_master_talk("%s ascendeu! %s. Gaste os pontos de ascensão na árvore (T, botão ASCENSÃO)." % [Skills.INFO[id].name, Ascension.base_of(id)[0]])


func _offer_reset(said := "") -> void:
	var spent := hero.spent_points()
	var cost := spent * RESET_PRICE
	var text: Array = [said] if said != "" else ["Escolheu um caminho e se arrependeu? Posso fazer sua mente esquecer, por um preço."]
	var choices: Array = []
	if spent == 0:
		text.append("Você ainda não distribuiu nenhum ponto.")
	else:
		text.append("Pontos distribuídos: %d  ·  Preço: %d de ouro (%d por ponto)\nVocê tem %d de ouro." % [spent, cost, RESET_PRICE, inventory.gold])
		if inventory.gold >= cost:
			choices.append(["Esquecer tudo por %d de ouro" % cost, _reset_skills])
		else:
			text.append("Faltam %d de ouro." % (cost - inventory.gold))
	dialog.open("Mestre Aldo", text, choices, Village.MASTER, {"portrait": "mestre"})


func _reset_skills() -> void:
	var cost := hero.spent_points() * RESET_PRICE
	if cost == 0 or inventory.gold < cost:
		return
	inventory.gold -= cost
	player.stop_spin()
	class_skills.clear()
	hero.reset_skills()
	hero.asc_reset()
	_save_game()
	_offer_reset("Pronto. Seus %d pontos estão livres: aperte T para distribuir de novo." % hero.points)


## Abre a conversa certa para o momento da jornada.
func _talk(before: Array = []) -> void:
	var title := "Sacerdotisa Ilda"
	if journey.finished():
		dialog.open(title, before + ["Os mortos descansam. Se quiser, os caminhos continuam abertos."], [], Village.PRIESTESS)
		return
	var quest := journey.current()
	if journey.complete() and not journey.talking():
		dialog.open(quest.name, before + ["Está feito. A vila agradece, %s." % Skills.CLASS_NAMES[hero.class_id].to_lower()],
				[["Receber recompensa", func(): _talk(["Recebido: " + _claim()])]], Village.PRIESTESS,
				{"rewards": QuestArt.rewards(quest.reward, hero.class_id), "rewards_title": "Você vai receber"})
	elif not journey.accepted:
		var accept := func():
			journey.accept()
			if journey.talking():
				_talk(["Recebido: " + _claim()])
			else:
				hotbar.notify("Nova missão: " + journey.current().name)
				quest_events.refresh()
		var extra := {"rewards": QuestArt.rewards(quest.reward, hero.class_id),
				"rewards_title": "Ao aceitar você recebe" if journey.talking() else "Recompensa ao concluir"}
		if not journey.talking():
			extra.goal = QuestArt.goal(journey.stage())
		var choices: Array = [["Aceitar", accept]]
		if not journey.paused:
			choices.append(["Deixar para depois", pause_quest])
		dialog.open(quest.name, before + quest.intro, choices, Village.PRIESTESS, extra)
	else:
		var done := "Etapa %d de %d" % [journey.step + 1, quest.steps.size()]
		dialog.open(quest.name, before + ["Ainda não terminou."], [["Deixar para depois", pause_quest]], Village.PRIESTESS,
				{"goal": QuestArt.goal(journey.stage()), "progress": done, "plain": true})


## Pelo diario ou pela Ilda: a missao some da tela ate o jogador pegar de novo.
func pause_quest() -> void:
	if journey.finished() or journey.complete():
		return
	journey.pause()
	quest_log.collapsed = true
	quest_events.refresh()
	hotbar.notify("Missão guardada: pegue de novo com a Sacerdotisa Ilda quando quiser")
	_save_game()


func _reward_text(reward: Dictionary) -> String:
	var parts: Array = []
	if reward.has("gold"):
		parts.append("%d de ouro" % reward.gold)
	if reward.has("scrolls"):
		parts.append("%d pergaminhos de portal" % reward.scrolls)
	if reward.has("item"):
		parts.append({"magico": "um item mágico", "raro": "um item raro", "conjunto": "uma peça de conjunto", "unico": "um item único"}[reward.item])
	var gear: Array = Campaign.gear_kinds(reward, hero.class_id)
	if not gear.is_empty():
		parts.append(", ".join(gear.map(func(kind): return Items.KINDS[kind][4][0])))
	return ", ".join(parts)


## Fecha a missao atual, entrega o premio e diz o que foi.
func _claim() -> String:
	var where: String = journey.current().where
	var reward: Dictionary = journey.claim()
	inventory.gold += reward.get("gold", 0)
	inventory.scrolls += reward.get("scrolls", 0)
	_give_gear(Campaign.gear_kinds(reward, hero.class_id))
	if reward.has("item"):
		# O nivel do premio nao passa do que o lugar da missao daria (tiers e numero de afixos).
		var level := mini(hero.level + 2, Campaign.AREAS.get(where, {}).get("level", 1) + Progress.CHEST_BONUS)
		var item := _prize(reward.item, level, reward.get("dg", "salao"), Campaign.act_of(where))
		keep_item(item)
	_quest_ready = false
	_save_game()
	return _reward_text(reward)


## Pecas de pano de missao: vao para a mochila (quem equipa e o jogador); sem espaco, para o bau.
func _give_gear(kinds: Array) -> void:
	for kind in kinds:
		var item := Items.make(kind, "pano", "comum", 1, 1, "es" if hero.class_id == "mago" else "armadura")
		keep_item(item)


## `dg` = de qual chefe sai o unico (o premio da ultima missao e do Rei).
func _prize(quality: String, level: int, dg := "salao", act := 0) -> Dictionary:
	if quality == "unico":
		return Items.make_unique(Items.uniques_of(dg).pick_random(), Campaign.act_of(dg) == 2)
	if quality == "conjunto":
		var set_id: String = Items.SETS.keys().pick_random()
		return Items.make_set(set_id, Items.SETS[set_id].pieces.keys().pick_random(), level)
	return Items.make(Items.KINDS.keys().pick_random(), Progress.roll_material(level, quality), quality, level, act if act > 0 else _loot_act())


## Achado de itens: o do heroi mais o da dificuldade.
func _find() -> int:
	return hero.find_bonus() + int(Progress.mode().find)


## Troca a dificuldade (so na vila). Os mapas sao sorteados de novo; waypoints, chefes e missoes ficam.
func set_difficulty(which: int) -> void:
	if region != "vila" or which == journey.difficulty or which > journey.unlocked:
		return
	_unload_area()
	journey.places = {}
	journey.portal = {}
	journey.difficulty = which
	Progress.difficulty = which
	_place_portal()
	_mark_map()
	hotbar.notify("Dificuldade: %s" % Progress.mode().name)
	_save_game()


## O ato de onde os itens caem agora: decide quantos afixos um raro pode ter.
func _loot_act() -> int:
	return Campaign.act_of(journey.loaded) if region == "campo" else 1


## Avisa na hora em que a meta e cumprida.
func _watch_quest() -> void:
	var ready: bool = journey.complete() and not journey.talking()
	if ready and not _quest_ready:
		hotbar.notify("Missão cumprida: %s. Volte à vila." % journey.current().name)
	_quest_ready = ready


# --------------------------------------------------------------- chefe e bau da DG

func _on_boss_died(monster: Monster) -> void:
	if dungeon != null and dungeon.world_boss:
		world_boss.on_died(monster)
		return
	journey.bosses[journey.loaded] = true
	inventory.restock()           # chefe derrotado = mapa concluido: o mercador renova a vitrine
	var map: String = Campaign.AREAS[journey.loaded].map
	var after: String = Campaign.next_of(map)
	var opened := " O caminho para %s se abriu." % Campaign.name_of(after) if after != "" else ""
	if after != "" and Campaign.act_of(after) > Campaign.act_of(map):
		opened = " O Ato %d começou: o portão no fim de %s se abriu." % [Campaign.act_of(after), Campaign.name_of(map)]
	# So libera a seguinte quem ja tinha a dificuldade em que o chefe caiu.
	if journey.loaded == Progress.LAST_BOSS and Progress.difficulty == journey.unlocked and journey.unlocked + 1 < Progress.DIFFICULTIES.size():
		journey.unlocked += 1
		opened = " Dificuldade %s liberada: escolha no Monumento da vila." % Progress.DIFFICULTIES[journey.unlocked].name
	hotbar.notify("%s caiu!%s" % [monster.info.name, opened])
	_mark_map()


## O bau surge quando o chefe cai (ou ao voltar a uma DG vencida sem te-lo aberto).
func _update_boss_chest() -> void:
	if _boss_chest != null or dungeon == null or dungeon.chest == Vector3.INF or loading.busy():
		return
	if not dungeon.dead.has(dungeon.boss_slot) or journey.place(journey.loaded).chest:
		return
	if dungeon.world_boss and not world_boss.earned():
		return              # o bau do Chefe Mundial e de quem bateu nele
	_boss_chest = world.sprite("vila/bau_chefe")
	var ground := Iso.to_screen(dungeon.chest).round()
	_boss_chest.position = ground + Vector2(0, -70)
	_boss_chest.modulate.a = 0.0
	_chest_opening = true
	world.stage.add_child(_boss_chest)
	world.add_light(Vector3.ZERO, Color(1.0, 0.82, 0.35), 3.5, 0.9, _boss_chest)
	_mark_map()
	# Espera o chefe tombar, cai do alto, quica e se acomoda.
	var drop := _boss_chest.create_tween()
	drop.tween_interval(1.1)
	drop.tween_property(_boss_chest, "modulate:a", 1.0, 0.15)
	drop.parallel().tween_property(_boss_chest, "position", ground, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	drop.tween_callback(func():
		_chest_opening = false
		_solid_chest(true)
		_chest_sparks(24, true))


func _remove_boss_chest() -> void:
	if _boss_chest != null:
		_boss_chest.queue_free()
		_boss_chest = null
	_chest_opening = false


func _solid_chest(on: bool) -> void:
	if not _chest_circle.is_empty():
		_chest_circle[0] = Vector2(dungeon.chest.x, dungeon.chest.z) if on else Vector2(-9999, -9999)


## Faiscas douradas em volta do bau: um estouro so, ou continuas.
func _chest_sparks(amount: int, once: bool) -> void:
	var sparks := SkillFx.embers()
	sparks.amount = amount
	sparks.lifetime = 0.9
	sparks.one_shot = once
	sparks.explosiveness = 0.8 if once else 0.0
	sparks.emission_rect_extents = Vector2(16, 8)
	sparks.initial_velocity_max = 48.0
	sparks.color_ramp = SkillFx._ramp(Color(1.0, 0.9, 0.45), Color(1.0, 0.55, 0.1, 0.0))
	sparks.position = Vector2(0, -16)
	_boss_chest.add_child(sparks)


func _boss_chest_at(screen: Vector2) -> bool:
	return region == "campo" and _boss_chest != null and not _chest_opening and _near_on_screen(dungeon.chest + Vector3.UP * 0.6, screen, 24)


func go_boss_chest() -> void:
	if player.state == Player.State.DEAD or _boss_chest == null or _chest_opening:
		return
	if Iso.flat(player.pos, dungeon.chest) < 2.2:
		player.stop()
		open_boss_chest()
	else:
		_walk_to(dungeon.chest + Vector3(-1.2, 0, 0.5), open_boss_chest)


## O premio da DG, uma vez so: a tampa abre, o premio salta e o bau some.
func open_boss_chest() -> void:
	if _boss_chest == null or _chest_opening:
		return
	_chest_opening = true
	var open := _boss_chest.create_tween()
	# Treme antes de a tampa ceder.
	var rest := _boss_chest.position
	for shake in [2, -2, 2, -1, 0]:
		open.tween_property(_boss_chest, "position", rest + Vector2(shake, 0), 0.05)
	for frame in range(1, 4):
		open.tween_property(_boss_chest, "frame", frame, 0.0)
		open.tween_interval(0.14)
	open.tween_callback(_empty_boss_chest)
	# Fica aberto um instante e se desfaz em luz.
	open.tween_interval(1.8)
	open.tween_callback(_chest_sparks.bind(40, false))
	open.tween_property(_boss_chest, "modulate:a", 0.0, 0.8)
	open.parallel().tween_property(_boss_chest, "position", rest + Vector2(0, -14), 0.8)
	open.tween_callback(func():
		_solid_chest(false)
		_remove_boss_chest()
		_mark_map())


func _empty_boss_chest() -> void:
	journey.place(journey.loaded).chest = true
	_chest_sparks(32, true)
	var step := Progress.loot_level(Progress.scaled_level(Campaign.level_of(journey.loaded)))
	var level: int = step + Progress.CHEST_BONUS
	var prizes: Array = [_prize("raro", level)]
	for i in Progress.CHEST_ITEMS:
		prizes.append(Items.random(level, _find(), "magico", journey.loaded, _loot_act()))
	# Chefe Mundial: os primeiros do placar levam mais; os unicos vem de qualquer chefe do Ato 2.
	var source: String = journey.loaded
	var unique_chance := Progress.CHEST_UNIQUE
	if dungeon.world_boss:
		source = Campaign.ASPECTS.keys().filter(func(id): return Campaign.act_of(id) == 2).pick_random()
		var extra: Array = world_boss.bonus()
		for i in extra[0]:
			prizes.append(_prize("raro", level + 1))
		if extra[1]:
			unique_chance = 1.0
		# O Coracao do Devorador: so dele, e raro.
		var heart: Array = Items.uniques_of(Net.BOSS_AREA)
		if not heart.is_empty() and randf() < Items.DEVOURER_CHANCE * (2.0 if world_boss.my_rank() == 1 else 1.0):
			prizes.append(Items.make_unique(heart[0]))
			hotbar.notify("O Coração do Devorador caiu para você!")
	if randf() < unique_chance:
		prizes.append(_prize("unico", level, source))
	if randf() < Progress.CHEST_SET:
		prizes.append(_prize("conjunto", level))
	if randf() < 0.35:
		prizes.append(Items.make_orb())
	for i in prizes.size():
		var offset := Vector3.LEFT.rotated(Vector3.UP, (i - prizes.size() * 0.5) * 0.55) * (1.6 + (i % 2) * 0.7)
		loot.spawn(prizes[i], world.free_spot(dungeon.chest + offset))
	var gold: int = 60 * step
	var scrolls := randi_range(1, 2)
	inventory.gold += gold
	inventory.scrolls += scrolls
	fx.shield_burst()
	hotbar.notify("Baú aberto: +%d de ouro, +%d pergaminho(s)" % [gold, scrolls])
	_give_core(dungeon.chest)


## Nucleo de chefe, o material raro da forja: so dos chefes (e baus) do Ato 2 em diante.
func _give_core(at: Vector3) -> void:
	if Campaign.act_of(journey.loaded) < Forge.CORE_ACT:
		return
	inventory.add_cores(1)
	_damage_text("+1 Núcleo de Chefe", at + Vector3.UP * 2.4, Color(1.0, 0.5, 0.25))


# --------------------------------------------------------------------- etiquetas

## Nomes que flutuam sobre passagens, pessoas e coisas.
func _update_labels() -> void:
	var mouse := get_viewport().get_mouse_position()
	var shown: Array = []      # [texto, ponto, cor]
	var pointed := _gate_at(mouse)
	for gate in _gates_here():
		var text := _gate_name(gate)
		if gate.kind == "saida":
			text = "Saída: " + text
		if _gate_locked(gate):
			text += "  (selado)"
		if not pointed.is_empty() and pointed.kind == gate.kind:
			text += "\nClique: atravessar"
			if _gate_target(gate)[0] != "vila":
				text += "\nCtrl + clique direito: sortear de novo"
		shown.append([text, gate.at + Vector3.UP * (2.9 if gate.kind == "saida" else 3.9), Color(0.65, 1.0, 0.75)])
	for stone in _waypoints_here():
		var lit: bool = region == "vila" or journey.waypoints.has(stone.key)
		shown.append(["Waypoint" if lit else "Waypoint adormecido", stone.at + Vector3.UP * 1.3, Color(0.6, 0.82, 1.0)])
	if region != "vila" and _quest_mark != null:
		_quest_mark.visible = false
	if region == "vila":
		shown.append(["Baú", Village.CHEST + Vector3.UP * 1.35, Color(0.95, 0.8, 0.45)])
		shown.append(["Forja" + ("\nClique: forjar armaduras e conjuntos" if _forge_at(mouse) else ""),
				Village.FORGE + Vector3.UP * 3.0, Color(1.0, 0.62, 0.25)])
		shown.append(["Monumento da Provação\n%s" % Progress.DIFFICULTIES[journey.difficulty].name
				+ ("\nClique: escolher a dificuldade" if _monument_at(mouse) else ""),
				Village.MONUMENT + Vector3.UP * 6.4, Color(1.0, 0.45, 0.35)])
		shown.append(["Poço" + ("
Clique: encher os frascos" if _well_at(mouse) else ""), Village.WELL + Vector3.UP * 2.0, Color(0.6, 0.85, 1.0)])
		shown.append(["Mercador" + ("\nClique: comprar e vender" if _merchant_at(mouse) else ""),
				Village.MERCHANT + Vector3.UP * 2.3, Color(0.95, 0.8, 0.45)])
		var mark := ""
		if not journey.finished() and not journey.paused and (journey.complete() or not journey.accepted):
			mark = "?" if journey.complete() else "!"
		shown.append(["Mestre Aldo" + ("\nClique: ascensão e resetar habilidades" if _master_at(mouse) else ""),
				Village.MASTER + Vector3.UP * 2.5, Color(0.65, 0.82, 1.0)])
		shown.append(["Sacerdotisa Ilda", Village.PRIESTESS + Vector3.UP * 2.5,
				Color(1.0, 0.9, 0.4) if mark != "" else Color(0.95, 0.9, 0.78)])
		_show_quest_mark(mark)
		var gate := world_boss.label(mouse)
		if not gate.is_empty():
			shown.append(gate)
	elif _boss_chest != null and not _chest_opening:
		shown.append(["Baú do chefe", dungeon.chest + Vector3.UP * 1.7, Color(1.0, 0.82, 0.35)])
	shown.append_array(quest_events.labels(mouse))
	for portal in _portals_here():
		var owner_text: String = "Seu portal" if online == null else "Portal de " + portal.name
		shown.append(["%s\n%s" % [owner_text, Campaign.name_of(portal.area)], portal.at + Vector3.UP * 2.9,
				Color(0.6, 0.82, 1.0) if portal.owner == 0 else Automap.FRIEND])
	while _tags.size() < shown.size():
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_text_layer.add_child(label)
		_tags.append(label)
	for i in _tags.size():
		var label: Label = _tags[i]
		if i >= shown.size():
			label.visible = false
			continue
		if label.text != shown[i][0]:
			label.text = shown[i][0]
			label.size = label.get_minimum_size()
		if label.get_meta("cor", Color.BLACK) != shown[i][2]:
			label.set_meta("cor", shown[i][2])
			label.add_theme_color_override("font_color", shown[i][2])
		var tag := bestiary.on_screen(shown[i][1])
		label.position = tag - Vector2(label.size.x * 0.5, label.size.y)
		label.visible = not inventory.covers(Rect2(label.position, label.size)) and not automap.visible \
				and not dialog.is_over(tag) and not difficulty_window.visible and not waypoint_map.is_over(tag) and not forge.is_over(tag)


## Uma vez so: apaga a pilha que a passagem para a campanha despejou no chao da vila.
## Partidas gravadas a partir de agora trazem "swept" e o que for largado la fica.
func _sweep_village() -> int:
	var count := 0
	for drop in loot.drops.duplicate():
		if Village.contains(drop.at):
			loot.remove(drop)
			count += 1
	return count


## F5: salva, importa arquivos novos e abre o jogo de novo com o codigo atualizado.
func _restart_game() -> void:
	if _restarting:
		return
	if online != null:
		online.hud.trade.cancel()
		online.hud.stall.detach()
	if not _save_game(true):
		hotbar.notify("Não consegui salvar; reinício cancelado")
		return
	_restarting = true
	hotbar.notify("Atualizando o jogo...")
	# Dois quadros para o aviso aparecer antes da pausa da importacao.
	await get_tree().process_frame
	await get_tree().process_frame
	var folder := ProjectSettings.globalize_path("res://")
	OS.execute(OS.get_executable_path(), ["--headless", "--path", folder, "--import"])
	OS.set_restart_on_exit(true, ["--path", folder, "res://scenes/main.tscn"])
	get_tree().quit()


## Saindo da partida o chao zera: o que ficou largado, em qualquer lugar, se perde.
func _leave_game() -> void:
	if online != null:
		online.hud.trade.cancel()
		online.hud.stall.detach()
	for drop in loot.drops.duplicate():
		loot.remove(drop)
	for place in journey.places.values():
		place.drops = []
	_save_game()
	Net.leave()


func _quit_game() -> void:
	_leave_game()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and inventory != null:
		_leave_game()


# ------------------------------------------------------------------- cenario

func _build_props() -> void:
	# Quem cria os dois e o World, junto do resto da vila.
	dummy = world.spot_node("@DUMMY")
	chest = world.spot_node("@CHEST")


func go_chest() -> void:
	if region != "vila" or player.state == Player.State.DEAD:
		return
	var open := func():
		player.face(CHEST_POS)
		sheet.visible = false
		forge.close()
		inventory.open_stash()
	if Iso.flat(player.pos, CHEST_POS) < 2.0:
		player.stop()
		open.call()
	else:
		player.move_to(world.free_spot(CHEST_POS + Vector3(0, 0, 1.2)), open)


func _on_stash_changed(is_open: bool) -> void:
	if is_open:
		sheet.visible = false
		skill_menu.visible = false
		forge.close()
	if _lid:
		_lid.kill()
	_lid = create_tween()
	_lid.tween_property(chest, "frame", 2 if is_open else 0, 0.22)


# ------------------------------------------------------------ itens e equipamento

func _build_inventory() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	# A ficha entra antes: o inventario fica por cima e recebe o mouse primeiro.
	hotbar = Hotbar.new()
	layer.add_child(hotbar)
	buff_bar = BuffBar.new()
	buff_bar.hero = hero
	buff_bar.orbit = orbit
	layer.add_child(buff_bar)
	mouse_binds = MouseBinds.new()
	layer.add_child(mouse_binds)
	hotbar.ignore_point = mouse_binds.is_over
	sheet = CharacterSheet.new()
	layer.add_child(sheet)
	skill_menu = SkillMenu.new()
	layer.add_child(skill_menu)
	inventory = Inventory.new()
	layer.add_child(inventory)
	inventory.others = [sheet, skill_menu, hotbar]
	hotbar.hero = hero
	inventory.hero = hero
	hotbar.inventory = inventory
	mouse_binds.hero = hero
	mouse_binds.hotbar = hotbar
	mouse_binds.inventory = inventory
	skill_menu.hero = hero
	skill_menu.hotbar = hotbar
	# O menu entra por ultimo: fica por cima e recebe o mouse primeiro.
	hud_menu = HudMenu.new()
	hud_menu.hotbar = hotbar
	hud_menu.inventory = inventory
	_build_actions()
	hud_menu.actions = actions
	hud_menu.on_points = func(): _toggle_window(skill_menu)
	layer.add_child(hud_menu)
	inventory.others.append(hud_menu)
	sheet.inventory = inventory
	sheet.hero = hero
	hero.inventory = inventory
	inventory.equipment_changed.connect(_on_equipment_changed)
	inventory.drop_requested.connect(drop_near_player)
	inventory.homeless.connect(keep_item)
	inventory.scroll_used.connect(open_portal)
	inventory.stash_changed.connect(_on_stash_changed)
	inventory.recycled.connect(_on_forged)
	forge = ForgeWindow.new()
	forge.inventory = inventory
	forge.hero = hero
	layer.add_child(forge)
	inventory.others.append(forge)
	forge.changed.connect(_on_forged)
	# A conversa entra depois de tudo: fica por cima e recebe o clique primeiro.
	dialog = Dialog.new()
	layer.add_child(dialog)
	inventory.others.append(dialog)
	var wiki_layer := CanvasLayer.new()
	wiki_layer.layer = 20
	add_child(wiki_layer)
	wiki = Wiki.new()
	wiki_layer.add_child(wiki)
	pause_menu = PauseMenu.new()
	pause_menu.on_options = _apply_options
	pause_menu.on_characters = func():
		TitleScreen.return_to = "online" if Net.online() else "sozinho"    # antes de sair, que desconecta
		_leave_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	pause_menu.on_title = func():
		_leave_game()
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	pause_menu.on_quit = _quit_game
	layer.add_child(pause_menu)
	waypoint_map = WaypointMap.new()
	layer.add_child(waypoint_map)
	inventory.others.append(waypoint_map)
	difficulty_window = DifficultyWindow.new()
	layer.add_child(difficulty_window)
	inventory.others.append(difficulty_window)
	debug_menu = DebugMenu.new()
	layer.add_child(debug_menu)
	inventory.others.append(debug_menu)
	debug_tools.setup(self, debug_menu)
	# Personagem novo comeca sem nada: o equipamento vem das missoes e dos drops.
	hero.life = hero.max_life()

	loot = Loot.new()
	loot.inventory = inventory
	loot.world = world
	add_child(loot)
	loot.clicked.connect(go_loot)
	# Logo acima do inventario: por cima da barra, mas por baixo dos menus.
	layer.add_child(loot.preview)
	layer.move_child(loot.preview, inventory.get_index() + 1)


func _build_bestiary() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	bestiary = Bestiary.new()
	bestiary.world = world
	bestiary.player = player
	bestiary.inventory = inventory
	bestiary.player_attacked.connect(_on_monster_attack)
	bestiary.monster_died.connect(_on_monster_died)
	bestiary.monster_died.connect(boss_mechanics.fallen)
	bestiary.boss_died.connect(_on_boss_died)
	bestiary.monster_scorched.connect(func(monster, amount):
		_damage_text(Inventory.short(amount), monster.pos + Vector3.UP * monster.info.height * 0.8, Color(1.0, 0.55, 0.15)))
	layer.add_child(bestiary)
	boss_mechanics.bestiary = bestiary


func _scatter_start_loot() -> void:
	loot.spawn(Items.make("anel", "pano"), Village.START + Vector3(-0.6, 0, 1.6))


## Guarda um item que o jogador ganhou: mochila; cheia, o bau. So cai no chao se nao couber em nenhum.
func keep_item(item: Dictionary) -> void:
	if inventory.add(item):
		return
	if inventory.take_back(item):
		hotbar.notify("Mochila cheia: %s foi para o baú" % item.name)
	else:
		drop_near_player(item)
		hotbar.notify("Mochila e baú cheios: %s foi para o chão" % item.name)


func drop_near_player(item: Dictionary) -> void:
	var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.8, 1.4)
	loot.spawn(item, world.free_spot(player.pos + offset))


func drop_random_loot(center: Vector3, count: int, level := -1, minimum := "comum", boss := "") -> void:
	if level < 0:
		level = Progress.loot_level(Progress.level_at(center))
	for i in count:
		var offset := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(0.8, 2.8)
		loot.spawn(Items.random(level, _find(), minimum, boss, _loot_act()), world.free_spot(center + offset))


## Tecla O (teste): solta um de cada raridade, uma espada com engastes e as pedras para completa-la.
func drop_showcase() -> void:
	var base := Items.make("arma", "ferro")
	base.sockets = 2
	base.fill.clear()
	var samples: Array = [
		Items.make("arma", "ferro", "magico", 5), Items.make("arma", "dourada", "raro", 5),
		Items.make_unique(range(Items.UNIQUES.size()).filter(Items.unique_ready).pick_random()),
		Items.make_set("cruzado", "arma"), Items.make_set("cruzado", "elmo"),
		base, Items.make_rune("Ka"), Items.make_rune("Vor"),
		Items.make_gem("rubi", 2), Items.make_gem("diamante", 0),
	]
	for i in samples.size():
		var offset := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / samples.size()) * 2.0
		loot.spawn(samples[i], world.free_spot(player.pos + offset))


## Tecla N (teste): solta os unicos que mudam habilidades e as armas novas.
func drop_uniques() -> void:
	var samples: Array = []
	# Os da classe atual, para nao cobrir o chao com os 43.
	for i in Items.UNIQUES.size():
		if not Items.unique_ready(i):
			continue
		var skill := Items.power_skill(Items.UNIQUES[i][5].keys()[0])
		if Skills.CLASSES[hero.class_id].any(func(tree): return skill in tree.skills):
			samples.append(Items.make_unique(i))
	for kind in ["machado", "martelo", "maca"]:
		samples.append(Items.make(kind, Items.MATERIAL_ORDER.pick_random()))
	for i in samples.size():
		var offset := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / samples.size()) * (2.0 + (i % 2) * 0.9)
		loot.spawn(samples[i], world.free_spot(player.pos + offset))
	hotbar.notify("Únicos no chão (teste)")


## Um clique no nome: o paladino chega perto e o item vai direto para o inventario.
func go_loot(drop: Dictionary) -> void:
	if player.state == Player.State.DEAD:
		return
	var from: Vector3 = player.pos - drop.at
	if from.length() < 1.8:
		_collect(drop)
	else:
		player.move_to(drop.at + from.normalized() * 0.7, func(): _collect(drop))


func _collect(drop: Dictionary) -> void:
	if not loot.drops.has(drop):
		return
	if drop.has("uid") and online != null:
		if inventory.has_room(drop.item):
			online.take(drop.uid)        # o servidor decide quem pegou primeiro
		else:
			inventory.notify("Inventário cheio")
			if not inventory.visible:
				inventory.toggle()
		return
	if inventory.add(drop.item):
		loot.remove(drop)
	else:
		inventory.notify("Inventário cheio")
		if not inventory.visible:
			inventory.toggle()


func _on_equipment_changed(slot: String) -> void:
	Monster.boss_bonus = inventory.totals().get("dano_chefe", 0) / 100.0
	player.body.set_class(hero.class_id)
	if online != null:
		online.send_look.call_deferred()
	var item: Dictionary = inventory.equipped.get(slot, {})
	hero.life = minf(hero.life, hero.max_life())
	# Aneis e amuleto nao aparecem no boneco.
	if not slot in WEAPON_SLOTS and not slot in Armor.PIECES:
		return
	var look := HeroSprite.look_of(item)
	player.set_piece(slot, look[0], look[1], look[2])


## Abre ou fecha uma das janelas da esquerda; so uma fica aberta por vez.
func _toggle_window(window: Control) -> void:
	var open := not window.visible
	# A arvore de habilidades e grande: fecha tambem o inventario.
	if open and window == skill_menu and inventory.visible:
		inventory.toggle()
	sheet.visible = false
	skill_menu.visible = false
	inventory.close_stash()
	inventory.close_shop()
	forge.close()
	window.visible = open


# ----------------------------------------------------------------- habilidades

func use_skill(id: String, key: int) -> void:
	if id == "" or player.state == Player.State.DEAD:
		return
	var level := hero.level_of(id)
	if Skills.INFO[id].kind != "ativa":
		hotbar.notify("Habilidade ainda em construção")
		return
	if level == 0:
		hotbar.notify("Habilidade não aprendida")
		return
	# A Nova Arcana so liga e desliga: nao tem animacao, recarga nem corta o que se esta fazendo.
	if id == "nova_a":
		class_skills.toggle_aura()
		return
	# Ciclone ascendido: liga e desliga, como a Nova Arcana.
	if id == "ciclone" and hero.power("ciclone_ativo") > 0.0:
		class_skills.toggle_cyclone()
		return
	var spinning := player.state == Player.State.SPIN
	if spinning and id == "giro":
		return
	# Ocupado ou quase recarregada: guarda o toque e usa no primeiro instante possivel.
	if player.resting(id) or (not spinning and not player.ready_for(id)) or (hero.cooldowns.has(id) and hero.cooldowns[id] <= BUFFER):
		_remember(id, key)
		return
	if hero.cooldowns.has(id):
		hotbar.notify("%s: recarregando" % Skills.INFO[id].name)
		return
	if hero.mana < hero.cost_to_start(id):
		hotbar.notify("Mana insuficiente")
		return
	if id in Skills.NEEDS_SWORD and not player.armed:
		hotbar.notify("Equipe uma arma")
		return
	if id in Skills.NEEDS_DAGGERS and not _only_daggers():
		hotbar.notify("%s: só com adagas equipadas" % Skills.INFO[id].name)
		return
	if id in Skills.NEEDS_BOW and _weapon_kind() != "arco":
		hotbar.notify("%s: só com arco equipado" % Skills.INFO[id].name)
		return
	if id in Skills.NEEDS_STAFF and _weapon_kind() != "cajado":
		hotbar.notify("%s: só com cajado equipado" % Skills.INFO[id].name)
		return
	var cost := hero.cost_to_start(id)
	var mouse := get_viewport().get_mouse_position()
	var aim := _aim_at(mouse)
	_next_id = ""
	player.stop_spin()         # outra habilidade encerra o giro e ja sai
	match id:
		"investida":
			player.cancel()
			_run_over.clear()
			_dash_id = id
			if player.dash(aim, Skills.dash_range(level) * hero.boost("investida_dist") * hero.boost("investida_alcance")):
				_spent(id, cost)
				fx.dash_started()
				fx.charge(player.facing)
		"salto":
			player.cancel()
			if player.leap(aim, LEAP_REACH * hero.boost("salto_alcance")):
				_spent(id, cost)
				fx.dust(player.pos, 18)
		"chamas":
			player.cancel()
			if player.flame(aim):
				_spent(id, cost)
		"escudo":
			player.cancel()
			if player.raise_shield():
				_spent(id, cost)
		"estocada":
			player.cancel()
			if player.act("attack", aim, _on_stab):
				_spent(id, cost)
		"tempestade":
			player.cancel()
			if player.act("raise", aim, _on_orbit):
				_spent(id, cost)
		"passo":
			player.cancel()
			_spent(id, cost)
			_vanish(aim, level)
		"veneno":
			player.cancel()
			if player.act("raise", aim, _on_venom):
				_spent(id, cost)
		"fumaca":
			player.cancel()
			var to := aim - player.pos
			to.y = 0.0
			var spot := player.pos + to.limit_length(7.0)
			if player.act("attack", aim, func(): _drop_smoke(spot)):
				_spent(id, cost)
		"giro":
			player.cancel()
			var weapon: Dictionary = inventory.equipped.get("arma", inventory.equipped.get("arma2", {}))
			spin_effect.color = Items.MATERIALS[weapon.set].trail
			spin_effect.reach = hero.spin_radius()
			if player.start_spin(Skills.spin_turns(level) * hero.attack_speed()):
				_holding = false
				_spin_key = key
		"raio":
			player.cancel()
			_cast_id = id
			hero.mana -= hero.cost_to_start("raio")
			player.cast(aim)
		"laminas":
			player.cancel()
			_cast_id = id
			hero.mana -= hero.cost_to_start("laminas")
			player.throw_knives(aim)
		_:
			if id in Skills.EXTRA_ACTIVES:
				class_skills.use(id, aim, cost)
	# Marca a acao como habilidade: nao se corta antes do efeito, que ja foi pago.
	if player.state == Player.State.ACTION and id != "giro":
		player.mark_skill(id)


func _remember(id: String, key: int) -> void:
	_next_id = id
	_next_key = key
	_next_left = BUFFER


## Solta o toque guardado assim que o heroi puder.
func _update_buffer(delta: float) -> void:
	if _next_id == "":
		return
	if not player.busy():
		_next_left -= delta
	var id := _next_id
	if _next_left < 0.0 or player.state == Player.State.DEAD:
		_next_id = ""
		return
	if id == "esquiva":
		if _dodge_wait <= 0.0 and (player.state == Player.State.FREE or player.interruptible()):
			_next_id = ""
			_dodge()
	elif player.ready_for(id) and not hero.cooldowns.has(id) and (id != "giro" or _key_down(_next_key)):
		_next_id = ""
		use_skill(id, _next_key)


const RANGED_REACH := 9.0                   # alcance do ataque comum com arco ou cajado
const MOUSE_KEY := 1000000                  # "tecla" = MOUSE_KEY + botao: habilidade ligada a um botao do mouse


## Para onde a habilidade vai: o bicho sob o mouse; senao o bicho mais perto do mouse (ate AIM_ASSIST m);
## senao o boneco de treino; so entao o chao. Assim segurar a tecla nao "vai reto" ignorando os alvos.
const AIM_ASSIST := 4.0


func _aim_at(mouse: Vector2) -> Vector3:
	var marked := bestiary.at_screen(mouse)
	if marked:
		return marked.pos
	var ground := _ground_point(mouse)
	var best: Monster = null
	var best_distance := AIM_ASSIST
	for monster in bestiary.monsters:
		if monster.dead or Iso.flat(monster.pos, player.pos) > 14.0:
			continue
		var distance := Iso.flat(monster.pos, ground)
		if distance < best_distance:
			best_distance = distance
			best = monster
	if best:
		return best.pos
	if region == "vila" and (Iso.flat(DUMMY_POS, ground) < AIM_ASSIST or _near_on_screen(DUMMY_POS + Vector3.UP * 1.1, mouse, 24)):
		return DUMMY_POS
	return ground


## Cobra a mana, comeca a recarga e solta o que o clique segurava.
func _spent(id: String, cost: float) -> void:
	hero.mana -= cost
	if hero.cooldown(id) > 0.0:
		hero.cooldowns[id] = hero.cooldown(id)
	bestiary.target = null


func _skill_damage(power: float, magic := false) -> int:
	var base := hero.damage(magic) * power
	return maxi(roundi(randf_range(base, base * 1.5)), 1)


## Investida: atropela quem estiver no caminho e joga para o lado.
func _on_dash_moved() -> void:
	if _dash_id == "esquiva":
		fx.dash_step()
		return
	var level := maxi(hero.level_of(_dash_id), 1)
	var power := Skills.dash_power(level) if _dash_id == "investida" else Skills.step_power(level)
	fx.dash_step()
	for monster in bestiary.within(player.pos + player.forward() * 0.5, 0.8):
		if monster in _run_over:
			continue
		_run_over.append(monster)
		var side := player.forward().cross(Vector3.UP)
		if side.dot(monster.pos - player.pos) < 0.0:
			side = -side
		if _dash_id == "investida":
			monster.stun(0.9)
		_hurt_monster(monster, _skill_damage(power))
		monster.knock(side + player.forward(), 6.0)
		fx.spark(monster.pos + Vector3.UP * 0.8)
	if not dummy in _run_over and Iso.flat(DUMMY_POS, player.pos) < 1.0:
		_run_over.append(dummy)
		_hurt_dummy(_skill_damage(power), 0.45, 0.0)


## Fere tudo num circulo (e o boneco de treino). Cada alvo sorteia o proprio dano.
func _hit_area(center: Vector3, radius: float, power: float, push := 0.0, stun := 0.0, magic := false) -> void:
	for monster in bestiary.within(center, radius):
		var away: Vector3 = monster.pos - center
		if stun > 0.0:
			monster.stun(stun)
		_hurt_monster(monster, _skill_damage(power, magic))
		if push != 0.0:
			monster.knock(away if away.length() > 0.05 else player.forward(), push)
	if Iso.flat(DUMMY_POS, center) <= radius + 0.3:
		_hurt_dummy(_skill_damage(power, magic), 0.45, 0.0)


## Elmo do Cometa: a investida termina estourando.
func _on_dash_ended() -> void:
	if _dash_id != "investida":
		return
	var radius := hero.power("investida_explode")
	if radius <= 0.0:
		return
	var level := maxi(hero.level_of("investida"), 1)
	fx.blast(player.pos, radius, COMET)
	_hit_area(player.pos, radius, Skills.dash_power(level) * hero.boost("investida_dano"), 6.0, 0.6)


func _on_leap_landed() -> void:
	var level := maxi(hero.level_of("salto"), 1)
	var radius := Skills.leap_radius(level) * hero.boost("salto_area")
	fx.slam(player.pos, radius)
	_hit_area(player.pos, radius, Skills.leap_power(level) * hero.boost("salto_dano"), 5.0, 1.2)
	var seconds := hero.power("salto_chamas")
	if seconds > 0.0:
		fx.burning_ground(player.pos, radius, seconds)
		_fires.append({"at": player.pos, "radius": radius, "left": seconds, "tick": 0.5})


func _on_flame() -> void:
	var level := maxi(hero.level_of("chamas"), 1)
	var reach := Skills.flame_reach(level) * hero.boost("chamas_alcance")
	var around := hero.power("chamas_circulo") > 0.0
	var forward := player.forward()
	for turn in ([0.0, TAU / 3.0, -TAU / 3.0] if around else [0.0]):
		fx.flame_arc(player.pos, player.facing + turn, reach)
	for monster in bestiary.within(player.pos, reach):
		if not around and forward.dot((monster.pos - player.pos).normalized()) < 0.3:
			continue
		monster.burn(roundi(hero.damage(true) * Skills.burn_power(level) * 0.5), 3.0 * hero.boost("chamas_queima"))
		_hurt_monster(monster, _skill_damage(Skills.flame_power(level) * hero.boost("chamas_dano"), true))
	var to := DUMMY_POS - player.pos
	if to.length() <= reach + 0.3 and (around or forward.dot(to.normalized()) >= 0.3):
		_hurt_dummy(_skill_damage(Skills.flame_power(level) * hero.boost("chamas_dano"), true), 0.45, 0.0)
		burn_dummy(roundi(hero.damage(true) * Skills.burn_power(level) * 0.5), 3.0 * hero.boost("chamas_queima"))


func _on_shield() -> void:
	hero.shield_left = Skills.shield_time(maxi(hero.level_of("escudo"), 1)) * hero.boost("escudo_tempo")
	hero.shield_power = Skills.shield_block(maxi(hero.level_of("escudo"), 1))
	hero.shield_id = "escudo"
	_aura = 0.0
	fx.shield_burst()


# ------------------------------------------------------------------- ladino

## Tipo da arma da mao principal ("" = nenhuma).
func _weapon_kind() -> String:
	return inventory.equipped.get("arma", {}).get("kind", "")


## So adagas nas maos (pelo menos uma, e nenhuma outra arma).
func _only_daggers() -> bool:
	var found := false
	for slot in WEAPON_SLOTS:
		var item: Dictionary = inventory.equipped.get(slot, {})
		if item.is_empty():
			continue
		if item.kind != "adaga":
			return false
		found = true
	return found


## Estocada Dupla: avanca e fura duas vezes, em linha reta.
func _on_stab() -> void:
	var level := maxi(hero.level_of("estocada"), 1)
	var start: Vector3 = player.pos
	player.pos = world.step(player.pos, player.forward() * Skills.stab_lunge(level) * hero.boost("estocada_alcance"), Player.RADIUS)
	var passed := Iso.flat(start, player.pos) + 0.3      # o trecho que o avanco cobriu tambem fura
	player.sync()
	fx.dash_step()
	fx.dust(player.pos, 6)
	_stab_hit(level, passed)
	get_tree().create_timer(0.14).timeout.connect(func():
		if is_instance_valid(player) and player.state != Player.State.DEAD:
			_stab_hit(level, passed))


func _stab_hit(level: int, behind: float) -> void:
	var forward := player.forward()
	var reach := Skills.stab_reach(level) * hero.boost("estocada_alcance")
	var stab := Skills.stab_power(level) * hero.boost("estocada_dano")
	fx.thrust(player.pos, player.facing, reach)
	for monster in bestiary.monsters.duplicate():
		if not is_instance_valid(monster) or monster.dead:
			continue
		var to: Vector3 = monster.pos - player.pos
		to.y = 0.0
		var ahead := to.dot(forward)
		if ahead > -behind and ahead < reach and (to - forward * ahead).length() < monster.info.radius + 0.6:
			_hurt_monster(monster, _skill_damage(stab))
			fx.spark(monster.pos + Vector3.UP * 0.8)
	var to := DUMMY_POS - player.pos
	var ahead := to.dot(forward)
	if ahead > -behind and ahead < reach + 0.3 and (to - forward * ahead).length() < 0.8:
		_hurt_dummy(_skill_damage(stab), 0.3, 0.0)


## Tempestade de Laminas: as adagas passam a voar sozinhas em volta do heroi.
func _on_orbit() -> void:
	var level := maxi(hero.level_of("tempestade"), 1)
	orbit.count = Skills.orbit_count(level, hero.level_of("furacao")) + int(hero.power("tempestade_extra"))
	orbit.left = Skills.orbit_time(level) * hero.boost("tempestade_tempo")
	_orbit_hits.clear()
	fx.blast(player.pos, 1.6, Color(0.8, 0.88, 1.0))


func _update_orbit(delta: float) -> void:
	for monster in _orbit_hits.keys():
		_orbit_hits[monster] -= delta
		if _orbit_hits[monster] <= 0.0 or (monster is Object and not is_instance_valid(monster)):
			_orbit_hits.erase(monster)
	if orbit.active() and (not _only_daggers() or player.state == Player.State.DEAD):
		orbit.left = 0.0
	orbit.tint = Color(0.55, 1.0, 0.4) if hero.venom_left > 0.0 else Color(0.86, 0.9, 0.96)
	if not orbit.active():
		return
	var level := maxi(hero.level_of("tempestade"), 1)
	var base := hero.damage() * Skills.orbit_power(level) * (1.0 + 0.08 * hero.level_of("furacao")) * hero.boost("tempestade_dano")
	for i in orbit.count:
		var at := player.pos + orbit.offset(i)
		for monster in bestiary.within(at, 0.8):
			if _orbit_hits.has(monster):
				continue
			_orbit_hits[monster] = 0.45
			_hurt_monster(monster, maxi(roundi(randf_range(base, base * 1.4)), 1))
			fx.spark(at + Vector3.UP * 1.0)
		if not _orbit_hits.has("boneco") and Iso.flat(DUMMY_POS, at) < 0.9:
			_orbit_hits["boneco"] = 0.45
			_hurt_dummy(maxi(roundi(randf_range(base, base * 1.4)), 1), 0.25, 0.0)


## Passo Sombrio: some, reaparece mais longe e corta em volta; fica intocavel por um instante.
func _vanish(aim: Vector3, level: int) -> void:
	var to := aim - player.pos
	to.y = 0.0
	var spot := world.free_spot(player.pos + to.limit_length(Skills.step_range(level) * hero.boost("passo_alcance")))
	fx.shadow_step(player.pos)
	player.face_toward(aim)
	player.blink(spot)
	fx.shadow_step(spot)
	fx.whirl(spot, 1.9)
	hero.vanish_left = 0.6
	var color: Color = player.body.modulate
	player.body.modulate = Color(color.r, color.g, color.b, 0.15)
	player.body.create_tween().tween_property(player.body, "modulate:a", 1.0, 0.6)
	_hit_area(spot, 1.9, Skills.step_power(level) * hero.boost("passo_dano"), 3.0, 0.5)


## Lamina Envenenada: por um tempo, todo golpe que acerta envenena.
func _on_venom() -> void:
	hero.venom_left = Skills.poison_time(maxi(hero.level_of("veneno"), 1)) * hero.boost("veneno_tempo")
	hero.venom_id = "veneno"
	fx.buff("veneno", 1.4)


## Bomba de Fumaca: a nuvem fica no chao, atordoa quem entra e protege o heroi dentro dela.
func _drop_smoke(spot: Vector3) -> void:
	var level := maxi(hero.level_of("fumaca"), 1)
	var radius := Skills.smoke_radius(level) * hero.boost("fumaca_area")
	var seconds := Skills.smoke_time(level) * hero.boost("fumaca_tempo")
	# A bomba voa em arco e a nuvem abre onde ela cai.
	var bomb := Orb.new()
	bomb.thrown = "bomba"
	bomb.from = player.pos + Vector3.UP * 1.4
	bomb.to = spot + Vector3.UP * 0.2
	bomb.duration = 0.4
	bomb.arrived.connect(func():
		_smokes.append({"at": spot, "radius": radius, "left": seconds, "tick": 0.0})
		fx.smoke_cloud(spot, radius, seconds))
	world.stage.add_child(bomb)


func _update_smokes(delta: float) -> void:
	hero.in_smoke = false
	for cloud in _smokes:
		cloud.left -= delta
		cloud.tick -= delta
		if Iso.flat(cloud.at, player.pos) < cloud.radius:
			hero.in_smoke = true
		if cloud.tick <= 0.0:
			cloud.tick = 0.4
			for monster in bestiary.within(cloud.at, cloud.radius):
				monster.stun(0.7)
	_smokes = _smokes.filter(func(cloud): return cloud.left > 0.0)


## Efeitos que duram: chao em chamas e o escudo que fere em volta.
func _update_powers(delta: float) -> void:
	for fire in _fires:
		fire.left -= delta
		fire.tick -= delta
		if fire.tick <= 0.0:
			fire.tick += 0.5
			_hit_area(fire.at, fire.radius, 0.22, 0.0, 0.0, true)
	_fires = _fires.filter(func(f): return f.left > 0.0)
	var reach := hero.power("escudo_queima")
	if reach <= 0.0 or hero.shield_left <= 0.0:
		return
	_aura -= delta
	if _aura <= 0.0:
		_aura = 0.8
		fx.blast(player.pos, reach, HOLY)
		_hit_area(player.pos, reach, 0.3, 2.0, 0.0, true)


## Tecla da habilidade segura: usa de novo assim que o heroi estiver livre (no ritmo da velocidade de ataque).
## Tecla do teclado ou botao do mouse (MOUSE_KEY + botao) ainda esta pressionado?
func _key_down(key: int) -> bool:
	if key >= MOUSE_KEY:
		return Input.is_mouse_button_pressed(key - MOUSE_KEY)
	return Input.is_physical_key_pressed(key)


func _update_repeat() -> void:
	if _repeat_id == "":
		return
	var id := _repeat_id
	var held := _key_down(_repeat_key)
	if not held or player.state == Player.State.DEAD or id == "giro" or id == "nova_a" or hero.level_of(id) == 0:
		_repeat_id = ""
		return
	# Segurando, repete no ritmo da propria animacao; so o tranco de apanhar nao atrasa.
	if not (player.state == Player.State.FREE or (player.interruptible() and player.skill == "" and player.flinching())) \
			or player.resting(id) or hero.cooldowns.has(id) or hero.mana < hero.cost_to_start(id):
		return
	if (id in Skills.NEEDS_SWORD and not player.armed) or (id in Skills.NEEDS_DAGGERS and not _only_daggers()) 			or (id in Skills.NEEDS_BOW and _weapon_kind() != "arco") or (id in Skills.NEEDS_STAFF and _weapon_kind() != "cajado"):
		_repeat_id = ""
		return
	use_skill(id, _repeat_key)


func _update_skills(delta: float) -> void:
	_update_buffer(delta)
	_update_repeat()
	if player.state == Player.State.SPIN:
		var level := hero.level_of("giro")
		hero.mana = maxf(hero.mana - hero.spin_mana() * delta, 0.0)
		player.spin_goal = _ground_point(get_viewport().get_mouse_position())
		if hero.mana <= 0.0 or level == 0 or not _key_down(_spin_key):
			player.stop_spin()
	elif player.state != Player.State.DEAD:
		hero.mana = minf(hero.mana + hero.mana_regen() * delta, hero.max_mana())
	hero.hostility = Campaign.resist_need(here())
	hero.tick(delta)
	_update_orbit(delta)
	_update_smokes(delta)
	class_skills.update(delta)
	_tint_venom()
	_update_powers(delta)
	if player.state == Player.State.DEAD:
		hero.shield_left = 0.0
		hero.cry_left = 0.0
	if player.state != Player.State.DEAD and hero.life_regen() > 0.0:
		hero.life = minf(hero.life + hero.life_regen() * delta, hero.max_life())
	hotbar.active = "giro" if player.state == Player.State.SPIN else ""
	hotbar.over_panels = inventory.visible or sheet.visible or forge.visible


## Enquanto envenenado, o corpo fica esverdeado (a transparencia do Passo Sombrio fica como esta).
func _tint_venom() -> void:
	var now: Color = player.body.modulate
	var green := Color(0.72, 1.0, 0.66) if hero.venom_left > 0.0 else Color.WHITE
	player.body.modulate = Color(green.r, green.g, green.b, now.a)


func _on_spin_hit() -> void:
	# Redemoinho: quem esta perto e arrastado para dentro do giro.
	if hero.power("giro_puxa") > 0.0:
		for monster in bestiary.within(player.pos, hero.spin_radius() * 2.0):
			var inward: Vector3 = player.pos - monster.pos
			if inward.length() > 1.2:
				monster.knock(inward, 7.0)
	# Luvas da Tormenta: raios saem em leque a cada volta.
	var bolts := int(hero.power("giro_raios"))
	if bolts > 0:
		_storm += 0.7
		for i in bolts:
			_spawn_bolt(player.pos + Vector3.UP * 1.2, Vector3.FORWARD.rotated(Vector3.UP, _storm + TAU * i / bolts), 0.6)
	for monster in bestiary.within(player.pos, hero.spin_radius()):
		var blow := hero.spin_damage()
		_hurt_monster(monster, roundi(randf_range(blow, blow * 1.6)))
	if Iso.flat(DUMMY_POS, player.pos) <= hero.spin_radius() + 0.3:
		var power := hero.spin_damage()
		_hurt_dummy(roundi(randf_range(power, power * 1.6)), 0.3, 0.0)


const DpsMeter := preload("res://scripts/dps_meter.gd")
var _meter := DpsMeter.new()
var _dps_label: Label
var _dummy_dots := {}                 # queimadura e veneno no boneco: {"dano", "falta", "tique"}


## Contador de DPS embaixo do boneco de treino da vila.
func _update_dps() -> void:
	if _dps_label == null:
		_dps_label = Label.new()
		_dps_label.add_theme_font_size_override("font_size", 18)
		_dps_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
		_dps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_dps_label.add_theme_constant_override("outline_size", 6)
		_dps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_text_layer.add_child(_dps_label)
	if region != "vila":
		_meter.reset()
		_dummy_dots.clear()
	var now := Time.get_ticks_msec() / 1000.0
	if not _meter.visible(now):
		_dps_label.visible = false
		return
	_dps_label.text = _meter.text(now)
	_dps_label.modulate.a = 0.65 if _meter.stopped(now) else 1.0
	_dps_label.visible = true
	_dps_label.reset_size()
	var at := get_viewport().get_canvas_transform() * Iso.to_screen(DUMMY_POS)
	_dps_label.position = (at + Vector2(-_dps_label.size.x * 0.5, 14)).round()


## Pega fogo igual a um monstro: perde `amount` a cada meio segundo.
func burn_dummy(amount: int, seconds: float) -> void:
	# Como nos monstros (monster.gd), renovar mantem o relogio do proximo dano.
	var tick: float = _dummy_dots.get("queima", {}).get("tique", 0.5)
	_dummy_dots["queima"] = {"dano": maxi(amount, 1), "falta": seconds, "tique": tick}


func _poison_dummy(amount: int, seconds: float) -> void:
	var dot: Dictionary = _dummy_dots.get("veneno", {"dano": 1, "falta": 0.0, "tique": 0.5})
	dot.dano = maxi(amount, dot.dano)
	dot.falta = maxf(dot.falta, seconds)
	_dummy_dots["veneno"] = dot


func _update_dummy_dots(delta: float) -> void:
	for id: String in _dummy_dots.keys():
		var dot: Dictionary = _dummy_dots[id]
		dot.falta -= delta
		dot.tique -= delta
		if dot.tique <= 0.0:
			dot.tique += 0.5
			_meter.add(Time.get_ticks_msec() / 1000.0, dot.dano, false, false)
			var color := Color(1.0, 0.55, 0.2) if id == "queima" else Color(0.6, 1.0, 0.35)
			_damage_text(Inventory.short(dot.dano), DUMMY_POS + Vector3(randf_range(-0.3, 0.3), 1.4, 0.0), color)
		if dot.falta <= 0.0:
			_dummy_dots.erase(id)


## O boneco de treino so mostra o dano: nao da experiencia nem derruba itens.
func _hurt_dummy(amount: int, force: float, _loot_chance: float) -> void:
	var critical := randf() < hero.crit_chance()
	if critical:
		amount = roundi(amount * hero.crit_multiplier())
	_meter.add(Time.get_ticks_msec() / 1000.0, amount, critical)
	if hero.venom_left > 0.0:
		_poison_dummy(_venom_tick(), 4.0)
	var side := 1.0 if DUMMY_POS.x >= player.pos.x else -1.0
	if _wobble:
		_wobble.kill()
	_wobble = create_tween()
	for angle in [force, -force * 0.6, force * 0.3, -force * 0.12, 0.0]:
		_wobble.tween_property(dummy, "rotation", angle * side, 0.08)
	_hit_text(amount, critical, DUMMY_POS + Vector3(randf_range(-0.3, 0.3), 1.8, randf_range(-0.3, 0.3)))


# --------------------------------------------------------------------- combate

func _hurt_monster(monster: Monster, amount: int) -> void:
	if monster.warded():
		_damage_text("Protegido", monster.pos + Vector3.UP * monster.info.height, Color(1.0, 0.45, 0.25))
		return
	if debug_tools.cheats.dano:
		amount *= 100
	amount = roundi(amount * monster.taken_factor())
	var critical := randf() < hero.crit_chance()
	if critical:
		amount = roundi(amount * hero.crit_multiplier())
	if monster.shielded() and not debug_tools.cheats.dano:
		amount = maxi(roundi(amount * Monster.SHIELD_TAKES), 1)
	_hit_text(amount, critical, monster.pos + Vector3(randf_range(-0.25, 0.25), monster.info.height, 0))
	if player.state != Player.State.DEAD:
		hero.life = minf(hero.life + minf(amount, monster.life) * hero.life_steal(), hero.max_life())
	if hero.venom_left > 0.0:
		monster.poison(_venom_tick(), 4.0)
	monster.hurt(amount, player.pos)


## Dano do veneno das laminas a cada meio segundo.
func _venom_tick() -> int:
	var venom := maxi(maxi(hero.level_of("veneno"), hero.level_of("envenenada")), 1)
	return maxi(roundi(hero.damage() * Skills.burn_power(venom) * (1.0 + 0.15 * hero.level_of("toxinas")) * hero.boost(hero.venom_id + "_dano")), 1 + venom)


func _on_monster_died(monster: Monster) -> void:
	if monster.info.has("burst"):
		_burst(monster)
	class_skills.on_death(monster)
	# Monstros as vezes deixam um frasco: o chefe sempre, o campeao quase sempre.
	var flask_chance := 1.0 if monster.info.get("boss", false) else (0.3 if monster.champion else 0.04)
	if randf() < flask_chance:
		var kind: String = "vida" if hero.flasks.vida <= hero.flasks.mana else "mana"
		if hero.flasks[kind] < Hero.FLASK_MAX:
			hero.flasks[kind] += 1
			hotbar.notify("Achou um frasco de %s" % kind)
	if bestiary.target == monster:
		bestiary.target = null
	# Safira na arma: cada abate devolve mana.
	var mana_back: int = inventory.totals().mana_abate
	if mana_back > 0:
		hero.mana = minf(hero.mana + mana_back, hero.max_mana())
	var xp: int = monster.info.xp
	if online != null:
		online.monster_died(monster)
		xp = online.share_xp(xp)
	# Matanca: abates emendados dao XP a mais e, de tempos em tempos, um premio no chao.
	var prize := streak.kill() if player.state != Player.State.DEAD else ""
	if prize != "":
		drop_random_loot(monster.pos, 1, Progress.loot_level(monster.level) + 2, prize)
		hotbar.notify("Matança x%d: caiu um prêmio!" % streak.count)
	if hero.gain_xp(roundi(xp * streak.xp_factor())):
		_celebrate_level()
	# No co-op o chao e de todos: so o dono dos monstros sorteia o que cai.
	var rolls := online == null or online.rolls_loot()
	# Os fortes largam mais itens, e melhores.
	var quality := Progress.loot_level(monster.level)
	var chance := Progress.drop_chance(quality)
	if monster.info.get("heavy", false):
		chance *= 2.0
		quality += 1
	if monster.champion:
		chance = 0.4
		quality += 2 + maxi(monster.powers.size() - 1, 0)
	# Nas DGs cai mais, e melhor.
	if dungeon != null and dungeon.interior:
		chance *= 1.25
		quality += 1
	if monster.info.get("boss", false):
		# O chefe sempre paga: dois itens, no minimo raros. O grupo nao muda isso.
		# O Chefe Mundial nao larga nada no chao: cada um tem o seu bau.
		if rolls and not monster.info.get("world", false):
			drop_random_loot(monster.pos, Progress.BOSS_ITEMS, quality + Progress.BOSS_BONUS, "raro", journey.loaded)
		hotbar.notify("%s derrotado!" % monster.info.name)
		_give_core(monster.pos)
	# Em grupo os outros bichos largam mais: o chao e de todos.
	elif rolls and randf() < chance * (1.0 + _find() / 100.0) * Progress.party_loot(bestiary.crowd):
		drop_random_loot(monster.pos, 1, quality, "magico" if monster.champion else "comum")
	_drop_essence(monster)


## Essencias de Ascensao: so para quem ja passou do nivel 28. Chefe e alvo de missao sempre dao varias.
func _drop_essence(monster: Monster) -> void:
	if hero.level < Ascension.QUEST_LEVEL - 1 or not Items.essence_ready() or region == "vila":
		return
	var count := 0
	if monster.info.get("boss", false):
		count = 4 + Progress.difficulty
	elif monster.nick != "":
		count = 2
	elif monster.champion:
		count = 1 + int(randf() < 0.3 * monster.powers.size())
	elif randf() < 0.03 + 0.01 * Progress.difficulty:
		count = 1
	if count > 0:
		inventory.add_essences(count)
		_damage_text("+%d Essência%s de Ascensão" % [count, "s" if count > 1 else ""], monster.pos + Vector3.UP * 2.6, Color(0.55, 0.85, 1.0))


## Sapos e cogumelos estouram ao morrer: o circulo avisa e, um instante depois, quem ficou dentro apanha.
## Cada computador confere o proprio heroi, entao nao passa nada pela rede.
func _burst(monster: Monster) -> void:
	var at := monster.pos
	var radius: float = monster.info.burst
	var damage: int = monster.info.damage.y
	var title: String = monster.info.name
	var place := dungeon
	var ground := PackedVector2Array()
	for i in 25:
		var angle := TAU * i / 24.0
		ground.append(Iso.to_screen(at + Vector3(cos(angle), 0, sin(angle)) * radius) - Iso.to_screen(at))
	var cloud := Polygon2D.new()
	cloud.polygon = ground
	cloud.color = Color(0.55, 0.95, 0.2, 0.18)
	cloud.position = Iso.place(at)
	cloud.z_index = -1
	var rim := Line2D.new()
	rim.points = ground
	rim.width = 2.0
	rim.default_color = Color(0.8, 1.0, 0.4, 0.9)
	cloud.add_child(rim)
	world.stage.add_child(cloud)
	await get_tree().create_timer(BURST_WAIT, false).timeout
	if not is_instance_valid(cloud):
		return
	cloud.color.a = 0.6
	var fade := cloud.create_tween()
	fade.tween_property(cloud, "modulate:a", 0.0, 0.45)
	fade.tween_callback(cloud.queue_free)
	if dungeon == place and not loading.busy() and Iso.flat(player.pos, at) < radius:
		bestiary.last_attacker = title
		_on_monster_attack(damage, "maldito", false)


func _on_monster_attack(raw: int, element: String, dodgeable := true, pierce := false) -> void:
	if player.state == Player.State.DEAD or (player.airborne() and not pierce) or loading.busy() or debug_tools.cheats.deus:
		return
	var taken := hero.suffer(raw, element, dodgeable)
	if taken == 0:
		_damage_text("Esquivou", player.pos + Vector3.UP * 1.9, Color(0.75, 0.9, 1.0))
		return
	var color: Color = Items.ELEMENTS.get(element, {"color": Color(0.95, 0.3, 0.25)}).color
	_damage_text("-" + Inventory.short(taken), player.pos + Vector3.UP * 1.9, color)
	_since_hit = 0.0
	if hero.life <= 0.0:
		bestiary.target = null
		player.die_or_revive()
		_revive_in = 4.0
		death_notice.show_death(bestiary.last_attacker, element)
		hotbar.notify("Você caiu")
	elif taken >= hero.max_life() * 0.08 and _flinch <= 0.0:
		_flinch = 2.5
		player.take_hit()


## Persegue o bicho clicado ate o alcance e golpeia; com o botao preso, continua batendo.
func _update_target(delta: float) -> void:
	var monster := bestiary.target
	if monster == null:
		return
	if not is_instance_valid(monster) or monster.dead or player.state == Player.State.DEAD:
		bestiary.target = null
		return
	if player.state != Player.State.FREE:
		return
	var reach: float = (RANGED_REACH if player.ranged != "" else (1.35 if player.armed else 0.9)) + monster.info.radius
	if Iso.flat(monster.pos, player.pos) <= reach:
		player.stop()
		if player.attack(monster.pos) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			bestiary.target = null
		return
	_chase -= delta
	if _chase <= 0.0:
		_chase = 0.15
		player.move_to(monster.pos)


## Vida volta fora de combate; quem cai renasce na vila.
func _update_survival(delta: float) -> void:
	_since_hit += delta
	_flinch -= delta
	if player.state == Player.State.DEAD:
		if _revive_in > 0.0:
			_revive_in -= delta
			if _revive_in <= 0.0:
				toggle_death()
				travel("vila", "inicio")
	elif _since_hit > 5.0:
		hero.life = minf(hero.life + hero.max_life() * 0.03 * delta, hero.max_life())


func _update_zone() -> void:
	var zone := Progress.zone(player.pos)
	if zone[2] != _zone:
		if _zone != "":
			hotbar.notify(zone[2] if Village.contains(player.pos) else "%s  ·  monstros nível %d" % [zone[2], zone[1]])
		_zone = zone[2]


## Cada lugar tem a cor do seu ar; nas DGs a tocha do heroi pesa mais.
func _update_daylight() -> void:
	var outside := region == "campo"
	_air.color = dungeon.theme.air if outside else Color(0.6, 0.62, 0.76)
	if outside and dungeon.world_boss:
		_air.color = _air.color.lerp(WorldBoss.RUIN_AIR, world_boss.ruin * 0.6)     # a arena em ruinas fica vermelha
	_torch.energy = 0.85 if outside and dungeon.interior else 0.35
	_torch.position = player.position + Vector2(6, -10)


func go_attack() -> void:
	if region != "vila":
		return
	var swing := func(): player.attack(DUMMY_POS)
	if Iso.flat(player.pos, DUMMY_POS) < 1.35:
		player.stop()
		swing.call()
	else:
		var from := (player.pos - DUMMY_POS).normalized()
		player.move_to(DUMMY_POS + from * 1.05, swing)


## Ataque de teste com um elemento sorteado, reduzido pelas defesas do personagem.
func simulate_hit() -> void:
	if player.state == Player.State.DEAD:
		return
	var element: String = ["fisico", "fogo", "raio", "gelo", "maldito"].pick_random()
	var taken := hero.suffer(randi_range(22, 38), element)
	var info: Dictionary = Items.ELEMENTS.get(element, {"name": "Físico", "color": Color(0.95, 0.95, 0.95)})
	_damage_text("-%s %s" % [Inventory.short(taken), info.name], player.pos + Vector3.UP * 1.9, info.color)
	if hero.life <= 0.0:
		player.die_or_revive()
		death_notice.show_death("Ataque de teste", element)
	else:
		player.take_hit()


func toggle_death() -> void:
	var reviving := player.state == Player.State.DEAD
	death_notice.hide_death()
	hero.life = hero.max_life() if reviving else 0.0
	hero.es = hero.max_es() if reviving else 0.0
	player.die_or_revive()


## Um golpe de espada acerta um alvo: o bicho marcado ou o mais proximo a frente.
func _on_attack_landed() -> void:
	if player.ranged != "":
		class_skills.basic_shot()
		return
	var forward := player.forward()
	var struck: Monster = null
	for monster in bestiary.within(player.pos, 1.7 if player.armed else 1.2):
		var toward: Vector3 = monster.pos - player.pos
		if forward.dot(toward.normalized()) < 0.4:
			continue
		if struck == null or monster == bestiary.target or toward.length() < struck.pos.distance_to(player.pos):
			struck = monster
			if monster == bestiary.target:
				break
	if struck:
		var swing := hero.damage()
		_hurt_monster(struck, randi_range(swing, swing * 2))
		return
	var to := DUMMY_POS - player.pos
	if to.length() > (1.8 if player.armed else 1.3) or forward.dot(to.normalized()) < 0.4:
		return
	var power := hero.damage()
	_hurt_dummy(randi_range(power, power * 2), 0.38 if player.armed else 0.16, 0.02)


## O numero de um golpe do heroi; o critico sai laranja e com exclamacao.
func _hit_text(amount: int, critical: bool, at: Vector3) -> void:
	if critical:
		_damage_text(Inventory.short(amount) + "!", at, Color(1.0, 0.45, 0.15))
	else:
		_damage_text(Inventory.short(amount), at)


var _spare_texts: Array = []         # numeros que ja sumiram, prontos para outro golpe
var _text_styles := {}               # cor -> LabelSettings


## Numa luta saem dezenas de numeros por segundo: os rotulos e os estilos sao reaproveitados.
func _damage_text(text: String, at: Vector3, color := Color(1.0, 0.85, 0.35)) -> void:
	if not _text_styles.has(color):
		var style := LabelSettings.new()
		style.font_size = 24
		style.font_color = color
		style.outline_color = Color.BLACK
		style.outline_size = 7
		_text_styles[color] = style
	var label: Label
	if _spare_texts.is_empty():
		label = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_text_layer.add_child(label)
	else:
		label = _spare_texts.pop_back()
		_text_layer.move_child(label, -1)
		label.visible = true
	label.label_settings = _text_styles[color]
	label.text = text
	label.size = label.get_minimum_size()
	label.position = get_viewport().get_canvas_transform() * Iso.to_screen(at) - Vector2(label.size.x * 0.5, label.size.y)
	_texts.append([label, at, 0.0])


func _update_texts(delta: float) -> void:
	if _texts.is_empty():
		return
	var view := get_viewport().get_canvas_transform()
	var left: Array = []
	for entry in _texts:
		entry[2] += delta
		var label: Label = entry[0]
		if entry[2] >= 0.75:
			label.visible = false
			_spare_texts.append(label)
			continue
		var at := view * Iso.to_screen(entry[1] + Vector3.UP * entry[2] * 1.1)
		label.position = at - Vector2(label.size.x * 0.5, label.size.y)
		left.append(entry)
	_texts = left


func _cast_bolts(origin: Vector3, direction: Vector3) -> void:
	if _cast_id == "laminas":
		var knives := Skills.knife_count(hero.level_of("chuva")) + int(hero.power("laminas_extra"))
		for i in knives:
			_spawn_bolt(origin, direction.rotated(Vector3.UP, (i - (knives - 1) * 0.5) * 0.16))
		return
	var count := Skills.bolt_count(hero.level_of("julgamento")) + int(hero.power("raio_feixes")) + int(hero.power("raio_extra"))
	for i in count:
		_spawn_bolt(origin, direction.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.2))


## `share` e a fracao do dano do Raio Sagrado que este feixe leva.
func _spawn_bolt(origin: Vector3, direction: Vector3, share := 1.0) -> void:
	var pierce := hero.power("raio_perfura") > 0.0 and _cast_id != "laminas"
	# Ate onde o feixe voa antes de bater em alguma coisa.
	var length := 0.0
	var on_dummy := false
	while length < 10.0:
		var at := origin + direction * length
		if Iso.flat(at, DUMMY_POS) < 0.4:
			on_dummy = true
			if not pierce:
				break
		if world.blocks_shot(at):
			break
		length += 0.1
	var victims: Array = []      # [bicho, distancia]
	if pierce:
		for monster in bestiary.monsters:
			var to: Vector3 = monster.pos - origin
			to.y = 0
			var ahead := to.dot(direction)
			if ahead > 0.0 and ahead < length and (to - direction * ahead).length() < monster.info.radius + 0.3:
				victims.append([monster, ahead])
	else:
		var prey := bestiary.along(origin, direction, length)
		if not prey.is_empty():
			length = prey[1]
			on_dummy = false
			victims.append(prey)
	var bolt := Orb.new()
	bolt.from = origin
	bolt.to = origin + direction * length
	bolt.duration = length / (11.0 * hero.cast_speed())
	bolt.color = HOLY
	bolt.holy = true
	var knife := _cast_id == "laminas" and share == 1.0
	var amount := maxi(roundi((hero.knife_damage() if knife else hero.bolt_damage()) * share), 1)
	if knife:
		bolt.color = Color(0.85, 0.9, 1.0)
		bolt.holy = false
		bolt.dagger = true
		bolt.duration = length / (18.0 * hero.attack_speed())
	if on_dummy:
		bolt.arrived.connect(func(): _hurt_dummy(amount, 0.3, 0.02))
	for entry in victims:
		var victim: Monster = entry[0]
		var hit := func():
			if is_instance_valid(victim) and not victim.dead:
				_hurt_monster(victim, amount)
		if pierce:
			# Atravessando, cada um leva o dano quando o disparo passa por ele.
			get_tree().create_timer(maxf(bolt.duration * entry[1] / maxf(length, 0.1), 0.01), false).timeout.connect(hit)
		else:
			bolt.arrived.connect(hit)
	var radius := hero.power("raio_explode") if _cast_id != "laminas" else 0.0
	if radius > 0.0:
		var spot := bolt.to
		bolt.arrived.connect(func():
			var ground := Vector3(spot.x, 0, spot.z)
			fx.blast(ground, radius, HOLY)
			for monster in bestiary.within(ground, radius):
				_hurt_monster(monster, amount))
	world.stage.add_child(bolt)
	if not bolt.dagger:
		world.add_light(Vector3.ZERO, bolt.color, 3.0, 1.0, bolt)


# ------------------------------------------------------------------ controles

## Ponto do chao sob um ponto da tela.
func _ground_point(screen: Vector2) -> Vector3:
	return Iso.to_ground(get_viewport().get_canvas_transform().affine_inverse() * screen)


func _near_on_screen(point: Vector3, screen: Vector2, radius: float) -> bool:
	return bestiary.on_screen(point).distance_to(screen) < radius * _zoom_now


func _left_click(screen: Vector2, attack := true) -> void:
	var monster: Monster = bestiary.at_screen(screen) if attack else null
	if monster != bestiary.target:
		player.cancel()
	bestiary.target = monster
	if monster:
		_holding = false
		_chase = 0.0
		player.stop()
	elif not _portal_at(screen).is_empty():
		go_portal(_portal_at(screen))
	elif _merchant_at(screen):
		go_merchant()
	elif _forge_at(screen):
		go_forge()
	elif _monument_at(screen):
		go_monument()
	elif _well_at(screen):
		go_well()
	elif _priestess_at(screen):
		go_priestess()
	elif _master_at(screen):
		go_master()
	elif _boss_chest_at(screen):
		go_boss_chest()
	elif world_boss.portal_at(screen):
		world_boss.go_portal()
	elif quest_events.spot_under(screen) >= 0:
		quest_events.go(quest_events.spot_under(screen))
	elif not _gate_at(screen).is_empty():
		go_gate(_gate_at(screen))
	elif not _stone_at(screen).is_empty():
		go_waypoint(_stone_at(screen))
	elif region == "vila" and _near_on_screen(DUMMY_POS + Vector3.UP * 1.1, screen, 20):
		go_attack()
	elif region == "vila" and (_near_on_screen(CHEST_POS + Vector3.UP * 0.5, screen, 20) or _near_on_screen(CHEST_POS + Vector3.UP * 1.35, screen, 12)):
		go_chest()
	else:
		_holding = true
		_repath = 0.08
		var point := _ground_point(screen)
		player.move_to(point)
		_marker(world.free_spot(point))


func _stone_at(screen: Vector2) -> Dictionary:
	for stone in _waypoints_here():
		if _near_on_screen(stone.at + Vector3.UP * 0.2, screen, 24):
			return stone
	return {}


## O que um clique faz, conforme o botao escolhido na HUD: andar/interagir, ataque comum ou habilidade.
func _mouse_action(what: String, screen: Vector2, button: int) -> void:
	if what == "":
		return
	if what == MouseBinds.WALK:
		_left_click(screen)
	elif what == MouseBinds.STROLL:
		_left_click(screen, false)      # igual ao clique normal, mas sem escolher monstro como alvo
	elif what == MouseBinds.ATTACK:
		if player.state == Player.State.FREE or player.interruptible():
			player.stop()
			_holding = false
			player.attack(_ground_point(screen))
	else:
		var key: int = MOUSE_KEY + button
		use_skill(what, key)
		_repeat_id = what
		_repeat_key = key


func _marker(point: Vector3) -> void:
	var ring := Node2D.new()
	ring.position = Iso.to_screen(point)
	ring.z_index = -2
	ring.material = Iso.additive()
	ring.draw.connect(func():
		var points := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			points.append(Vector2(cos(a) * 7.0, sin(a) * 4.0))
		ring.draw_polyline(points, Color(0.95, 0.72, 0.25, 0.9), 1.0))
	world.add_child(ring)
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2(0.25, 0.25), 0.45)
	tween.tween_callback(ring.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	# Online a pausa e a wiki nao param o mundo, mas seguram os comandos.
	if loading.busy() or pause_menu.visible or wiki.visible or map_editor.visible or (online != null and (online.hud.trade.visible or online.hud.stall.blocking())):
		return
	if online != null and online.hud.stall.selling():
		_input_selling(event)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if online == null or not online.click_shop(event.position):
					_mouse_action(hero.mouse.esq, event.position, MOUSE_BUTTON_LEFT)
			else:
				_holding = false
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			if online != null and online.right_click_player(event.position):
				_repeat_id = ""
			elif event.ctrl_pressed and not _gate_at(event.position).is_empty():
				go_gate(_gate_at(event.position), true)
			else:
				_mouse_action(hero.mouse.dir, event.position, MOUSE_BUTTON_RIGHT)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = ZOOMS[mini(ZOOMS.find(zoom) + 1, ZOOMS.size() - 1)]
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = ZOOMS[maxi(ZOOMS.find(zoom) - 1, 0)]
	elif event is InputEventKey and event.pressed and not event.echo:
		var number: int = event.physical_keycode - KEY_1
		if number >= 0 and number < Hero.BAR_SLOTS:
			var pointed := hotbar.hovered()
			if pointed == "" and skill_menu.visible:
				pointed = skill_menu.hovered()
			if pointed != "":
				if hero.level_of(pointed) > 0:
					hero.assign(number, pointed)
				else:
					hotbar.notify("Habilidade não aprendida")
			else:
				use_skill(hero.bar[number], event.physical_keycode)
				_repeat_id = hero.bar[number]
				_repeat_key = event.physical_keycode
			return
		match event.physical_keycode:
			KEY_SPACE:
				_dodge()
			KEY_M:
				_toggle_map()
			KEY_ESCAPE:
				# Com algo aberto o ESC so fecha; sem nada aberto, abre o menu de pausa.
				if online != null and online.hud.close_list():
					return
				var something: bool = hud_menu.open or dialog.visible or difficulty_window.visible or waypoint_map.visible or debug_menu.visible or automap.visible or sheet.visible or skill_menu.visible or inventory.visible or forge.visible or hotbar.picker >= 0
				if not something:
					_keep_options()        # as configuracoes mostram o zoom e o FPS de agora
					pause_menu.open_menu()
					return
				hud_menu.close()
				dialog.close()
				difficulty_window.close()
				waypoint_map.close()
				forge.close()
				debug_menu.visible = false
				hotbar.close_picker()
				automap.visible = false
				sheet.visible = false
				skill_menu.visible = false
				if inventory.visible:
					inventory.toggle()
			_:
				for action in actions:
					if action.code != KEY_NONE and action.code == event.physical_keycode:
						action.run.call()
						return


## Com a lojinha aberta o boneco fica sentado: cliques e teclas soltos nao o levantam.
func _input_selling(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom = ZOOMS[mini(ZOOMS.find(zoom) + 1, ZOOMS.size() - 1)]
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom = ZOOMS[maxi(ZOOMS.find(zoom) - 1, 0)]
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if not online.hud.close_list():
					_keep_options()
					pause_menu.open_menu()
			KEY_P:
				online.hud.toggle_list()
			KEY_L:
				online.hud.stall.ask_close()
			KEY_F11:
				_toggle_fullscreen()


# --------------------------------------------------------------------- acoes

## Cada acao tem sua tecla aqui; com "menu" ela tambem aparece escrita no MENU da HUD.
func _build_actions() -> void:
	_action("Inventário", KEY_I, "I", _toggle_inventory, true)
	_action("Habilidades", KEY_T, "T", func(): _toggle_window(skill_menu), true)
	_action("Status do personagem", KEY_C, "C", func(): _toggle_window(sheet), true)
	_action("Portal para a vila", KEY_B, "B", open_portal, true)
	_action("Wiki de itens", KEY_W, "W", func(): wiki.open(hero, journey), true)
	_action("Missão atual", KEY_J, "J", func(): quest_log.toggle(), true)
	if Net.online():
		_action("Jogadores e grupo", KEY_P, "P", func():
			if online != null:
				online.hud.toggle_list(), true)
		_action("Abrir lojinha (AFK)", KEY_L, "L", func():
			if online != null:
				online.hud.stall.setup(), true)
	if MapEditor.allowed():
		_action("Editar a vila", KEY_F4, "F4", edit_village, true)
	_action("Sair do jogo", KEY_NONE, "", _quit_game, true)
	_action("Frasco de vida", KEY_Q, "Q", func(): _drink("vida"))
	_action("Frasco de mana", KEY_E, "E", func(): _drink("mana"))
	_action("Mapa", KEY_TAB, "Tab", _toggle_map)
	_action("Correr / andar", KEY_R, "R", _toggle_run)
	_action("Sentar / levantar", KEY_INSERT, "Insert", _toggle_sit)
	_action("Menu de debug", KEY_F2, "F2", func(): debug_menu.toggle())
	_action("Salvar e atualizar", KEY_F5, "F5", _restart_game)
	_action("Tela cheia", KEY_F11, "F11", _toggle_fullscreen)


func _action(title: String, code: Key, key: String, run: Callable, in_menu := false) -> void:
	actions.append({"name": title, "code": code, "key": key, "run": run, "menu": in_menu})


## Fecha as janelas e abre o editor de mapa da vila.
func edit_village() -> void:
	if loading.busy() or not MapEditor.allowed():
		return
	if Net.online():
		hotbar.notify("O editor da vila só funciona jogando sozinho")
		return
	if not Village.contains(player.pos):
		hotbar.notify("Volte para a vila para editar o mapa")
		return
	_holding = false
	_repeat_id = ""
	bestiary.target = null
	hud_menu.close()
	_close_windows()
	debug_menu.visible = false
	hotbar.close_picker()
	automap.visible = false
	sheet.visible = false
	skill_menu.visible = false
	if inventory.visible:
		inventory.toggle()
	map_editor.open()


func _drink(kind: String) -> void:
	if player.state == Player.State.DEAD or loading.busy():
		return
	var why := hero.use_flask(kind)
	if why != "":
		hotbar.notify(why)
		return
	_flask_sounds[kind].play()
	var color := Color(1.0, 0.3, 0.3) if kind == "vida" else Color(0.4, 0.6, 1.0)
	_damage_text("+Frasco", player.pos + Vector3.UP * 1.9, color)


func _toggle_inventory() -> void:
	skill_menu.visible = false
	inventory.toggle()


func _toggle_map() -> void:
	automap.visible = not automap.visible


func _toggle_run() -> void:
	player.running = not player.running
	_refresh_hud()
	hotbar.notify("Correndo" if player.running else "Andando")


func _toggle_sit() -> void:
	if loading.busy():
		return
	# larga o que o faria levantar sozinho: clique segurado, tecla repetindo e o monstro marcado
	_holding = false
	_repeat_id = ""
	bestiary.target = null
	player.toggle_sit()


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _learn_all() -> void:
	hero.learn_all()
	hotbar.notify("Todas as habilidades aprendidas (teste)")


func _level_up() -> void:
	hero.level_up()
	_celebrate_level()


## Efeito de subir de nivel: luz dourada em volta do heroi e o texto "NIVEL N!" subindo.
func _celebrate_level() -> void:
	hotbar.notify("Nível %d!  ·  %d ponto(s) de habilidade" % [hero.level, hero.points])
	fx.level_up_burst()
	_damage_text("NÍVEL %d!" % hero.level, player.pos + Vector3.UP * 2.4, Color(1.0, 0.85, 0.3))


func _drop_weapon() -> void:
	var weapon := inventory.take_equipped("arma2" if inventory.equipped.has("arma2") else "arma")
	if not weapon.is_empty():
		drop_near_player(weapon)


func _build_hud() -> void:
	_text_layer.layer = 1
	add_child(_text_layer)
	hud = Label.new()
	hud.position = Vector2(18, 14)
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_color", Color(0.88, 0.8, 0.62))
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	hud.visible = false        # lista de atalhos: so aparece pelo menu de debug (F2)
	_text_layer.add_child(hud)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_own_life)
	_text_layer.add_child(_overlay)
	_text_layer.add_child(streak)
	_refresh_hud()


func _draw_own_life() -> void:
	if player.state == Player.State.DEAD or automap.visible or loading.busy():
		return
	if not Options.shows_life("vida_heroi", hero.life < hero.max_life() - 0.5 or hero.es < hero.max_es() - 0.5):
		return
	# 2,75 m: acima do chapeu mais alto (o de mago enfeitado chega a 58 px dos pes).
	var at := bestiary.on_screen(player.pos + Vector3.UP * 2.75)
	if not inventory.covers(Rect2(at - Vector2(25, 0), Vector2(50, 10))):
		Bestiary.life_bar(_overlay, at, hero.life / hero.max_life())
		if hero.max_es() > 0.0:
			var shield := Rect2((at - Vector2(23, 5)).round(), Vector2(46, 3))
			_overlay.draw_rect(shield.grow(1), Color(0, 0, 0, 0.85))
			_overlay.draw_rect(Rect2(shield.position, Vector2(shield.size.x * clampf(hero.es / hero.max_es(), 0.0, 1.0), shield.size.y)), Color(0.45, 0.85, 1.0))


## A setinha ao lado do menu aparece quando ha ponto que da para gastar.
func _update_points_notice() -> void:
	var waiting := hero.points > 0 and not (skill_menu.visible or inventory.visible or automap.visible or loading.busy()) \
			and Skills.INFO.keys().any(func(id): return Skills.CLASSES[hero.class_id].any(func(tree): return id in tree.skills) and hero.can_upgrade(id))
	hud_menu.points_waiting = waiting


func _refresh_hud() -> void:
	hud.text = "\n".join([
		"HELLGRIND PIXEL",
		"Clique esquerdo: andar (segure para seguir o mouse), atacar, falar, atravessar",
		"Sacerdotisa Ilda: missões     Mercador: comprar e vender     Baú: guardar     Forja: armaduras",
		"Waypoint: viajar entre lugares     B: portal para a vila (gasta um pergaminho)",
		"Ctrl + clique direito numa passagem: sortear o destino de novo",
		"Menu (três linhas) ou I: inventário     T: árvore     C: ficha     Tab: mapa     R: " + ("correndo" if player.running else "andando"),
		"1 a 6: habilidades (segure 1 para girar)     Clique direito: Raio Sagrado",
		"Roda do mouse: zoom     F11: tela cheia     F5: salvar e atualizar",
	])


## Terremoto: a tela treme por `seconds`, com `strength` pixels de folga (o mais forte que estiver valendo).
## Cada tremor vale so pelo seu tempo: um tranco forte nao prolonga uma vibracao fraca.
func quake(seconds: float, strength: float) -> void:
	_quakes.append([seconds, strength])


func _update_camera(weight: float) -> void:
	var above := Vector2(0.0, -0.8 * Iso.PPY)        # a camera mira o peito do heroi
	var wanted := Iso.to_screen(player.pos) + above
	_look_at = _look_at.lerp(wanted, weight)
	_zoom_now = lerpf(_zoom_now, zoom, minf(weight * 1.4, 1.0))
	if absf(_zoom_now - zoom) < 0.01:
		_zoom_now = zoom
	camera.zoom = Vector2.ONE * _zoom_now
	# Heroi, monstros e camera encaixam na mesma grade: o pixel real do monitor. E o atraso da camera
	# e arredondado separado, senao o boneco treme um pixel enquanto anda.
	Iso.grain = _zoom_now * get_viewport().get_final_transform().get_scale().x
	player.sync()
	camera.position = Iso.place(player.pos) + Iso.snap(above + _look_at - wanted)
	var power := 0.0
	for shake in _quakes:
		shake[0] -= get_process_delta_time()
		power = maxf(power, shake[1] * clampf(shake[0] / 0.4, 0.0, 1.0))     # some aos poucos no fim
	_quakes = _quakes.filter(func(shake): return shake[0] > 0.0)
	if power > 0.0:
		camera.position += Vector2(randf_range(-power, power), randf_range(-power, power) * 0.6).round()
	camera.force_update_scroll()


func _process(delta: float) -> void:
	Assets.poll(16 if loading.busy() else 2)
	# morrer ou trocar de lugar encerra a matanca
	if streak.count > 0 and (player.state == Player.State.DEAD or loading.busy()):
		streak.stop()
	_dodge_wait = maxf(_dodge_wait - delta, 0.0)
	# Afastar-se do bau fecha a janela dele.
	if inventory.stash_open and Iso.flat(player.pos, CHEST_POS) > 3.2:
		inventory.close_stash()
	if inventory.shop_open and Iso.flat(player.pos, Village.MERCHANT) > 3.2:
		inventory.close_shop()
	if forge.visible and (not inventory.visible or Iso.flat(player.pos, Village.FORGE) > 3.4):
		forge.close()
	if difficulty_window.visible and Iso.flat(player.pos, difficulty_window.anchor) > 4.5:
		difficulty_window.close()
	if dialog.visible and Iso.flat(player.pos, dialog.anchor) > 3.5:
		dialog.close()
	if waypoint_map.visible and not waypoint_map.guide and Iso.flat(player.pos, waypoint_map.anchor) > 3.5:
		waypoint_map.close()
	_save_in -= delta
	if _save_in <= 0.0 and not _restarting:
		_save_in = SAVE_EVERY
		_save_game(false, true)       # em segundo plano, para o jogo nao engasgar
	if _holding:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_holding = false
		_repath -= delta
		# Segurar o botao so corrige o caminho; quem interrompe um golpe e um clique novo.
		# Depois de uma habilidade (com a tecla dela ja solta), volta a andar sem esperar a animacao acabar.
		var recovering := player.skill != "" and player.interruptible() and not (_repeat_id != "" and _key_down(_repeat_key))
		if _holding and _repath <= 0.0 and (player.state == Player.State.FREE or recovering):
			_repath = 0.08
			var goal := _ground_point(get_viewport().get_mouse_position())
			# Mouse em cima do boneco: nao fica corrigindo o caminho de um lado para outro.
			if Iso.flat(goal, player.pos) > 0.45:
				player.move_to(goal)
	_sync_region()
	_wake_waypoint()
	quest_events.advance(delta)
	_watch_quest()
	_update_zone()
	_update_target(delta)
	_update_skills(delta)
	player.attack_speed = hero.attack_speed()
	player.cast_speed = hero.cast_speed()
	player.move_factor = hero.move_factor() * (2.0 if debug_tools.cheats.rapido else 1.0)
	_update_boss_chest()
	boss_arena.advance(delta)
	player.advance(delta)
	if debug_tools.cheats.mana:
		hero.mana = hero.max_mana()
	_update_survival(delta)
	hero.life = minf(hero.life, hero.max_life())
	hero.mana = minf(hero.mana, hero.max_mana())
	_update_camera(1.0 - exp(-9.0 * delta))
	if map_editor.visible:
		map_editor.aim(camera)
	_update_daylight()
	spin_effect.advance(delta)
	fx.advance(delta)
	if not loading.busy():
		if boss_mechanics.bestiary != null:
			boss_mechanics.advance(delta)
	world.update(delta, map_editor.focus if map_editor.visible else player.pos)
	world.lift_walkers([player] + get_tree().get_nodes_in_group("walkers"))
	loot.arrange()
	hud.modulate.a = 0.0 if automap.visible else 1.0
	minimap.visible = not (automap.visible or inventory.visible or skill_menu.visible)
	_update_texts(delta)
	_update_dummy_dots(delta)
	_update_dps()
	_update_labels()
	_overlay.queue_redraw()
	_update_points_notice()
