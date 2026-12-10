class_name Progress
extends RefCounted
## Quanto mais longe na jornada, mais fortes os monstros e melhores os itens.
## Um mapa novo so precisa dizer o nivel de cada trecho: o resto sai daqui.

static func zone(at: Vector3) -> Array:
	if Village.contains(at):
		return [Village.ORIGIN.x, 1, "Vila"]
	return Dungeon.zone(at)


static func level_at(at: Vector3) -> int:
	return zone(at)[1]


# --- dificuldades: matar o ultimo chefe numa libera a seguinte
## life/damage multiplicam os bichos; resist soma a resistencia que o lugar pede; find e achado de itens (%);
## powers = quantos poderes cada elite tem; speed = quanto mais rapido os bichos andam e atacam;
## crowd = bichos a mais em cada grupo. (09/12/2026: tudo mais duro, a pedido; o Normal tambem.)
const DIFFICULTIES := [
	{"name": "Normal", "life": 1.3, "damage": 1.25, "resist": 0, "find": 0, "powers": 1, "speed": 1.0, "crowd": 1, "color": Color(0.93, 0.85, 0.68)},
	{"name": "Difícil", "life": 1.9, "damage": 1.55, "resist": 10, "find": 30, "powers": 2, "speed": 1.06, "crowd": 2, "color": Color(1.0, 0.72, 0.28)},
	{"name": "Pesadelo", "life": 2.7, "damage": 1.9, "resist": 20, "find": 60, "powers": 2, "speed": 1.12, "crowd": 3, "color": Color(0.75, 0.55, 1.0)},
	{"name": "Calvário", "life": 3.8, "damage": 2.3, "resist": 30, "find": 100, "powers": 3, "speed": 1.18, "crowd": 4, "color": Color(0.45, 0.75, 1.0)},
	{"name": "Inferno", "life": 5.2, "damage": 2.8, "resist": 40, "find": 150, "powers": 4, "speed": 1.25, "crowd": 5, "color": Color(1.0, 0.4, 0.3)},
]
## Partidas salvas quando eram so tres (Normal, Pesadelo, Inferno): o numero antigo -> o novo.
const FROM_THREE := [0, 2, 4]
const LAST_BOSS := "catedral"

## A dificuldade do lugar montado (na vila, a escolhida pelo jogador).
static var difficulty := 0


static func mode() -> Dictionary:
	return DIFFICULTIES[difficulty]


## Nivel dos monstros na dificuldade atual, a partir do nivel do Normal (1 a 42).
## Cada uma comeca perto da forca em que a anterior termina.
static func scaled_level(base: int, which := -1) -> int:
	match difficulty if which < 0 else which:
		1:
			return 33 + roundi(base * 0.35)
		2:
			return 40 + roundi(base * 0.5)
		3:
			return 50 + roundi(base * 0.45)
		4:
			return 58 + roundi(base * 0.45)
	return base


# --- forca dos monstros
static func life_factor(level: int) -> float:
	return 1.0 + 0.22 * (level - 1)


static func damage_factor(level: int) -> float:
	return 1.5 * (1.0 + 0.14 * (level - 1))


## Metade do que era por nivel: os niveis dobraram, a experiencia por bicho continua a mesma.
static func xp_factor(level: int) -> float:
	return 1.0 + 0.125 * (level - 1)


## Degrau dos premios (raridade, material, engastes) de um monstro daquele nivel.
static func loot_level(level: int) -> int:
	return maxi(ceili(level / 2.0), 1)


# --- grupo: quanto cada companheiro no mesmo mapa soma (2 jogadores = 1 vez, 3 = 2 vezes, 4 = 3 vezes)
const PARTY_LIFE := 0.6          # vida dos monstros: x1,6 / x2,2 / x2,8
const PARTY_LOOT := 0.5          # drop dos monstros: x1,5 / x2,0 / x2,5


static func party_life(players: int) -> float:
	return 1.0 + PARTY_LIFE * (players - 1)


static func party_loot(players: int) -> float:
	return 1.0 + PARTY_LOOT * (players - 1)


# --- itens
## Chance de um monstro comum deixar cair um item.
static func drop_chance(level: int) -> float:
	return minf(0.025 + 0.004 * (level - 1), 0.08)


const GEM_SHARE := 0.12          # parte das quedas que sao gemas
const RUNE_SHARE := 0.06         # e runas
const ORB_SHARE := 0.04          # e orbes corrompidos
const PURIFY_SHARE := 0.00125     # Orbe da Purificacao: 1 em 800
const EXALT_SHARE := 0.0004       # Orbe da Exaltacao: 1 em 2500, 100x mais raro que o corrompido
const RELIC_SHARE := 0.05         # reliquias de atributo
const ORB_FROM := 3              # a partir deste nivel de lugar
const FATE_SHARE := 0.012        # orbes do destino (trocam 1 afixo na forja), bem mais raros
const ADD_SHARE := 0.006         # Orbe da Criacao (mais 1 afixo, ate 6): 1 em 170
const SEAL_SHARE := 0.004        # Orbe do Selo (sela 1 afixo para sempre): 1 em 250, um terco do destino

# --- premios do chefe e do bau da DG (a wiki de itens calcula as chances com estes numeros)
const BOSS_ITEMS := 2            # o chefe sempre solta estes, no minimo raros
const BOSS_BONUS := 2            # niveis a mais na raridade do que ele solta
const CHEST_BONUS := 4           # niveis do bau acima do nivel da DG
const CHEST_ITEMS := 4           # itens sorteados, no minimo magicos
const CHEST_UNIQUE := 0.1        # chance de um unico a parte
const BOSS_UNIQUE := 0.5         # dos unicos sorteados no chefe e no bau, quantos saem mesmo (o resto vira raro)
const CHEST_SET := 0.25          # e de uma peca de conjunto a parte


## raridade -> [chance no nivel 1, quanto sobe por nivel, teto]; o resto e comum.
const QUALITY_ODDS := {
	"unico": [0.001, 0.001, 0.04],
	"conjunto": [0.002, 0.0015, 0.05],
	"raro": [0.012, 0.007, 0.15],
	"magico": [0.2, 0.014, 0.4],
}


static func quality_chance(quality: String, level: int) -> float:
	var odds: Array = QUALITY_ODDS[quality]
	return minf(odds[0] + odds[1] * (level - 1), odds[2])


## `find` e o bonus de achar itens do heroi, em %.
static func roll_quality(level: int, find := 0) -> String:
	var roll := randf()
	var reached := 0.0
	for quality in QUALITY_ODDS:
		reached += quality_chance(quality, level) * (1.0 + find / 100.0)
		if roll < reached:
			return quality
	return "comum"


## Material (aparencia, forca e nivel pedido da base) de um item comum, magico ou raro.
## Cada base so comeca a cair a partir de um nivel do lugar (Items.BASE_DROPS_FROM).
static func roll_material(level: int, quality: String) -> String:
	var dark := clampf(0.05 * (level - 5), 0.0, 0.3)
	var material := "pano"
	if quality == "raro":
		material = "sombria" if randf() < dark + 0.08 else "dourada"
	else:
		var roll := randf()
		var gold := clampf(0.06 * (level - 3), 0.0, 0.35)
		var iron := clampf(0.3 * (level - 1), 0.0, 0.85)
		if roll < dark * 0.5:
			material = "sombria"
		elif roll < dark * 0.5 + gold:
			material = "dourada"
		elif randf() < iron:
			material = "ferro"
	var rank: int = Items.MATERIAL_ORDER.find(material)
	while rank > 0 and level < Items.BASE_DROPS_FROM[rank]:
		rank -= 1
	return Items.MATERIAL_ORDER[rank]


## Grau de uma gema: 0 lascada, 1 polida, 2 perfeita.
static func roll_grade(level: int) -> int:
	var roll := randf()
	if roll < minf(0.01 + 0.02 * (level - 1), 0.15):
		return 2
	return 1 if roll < minf(0.15 + 0.07 * (level - 1), 0.55) else 0
