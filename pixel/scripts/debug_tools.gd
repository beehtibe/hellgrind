class_name DebugTools
extends RefCounted
## As acoes do menu de debug (F2). Mexe no jogo por fora; nada aqui entra na jogabilidade normal.

const BASE_NAMES := {"pano": "Pano", "ferro": "Ferro", "dourada": "Dourada", "sombria": "Crepúsculo"}
const CLASS_WEAPONS := {"paladino": ["arma"], "ladino": ["adaga", "adaga"], "arqueiro": ["arco"], "mago": ["cajado"]}

var main                      # o main.gd (sem tipo, para nao criar dependencia circular)
var menu: DebugMenu
var cheats := {"deus": false, "mana": false, "rapido": false, "dano": false}
var ascended := false         # os unicos soltos pelo menu saem na versao do Ato 2


func setup(owner: Node, window: DebugMenu) -> void:
	main = owner
	menu = window
	menu.status = _status
	var b := DebugMenu.button
	menu.add_tab("Herói", [
		b.call("Nível +1", func(): _level(main.hero.level + 1)),
		b.call("Nível +5", func(): _level(main.hero.level + 5)),
		b.call("Nível +10", func(): _level(main.hero.level + 10)),
		b.call("Nível −1", func(): _level(main.hero.level - 1)),
		b.call("Nível −5", func(): _level(main.hero.level - 5)),
		b.call("Nível −10", func(): _level(main.hero.level - 10)),
		b.call("Nível 1", func(): _level(1)),
		b.call("Nível 20", func(): _level(20)),
		b.call("Nível 60 (máximo)", func(): _level(Hero.MAX_LEVEL)),
		b.call("+1000 de XP", func(): _xp(1000)),
		b.call("+10 pontos", func(): _points(10)),
		b.call("Zerar pontos gastos", _reset_skills),
		b.call("Aprender tudo", _learn_all),
		b.call("Curar vida e mana", _heal),
		b.call("Zerar recargas", _cooldowns),
		b.call("Modo deus", func(): _flip("deus"), func(): return cheats.deus),
		b.call("Mana infinita", func(): _flip("mana"), func(): return cheats.mana),
		b.call("Velocidade x2", func(): _flip("rapido"), func(): return cheats.rapido),
		b.call("Mostrar atalhos na tela", func(): main.hud.visible = not main.hud.visible, func(): return main.hud.visible),
	])
	if MapEditor.allowed():
		menu.tabs[-1].items.append(b.call("Editar a vila (F4)", func(): main.edit_village()))
	var items: Array = [
		b.call("+100 de ouro", func(): _gold(100)),
		b.call("+1000 de ouro", func(): _gold(1000)),
		b.call("+10000 de ouro", func(): _gold(10000)),
		b.call("+5 pergaminhos", func(): _scrolls(5)),
		b.call("Zerar ouro", func(): _gold(-main.inventory.gold)),
		b.call("Forja: +500 pó, +10 núcleos, +5000 ouro", _forge_stock),
		b.call("Engaste: +9 fragmentos e 5 orbes", _socket_stock),
		b.call("1 de cada consumível", _consumables),
		b.call("Soltar 8 itens", func(): _loose(8)),
		b.call("Item comum", func(): _drop("comum")),
		b.call("Item mágico", func(): _drop("magico")),
		b.call("Item raro", func(): _drop("raro")),
		b.call("Peça de conjunto", func(): _drop("conjunto")),
		b.call("Item único", func(): _drop("unico")),
		b.call("Amostra de raridades", func(): main.drop_showcase(); menu.say("Amostra no chão")),
		b.call("Únicos que mudam habilidades", func(): main.drop_uniques(); menu.say("Únicos no chão")),
		b.call("Gemas (uma de cada)", _gems),
		b.call("Runas (todas)", _runes),
		b.call("5 orbes corrompidos", func(): main.drop_near_player(Items.make_orb(5)); menu.say("Orbes no chão")),
		b.call("10 Orbes do Destino", _fate_orbs),
		b.call("10 Orbes do Selo", _seal_orbs),
		b.call("10 Orbes da Criação", _add_orbs),
		b.call("10 Essências de Ascensão", _essences),
		b.call("Ascender todas as ativas", _ascend_all),
		b.call("Desfazer ascensões", _unascend),
		b.call("Gema perfeita",func(): main.drop_near_player(Items.make_gem(Items.gem_ids().pick_random(), 2)); menu.say("Gema perfeita no chão")),
		b.call("Gema divina", func(): main.drop_near_player(Items.make_gem(Items.gem_ids().pick_random(), 3)); menu.say("Gema divina no chão")),
		b.call("9 rubis lascados na aba", func(): for i in 9: main.inventory.store_stone(Items.make_gem("rubi", 0)); menu.say("Aba de pedras: +9 rubis lascados")),
		b.call("Relíquias: 5 divinas no chão", _divine_relics),
		b.call("Relíquias: +3 de cada na aba do baú", _relic_stock),
		b.call("Esvaziar o chão", _clear_ground),
		b.call("Largar a arma", func(): main._drop_weapon(); menu.say("Arma largada")),
		b.call("Raro nível 6 (ato 1)", func(): _rare(6, 1)),
		b.call("Raro nível 18 (ato 2)", func(): _rare(18, 2)),
		b.call("Raro nível 30 (ato 3)", func(): _rare(30, 3)),
	]
	menu.add_tab("Itens", items)
	# Tudo o que veste o boneco por inteiro: os conjuntos, as bases e os unicos de cada chefe.
	var sets: Array = []
	for set_id: String in Items.SETS:
		sets.append(b.call("Set " + Items.SETS[set_id].name, func(): _full_set(set_id)))
	for material: String in Items.MATERIAL_ORDER:
		sets.append(b.call("Base " + BASE_NAMES[material], func(): _base_set(material)))
		sets.append(b.call("Escudo " + BASE_NAMES[material], func(): _base_set(material, "es")))
	for dg: String in Campaign.DUNGEONS.slice(0, Campaign.PER_ACT):
		sets.append(b.call("Únicos de " + Campaign.ASPECTS[dg][0], func(): _boss_set(dg)))
	menu.add_tab("Sets", sets)
	# Cada unico do catalogo no seu botao.
	var uniques: Array = [
		b.call("Todos os únicos", _all_uniques),
		b.call("Ascendido", _flip_ascended, func(): return ascended),
	]
	# Em ordem alfabetica; o "É" conta como "E", senao a Egide iria para depois do Z.
	var order: Array = range(Items.UNIQUES.size()).filter(Items.unique_ready)
	order.sort_custom(func(x, y): return Items.UNIQUES[x][0].replace("É", "E").naturalnocasecmp_to(Items.UNIQUES[y][0].replace("É", "E")) < 0)
	for i: int in order:
		uniques.append(b.call(Items.UNIQUES[i][0], func(): _unique(i)))
	menu.add_tab("Únicos", uniques)
	# Uma aba de viagem por ato (dez mapas e as dez cavernas): numa so nao cabe no painel.
	for act in range(1, Campaign.ACTS + 1):
		var maps: Array = Campaign.maps_of(act)
		var places: Array = []
		for id: String in maps + maps.map(func(m): return Campaign.AREAS[m].dg):
			places.append(b.call("Ir: " + Campaign.name_of(id), func(): _go(id)))
		menu.add_tab("Ato %d" % act, places)
	menu.add_tab("Mundo", [
		b.call("Ir: Vila", func(): _go("vila")),
		b.call("Abrir o Chefe Mundial agora (online)", func():
			if not Net.online():
				menu.say("O Chefe Mundial só existe jogando online")
				return
			Net.boss_force()
			menu.say("Pedido ao servidor: o portal abre na vila")),
		b.call("Despertar waypoints", _wake_all),
		b.call("Liberar dificuldades", func(): main.journey.unlocked = Progress.DIFFICULTIES.size() - 1; menu.say("Dificuldades liberadas: escolha no Monumento da vila")),
		b.call("Derrotar todos os chefes", _bosses),
		b.call("Sortear este mapa de novo", _reroll),
		b.call("Missão seguinte", func(): _quest(1)),
		b.call("Missão anterior", func(): _quest(-1)),
		b.call("Reiniciar a jornada", _restart_journey),
	])
	menu.add_tab("Combate", [
		b.call("Matar todos os bichos", _kill_all),
		b.call("Simular ataque", func(): main.simulate_hit(); menu.say("Ataque simulado")),
		b.call("Morrer / reviver", func(): main.toggle_death(); menu.say("Morrer / reviver")),
		b.call("Dano enorme", func(): _flip("dano"), func(): return cheats.dano),
		b.call("Modo deus", func(): _flip("deus"), func(): return cheats.deus),
		b.call("Portal grátis (B)", _free_portal),
		b.call("Nova partida (apaga a jornada)", _new_game),
	])


# ------------------------------------------------------------------------ estado

func _status() -> Array:
	var hero: Hero = main.hero
	var monsters: int = main.bestiary.monsters.size()
	var quest: String = "—" if main.journey.finished() else Campaign.QUESTS[main.journey.quest].name
	return [
		"Nível %d    XP %d / %d    Pontos %d    Vida %d / %d    Mana %d / %d" % [hero.level, hero.xp, hero.xp_needed(), hero.points,
				hero.life, hero.max_life(), hero.mana, hero.max_mana()],
		"Ouro %d    Pergaminhos %d    Dano %d    Armadura %d    Escudo %d" % [main.inventory.gold, main.inventory.scrolls, hero.damage(), hero.defense(), hero.max_es()],
		"Lugar: %s    Bichos vivos: %d    Missão: %s" % [Campaign.name_of(main.here()), monsters, quest],
	]


func _flip(key: String) -> void:
	cheats[key] = not cheats[key]
	menu.say("%s: %s" % [key, "ligado" if cheats[key] else "desligado"])


# ------------------------------------------------------------------------- heroi

func _level(target: int) -> void:
	main.hero.set_level(target)
	menu.say("Nível %d" % main.hero.level)


func _xp(amount: int) -> void:
	if main.hero.level >= Hero.MAX_LEVEL:
		menu.say("Já está no nível máximo")
		return
	var rose: bool = main.hero.gain_xp(amount)
	menu.say("+%d de XP%s" % [amount, "  (nível %d)" % main.hero.level if rose else ""])


func _points(amount: int) -> void:
	main.hero.points += amount
	menu.say("Pontos: %d" % main.hero.points)


func _reset_skills() -> void:
	main.hero.reset_skills()
	menu.say("Pontos devolvidos: %d" % main.hero.points)


func _learn_all() -> void:
	main.hero.learn_all()
	menu.say("Habilidades aprendidas")


func _heal() -> void:
	main.hero.life = main.hero.max_life()
	main.hero.mana = main.hero.max_mana()
	main.hero.es = main.hero.max_es()
	menu.say("Vida e mana cheias")


func _cooldowns() -> void:
	main.hero.cooldowns.clear()
	menu.say("Recargas zeradas")


# ------------------------------------------------------------------------- itens

func _gold(amount: int) -> void:
	main.inventory.gold = maxi(main.inventory.gold + amount, 0)
	menu.say("Ouro: %d" % main.inventory.gold)


func _scrolls(amount: int) -> void:
	main.inventory.scrolls += amount
	menu.say("Pergaminhos: %d" % main.inventory.scrolls)


func _forge_stock() -> void:
	main.inventory.dust += 500
	main.inventory.add_cores(10)
	main.inventory.gold += 5000
	menu.say("Material de forja entregue")


func _socket_stock() -> void:
	for stock: Dictionary in [Items.make_shard(9), Items.make_socket_orb(5)]:
		if not main.inventory.add(stock):
			main.drop_near_player(stock)
	menu.say("Fragmentos e Orbes de Engaste entregues")


## Um de cada consumivel do jogo, na mochila (no chao, o que nao couber). Consumivel novo entra aqui.
func _consumables() -> void:
	var all: Array = [Items.make_scroll(1), Items.make_orb(1), Items.make_socket_orb(1), Items.make_shard(1), Items.make_core(1)]
	if Items.fate_ready():
		all.append(Items.make_fate_orb(1))
	if Items.seal_ready():
		all.append(Items.make_seal_orb(1))
	all.append_array([Items.make_exalt_orb(5), Items.make_cleanse_orb(5)])
	for item: Dictionary in all:
		if not main.inventory.add(item):
			main.drop_near_player(item)
	menu.say("%d consumíveis entregues" % all.size())


func _loose(count: int) -> void:
	main.drop_random_loot(main.player.pos, count)
	menu.say("%d itens no chão" % count)


func _drop(quality: String) -> void:
	main.drop_near_player(main._prize(quality, maxi(main.hero.level, 1) + 2))
	menu.say("Item solto: " + quality)


func _rare(level: int, act: int) -> void:
	main.drop_near_player(main._prize("raro", level, "salao", act))
	menu.say("Item raro de nível %d" % level)


func _full_set(set_id: String) -> void:
	var info: Dictionary = Items.SETS[set_id]
	for kind in info.pieces:
		main.drop_near_player(Items.make_set(set_id, kind))
	menu.say("%s: %d peças no chão" % [info.name, info.pieces.size()])


## Armadura inteira de um material, com a arma da classe atual (duas, no ladino).
func _base_set(material: String, guard := "armadura") -> void:
	var kinds: Array = Array(Armor.PIECES) + CLASS_WEAPONS[main.hero.class_id]
	for kind: String in kinds:
		main.drop_near_player(Items.make(kind, material, "comum", 1, 1, guard))
	menu.say("Base %s: %d peças no chão" % [BASE_NAMES[material], kinds.size()])


## Todos os unicos que um chefe solta.
func _boss_set(dg: String) -> void:
	var found := Items.uniques_of(dg)
	for i: int in found:
		main.drop_near_player(Items.make_unique(i, ascended))
	menu.say("Únicos de %s: %d no chão" % [Campaign.ASPECTS[dg][0], found.size()])


func _unique(index: int) -> void:
	main.drop_near_player(Items.make_unique(index, ascended))
	menu.say("%s no chão" % Items.UNIQUES[index][0])


func _all_uniques() -> void:
	var ready: Array = range(Items.UNIQUES.size()).filter(Items.unique_ready)
	for i: int in ready:
		main.drop_near_player(Items.make_unique(i, ascended))
	menu.say("%d únicos no chão" % ready.size())


func _flip_ascended() -> void:
	ascended = not ascended
	menu.say("Únicos do Ato 2 (ascendidos): %s" % ("ligado" if ascended else "desligado"))


func _fate_orbs() -> void:
	if not Items.fate_ready():
		menu.say("Falta o desenho do Orbe do Destino")
		return
	main.drop_near_player(Items.make_fate_orb(10))
	menu.say("Orbes do Destino no chão")


func _seal_orbs() -> void:
	if not Items.seal_ready():
		menu.say("Falta o desenho do Orbe do Selo")
		return
	main.drop_near_player(Items.make_seal_orb(10))
	menu.say("Orbes do Selo no chão")


## O orbe da ascensao (o Mestre Aldo pede para ascender uma habilidade).
func _essences() -> void:
	if not Items.essence_ready():
		menu.say("Falta o desenho da Essência de Ascensão")
		return
	main.drop_near_player(Items.make_essence(10))
	menu.say("Essências de Ascensão no chão")


## Ascende todas as habilidades ativas ja aprendidas, sem gastar nada.
func _ascend_all() -> void:
	var count := 0
	for tree in Skills.CLASSES[main.hero.class_id]:
		for id: String in tree.skills:
			if Ascension.can_ascend(id) and main.hero.level_of(id) > 0 and not main.hero.ascended.has(id):
				main.hero.ascend(id)
				count += 1
	main.hero.asc_quest = ""
	main._save_game()
	menu.say("%d habilidade(s) ascendida(s). Aprenda as ativas antes para ascender mais." % count if count > 0 \
			else "Nenhuma ativa aprendida para ascender")


func _unascend() -> void:
	main.hero.ascended.clear()
	main.hero.asc_quest = ""
	main.hero._asc_dirty = true
	main.class_skills.stop_cyclone()
	main._save_game()
	menu.say("Ascensões desfeitas")


func _add_orbs() -> void:
	main.drop_near_player(Items.make_add_orb(10))
	menu.say("Orbes da Criação no chão")


func _gems() -> void:
	for gem in Items.gem_ids():
		main.drop_near_player(Items.make_gem(gem, randi() % Items.GRADES.size()))
	menu.say("Gemas no chão")


func _divine_relics() -> void:
	for attribute in Items.RELICS:
		main.drop_near_player(Items.make_relic(attribute, Items.DIVINE))
	menu.say("Relíquias divinas no chão")


## Todos os atributos e graus, com 3 iguais para testar tambem o refino.
func _relic_stock() -> void:
	for attribute in Items.RELICS:
		for grade in Items.GRADES.size():
			for i in 3:
				main.inventory.store_stone(Items.make_relic(attribute, grade))
	menu.say("Aba de relíquias: +3 de cada")


func _runes() -> void:
	for rune in Items.RUNES:
		main.drop_near_player(Items.make_rune(rune))
	menu.say("Runas no chão")


func _clear_ground() -> void:
	var count: int = main.loot.drops.size()
	for drop in main.loot.drops.duplicate():
		main.loot.remove(drop)
	menu.say("%d itens apagados do chão" % count)


# ------------------------------------------------------------------------- mundo

func _go(id: String) -> void:
	if main.loading.busy():
		return
	menu.say("Indo para " + Campaign.name_of(id))
	main.travel(id, "inicio" if id == "vila" else "entrada")


func _wake_all() -> void:
	for id in Campaign.ORDER:
		main.journey.waypoints[id] = true
		main.journey.waypoints[id + ":fim"] = true
		if main.dungeon != null and main.journey.loaded == id and main.dungeon.waypoint != Vector3.INF:
			main.world.set_waypoint("campo", main.dungeon.waypoint, true)
			main.world.set_waypoint("campo_fim", main.dungeon.waypoint_end, true)
	for id in Campaign.DUNGEONS:
		main.journey.waypoints[id] = true
		if main.dungeon != null and main.journey.loaded == id:
			main.world.set_waypoint("campo", main.dungeon.waypoint, true)
	menu.say("Todos os waypoints despertos")


func _bosses() -> void:
	for id in Campaign.ORDER:
		main.journey.bosses[Campaign.AREAS[id].dg] = true
	main._mark_map()
	menu.say("Chefes derrotados: os portões estão abertos")


func _reroll() -> void:
	if main.region == "vila":
		menu.say("Na vila não há o que sortear")
		return
	main.travel(main.journey.loaded, "entrada", true)


func _quest(step: int) -> void:
	var journey: Journey = main.journey
	journey.quest = clampi(journey.quest + step, 0, Campaign.QUESTS.size())
	journey.accepted = false
	journey.paused = false
	journey.step = 0
	journey.kills = 0
	menu.say("Missão: " + ("jornada concluída" if journey.finished() else Campaign.QUESTS[journey.quest].name))


func _restart_journey() -> void:
	var journey: Journey = main.journey
	journey.quest = 0
	journey.accepted = false
	journey.paused = false
	journey.step = 0
	journey.kills = 0
	journey.bosses.clear()
	journey.waypoints = {"vila": true}
	menu.say("Jornada reiniciada (os mapas continuam como estão)")


# ----------------------------------------------------------------------- combate

func _kill_all() -> void:
	var count: int = main.bestiary.monsters.size()
	for monster in main.bestiary.monsters.duplicate():
		Monster.relayed = true            # o atalho vale mesmo de fora da barreira
		monster.hurt(999999, main.player.pos)
		Monster.relayed = false
	menu.say("%d bichos mortos" % count)


func _free_portal() -> void:
	main.inventory.scrolls += 1
	main.open_portal()


func _new_game() -> void:
	# Recarrega a cena sem gravar: o arquivo de partida so muda quando a nova partida salvar.
	main.get_tree().reload_current_scene()
