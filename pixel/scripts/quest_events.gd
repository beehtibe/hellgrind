extends Control
## As etapas das missoes dentro do mapa: poe os objetos, solta as emboscadas e as ondas, confere o que ja caiu
## e entrega o premio da etapa na hora. Tambem aponta, na beirada da tela, para onde ir.
## Nada daqui e salvo a parte: uma emboscada vencida e a lista de mortos do lugar (Dungeon.dead).
## Sem class_name de proposito: o main carrega este arquivo com preload.

const FIRST_SLOT := 10000          # os numeros dos bichos de missao, longe dos do mapa
const PER_GROUP := 20              # numeros reservados para cada emboscada ou onda
const WAVE_PAUSE := 2.5            # respiro entre uma onda e outra
const ELITE_GUARDS := 4
const REACH := 2.2
const GOLD := Color(1.0, 0.82, 0.3)

var main: Node2D

## {"at", "node", "group" (qual emboscada), "done"}
var _spots: Array = []
var _running := {}                 # emboscada -> onda em andamento
var _wait := {}                    # emboscada -> quanto falta para a proxima onda
var _key := ""                     # o que esta montado: missao, etapa e mapa
var _stage := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func clear() -> void:
	for spot in _spots:
		if is_instance_valid(spot.node):
			spot.node.queue_free()
	_spots.clear()
	_running.clear()
	_wait.clear()
	_stage = {}
	_key = ""


func _wanted_key() -> String:
	var journey: Journey = main.journey
	if main.dungeon == null or journey.finished() or not journey.accepted or journey.stage().is_empty():
		return ""
	return "%d %d %s %d" % [journey.quest, journey.step, journey.loaded, main.dungeon.seed_value]


## Monta o que a etapa atual pede no lugar carregado.
func refresh() -> void:
	clear()
	_key = _wanted_key()
	if _key == "":
		main._mark_map()
		return
	_stage = main.journey.stage()
	if _stage.where == main.journey.loaded and _stage.goal != "chefe":
		var total: int = _stage.count if _stage.goal == "selar" else 1
		for i in total:
			var at := _site(main.journey.step, i, total)
			_spots.append({"at": at, "node": null, "group": i, "done": false})
			if _stage.goal == "elite":
				_spawn(main.journey.quest, main.journey.step, i, 0)
			else:
				_spots[i].node = _object(_stage.object, at)
				_spots[i].done = _cleared(i)
				if _spots[i].done:
					_dim(_spots[i])
	main._mark_map()


## A clareira da emboscada `i`: a primeira etapa fica no comeco do mapa, a segunda mais adiante.
func _site(step: int, i: int, total: int) -> Vector3:
	var sites: Array = main.dungeon.sites
	if sites.is_empty():
		return main.world.free_spot(main.dungeon.arrival + Vector3(8, 0, 0))
	var from := 0.05 if step == 0 else 0.5
	var share := from + 0.45 * (i + 0.5) / total
	var index := clampi(int(share * sites.size()), 0, sites.size() - 1)
	return main.world.free_spot(sites[index])


func _object(art: String, at: Vector3) -> Sprite2D:
	var node: Sprite2D = main.world.sprite(art)
	node.position = Iso.to_screen(at).round()
	main.world.stage.add_child(node)
	main.world.add_light(Vector3.ZERO, GOLD, 3.5, 0.9, node)
	return node


func _dim(spot: Dictionary) -> void:
	if not is_instance_valid(spot.node):
		return
	spot.node.self_modulate = Color(0.45, 0.45, 0.5)
	for child in spot.node.get_children():
		if child is PointLight2D:
			child.color = Color(0.4, 1.0, 0.55)
			child.energy = 0.5


func _waves(stage: Dictionary) -> int:
	return stage.count if stage.goal == "ondas" else 1


func _size(stage: Dictionary, wave: int) -> int:
	return ELITE_GUARDS + 1 if stage.goal == "elite" else (5 + wave * 2 if stage.goal == "ondas" else 6)


func _base(quest: int, step: int, group: int, wave: int) -> int:
	return FIRST_SLOT + quest * 1000 + step * 500 + (group * 3 + wave) * PER_GROUP


## Quem sai de uma emboscada. Sorteado pela semente do mapa: igual para o grupo todo.
func _group(quest: int, step: int, group: int, wave: int) -> Array:
	var stage: Dictionary = Campaign.QUESTS[quest].steps[step]
	var spec: Dictionary = main.dungeon.spec
	var base := _base(quest, step, group, wave)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([main.dungeon.seed_value, base])
	var total: int = stage.count if stage.goal == "selar" else 1
	var center := _site(step, group, total)
	var size := _size(stage, wave)
	var strong: String = spec.tough[rng.randi() % spec.tough.size()]
	var list: Array = []
	for n in size:
		var kind: String = spec.races[rng.randi() % spec.races.size()]
		var entry := {"slot": base + n, "kind": kind}
		if stage.goal == "elite" and n == 0:
			entry.merge({"kind": stage.kind, "champion": true, "nick": stage.nick}, true)
		elif n == size - 1:
			entry.kind = strong
			# A ultima onda vem com um campeao.
			entry.champion = stage.goal == "ondas" and wave == stage.count - 1
		# Nas ondas eles chegam de longe, de todos os lados; nas emboscadas saem de perto.
		var reach := 5.5 if stage.goal == "ondas" else (0.3 if stage.goal == "elite" and n == 0 else 2.4)
		var angle := TAU * n / size + rng.randf() * 0.5
		var at: Vector3 = center + Vector3(cos(angle), 0, sin(angle)) * reach
		if not main.world.sight(center, at):
			at = center + Vector3(cos(angle), 0, sin(angle)) * 1.4
		entry.at = main.world.free_spot(at)
		list.append(entry)
	return list


func _spawn(quest: int, step: int, group: int, wave: int, tell := true) -> void:
	_running[group] = wave
	main.bestiary.ambush(_group(quest, step, group, wave))
	if tell and main.online != null:
		Net.send_world("evento", [main.journey.loaded, quest, step, group, wave])


## Um companheiro soltou uma emboscada neste mapa. Em outra etapa, os bichos dele aparecem aqui do mesmo jeito.
func remote(data: Array) -> void:
	if data.size() < 5 or main.dungeon == null or data[0] != main.journey.loaded:
		return
	if _key != "" and data[1] == main.journey.quest and data[2] == main.journey.step:
		_spawn(data[1], data[2], data[3], data[4], false)
	else:
		main.bestiary.ambush(_group(data[1], data[2], data[3], data[4]))


## Chegou um companheiro: conta o que ja esta de pe.
func reshare() -> void:
	if _key == "" or main.online == null:
		return
	for group in _running:
		Net.send_world("evento", [main.journey.loaded, main.journey.quest, main.journey.step, group, _running[group]])


func _dead(group: int, wave: int) -> bool:
	var base := _base(main.journey.quest, main.journey.step, group, wave)
	# Na cacada basta o alvo (o primeiro): os guardas podem sobrar.
	var count := 1 if _stage.goal == "elite" else _size(_stage, wave)
	return range(count).all(func(n): return main.dungeon.dead.has(base + n))


## Todas as ondas daquela emboscada ja cairam?
func _cleared(group: int) -> bool:
	return range(_waves(_stage)).all(func(wave): return _dead(group, wave))


# ------------------------------------------------------------------- andamento

func advance(delta: float) -> void:
	queue_redraw()
	if main.loading.busy():
		return
	var journey: Journey = main.journey
	# O chefe vale de qualquer lugar (inclusive o que ja tinha caido antes da missao).
	if journey.accepted and not journey.finished() and journey.stage().get("goal", "") == "chefe" 			and journey.bosses.has(journey.stage().where):
		journey.advance()
		main._save_game(false, true)
		refresh()
		return
	if _wanted_key() != _key:
		refresh()
	if _key == "" or _spots.is_empty():
		return
	for group in _running.keys():
		var wave: int = _running[group]
		if not _dead(group, wave):
			continue
		if wave + 1 < _waves(_stage):
			if not _wait.has(group):
				_wait[group] = WAVE_PAUSE
				main.hotbar.notify("Onda %d vencida. Vem mais!" % (wave + 1))
			_wait[group] -= delta
			if _wait[group] <= 0.0:
				_wait.erase(group)
				_spawn(journey.quest, journey.step, group, wave + 1)
				main.hotbar.notify("Onda %d de %d" % [wave + 2, _stage.count])
		else:
			_running.erase(group)
	var done := 0
	for spot in _spots:
		if not spot.done and _cleared(spot.group):
			spot.done = true
			_dim(spot)
			main.fx.shield_burst()
			main._mark_map()
			if _stage.goal == "selar":
				main.hotbar.notify("%s: feito!" % _stage.label)
		done += int(spot.done)
	if _stage.goal == "ondas":
		var waves := 0
		for wave in _stage.count:
			waves += int(_dead(0, wave))
		journey.kills = waves
	elif _stage.goal == "selar":
		journey.kills = done
	if done == _spots.size():
		_finish(main.player.pos if main.region == "campo" else _spots[-1].at)


## Etapa cumprida: o premio sai na hora e a seguinte comeca sem voltar a vila.
func _finish(at: Vector3) -> void:
	var journey: Journey = main.journey
	var finished_stage := _stage
	journey.advance()
	main.drop_random_loot(at, 2, Progress.loot_level(Progress.level_at(at)) + 1, "magico")
	main._give_gear(Campaign.gear_kinds(finished_stage, main.hero.class_id))
	if not journey.complete():
		var next := QuestArt.goal(journey.stage())
		main.hotbar.notify("Etapa cumprida, pegue a recompensa! Agora: %s (%s)" % [String(next.verb).to_lower(), next.target])
	main._save_game(false, true)
	refresh()


# ------------------------------------------------------------------- na tela

## Qual objeto clicavel esta sob o ponteiro (-1 se nenhum). A area vai do chao ate o nome que flutua
## em cima: ha objetos baixinhos (a ninhada) e quem joga clica no nome.
func spot_under(screen: Vector2) -> int:
	if main.region != "campo" or _stage.get("goal", "") == "elite":
		return -1
	var zoom := get_viewport().get_canvas_transform().get_scale().x
	for i in _spots.size():
		if _spots[i].done:
			continue
		var foot: Vector2 = main.bestiary.on_screen(_spots[i].at)
		if Rect2(foot + Vector2(-36, -80) * zoom, Vector2(72, 100) * zoom).has_point(screen):
			return i
	return -1


func go(i: int) -> void:
	if main.player.state == Player.State.DEAD or i >= _spots.size():
		return
	var key := _key
	var start := func():
		if key != _key or _spots[i].done:
			return
		var group: int = _spots[i].group
		if _running.has(group) and not _dead(group, _running[group]):
			main.hotbar.notify("Derrote os que já saíram")
			return
		main.player.face(_spots[i].at)
		var wave := 0
		while wave < _waves(_stage) - 1 and _dead(group, wave):
			wave += 1
		_spawn(main.journey.quest, main.journey.step, group, wave)
		main.fx.shield_burst()
		main.hotbar.notify("Onda 1 de %d" % _stage.count if _stage.goal == "ondas" and wave == 0 else "Emboscada!")
	if Iso.flat(main.player.pos, _spots[i].at) < REACH:
		main.player.stop()
		start.call()
	else:
		main._walk_to(_spots[i].at + Vector3(0, 0, 1.2), start)


## Para as etiquetas do main: [texto, ponto, cor].
func labels(mouse: Vector2) -> Array:
	var list: Array = []
	if main.region != "campo" or _stage.get("goal", "") == "elite":
		return list
	for i in _spots.size():
		if _spots[i].done:
			continue
		var text: String = _stage.label
		if spot_under(mouse) == i:
			text += "\nClique: " + String(_stage.verb).to_lower()
		list.append([text, _spots[i].at + Vector3.UP * 2.2, GOLD])
	return list


## Os alvos de agora: [ponto, cor, nome, true]. O quarto valor faz o mapa mostrar mesmo sem ter sido visto.
func marks() -> Array:
	var list: Array = []
	if _key == "" or main.region != "campo":
		return list
	var loaded: String = main.journey.loaded
	if _stage.goal == "chefe":
		# No mapa, a porta da DG; dentro dela, o fim do caminho.
		if loaded == main.journey.current().where:
			var door: Variant = main.dungeon.gate_of("dg")
			if door != null:
				list.append([door.at, GOLD, "Chefe", true])
		elif loaded == _stage.where and main.dungeon.chest != Vector3.INF:
			list.append([main.dungeon.chest, GOLD, "Chefe", true])
		return list
	for spot in _spots:
		if not spot.done:
			var title: String = _stage.nick if _stage.goal == "elite" else _stage.label
			list.append([spot.at, GOLD, title, true])
	return list


## Seta dourada na beirada da tela, apontando o alvo mais perto.
func _draw() -> void:
	if main.region != "campo" or main.automap.visible or main.inventory.visible or main.loading.busy():
		return
	var nearest := Vector3.INF
	for mark in marks():
		if nearest == Vector3.INF or Iso.flat(mark[0], main.player.pos) < Iso.flat(nearest, main.player.pos):
			nearest = mark[0]
	if nearest == Vector3.INF:
		return
	var view := get_viewport_rect().size
	var target: Vector2 = main.bestiary.on_screen(nearest + Vector3.UP * 0.8)
	var inside := Rect2(Vector2.ZERO, view).grow(-70.0)
	if inside.has_point(target):
		return
	var middle := view * 0.5
	var way := (target - middle).normalized()
	var reach := minf(inside.size.x * 0.5 / maxf(absf(way.x), 0.001), inside.size.y * 0.5 / maxf(absf(way.y), 0.001))
	var tip := middle + way * (reach + 4.0 * sin(Time.get_ticks_msec() * 0.006))
	var side := way.orthogonal() * 13.0
	var shape := PackedVector2Array([tip, tip - way * 26.0 + side, tip - way * 18.0, tip - way * 26.0 - side])
	draw_colored_polygon(shape, GOLD)
	shape.append(tip)
	draw_polyline(shape, Color.BLACK, 3.0)
