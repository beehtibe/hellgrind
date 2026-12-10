class_name Items
extends RefCounted
## Catalogo de itens: tipos, materiais, raridades, afixos, conjuntos, unicos, gemas e runas.

## Material: decide a aparencia no boneco e a forca da base. Nao e a raridade.
const MATERIALS := {
	"pano": {"power": 0.6, "trail": Color(0.78, 0.74, 0.66)},
	"ferro": {"power": 1.0, "trail": Color(0.7, 0.82, 1.0)},
	"dourada": {"power": 1.6, "trail": Color(1.0, 0.84, 0.18)},
	"sombria": {"power": 2.3, "trail": Color(1.0, 0.3, 0.2)},
}
const MATERIAL_ORDER := ["pano", "ferro", "dourada", "sombria"]
## Nivel do heroi para vestir a base (na ordem de MATERIAL_ORDER) e nivel do lugar onde ela comeca a cair.
const BASE_REQUIRES := [1, 3, 6, 10]
## Pano e o comeco; o ferro so aparece na metade final do primeiro mapa e dai em diante.
const BASE_DROPS_FROM := [1, 2, 4, 7]
## O quanto a defesa e o dano da base variam de uma peca para outra.
const BASE_ROLL := [0.88, 1.12]

## Raridades. `color` e a do nome e do brilho no chao; `tier` o tamanho do brilho.
const QUALITIES := {
	"comum": {"label": "Comum", "tier": 0, "color": Color(0.94, 0.95, 1.0)},
	"magico": {"label": "Mágico", "tier": 1, "color": Color(0.45, 0.62, 1.0)},
	"raro": {"label": "Raro", "tier": 1, "color": Color(1.0, 0.86, 0.2)},
	"conjunto": {"label": "Conjunto", "tier": 2, "color": Color(0.3, 0.95, 0.4)},
	"unico": {"label": "Único", "tier": 2, "color": Color(1.0, 0.42, 0.16)},
	"gema": {"label": "Gema", "tier": 1, "color": Color(0.9, 0.9, 0.95)},
	"runa": {"label": "Runa", "tier": 1, "color": Color(0.93, 0.7, 0.45)},
	"orbe_engaste": {"label": "Orbe", "tier": 2, "color": Color(0.35, 0.95, 0.85)},
	"orbe": {"label": "Corrupção", "tier": 2, "color": Color(0.95, 0.22, 0.4)},
	"fragmento": {"label": "Material", "tier": 1, "color": Color(0.35, 0.9, 0.82)},
	"orbe_destino": {"label": "Orbe", "tier": 2, "color": Color(0.75, 0.55, 1.0)},
	"nucleo": {"label": "Material", "tier": 2, "color": Color(1.0, 0.5, 0.25)},
	"essencia": {"label": "Ascensão", "tier": 2, "color": Color(0.55, 0.85, 1.0)},
	"orbe_exaltacao": {"label": "Orbe", "tier": 2, "color": Color(1.0, 0.9, 0.5)},
	"orbe_purificacao": {"label": "Orbe", "tier": 2, "color": Color(0.7, 0.93, 1.0)},
	"orbe_selo": {"label": "Orbe", "tier": 2, "color": Color(0.95, 0.72, 0.38)},
	"orbe_criacao": {"label": "Orbe", "tier": 2, "color": Color(1.0, 0.45, 0.28)},
	"reliquia": {"label": "Relíquia", "tier": 1, "color": Color(0.9, 0.9, 0.95)},
}

## tipo -> [espaco onde equipa, tamanho na grade, defesa base, dano base, [nome ferro, dourado, sombrio]]
const KINDS := {
	"elmo": ["elmo", Vector2i(2, 2), 6, 0, ["Capuz de Pano", "Elmo de Ferro", "Elmo da Vigília", "Elmo do Crepúsculo"]],
	"peitoral": ["peitoral", Vector2i(2, 3), 18, 0, ["Túnica de Pano", "Peitoral de Ferro", "Couraça da Vigília", "Couraça do Crepúsculo"]],
	"luvas": ["luvas", Vector2i(2, 2), 4, 0, ["Faixas de Pano", "Manoplas de Ferro", "Manoplas da Vigília", "Manoplas do Crepúsculo"]],
	"calcas": ["calcas", Vector2i(2, 2), 9, 0, ["Calças de Pano", "Perneiras de Ferro", "Perneiras da Vigília", "Perneiras do Crepúsculo"]],
	"botas": ["botas", Vector2i(2, 2), 5, 0, ["Sapatilhas de Pano", "Botas de Ferro", "Botas da Vigília", "Botas do Crepúsculo"]],
	"arma": ["arma", Vector2i(1, 3), 0, 12, ["Espada Gasta", "Espada Longa", "Espada da Vigília", "Lâmina do Crepúsculo"]],
	"machado": ["arma", Vector2i(2, 3), 0, 24, ["Machado Cego", "Machado de Guerra", "Machado da Vigília", "Machado do Crepúsculo"]],
	"martelo": ["arma", Vector2i(2, 3), 0, 27, ["Martelo de Madeira", "Martelo de Guerra", "Martelo da Vigília", "Martelo do Crepúsculo"]],
	"maca": ["arma", Vector2i(1, 3), 0, 13, ["Clava de Madeira", "Maça de Ferro", "Maça da Vigília", "Maça do Crepúsculo"]],
	"adaga": ["arma", Vector2i(1, 2), 0, 8, ["Adaga Cega", "Adaga de Ferro", "Adaga da Vigília", "Adaga do Crepúsculo"]],
	"arco": ["arma", Vector2i(2, 3), 0, 15, ["Arco Curto", "Arco Longo", "Arco da Vigília", "Arco do Crepúsculo"]],
	"cajado": ["arma", Vector2i(1, 2), 0, 12, ["Cajado Rachado", "Cajado de Carvalho", "Cajado da Vigília", "Cajado do Crepúsculo"]],
	"anel": ["anel", Vector2i(1, 1), 1, 3, ["Anel de Cobre", "Anel de Ferro", "Anel da Vigília", "Anel do Crepúsculo"]],
	"sinete": ["anel", Vector2i(1, 1), 3, 1, ["Sinete de Cobre", "Sinete de Ferro", "Sinete da Vigília", "Sinete do Crepúsculo"]],
	"amuleto": ["amuleto", Vector2i(1, 1), 4, 2, ["Amuleto de Corda", "Amuleto de Ferro", "Amuleto da Vigília", "Amuleto do Crepúsculo"]],
}

## Pecas que tambem existem como base de escudo de energia (no lugar da armadura): tipo -> escudo base.
const ES_BASE := {"elmo": 6, "peitoral": 16, "luvas": 4, "calcas": 8, "botas": 5}
## Nomes dessas bases, na ordem de MATERIAL_ORDER.
const ES_NAMES := {
	"elmo": ["Capuz Rúnico", "Tiara de Prata", "Tiara Astral", "Tiara do Vazio"],
	"peitoral": ["Veste Rúnica", "Veste de Prata", "Veste Astral", "Veste do Vazio"],
	"luvas": ["Luvas Rúnicas", "Luvas de Prata", "Luvas Astrais", "Luvas do Vazio"],
	"calcas": ["Calças Rúnicas", "Calças de Prata", "Calças Astrais", "Calças do Vazio"],
	"botas": ["Sapatilhas Rúnicas", "Botas de Prata", "Botas Astrais", "Botas do Vazio"],
}

## Armas que ocupam as duas maos (a segunda mao fica vazia).
const TWO_HANDED := ["machado", "martelo", "arco", "cajado"]
## Peso da arma: quanto muda a velocidade de ataque, em %.
const KIND_SPEED := {"machado": -10, "martelo": -16, "maca": -3, "adaga": 12, "arco": 6, "cajado": -4}

## Poderes de itens unicos: mudam o jeito de uma habilidade funcionar.
const POWER_TEXT := {
	"salto_recarga": "Salto Esmagador: -%d%% de recarga",
	"salto_area": "Salto Esmagador: +%d%% de área",
	"salto_dano": "Salto Esmagador: +%d%% de dano",
	"salto_alcance": "Salto Esmagador: +%d%% de distância",
	"salto_chamas": "Salto Esmagador: o chão queima por %d s",
	"raio_explode": "Raio Sagrado: explode no impacto (%d m)",
	"raio_dano": "Raio Sagrado: +%d%% de dano",
	"raio_perfura": "Raio Sagrado: atravessa os inimigos",
	"raio_feixes": "Raio Sagrado: +%d feixes",
	"chamas_circulo": "Golpe Flamejante: queima em volta inteira",
	"chamas_alcance": "Golpe Flamejante: +%d%% de alcance",
	"chamas_queima": "Golpe Flamejante: queimadura %d%% mais longa",
	"giro_puxa": "Golpe Giratório: puxa os inimigos para perto",
	"giro_area": "Golpe Giratório: +%d%% de área",
	"giro_raios": "Golpe Giratório: solta %d raios por volta",
	"investida_explode": "Investida: termina numa explosão (%d m)",
	"investida_dano": "Investida: +%d%% de dano",
	"investida_recarga": "Investida: -%d%% de recarga",
	"investida_dist": "Investida: +%d%% de distância",
	"escudo_queima": "Escudo Sagrado: fere quem chega a %d m",
	"escudo_tempo": "Escudo Sagrado: dura %d%% a mais",
}

## Final do nome de um poder -> frase, para os que nao estao em POWER_TEXT.
const POWER_SUFFIX := {"dano": "+%d%% de dano", "area": "+%d%% de área", "tempo": "+%d%% de duração",
		"recarga": "-%d%% de recarga", "alcance": "+%d%% de alcance", "extra": "+%d", "perfura": "atravessa os inimigos",
		"mana": "-%d%% de mana"}
## Frases proprias dos poderes que o final do nome nao explica bem.
const POWER_SPECIAL := {
	"nova_a_recarga": "Nova Arcana: pulsa com %d%% menos intervalo",
	"armadilha_extra": "Armadilha de Espinhos: +%d armadilhas de cada vez",
	"terremoto_extra": "Terremoto: +%d ondas de choque",
	"bola_extra": "Bola de Fogo: +%d bolas de fogo",
	"explosiva_extra": "Flecha Explosiva: +%d flechas",
	"frasco_extra": "Frasco Ácido: +%d frascos",
	"laminas_extra": "Leque de Adagas: +%d adagas",
	"teleporte_dano": "Teleporte: explode ao chegar (%d%% do dano)",
	"meteoro_extra": "Meteoro: +%d meteoros",
	"misseis_extra": "Míssil Arcano: +%d projéteis",
	"salva_extra": "Salva de Flechas: +%d flechas",
	"redemoinho_extra": "Redemoinho de Lâminas: +%d cortes",
	"poderoso_extra": "Tiro Poderoso: +%d flechas",
	"flecha_extra": "Tiro Certeiro: +%d flechas",
	"raio_e_extra": "Relâmpago: +%d saltos",
	"tempestade_extra": "Tempestade de Lâminas: +%d adagas voando",
	"martelo_divino_extra": "Martelo Divino: +%d colunas de luz",
	"cura_dano": "Mão Curativa: cura %d%% a mais",
	"grito_tempo": "Grito de Guerra: atordoa por %d%% mais tempo",
	"granada_extra": "Granada de Pólvora: +%d granadas",
	"espinhos_extra": "Espinhos Sombrios: +%d fileiras em leque",
	"chakram_extra": "Lâmina Retornante: +%d lâmina",
	"estilhaco_extra": "Flecha Estilhaçante: +%d flecha",
	"orbe_a_extra": "Orbe Arcano: +%d orbe",
	"ciclone_extra": "Ciclone de Flechas: +%d flechas por volta",
	"nova_extra": "Nova Sagrada: +%d explosões em volta",
	"rajada_extra": "Rajada: +%d flechas",
	"minas_extra": "Campo Minado: +%d minas",
	"balestra_extra": "Balestra Sentinela: +%d balestra de cada vez",
	"clones_extra": "Clones Sombrios: +%d sombra",
	"falcao_extra": "Falcão Caçador: +%d falcão",
	"mil_cortes_extra": "Mil Cortes: +%d cortes",
	"sifao_extra": "Sifão Arcano: salta para +%d inimigos",
	"lanca_extra": "Lança Celestial: +%d lança",
	"lanca_gelo_extra": "Lança de Gelo: +%d estaca",
	"raio_extra": "Raio Sagrado: +%d feixe",
	"fatal_extra": "Disparo Fatal: +%d flecha",
}


## A habilidade que um poder muda: "raio_e_dano" -> "raio_e".
static func power_skill(key: String) -> String:
	return key.left(key.rfind("_"))


static func power_text(key: String, value: int) -> String:
	var text: String = POWER_SPECIAL.get(key, POWER_TEXT.get(key, ""))
	if text == "":
		text = Skills.INFO[power_skill(key)].name + ": " + POWER_SUFFIX[key.get_slice("_", key.get_slice_count("_") - 1)]
	return text % value if "%d" in text else text.replace("%%", "%")


## Armas de cada classe. Armadura e joia comuns servem a todas.
const WEAPON_CLASS := {"arma": "paladino", "machado": "paladino", "martelo": "paladino", "maca": "paladino",
		"adaga": "ladino", "arco": "arqueiro", "cajado": "mago"}


## A unica classe que pode vestir o item ("" = qualquer uma): o unico segue a habilidade que muda,
## o conjunto a classe dele e a arma a sua forma.
static func class_of(item: Dictionary) -> String:
	for key: String in item.get("powers", {}):
		var skill := power_skill(key)
		for class_id: String in Skills.CLASSES:
			for tree in Skills.CLASSES[class_id]:
				if skill in tree.skills:
					return class_id
	var group: String = item.get("group", "")
	if group != "" and SETS[group].has("class"):
		return SETS[group]["class"]
	return WEAPON_CLASS.get(item.get("kind", ""), "")


## A DG que da a cor do unico desse desenho ("" se nao for um): a do chefe que o solta ou,
## no Ato 2, a do mesmo elemento no Ato 1.
static func dg_of(art: String) -> String:
	for info in UNIQUES:
		if info[6] == art:
			return Campaign.AREAS[info[7]].get("loot", info[7])
	return ""


## Posicoes em UNIQUES do que o chefe da DG solta.
static func uniques_of(dg: String) -> Array:
	# As cavernas do Ato 2 soltam o unico proprio e os do mesmo elemento da DG do Ato 1.
	var source: String = Campaign.AREAS.get(dg, {}).get("loot", dg)
	return range(UNIQUES.size()).filter(func(i): return UNIQUES[i][7] in [dg, source] and unique_ready(i))


## Quanto os bonus e a base de um unico do Ato 2 ("ascendido") sao maiores.
const ASCENDED := 1.35


## Resistencias que os itens podem trazer.
const ELEMENTS := {
	"fogo": {"name": "Fogo", "color": Color(1.0, 0.45, 0.12)},
	"raio": {"name": "Raio", "color": Color(1.0, 0.9, 0.25)},
	"gelo": {"name": "Gelo", "color": Color(0.4, 0.75, 1.0)},
	"maldito": {"name": "Maldito", "color": Color(0.7, 0.35, 0.95)},
}

## Texto de cada bonus, na ordem em que aparecem.
const MOD_TEXT := {
	"habilidades": "+%d em todas as habilidades aprendidas",
	"dano_chefe": "Dano em chefes: +%d%%",
	"dano": "Dano: +%d",
	"dano_pct": "Dano: +%d%%",
	"fis": "Dano físico: +%d",
	"fis_pct": "Dano físico: +%d%%",
	"mag": "Dano mágico: +%d",
	"mag_pct": "Dano mágico: +%d%%",
	"velocidade": "Velocidade de ataque: +%d%%",
	"conjuracao": "Velocidade de conjuração: +%d%%",
	"roubo": "Roubo de vida: %d%%",
	"critico": "Chance de crítico: +%d%%",
	"critico_dano": "Dano crítico: +%d%%",
	"defesa": "Armadura: +%d",
	"defesa_pct": "Armadura: +%d%%",
	"es": "Escudo de energia: +%d",
	"es_pct": "Escudo de energia: +%d%%",
	"vida": "Vida: +%d",
	"vida_pct": "Vida: +%d%%",
	"mana": "Mana: +%d",
	"mana_pct": "Mana: +%d%%",
	"regen_vida": "Regenera %d de vida por segundo",
	"regen_mana": "Regenera %d de mana por segundo",
	"mana_abate": "+%d de mana ao matar",
	"res_fogo": "Resistência a Fogo: +%d%%",
	"res_raio": "Resistência a Raio: +%d%%",
	"res_gelo": "Resistência a Gelo: +%d%%",
	"res_maldito": "Resistência a Maldito: +%d%%",
	"res_todas": "Todas as resistências: +%d%%",
	"movimento": "Velocidade de movimento: +%d%%",
	"achado": "Chance de achar itens: +%d%%",
	"forca": "Força: +%d",
	"agilidade": "Agilidade: +%d",
	"destreza": "Destreza: +%d",
	"vitalidade": "Vitalidade: +%d",
	"inteligencia": "Inteligência: +%d",
}

const _JEWELS := ["anel", "amuleto"]
const _BODY := ["elmo", "peitoral", "luvas", "calcas", "botas", "anel", "amuleto"]

## Os cinco atributos: nome, sigla e o que cada um faz (os numeros ficam em Hero).
const ATTRIBUTES := {
	"forca": {"name": "Força", "short": "FOR", "hint": "dano corpo a corpo", "does": "Dano físico corpo a corpo"},
	"agilidade": {"name": "Agilidade", "short": "AGI", "hint": "ataque e esquiva", "does": "Velocidade de ataque e esquiva"},
	"destreza": {"name": "Destreza", "short": "DES", "hint": "conjurar, distância, correr", "does": "Conjuração, dano à distância e movimento"},
	"vitalidade": {"name": "Vitalidade", "short": "VIT", "hint": "vida e defesa", "does": "Vida, armadura e resistências"},
	"inteligencia": {"name": "Inteligência", "short": "INT", "hint": "magia e mana", "does": "Dano mágico, mana, escudo e achado"},
}

## Afixos sorteados: bonus -> [sufixo do nome, espacos onde pode sair]. As faixas ficam em TIERS.
## As armas nao usam os espacos daqui, e sim WEAPON_AFFIXES. "dano" (fixo) nao e mais sorteado.
const AFFIXES := {
	"dano_pct": ["da Fúria", []],
	"fis": ["do Gladiador", ["anel", "amuleto", "luvas"]],
	"fis_pct": ["do Bárbaro", ["amuleto", "luvas"]],
	"mag": ["do Aprendiz", ["anel", "amuleto", "luvas"]],
	"mag_pct": ["do Arcanista", ["amuleto", "luvas"]],
	"velocidade": ["do Falcão", ["luvas"]],
	"conjuracao": ["do Conjurador", ["luvas", "anel", "amuleto"]],
	"roubo": ["do Vampiro", ["anel", "luvas"]],
	"critico": ["da Precisão", []],			# so em arma
	"critico_dano": ["da Ruína", []],		# so em arma
	"defesa": ["do Baluarte", _BODY],
	"defesa_pct": ["da Muralha", _BODY],
	"es": ["do Véu", _BODY],
	"es_pct": ["do Éter", _BODY],
	"vida": ["do Urso", _BODY],
	"vida_pct": ["do Titã", ["peitoral", "elmo", "calcas", "amuleto", "anel"]],
	"mana": ["da Mente", _BODY],
	"mana_pct": ["do Sábio", ["elmo", "amuleto", "anel"]],
	"regen_vida": ["da Fênix", ["elmo", "peitoral", "calcas", "anel", "amuleto"]],
	"regen_mana": ["do Oráculo", ["elmo", "peitoral", "calcas", "anel", "amuleto"]],
	"res_fogo": ["da Salamandra", _BODY],
	"res_raio": ["da Tempestade", _BODY],
	"res_gelo": ["do Inverno", _BODY],
	"res_maldito": ["do Exorcista", _BODY],
	"movimento": ["do Viajante", ["botas"]],
	"achado": ["da Fortuna", ["elmo", "botas", "luvas", "anel", "amuleto"]],
	"forca": ["do Gigante", _BODY],
	"agilidade": ["da Pantera", _BODY],
	"destreza": ["do Caçador", _BODY],
	"vitalidade": ["do Colosso", _BODY],
	"inteligencia": ["do Erudito", _BODY],
}
## Arma sorteia so dano fisico (espada, machado, adaga, arco...) ou so dano magico (cajado): nada de "Dano %" generico.
## Arma so sorteia afixos de ataque (nada de vida, mana, defesa ou resistencia), conforme o tipo.
const _MELEE := ["fis", "fis_pct", "mag", "mag_pct", "velocidade", "conjuracao", "roubo", "forca", "agilidade", "inteligencia", "critico", "critico_dano"]
const WEAPON_AFFIXES := {
	"arma": _MELEE, "machado": _MELEE, "martelo": _MELEE, "maca": _MELEE,
	"adaga": ["fis", "fis_pct", "velocidade", "roubo", "forca", "agilidade", "critico", "critico_dano"],
	"arco": ["fis", "fis_pct", "velocidade", "roubo", "destreza", "agilidade", "critico", "critico_dano"],
	"cajado": ["mag", "mag_pct", "conjuracao", "roubo", "inteligencia", "destreza", "critico", "critico_dano"],
}

## Afixos que sao prefixos; os outros sao sufixos. No maximo 3 de cada lado
## (magico: 1 ou 2, um de cada lado; raro: 3 a 6, conforme o ato).
const PREFIXES := ["dano", "dano_pct", "fis", "fis_pct", "mag", "mag_pct", "defesa", "defesa_pct", "es", "es_pct",
		"vida", "vida_pct", "mana", "mana_pct", "movimento"]
const MAX_SIDE := 3
## Quantos afixos um raro tem em cada ato: [quantidade, peso]. Ato 1 so 3, ato 2 ate 5, ato 3 ate 6.
const RARE_COUNTS := {
	1: [[3, 1]],
	2: [[3, 40], [4, 40], [5, 20]],
	3: [[3, 20], [4, 35], [5, 30], [6, 15]],
}

## Faixas dos afixos por tier, do T1 (o melhor) ao T5: bonus -> [[min, max], ...].
const TIERS := {
	"fis": [[22, 30], [16, 22], [9, 15], [5, 9], [2, 5]],
	"mag": [[22, 30], [16, 22], [9, 15], [5, 9], [2, 5]],
	"fis_pct": [[56, 75], [41, 55], [25, 40], [15, 25], [8, 15]],
	"mag_pct": [[56, 75], [41, 55], [25, 40], [15, 25], [8, 15]],
	"velocidade": [[34, 40], [31, 34], [18, 30], [10, 18], [5, 10]],
	"conjuracao": [[34, 40], [31, 34], [18, 30], [10, 18], [5, 10]],
	"roubo": [[6, 7], [5, 6], [3, 5], [2, 3], [1, 2]],
	"critico": [[13, 15], [10, 12], [7, 9], [4, 6], [2, 3]],
	"critico_dano": [[41, 50], [31, 40], [21, 30], [13, 20], [6, 12]],
	"defesa": [[56, 80], [36, 55], [20, 35], [10, 20], [4, 10]],
	"defesa_pct": [[31, 40], [24, 30], [17, 23], [11, 16], [5, 10]],
	"es": [[41, 55], [28, 40], [18, 27], [10, 17], [4, 9]],
	"es_pct": [[31, 40], [24, 30], [17, 23], [11, 16], [5, 10]],
	"vida": [[81, 110], [56, 80], [30, 55], [15, 30], [6, 15]],
	"vida_pct": [[13, 15], [10, 12], [8, 9], [5, 7], [3, 4]],
	"mana": [[66, 90], [46, 65], [26, 45], [14, 26], [6, 14]],
	"mana_pct": [[19, 24], [15, 18], [11, 14], [7, 10], [4, 6]],
	"regen_vida": [[7, 8], [5, 6], [3, 4], [2, 2], [1, 1]],
	"regen_mana": [[8, 9], [6, 7], [3, 5], [2, 3], [1, 2]],
	"res_fogo": [[41, 48], [31, 40], [18, 30], [10, 18], [5, 10]],
	"res_raio": [[41, 48], [31, 40], [18, 30], [10, 18], [5, 10]],
	"res_gelo": [[41, 48], [31, 40], [18, 30], [10, 18], [5, 10]],
	"res_maldito": [[41, 48], [31, 40], [18, 30], [10, 18], [5, 10]],
	"movimento": [[36, 40], [31, 35], [25, 30], [15, 25], [5, 15]],
	"achado": [[56, 70], [46, 55], [25, 45], [12, 25], [5, 12]],
	# "dano" so para mostrar os tiers de itens salvos antes do dano fisico / magico (sempre T3 a T5).
	"dano": [[9, 15], [9, 15], [9, 15], [5, 9], [2, 5]],
	"dano_pct": [[56, 75], [41, 55], [25, 40], [15, 25], [8, 15]],
	"forca": [[33, 40], [25, 32], [17, 24], [9, 16], [3, 8]],
	"agilidade": [[33, 40], [25, 32], [17, 24], [9, 16], [3, 8]],
	"destreza": [[33, 40], [25, 32], [17, 24], [9, 16], [3, 8]],
	"vitalidade": [[33, 40], [25, 32], [17, 24], [9, 16], [3, 8]],
	"inteligencia": [[33, 40], [25, 32], [17, 24], [9, 16], [3, 8]],
}
## Nivel do item vai de 1 a MAX_ILVL e e o dobro do degrau do lugar onde caiu (acompanha os monstros).
const MAX_ILVL := 60
## Para vestir, o heroi precisa estar no maximo este tanto abaixo do nivel do item (nunca menos que a base pede).
const REQ_BELOW := 8
## Cada nivel do item acima do 1 soma isto a base (dano, armadura e escudo): no 60 ela e 2,18 vezes a do 1.
const ILVL_STEP := 0.02
## Nivel do item a partir do qual cada tier pode sair: T1, T2, T3, T4, T5.
const TIER_FROM := [50, 36, 21, 11, 1]

const RARE_FIRST := ["Garra", "Presa", "Sombra", "Voz", "Marca", "Coroa", "Ruína", "Lamento"]
const RARE_LAST := ["do Abismo", "dos Mortos", "de Cinzas", "do Corvo", "da Aurora", "do Penitente"]

## Conjuntos: pecas fixas; vestir varias libera os bonus.
const SETS := {
	"cruzado": {
		"name": "Vigília do Cruzado", "material": "dourada", "class": "paladino",
		"pieces": {
			"elmo": ["Elmo da Vigília", {"defesa": 8, "vida": 12}],
			"peitoral": ["Couraça da Vigília", {"vida": 25, "defesa": 10}],
			"luvas": ["Manoplas da Vigília", {"dano": 3, "velocidade": 5}],
			"botas": ["Botas da Vigília", {"movimento": 8, "vida": 10}],
			"arma": ["Espada da Vigília", {"dano_pct": 20, "forca": 15}],
		},
		"bonus": {2: {"vida": 30}, 3: {"res_todas": 15}, 5: {"dano_pct": 25, "velocidade": 10}},
	},
	"corvo": {
		"name": "Pacto do Corvo", "material": "sombria",
		"pieces": {
			"amuleto": ["Colar do Corvo", {"mana": 20, "res_maldito": 15}],
			"anel": ["Anel do Corvo", {"roubo": 2, "dano": 4}],
			"sinete": ["Sinete do Corvo", {"achado": 15, "res_todas": 5}],
			"arma": ["Bico do Corvo", {"dano_pct": 25, "roubo": 2}],
		},
		"bonus": {2: {"roubo": 4}, 3: {"mana": 30}, 4: {"dano_pct": 30}},
	},
}

## Unicos: nome, tipo, material, bonus fixos, frase, poderes, desenho e a DG do unico chefe que os solta.
## Cada um muda uma habilidade; a cor do desenho e a do chefe (Campaign.ASPECTS).
const UNIQUES := [
	["Aliança do Aríete", "anel", "dourada", {"vida": 20, "defesa": 8}, "Primeiro a cabeça, depois a pergunta.",
			{"investida_recarga": 60, "investida_dist": 45}, "ariete", "cripta"],
	["Berro do Coveiro", "elmo", "ferro", {"defesa": 14, "vida": 30}, "Até os mortos tapam os ouvidos.",
			{"grito_area": 50, "grito_tempo": 80, "grito_recarga": 30}, "berro", "cripta"],
	["Mandíbula de Ferro", "luvas", "ferro", {"defesa": 10, "dano": 5}, "Fecha uma vez só.",
			{"armadilha_dano": 80, "armadilha_extra": 2}, "mandibula", "cripta"],
	["Muralha de Ur", "calcas", "ferro", {"defesa": 40, "res_todas": 12}, "Ferro velho que nunca cedeu.",
			{"terremoto_dano": 50, "terremoto_extra": 2}, "ur", "cripta"],
	["Botas do Meteoro", "botas", "sombria", {"movimento": 15, "res_fogo": 25, "vida": 20}, "Onde pisam, nada cresce.",
			{"salto_chamas": 4, "salto_alcance": 40}, "meteoro", "toca"],
	["Cajado da Fênix", "cajado", "dourada", {"dano_pct": 35, "inteligencia": 25, "conjuracao": 10}, "Morre a cada lançamento. E volta.",
			{"bola_extra": 2, "bola_area": 40}, "fenix", "toca"],
	["Arco Incandescente", "arco", "dourada", {"dano_pct": 35, "velocidade": 10}, "A corda queima, a mira não.",
			{"explosiva_dano": 50, "explosiva_extra": 2}, "incandescente", "toca"],
	["Coração de Brasa", "peitoral", "dourada", {"vida": 60, "res_fogo": 40, "regen_vida": 3}, "Ainda está quente.",
			{"muro_dano": 80, "muro_tempo": 60}, "brasa", "toca"],
	["Presa do Pântano", "adaga", "dourada", {"dano_pct": 30, "velocidade": 12}, "Um arranhão basta.",
			{"veneno_dano": 100, "veneno_tempo": 60}, "presa", "lodacal"],
	["Ferrão do Lodo", "adaga", "ferro", {"dano_pct": 30, "roubo": 3}, "Entra duas vezes antes de doer.",
			{"estocada_dano": 60, "estocada_alcance": 45}, "ferrao", "lodacal"],
	["Alforje Podre", "calcas", "ferro", {"vida": 35, "mana": 25}, "Não abra perto do rosto.",
			{"frasco_area": 50, "frasco_dano": 60, "frasco_extra": 2}, "alforje", "lodacal"],
	["Anel da Víbora", "anel", "dourada", {"dano": 5, "res_maldito": 20}, "Aperta quando você mira.",
			{"envenenada_dano": 100, "envenenada_tempo": 60}, "vibora", "lodacal"],
	["Olho do Julgamento", "amuleto", "dourada", {"mana": 25, "res_raio": 20}, "Vê através do primeiro.",
			{"raio_perfura": 1, "raio_feixes": 2}, "vigia", "ossario"],
	["Inverno Eterno", "cajado", "sombria", {"dano_pct": 30, "inteligencia": 30, "conjuracao": 12}, "A primavera desistiu.",
			{"gelo_f_area": 50, "gelo_f_tempo": 70, "gelo_f_dano": 60}, "inverno", "ossario"],
	["Sopro Boreal", "arco", "sombria", {"dano_pct": 35, "destreza": 25}, "Cada flecha é uma noite longa.",
			{"glacial_area": 50, "glacial_tempo": 60, "glacial_dano": 50}, "boreal", "ossario"],
	["Casulo de Geada", "amuleto", "dourada", {"mana": 30, "res_gelo": 25, "defesa": 10}, "Lá dentro nada alcança.",
			{"barreira_tempo": 70, "barreira_recarga": 35}, "casulo", "ossario"],
	["Véu da Viúva", "elmo", "sombria", {"mana": 30, "res_maldito": 25, "vida": 20}, "Ela chora fumaça.",
			{"fumaca_area": 50, "fumaca_tempo": 60}, "viuva", "catacumba"],
	["Leque da Viúva", "adaga", "sombria", {"dano_pct": 35, "velocidade": 10}, "Abra devagar.",
			{"laminas_extra": 4, "laminas_dano": 40}, "leque", "catacumba"],
	["Passos do Errante", "botas", "dourada", {"movimento": 25, "achado": 15, "vida": 20}, "Nenhuma estrada os cansa.",
			{"passo_alcance": 50, "passo_dano": 80, "passo_recarga": 30}, "errante", "catacumba"],
	["Anel da Última Hora", "anel", "sombria", {"dano": 6, "vida": 25, "roubo": 3}, "O ponteiro parou.",
			{"teleporte_recarga": 55, "teleporte_dano": 150}, "ampulheta", "catacumba"],
	["Quebra-Mundos", "machado", "sombria", {"dano_pct": 35, "forca": 30}, "O chão lembra de cada golpe.",
			{"salto_recarga": 55, "salto_area": 70, "salto_dano": 90}, "quebra_mundos", "forja"],
	["Ceifador de Cinzas", "machado", "dourada", {"dano_pct": 30, "roubo": 3, "forca": 25}, "Tudo que ele toca vira lenha.",
			{"chamas_circulo": 1, "chamas_alcance": 45, "chamas_queima": 100}, "ceifador", "forja"],
	["Sede Carmesim", "adaga", "sombria", {"roubo": 7, "dano": 9, "dano_pct": 20}, "Nunca está limpa.",
			{"execucao_dano": 90, "execucao_recarga": 45}, "carmesim", "forja"],
	["Punhos do Algoz", "luvas", "sombria", {"dano_pct": 25, "velocidade": 18}, "Não tremem.",
			{"adrenalina_tempo": 80, "adrenalina_recarga": 35}, "algoz", "forja"],
	["Estrela Caída", "cajado", "sombria", {"dano_pct": 40, "inteligencia": 25}, "O céu deve uma a você.",
			{"meteoro_extra": 2, "meteoro_area": 30, "meteoro_recarga": 30}, "estrela", "forja"],
	["Olho do Vigia", "elmo", "sombria", {"achado": 30, "mana": 30, "regen_mana": 3}, "Enxerga o que os outros largam.",
			{"misseis_extra": 3, "misseis_dano": 30}, "prisma", "cristal"],
	["Coroa Prismática", "peitoral", "dourada", {"vida": 35, "mana": 45, "res_todas": 10}, "Cada face devolve um golpe.",
			{"nova_a_area": 50, "nova_a_dano": 70, "nova_a_recarga": 30}, "coroa", "cristal"],
	["Arco Estilhaçado", "arco", "dourada", {"dano_pct": 30, "velocidade": 15}, "Quebrado em mil, acerta em mil.",
			{"salva_extra": 4, "salva_dano": 40}, "estilhacado", "cristal"],
	["Dança de Aço", "luvas", "ferro", {"velocidade": 15, "dano": 5}, "Não há passo errado.",
			{"redemoinho_extra": 2, "redemoinho_area": 35}, "danca", "escavacao"],
	["Arco do Escavador", "arco", "ferro", {"dano_pct": 40, "dano": 8}, "Abre túneis em carne.",
			{"poderoso_dano": 80, "poderoso_extra": 2}, "escavador", "escavacao"],
	["Sinete do Rei Cego", "sinete", "dourada", {"achado": 25, "res_todas": 8}, "Ele pagava sem contar.",
			{"flecha_extra": 2, "flecha_perfura": 1}, "cego", "escavacao"],
	["Botas do Batedor", "botas", "ferro", {"movimento": 20, "defesa": 12}, "Já saiu antes de você ver.",
			{"recuo_recarga": 55, "recuo_alcance": 45}, "batedor", "escavacao"],
	["Redemoinho", "maca", "ferro", {"dano_pct": 20, "forca": 20, "agilidade": 15}, "Ninguém sai de perto.",
			{"giro_puxa": 1, "giro_area": 25}, "redemoinho", "calabouco"],
	["Elmo do Cometa", "elmo", "ferro", {"defesa": 18, "vida": 25}, "Cai do céu de cabeça.",
			{"investida_explode": 3, "investida_dano": 60}, "cometa", "calabouco"],
	["Grilhões da Tormenta", "cajado", "dourada", {"dano_pct": 30, "inteligencia": 25, "conjuracao": 12}, "Prende um no outro.",
			{"raio_e_extra": 5, "raio_e_dano": 45}, "grilhoes", "calabouco"],
	["Correntes do Carcereiro", "peitoral", "sombria", {"vida": 40, "defesa": 20, "res_raio": 20}, "Giram sozinhas à noite.",
			{"tempestade_extra": 3, "tempestade_tempo": 50}, "carcereiro", "calabouco"],
	["Capuz do Aguaceiro", "elmo", "dourada", {"mana": 25, "res_raio": 25, "dano": 4}, "Nunca chove só um pouco.",
			{"chuva_f_area": 40, "chuva_f_tempo": 60, "chuva_f_dano": 40}, "aguaceiro", "calabouco"],
	["Martelo do Julgamento", "martelo", "dourada", {"dano_pct": 30, "forca": 20, "inteligencia": 15}, "A luz não pede licença.",
			{"raio_explode": 2, "raio_dano": 60}, "julgamento", "salao"],
	["Égide Viva", "peitoral", "dourada", {"vida": 45, "defesa": 15, "res_todas": 10}, "Respira junto com quem a veste.",
			{"escudo_queima": 3, "escudo_tempo": 60}, "egide", "salao"],
	["Luvas da Tormenta", "luvas", "dourada", {"velocidade": 12, "dano": 4}, "Cada volta estala o ar.",
			{"giro_raios": 3}, "tormenta", "salao"],
	["Juízo de Aldren", "arma", "dourada", {"dano_pct": 45, "velocidade": 15, "forca": 25}, "A sentença chega antes do trovão.",
			{"martelo_divino_extra": 2, "martelo_divino_dano": 50}, "aldren", "salao"],
	["Lágrima da Santa", "amuleto", "dourada", {"regen_vida": 3, "regen_mana": 3, "res_todas": 15}, "Uma só bastou.",
			{"cura_dano": 60, "cura_recarga": 40}, "lagrima", "salao"],
	["Aurora Real", "elmo", "dourada", {"vida": 30, "mana": 30, "res_todas": 10}, "Amanhece quando o rei quer.",
			{"nova_area": 40, "nova_dano": 70}, "aurora", "salao"],
	# Ato 2: um para cada chefe, ja com os numeros do ato (nao saem "Ascendidos").
	["Costela do Gigante", "maca", "ferro", {"dano_pct": 40, "vida": 55, "forca": 30}, "O resto dele ainda procura.",
			{"consagracao_area": 40, "consagracao_dano": 50, "consagracao_tempo": 40}, "costela", "tumulo"],
	["Papo da Salamandra", "amuleto", "dourada", {"res_fogo": 40, "vida": 45, "dano": 8}, "Não aperte.",
			{"granada_extra": 2, "granada_dano": 50, "granada_area": 30}, "papo", "vulcao"],
	["Patas da Matriarca", "botas", "sombria", {"movimento": 22, "res_maldito": 35, "vida": 40}, "Ela andava em oito. Sobraram duas.",
			{"espinhos_extra": 2, "espinhos_dano": 80, "espinhos_alcance": 30}, "matriarca", "ninho"],
	["Presa de Fenrir", "cajado", "sombria", {"dano_pct": 48, "inteligencia": 38, "conjuracao": 15}, "O uivo ainda está preso nela.",
			{"nevasca_area": 40, "nevasca_dano": 50, "nevasca_recarga": 25}, "fenrir", "caverna_gelo"],
	["Máscara Vazia", "elmo", "sombria", {"mana": 55, "res_maldito": 35, "inteligencia": 25}, "Quem olha dentro esquece o próprio rosto.",
			{"singular_area": 40, "singular_dano": 50, "singular_recarga": 30}, "mascara", "abismo"],
	["Cutelo do Açougueiro", "adaga", "ferro", {"dano_pct": 48, "roubo": 5, "velocidade": 14}, "Corta na ida. Cobra na volta.",
			{"chakram_extra": 1, "chakram_dano": 35}, "cutelo", "poco"],
	["Arco do Geodo", "arco", "dourada", {"dano_pct": 48, "destreza": 35, "velocidade": 10}, "Cada caco quer ser uma flecha.",
			{"estilhaco_extra": 1, "estilhaco_dano": 30, "estilhaco_area": 30}, "geodo", "geodo"],
	["Núcleo Primordial", "anel", "ferro", {"mana": 50, "regen_mana": 5, "dano": 8}, "Ainda calcula.",
			{"orbe_a_extra": 1, "orbe_a_dano": 35}, "nucleo", "fundicao"],
	["Garras do Arauto", "luvas", "sombria", {"velocidade": 20, "dano": 9, "res_raio": 35}, "O vento sai de entre os dedos.",
			{"ciclone_extra": 8, "ciclone_dano": 50, "ciclone_area": 30}, "arauto", "olho"],
	["Halo de Azrael", "elmo", "dourada", {"vida": 55, "mana": 45, "res_todas": 16}, "Caiu junto. Não se apagou.",
			{"nova_extra": 2, "nova_dano": 25, "nova_recarga": 40}, "halo", "catedral"],
	# Ladino: joias, uma segunda opcao para habilidades que antes so tinham adaga.
	["Aro das Mil Facas", "anel", "ferro", {"dano": 6, "agilidade": 20, "critico_dano": 15}, "Conte os dedos. Conte as facas.",
			{"laminas_extra": 3, "laminas_dano": 30}, "milfacas", "escavacao"],
	["Peçonha Engarrafada", "amuleto", "dourada", {"vida": 30, "res_maldito": 25, "dano": 5}, "A rolha é a única coisa entre vocês.",
			{"veneno_dano": 60, "veneno_tempo": 80}, "peconha", "lodacal"],
	["Sinete do Carrasco", "sinete", "sombria", {"dano": 8, "roubo": 3, "vida": 20}, "Carimba uma vez por pescoço.",
			{"execucao_recarga": 50, "execucao_dano": 50}, "algozsinete", "forja"],
	# Arqueiro: joias para a Armadilha de Espinhos (junto da Mandibula de Ferro, ela passa a ser uma build de verdade).
	["Gatilho de Geada", "anel", "dourada", {"destreza": 20, "vida": 25}, "Nunca dispara no tempo de ninguém.",
			{"armadilha_recarga": 55, "armadilha_area": 30}, "gatilho", "ossario"],
	["Presa de Urso", "amuleto", "ferro", {"vida": 40, "destreza": 15, "dano": 5}, "Já pegou coisa maior que você.",
			{"armadilha_extra": 2, "armadilha_dano": 80}, "presaurso", "cristal"],
	["Sinete do Caça-Ratos", "sinete", "ferro", {"achado": 20, "agilidade": 15, "dano": 4}, "Cada ratoeira com o nome de um rei.",
			{"armadilha_extra": 1, "armadilha_dano": 40, "armadilha_tempo": 80}, "cacaratos", "escavacao"],
	# Arqueiro: joias para a Granada de Polvora, que e magica (dano magico nas joias).
	["Pavio Curto", "anel", "dourada", {"mag_pct": 40, "destreza": 15, "vida": 20}, "Já estava aceso quando você o pôs.",
			{"granada_recarga": 70, "granada_area": 40}, "pavio", "toca"],
	["Sinete do Sapador", "sinete", "sombria", {"mag": 30, "mag_pct": 50, "dano": 6}, "O barril mais caro da mina.",
			{"granada_extra": 3, "granada_dano": 100}, "sapador", "forja"],
	# Joias para as builds que ficavam para tras (so caem depois que o icone do ChatGPT existe).
	["Sinete da Viúva Negra", "sinete", "sombria", {"dano": 7, "agilidade": 15, "vida": 20}, "Oito pernas, oito lâminas.",
			{"laminas_extra": 2, "laminas_dano": 60}, "viuvanegra", "cripta"],
	["Espelho Rachado", "amuleto", "sombria", {"vida": 30, "agilidade": 20, "dano": 5}, "Cada caco ainda olha para você.",
			{"clones_extra": 2, "clones_tempo": 50}, "espelho", "cripta"],
	["Aro do Bumerangue", "anel", "ferro", {"dano": 6, "agilidade": 15, "vida": 20}, "Tudo o que vai, volta. Mais afiado.",
			{"chakram_extra": 2, "chakram_dano": 50}, "bumerangue", "escavacao"],
	["Pena do Vendaval", "amuleto", "dourada", {"vida": 35, "destreza": 20, "dano": 5}, "Solta uma, caem cem.",
			{"salva_extra": 3, "salva_dano": 50}, "penavendaval", "calabouco"],
	["Sinete do Gigante", "sinete", "ferro", {"dano": 8, "destreza": 15, "vida": 20}, "A corda dele era uma árvore.",
			{"poderoso_extra": 2, "poderoso_dano": 60}, "gigante", "salao"],
	["Brasa de Pólvora", "anel", "dourada", {"dano": 6, "destreza": 15, "res_fogo": 20}, "Nunca apaga. Só espera.",
			{"explosiva_area": 50, "explosiva_dano": 80}, "brasapolvora", "toca"],
	["Sinete do Engenheiro", "sinete", "ferro", {"dano": 6, "destreza": 15, "vida": 20}, "Montada em três segundos. Desmontada nunca.",
			{"balestra_extra": 1, "balestra_dano": 50, "trovejante_dano": 50}, "engenheiro", "forja"],
	["Para-raios Partido", "amuleto", "sombria", {"mag_pct": 40, "inteligencia": 20, "vida": 25}, "Já não segura. Só distribui.",
			{"raio_e_extra": 4, "raio_e_dano": 70}, "pararaios", "calabouco"],
	["Astrolábio Quebrado", "anel", "dourada", {"mag": 20, "inteligencia": 20, "conjuracao": 8}, "Mede o céu. Depois derruba.",
			{"estrelas_dano": 80, "estrelas_tempo": 40, "sopro_dano": 50}, "astrolabio", "olho"],
	["Sinete do Inquisidor", "sinete", "dourada", {"mag": 25, "mag_pct": 40, "vida": 20}, "Lê a sentença antes do crime.",
			{"lanca_extra": 1, "cruz_dano": 60, "sentenca_dano": 40}, "inquisidor", "catedral"],
	# O premio do Chefe Mundial: serve a todas as classes (nada aqui muda uma habilidade so).
	["Coração do Devorador", "amuleto", "sombria", {"habilidades": 2, "dano_pct": 45, "vida_pct": 20, "res_todas": 20,
			"critico_dano": 40, "roubo": 4, "dano_chefe": 30}, "Ainda bate. Só não é mais dele.", {}, "devorador", "mundial"],
]
## Chance de o Coracao do Devorador vir no bau pessoal do Chefe Mundial (o 1o do placar tem o dobro).
const DEVOURER_CHANCE := 0.12


## Unicos novos ficam fora dos drops ate o icone (feito no ChatGPT) estar no jogo.
static func unique_ready(index: int) -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/unico_%s.png" % UNIQUES[index][6])

## Quantos engastes cada tipo aceita (os outros nao aceitam). "arma" e a de uma mao.
const MAX_SOCKETS := {"elmo": 2, "peitoral": 6, "arma": 3}
const TWO_HANDED_SOCKETS := 6
const STAFF_SOCKETS := 3         # o cajado ocupa so 2 espacos: mais que isso nao cabe bem no desenho
## Por raridade: [chance de vir com engastes, maximo sorteado]
const SOCKET_ODDS := {"comum": [0.35, 6], "magico": [0.2, 4], "raro": [0.15, 3], "conjunto": [0.2, 2], "unico": [0.2, 2]}
## O maximo que ja cai no item cresce com o nivel dele: [nivel, engastes]. Os 6 so no fim do jogo.
const SOCKETS_BY_LEVEL := [[20, 6], [18, 5], [14, 4], [8, 3], [1, 2]]

const REFINE_COST := 3           # gemas iguais para fazer uma do grau seguinte (a divina so sai assim)

const ORB_STACK := 10
const CORE_STACK := 10
## O martelinho da forja desmancha um item e da 1 fragmento por engaste; SHARD_COST fragmentos viram 1 Orbe de Engaste.
const SHARD_COST := 10
const SHARD_STACK := 999
## Bonus que a corrupcao pode dar: bonus -> [minimo, maximo]
const CORRUPT_WEAPON := {"dano_pct": [20, 40], "velocidade": [10, 18], "roubo": [3, 6], "dano": [6, 14]}
const CORRUPT_ARMOR := {"res_todas": [8, 16], "vida": [25, 50], "mana": [20, 40], "regen_vida": [2, 4], "defesa": [10, 30], "achado": [15, 30]}

const GRADES := ["lascad", "polid", "perfeit", "divin"]
const DIVINE := 3               # o grau que brilha
## gema -> nome, genero, cor, bonus na arma e na armadura, valores por grau
const GEMS := {
	"rubi": {"name": "Rubi", "end": "o", "color": Color(0.95, 0.25, 0.25), "weapon": ["dano", [3, 6, 10, 16]], "armor": ["res_fogo", [10, 18, 28, 40]]},
	"safira": {"name": "Safira", "end": "a", "color": Color(0.35, 0.55, 1.0), "weapon": ["mana_abate", [3, 5, 8, 12]], "armor": ["res_gelo", [10, 18, 28, 40]]},
	"topazio": {"name": "Topázio", "end": "o", "color": Color(1.0, 0.82, 0.2), "weapon": ["achado", [10, 18, 28, 42]], "armor": ["res_raio", [10, 18, 28, 40]]},
	"esmeralda": {"name": "Esmeralda", "end": "a", "color": Color(0.25, 0.9, 0.45), "weapon": ["velocidade", [5, 8, 12, 18]], "armor": ["res_maldito", [10, 18, 28, 40]]},
	"ametista": {"name": "Ametista", "end": "a", "color": Color(0.75, 0.4, 0.95), "weapon": ["roubo", [1, 2, 3, 5]], "armor": ["defesa", [6, 12, 20, 32]]},
	"diamante": {"name": "Diamante", "end": "o", "color": Color(0.85, 0.95, 1.0), "weapon": ["dano_pct", [6, 12, 20, 32]], "armor": ["vida", [10, 20, 35, 55]]},
	"opala": {"name": "Opala", "end": "a", "color": Color(1.0, 0.75, 0.92), "weapon": ["conjuracao", [5, 8, 12, 18]], "armor": ["es", [10, 18, 28, 45]]},
}


## As gemas que ja tem desenho (arte do ChatGPT); as outras ainda nao entram no jogo.
static func gem_ids() -> Array:
	return GEMS.keys().filter(func(id): return ResourceLoader.exists("res://assets/ui/icones/gema_%s_0.png" % id))

## Reliquias de atributo: engastam como as gemas e valem o mesmo na arma e na armadura.
## atributo -> nome, genero e cor
const RELICS := {
	"forca": {"name": "Chifre", "end": "o", "color": Color(1.0, 0.45, 0.2)},
	"agilidade": {"name": "Pena", "end": "a", "color": Color(0.35, 0.9, 0.4)},
	"destreza": {"name": "Garra", "end": "a", "color": Color(1.0, 0.75, 0.25)},
	"vitalidade": {"name": "Coração", "end": "o", "color": Color(0.92, 0.22, 0.38)},
	"inteligencia": {"name": "Olho", "end": "o", "color": Color(0.35, 0.6, 1.0)},
}
const RELIC_VALUES := [5, 10, 15, 25]      # por grau: lascada, polida, perfeita, divina


static func relics_ready() -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/reliquia_forca_0.png")


static func make_relic(attribute: String, grade: int) -> Dictionary:
	var info: Dictionary = RELICS[attribute]
	var title := "%s %s%s de %s" % [info.name, GRADES[grade].capitalize(), info.end, ATTRIBUTES[attribute].name]
	var item := _stone("reliquia", title, "reliquia_%s_%d" % [attribute, grade])
	item["relic"] = attribute
	item["grade"] = grade
	item.color = info.color
	return item


## runa -> [bonus na arma, bonus na armadura]
const RUNES := {
	"Ka": [{"dano_pct": 5}, {"dano_pct": 5}],
	"Vor": [{"vida": 15}, {"vida": 15}],
	"Ush": [{"mana": 15}, {"mana": 15}],
	"Ren": [{"defesa": 10}, {"defesa": 10}],
	"Tal": [{"velocidade": 6}, {"movimento": 6}],
	"Mor": [{"roubo": 2}, {"res_todas": 5}],
	"Zel": [{"achado": 12}, {"achado": 12}],
	"Ith": [{"res_todas": 6}, {"res_todas": 6}],
}

## Palavras runicas: runas na ordem certa, num item comum com exatamente aquele numero de engastes.
const RUNEWORDS := {
	"Aurora": {"runes": ["Ka", "Vor"], "mods": {"dano_pct": 20, "vida": 40, "res_todas": 10}},
	"Silêncio": {"runes": ["Ush", "Zel"], "mods": {"mana": 40, "regen_mana": 3, "achado": 25}},
	"Juramento": {"runes": ["Ren", "Ith", "Mor"], "mods": {"defesa": 40, "res_todas": 20, "roubo": 4}},
}

## Quanto o mercador paga: valor da raridade, vezes o material, mais bonus e engastes.
const PRICES := {"comum": 8, "magico": 30, "raro": 80, "conjunto": 200, "unico": 320, "runa": 45}
const GEM_PRICES := [15, 45, 120, 360]
const MOD_PRICE := 5
const SOCKET_PRICE := 10
const RUNEWORD_PRICE := 300
## O que o mercador cobra: pergaminhos (quantos -> preco) e itens basicos (vezes o valor de venda).
const SCROLL_OFFERS := [[1, 40], [5, 180]]
const BUY_FACTOR := 5
const SHOP_KINDS := ["elmo", "peitoral", "luvas", "calcas", "botas", "arma", "adaga", "maca", "machado", "martelo", "arco", "cajado", "amuleto", "anel", "sinete"]

const OFF_HAND := 0.6          # quanto do dano base da segunda espada conta
const TEMPER_STEP := 0.08      # cada +1 de tempera (forja) soma isto a armadura / escudo da base

static var _icons := {}


# -------------------------------------------------------------------- criacao

## Item de equipamento de um tipo, material e raridade. `level` libera os tiers, `act` o numero de afixos.
## `guard` escolhe a base: "armadura", "es" (escudo de energia) ou "" (sorteia, nas pecas que tem as duas).
static func make(kind_id: String, material: String, quality := "comum", level := 1, act := 1, guard := "") -> Dictionary:
	var kind: Array = KINDS[kind_id]
	var rank := MATERIAL_ORDER.find(material)
	var item := {
		"kind": kind_id,
		"slot": kind[0],
		"set": material,
		"name": kind[4][rank],
		"base": kind[4][rank],
		"size": kind[1],
		"defense": 0,
		"damage": 0,
		"ilvl": clampi(level * 2, 1, MAX_ILVL),
		"mods": {},
		"tiers": {},
		"tv": TIER_VERSION,
		"sockets": 0,
		"fill": [],
	}
	if guard == "":
		guard = "es" if quality in ["comum", "magico", "raro"] and randf() < 0.5 else "armadura"
	if guard == "es" and ES_BASE.has(kind_id):
		item.name = ES_NAMES[kind_id][rank]
		item.base = item.name
		item["es"] = 0
		item["icon"] = "es_%s_%s" % [kind_id, material]
	_set_base(item)
	_set_requirement(item)
	_paint(item, quality)
	if quality == "magico":
		var chosen := _roll_affixes(item, randi_range(1, 2), item.ilvl, 1)
		item.name = "%s %s" % [item.base, AFFIXES[chosen[0]][0]]
	elif quality == "raro":
		_roll_affixes(item, _rare_count(act), item.ilvl, MAX_SIDE)
		item.name = "%s %s" % [RARE_FIRST.pick_random(), RARE_LAST.pick_random()]
	_roll_sockets(item)
	return item


## Quanto a base de um item rende, pelo material e pelo nivel dele.
static func _base_power(item: Dictionary) -> float:
	return MATERIALS[item.set].power * (1.0 + ILVL_STEP * (item.get("ilvl", 1) - 1))


## Sorteia o dano e a armadura (ou o escudo, se a peca tiver "es") da base.
static func _set_base(item: Dictionary) -> void:
	var kind: Array = KINDS[item.kind]
	var power := _base_power(item)
	var roll := func(base: float) -> int: return roundi(base * power * randf_range(BASE_ROLL[0], BASE_ROLL[1]))
	item.damage = roll.call(kind[3])
	if item.has("es"):
		item.es = roll.call(ES_BASE[item.kind])
	else:
		item.defense = roll.call(kind[2])


static func _set_requirement(item: Dictionary) -> void:
	item["req"] = maxi(BASE_REQUIRES[MATERIAL_ORDER.find(item.set)], item.ilvl - REQ_BELOW)


static func make_unique(index: int, ascended := false) -> Dictionary:
	var info: Array = UNIQUES[index]
	var item := make(info[1], info[2], "comum", 1, 1, "armadura")
	_paint(item, "unico")
	item.name = info[0]
	# O unico proprio do Ato 2 ja nasce forte: nao ascende, so ganha a base do ato.
	var native := Campaign.act_of(info[7]) == 2
	ascended = ascended and not native
	# Nivel do chefe que solta; o ascendido e o do Ato 2.
	item.ilvl = mini(Campaign.level_of(info[7]) + (20 if ascended else 0), MAX_ILVL)
	_set_base(item)
	_set_requirement(item)
	item.mods = info[3].duplicate()
	item["flavor"] = info[4]
	if info.size() > 5:
		item["powers"] = info[5].duplicate()
		item["icon"] = "unico_" + info[6]
	if ascended:
		item.name += " Ascendido"
		item["ascended"] = true
		for mod in item.mods:
			item.mods[mod] = ceili(item.mods[mod] * ASCENDED)
	if ascended or native:
		item.defense = roundi(item.defense * ASCENDED)
		item.damage = roundi(item.damage * ASCENDED)
	item.sockets = 0
	_roll_sockets(item)
	return item


static func make_set(set_id: String, kind_id: String, level := 1) -> Dictionary:
	var info: Dictionary = SETS[set_id]
	var item := make(kind_id, info.material, "comum", level, 1, "armadura")
	_paint(item, "conjunto")
	item.name = info.pieces[kind_id][0]
	item.mods = info.pieces[kind_id][1].duplicate()
	item["group"] = set_id
	item.sockets = 0
	_roll_sockets(item)
	return item


static func make_gem(gem: String, grade: int) -> Dictionary:
	var info: Dictionary = GEMS[gem]
	var title: String = "%s %s%s" % [info.name, GRADES[grade], info.end]
	var item := _stone("gema", title, "gema_%s_%d" % [gem, grade])
	item["gem"] = gem
	item["grade"] = grade
	item.color = info.color
	return item


static func make_rune(rune: String) -> Dictionary:
	var item := _stone("runa", "Runa " + rune, "runa_" + rune.to_lower())
	item["rune"] = rune
	return item


## Sorteia um item. O nivel de quem o deixou cair e a sorte (`find`, em %) decidem a raridade.
## Unico so sai de chefe (`boss` = id da DG dele); dos outros, no lugar vem um raro.
static func random(level := 1, find := 0, minimum := "comum", boss := "", act := 1) -> Dictionary:
	if minimum == "comum":
		var loose := randf()
		if level >= Progress.ORB_FROM and loose > 1.0 - Progress.ORB_SHARE:
			return make_orb()
		if level >= Progress.ORB_FROM and loose > 1.0 - Progress.ORB_SHARE - Progress.FATE_SHARE and fate_ready():
			return make_fate_orb()
		# As faixas dos orbes raros vem logo abaixo, no topo do mesmo sorteio.
		var below := 1.0 - Progress.ORB_SHARE - Progress.FATE_SHARE - Progress.PURIFY_SHARE
		if level >= Progress.ORB_FROM and loose > below and loose <= below + Progress.PURIFY_SHARE:
			return make_cleanse_orb()
		if level >= Progress.ORB_FROM and loose > below - Progress.EXALT_SHARE and loose <= below:
			return make_exalt_orb()
		var seal_top := below - Progress.EXALT_SHARE
		if level >= Progress.ORB_FROM and loose > seal_top - Progress.SEAL_SHARE and loose <= seal_top and seal_ready():
			return make_seal_orb()
		var add_top := seal_top - Progress.SEAL_SHARE
		if level >= Progress.ORB_FROM and loose > add_top - Progress.ADD_SHARE and loose <= add_top and add_ready():
			return make_add_orb()
		if loose < Progress.RUNE_SHARE:
			return make_rune(RUNES.keys().pick_random())
		if loose < Progress.RUNE_SHARE + Progress.GEM_SHARE:
			return make_gem(gem_ids().pick_random(), Progress.roll_grade(level))
		if loose < Progress.RUNE_SHARE + Progress.GEM_SHARE + Progress.RELIC_SHARE and relics_ready():
			return make_relic(RELICS.keys().pick_random(), Progress.roll_grade(level))
	var quality := Progress.roll_quality(level, find)
	if minimum == "magico" and quality == "comum":
		quality = "magico"
	if minimum == "raro" and quality in ["comum", "magico"]:
		quality = "raro"
	if quality == "unico":
		var pool := uniques_of(boss)
		if not pool.is_empty() and randf() < Progress.BOSS_UNIQUE:
			return make_unique(pool.pick_random(), Campaign.act_of(boss) == 2)
		quality = "raro"
	if quality == "conjunto":
		var set_id: String = SETS.keys().pick_random()
		return make_set(set_id, SETS[set_id].pieces.keys().pick_random(), level)
	return make(KINDS.keys().pick_random(), Progress.roll_material(level, quality), quality, level, act)


static func price(item: Dictionary) -> int:
	if item.kind == "pergaminho":
		return 15 * item.get("stack", 1)
	if item.kind == "orbe":
		return {"orbe_engaste": 200, "orbe_destino": 150, "orbe_exaltacao": 3000, "orbe_purificacao": 600, "orbe_selo": 500, "orbe_criacao": 400}.get(item.icon, 60) * item.get("stack", 1)
	if item.kind == "fragmento":
		return 8 * item.get("stack", 1)
	if item.kind == "nucleo":
		return 100 * item.get("stack", 1)
	if item.kind == "essencia":
		return 60 * item.get("stack", 1)
	if item.quality in ["gema", "reliquia"]:
		return GEM_PRICES[item.grade] * item.get("stack", 1)
	if item.quality == "runa":
		return PRICES.runa * item.get("stack", 1)
	var power: float = MATERIALS[item.set].power
	var value: float = PRICES[item.quality] * power + item.mods.size() * MOD_PRICE + item.sockets * SOCKET_PRICE
	for id in item.get("tiers", {}):
		value += (TIER_FROM.size() - int(item.tiers[id])) * MOD_PRICE * 2
	for stone in item.fill:
		value += price(stone) * 0.5
	if item.has("runeword"):
		value += RUNEWORD_PRICE
	value += item.get("temper", 0) * 25
	return roundi(value)


## O que o mercador cobra por um item da vitrine.
static func shop_price(item: Dictionary) -> int:
	if item.kind == "pergaminho":
		for offer in SCROLL_OFFERS:
			if offer[0] == item.get("stack", 1):
				return offer[1]
	return price(item) * BUY_FACTOR


## O mercador vende pergaminhos e todos os tipos, em cada material ate o da jornada (do mais fraco ao
## mais forte). Se nao couber na vitrine, saem os mais fracos.
static func shop_stock(material: String, room := 49) -> Array:
	var gear: Array = []
	for rank in MATERIAL_ORDER.find(material) + 1:
		for kind in SHOP_KINDS:
			gear.append(make(kind, MATERIAL_ORDER[rank], "comum", 1, 1, "armadura"))
			if ES_BASE.has(kind):
				gear.append(make(kind, MATERIAL_ORDER[rank], "comum", 1, 1, "es"))
	var stock: Array = SCROLL_OFFERS.map(func(offer): return make_scroll(offer[0]))
	stock.append_array(gear.slice(maxi(gear.size() - (room - stock.size()), 0)))
	return stock


static func two_handed(item: Dictionary) -> bool:
	return item.get("kind", "") in TWO_HANDED


## Chave de uma pedra (a mesma do icone): pedras iguais se empilham na aba do bau.
static func key_of(stone: Dictionary) -> String:
	return stone.icon


## Os consumiveis, na ordem em que aparecem na aba deles no bau. A chave e o nome do icone.
const CONSUMABLES := ["pergaminho", "orbe_corrompido", "orbe_engaste", "orbe_destino", "orbe_exaltacao", "orbe_purificacao", "orbe_selo", "orbe_criacao", "fragmento_engaste", "forja_nucleo", "essencia_ascensao"]


static func from_key(key: String) -> Dictionary:
	match key:
		"pergaminho": return make_scroll(1)
		"orbe_corrompido": return make_orb(1)
		"orbe_engaste": return make_socket_orb(1)
		"orbe_destino": return make_fate_orb(1)
		"orbe_exaltacao": return make_exalt_orb(1)
		"orbe_purificacao": return make_cleanse_orb(1)
		"orbe_selo": return make_seal_orb(1)
		"orbe_criacao": return make_add_orb(1)
		"fragmento_engaste": return make_shard(1)
		"forja_nucleo": return make_core(1)
		"essencia_ascensao": return make_essence(1)
	var parts := key.split("_")
	if parts[0] == "gema":
		return make_gem(parts[1], int(parts[2]))
	if parts[0] == "reliquia":
		return make_relic(parts[1], int(parts[2]))
	return make_rune(parts[1].capitalize())


const SCROLL_STACK := 10
const STONE_STACK := 20           # pedras iguais por espaco: mesma gema e grau, ou mesma runa

## Pergaminho de portal: item da mochila, empilha ate SCROLL_STACK. Botao direito abre o portal.
static func make_scroll(count := 1) -> Dictionary:
	var item := {
		"kind": "pergaminho", "slot": "consumivel", "set": "", "name": "Pergaminho de Portal", "base": "Pergaminho de Portal",
		"icon": "pergaminho", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "comum")
	return item


## Orbe Corrompido: botao direito ativa, esquerdo no equipamento corrompe. Empilha ate ORB_STACK.
static func make_orb(count := 1) -> Dictionary:
	var item := {
		"kind": "orbe", "slot": "consumivel", "set": "", "name": "Orbe Corrompido", "base": "Orbe Corrompido",
		"icon": "orbe_corrompido", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "orbe")
	return item


## O Orbe do Destino so entra no jogo quando o desenho dele existir (arte gerada no ChatGPT).
static func fate_ready() -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/orbe_destino.png")


## Orbe do Destino: na forja, troca um unico afixo da armadura por outro sorteado.
static func make_fate_orb(count := 1) -> Dictionary:
	var item := {
		"kind": "orbe", "slot": "consumivel", "set": "", "name": "Orbe do Destino", "base": "Orbe do Destino",
		"icon": "orbe_destino", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "orbe_destino")
	return item


## Nucleo de Chefe: material raro da forja. Fica na mochila ou no bau e pode ser trocado entre jogadores.
static func make_core(count := 1) -> Dictionary:
	var item := {
		"kind": "nucleo", "slot": "consumivel", "set": "", "name": "Núcleo de Chefe", "base": "Núcleo de Chefe",
		"icon": "forja_nucleo", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "nucleo")
	return item


## Essencia de Ascensao: o Mestre Aldo pede para ascender uma habilidade (Ascension). So entra no jogo
## quando o desenho dela existir (arte gerada no ChatGPT); ate la a ascensao pede Fragmentos de Engaste.
const ESSENCE_STACK := 99


static func essence_ready() -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/essencia_ascensao.png")


static func make_essence(count := 1) -> Dictionary:
	var item := {
		"kind": "essencia", "slot": "consumivel", "set": "", "name": "Essência de Ascensão", "base": "Essência de Ascensão",
		"icon": "essencia_ascensao", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "essencia")
	return item


## Pedaco que sobra de um item reciclado.
static func make_shard(count := 1) -> Dictionary:
	var item := {
		"kind": "fragmento", "slot": "consumivel", "set": "", "name": "Fragmento de Engaste", "base": "Fragmento de Engaste",
		"icon": "fragmento_engaste", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "fragmento")
	return item


## Orbe de Engaste: botao direito ativa, esquerdo no equipamento abre mais um engaste.
static func make_socket_orb(count := 1) -> Dictionary:
	var item := {
		"kind": "orbe", "slot": "consumivel", "set": "", "name": "Orbe de Engaste", "base": "Orbe de Engaste",
		"icon": "orbe_engaste", "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, "orbe_engaste")
	return item


## Orbe da Exaltacao: tenta dar um afixo a mais, apostando o item.
static func make_exalt_orb(count := 1) -> Dictionary:
	return _rare_orb("Orbe da Exaltação", "orbe_exaltacao", count)


## Orbe da Purificacao: tira a corrupcao para uma nova tentativa.
static func make_cleanse_orb(count := 1) -> Dictionary:
	return _rare_orb("Orbe da Purificação", "orbe_purificacao", count)


## O Orbe do Selo so entra no jogo quando o desenho dele existir (arte gerada no ChatGPT).
static func seal_ready() -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/orbe_selo.png")


## Orbe do Selo: no inventario, sela um afixo do item para sempre (forja, Destino e exaltacao nao mexem nele).
static func make_seal_orb(count := 1) -> Dictionary:
	return _rare_orb("Orbe do Selo", "orbe_selo", count)


## Os afixos sorteados do item, na ordem das dicas (os que o Orbe do Selo pode selar).
static func sealable_affixes(item: Dictionary) -> Array:
	return MOD_TEXT.keys().filter(func(id): return item.get("mods", {}).has(id) and item.get("tiers", {}).has(id) and TIERS.has(id))


## "" = pode selar; senao o motivo.
static func why_not_seal(item: Dictionary) -> String:
	if item.is_empty() or item.slot in ["engaste", "consumivel"]:
		return "Isso não pode ser selado"
	if item.has("sealed"):
		return "Esse item já tem um afixo selado"
	if sealable_affixes(item).is_empty():
		return "Esse item não tem afixos para selar"
	return ""


static func can_seal(item: Dictionary) -> bool:
	return why_not_seal(item) == ""


## Sela o afixo `id`: ele fica no item para sempre. Um selo por item.
static func seal(item: Dictionary, id: String) -> void:
	item["sealed"] = id


## O Orbe da Criacao precisa do desenho dele (arte gerada no ChatGPT).
static func add_ready() -> bool:
	return ResourceLoader.exists("res://assets/ui/icones/orbe_criacao.png")


## Orbe da Criacao: no inventario, poe mais um afixo sorteado na peca, ate completar 6 (3 prefixos e 3 sufixos).
static func make_add_orb(count := 1) -> Dictionary:
	return _rare_orb("Orbe da Criação", "orbe_criacao", count)


## Os afixos que ainda podem entrar: servem na peca, ela nao tem e ha vaga no lado deles.
static func add_pool(item: Dictionary) -> Array:
	var sides := {true: 0, false: 0}
	for id in item.mods:
		sides[id in PREFIXES] += 1
	return AFFIXES.keys().filter(func(id): return not item.mods.has(id) and sides[id in PREFIXES] < MAX_SIDE and _fits(item, id))


## "" = pode receber; senao o motivo.
static func why_not_add(item: Dictionary) -> String:
	if item.is_empty() or item.slot in ["engaste", "consumivel"]:
		return "Isso não recebe afixos"
	if item.get("corrupted", false):
		return "Item corrompido: purifique antes"
	if item.quality in ["unico", "conjunto"]:
		return "Únicos e peças de conjunto têm bônus fixos"
	if item.has("runeword"):
		return "Palavra rúnica não recebe afixos"
	if item.mods.size() >= MAX_SIDE * 2:
		return "Esse item já tem os 6 afixos"
	if add_pool(item).is_empty():
		return "Não há outro afixo que caiba nesse item"
	return ""


## Poe um afixo sorteado (tier pelo nivel do item). A peca branca vira magica e, com 3, rara.
static func add_affix(item: Dictionary) -> String:
	var id: String = add_pool(item).pick_random()
	var tier := roll_tier(item.get("ilvl", 1))
	if not item.has("tiers"):
		item["tiers"] = {}
	item.mods[id] = randi_range(TIERS[id][tier - 1][0], TIERS[id][tier - 1][1])
	item.tiers[id] = tier
	if item.mods.size() >= 3 and item.quality != "raro":
		_paint(item, "raro")
		item.name = "%s %s" % [RARE_FIRST.pick_random(), RARE_LAST.pick_random()]
	elif item.quality == "comum":
		_paint(item, "magico")
		item.name = "%s %s" % [item.base, AFFIXES[id][0]]
	return id


static func _rare_orb(title: String, id: String, count: int) -> Dictionary:
	var item := {
		"kind": "orbe", "slot": "consumivel", "set": "", "name": title, "base": title,
		"icon": id, "size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [], "stack": count,
	}
	_paint(item, id)
	return item


## O orbe tem o que fazer neste item?
static func orb_fits(orb: Dictionary, item: Dictionary) -> bool:
	if item.is_empty():
		return false
	match orb.icon:
		"orbe_exaltacao":
			return can_exalt(item)
		"orbe_purificacao":
			return can_cleanse(item)
		"orbe_engaste":
			return can_add_socket(item)
		"orbe_selo":
			return can_seal(item)
		"orbe_criacao":
			return why_not_add(item) == ""
	return can_corrupt(item)


static func can_add_socket(item: Dictionary) -> bool:
	return can_corrupt(item) and not item.has("runeword") and item.sockets < max_sockets(item)


static func _stone(quality: String, title: String, icon_name: String) -> Dictionary:
	var item := {
		"kind": quality, "slot": "engaste", "set": "", "name": title, "base": title, "icon": icon_name,
		"size": Vector2i(1, 1), "defense": 0, "damage": 0, "mods": {}, "sockets": 0, "fill": [],
	}
	_paint(item, quality)
	return item


static func _paint(item: Dictionary, quality: String) -> void:
	var info: Dictionary = QUALITIES[quality]
	item["quality"] = quality
	item["rarity"] = info.label
	item["tier"] = info.tier
	item["color"] = info.color


## Sorteia `count` afixos diferentes que combinam com a peca; devolve quais sairam.
static func _roll_affixes(item: Dictionary, count: int, level: int, per_side: int) -> Array:
	var options := AFFIXES.keys().filter(func(id): return _fits(item, id))
	options.shuffle()
	var chosen: Array = []
	var sides := {true: 0, false: 0}      # prefixos / sufixos ja sorteados
	for id in options:
		var prefix: bool = id in PREFIXES
		if chosen.size() < count and sides[prefix] < per_side:
			sides[prefix] += 1
			chosen.append(id)
	for id in chosen:
		var tier := roll_tier(level)
		var span: Array = TIERS[id][tier - 1]
		item.mods[id] = randi_range(span[0], span[1])
		item.tiers[id] = tier
	return chosen


## Peca de armadura so sorteia a defesa da propria base; joia sorteia as duas.
static func _fits(item: Dictionary, id: String) -> bool:
	if item.slot == "arma":
		return id in WEAPON_AFFIXES[item.kind]
	if item.slot not in AFFIXES[id][1]:
		return false
	if ES_BASE.has(item.kind):
		var shielded: bool = item.get("es", 0) > 0
		if id in ["defesa", "defesa_pct"]:
			return not shielded
		if id in ["es", "es_pct"]:
			return shielded
	return true


static func _rare_count(act: int) -> int:
	var table: Array = RARE_COUNTS[clampi(act, 1, RARE_COUNTS.size())]
	var total := 0
	for entry in table:
		total += entry[1]
	var roll := randi() % total
	for entry in table:
		roll -= entry[1]
		if roll < 0:
			return entry[0]
	return 3


## Tier (1 a 5) de um afixo num item do nivel dado: os melhores so saem em niveis altos e continuam raros.
static func roll_tier(level: int) -> int:
	# Quanto mais alto o nivel do item, mais pesam os tiers bons e menos os ruins.
	var weights := [2.0 + 0.8 * (level - TIER_FROM[0]), 5.0 + 0.625 * (level - TIER_FROM[1]),
			10.0 + 0.5 * (level - TIER_FROM[2]), maxf(45.0 - 0.4 * level, 15.0), maxf(60.0 - level, 8.0)]
	var total := 0.0
	for i in weights.size():
		if level < TIER_FROM[i]:
			weights[i] = 0.0
		total += weights[i]
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return i + 1
	return TIER_FROM.size()


static func _roll_sockets(item: Dictionary) -> void:
	var top := max_sockets(item)
	if top == 0:
		return
	var odds: Array = SOCKET_ODDS[item.quality]
	if randf() >= odds[0]:
		return
	top = mini(top, odds[1])
	for step in SOCKETS_BY_LEVEL:
		if item.get("ilvl", 1) >= step[0]:
			top = mini(top, step[1])
			break
	# Muitos engastes sao mais raros que poucos.
	item.sockets = mini(1 + int(pow(randf(), 1.6) * top), top)


static func max_sockets(item: Dictionary) -> int:
	if item.get("kind", "") == "cajado":
		return STAFF_SOCKETS
	if two_handed(item):
		return TWO_HANDED_SOCKETS
	return MAX_SOCKETS.get(item.slot, 0)


# ------------------------------------------------------------------- corrupcao

static func can_corrupt(item: Dictionary) -> bool:
	return not item.is_empty() and item.slot not in ["engaste", "consumivel"] and not item.get("corrupted", false)


## Corrompe o item (uma vez so) e devolve a frase do que aconteceu. `roll` vai de 0 a 1.
static func corrupt(item: Dictionary, roll := randf()) -> String:
	item["corrupted"] = true
	var room: int = max_sockets(item) - item.sockets
	if roll < 0.35 and room > 0:
		var luck := randf()
		var gain := mini(1 if luck < 0.6 else (2 if luck < 0.9 else 3), room)
		item.sockets += gain
		return "Corrupção: +%d engaste%s" % [gain, "s" if gain > 1 else ""]
	if roll < 0.65:
		var table: Dictionary = CORRUPT_WEAPON if item.slot == "arma" else CORRUPT_ARMOR
		var id: String = table.keys().pick_random()
		item["implicit"] = {id: randi_range(table[id][0], table[id][1])}
		return "Corrupção: " + _mods_line(item.implicit)
	if roll < 0.85:
		return "A corrupção não mudou nada"
	_weaken_base(item)
	return "A corrupção enfraqueceu a base do item"


# ------------------------------------------------------- exaltacao e purificacao

const EXALT_SUCCESS := 0.25
const EXALT_NOTHING := 0.45       # o resto (30%) quebra o item


static func exalt_pool(item: Dictionary) -> Array:
	return AFFIXES.keys().filter(func(id): return not item.mods.has(id) and _fits(item, id))


## Um afixo exaltado por item, mesmo depois de purificar.
static func can_exalt(item: Dictionary) -> bool:
	return can_corrupt(item) and not item.has("exalted") and not exalt_pool(item).is_empty()


## Aposta o item: ganha um afixo, so corrompe, ou quebra. Sempre sai corrompido. `roll` vai de 0 a 1.
static func exalt(item: Dictionary, roll := randf()) -> String:
	item["corrupted"] = true
	if not item.has("tiers"):
		item["tiers"] = {}
	if roll < EXALT_SUCCESS:
		var id: String = exalt_pool(item).pick_random()
		var tier := roll_tier(item.get("ilvl", 1))
		item.mods[id] = randi_range(TIERS[id][tier - 1][0], TIERS[id][tier - 1][1])
		item.tiers[id] = tier
		item["exalted"] = id
		return "Exaltação! " + MOD_TEXT[id] % item.mods[id]
	if roll < EXALT_SUCCESS + EXALT_NOTHING:
		return "A exaltação falhou: o item só ficou corrompido"
	# Quebrou: cada afixo cai para os piores tiers, o que e fixo perde 40% e a base, 20%.
	# O afixo selado (Orbe do Selo) nao muda.
	for id in item.mods.keys():
		if item.get("sealed", "") == id:
			continue
		if item.tiers.has(id) and TIERS.has(id):
			var tier := maxi(int(item.tiers[id]), randi_range(4, 5))
			item.mods[id] = mini(item.mods[id], randi_range(TIERS[id][tier - 1][0], TIERS[id][tier - 1][1]))
			item.tiers[id] = tier
		else:
			item.mods[id] = maxi(floori(item.mods[id] * 0.6), 1)
	_weaken_base(item)
	return "A exaltação quebrou o item!"


static func can_cleanse(item: Dictionary) -> bool:
	return not item.is_empty() and item.slot not in ["engaste", "consumivel"] and item.get("corrupted", false)


## Tira so o selo de corrompido: o que a corrupcao deu ou estragou continua no item.
static func cleanse(item: Dictionary) -> void:
	item.erase("corrupted")


static func _weaken_base(item: Dictionary) -> void:
	item.damage = roundi(item.damage * 0.8)
	item.defense = roundi(item.defense * 0.8)
	if item.has("es"):
		item.es = roundi(item.es * 0.8)


# -------------------------------------------------------------------- engastes

## Partida salva com mais engastes do que o item aceita hoje: corta o excesso e devolve as pedras que sobraram.
static func trim_sockets(item: Dictionary) -> Array:
	var top := max_sockets(item) if item.has("slot") else 0
	if top == 0 or item.get("sockets", 0) <= top:
		return []
	item.sockets = top
	var extra: Array = item.fill.slice(top)
	if not extra.is_empty():
		item.fill = item.fill.slice(0, top)
	return extra


static func free_sockets(item: Dictionary) -> int:
	return item.get("sockets", 0) - item.get("fill", []).size()


## Prende a gema ou runa no item. Nao da para tirar depois.
static func insert(host: Dictionary, stone: Dictionary) -> bool:
	if stone.slot != "engaste" or free_sockets(host) <= 0:
		return false
	host.fill.append(stone)
	_refresh_runeword(host)
	return true


## Poe a pedra no lugar da que esta no engaste `index`; a antiga e destruida.
static func replace_stone(host: Dictionary, index: int, stone: Dictionary) -> bool:
	if stone.slot != "engaste" or index < 0 or index >= host.fill.size() or host.fill[index].icon == stone.icon:
		return false
	host.fill[index] = stone
	_refresh_runeword(host)
	return true


## Forma (ou desfaz, quando uma runa e trocada) a palavra runica.
static func _refresh_runeword(host: Dictionary) -> void:
	var word := _find_runeword(host)
	if word != "":
		host["runeword"] = word
		host.name = "%s · %s" % [word, host.base]
		host.color = QUALITIES.unico.color
		host.tier = 2
		host.rarity = "Palavra rúnica"
	elif host.has("runeword"):
		host.erase("runeword")
		host.name = host.base
		_paint(host, "comum")


static func _find_runeword(host: Dictionary) -> String:
	if host.quality != "comum" or free_sockets(host) > 0:
		return ""
	var runes: Array = host.fill.map(func(s): return s.get("rune", ""))
	for word in RUNEWORDS:
		if RUNEWORDS[word].runes == runes:
			return word
	return ""


## O que uma pedra da quando presa num item daquele espaco.
static func stone_mods(stone: Dictionary, host_slot: String) -> Dictionary:
	var weapon := host_slot == "arma"
	if stone.quality == "runa":
		return RUNES[stone.rune][0 if weapon else 1]
	if stone.quality == "reliquia":
		return {stone.relic: RELIC_VALUES[stone.grade]}
	var side: Array = GEMS[stone.gem]["weapon" if weapon else "armor"]
	return {side[0]: side[1][stone.grade]}


## Todos os bonus de um item: os dele, os das pedras e o da palavra runica.
static func mods_of(item: Dictionary) -> Dictionary:
	var sum: Dictionary = item.mods.duplicate()
	_merge(sum, item.get("implicit", {}))
	for stone in item.fill:
		_merge(sum, stone_mods(stone, item.slot))
	if item.has("runeword"):
		_merge(sum, RUNEWORDS[item.runeword].mods)
	return _on_kind(item.get("kind", ""), sum)


## No cajado, velocidade de ataque vira velocidade de conjuracao.
static func _on_kind(kind_id: String, mods: Dictionary) -> Dictionary:
	if kind_id != "cajado" or not mods.has("velocidade"):
		return mods
	var out := mods.duplicate()
	out["conjuracao"] = out.get("conjuracao", 0) + out.velocidade
	out.erase("velocidade")
	return out


static func _merge(into: Dictionary, more: Dictionary) -> void:
	for id in more:
		into[id] = into.get(id, 0) + more[id]


# --------------------------------------------------------------------- forja

## Armadura ou escudo da base ja com a tempera.
static func tempered(item: Dictionary, base: int) -> int:
	return roundi(base * (1.0 + TEMPER_STEP * item.get("temper", 0)))


## Linha da dica que separa o que e da base do que a tempera somou.
static func _temper_line(lines: Array, item: Dictionary, base: int) -> void:
	var temper: int = item.get("temper", 0)
	if temper > 0:
		lines.append(["%d da base  +  %d da têmpera (+%d%%)" % [base, tempered(item, base) - base, roundi(TEMPER_STEP * temper * 100.0)], Color(1.0, 0.65, 0.25)])


## Nome com a tempera: "Garra do Baluarte +7".
static func title(item: Dictionary) -> String:
	var temper: int = item.get("temper", 0)
	return item.name + (" +%d" % temper if temper > 0 else "")


## Tempera no maximo: a peca brilha.
static func is_masterpiece(item: Dictionary) -> bool:
	return item.get("temper", 0) >= Forge.MAX_TEMPER


# --------------------------------------------------------------------- somas

## Quantas pecas diferentes de cada conjunto estao vestidas.
static func set_pieces(equipped: Dictionary) -> Dictionary:
	var found := {}
	for item in equipped.values():
		if item.has("group"):
			if not found.has(item.group):
				found[item.group] = {}
			found[item.group][item.kind] = true
	return found


## Soma de tudo o que esta equipado, com bonus de conjunto.
static func totals(equipped: Dictionary) -> Dictionary:
	var mods := {}
	var powers := {}
	var weight := 0
	var cast_weight := 0
	var damage := 0.0
	var defense := 0
	var energy := 0
	for slot in equipped:
		var item: Dictionary = equipped[slot]
		var share := OFF_HAND if slot == "arma2" and equipped.has("arma") else 1.0
		damage += item.damage * share
		defense += tempered(item, item.defense)
		energy += tempered(item, item.get("es", 0))
		_merge(mods, mods_of(item))
		_merge(powers, item.get("powers", {}))
		if item.get("kind", "") == "cajado":
			cast_weight += KIND_SPEED.cajado
		else:
			weight += KIND_SPEED.get(item.get("kind", ""), 0)
	var worn := set_pieces(equipped)
	for set_id in worn:
		for needed in SETS[set_id].bonus:
			if worn[set_id].size() >= needed:
				_merge(mods, SETS[set_id].bonus[needed])
	var res := {}
	for id in ELEMENTS:
		res[id] = mods.get("res_" + id, 0) + mods.get("res_todas", 0)
	return {
		"damage": roundi(damage) + mods.get("dano", 0),
		"defense": roundi((defense + mods.get("defesa", 0)) * (1.0 + mods.get("defesa_pct", 0) / 100.0)),
		"es": roundi((energy + mods.get("es", 0)) * (1.0 + mods.get("es_pct", 0) / 100.0)),
		"life": mods.get("vida", 0),
		"life_pct": mods.get("vida_pct", 0),
		"mana": mods.get("mana", 0),
		"mana_pct": mods.get("mana_pct", 0),
		"res": res,
		"dano_pct": mods.get("dano_pct", 0),
		"fis": mods.get("fis", 0),
		"fis_pct": mods.get("fis_pct", 0),
		"mag": mods.get("mag", 0),
		"mag_pct": mods.get("mag_pct", 0),
		"velocidade": mods.get("velocidade", 0) + weight,
		"conjuracao": mods.get("conjuracao", 0) + cast_weight,
		"forca": mods.get("forca", 0),
		"agilidade": mods.get("agilidade", 0),
		"destreza": mods.get("destreza", 0),
		"vitalidade": mods.get("vitalidade", 0),
		"inteligencia": mods.get("inteligencia", 0),
		"powers": powers,
		"roubo": mods.get("roubo", 0),
		"critico": mods.get("critico", 0),
		"critico_dano": mods.get("critico_dano", 0),
		"achado": mods.get("achado", 0),
		"movimento": mods.get("movimento", 0),
		"regen_vida": mods.get("regen_vida", 0),
		"regen_mana": mods.get("regen_mana", 0),
		"mana_abate": mods.get("mana_abate", 0),
		"habilidades": mods.get("habilidades", 0),
		"dano_chefe": mods.get("dano_chefe", 0),
	}


# --------------------------------------------------------------------- textos

## Marca de uma linha que e o titulo de um bloco da dica.
const HEADER := "#titulo"
const _TITLE := Color(0.72, 0.6, 0.38)


## Linhas [texto, cor, explicacao ou HEADER] da dica do item. `equipped` serve para marcar os bonus de conjunto ativos.
static func describe(item: Dictionary, equipped: Dictionary, hero_level := 0, show_tiers := false, hero_class := "") -> Array:
	var lines: Array = []
	if item.kind == "pergaminho":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito: abre um portal para a vila (B)", Color(0.55, 0.7, 1.0)],
				["Só funciona fora da vila", Color(0.62, 0.58, 0.52)]]
	if item.kind == "nucleo":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Material da forja: obra-prima, T1 e têmpera alta", item.color],
				["A forja usa os da mochila e do baú", Color(0.55, 0.7, 1.0)],
				["Cai de chefes e baús do Ato 2", Color(0.62, 0.58, 0.52)]]
	if item.kind == "essencia":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["O Mestre Aldo usa para ascender habilidades", item.color],
				["Ele usa as da mochila e do baú", Color(0.55, 0.7, 1.0)],
				["Cai de monstros a partir do nível 29 do herói", Color(0.62, 0.58, 0.52)]]
	if item.kind == "fragmento":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["%d fragmentos viram 1 Orbe de Engaste" % SHARD_COST, item.color],
				["Vem de desmanchar itens com engaste na forja", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_destino":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Use na forja, no botão do afixo", Color(0.55, 0.7, 1.0)],
				["Troca esse afixo da armadura por outro sorteado", item.color],
				["Só 1 por peça", item.color],
				["O tier novo depende do nível do item", Color(0.62, 0.58, 0.52)],
				["Não funciona em único, conjunto ou corrompido", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_engaste":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["Abre mais 1 engaste no item", item.color],
				["Só em elmo, peitoral e armas, até o máximo da peça", Color(0.62, 0.58, 0.52)],
				["Não funciona em item corrompido ou palavra rúnica", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_exaltacao":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["%d%%: ganha um afixo a mais" % roundi(EXALT_SUCCESS * 100), item.color],
				["%d%%: nada acontece" % roundi(EXALT_NOTHING * 100), Color.WHITE],
				["%d%%: quebra o item (afixos e base pioram)" % roundi((1.0 - EXALT_SUCCESS - EXALT_NOTHING) * 100), Color(1.0, 0.4, 0.35)],
				["O item sempre sai corrompido", Color(0.62, 0.58, 0.52)],
				["Um afixo exaltado por item", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_purificacao":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["Remove a corrupção, para uma nova tentativa", item.color],
				["Não conserta o que já mudou no item", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_criacao":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["Acrescenta um afixo sorteado, até completar 6", item.color],
				["A peça branca vira mágica e, com 3 afixos, rara", Color.WHITE],
				["Não serve em único, conjunto, palavra rúnica ou corrompido", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe" and item.icon == "orbe_selo":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["Sela um afixo sorteado: ele fica na peça para sempre", item.color],
				["A forja, o Orbe do Destino e a exaltação não mexem nele", item.color],
				["Ainda pode subir de tier e ser polido na forja", Color.WHITE],
				["Só 1 afixo selado por item", Color(0.62, 0.58, 0.52)]]
	if item.kind == "orbe":
		return [["Quantidade: %d" % item.get("stack", 1), Color.WHITE],
				["Botão direito no orbe, depois esquerdo no item", Color(0.55, 0.7, 1.0)],
				["Shift + clique: dividir a pilha", Color(0.62, 0.58, 0.52)],
				["Pode dar engastes, um poder, nada ou enfraquecer", item.color],
				["Cada item só pode ser corrompido uma vez", Color(0.62, 0.58, 0.52)]]
	var plain := Color.WHITE
	var blue := Color(0.55, 0.7, 1.0)
	var grey := Color(0.62, 0.58, 0.52)
	if item.slot == "engaste":
		lines.append(["Na arma: " + _mods_line(stone_mods(item, "arma")), blue])
		lines.append(["Na armadura: " + _mods_line(stone_mods(item, "elmo")), blue])
		lines.append(["Pegue e clique num item com engaste", grey])
		lines.append(["Clique numa pedra presa para trocá-la (a antiga some)", grey])
		if item.get("stack", 1) > 1:
			lines.append(["Quantidade: %d  (Shift + clique: dividir)" % item.stack, plain])
		return lines
	var only := class_of(item)
	if only != "":
		lines.append(["Só " + Skills.CLASS_NAMES[only], Color(1.0, 0.35, 0.3) if hero_class != "" and hero_class != only else grey])
	if item.get("req", 0) > 1:
		lines.append(["Requer nível %d" % item.req, Color(1.0, 0.35, 0.3) if hero_level > 0 and hero_level < item.req else grey])
	if show_tiers:
		lines.append(["Nível do item %d  ·  melhor tier T%d" % [item.get("ilvl", 1), Forge.ceiling_of(item)], grey])
	# Blocos separados: o que e da base, os atributos e os demais bonus.
	if Forge.is_forged(item):
		lines.append(["Obra-prima", QUALITIES.raro.color])
	var base: Array = []
	if item.damage > 0:
		base.append(["Dano: %d%s" % [item.damage, _base_range(item, 3) if show_tiers else ""], plain])
	if item.defense > 0:
		base.append(["Armadura: %d%s" % [tempered(item, item.defense), _base_range(item, 2) if show_tiers else ""], plain])
		_temper_line(base, item, item.defense)
	if item.get("es", 0) > 0:
		base.append(["Escudo de energia: %d%s" % [tempered(item, item.es), _span(ES_BASE[item.kind] * _base_power(item)) if show_tiers else ""], plain])
		_temper_line(base, item, item.es)
	if two_handed(item):
		base.append(["Arma de duas mãos", grey])
	if KIND_SPEED.has(item.kind):
		base.append([("Arma pesada: %d%%" if KIND_SPEED[item.kind] < 0 else "Arma leve: +%d%%") % KIND_SPEED[item.kind] + " de velocidade de " + ("conjuração" if item.kind == "cajado" else "ataque"), grey])
	_block(lines, "BASE", base)
	var attributes: Array = []
	var bonuses: Array = []
	for id in MOD_TEXT:
		if not item.mods.has(id):
			continue
		var text: String = MOD_TEXT[id] % item.mods[id]
		if show_tiers and item.get("tiers", {}).has(id) and TIERS.has(id):
			var tier := int(item.tiers[id])
			var span: Array = TIERS[id][tier - 1]
			text += "   [%s T%d: %d–%d]" % ["Prefixo" if id in PREFIXES else "Sufixo", tier, span[0], span[1]]
		if item.get("exalted", "") == id:
			text += "   (exaltado)"
		if item.get("sealed", "") == id:
			text += "   (selado)"
		if ATTRIBUTES.has(id):
			attributes.append([text, Color(1.0, 0.82, 0.45)] if show_tiers else [text, Color(1.0, 0.82, 0.45), ATTRIBUTES[id].hint])
		else:
			bonuses.append([text, _mod_color(id, blue)])
	_block(lines, "ATRIBUTOS", attributes)
	_block(lines, "BÔNUS", bonuses)
	if not show_tiers and not item.get("tiers", {}).is_empty():
		lines.append(["Segure Alt: ver os tiers", Color(0.5, 0.47, 0.42)])
	var powers: Dictionary = item.get("powers", {})
	if not powers.is_empty():
		lines.append(["PODER", _TITLE, HEADER])
	for id in powers:
		lines.append([power_text(id, powers[id]), QUALITIES.unico.color])
	if item.sockets > 0:
		lines.append(["ENGASTES", _TITLE, HEADER])
		lines.append(["Engastes: %d de %d usados" % [item.fill.size(), item.sockets], grey])
		for group in _stone_groups(item.fill):
			var sum := {}
			for stone in group:
				_merge(sum, stone_mods(stone, item.slot))
			var title: String = group[0].name + (" ×%d" % group.size() if group.size() > 1 else "")
			lines.append(["%s: %s" % [title, _mods_line(_on_kind(item.kind, sum))], group[0].color])
	if item.has("runeword"):
		lines.append(["Palavra rúnica: " + item.runeword, QUALITIES.unico.color])
		for id in RUNEWORDS[item.runeword].mods:
			lines.append([MOD_TEXT[id] % RUNEWORDS[item.runeword].mods[id], QUALITIES.unico.color])
	if item.has("group"):
		var info: Dictionary = SETS[item.group]
		var count: int = set_pieces(equipped).get(item.group, {}).size()
		var green: Color = QUALITIES.conjunto.color
		lines.append(["CONJUNTO", _TITLE, HEADER])
		lines.append(["%s (%d de %d vestidas)" % [info.name, count, info.pieces.size()], green])
		for needed in info.bonus:
			lines.append(["%d peças: %s" % [needed, _mods_line(info.bonus[needed])], green if count >= needed else grey])
	var crimson: Color = QUALITIES.orbe.color
	if item.has("implicit"):
		lines.append([_mods_line(item.implicit), crimson])
	if item.get("corrupted", false):
		lines.append(["Corrompido", crimson])
	if item.has("flavor"):
		lines.append(["\"%s\"" % item.flavor, Color(0.82, 0.7, 0.52)])
	return lines


## Junta um bloco com titulo a dica; bloco vazio nao aparece.
static func _block(lines: Array, title: String, entries: Array) -> void:
	if entries.is_empty():
		return
	lines.append([title, _TITLE, HEADER])
	lines.append_array(entries)


## Faixa em que a defesa (campo 2 do tipo) ou o dano (campo 3) da base pode sair: "   [faixa: a–b]".
static func _base_range(item: Dictionary, field: int) -> String:
	if not KINDS.has(item.get("kind", "")) or not MATERIALS.has(item.get("set", "")):
		return ""
	return _span(KINDS[item.kind][field] * _base_power(item))


static func _span(base: float) -> String:
	return "   [base: %d–%d]" % [roundi(base * BASE_ROLL[0]), roundi(base * BASE_ROLL[1])]


## As pedras de um item para a dica: gemas iguais (mesma gema e grau) juntas numa linha so.
## Runas ficam uma a uma, na ordem em que entraram, porque a ordem forma a palavra runica.
static func _stone_groups(fill: Array) -> Array:
	var groups: Array = []
	var found := {}
	for stone in fill:
		if stone.quality != "runa" and found.has(stone.icon):
			found[stone.icon].append(stone)
			continue
		var group: Array = [stone]
		found[stone.icon] = group
		groups.append(group)
	return groups


static func _mods_line(mods: Dictionary) -> String:
	var parts: Array = []
	for id in MOD_TEXT:
		if mods.has(id):
			parts.append(MOD_TEXT[id] % mods[id])
	return ", ".join(parts)


static func _mod_color(id: String, other: Color) -> Color:
	var element := id.trim_prefix("res_")
	return ELEMENTS[element].color if ELEMENTS.has(element) else other


# --------------------------------------------------------------- partida antiga

## Versao dos tiers: 2 = cinco tiers (os tres antigos viraram T3 a T5).
const TIER_VERSION := 2


## Converte um item salvo antes das raridades (resistencias e vida soltas) ou dos cinco tiers.
static func migrate(item: Dictionary) -> void:
	if item.is_empty():
		return
	# o tamanho vai gravado no item: cajados antigos passam para o formato atual
	if item.get("kind", "") == "cajado":
		item["size"] = KINDS.cajado[1]
	if item.has("quality"):
		_migrate_tiers(item)
		return
	var mods := {}
	if item.get("life", 0) > 0:
		mods["vida"] = item.life
	for id in item.get("res", {}):
		mods["res_" + id] = item.res[id]
	var quality := "comum" if mods.is_empty() else ("magico" if item.tier == 0 else "raro")
	item.erase("life")
	item.erase("res")
	item["base"] = KINDS[item.kind][4][MATERIAL_ORDER.find(item.set)]
	item["mods"] = mods
	item["sockets"] = 0
	item["fill"] = []
	_paint(item, quality)


static func _migrate_tiers(item: Dictionary) -> void:
	if item.get("tiers", {}).is_empty() or item.get("tv", 1) >= TIER_VERSION:
		return
	for id in item.tiers:
		item.tiers[id] = int(item.tiers[id]) + 2
	if item.get("kind", "") == "cajado" and item.tiers.has("velocidade"):
		item.mods["conjuracao"] = item.mods.velocidade
		item.tiers["conjuracao"] = item.tiers.velocidade
		item.mods.erase("velocidade")
		item.tiers.erase("velocidade")
	item["tv"] = TIER_VERSION


static func icon(item: Dictionary) -> Texture2D:
	return _texture(item.icon if item.has("icon") else item.kind + "_" + item.set)


## Desenho apagado que marca um espaco de equipamento vazio.
static func empty_icon(kind_id: String) -> Texture2D:
	return _texture("vazio_" + kind_id)


## Pecas sem arte propria usam, por enquanto, o desenho da peca parecida (a arte vem do ChatGPT depois).
const ICON_FALLBACK := {"pano": "ferro", "adaga": "arma", "arco": "arma", "cajado": "martelo"}


static func _texture(key: String) -> Texture2D:
	if not _icons.has(key):
		var path := "res://assets/ui/icones/%s.png" % key
		if not ResourceLoader.exists(path):
			for from in ICON_FALLBACK:
				key = key.replace(from, ICON_FALLBACK[from])
				path = "res://assets/ui/icones/%s.png" % key
				if ResourceLoader.exists(path):
					break
		_icons[key] = load(path)
	return _icons[key]
