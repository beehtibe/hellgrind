class_name Campaign
extends RefCounted
## A jornada, em ordem: a vila, o Ato 1 e o Ato 2, cada um com dez mapas e a DG de cada um. Tudo o que muda de um lugar
## para outro (paisagem, bichos, chefe, nivel, tela de carregamento) esta aqui.

## Mapas dos dois atos, na ordem em que sao atravessados (dez por ato).
const ORDER := ["cemiterio", "bosque", "pantano", "ermo", "ruinas", "vale", "geleira", "minas", "fortaleza", "trono",
		"charneca", "queimada", "brejo", "tundra", "penumbra", "matadouro", "prismas", "ferrugem", "penhascos", "ascensao"]

## As DGs, na mesma ordem dos mapas (cada mapa tem a sua).
const DUNGEONS := ["cripta", "toca", "lodacal", "ossario", "catacumba", "forja", "cristal", "escavacao", "calabouco", "salao",
		"tumulo", "vulcao", "ninho", "caverna_gelo", "abismo", "poco", "geodo", "fundicao", "olho", "catedral"]

## Versao do desenho dos lugares: quando muda, os lugares salvos sao sorteados de novo
## (a jornada, os waypoints e os chefes continuam).
const LAYOUT := 5

## theme: o que cerca o caminho (edge), o que fica dentro (inside), fileiras de lapides (rows),
## quanta terra (dirt), tufos de grama (grass), cor do chao (tint) e do ar (air).
## art: qual tela de carregamento usar quando o lugar nao tem a propria.
const AREAS := {
	"cemiterio": {
		"name": "Cemitério Velho", "level": 1, "dg": "cripta", "act": 1,
		"tagline": "Aqui nem o vento descansa. Os mortos também não.",
		"races": ["ossinho", "corvo", "rato"], "tough": ["guerreiro", "arqueiro", "podre"],
		"theme": {"dirt": 0.82, "tint": Color(0.72, 0.7, 0.8), "air": Color(0.55, 0.56, 0.72), "rows": 2,
			"clean": true, "grass": 900, "tall": 14, "mist": Color(0.5, 0.48, 0.62),
			"edge": {"arvore": 1, "arbusto": 1, "seca": 6, "rocha": 2},
			"inside": {"lapide": 14, "vila/anjo": 1, "estatua": 1, "ossada": 6, "seca": 4, "toco": 2}},
	},
	"bosque": {
		"name": "Bosque Sombrio", "level": 2, "dg": "toca", "act": 1,
		"tagline": "As raízes bebem o que as flechas derramam.",
		"races": ["cogumelo", "sapo", "corvo", "parasita"], "tough": ["piromante", "guardiao"],
		"theme": {"dirt": 0.3, "tint": Color(0.82, 0.98, 0.9), "air": Color(0.72, 0.86, 0.8), "rows": 1,
			"grass": 5200, "tall": 350, "mist": Color(0.35, 0.75, 0.5),
			"edge": {"arvore": 6, "arbusto": 5, "rocha": 1}, "inside": {"rocha": 2, "toco": 3, "arbusto": 4, "seca": 1, "samambaia": 8, "ossada": 2}},
	},
	"pantano": {
		"name": "Pântano Podre", "level": 3, "dg": "lodacal", "act": 1, "art": "bosque",
		"tagline": "A lama guarda tudo o que afundou, inclusive quem ainda anda.",
		"races": ["sapo", "cogumelo", "parasita"], "tough": ["brutamontes", "podre"],
		"theme": {"dirt": 0.85, "tint": Color(0.78, 0.92, 0.7), "air": Color(0.7, 0.82, 0.65), "rows": 0,
			"grass": 3800, "tall": 380, "mist": Color(0.45, 0.7, 0.4),
			"edge": {"arvore": 4, "arbusto": 6, "toco": 3, "seca": 3}, "inside": {"toco": 3, "samambaia": 9, "seixo": 3, "ossada": 3, "arbusto": 4}},
	},
	"ermo": {
		"name": "Ermo de Ossos", "level": 4, "dg": "ossario", "act": 1,
		"tagline": "Nem a grama quis ficar.",
		"races": ["escorpiao", "corvo", "esfolado", "diabrete"], "tough": ["criomante", "guardiao", "colosso"],
		"theme": {"dirt": 0.8, "tint": Color(1.12, 0.92, 0.8), "air": Color(1.0, 0.84, 0.74), "rows": 1,
			"grass": 700, "tall": 100, "mist": Color(0.9, 0.5, 0.35),
			"edge": {"rocha": 5, "seca": 4, "arbusto": 1}, "inside": {"rocha": 3, "seca": 2, "ossada": 10, "seixo": 3, "estatua": 1}},
	},
	"ruinas": {
		"name": "Ruínas Esquecidas", "level": 5, "dg": "catacumba", "act": 1, "art": "cemiterio",
		"tagline": "Uma cidade inteira esqueceu o próprio nome.",
		"races": ["morcego", "rato", "esfolado", "demonio"], "tough": ["guardiao", "arqueiro"],
		"theme": {"dirt": 0.5, "tint": Color(0.95, 0.92, 0.9), "air": Color(0.85, 0.82, 0.85), "rows": 3,
			"grass": 1500, "tall": 160, "mist": Color(0.7, 0.65, 0.8),
			"edge": {"rocha": 5, "estatua": 2, "arbusto": 2, "seca": 2}, "inside": {"estatua": 3, "vila/anjo": 1, "lapide": 4, "rocha": 3, "ossada": 4, "seixo": 3}},
	},
	"vale": {
		"name": "Vale das Cinzas", "level": 6, "dg": "forja", "act": 1, "art": "ermo",
		"tagline": "O que não queimou virou pó, e o pó ainda arde.",
		"races": ["escorpiao", "diabrete", "piromante"], "tough": ["brutamontes", "guardiao"],
		"theme": {"dirt": 0.95, "tint": Color(1.15, 0.85, 0.72), "air": Color(1.0, 0.75, 0.65), "rows": 0,
			"grass": 420, "tall": 50, "mist": Color(0.95, 0.45, 0.25),
			"edge": {"rocha": 6, "seca": 5}, "inside": {"rocha": 4, "seca": 3, "ossada": 6, "seixo": 4, "toco": 2}},
	},
	"geleira": {
		"name": "Campo Gelado", "level": 7, "dg": "cristal", "act": 1, "art": "ossario",
		"tagline": "O frio guarda os mortos melhor que a terra.",
		"races": ["morcego", "criomante", "parasita"], "tough": ["guardiao", "colosso"],
		"theme": {"dirt": 0.3, "tint": Color(0.82, 0.92, 1.1), "air": Color(0.75, 0.88, 1.05), "rows": 1,
			"grass": 800, "tall": 70, "mist": Color(0.6, 0.85, 1.0),
			"edge": {"rocha": 5, "seca": 3, "arvore": 2}, "inside": {"rocha": 4, "seixo": 5, "ossada": 5, "seca": 2, "estatua": 1}},
	},
	"minas": {
		"name": "Minas Abandonadas", "level": 8, "dg": "escavacao", "act": 1, "art": "ermo",
		"tagline": "Cavaram fundo demais, e algo cavou de volta.",
		"races": ["rato", "morcego", "escorpiao", "cogumelo"], "tough": ["brutamontes", "colosso"],
		"theme": {"dirt": 0.9, "tint": Color(0.88, 0.82, 0.78), "air": Color(0.75, 0.7, 0.68), "rows": 0,
			"grass": 260, "tall": 30, "mist": Color(0.6, 0.5, 0.4),
			"edge": {"rocha": 8, "toco": 1}, "inside": {"rocha": 5, "seixo": 5, "ossada": 4, "toco": 2}},
	},
	"fortaleza": {
		"name": "Fortaleza Quebrada", "level": 9, "dg": "calabouco", "act": 1, "art": "trono",
		"tagline": "As muralhas caíram, mas a guarnição não foi dispensada.",
		"races": ["guerreiro", "arqueiro", "rato", "demonio"], "tough": ["guardiao", "colosso", "brutamontes"],
		"theme": {"dirt": 0.4, "tint": Color(0.85, 0.84, 0.95), "air": Color(0.7, 0.7, 0.85), "rows": 4,
			"grass": 700, "tall": 70, "mist": Color(0.5, 0.55, 0.8),
			"edge": {"rocha": 5, "estatua": 3, "seca": 1}, "inside": {"estatua": 3, "lapide": 3, "rocha": 3, "ossada": 5, "vila/anjo": 1}},
	},
	"trono": {
		"name": "Trono dos Ossos", "level": 10, "dg": "salao", "act": 1,
		"tagline": "O rei espera sentado sobre quem veio antes.",
		"races": ["guerreiro", "arqueiro", "morcego", "piromante", "criomante"], "tough": ["guardiao", "colosso", "brutamontes"],
		"theme": {"dirt": 0.6, "tint": Color(0.8, 0.84, 0.98), "air": Color(0.7, 0.76, 0.96), "rows": 8,
			"grass": 1000, "tall": 130, "mist": Color(0.35, 0.85, 0.55),
			"edge": {"rocha": 4, "seca": 3, "estatua": 1, "arbusto": 1}, "inside": {"estatua": 2, "vila/anjo": 1, "lapide": 4, "ossada": 8, "seca": 1}},
	},
	"cripta": {
		"name": "Cripta do Coveiro", "level": 2, "map": "cemiterio", "act": 1,
		"tagline": "Ele ainda cava. Só mudou quem vai para a cova.",
		"races": ["ossinho", "rato", "morcego"], "tough": ["guerreiro", "arqueiro", "guardiao", "podre"],
		"boss": ["colosso", "O Coveiro"],
		"theme": {"dirt": 0.2, "tint": Color(0.74, 0.7, 0.72), "air": Color(0.62, 0.56, 0.62), "rows": 4,
			"flame": Color(1.0, 0.65, 0.28),
			"edge": {"rocha": 6, "lapide": 2, "estatua": 1}, "inside": {"lapide": 5, "ossada": 6, "seixo": 2, "vila/anjo": 1}},
	},
	"toca": {
		"name": "Toca das Raízes", "level": 3, "map": "bosque", "act": 1,
		"tagline": "Debaixo das árvores, alguma coisa acende fogo.",
		"races": ["sapo", "cogumelo", "rato"], "tough": ["piromante", "colosso"],
		"boss": ["piromante", "Mãe das Brasas"],
		"theme": {"dirt": 0.9, "tint": Color(0.66, 0.68, 0.5), "air": Color(0.5, 0.64, 0.52), "rows": 0,
			"flame": Color(0.45, 1.0, 0.55), "grass": 350,
			"edge": {"toco": 3, "rocha": 4, "arbusto": 3}, "inside": {"toco": 3, "samambaia": 6, "ossada": 4, "rocha": 2}},
	},
	"lodacal": {
		"name": "Caverna do Lodo", "level": 4, "map": "pantano", "act": 1,
		"tagline": "O chão aqui respira, e não é o seu.",
		"races": ["sapo", "cogumelo", "parasita"], "tough": ["brutamontes", "podre"],
		"boss": ["brutamontes", "Senhor do Lodo"],
		"theme": {"dirt": 0.9, "tint": Color(0.58, 0.68, 0.5), "air": Color(0.45, 0.58, 0.45), "rows": 0,
			"flame": Color(0.55, 1.0, 0.4),
			"edge": {"toco": 3, "rocha": 5, "arbusto": 2}, "inside": {"toco": 3, "samambaia": 5, "ossada": 4, "rocha": 3}},
	},
	"ossario": {
		"name": "Ossário Soterrado", "level": 5, "map": "ermo", "act": 1,
		"tagline": "Paredes de crânios, e um frio que responde.",
		"races": ["guerreiro", "corvo", "arqueiro", "criomante"], "tough": ["guardiao", "colosso"],
		"boss": ["criomante", "O Sepulcro Gelado"],
		"theme": {"dirt": 0.35, "tint": Color(0.62, 0.72, 0.92), "air": Color(0.5, 0.6, 0.82), "rows": 2,
			"flame": Color(0.45, 0.75, 1.0),
			"edge": {"rocha": 6, "estatua": 1, "seca": 1}, "inside": {"ossada": 12, "lapide": 2, "seixo": 3}},
	},
	"catacumba": {
		"name": "Catacumbas Esquecidas", "level": 6, "map": "ruinas", "act": 1, "art": "cripta",
		"tagline": "Cada nicho tem um nome, e nenhum deles é lido há séculos.",
		"races": ["morcego", "rato", "demonio"], "tough": ["guardiao", "arqueiro"],
		"boss": ["demonio", "A Viúva Pálida"],
		"theme": {"dirt": 0.2, "tint": Color(0.7, 0.66, 0.78), "air": Color(0.58, 0.54, 0.7), "rows": 4,
			"flame": Color(0.75, 0.5, 1.0),
			"edge": {"rocha": 6, "lapide": 2, "estatua": 1}, "inside": {"lapide": 6, "ossada": 6, "estatua": 1, "seixo": 2}},
	},
	"forja": {
		"name": "Forja Rubra", "level": 7, "map": "vale", "act": 1, "art": "toca",
		"tagline": "O martelo ainda bate. Ninguém sabe em quê.",
		"races": ["escorpiao", "diabrete", "piromante"], "tough": ["brutamontes", "guardiao"],
		"boss": ["brutamontes", "Ferreiro Infernal"],
		"theme": {"dirt": 0.5, "tint": Color(0.85, 0.6, 0.5), "air": Color(0.75, 0.45, 0.35), "rows": 0,
			"flame": Color(1.0, 0.4, 0.15),
			"edge": {"rocha": 7, "estatua": 1}, "inside": {"rocha": 4, "ossada": 5, "seixo": 3}},
	},
	"cristal": {
		"name": "Gruta Cristalina", "level": 8, "map": "geleira", "act": 1, "art": "ossario",
		"tagline": "Lindo, frio e cheio de dentes.",
		"races": ["morcego", "criomante", "parasita"], "tough": ["guardiao", "colosso"],
		"boss": ["parasita", "Rainha de Cristal"],
		"theme": {"dirt": 0.3, "tint": Color(0.6, 0.78, 1.0), "air": Color(0.5, 0.7, 0.95), "rows": 1,
			"flame": Color(0.5, 0.85, 1.0),
			"edge": {"rocha": 7, "estatua": 1}, "inside": {"ossada": 6, "seixo": 5, "rocha": 3}},
	},
	"escavacao": {
		"name": "Escavação Profunda", "level": 9, "map": "minas", "act": 1, "art": "toca",
		"tagline": "Quanto mais fundo, mais perto de quem cava.",
		"races": ["rato", "escorpiao", "morcego"], "tough": ["brutamontes", "colosso"],
		"boss": ["colosso", "O Escavador"],
		"theme": {"dirt": 0.7, "tint": Color(0.7, 0.64, 0.58), "air": Color(0.55, 0.5, 0.46), "rows": 0,
			"flame": Color(1.0, 0.7, 0.3),
			"edge": {"rocha": 8, "toco": 2}, "inside": {"rocha": 4, "ossada": 6, "seixo": 4, "toco": 1}},
	},
	"calabouco": {
		"name": "Calabouço da Fortaleza", "level": 10, "map": "fortaleza", "act": 1, "art": "ossario",
		"tagline": "As celas estão abertas. Quem estava dentro, não.",
		"races": ["guerreiro", "rato", "arqueiro", "piromante"], "tough": ["guardiao", "colosso", "brutamontes"],
		"boss": ["guardiao", "Carcereiro-Mor"],
		"theme": {"dirt": 0.2, "tint": Color(0.66, 0.66, 0.78), "air": Color(0.52, 0.52, 0.7), "rows": 3,
			"flame": Color(0.5, 0.7, 1.0),
			"edge": {"rocha": 5, "estatua": 3, "lapide": 1}, "inside": {"ossada": 7, "lapide": 3, "estatua": 1, "seixo": 2}},
	},
	"salao": {
		"name": "Salão do Rei", "level": 11, "map": "trono", "act": 1,
		"tagline": "Ajoelhe-se, ou derrube a coroa.",
		"races": ["guerreiro", "morcego", "piromante", "criomante", "arqueiro"], "tough": ["guardiao", "colosso", "brutamontes"],
		"boss": ["rei", "Rei Ossudo"],
		"theme": {"dirt": 0.15, "tint": Color(0.68, 0.64, 0.8), "air": Color(0.55, 0.55, 0.75), "rows": 3,
			"flame": Color(0.45, 1.0, 0.6),
			"edge": {"rocha": 4, "estatua": 3, "vila/anjo": 1}, "inside": {"ossada": 8, "estatua": 2, "lapide": 2}},
	},
	# ---------------------------------------------------------------- Ato 2
	"charneca": {
		"name": "Charneca Partida", "level": 11, "dg": "tumulo", "act": 2, "art": "ermo",
		"tagline": "A terra rachou, e o que estava embaixo subiu.",
		"races": ["golem", "escorpiao", "aranha"], "tough": ["brutamontes", "golem"],
		"theme": {"dirt": 0.85, "tint": Color(1.0, 0.86, 0.66), "air": Color(0.92, 0.8, 0.64), "rows": 0, "grass": 1500, "tall": 120, "mist": Color(0.7, 0.55, 0.35), "edge": {"rocha": 7, "seca": 3, "toco": 2}, "inside": {"rocha": 5, "seixo": 5, "toco": 3, "ossada": 3, "samambaia": 2}},
	},
	"queimada": {
		"name": "Floresta em Brasas", "level": 12, "dg": "vulcao", "act": 2, "art": "vale",
		"tagline": "As árvores queimam há cem anos e não acabam.",
		"races": ["salamandra", "diabrete", "piromante"], "tough": ["golem", "salamandra"],
		"theme": {"dirt": 0.9, "tint": Color(1.2, 0.74, 0.56), "air": Color(1.05, 0.68, 0.52), "rows": 0, "grass": 900, "tall": 80, "mist": Color(1.0, 0.4, 0.15), "edge": {"seca": 7, "magma": 3, "rocha": 3}, "inside": {"magma": 4, "seca": 3, "toco": 4, "ossada": 3, "seixo": 2}},
	},
	"brejo": {
		"name": "Brejo Pestilento", "level": 13, "dg": "ninho", "act": 2, "art": "pantano",
		"tagline": "Cada bolha que estoura leva um pulmão.",
		"races": ["aranha", "podre", "parasita"], "tough": ["carniceiro", "aranha"],
		"theme": {"dirt": 0.8, "tint": Color(0.72, 1.0, 0.6), "air": Color(0.66, 0.86, 0.55), "rows": 0, "grass": 4200, "tall": 360, "mist": Color(0.5, 0.9, 0.25), "edge": {"arvore": 4, "arbusto": 4, "cogumelo": 3, "seca": 3}, "inside": {"cogumelo": 7, "toco": 3, "samambaia": 7, "ossada": 3, "arbusto": 2}},
	},
	"tundra": {
		"name": "Tundra dos Uivos", "level": 14, "dg": "caverna_gelo", "act": 2, "art": "geleira",
		"tagline": "Quando o uivo para, é porque já cercaram você.",
		"races": ["lobo", "criomante", "arqueiro"], "tough": ["golem", "lobo"],
		"theme": {"dirt": 0.25, "tint": Color(0.8, 0.96, 1.22), "air": Color(0.78, 0.92, 1.12), "rows": 0, "grass": 900, "tall": 60, "mist": Color(0.7, 0.9, 1.0), "edge": {"gelo": 5, "rocha": 4, "seca": 3}, "inside": {"gelo": 6, "rocha": 3, "seixo": 4, "ossada": 4, "seca": 2}},
	},
	"penumbra": {
		"name": "Jardim da Penumbra", "level": 15, "dg": "abismo", "act": 2, "art": "ruinas",
		"tagline": "Flores que só abrem para quem não vai voltar.",
		"races": ["espectro", "demonio", "aranha"], "tough": ["espectro", "guardiao"],
		"theme": {"dirt": 0.35, "tint": Color(0.72, 0.62, 0.98), "air": Color(0.58, 0.5, 0.82), "rows": 3, "grass": 2800, "tall": 220, "mist": Color(0.55, 0.25, 0.9), "edge": {"seca": 5, "arvore": 3, "estatua": 2, "cogumelo": 2}, "inside": {"lapide": 4, "estatua": 2, "cogumelo": 4, "vila/anjo": 1, "samambaia": 4, "seca": 2}},
	},
	"matadouro": {
		"name": "Campos Carmesins", "level": 16, "dg": "poco", "act": 2, "art": "minas",
		"tagline": "O chão bebeu tanto que não aceita mais.",
		"races": ["carniceiro", "esfolado", "diabrete"], "tough": ["carniceiro", "brutamontes"],
		"theme": {"dirt": 0.9, "tint": Color(1.18, 0.66, 0.62), "air": Color(0.98, 0.62, 0.6), "rows": 2, "grass": 1100, "tall": 90, "mist": Color(0.85, 0.1, 0.1), "edge": {"seca": 5, "rocha": 4, "toco": 2}, "inside": {"ossada": 11, "lapide": 2, "toco": 3, "seixo": 3, "seca": 2}},
	},
	"prismas": {
		"name": "Deserto de Prismas", "level": 17, "dg": "geodo", "act": 2, "art": "cristal",
		"tagline": "A luz aqui tem fio. Não olhe muito tempo.",
		"races": ["sentinela", "demonio", "aranha"], "tough": ["golem", "sentinela"],
		"theme": {"dirt": 0.9, "tint": Color(1.02, 0.9, 1.12), "air": Color(0.92, 0.84, 1.08), "rows": 0, "grass": 350, "tall": 30, "mist": Color(0.4, 0.9, 0.95), "edge": {"cristal": 6, "rocha": 4}, "inside": {"cristal": 6, "rocha": 3, "seixo": 5, "ossada": 3}},
	},
	"ferrugem": {
		"name": "Cemitério de Ferro", "level": 18, "dg": "fundicao", "act": 2, "art": "fortaleza",
		"tagline": "Um exército inteiro enferrujou esperando a ordem.",
		"races": ["automato", "rato", "arqueiro"], "tough": ["automato", "guardiao"],
		"theme": {"dirt": 0.75, "tint": Color(0.96, 0.84, 0.74), "air": Color(0.82, 0.74, 0.7), "rows": 5, "grass": 500, "tall": 50, "mist": Color(0.75, 0.45, 0.25), "edge": {"rocha": 5, "estatua": 2, "seca": 3}, "inside": {"lapide": 5, "estatua": 3, "rocha": 3, "ossada": 5, "seixo": 3}},
	},
	"penhascos": {
		"name": "Penhascos da Tormenta", "level": 19, "dg": "olho", "act": 2, "art": "trono",
		"tagline": "O céu briga aqui em cima, e sobra para quem passa.",
		"races": ["gargula", "arqueiro", "lobo"], "tough": ["automato", "gargula"],
		"theme": {"dirt": 0.55, "tint": Color(0.7, 0.78, 1.08), "air": Color(0.56, 0.64, 0.94), "rows": 0, "grass": 1400, "tall": 140, "mist": Color(0.3, 0.45, 1.0), "edge": {"rocha": 8, "seca": 3}, "inside": {"rocha": 5, "estatua": 2, "seixo": 4, "seca": 2, "cristal": 1}},
	},
	"ascensao": {
		"name": "Escadaria Profanada", "level": 20, "dg": "catedral", "act": 2, "art": "trono",
		"tagline": "Subiram até o céu para trazer o inferno.",
		"races": ["anjo", "gargula", "espectro"], "tough": ["automato", "anjo"],
		"theme": {"dirt": 0.45, "tint": Color(1.14, 1.02, 0.82), "air": Color(1.0, 0.9, 0.76), "rows": 4, "grass": 1100, "tall": 100, "mist": Color(1.0, 0.82, 0.35), "edge": {"estatua": 4, "rocha": 4, "vila/anjo": 2, "seca": 1}, "inside": {"vila/anjo": 2, "estatua": 4, "lapide": 3, "ossada": 5, "cristal": 1}},
	},
	"tumulo": {
		"name": "Túmulo de Barro", "level": 12, "map": "charneca", "act": 2, "art": "escavacao", "loot": "cripta",
		"tagline": "Enterraram um gigante. Esqueceram de matar.",
		"races": ["escorpiao", "aranha", "golem"], "tough": ["brutamontes", "golem"],
		"boss": ["golem", "O Gigante Soterrado"],
		"theme": {"dirt": 0.45, "tint": Color(0.78, 0.64, 0.5), "air": Color(0.62, 0.52, 0.42), "rows": 2, "flame": Color(1.0, 0.7, 0.3), "edge": {"rocha": 8, "toco": 2}, "inside": {"rocha": 4, "ossada": 5, "seixo": 4, "toco": 2}},
	},
	"vulcao": {
		"name": "Caverna de Fogo", "level": 13, "map": "queimada", "act": 2, "art": "forja", "loot": "toca",
		"tagline": "O ar queima antes de você respirar.",
		"races": ["salamandra", "diabrete", "piromante"], "tough": ["golem", "salamandra"],
		"boss": ["salamandra", "Salamandra Anciã"],
		"theme": {"dirt": 0.45, "tint": Color(0.92, 0.56, 0.42), "air": Color(0.82, 0.42, 0.3), "rows": 2, "flame": Color(1.0, 0.45, 0.1), "edge": {"magma": 5, "rocha": 5}, "inside": {"magma": 6, "rocha": 2, "ossada": 4, "seixo": 3}},
	},
	"ninho": {
		"name": "Ninho Peçonhento", "level": 14, "map": "brejo", "act": 2, "art": "lodacal", "loot": "lodacal",
		"tagline": "Os fios brilham. Os casulos se mexem.",
		"races": ["aranha", "parasita", "podre"], "tough": ["carniceiro", "aranha"],
		"boss": ["aranha", "Matriarca Peçonhenta"],
		"theme": {"dirt": 0.45, "tint": Color(0.56, 0.72, 0.44), "air": Color(0.44, 0.6, 0.4), "rows": 2, "flame": Color(0.5, 1.0, 0.3), "edge": {"cogumelo": 4, "rocha": 5, "toco": 2}, "inside": {"cogumelo": 8, "ossada": 6, "samambaia": 3}},
	},
	"caverna_gelo": {
		"name": "Caverna de Gelo", "level": 15, "map": "tundra", "act": 2, "art": "cristal", "loot": "ossario",
		"tagline": "Lá no fundo, até o grito congela.",
		"races": ["lobo", "criomante", "morcego"], "tough": ["golem", "lobo"],
		"boss": ["lobo", "Fenrir, o Uivo Branco"],
		"theme": {"dirt": 0.45, "tint": Color(0.66, 0.84, 1.12), "air": Color(0.56, 0.74, 1.02), "rows": 2, "flame": Color(0.5, 0.82, 1.0), "edge": {"gelo": 6, "rocha": 4}, "inside": {"gelo": 7, "ossada": 4, "seixo": 3}},
	},
	"abismo": {
		"name": "Abismo Sombrio", "level": 16, "map": "penumbra", "act": 2, "art": "catacumba", "loot": "catacumba",
		"tagline": "Não há fundo. Há alguém olhando de lá.",
		"races": ["espectro", "demonio", "aranha"], "tough": ["espectro", "guardiao"],
		"boss": ["espectro", "O Sem-Rosto"],
		"theme": {"dirt": 0.45, "tint": Color(0.56, 0.46, 0.76), "air": Color(0.42, 0.34, 0.62), "rows": 2, "flame": Color(0.7, 0.4, 1.0), "edge": {"rocha": 6, "estatua": 2, "lapide": 2}, "inside": {"lapide": 4, "ossada": 6, "cogumelo": 3, "estatua": 1}},
	},
	"poco": {
		"name": "Poço de Sangue", "level": 17, "map": "matadouro", "act": 2, "art": "calabouco", "loot": "forja",
		"tagline": "Descem baldes vazios. Sobem cheios.",
		"races": ["carniceiro", "esfolado", "diabrete"], "tough": ["carniceiro", "brutamontes"],
		"boss": ["carniceiro", "O Grande Açougueiro"],
		"theme": {"dirt": 0.45, "tint": Color(0.82, 0.46, 0.44), "air": Color(0.68, 0.38, 0.38), "rows": 2, "flame": Color(1.0, 0.2, 0.15), "edge": {"rocha": 6, "lapide": 2}, "inside": {"ossada": 12, "seixo": 3, "lapide": 2}},
	},
	"geodo": {
		"name": "Geodo Vivo", "level": 18, "map": "prismas", "act": 2, "art": "cristal", "loot": "cristal",
		"tagline": "A pedra é bonita porque está digerindo.",
		"races": ["sentinela", "aranha", "demonio"], "tough": ["golem", "sentinela"],
		"boss": ["sentinela", "Coração do Geodo"],
		"theme": {"dirt": 0.45, "tint": Color(0.66, 0.74, 0.98), "air": Color(0.52, 0.64, 0.88), "rows": 2, "flame": Color(0.3, 1.0, 0.9), "edge": {"cristal": 6, "rocha": 4}, "inside": {"cristal": 8, "ossada": 4, "seixo": 4}},
	},
	"fundicao": {
		"name": "Fundição Morta", "level": 19, "map": "ferrugem", "act": 2, "art": "forja", "loot": "escavacao",
		"tagline": "A máquina parou de fabricar. Começou a escolher.",
		"races": ["automato", "rato", "piromante"], "tough": ["automato", "guardiao"],
		"boss": ["automato", "Autômato Primordial"],
		"theme": {"dirt": 0.45, "tint": Color(0.7, 0.68, 0.72), "air": Color(0.6, 0.56, 0.6), "rows": 2, "flame": Color(1.0, 0.65, 0.25), "edge": {"rocha": 6, "estatua": 2, "magma": 1}, "inside": {"estatua": 2, "rocha": 3, "ossada": 5, "magma": 2, "seixo": 3}},
	},
	"olho": {
		"name": "Olho da Tempestade", "level": 20, "map": "penhascos", "act": 2, "art": "calabouco", "loot": "calabouco",
		"tagline": "No centro é silêncio. É aí que ele mora.",
		"races": ["gargula", "demonio", "arqueiro"], "tough": ["automato", "gargula"],
		"boss": ["gargula", "Arauto da Tormenta"],
		"theme": {"dirt": 0.45, "tint": Color(0.56, 0.64, 0.98), "air": Color(0.42, 0.5, 0.84), "rows": 2, "flame": Color(0.35, 0.6, 1.0), "edge": {"rocha": 7, "estatua": 2}, "inside": {"cristal": 2, "rocha": 3, "ossada": 5, "estatua": 1, "seixo": 3}},
	},
	"catedral": {
		"name": "Catedral Caída", "level": 21, "map": "ascensao", "act": 2, "art": "trono", "loot": "salao",
		"tagline": "O último que ainda reza não é para quem você pensa.",
		"races": ["anjo", "gargula", "espectro"], "tough": ["automato", "anjo"],
		"boss": ["serafim", "Azrael, o Serafim Caído"],
		"theme": {"dirt": 0.45, "tint": Color(0.92, 0.82, 0.66), "air": Color(0.76, 0.68, 0.56), "rows": 2, "flame": Color(1.0, 0.85, 0.35), "edge": {"estatua": 4, "vila/anjo": 2, "rocha": 4}, "inside": {"vila/anjo": 2, "estatua": 3, "lapide": 3, "ossada": 5}},
	},
	# O Chefe Mundial (Net.BOSS_AREA): uma arena redonda que o servidor abre a cada hora cheia, para todos juntos.
	# O nivel vem do servidor (a media de quem esta online); "world" faz o Dungeon montar a arena.
	"mundial": {
		"name": "Arena do Devorador", "level": 1, "act": 2, "world": true, "art": "mundial",
		"tagline": "Ele acordou com fome. Venham todos, ou ninguém volta.",
		"races": [], "tough": [],
		"boss": ["vorgrath", "Vorgrath, o Devorador"],
		"theme": {"dirt": 0.7, "tint": Color(0.78, 0.74, 0.8), "air": Color(0.62, 0.55, 0.6), "rows": 0,
			"flame": Color(0.5, 1.0, 0.3), "grass": 500, "tall": 40, "mist": Color(0.4, 0.85, 0.3),
			"edge": {"rocha": 6, "estatua": 1, "seca": 2}, "inside": {"ossada": 4, "seixo": 3}},
	},
}

## Cor do Chefe Mundial (aura e nome).
const WORLD_COLOR := Color(0.5, 1.0, 0.3)

## Aspecto de cada chefe: a cor dele no jogo e a dos unicos que so ele solta.
const ASPECTS := {
	"cripta": ["Terra", Color(0.72, 0.52, 0.32)],
	"toca": ["Brasa", Color(1.0, 0.55, 0.12)],
	"lodacal": ["Veneno", Color(0.45, 0.95, 0.25)],
	"ossario": ["Gelo", Color(0.6, 0.88, 1.0)],
	"catacumba": ["Sombra", Color(0.68, 0.38, 1.0)],
	"forja": ["Sangue", Color(1.0, 0.16, 0.12)],
	"cristal": ["Cristal", Color(0.2, 0.95, 0.82)],
	"escavacao": ["Aço", Color(0.82, 0.85, 0.92)],
	"calabouco": ["Tormenta", Color(0.25, 0.48, 1.0)],
	"salao": ["Sagrado", Color(1.0, 0.82, 0.25)],
	"tumulo": ["Terra", Color(0.72, 0.52, 0.32)],
	"vulcao": ["Brasa", Color(1.0, 0.55, 0.12)],
	"ninho": ["Veneno", Color(0.45, 0.95, 0.25)],
	"caverna_gelo": ["Gelo", Color(0.6, 0.88, 1.0)],
	"abismo": ["Sombra", Color(0.68, 0.38, 1.0)],
	"poco": ["Sangue", Color(1.0, 0.16, 0.12)],
	"geodo": ["Cristal", Color(0.2, 0.95, 0.82)],
	"fundicao": ["Aço", Color(0.82, 0.85, 0.92)],
	"olho": ["Tormenta", Color(0.25, 0.48, 1.0)],
	"catedral": ["Sagrado", Color(1.0, 0.82, 0.25)],
}


## A cor do chefe pelo nome dele (branco para quem nao e chefe).
static func boss_color(boss_name: String) -> Color:
	for id in ASPECTS:
		if AREAS[id].boss[1] == boss_name:
			return ASPECTS[id][1]
	if AREAS.mundial.boss[1] == boss_name:
		return WORLD_COLOR
	return Color.WHITE


## Missoes, em fila: uma por mapa. Cada uma tem etapas que se cumprem la mesmo, sem voltar a vila:
## "selar" (`count` objetos, cada um com uma emboscada), "ondas" (um objeto, `count` ondas), "elite" (um alvo com nome)
## e "chefe" (o da DG). Quem cuida delas no mapa e o quest_events.gd. "falar": so conversar com a sacerdotisa.
## reward: entregue pela Ilda no fim. step.gear: pecas de pano entregues na hora em que a etapa termina.
const QUESTS := [
	{"name": "Um chamado na vila", "goal": "falar", "where": "vila",
		"intro": ["Ontem à noite os túmulos se abriram, e o coveiro não voltou.", "Pegue uma arma e estes pergaminhos de portal."],
		"reward": {"scrolls": 3, "gold": 30, "gear": ["armas"]}},
	{"name": "A noite das covas abertas", "where": "cemiterio",
		"intro": ["Três covas não param de cuspir mortos. Sele cada uma, mas esteja pronto: eles não vão gostar.", "Depois ache quem anda cavando, e desça à cripta atrás do Coveiro."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "cova0", "label": "Cova aberta", "verb": "SELE AS COVAS", "hint": "Clique numa cova e aguente o que sair dela", "gear": ["peitoral", "calcas"]},
			{"goal": "elite", "kind": "esfolado", "nick": "Zeca Pá-Torta", "hint": "O ajudante do coveiro ainda está cavando", "gear": ["elmo", "luvas", "botas"]},
			{"goal": "chefe", "where": "cripta"}],
		"reward": {"gold": 340, "scrolls": 2, "item": "raro"}},
	{"name": "Fogo sob as raízes", "where": "bosque",
		"intro": ["Os lenhadores deixaram uma pira acesa no bosque. Enquanto ela queimar, as raízes recuam.", "Acenda a pira, corte o que sufoca as árvores e desça até quem está soprando o fogo errado."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "braseiro", "label": "Pira dos lenhadores", "verb": "DEFENDA A PIRA", "hint": "Acenda e resista a 3 ondas"},
			{"goal": "selar", "count": 3, "object": "raizes0", "label": "Raiz faminta", "verb": "CORTE AS RAÍZES", "hint": "Cada raiz cortada acorda os guardas dela"},
			{"goal": "chefe", "where": "toca"}],
		"reward": {"gold": 400, "scrolls": 3, "item": "raro"}},
	{"name": "Os que sumiram no lodo", "where": "pantano",
		"intro": ["Quatro pescadores não voltaram. Há casulos boiando no pântano.", "Abra os casulos. Se Dona Lama aparecer, não negocie."],
		"steps": [
			{"goal": "selar", "count": 4, "object": "casulo0", "label": "Casulo", "verb": "ABRA OS CASULOS", "hint": "Quem teceu o casulo está por perto"},
			{"goal": "elite", "kind": "brutamontes", "nick": "Dona Lama", "hint": "Ela guarda a entrada da caverna como quem guarda a despensa"},
			{"goal": "chefe", "where": "lodacal"}],
		"reward": {"gold": 760, "scrolls": 3, "item": "raro"}},
	{"name": "Ossos que marcham", "where": "ermo",
		"intro": ["Os ossos do ermo estão formando fileiras. Alguém dá as ordens.", "Derrube o capitão e depois segure o marco antes que o exército se refaça."],
		"steps": [
			{"goal": "elite", "kind": "guardiao", "nick": "Capitão Costela", "hint": "Sem capitão, os ossos viram só ossos"},
			{"goal": "ondas", "count": 3, "object": "estatua", "label": "Marco dos caídos", "verb": "SEGURE O MARCO", "hint": "Toque no marco e resista a 3 ondas"},
			{"goal": "chefe", "where": "ossario"}],
		"reward": {"gold": 620, "scrolls": 4, "item": "conjunto"}},
	{"name": "Os nomes esquecidos", "where": "ruinas",
		"intro": ["A Viúva Pálida apagou os nomes da cidade. Sem nome, ninguém descansa.", "Leia as colunas em voz alta e acenda o fogo do velório."],
		"steps": [
			{"goal": "selar", "count": 4, "object": "coluna0", "label": "Coluna com nomes", "verb": "LEIA OS NOMES", "hint": "Quem ouve o próprio nome levanta furioso"},
			{"goal": "ondas", "count": 3, "object": "braseiro", "label": "Fogo do velório", "verb": "VELE OS MORTOS", "hint": "Acenda e resista a 3 ondas"},
			{"goal": "chefe", "where": "catacumba"}],
		"reward": {"gold": 720, "scrolls": 4, "item": "raro"}},
	{"name": "O martelo que não para", "where": "vale",
		"intro": ["Toda noite a forja sob o vale fabrica um soldado novo.", "Apague os fornos de carvão, quebre o capataz e cale o martelo."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "tocaqueimada0", "label": "Forno de carvão", "verb": "APAGUE OS FORNOS", "hint": "Apagar o forno chama os foguistas"},
			{"goal": "elite", "kind": "brutamontes", "nick": "Capataz Brasa-Velha", "hint": "É ele que alimenta o martelo"},
			{"goal": "chefe", "where": "forja"}],
		"reward": {"gold": 1260, "scrolls": 4, "item": "conjunto"}},
	{"name": "O farol no gelo", "where": "geleira",
		"intro": ["Uma caravana está perdida na nevasca. O velho farol pode guiar essa gente.", "Mantenha o farol aceso e depois acerte as contas com a fera que os seguia."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "braseiro", "label": "Farol gelado", "verb": "ACENDA O FAROL", "hint": "Acenda e resista a 3 ondas"},
			{"goal": "elite", "kind": "colosso", "nick": "Presa Fria", "hint": "A fera que rondava a caravana"},
			{"goal": "chefe", "where": "cristal"}],
		"reward": {"gold": 1020, "scrolls": 5, "item": "raro"}},
	{"name": "Quem cavou de volta", "where": "minas",
		"intro": ["Os mineiros fugiram deixando os vagonetes cheios de pólvora.", "Exploda os túneis abertos e depois segure o elevador."],
		"steps": [
			{"goal": "selar", "count": 4, "object": "vagonete0", "label": "Vagonete de pólvora", "verb": "EXPLODA OS TÚNEIS", "hint": "O barulho atrai o que mora no escuro"},
			{"goal": "ondas", "count": 3, "object": "braseiro", "label": "Fornalha do elevador", "verb": "LIGUE O ELEVADOR", "hint": "Acenda a fornalha e resista a 3 ondas"},
			{"goal": "chefe", "where": "escavacao"}],
		"reward": {"gold": 1180, "scrolls": 5, "item": "raro"}},
	{"name": "A guarnição fantasma", "where": "fortaleza",
		"intro": ["A fortaleza ainda hasteia bandeiras, e os soldados mortos obedecem a elas.", "Derrube os estandartes, vença o capitão e abra as celas por baixo."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "estandarte0", "label": "Estandarte", "verb": "DERRUBE OS ESTANDARTES", "hint": "Os guardas morrem defendendo a bandeira"},
			{"goal": "elite", "kind": "guardiao", "nick": "Capitão Ferrolho", "hint": "Ele tem a chave do calabouço"},
			{"goal": "chefe", "where": "calabouco"}],
		"reward": {"gold": 2010, "scrolls": 5, "item": "conjunto"}},
	{"name": "A coroa caída", "where": "trono",
		"intro": ["O rei chama cada morto pelo nome. É hora de fazê-lo calar.", "Profane o altar de crânios, derrube a mão direita dele e depois a coroa."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "pilhacranios0", "label": "Altar de crânios", "verb": "PROFANE O ALTAR", "hint": "Toque no altar e resista a 3 ondas"},
			{"goal": "elite", "kind": "colosso", "nick": "A Mão do Rei", "hint": "Ninguém chega ao rei sem passar por ela"},
			{"goal": "chefe", "where": "salao"}],
		"reward": {"gold": 2200, "scrolls": 6, "item": "unico"}},
	# ---------------------------------------------------------------- Ato 2
	{"name": "Além da coroa", "goal": "falar", "where": "vila",
		"intro": ["A coroa era um cadeado, e você o quebrou.", "Atrás do trono há uma terra pior. É o Ato 2."],
		"reward": {"gold": 1200, "scrolls": 6}},
	{"name": "O gigante que respira", "where": "charneca",
		"intro": ["O chão da charneca sobe e desce. Há algo grande respirando lá embaixo.", "Os menires o mantinham dormindo. Reative-os."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "menir0", "label": "Menir apagado", "verb": "REATIVE OS MENIRES", "hint": "A pedra acesa irrita o que rasteja"},
			{"goal": "elite", "kind": "golem", "nick": "Pedra-Mãe", "hint": "Um pedaço do gigante já se levantou"},
			{"goal": "chefe", "where": "tumulo"}],
		"reward": {"gold": 1900, "scrolls": 5, "item": "raro"}},
	{"name": "A floresta que não acaba", "where": "queimada",
		"intro": ["A floresta queima há cem anos. A fonte antiga ainda pode apagar o coração do fogo.", "Desperte a fonte e derrube as árvores que espalham as chamas."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "estatua", "label": "Fonte antiga", "verb": "DESPERTE A FONTE", "hint": "Toque na estátua e resista a 3 ondas"},
			{"goal": "selar", "count": 3, "object": "arvorechamas0", "label": "Árvore em chamas", "verb": "DERRUBE AS ÁRVORES", "hint": "O fogo tem filhos, e eles protegem a mãe"},
			{"goal": "chefe", "where": "vulcao"}],
		"reward": {"gold": 3130, "scrolls": 5, "item": "conjunto"}},
	{"name": "A despensa da Matriarca", "where": "brejo",
		"intro": ["O brejo está coberto de ovos. Quando chocarem, a vila não terá chance.", "Destrua as ninhadas antes que a mãe perceba."],
		"steps": [
			{"goal": "selar", "count": 4, "object": "casulo1", "label": "Ninhada", "verb": "DESTRUA AS NINHADAS", "hint": "Mexer num ovo chama a ninhada inteira"},
			{"goal": "elite", "kind": "aranha", "nick": "A Tecelã", "hint": "A filha mais velha da Matriarca"},
			{"goal": "chefe", "where": "ninho"}],
		"reward": {"gold": 2380, "scrolls": 5, "item": "raro"}},
	{"name": "A noite da alcateia", "where": "tundra",
		"intro": ["Os lobos já sentiram o seu cheiro. Cace o batedor antes que ele chame os outros.", "Depois acenda o totem e deixe a alcateia vir até você."],
		"steps": [
			{"goal": "elite", "kind": "lobo", "nick": "Orelha Rasgada", "hint": "O batedor da alcateia"},
			{"goal": "ondas", "count": 3, "object": "totem0", "label": "Totem de caça", "verb": "ENFRENTE A ALCATEIA", "hint": "Toque no totem e resista a 3 ondas"},
			{"goal": "chefe", "where": "caverna_gelo"}],
		"reward": {"gold": 3790, "scrolls": 5, "item": "conjunto"}},
	{"name": "Flores para quem não volta", "where": "penumbra",
		"intro": ["No jardim, cada arco de espinhos prende o rosto de alguém.", "Corte os arcos e pergunte ao jardineiro quem os plantou."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "arcoespinhos0", "label": "Arco de espinhos", "verb": "CORTE OS ESPINHOS", "hint": "Os rostos soltos não agradecem"},
			{"goal": "elite", "kind": "espectro", "nick": "O Jardineiro", "hint": "Ele rega as rosas com o que sobra de quem passa"},
			{"goal": "chefe", "where": "abismo"}],
		"reward": {"gold": 2860, "scrolls": 5, "item": "raro"}},
	{"name": "O banquete interrompido", "where": "matadouro",
		"intro": ["Alguém anda enchendo um poço, balde por balde.", "Solte os ganchos, vire a mesa e desça atrás do cozinheiro."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "gancho0", "label": "Gancho cheio", "verb": "ESVAZIE OS GANCHOS", "hint": "Os açougueiros não dividem a comida"},
			{"goal": "ondas", "count": 3, "object": "braseiro", "label": "Caldeirão", "verb": "VIRE O CALDEIRÃO", "hint": "Toque no caldeirão e resista a 3 ondas"},
			{"goal": "chefe", "where": "poco"}],
		"reward": {"gold": 4450, "scrolls": 5, "item": "conjunto"}},
	{"name": "Luz que corta", "where": "prismas",
		"intro": ["Os prismas mandam a luz para o coração do deserto, e ele cresce.", "Quebre os prismas e cegue o vigia."],
		"steps": [
			{"goal": "selar", "count": 4, "object": "prismaalto0", "label": "Prisma", "verb": "QUEBRE OS PRISMAS", "hint": "Cada estilhaço acorda um guardião"},
			{"goal": "elite", "kind": "sentinela", "nick": "Olho Partido", "hint": "O vigia que nunca pisca"},
			{"goal": "chefe", "where": "geodo"}],
		"reward": {"gold": 3340, "scrolls": 5, "item": "raro"}},
	{"name": "A ordem que faltava", "where": "ferrugem",
		"intro": ["Um exército inteiro espera uma ordem, e alguém está prestes a dá-la.", "Trave a engrenagem mestra e desmonte o general."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "engrenagem0", "label": "Engrenagem mestra", "verb": "TRAVE A ENGRENAGEM", "hint": "Toque na engrenagem e resista a 3 ondas"},
			{"goal": "elite", "kind": "automato", "nick": "General Enferrujado", "hint": "O único que lembra a ordem"},
			{"goal": "chefe", "where": "fundicao"}],
		"reward": {"gold": 5110, "scrolls": 5, "item": "conjunto"}},
	{"name": "O coração da tempestade", "where": "penhascos",
		"intro": ["A tempestade obedece aos para-raios que alguém fincou nos penhascos.", "Arranque as hastes e chame o raio para o lado certo."],
		"steps": [
			{"goal": "selar", "count": 3, "object": "pararaios0", "label": "Para-raios", "verb": "ARRANQUE AS HASTES", "hint": "As gárgulas fizeram ninho nelas"},
			{"goal": "ondas", "count": 3, "object": "pararaios1", "label": "Haste mestra", "verb": "CHAME O RAIO", "hint": "Toque na haste e resista a 3 ondas"},
			{"goal": "chefe", "where": "olho"}],
		"reward": {"gold": 3820, "scrolls": 5, "item": "raro"}},
	{"name": "O último degrau", "where": "ascensao",
		"intro": ["É o fim da escada. Acenda o candelabro e não deixe que o apaguem.", "Depois passe pelo guardião, e termine isto com Azrael."],
		"steps": [
			{"goal": "ondas", "count": 3, "object": "candelabro0", "label": "Candelabro", "verb": "MANTENHA A LUZ", "hint": "Acenda e resista a 3 ondas"},
			{"goal": "elite", "kind": "anjo", "nick": "Querubim sem Olhos", "hint": "O porteiro da catedral"},
			{"goal": "chefe", "where": "catedral"}],
		"reward": {"gold": 5770, "scrolls": 5, "item": "unico", "dg": "catedral"}},
]

## Quantas missoes antigas cada missao de agora juntou (partidas salvas voltam para o mapa certo).
const OLD_SIZES := [1, 3, 2, 3, 2, 2, 3, 2, 2, 3, 2, 1, 2, 3, 2, 3, 2, 3, 2, 3, 2, 3]
## Partidas de antes do Ato 1 ter dez mapas: a missao antiga -> a de agora.
const LEGACY_QUESTS := [0, 1, 1, 1, 2, 2, 4, 4, 10, 10]


## Tipos de peca de um premio de equipamento (a arma depende da classe).
static func gear_kinds(reward: Dictionary, class_id: String) -> Array:
	var kinds: Array = []
	for token in reward.get("gear", []):
		if token == "armas":
			kinds.append_array({"ladino": ["adaga", "adaga"], "arqueiro": ["arco"], "mago": ["cajado"]}.get(class_id, ["arma"]))
		else:
			kinds.append(token)
	return kinds


const ACTS := 2
const PER_ACT := 10


## Nivel dos monstros de um lugar. O `level` da tabela e o degrau dos premios; os bichos acompanham
## o nivel em que o heroi costuma chegar, que e cerca do dobro (cemiterio 1, bosque 4, toca 6...).
static func level_of(id: String) -> int:
	if id == Net.BOSS_AREA:
		return int(Net.boss.get("level", 1))
	var step: int = AREAS[id].level
	return 1 if step <= 1 else step * 2


static func act_of(id: String) -> int:
	return AREAS.get(id, {}).get("act", 1)


## Ambiente hostil: a resistencia que o lugar pede, pelo degrau dele. O comeco do ato 1 nao pede nada,
## o fim pede 30%; no ato 2 sobe 3 por degrau ate 60% na Catedral.
const HOSTILE_STEPS := [0, 0, 0, 5, 10, 15, 18, 22, 26, 30, 30]


static func resist_need(id: String) -> int:
	if not AREAS.has(id):
		return 0
	var step: int = AREAS[id].level
	var base: int = HOSTILE_STEPS[step - 1] if step <= HOSTILE_STEPS.size() else 30 + (step - 11) * 3
	return mini(base + int(Progress.mode().resist), Hero.RESIST_CAP)


## Os elementos dos bichos (e do chefe) de um lugar.
static func elements_of(id: String) -> Array:
	var spec: Dictionary = AREAS.get(id, {})
	var kinds: Array = spec.get("races", []) + spec.get("tough", [])
	if spec.has("boss"):
		kinds.append(spec.boss[0])
	return Items.ELEMENTS.keys().filter(func(element): return kinds.any(func(kind): return Monster.KINDS[kind].element == element))


## "" quando o lugar nao pede resistencia.
static func hostile_text(id: String) -> String:
	var elements := elements_of(id)
	if resist_need(id) == 0 or elements.is_empty():
		return ""
	return "Ambiente hostil: %d%% de resistência a %s" % [resist_need(id), ", ".join(elements.map(func(e): return Items.ELEMENTS[e].name))]


## Os dez mapas de um ato.
static func maps_of(act: int) -> Array:
	return ORDER.slice((act - 1) * PER_ACT, act * PER_ACT)


static func name_of(id: String) -> String:
	return "Vila" if id == "vila" else AREAS[id].name


static func is_dg(id: String) -> bool:
	return id != "vila" and AREAS[id].has("map")


## Mapa seguinte na jornada ("" no ultimo).
static func next_of(id: String) -> String:
	var i := ORDER.find(id)
	return "" if i < 0 or i + 1 >= ORDER.size() else ORDER[i + 1]


## De onde se chega neste mapa.
static func previous_of(id: String) -> String:
	var i := ORDER.find(id)
	return "vila" if i <= 0 else ORDER[i - 1]


static func loading_art(id: String) -> String:
	var own := "res://assets/ui/loading/%s.png" % id
	if ResourceLoader.exists(own):
		return own
	return "res://assets/ui/loading/%s.png" % AREAS[id].get("art", "trono")
