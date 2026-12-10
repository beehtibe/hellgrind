class_name Hero
extends RefCounted
## Atributos do personagem: nivel, habilidades e o que esta equipado.

const BASE_LIFE := 100
const BASE_MANA := 100
const BASE_DAMAGE := 3
const MANA_REGEN := 6.0
const RESIST_CAP := 75
const HOSTILE_PENALTY := 2.0    # % de dano a mais por ponto de resistencia que falta no lugar
const MAX_LEVEL := 60
const BAR_SLOTS := 6
const DUAL_HASTE := 0.15
const ES_DELAY := 3.0           # segundos sem apanhar para o escudo de energia voltar a carregar
const ES_RECHARGE := 0.25       # parte do escudo que volta por segundo

# Quanto cada ponto de atributo da (as porcentagens estao em %).
const STR_MELEE := 0.5          # Forca: dano fisico corpo a corpo
const AGI_SPEED := 0.25         # Agilidade: velocidade de ataque
const AGI_DODGE := 0.15         # Agilidade: chance de esquiva
const DEX_CAST := 0.25          # Destreza: velocidade de conjuracao
const DEX_RANGED := 0.5         # Destreza: dano a distancia (arco e adagas arremessadas)
const DEX_MOVE := 0.1           # Destreza: velocidade de movimento
const VIT_LIFE := 2             # Vitalidade: vida
const VIT_ARMOR := 1            # Vitalidade: armadura
const VIT_RESIST := 0.1         # Vitalidade: todas as resistencias
const INT_MAGIC := 0.5          # Inteligencia: dano magico
const INT_MANA := 1.5           # Inteligencia: mana
const INT_ES := 0.2             # Inteligencia: escudo de energia
const INT_FIND := 0.2           # Inteligencia: chance de achar itens
const CRIT_BASE := 1.5          # quanto um critico multiplica antes dos bonus
const CRIT_CAP := 50.0
const DODGE_CAP := 40.0

var inventory: Inventory
## Classe do proximo personagem (a tela de inicio escolhe; uma partida salva troca por a dela).
static var next_class := "paladino"

var class_id := next_class
var level := 1
var xp := 0
var life := float(BASE_LIFE)
var mana := float(BASE_MANA)
var es := 0.0                    # escudo de energia: apanha antes da vida
var es_wait := 0.0               # quanto falta para ele voltar a carregar
## Pontos extras do nivel 1: o jogador escolhe as habilidades iniciais (antes vinham duas prontas).
const FREE_POINTS := 2
var points := 1 + FREE_POINTS
var levels := {}
var bar: Array[String] = ["", "", "", "", "", ""]
const FLASK_MAX := 3            # cargas de cada frasco
const FLASK_HEAL := 0.45        # parte da vida / mana que um frasco devolve
const FLASK_COOLDOWN := 5.0
var flasks := {"vida": FLASK_MAX, "mana": FLASK_MAX}
var flask_wait := {"vida": 0.0, "mana": 0.0}
var mouse := {"esq": "mover", "dir": ""}   # o que cada botao do mouse faz: "mover", "atacar" ou uma habilidade
var cooldowns := {}              # habilidade -> segundos que faltam
var shield_left := 0.0           # tempo restante do Escudo Sagrado
var venom_left := 0.0            # tempo restante das lâminas envenenadas (ladino)
var vanish_left := 0.0           # invulnerável logo após o Passo Sombrio
var in_smoke := false            # dentro da nuvem da Bomba de Fumaça
var shield_power := 0.3          # parte do dano que a redoma atual bloqueia
var shield_id := "escudo"        # qual habilidade levantou a redoma
var venom_id := "veneno"         # qual habilidade envenenou os golpes
var haste_left := 0.0            # tempo restante da Adrenalina
var cry_left := 0.0              # tempo restante da corrida do Grito de Guerra
var aura_on := false             # Nova Arcana ligada (mago)
var hostility := 0               # resistencia que o lugar atual pede (Campaign.resist_need)
var rally_left := 0.0            # perto do Estandarte de Guerra: dano a mais
var rally_power := 0.0
var cyclone_on := false          # Ciclone de Flechas ascendido e ligado
## Ascensao (Ascension): habilidade -> degraus comprados (0 a 6); a missao em andamento no Mestre Aldo.
var ascended := {}
var asc_quest := ""
var _asc_powers := {}
var _asc_dirty := true


func _init() -> void:
	start_over()


## Comeca sem habilidades: o jogador distribui os pontos do nivel 1 como quiser.
func start_over() -> void:
	levels = {}
	bar.fill("")
	default_mouse()


func default_mouse() -> void:
	mouse = {"esq": "mover", "dir": "atacar"}


# ------------------------------------------------------------------- atributos

func max_life() -> float:
	var gear := inventory.totals()
	var flat: float = BASE_LIFE + 4 * (level - 1) + gear.life + VIT_LIFE * gear.vitalidade + 12 * level_of("vigor") + 20 * level_of("avatar") + 15 * level_of("sombra") + 12 * level_of("vigor_c") + 15 * level_of("mestre_c")
	return roundf(flat * (1.0 + gear.life_pct / 100.0))


func max_mana() -> float:
	var gear := inventory.totals()
	var flat: float = BASE_MANA + 2 * (level - 1) + gear.mana + INT_MANA * gear.inteligencia + 10 * level_of("devocao") + 10 * level_of("foco") + 10 * level_of("intelecto") + 10 * level_of("arquimago")
	return roundf(flat * (1.0 + gear.mana_pct / 100.0))


func max_es() -> float:
	var gear := inventory.totals()
	return roundf(gear.es * (1.0 + INT_ES * gear.inteligencia / 100.0))


func mana_regen() -> float:
	return MANA_REGEN + inventory.totals().regen_mana + level_of("fervor") + level_of("reflexos") + level_of("folego") + level_of("meditacao")


func life_regen() -> float:
	return inventory.totals().regen_vida + 0.6 * level_of("bencao") + 0.5 * level_of("instinto") + 0.5 * level_of("selvagem")


## Dano da arma e dos itens; `magic` soma os bonus magicos, senao os fisicos. A Inteligencia aumenta o
## magico; o fisico cresce com Destreza no arco e com Forca no corpo a corpo.
func damage(magic := false) -> int:
	var gear := inventory.totals()
	var kind := "mag" if magic else "fis"
	var attribute: float
	if magic:
		attribute = INT_MAGIC * gear.inteligencia
	elif inventory.equipped.get("arma", {}).get("kind", "") == "arco":
		attribute = DEX_RANGED * gear.destreza
	else:
		attribute = STR_MELEE * gear.forca
	var bonus: float = 1.0 + (gear.dano_pct + gear[kind + "_pct"] + attribute) / 100.0 + (rally_power if rally_left > 0.0 else 0.0)
	for id: String in Skills.DAMAGE_BONUS:
		bonus += Skills.DAMAGE_BONUS[id] * level_of(id)
	return roundi((BASE_DAMAGE + gear.damage + gear[kind]) * bonus)


## Uma espada em cada mao.
func dual() -> bool:
	return inventory.equipped.has("arma") and inventory.equipped.has("arma2")


func attack_speed() -> float:
	var gear := inventory.totals()
	return 1.0 + (gear.velocidade + AGI_SPEED * gear.agilidade) / 100.0 + 0.04 * level_of("ligeireza") + (DUAL_HASTE if dual() else 0.0) + (0.35 if haste_left > 0.0 else 0.0)


## Velocidade das habilidades magicas e do ataque com cajado.
func cast_speed() -> float:
	var gear := inventory.totals()
	return 1.0 + (gear.conjuracao + DEX_CAST * gear.destreza) / 100.0 + (0.35 if haste_left > 0.0 else 0.0)


func move_factor() -> float:
	var gear := inventory.totals()
	return 1.0 + (gear.movimento + DEX_MOVE * gear.destreza) / 100.0 + 0.02 * level_of("agilidade") + 0.02 * level_of("pesleves") + (0.25 if haste_left > 0.0 else 0.0) + (Skills.cry_speed(level_of("grito")) / 100.0 if cry_left > 0.0 else 0.0)


## Parte do dano causado que volta como vida.
func life_steal() -> float:
	return inventory.totals().roubo / 100.0 + 0.006 * level_of("sede")


## Sorte para achar itens, em %.
func find_bonus() -> int:
	var gear := inventory.totals()
	return roundi(gear.achado + INT_FIND * gear.inteligencia)


## Chance de um golpe sair critico, de 0 a 1. Vem so dos afixos das armas.
func crit_chance() -> float:
	return minf(inventory.totals().critico, CRIT_CAP) / 100.0


func crit_multiplier() -> float:
	return CRIT_BASE + inventory.totals().critico_dano / 100.0


## Chance de escapar de um ataque, de 0 a 1.
func dodge_chance() -> float:
	return minf(AGI_DODGE * inventory.totals().agilidade, DODGE_CAP) / 100.0


func defense() -> int:
	var gear := inventory.totals()
	return gear.defense + VIT_ARMOR * gear.vitalidade + 6 * level_of("pele") + 6 * level_of("couro")


func physical_reduction() -> float:
	var value := float(defense())
	return value / (value + 120.0)


## Resistencia somada, antes do limite.
func resist_total(element: String) -> int:
	var gear := inventory.totals()
	return gear.res.get(element, 0) + roundi(VIT_RESIST * gear.vitalidade) + 3 * level_of("egide") + 2 * level_of("avatar") + 2 * level_of("sombra") + 2 * level_of("mestre_c") + 3 * level_of("gelida")


func resistance(element: String) -> int:
	return mini(resist_total(element), RESIST_CAP)


## Quanto o dano de um elemento cresce por faltar resistencia no lugar (0.4 = +40%). Fisico nao conta.
func exposure(element: String) -> float:
	if element == "fisico":
		return 0.0
	return maxi(hostility - resistance(element), 0) * HOSTILE_PENALTY / 100.0


## Aplica um ataque e devolve o dano que realmente entrou (0 = escapou).
## Os golpes anunciados dos chefes nao dao para esquivar na sorte (`dodgeable` = false).
func suffer(raw: int, element: String, dodgeable := true) -> int:
	var reduction := physical_reduction() if element == "fisico" else resistance(element) / 100.0
	if vanish_left > 0.0 or (dodgeable and randf() < dodge_chance()):
		return 0
	var blocked := 0.0
	if shield_left > 0.0:
		blocked = shield_power
	if in_smoke:
		blocked = maxf(blocked, Skills.smoke_block(maxi(level_of("fumaca"), 1)))
	var taken := maxi(roundi(raw * (1.0 - reduction) * (1.0 - blocked) * (1.0 + exposure(element))), 1)
	es_wait = ES_DELAY
	var absorbed := minf(es, taken)
	es -= absorbed
	life = maxf(life - (taken - absorbed), 0.0)
	return taken


# ----------------------------------------------------- poderes dos itens unicos

## Soma de um poder entre os itens vestidos (0 = ninguem da).
func power(key: String) -> float:
	if _asc_dirty:
		_build_ascension()
	return float(inventory.totals().powers.get(key, 0)) + float(_asc_powers.get(key, 0))


# ----------------------------------------------------------------- ascensao

## Soma o que a ascensao de cada habilidade da (base e degraus comprados).
func _build_ascension() -> void:
	_asc_dirty = false
	_asc_powers = {}
	for id: String in ascended:
		var base: Dictionary = Ascension.base_of(id)[1]
		for key: String in base:
			_asc_powers[key] = _asc_powers.get(key, 0) + base[key]
		var nodes := Ascension.nodes_of(id)
		for i in mini(int(ascended[id]), nodes.size()):
			_asc_powers[nodes[i][0]] = _asc_powers.get(nodes[i][0], 0) + nodes[i][1]


func asc_points_total() -> int:
	return Ascension.points_at(level)


func asc_points_spent() -> int:
	var total := 0
	for id in ascended:
		total += int(ascended[id])
	return total


func asc_points() -> int:
	return maxi(asc_points_total() - asc_points_spent(), 0)


## Vazio se o proximo degrau da habilidade pode ser comprado; senao, o motivo.
func asc_lock(id: String) -> String:
	if not ascended.has(id):
		return "Habilidade não ascendida"
	var step := int(ascended[id])
	if step >= Ascension.TIERS.size():
		return "Ascensão completa"
	if level < Ascension.TIERS[step]:
		return "Requer nível %d" % Ascension.TIERS[step]
	if asc_points() <= 0:
		return "Sem pontos de ascensão"
	return ""


func asc_buy(id: String) -> bool:
	if asc_lock(id) != "":
		return false
	ascended[id] = int(ascended[id]) + 1
	_asc_dirty = true
	return true


func ascend(id: String) -> void:
	if not ascended.has(id):
		ascended[id] = 0
	_asc_dirty = true


## Devolve os pontos dos degraus (as habilidades continuam ascendidas).
func asc_reset() -> void:
	for id in ascended:
		ascended[id] = 0
	_asc_dirty = true


## 1.0 mais o bonus em % de um poder.
func boost(key: String) -> float:
	return 1.0 + power(key) / 100.0


func cooldown(id: String) -> float:
	return Skills.cooldown(id) * (1.0 - minf(power(id + "_recarga"), 80.0) / 100.0)


# ----------------------------------------------------------------------- nivel

func xp_needed() -> int:
	return xp_for(level)


static func xp_for(at_level: int) -> int:
	# calibrado para o nivel acompanhar o lugar: cerca de 3 ao chegar na primeira caverna e 18 no fim do Ato 1
	return roundi(170.0 * pow(at_level, 1.7))


## Soma experiencia. true = subiu de nivel.
func gain_xp(amount: int) -> bool:
	var rose := false
	xp += amount
	while level < MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		level_up()
		rose = true
	return rose


func level_up() -> void:
	if level >= MAX_LEVEL:
		return
	level += 1
	points += 1
	life = max_life()
	mana = max_mana()
	es = max_es()


# ----------------------------------------------------------------- habilidades

## Nivel da habilidade, com o bonus dos itens (+N em todas, so nas ja aprendidas).
func level_of(id: String) -> int:
	var own: int = levels.get(id, 0)
	if own > 0 and inventory != null:
		return own + int(inventory.totals().get("habilidades", 0))
	return own


## Vazio se a habilidade esta liberada; senao, o motivo do bloqueio.
func lock_reason(id: String) -> String:
	if level < Skills.required_level(id):
		return "Requer nível %d" % Skills.required_level(id)
	var need: String = Skills.INFO[id].need
	if need != "" and level_of(need) == 0:
		return "Requer " + Skills.INFO[need].name
	return ""


func can_upgrade(id: String) -> bool:
	return points > 0 and Skills.INFO[id].kind != "breve" and levels.get(id, 0) < Skills.MAX_LEVEL and lock_reason(id) == ""


func upgrade(id: String) -> void:
	if can_upgrade(id):
		levels[id] = levels.get(id, 0) + 1
		points -= 1
		if levels[id] == 1:
			_place_on_bar(id)


## Habilidade ativa recem-aprendida entra sozinha no primeiro espaco vazio da barra.
func _place_on_bar(id: String) -> void:
	if Skills.INFO[id].kind == "ativa" and not bar.has(id):
		var empty := bar.find("")
		if empty >= 0:
			bar[empty] = id


## Para testar: vai direto a um nivel. Subir rende um ponto por nivel; descer devolve todos os
## pontos gastos (as habilidades voltam ao comeco) e tira da barra o que ficou bloqueado.
func set_level(target: int) -> void:
	target = clampi(target, 1, MAX_LEVEL)
	if target == level:
		return
	xp = 0
	if target > level:
		while level < target:
			level_up()
		return
	level = target
	reset_skills()
	for i in bar.size():
		if bar[i] != "" and (level_of(bar[i]) == 0 or lock_reason(bar[i]) != ""):
			bar[i] = ""
	life = minf(life, max_life())
	mana = minf(mana, max_mana())


## Para testar: sobe ate o nivel que libera tudo e aprende cada habilidade.
func learn_all() -> void:
	while level < Skills.ROW_LEVELS[-1]:
		level_up()
	for tree in Skills.CLASSES[class_id]:
		for id in tree.skills:
			levels[id] = maxi(levels.get(id, 0), 1)
			_place_on_bar(id)
	life = max_life()
	mana = max_mana()


## Passa o tempo das recargas e do escudo.
func tick(delta: float) -> void:
	for kind in flask_wait:
		flask_wait[kind] = maxf(flask_wait[kind] - delta, 0.0)
	shield_left = maxf(shield_left - delta, 0.0)
	venom_left = maxf(venom_left - delta, 0.0)
	vanish_left = maxf(vanish_left - delta, 0.0)
	haste_left = maxf(haste_left - delta, 0.0)
	rally_left = maxf(rally_left - delta, 0.0)
	cry_left = maxf(cry_left - delta, 0.0)
	es_wait = maxf(es_wait - delta, 0.0)
	if life <= 0.0:
		es = 0.0
	else:
		var full := max_es()
		es = minf(es + (full * ES_RECHARGE * delta if es_wait <= 0.0 else 0.0), full)
	for id in cooldowns.keys():
		cooldowns[id] -= delta
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)


## Pontos ja distribuidos.
func spent_points() -> int:
	var total := 0
	for id in levels:
		total += levels[id]
	return total


func reset_skills() -> void:
	var keep := bar.duplicate()
	start_over()
	bar.assign(keep)
	# O que deixou de ser aprendido sai da barra.
	for i in bar.size():
		if bar[i] != "" and level_of(bar[i]) == 0:
			bar[i] = ""
	points = level + FREE_POINTS
	life = minf(life, max_life())
	mana = minf(mana, max_mana())


func assign(slot: int, id: String) -> void:
	if Skills.INFO[id].kind != "ativa":
		return
	var old := bar.find(id)
	if old >= 0:
		bar[old] = bar[slot]
	bar[slot] = id


## Mana minima para comecar a usar a habilidade.
func cost_to_start(id: String) -> float:
	return _base_cost(id) * mana_factor(id)


func _base_cost(id: String) -> float:
	match id:
		"giro":
			return 8.0
		"raio":
			return Skills.bolt_mana(maxi(level_of(id), 1))
		"investida":
			return Skills.dash_mana(maxi(level_of(id), 1))
		"salto":
			return Skills.leap_mana(maxi(level_of(id), 1))
		"chamas":
			return Skills.flame_mana(maxi(level_of(id), 1))
		"escudo":
			return Skills.shield_mana(maxi(level_of(id), 1))
		"estocada":
			return Skills.stab_mana(maxi(level_of(id), 1))
		"tempestade":
			return Skills.orbit_mana(maxi(level_of(id), 1))
		"passo":
			return Skills.step_mana(maxi(level_of(id), 1))
		"veneno":
			return Skills.poison_mana(maxi(level_of(id), 1))
		"laminas":
			return Skills.knife_mana(maxi(level_of(id), 1))
		"fumaca":
			return Skills.smoke_mana(maxi(level_of(id), 1))
	if Skills.NUM.has(id):
		return Skills.num(id, "mana", maxi(level_of(id), 1))
	return 0.0


## Mana mais barata pelos poderes "<habilidade>_mana" (ascensao).
func mana_factor(id: String) -> float:
	return 1.0 - minf(power(id + "_mana"), 70.0) / 100.0


func spin_mana() -> float:
	return Skills.spin_mana(maxi(level_of("giro"), 1)) * (1.0 - 0.04 * level_of("olho")) * mana_factor("giro")


func spin_radius() -> float:
	return (Skills.spin_radius(maxi(level_of("giro"), 1)) + 0.1 * level_of("olho")) * boost("giro_area")


func spin_damage() -> float:
	return damage() * Skills.spin_power(maxi(level_of("giro"), 1)) * (1.0 + 0.08 * level_of("vendaval")) * boost("giro_dano")


func bolt_damage() -> int:
	var gear := inventory.totals()
	return roundi((Skills.bolt_damage(maxi(level_of("raio"), 1)) + gear.mag) * (1.0 + 0.1 * level_of("luz") + (gear.mag_pct + INT_MAGIC * gear.inteligencia) / 100.0) * boost("raio_dano"))


## Dano de cada adaga do Leque.
func knife_damage() -> int:
	var gear := inventory.totals()
	return roundi((Skills.knife_damage(maxi(level_of("laminas"), 1)) + gear.fis) * (1.0 + 0.1 * level_of("pontaria") + (gear.fis_pct + DEX_RANGED * gear.destreza) / 100.0) * boost("laminas_dano"))


## Bebe um frasco ("vida" ou "mana"). "" = bebeu; senao o motivo de nao ter bebido.
func use_flask(kind: String) -> String:
	if flasks[kind] <= 0:
		return "Sem frascos de %s" % kind
	if flask_wait[kind] > 0.0:
		return "Frasco recarregando"
	if kind == "vida":
		if life >= max_life():
			return "Vida já está cheia"
		life = minf(life + max_life() * FLASK_HEAL, max_life())
	else:
		if mana >= max_mana():
			return "Mana já está cheia"
		mana = minf(mana + max_mana() * FLASK_HEAL, max_mana())
	flasks[kind] -= 1
	flask_wait[kind] = FLASK_COOLDOWN
	return ""


func refill_flasks() -> void:
	flasks = {"vida": FLASK_MAX, "mana": FLASK_MAX}


## Dano que a habilidade causa agora, com a arma e os itens de agora: [minimo, maximo] por acerto, ou [] se nao fere.
func skill_damage_range(id: String) -> Array:
	var lvl := maxi(level_of(id), 1)
	var power := 0.0
	match id:
		"giro":
			power = Skills.spin_power(lvl) * (1.0 + 0.08 * level_of("vendaval")) * boost("giro_dano")
		"investida":
			power = Skills.dash_power(lvl) * boost("investida_dano")
		"salto":
			power = Skills.leap_power(lvl) * boost("salto_dano")
		"chamas":
			power = Skills.flame_power(lvl) * boost("chamas_dano")
		"estocada":
			power = Skills.stab_power(lvl) * boost("estocada_dano")
		"tempestade":
			power = Skills.orbit_power(lvl) * (1.0 + 0.08 * level_of("furacao")) * boost("tempestade_dano")
		"passo":
			power = Skills.step_power(lvl) * boost("passo_dano")
		"raio":
			return [bolt_damage(), bolt_damage()]
		"laminas":
			return [knife_damage(), knife_damage()]
		_:
			if not (Skills.NUM.has(id) and Skills.NUM[id].has("power")):
				return []
			power = Skills.num(id, "power", lvl) * boost(id + "_dano")
	var base := damage(Skills.is_magic(id)) * power
	# O giro sorteia ate 1,6 vezes; as outras, ate 1,5.
	return [maxi(roundi(base), 1), maxi(roundi(base * (1.6 if id == "giro" else 1.5)), 1)]
