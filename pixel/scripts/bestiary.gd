class_name Bestiary
extends Control
## Povoa a instancia e desenha o nome e a vida de cada bicho. Numa instancia ninguem renasce.

signal player_attacked(damage: int, element: String)
signal boss_died(monster: Monster)
signal monster_died(monster: Monster)
signal monster_scorched(monster: Monster, amount: int)
signal strike_remote(who: Node2D, damage: int, element: String, attacker: String)

var hunters: Array = []          # o heroi daqui e, no co-op, os companheiros no mapa
var puppet := false              # co-op: os monstros sao comandados por outro computador
var link := Callable()           # leva os golpes ate o dono
var crowd := 1                   # jogadores no mapa: aumenta a vida e o drop dos bichos

var last_attacker := ""          # quem bateu por ultimo no heroi

const VIEW_REACH := 22.0           # metros: alem disto o bicho esta fora da tela (zoom menor, tela larga)
const CROWD_SLICES := 3            # o empurra-empurra da multidao e dividido em tantos quadros
const SPREAD := 2.2             # raio em que a horda nasce espalhada

var world: World
var player: Player
var inventory: Inventory
var monsters: Array[Monster] = []
var target: Monster                  # alvo marcado pelo clique

var _hordes: Array = []              # uma lista de companheiros por horda

const BOSS_BAR_REACH := 15.0         # a barra do topo aparece com o chefe a esta distancia
const BossFrames := preload("res://scripts/boss_frames.gd")   # molduras de assets/ui/chefes/
const BOSS_FRAME_SCALE := 1.4
const BOSS_BAR_ROWS := 12.0          # altura do vao da vida, em pixels do desenho (o original tem 24)
const SKULLS := ["normal", "dificil", "pesadelo", "calvario", "inferno"]   # na ordem de Progress.DIFFICULTIES


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hunters.is_empty():
		hunters.append(player)


## Poe os grupos sorteados da instancia. Quem ja morreu nela nao volta.
func populate(dungeon: Dungeon) -> void:
	var slot := 0
	for i in dungeon.packs.size():
		var pack: Dictionary = dungeon.packs[i]
		_hordes.append([])
		var total := 0
		for kind in pack.kinds:
			total += pack.kinds[kind]
		var k := 0
		for kind in pack.kinds:
			for n in pack.kinds[kind]:
				# Espalha em espiral, para ninguem nascer em cima do outro.
				var angle := k * 2.4
				var reach := SPREAD * sqrt((k + 0.5) / total)
				if not dungeon.dead.has(slot):
					var champion: bool = kind == pack.leader and n == 0
					# O chefe e o primeiro do tipo dele no grupo.
					var title: String = pack.boss if kind == dungeon.spec.get("boss", [""])[0] and n == 0 else ""
					var powers: Array = _roll_powers(dungeon.seed_value, slot) if champion and title == "" else []
					_spawn(kind, pack.at + Vector3(cos(angle), 0, sin(angle)) * reach, champion, i, title, powers).slot = slot
				k += 1
				slot += 1


## Bichos que surgem no meio do jogo (missoes), ja furiosos. `who`: {"slot", "kind", "at", "champion", "nick"}.
## O numero de cada um vem de quem chama, igual no computador de todo o grupo; os mortos e os ja de pe ficam de fora.
func ambush(who: Array) -> void:
	_hordes.append([])
	var horde := _hordes.size() - 1
	for entry in who:
		if world.dungeon.dead.has(entry.slot) or by_slot(entry.slot) != null:
			continue
		var champion: bool = entry.get("champion", false)
		var nick: String = entry.get("nick", "")
		var powers: Array = _roll_powers(world.dungeon.seed_value, entry.slot, 1 if nick != "" else 0) if champion else []
		var monster := _spawn(entry.kind, entry.at, champion, horde, "", powers, nick)
		monster.slot = entry.slot
		monster.rouse()


## Tira todos os bichos (e corpos) antes de trocar de instancia.
func clear() -> void:
	for node in world.stage.get_children():
		if node is Monster:
			node.queue_free()
	monsters.clear()
	_hordes.clear()
	target = null


## Os poderes saem do sorteio do mapa e do numero do bicho: iguais para o grupo todo, sem precisar avisar.
func _roll_powers(seed_value: int, slot: int, extra := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, slot])
	var left: Array = Monster.POWERS.keys()
	var chosen: Array = []
	for i in int(Progress.mode().powers) + extra:
		chosen.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return chosen


func _spawn(kind: String, at: Vector3, champion: bool, horde: int, title := "", powers: Array = [], nick := "") -> Monster:
	var monster := Monster.new()
	monster.nick = nick
	monster.powers = powers
	monster.kind = kind
	monster.title = title
	monster.champion = champion
	monster.level = Progress.level_at(at)
	monster.horde = _hordes[horde]
	monster.horde_id = horde
	monster.world = world
	monster.home = world.free_spot(at)
	monster.quarry = player
	monster.hunters = hunters
	monster.puppet = puppet
	monster.crowd = crowd
	monster.link = func(who, what, args): link.call(who, what, args)
	monster.attacked.connect(func(damage, element, who):
		if who == player:
			last_attacker = monster.info.name
			player_attacked.emit(damage, element)
		else:
			strike_remote.emit(who, damage, element, monster.info.name))
	monster.died.connect(_on_died)
	monster.scorched.connect(func(who, amount): monster_scorched.emit(who, amount))
	world.stage.add_child(monster)
	monsters.append(monster)
	_hordes[horde].append(monster)
	return monster


func _on_died(monster: Monster) -> void:
	monsters.erase(monster)
	_hordes[monster.horde_id].erase(monster)
	if world.dungeon != null and monster.slot >= 0:
		world.dungeon.dead[monster.slot] = true
	monster_died.emit(monster)
	if monster.title != "":
		boss_died.emit(monster)


func set_puppet(on: bool) -> void:
	puppet = on
	for monster in monsters:
		monster.puppet = on


func set_crowd(players: int) -> void:
	crowd = players
	for monster in monsters:
		monster.set_crowd(players)


func by_slot(slot: int) -> Monster:
	for monster in monsters:
		if monster.slot == slot:
			return monster
	return null


## Some com quem o grupo ja matou, sem dar premio.
func bury(slots: Array) -> void:
	for monster in monsters.duplicate():
		if not monster.slot in slots:
			continue
		monsters.erase(monster)
		_hordes[monster.horde_id].erase(monster)
		world.dungeon.dead[monster.slot] = true
		if target == monster:
			target = null
		monster.queue_free()
	for slot in slots:
		if world.dungeon != null:
			world.dungeon.dead[slot] = true


## Onde um ponto do mundo aparece na tela.
func on_screen(point: Vector3) -> Vector2:
	return get_viewport().get_canvas_transform() * Iso.to_screen(point)


## Bicho sob o ponteiro, ou null.
func at_screen(point: Vector2) -> Monster:
	var found: Monster = null
	var zoom := get_viewport().get_canvas_transform().get_scale().x
	var best := 18.0 * zoom
	for monster in monsters:
		if not _in_view(monster):
			continue
		var height: float = monster.info.height
		for level in [0.25, 0.6]:
			var distance := on_screen(monster.pos + Vector3.UP * height * level).distance_to(point)
			if distance < best:
				best = distance
				found = monster
	return found


## Perto o bastante do heroi para aparecer na tela (com folga).
func _in_view(monster: Monster) -> bool:
	return absf(monster.pos.x - player.pos.x) < VIEW_REACH and absf(monster.pos.z - player.pos.z) < VIEW_REACH


## Bichos ate `reach` metros do ponto (contando o tamanho deles).
func within(center: Vector3, reach: float) -> Array:
	return monsters.filter(func(m): return Iso.flat(m.pos, center) <= reach + m.info.radius)


## Primeiro bicho no caminho de um disparo, e a que distancia. [] se nao houver.
func along(origin: Vector3, direction: Vector3, length: float) -> Array:
	var found := []
	for monster in monsters:
		var to := monster.pos - origin
		to.y = 0
		var ahead := to.dot(direction)
		if ahead > 0.0 and ahead < length and (to - direction * ahead).length() < monster.info.radius + 0.25:
			length = ahead
			found = [monster, ahead]
	return found


var _slice := 0


func _process(delta: float) -> void:
	# Eles nao se amontoam nem entram dentro do heroi.
	var near: Array = []
	if not puppet:
		var center := player.pos
		for m: Monster in monsters:
			if absf(m.pos.x - center.x) < Monster.SLEEP and absf(m.pos.z - center.z) < Monster.SLEEP:
				near.append(m)
	# Cada quadro cuida de uma fatia dos pares (com o passo proporcionalmente maior): com cem bichos
	# juntos eram milhares de contas por quadro.
	_slice = (_slice + 1) % CROWD_SLICES
	var count := near.size()
	for i in range(_slice, count, CROWD_SLICES):
		var a: Monster = near[i]
		var at := a.pos
		for j in range(i + 1, count):
			var b: Monster = near[j]
			if absf(at.x - b.pos.x) > 1.8 or absf(at.z - b.pos.z) > 1.8:
				continue
			_separate(a, b.pos, a.info.radius + b.info.radius, delta * CROWD_SLICES, b)
	for a: Monster in near:
		if absf(a.pos.x - player.pos.x) < 2.0 and absf(a.pos.z - player.pos.z) < 2.0:
			_separate(a, player.pos, a.info.radius + 0.35, delta)
	for monster in monsters:
		if monster.life < monster.info.life:
			monster.update_trail(delta)
	queue_redraw()


func _separate(monster: Monster, other: Vector3, gap: float, delta: float, partner: Monster = null) -> void:
	var apart := monster.pos - other
	apart.y = 0
	var overlap := gap - apart.length()
	if overlap <= 0.0:
		return
	var push := (apart.normalized() if apart.length() > 0.01 else Vector3.RIGHT) * minf(overlap, 3.0 * delta)
	if partner:
		monster.shift(push * 0.5)
		partner.shift(-push * 0.5)
	else:
		monster.shift(push)


## A barra de vida de um heroi (o daqui ou um companheiro), centrada em `at`.
static func life_bar(on: CanvasItem, at: Vector2, share: float) -> void:
	var bar := Rect2((at - Vector2(23, 0)).round(), Vector2(46, 5))
	on.draw_rect(bar.grow(2), Color(0, 0, 0, 0.85))
	var color := Color(0.3, 0.85, 0.3) if share > 0.5 else (Color(0.95, 0.72, 0.2) if share > 0.25 else Color(0.9, 0.18, 0.12))
	on.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(share, 0.0, 1.0), bar.size.y)), color)


# Guarda a moldura e a caveira: carregadas so numa variavel local do desenho, eram descartadas antes
# de a tela ser pintada e a barra virava um retangulo branco.
var _boss_art := {}


func _kept(path: String) -> Texture2D:
	if not _boss_art.has(path):
		_boss_art[path] = load(path)
	return _boss_art[path]


## A vida do chefe, grande, no alto da tela.
func _draw_boss_bar(font: Font) -> void:
	var boss: Monster = null
	var nearest := BOSS_BAR_REACH
	for monster in monsters:
		if monster.info.get("boss", false) and Iso.flat(monster.pos, player.pos) < nearest:
			nearest = Iso.flat(monster.pos, player.pos)
			boss = monster
	if boss == null:
		return
	var share := clampf(boss.life / boss.info.life, 0.0, 1.0)
	var view := get_viewport_rect().size
	# Cada chefe tem a sua moldura; a vida enche o vao dela.
	var id := _frame_of(boss.info.name)
	var art := _kept("res://assets/ui/chefes/%s.png" % id)
	var slot: Rect2 = BossFrames.SLOTS[id]
	var size_art := Vector2(art.get_width(), art.get_height() - slot.size.y + BOSS_BAR_ROWS)
	var frame := Rect2(Vector2((view.x - size_art.x * BOSS_FRAME_SCALE) * 0.5, 42).floor(), size_art * BOSS_FRAME_SCALE)
	var bar := Rect2(frame.position + slot.position * BOSS_FRAME_SCALE, Vector2(slot.size.x, BOSS_BAR_ROWS) * BOSS_FRAME_SCALE)
	if inventory.covers(frame):
		return
	var width := bar.size.x
	var back := bar.grow(3)           # por baixo da moldura, para nao sobrar fresta
	draw_rect(back, Color(0.065, 0.048, 0.04, 0.95))
	draw_rect(Rect2(back.position, Vector2(back.size.x * boss.trail, back.size.y)), Color.WHITE)
	draw_rect(Rect2(back.position, Vector2(back.size.x * share, back.size.y)), Color(0.9, 0.3, 0.08) if boss.enraged() else Color(0.72, 0.09, 0.07))
	draw_rect(Rect2(bar.position + Vector2(width * 0.5 - 1, 0), Vector2(2, bar.size.y)), Color(0, 0, 0, 0.6))
	# A moldura em tres fatias: so a do meio (o vao) e achatada; em cima e embaixo ficam como no desenho.
	var y := frame.position.y
	for slice in [[0.0, slot.position.y, slot.position.y], [slot.position.y, slot.size.y, BOSS_BAR_ROWS],
			[slot.end.y, art.get_height() - slot.end.y, art.get_height() - slot.end.y]]:
		var tall: float = slice[2] * BOSS_FRAME_SCALE
		draw_texture_rect_region(art, Rect2(frame.position.x, y, frame.size.x, tall), Rect2(0, slice[0], art.get_width(), slice[1]))
		y += tall
	_boss_text(font, Vector2(view.x * 0.5, bar.get_center().y + 5), "%d / %d" % [ceili(boss.life), int(boss.info.life)], 13, Color.WHITE)
	# Em cima: o nome na cor da dificuldade, entre duas caveiras dela.
	var title := "%s  ·  Nv %d  ·  %s%s" % [boss.info.name, boss.level, Progress.mode().name, "  ·  ENFURECIDO" if boss.enraged() else ""]
	_boss_text(font, Vector2(view.x * 0.5, 30), title, 20, Progress.mode().color)
	var skull := _kept("res://assets/ui/dificuldade/caveira_%s.png" % SKULLS[Progress.difficulty])
	var size := skull.get_size() * (38.0 / skull.get_height())
	var reach := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5 + 10.0
	for left in [view.x * 0.5 - reach - size.x, view.x * 0.5 + reach]:
		draw_texture_rect(skull, Rect2(Vector2(left, 23.0 - size.y * 0.5).round(), size), false)


## A moldura do chefe e a da DG dele (os nomes dos desenhos sao os ids das DGs).
func _frame_of(boss_name: String) -> String:
	if Campaign.AREAS.mundial.boss[1] == boss_name:
		return "catedral"           # o Chefe Mundial usa a moldura dourada do ultimo chefe
	for id in BossFrames.SLOTS:
		if Campaign.AREAS[id].boss[1] == boss_name:
			return id
	return "cripta"


func _boss_text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_draw_boss_bar(font)
	var hovered := at_screen(get_viewport().get_mouse_position())
	for monster in monsters:
		if not _in_view(monster):
			continue
		var marked := monster == hovered or monster == target or monster.nick != ""
		# Apontado ou marcado sempre mostra o nome; a barra segue a configuracao.
		var barred := Options.shows_life("vida_monstros", monster.life < monster.info.life)
		if not marked and not barred:
			continue
		var at := on_screen(monster.pos + Vector3.UP * (monster.info.height + 0.15)).round()
		var width := 78.0 if marked else 54.0
		var bar := Rect2(at - Vector2(width * 0.5, 0), Vector2(width, 6))
		if inventory.covers(bar.grow(14)):
			continue
		if Options.read("vida_monstros") != "nunca":
			draw_rect(bar.grow(2), Color(0, 0, 0, 0.85))
			draw_rect(Rect2(bar.position, Vector2(width * monster.trail, bar.size.y)), Color.WHITE)
			draw_rect(Rect2(bar.position, Vector2(width * monster.life / monster.info.life, bar.size.y)), Color(0.78, 0.12, 0.08))
		if not monster.powers.is_empty():
			# Os poderes do elite ficam a vista, embaixo da barra.
			var names := monster.power_names()
			var under := Vector2(at.x - font.get_string_size(names, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, bar.end.y + 14)
			draw_string_outline(font, under, names, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
			draw_string(font, under, names, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.65, 0.85, 1.0))
		if marked:
			var text := "%s  ·  Nv %d" % [monster.info.name, monster.level]
			var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			var place := at - Vector2(size.x * 0.5, 7)
			draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color.BLACK)
			draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.8, 0.3) if monster.champion or monster.info.get("boss", false) else Color(0.96, 0.9, 0.78))
