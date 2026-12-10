class_name Forge
extends RefCounted
## Regras da forja de armaduras e de pecas de conjunto. A janela fica em forge_window.gd.
## A peca de conjunto (tambem arma e joia) troca os bonus fixos por afixos como um raro, mas continua do conjunto.
##  - Obra-prima: a peca vira um raro com 5 afixos; ate 2 sao escolhidos e ate 2 podem ficar travados.
##    O resto e sorteado, e o tier de todo afixo novo tambem.
##  - Tempera: ate +10, cada nivel soma Items.TEMPER_STEP a armadura / escudo da base.
##  - Afixo: sobe um tier por vez ate o teto do item; no teto, sorteia o valor de novo.
## Cada peca vira obra-prima uma vez so e aceita MAX_IMPROVES ajustes de afixo, para o T1 em tudo ser raro.
##  - Desmanchar: qualquer equipamento vira po de forja.
## Nucleos so caem dos chefes do Ato 2. A forja nao muda o nivel do item: ele decide os tiers possiveis.

const ARMOR := ["elmo", "peitoral", "luvas", "calcas", "botas"]
const AFFIX_COUNT := 5
const MAX_LOCKS := 2
const MAX_PICKS := 2               # afixos que o jogador escolhe na obra-prima
const MAX_TEMPER := 10
const MAX_IMPROVES := 3            # ajustes de afixo (subir tier ou polir) que cada peca aceita
const CORE_ACT := 2                # a partir de que ato os chefes soltam nucleos
const MASTER_DUST := 40
const MASTER_GOLD := 300
const REFINE_DUST := 12
## tier atual -> [po, nucleos] para subir um
const UPGRADE_COST := {5: [10, 0], 4: [20, 0], 3: [40, 0], 2: [80, 1]}
const DISMANTLE := {"comum": 2, "magico": 5, "raro": 12, "conjunto": 20, "unico": 30}
const DISMANTLE_MATERIAL := [1.0, 1.5, 2.0, 3.0]
const SOCKET_DUST := 3             # po a mais por engaste da peca desmanchada

## Nomes curtos, para a lista de escolha.
const SHORT := {
	"fis": "Dano físico", "fis_pct": "Dano físico %", "mag": "Dano mágico", "mag_pct": "Dano mágico %",
	"velocidade": "Vel. de ataque", "conjuracao": "Vel. de conjuração", "roubo": "Roubo de vida",
	"critico": "Chance de crítico", "critico_dano": "Dano crítico",
	"defesa": "Armadura", "defesa_pct": "Armadura %", "es": "Escudo", "es_pct": "Escudo %",
	"vida": "Vida", "vida_pct": "Vida %", "mana": "Mana", "mana_pct": "Mana %",
	"regen_vida": "Vida por segundo", "regen_mana": "Mana por segundo",
	"res_fogo": "Resist. a Fogo", "res_raio": "Resist. a Raio", "res_gelo": "Resist. a Gelo", "res_maldito": "Resist. a Maldito",
	"movimento": "Movimento", "achado": "Achar itens",
	"forca": "Força", "agilidade": "Agilidade", "destreza": "Destreza", "vitalidade": "Vitalidade", "inteligencia": "Inteligência",
}


# ------------------------------------------------------------------- o que pode

static func is_armor(item: Dictionary) -> bool:
	return item.get("kind", "") in ARMOR


static func is_gear(item: Dictionary) -> bool:
	return not item.is_empty() and item.slot not in ["engaste", "consumivel"]


## Aceita obra-prima, ajustes e Orbe do Destino? Armaduras e qualquer peca de conjunto.
static func takes_affixes(item: Dictionary) -> bool:
	return is_armor(item) or item.get("quality", "") == "conjunto"


## Ja virou obra-prima? ("path" e a marca das pecas feitas quando havia caminhos.)
static func is_forged(item: Dictionary) -> bool:
	return item.has("forged") or item.has("path")


## Cabem todos juntos nos 3 prefixos / 3 sufixos?
static func fits_sides(ids: Array) -> bool:
	var prefixes := ids.filter(func(id): return id in Items.PREFIXES).size()
	return prefixes <= Items.MAX_SIDE and ids.size() - prefixes <= Items.MAX_SIDE


## Os afixos que podem ser escolhidos, ja contando os `taken` (travados e o outro escolhido).
static func choices(item: Dictionary, taken: Array) -> Array:
	var can := func(id: String) -> bool:
		return Items.AFFIXES.has(id) and id not in taken and Items._fits(item, id) and fits_sides(taken + [id])
	return Items.MOD_TEXT.keys().filter(can)


## "" = pode; senao o motivo.
static func why_not_master(item: Dictionary) -> String:
	if not takes_affixes(item):
		return "Só armaduras e peças de conjunto"
	if item.get("corrupted", false):
		return "Item corrompido não aceita a forja"
	if is_forged(item):
		return "Esta peça já virou obra-prima"
	if item.has("runeword"):
		return "Palavra rúnica não pode ser reforjada"
	if item.quality == "unico":
		return "Únicos só aceitam têmpera"
	return ""


static func why_not_temper(item: Dictionary) -> String:
	if not is_armor(item):
		return "Têmpera é só para armaduras"
	if item.get("corrupted", false):
		return "Item corrompido não aceita a forja"
	if item.get("temper", 0) >= MAX_TEMPER:
		return "Têmpera no máximo"
	return ""


static func improves_left(item: Dictionary) -> int:
	return MAX_IMPROVES - item.get("improves", 0)


static func why_not_improve(item: Dictionary) -> String:
	if not takes_affixes(item):
		return "Só armaduras e peças de conjunto"
	if item.get("corrupted", false):
		return "Item corrompido não aceita a forja"
	if improves_left(item) <= 0:
		return "Esta peça já recebeu os %d ajustes" % MAX_IMPROVES
	return ""


static func why_not_reroll(item: Dictionary) -> String:
	if not takes_affixes(item):
		return "Só armaduras e peças de conjunto"
	if item.get("corrupted", false):
		return "Item corrompido não aceita a forja"
	if item.has("runeword"):
		return "Palavra rúnica não pode ser roletada"
	if item.get("rerolled", false):
		return "Esta peça já usou o Orbe do Destino"
	if item.quality == "unico" or affixes_of(item).is_empty():
		return "Os bônus desta peça são fixos"
	return ""


## O afixo selado pelo Orbe do Selo ("" = nenhum). Ele nunca sai da peca.
static func sealed_of(item: Dictionary) -> String:
	var id: String = item.get("sealed", "")
	return id if item.get("mods", {}).has(id) else ""


## Os afixos que ficam na obra-prima: os travados e o selado (que nao gasta cadeado).
static func kept(item: Dictionary, locks: Array) -> Array:
	var all := locks.duplicate()
	var sealed := sealed_of(item)
	if sealed != "" and sealed not in all:
		all.append(sealed)
	return all


## Os afixos que podem entrar no lugar de `old`: servem na peca, ela ainda nao tem e cabem nos 3/3.
static func reroll_pool(item: Dictionary, old: String) -> Array:
	if old == sealed_of(item):
		return []
	var sides := {true: 0, false: 0}
	for id in affixes_of(item):
		if id != old:
			sides[id in Items.PREFIXES] += 1
	var pool: Array = []
	for id: String in Items.AFFIXES:
		if id != old and not item.mods.has(id) and sides[id in Items.PREFIXES] < Items.MAX_SIDE and Items._fits(item, id):
			pool.append(id)
	return pool


## Orbe do Destino: troca so este afixo; o tier novo e um sorteio simples pelo nivel do item.
## Devolve o afixo que entrou ("" se nao havia o que por).
static func reroll(item: Dictionary, old: String) -> String:
	var pool := reroll_pool(item, old)
	if pool.is_empty():
		return ""
	var id: String = pool.pick_random()
	var tier := Items.roll_tier(item.get("ilvl", 1))
	var span: Array = Items.TIERS[id][tier - 1]
	item.mods.erase(old)
	item.tiers.erase(old)
	item.mods[id] = randi_range(span[0], span[1])
	item.tiers[id] = tier
	if item.get("exalted", "") == old:
		item["exalted"] = id
	item["rerolled"] = true          # um orbe por peca
	return id


## O melhor tier que este item aceita, pelo nivel dele.
static func ceiling_of(item: Dictionary) -> int:
	for i in Items.TIER_FROM.size():
		if item.get("ilvl", 1) >= Items.TIER_FROM[i]:
			return i + 1
	return Items.TIER_FROM.size()


## Afixos sorteados da peca, na ordem das dicas.
static func affixes_of(item: Dictionary) -> Array:
	return Items.MOD_TEXT.keys().filter(func(id): return item.mods.has(id) and item.get("tiers", {}).has(id))


# ---------------------------------------------------------------------- custos
# Um custo e {"po", "nucleo", "ouro"}.

static func _cost(dust: int, cores := 0, gold := 0) -> Dictionary:
	return {"po": dust, "nucleo": cores, "ouro": gold}


static func master_cost(locks: int) -> Dictionary:
	return _cost(MASTER_DUST * (1 + locks), 1 + locks, MASTER_GOLD)


static func temper_cost(item: Dictionary) -> Dictionary:
	var next: int = item.get("temper", 0) + 1
	return _cost(5 * next, 1 if next >= 8 else 0, 30 * next)


## Custo de mexer num afixo: subir de tier, ou polir o valor se ja esta no teto.
static func affix_cost(item: Dictionary, id: String) -> Dictionary:
	var tier := int(item.tiers[id])
	if tier <= ceiling_of(item):
		return _cost(REFINE_DUST)
	return _cost(UPGRADE_COST[tier][0], UPGRADE_COST[tier][1])


static func dust_from(item: Dictionary) -> int:
	var rank := maxi(Items.MATERIAL_ORDER.find(item.get("set", "")), 0)
	var temper: int = item.get("temper", 0)
	# Metade do po gasto na tempera volta.
	var sockets: int = item.get("sockets", 0)
	return roundi(DISMANTLE.get(item.quality, 2) * DISMANTLE_MATERIAL[rank]) + SOCKET_DUST * sockets + 5 * temper * (temper + 1) / 4


static func affords(inventory: Inventory, cost: Dictionary) -> bool:
	return inventory.dust >= cost.po and inventory.count_cores() >= cost.nucleo and inventory.gold >= cost.ouro


static func pay(inventory: Inventory, cost: Dictionary) -> void:
	inventory.dust -= cost.po
	inventory.spend_cores(cost.nucleo)
	inventory.gold -= cost.ouro


# -------------------------------------------------------------------- operacoes

## Obra-prima: 5 afixos, com o melhor de dois sorteios de tier. Os `picked` vem com certeza e os
## `locked` ficam como estao.
static func master(item: Dictionary, picked: Array, locked: Array) -> void:
	locked = kept(item, locked)
	var mods := {}
	var tiers := {}
	var sides := {true: 0, false: 0}      # prefixos / sufixos
	for id in locked:
		mods[id] = item.mods[id]
		tiers[id] = item.tiers[id]
		sides[id in Items.PREFIXES] += 1
	var chosen: Array = locked.duplicate()
	var take := func(pool: Array, until: int) -> void:
		pool.shuffle()
		for id in pool:
			var prefix: bool = id in Items.PREFIXES
			if chosen.size() >= until or id in chosen or sides[prefix] >= Items.MAX_SIDE or not Items._fits(item, id):
				continue
			sides[prefix] += 1
			chosen.append(id)
	take.call(picked.duplicate(), locked.size() + picked.size())
	take.call(Items.AFFIXES.keys(), AFFIX_COUNT)
	for id in chosen:
		if mods.has(id):
			continue
		var tier := mini(Items.roll_tier(item.get("ilvl", 1)), Items.roll_tier(item.get("ilvl", 1)))
		var span: Array = Items.TIERS[id][tier - 1]
		mods[id] = randi_range(span[0], span[1])
		tiers[id] = tier
	item.mods = mods
	# A obra-prima refaz os afixos: o exaltado so continua marcado se ficou travado.
	if item.get("exalted", "") not in locked:
		item.erase("exalted")
	item["tiers"] = tiers
	item["tv"] = Items.TIER_VERSION
	item["forged"] = true
	# A peca de conjunto guarda o nome, a cor e o conjunto dela.
	if item.quality != "conjunto":
		item.name = "%s %s" % [Items.RARE_FIRST.pick_random(), Items.RARE_LAST.pick_random()]
		Items._paint(item, "raro")


static func temper(item: Dictionary) -> void:
	item["temper"] = mini(item.get("temper", 0) + 1, MAX_TEMPER)


## Sobe o afixo um tier (ou, no teto, sorteia o valor de novo sem nunca piorar).
static func improve(item: Dictionary, id: String) -> void:
	item["improves"] = item.get("improves", 0) + 1
	var tier := int(item.tiers[id])
	var at_top := tier <= ceiling_of(item)
	if not at_top:
		tier -= 1
	var span: Array = Items.TIERS[id][tier - 1]
	var value := randi_range(span[0], span[1])
	item.mods[id] = maxi(value, item.mods[id]) if at_top else value
	item.tiers[id] = tier


## O valor ainda pode melhorar no teto?
static func is_perfect(item: Dictionary, id: String) -> bool:
	var tier := int(item.tiers[id])
	return tier <= ceiling_of(item) and item.mods[id] >= Items.TIERS[id][tier - 1][1]
