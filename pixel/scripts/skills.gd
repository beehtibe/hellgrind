class_name Skills
extends RefCounted
## Arvores de habilidade de cada classe. Para um personagem novo, acrescente a classe em CLASSES.

const MAX_LEVEL := 10
## Nivel do personagem que libera cada linha da arvore.
const ROW_LEVELS := [1, 10, 20, 35, 50]

const CLASSES := {
	"paladino": [
		{"name": "COMBATE", "skills": ["giro", "mestria", "vendaval", "pele", "investida", "vigor", "olho", "salto", "carrasco", "chamas", "grito", "terremoto", "demolidor", "estandarte", "desafio"]},
		{"name": "SAGRADO", "skills": ["raio", "devocao", "luz", "escudo", "fervor", "egide", "julgamento", "bencao", "avatar", "nova", "cura", "martelo_divino", "consagracao", "lanca", "cruz", "sentenca"]},
	],
	"ladino": [
		{"name": "ADAGAS", "skills": ["estocada", "afiada", "tempestade", "ligeireza", "passo", "sede", "furacao", "toxinas", "assassino", "veneno", "redemoinho", "execucao", "chakram", "costas", "sangria", "mil_cortes"]},
		{"name": "SOMBRA", "skills": ["laminas", "foco", "pontaria", "fumaca", "reflexos", "agilidade", "chuva", "instinto", "sombra", "adrenalina", "frasco", "espinhos", "marca", "teia", "clones"]},
	],
	"arqueiro": [
		{"name": "ARCO", "skills": ["flecha", "estilhaco", "olhar", "perfurante", "salva", "folego", "ciclone", "chuva_f", "mira", "saraivada", "explosiva", "cacador", "poderoso", "rajada", "trovejante", "fatal"]},
		{"name": "CAÇA", "skills": ["recuo", "vigor_c", "armadilha", "granada", "pesleves", "envenenada", "couro", "letais", "glacial", "selvagem", "mestre_c", "falcao", "minas", "balestra"]},
	],
	"mago": [
		{"name": "ARCANO", "skills": ["misseis", "intelecto", "salva_a", "nova_a", "meditacao", "teleporte", "poder", "foco_a", "barreira", "arquimago", "orbe_a", "singular", "sifao", "estrelas", "implosao"]},
		{"name": "ELEMENTOS", "skills": ["bola", "chama_viva", "queimadura", "gelo_f", "frio", "raio_e", "conduzir", "muro", "gelida", "meteoro", "elemental", "nevasca", "lanca_gelo", "sopro", "trovoada"]},
	],
}

## As duas habilidades com que cada classe comeca (e que entram na barra).
const START := {"paladino": ["giro", "raio"], "ladino": ["estocada", "laminas"], "arqueiro": ["flecha", "recuo"], "mago": ["misseis", "bola"]}
const CLASS_NAMES := {"paladino": "Paladino", "ladino": "Ladino", "arqueiro": "Arqueiro", "mago": "Mago"}
const CLASS_TEXT := {
	"paladino": "Armas pesadas, golpes giratórios e luz sagrada. Resistente e firme na linha de frente.",
	"ladino": "Duas adagas, ataques velozes, venenos e sombras. Frágil, mas rápido e mortal.",
	"arqueiro": "Arco, flechas e armadilhas. Mata de longe, recua rápido e nunca fica parado.",
	"mago": "Cajado, fogo, gelo e raios. Destrói grupos inteiros, mas não aguenta apanhar.",
}

## cell = (coluna, linha) na arvore; need = habilidade que precisa ser aprendida antes.
## kind: "ativa" vai para a barra, "passiva" vale sempre.
## Habilidades magicas: usam o dano magico e a velocidade de conjuracao; as outras, o dano fisico e a de ataque.
const MAGIC := ["raio", "chamas", "escudo", "nova", "cura", "martelo_divino",
		"misseis", "nova_a", "teleporte", "barreira", "bola", "gelo_f", "raio_e", "muro", "meteoro",
		"consagracao", "orbe_a", "singular", "nevasca",
		"explosiva", "glacial", "granada", "frasco",
		"lanca", "cruz", "sentenca", "sifao", "estrelas", "implosao", "lanca_gelo", "sopro", "trovoada"]


static func is_magic(id: String) -> bool:
	return id in MAGIC


const INFO := {
	"giro": {"name": "Golpe Giratório", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Segure a tecla: gira com a arma e segue o mouse."},
	"mestria": {"name": "Mestria em Armas", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta todo o dano causado."},
	"vendaval": {"name": "Vendaval", "kind": "passiva", "cell": Vector2i(0, 1), "need": "giro", "desc": "O Golpe Giratório fica mais forte."},
	"pele": {"name": "Pele de Ferro", "kind": "passiva", "cell": Vector2i(2, 1), "need": "mestria", "desc": "Aumenta a armadura."},
	"investida": {"name": "Investida", "kind": "ativa", "cell": Vector2i(1, 2), "need": "vendaval", "desc": "Dispara na direção do mouse, atropela e atordoa."},
	"vigor": {"name": "Vigor", "kind": "passiva", "cell": Vector2i(2, 2), "need": "pele", "desc": "Aumenta a vida máxima."},
	"olho": {"name": "Olho do Furacão", "kind": "passiva", "cell": Vector2i(0, 3), "need": "vendaval", "desc": "O giro gasta menos mana e alcança mais longe."},
	"salto": {"name": "Salto Esmagador", "kind": "ativa", "cell": Vector2i(1, 3), "need": "investida", "desc": "Salta até o mouse e racha o chão. Precisa de arma."},
	"carrasco": {"name": "Fúria do Carrasco", "kind": "passiva", "cell": Vector2i(0, 4), "need": "olho", "desc": "Grande aumento de todo o dano."},
	"chamas": {"name": "Golpe Flamejante", "kind": "ativa", "cell": Vector2i(2, 4), "need": "vigor", "desc": "Corte largo em chamas; quem é atingido queima."},
	"raio": {"name": "Raio Sagrado", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Dispara luz sagrada na direção do mouse."},
	"devocao": {"name": "Devoção", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta a mana máxima."},
	"luz": {"name": "Luz Radiante", "kind": "passiva", "cell": Vector2i(0, 1), "need": "raio", "desc": "O Raio Sagrado causa mais dano."},
	"escudo": {"name": "Escudo Sagrado", "kind": "ativa", "cell": Vector2i(1, 1), "need": "raio", "desc": "Uma redoma de luz reduz o dano recebido."},
	"fervor": {"name": "Fervor", "kind": "passiva", "cell": Vector2i(2, 1), "need": "devocao", "desc": "A mana se recupera mais rápido."},
	"egide": {"name": "Égide", "kind": "passiva", "cell": Vector2i(1, 2), "need": "fervor", "desc": "Aumenta as quatro resistências."},
	"julgamento": {"name": "Julgamento", "kind": "passiva", "cell": Vector2i(0, 3), "need": "cura", "desc": "O Raio Sagrado dispara vários feixes."},
	"bencao": {"name": "Bênção", "kind": "passiva", "cell": Vector2i(2, 3), "need": "nova", "desc": "A vida se recupera sozinha."},
	"avatar": {"name": "Avatar Sagrado", "kind": "passiva", "cell": Vector2i(1, 4), "need": "martelo_divino", "desc": "Muita vida e resistências."},
	# --- Ladino: adagas
	"estocada": {"name": "Estocada Dupla", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Avança e fura duas vezes em linha reta. Só com adagas."},
	"afiada": {"name": "Lâminas Afiadas", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta todo o dano causado."},
	"tempestade": {"name": "Tempestade de Lâminas", "kind": "ativa", "cell": Vector2i(0, 1), "need": "estocada", "desc": "Adagas passam a voar em volta de você e cortam quem encostar. Só com adagas."},
	"ligeireza": {"name": "Mãos Ligeiras", "kind": "passiva", "cell": Vector2i(2, 1), "need": "afiada", "desc": "Aumenta a velocidade de ataque."},
	"passo": {"name": "Passo Sombrio", "kind": "ativa", "cell": Vector2i(1, 2), "need": "tempestade", "desc": "Some e reaparece mais longe, cortando em volta. Só com adagas."},
	"sede": {"name": "Sede de Sangue", "kind": "passiva", "cell": Vector2i(2, 2), "need": "ligeireza", "desc": "Parte do dano causado volta como vida."},
	"furacao": {"name": "Furacão de Aço", "kind": "passiva", "cell": Vector2i(0, 3), "need": "tempestade", "desc": "A tempestade ganha mais adagas e mais dano."},
	"toxinas": {"name": "Toxinas", "kind": "passiva", "cell": Vector2i(1, 3), "need": "passo", "desc": "O veneno queima mais forte."},
	"assassino": {"name": "Assassino", "kind": "passiva", "cell": Vector2i(0, 4), "need": "furacao", "desc": "Grande aumento de todo o dano."},
	"veneno": {"name": "Lâmina Envenenada", "kind": "ativa", "cell": Vector2i(2, 4), "need": "sede", "desc": "Por um tempo, seus golpes e adagas envenenam. Só com adagas."},
	# --- Ladino: sombra
	"laminas": {"name": "Leque de Adagas", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Arremessa adagas em leque na direção do mouse. Só com adagas."},
	"foco": {"name": "Concentração", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta a mana máxima."},
	"pontaria": {"name": "Pontaria", "kind": "passiva", "cell": Vector2i(0, 1), "need": "laminas", "desc": "As adagas arremessadas causam mais dano."},
	"fumaca": {"name": "Bomba de Fumaça", "kind": "ativa", "cell": Vector2i(1, 1), "need": "laminas", "desc": "Joga uma nuvem: atordoa quem entra e protege você dentro dela. Só com adagas."},
	"reflexos": {"name": "Reflexos", "kind": "passiva", "cell": Vector2i(2, 1), "need": "foco", "desc": "A mana se recupera mais rápido."},
	"agilidade": {"name": "Agilidade", "kind": "passiva", "cell": Vector2i(1, 2), "need": "reflexos", "desc": "Aumenta a velocidade de movimento."},
	"chuva": {"name": "Chuva de Aço", "kind": "passiva", "cell": Vector2i(0, 3), "need": "pontaria", "desc": "O Leque lança mais adagas."},
	"instinto": {"name": "Instinto", "kind": "passiva", "cell": Vector2i(2, 3), "need": "adrenalina", "desc": "A vida se recupera sozinha."},
	"sombra": {"name": "Mestre das Sombras", "kind": "passiva", "cell": Vector2i(1, 4), "need": "frasco", "desc": "Mais vida e resistências."},
	# --- Paladino: habilidades novas
	"grito": {"name": "Grito de Guerra", "kind": "ativa", "cell": Vector2i(1, 1), "need": "giro", "desc": "Um berro que atordoa e empurra quem está em volta e deixa você mais rápido."},
	"terremoto": {"name": "Terremoto", "kind": "ativa", "cell": Vector2i(1, 4), "need": "salto", "desc": "Três ondas de choque se abrem a partir de você. Precisa de arma."},
	"nova": {"name": "Nova Sagrada", "kind": "ativa", "cell": Vector2i(2, 2), "need": "fervor", "desc": "Uma explosão de luz sagrada estoura no ponto do mouse e fere tudo em volta dele."},
	"cura": {"name": "Mão Curativa", "kind": "ativa", "cell": Vector2i(0, 2), "need": "luz", "desc": "Recupera uma parte da sua vida."},
	"martelo_divino": {"name": "Martelo Divino", "kind": "ativa", "cell": Vector2i(1, 3), "need": "egide", "desc": "Uma coluna de luz desaba no ponto do mouse e atordoa."},
	# --- Ladino: habilidades novas
	"redemoinho": {"name": "Redemoinho de Lâminas", "kind": "ativa", "cell": Vector2i(1, 1), "need": "estocada", "desc": "Corta duas vezes tudo ao redor. Só com adagas."},
	"execucao": {"name": "Execução", "kind": "ativa", "cell": Vector2i(1, 4), "need": "toxinas", "desc": "Avança e golpeia o inimigo à frente; dano dobrado em quem está quase morto. Só com adagas."},
	"adrenalina": {"name": "Adrenalina", "kind": "ativa", "cell": Vector2i(2, 2), "need": "reflexos", "desc": "Por um tempo, ataca e anda bem mais rápido."},
	"frasco": {"name": "Frasco Ácido", "kind": "ativa", "cell": Vector2i(1, 3), "need": "agilidade", "desc": "Arremessa um frasco: fere, envenena e deixa o chão corroendo."},
	# --- Arqueiro: arco
	"flecha": {"name": "Tiro Certeiro", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Atira uma flecha na direção do mouse. Só com arco."},
	"olhar": {"name": "Olhar de Águia", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta todo o dano causado."},
	"perfurante": {"name": "Flechas Perfurantes", "kind": "passiva", "cell": Vector2i(0, 1), "need": "flecha", "desc": "O Tiro Certeiro atravessa os inimigos e causa mais dano."},
	"salva": {"name": "Salva de Flechas", "kind": "ativa", "cell": Vector2i(1, 1), "need": "flecha", "desc": "Atira várias flechas em leque. Só com arco."},
	"folego": {"name": "Fôlego", "kind": "passiva", "cell": Vector2i(2, 1), "need": "olhar", "desc": "A mana se recupera mais rápido."},
	"chuva_f": {"name": "Chuva de Flechas", "kind": "ativa", "cell": Vector2i(1, 2), "need": "salva", "desc": "Flechas caem do céu na área do mouse por alguns segundos. Só com arco."},
	"mira": {"name": "Mira Mortal", "kind": "passiva", "cell": Vector2i(2, 2), "need": "folego", "desc": "Aumenta todo o dano causado."},
	"saraivada": {"name": "Saraivada", "kind": "passiva", "cell": Vector2i(1, 3), "need": "chuva_f", "desc": "A Salva de Flechas lança mais flechas."},
	"explosiva": {"name": "Flecha Explosiva", "kind": "ativa", "cell": Vector2i(0, 3), "need": "ciclone", "desc": "A flecha explode ao acertar e queima quem está perto. Só com arco."},
	"cacador": {"name": "Caçador Implacável", "kind": "passiva", "cell": Vector2i(1, 4), "need": "saraivada", "desc": "Grande aumento de todo o dano."},
	"poderoso": {"name": "Tiro Poderoso", "kind": "ativa", "cell": Vector2i(2, 4), "need": "mira", "desc": "Uma flecha enorme que atravessa tudo e arremessa quem acerta. Só com arco."},
	"estilhaco": {"name": "Flecha Estilhaçante", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "A flecha estoura ao acertar e lança estilhaços para todos os lados. Só com arco."},
	"ciclone": {"name": "Ciclone de Flechas", "kind": "ativa", "cell": Vector2i(0, 2), "need": "perfurante", "desc": "Duas voltas de flechas saem em todas as direções e atravessam os inimigos. Só com arco."},
	# --- Arqueiro: caça
	"granada": {"name": "Granada de Pólvora", "kind": "ativa", "cell": Vector2i(1, 1), "need": "recuo", "desc": "Arremessa pólvora no ponto do mouse: explode, empurra e deixa o chão em chamas."},
	"recuo": {"name": "Salto Evasivo", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Salta na direção do mouse e fica intocável por um instante."},
	"vigor_c": {"name": "Vigor Selvagem", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta a vida máxima."},
	"armadilha": {"name": "Armadilha de Espinhos", "kind": "ativa", "cell": Vector2i(0, 1), "need": "recuo", "desc": "Deixa uma armadilha no chão: quem pisar leva dano e fica atordoado."},
	"pesleves": {"name": "Pés Leves", "kind": "passiva", "cell": Vector2i(2, 1), "need": "vigor_c", "desc": "Aumenta a velocidade de movimento."},
	"envenenada": {"name": "Flechas Envenenadas", "kind": "ativa", "cell": Vector2i(1, 2), "need": "armadilha", "desc": "Por um tempo, seus golpes e flechas envenenam."},
	"couro": {"name": "Couro Curtido", "kind": "passiva", "cell": Vector2i(2, 2), "need": "pesleves", "desc": "Aumenta a armadura."},
	"letais": {"name": "Armadilhas Letais", "kind": "passiva", "cell": Vector2i(0, 3), "need": "armadilha", "desc": "As armadilhas causam muito mais dano."},
	"glacial": {"name": "Flecha Glacial", "kind": "ativa", "cell": Vector2i(1, 3), "need": "envenenada", "desc": "A flecha congela quem está perto do alvo. Só com arco."},
	"selvagem": {"name": "Regeneração Selvagem", "kind": "passiva", "cell": Vector2i(2, 3), "need": "couro", "desc": "A vida se recupera sozinha."},
	"mestre_c": {"name": "Mestre Caçador", "kind": "passiva", "cell": Vector2i(1, 4), "need": "glacial", "desc": "Mais vida e resistências."},
	# --- Mago: arcano
	"misseis": {"name": "Míssil Arcano", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Dispara energia arcana na direção do mouse. Só com cajado."},
	"intelecto": {"name": "Intelecto", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta a mana máxima."},
	"salva_a": {"name": "Salva Arcana", "kind": "passiva", "cell": Vector2i(0, 1), "need": "misseis", "desc": "O Míssil Arcano dispara vários projéteis."},
	"nova_a": {"name": "Nova Arcana", "kind": "ativa", "cell": Vector2i(1, 1), "need": "misseis", "desc": "Liga e desliga. Ligada, pulsa energia que fere todos por perto e gasta mana a cada pulso. Só com cajado."},
	"meditacao": {"name": "Meditação", "kind": "passiva", "cell": Vector2i(2, 1), "need": "intelecto", "desc": "A mana se recupera mais rápido."},
	"teleporte": {"name": "Teleporte", "kind": "ativa", "cell": Vector2i(1, 2), "need": "nova_a", "desc": "Aparece instantaneamente no ponto do mouse."},
	"poder": {"name": "Poder Arcano", "kind": "passiva", "cell": Vector2i(2, 2), "need": "meditacao", "desc": "Aumenta todo o dano causado."},
	"foco_a": {"name": "Foco Arcano", "kind": "passiva", "cell": Vector2i(0, 3), "need": "salva_a", "desc": "Aumenta todo o dano causado."},
	"barreira": {"name": "Barreira Arcana", "kind": "ativa", "cell": Vector2i(1, 3), "need": "teleporte", "desc": "Uma redoma de energia reduz o dano recebido."},
	"arquimago": {"name": "Arquimago", "kind": "passiva", "cell": Vector2i(1, 4), "need": "barreira", "desc": "Grande aumento de todo o dano e de mana."},
	# --- Mago: elementos
	"bola": {"name": "Bola de Fogo", "kind": "ativa", "cell": Vector2i(0, 0), "need": "", "desc": "Uma bola de fogo que explode ao acertar e queima. Só com cajado."},
	"chama_viva": {"name": "Chama Viva", "kind": "passiva", "cell": Vector2i(2, 0), "need": "", "desc": "Aumenta todo o dano causado."},
	"queimadura": {"name": "Queimadura", "kind": "passiva", "cell": Vector2i(0, 1), "need": "bola", "desc": "O fogo queima por mais tempo e mais forte."},
	"gelo_f": {"name": "Nova de Gelo", "kind": "ativa", "cell": Vector2i(1, 1), "need": "nevasca", "desc": "Uma onda gelada congela quem está em volta. Só com cajado."},
	"frio": {"name": "Frio Cortante", "kind": "passiva", "cell": Vector2i(1, 2), "need": "gelo_f", "desc": "A Nova de Gelo causa mais dano e congela por mais tempo."},
	"raio_e": {"name": "Relâmpago", "kind": "ativa", "cell": Vector2i(2, 2), "need": "chama_viva", "desc": "Um raio que salta de inimigo em inimigo. Só com cajado."},
	"conduzir": {"name": "Condutor", "kind": "passiva", "cell": Vector2i(2, 3), "need": "raio_e", "desc": "O Relâmpago salta mais vezes."},
	"muro": {"name": "Muralha de Fogo", "kind": "ativa", "cell": Vector2i(0, 3), "need": "queimadura", "desc": "Uma barreira de chamas no ponto do mouse queima quem passar. Só com cajado."},
	"gelida": {"name": "Pele Gélida", "kind": "passiva", "cell": Vector2i(1, 3), "need": "frio", "desc": "Aumenta as quatro resistências."},
	"meteoro": {"name": "Meteoro", "kind": "ativa", "cell": Vector2i(0, 4), "need": "muro", "desc": "Um meteoro cai no ponto do mouse depois de um instante. Só com cajado."},
	"elemental": {"name": "Mestre Elemental", "kind": "passiva", "cell": Vector2i(2, 4), "need": "conduzir", "desc": "Grande aumento de todo o dano."},
	# --- Para toda classe ter 12 ativas
	"consagracao": {"name": "Consagração", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "Consagra o chão onde você está: fere quem pisa e cura você enquanto ficar dentro."},
	"chakram": {"name": "Lâmina Retornante", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "Arremessa uma lâmina giratória que atravessa tudo, vai e volta. Só com adagas."},
	"espinhos": {"name": "Espinhos Sombrios", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "Uma fileira de espinhos de sombra rompe o chão na direção do mouse e atordoa."},
	"orbe_a": {"name": "Orbe Arcano", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "Um orbe lento que solta raios em quem está perto e estoura no fim. Só com cajado."},
	"singular": {"name": "Vórtice Arcano", "kind": "ativa", "cell": Vector2i(2, 3), "need": "poder", "desc": "Um redemoinho no ponto do mouse puxa os inimigos para o centro e estoura no fim. Só com cajado."},
	"nevasca": {"name": "Nevasca", "kind": "ativa", "cell": Vector2i(1, 0), "need": "", "desc": "Cacos de gelo caem na área do mouse, ferem e travam quem está nela. Só com cajado."},
	# --- Habilidades novas (quarta coluna de cada arvore): tres de um alvo e tres de area por classe.
	"demolidor": {"name": "Golpe Demolidor", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Um golpe de cima para baixo no inimigo à frente: dano enorme e ele passa a receber mais dano de tudo por um tempo. Precisa de arma."},
	"estandarte": {"name": "Estandarte de Guerra", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Finca um estandarte no chão: fere quem está em volta e, enquanto você estiver perto dele, todo o seu dano aumenta."},
	"desafio": {"name": "Corrente do Desafio", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Lança uma corrente no inimigo perto do mouse, arrasta ele até você, fere e atordoa. Precisa de arma."},
	"lanca": {"name": "Lança Celestial", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Uma lança de luz acerta o primeiro inimigo com muita força e o marca: ele recebe mais dano por um tempo."},
	"cruz": {"name": "Cruz Ardente", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Uma cruz de luz se abre no chão a partir do ponto do mouse: os quatro braços ferem e atordoam."},
	"sentenca": {"name": "Sentença", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Marca com um selo sagrado todos os inimigos na área do mouse; um instante depois cada selo explode e fere quem está em volta."},
	"costas": {"name": "Golpe pelas Costas", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Some e aparece atrás do inimigo perto do mouse com uma punhalada que sempre é crítica. Só com adagas."},
	"sangria": {"name": "Sangria", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Um corte largo à frente: todos os atingidos sangram por alguns segundos. Só com adagas."},
	"mil_cortes": {"name": "Mil Cortes", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Seis cortes rápidos no inimigo à frente, cada um mais forte que o anterior. Só com adagas."},
	"marca": {"name": "Marca da Morte", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Um dardo sombrio fere e marca o alvo: ele recebe mais dano de tudo e, se morrer marcado, explode em sombras. Só com adagas."},
	"teia": {"name": "Teia de Aço", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Arremessa uma rede de arame farpado no ponto do mouse: quem está dentro fica preso e sangra."},
	"clones": {"name": "Clones Sombrios", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Sombras suas surgem em volta e arremessam adagas em quem chegar perto por alguns segundos."},
	"rajada": {"name": "Rajada", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Cinco flechas, uma atrás da outra, no mesmo alvo. Só com arco."},
	"trovejante": {"name": "Flecha Trovejante", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Uma flecha carregada que atravessa os inimigos, solta raios em quem está perto do caminho e estoura em trovão no fim. Só com arco."},
	"fatal": {"name": "Disparo Fatal", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Uma flecha pesadíssima; dano dobrado em alvo atordoado ou com a vida quase cheia. Só com arco."},
	"falcao": {"name": "Falcão Caçador", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Solta um falcão que mergulha sem parar no inimigo perto do mouse por alguns segundos."},
	"minas": {"name": "Campo Minado", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Espalha minas em volta do ponto do mouse; cada uma explode quando um inimigo pisa. Conta como armadilha."},
	"balestra": {"name": "Balestra Sentinela", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Monta uma balestra no chão que atira sozinha nos inimigos por perto durante alguns segundos."},
	"sifao": {"name": "Sifão Arcano", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Prende um fio de energia no inimigo perto do mouse: fere várias vezes e devolve mana. Só com cajado."},
	"estrelas": {"name": "Chuva de Estrelas", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Estrelas arcanas caem em volta de você por alguns segundos, acompanhando você. Só com cajado."},
	"implosao": {"name": "Implosão", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Esmaga o inimigo perto do mouse com a gravidade: quanto mais vida ele tem, maior o dano. Só com cajado."},
	"lanca_gelo": {"name": "Lança de Gelo", "kind": "ativa", "cell": Vector2i(3, 1), "need": "", "desc": "Uma estaca de gelo congela o alvo; em quem já está congelado ou atordoado ela estilhaça com dano muito maior. Só com cajado."},
	"sopro": {"name": "Sopro Ardente", "kind": "ativa", "cell": Vector2i(3, 2), "need": "", "desc": "Um jorro de fogo em leque à frente por um instante: fere várias vezes e queima. Só com cajado."},
	"trovoada": {"name": "Trovoada", "kind": "ativa", "cell": Vector2i(3, 3), "need": "", "desc": "Uma nuvem negra no ponto do mouse joga raios nos inimigos embaixo dela por alguns segundos. Só com cajado."},
}

## Tags de cada habilidade ativa: o jeito dela. O que faz o dano subir sai de scaling_text().
const TAGS := {
	"giro": ["Ataque", "Físico", "Corpo a corpo", "Giro", "Área"],
	"investida": ["Ataque", "Físico", "Corpo a corpo", "Movimento", "Controle"],
	"salto": ["Ataque", "Físico", "Movimento", "Área"],
	"chamas": ["Magia", "Fogo", "Corpo a corpo", "Área", "Queimadura"],
	"grito": ["Físico", "Área", "Controle"],
	"terremoto": ["Ataque", "Físico", "Área"],
	"raio": ["Magia", "Sagrado", "Projétil"],
	"escudo": ["Magia", "Sagrado", "Defesa", "Duração"],
	"nova": ["Magia", "Sagrado", "Área"],
	"cura": ["Magia", "Sagrado", "Cura"],
	"martelo_divino": ["Magia", "Sagrado", "Área", "Controle"],
	"estocada": ["Ataque", "Físico", "Corpo a corpo", "Movimento"],
	"tempestade": ["Ataque", "Físico", "Giro", "Área", "Duração"],
	"passo": ["Ataque", "Físico", "Movimento", "Área"],
	"veneno": ["Veneno", "Duração"],
	"redemoinho": ["Ataque", "Físico", "Corpo a corpo", "Giro", "Área"],
	"execucao": ["Ataque", "Físico", "Corpo a corpo", "Movimento"],
	"laminas": ["Ataque", "Físico", "Projétil"],
	"fumaca": ["Área", "Controle", "Defesa", "Duração"],
	"adrenalina": ["Reforço", "Duração"],
	"frasco": ["Magia", "Veneno", "Projétil", "Área"],
	"flecha": ["Ataque", "Físico", "Projétil"],
	"estilhaco": ["Ataque", "Físico", "Projétil", "Área"],
	"salva": ["Ataque", "Físico", "Projétil"],
	"ciclone": ["Ataque", "Físico", "Projétil", "Área"],
	"chuva_f": ["Ataque", "Físico", "Área", "Duração"],
	"explosiva": ["Magia", "Fogo", "Projétil", "Área", "Queimadura"],
	"poderoso": ["Ataque", "Físico", "Projétil"],
	"recuo": ["Movimento", "Defesa"],
	"armadilha": ["Físico", "Armadilha", "Área", "Controle"],
	"granada": ["Magia", "Fogo", "Projétil", "Área"],
	"envenenada": ["Veneno", "Duração"],
	"glacial": ["Magia", "Gelo", "Projétil", "Área", "Controle"],
	"misseis": ["Magia", "Arcano", "Projétil"],
	"nova_a": ["Magia", "Arcano", "Área", "Duração"],
	"teleporte": ["Magia", "Arcano", "Movimento"],
	"barreira": ["Magia", "Arcano", "Defesa", "Duração"],
	"bola": ["Magia", "Fogo", "Projétil", "Área", "Queimadura"],
	"gelo_f": ["Magia", "Gelo", "Área", "Controle"],
	"raio_e": ["Magia", "Raio", "Projétil"],
	"muro": ["Magia", "Fogo", "Área", "Duração"],
	"meteoro": ["Magia", "Fogo", "Área", "Controle", "Queimadura"],
	"consagracao": ["Magia", "Sagrado", "Área", "Cura", "Duração"],
	"chakram": ["Ataque", "Físico", "Projétil"],
	"espinhos": ["Ataque", "Físico", "Área", "Controle"],
	"orbe_a": ["Magia", "Arcano", "Projétil", "Área"],
	"singular": ["Magia", "Arcano", "Área", "Controle", "Duração"],
	"nevasca": ["Magia", "Gelo", "Área", "Controle", "Duração"],
	"demolidor": ["Ataque", "Físico", "Corpo a corpo", "Um alvo", "Controle"],
	"estandarte": ["Físico", "Área", "Reforço", "Duração"],
	"desafio": ["Ataque", "Físico", "Um alvo", "Controle"],
	"lanca": ["Magia", "Sagrado", "Projétil", "Um alvo"],
	"cruz": ["Magia", "Sagrado", "Área", "Controle"],
	"sentenca": ["Magia", "Sagrado", "Área"],
	"costas": ["Ataque", "Físico", "Movimento", "Um alvo"],
	"sangria": ["Ataque", "Físico", "Corpo a corpo", "Área", "Sangramento"],
	"mil_cortes": ["Ataque", "Físico", "Corpo a corpo", "Um alvo"],
	"marca": ["Ataque", "Físico", "Projétil", "Um alvo"],
	"teia": ["Físico", "Área", "Controle", "Sangramento", "Duração"],
	"clones": ["Ataque", "Físico", "Projétil", "Área", "Duração"],
	"rajada": ["Ataque", "Físico", "Projétil", "Um alvo"],
	"trovejante": ["Ataque", "Físico", "Raio", "Projétil", "Área"],
	"fatal": ["Ataque", "Físico", "Projétil", "Um alvo"],
	"falcao": ["Ataque", "Físico", "Um alvo", "Duração"],
	"minas": ["Físico", "Armadilha", "Área"],
	"balestra": ["Ataque", "Físico", "Projétil", "Área", "Duração"],
	"sifao": ["Magia", "Arcano", "Um alvo"],
	"estrelas": ["Magia", "Arcano", "Área", "Duração"],
	"implosao": ["Magia", "Arcano", "Um alvo"],
	"lanca_gelo": ["Magia", "Gelo", "Projétil", "Um alvo", "Controle"],
	"sopro": ["Magia", "Fogo", "Área", "Queimadura"],
	"trovoada": ["Magia", "Raio", "Área", "Duração"],
}

## As que ficam mais rapidas (mais golpes por segundo) com velocidade de ataque / conjuracao: o giro e
## as que nao tem recarga.
const SPEEDS_UP := ["giro", "estocada", "laminas", "flecha", "raio", "misseis", "bola"]


static func tags_text(id: String) -> String:
	return "  ·  ".join(TAGS.get(id, []))


## O que faz a habilidade bater mais, igual a conta de Hero ("" = nada: ela nao fere).
static func scaling_text(id: String) -> String:
	if id == "cura":
		return "Vida máxima"
	var poison := id in ["veneno", "envenenada"]
	var hurts: bool = poison or id in ["giro", "investida", "salto", "chamas", "estocada", "tempestade", "passo", "raio", "laminas"] 			or NUM.get(id, {}).has("power")
	if not hurts:
		return ""
	var attribute := "Inteligência"
	if not is_magic(id):
		attribute = "Destreza" if id == "laminas" or id in CLASSES.arqueiro[0].skills or id in CLASSES.arqueiro[1].skills else "Força"
	var parts: Array = []
	# Raio Sagrado e Leque de Adagas tem dano proprio: a arma e o "Dano %" nao entram.
	if id not in ["raio", "laminas"]:
		parts.append_array(["Dano da arma", "Dano %"])
	parts.append("Dano mágico" if is_magic(id) else "Dano físico")
	parts.append(attribute)
	if id in SPEEDS_UP:
		parts.append("Vel. de conjuração" if is_magic(id) else "Vel. de ataque")
	return ", ".join(parts)


## Passivas que somam dano (fracao por nivel) em todo ataque.
const DAMAGE_BONUS := {"mestria": 0.05, "carrasco": 0.08, "afiada": 0.05, "assassino": 0.08, "olhar": 0.05, "mira": 0.05, "cacador": 0.08,
		"poder": 0.05, "foco_a": 0.05, "arquimago": 0.08, "chama_viva": 0.05, "elemental": 0.08}

## Quanto mais dano o alvo recebe de tudo depois do Golpe Demolidor, da Lanca Celestial e da Marca da Morte.
const EXPOSE := {"demolidor": 0.25, "lanca": 0.2, "marca": 0.3}


## Estandarte de Guerra: dano a mais enquanto o heroi esta perto dele.
static func banner_bonus(level: int) -> float:
	return 0.12 + 0.018 * level


## Grito de Guerra: tambem deixa o heroi mais rapido por CRY_TIME segundos.
const CRY_TIME := 6.0


static func cry_speed(level: int) -> int:      # % de movimento: 5 no nivel 1, 25 no ultimo
	return roundi(lerpf(5.0, 25.0, (clampi(level, 1, MAX_LEVEL) - 1) / float(MAX_LEVEL - 1)))


## Numeros das habilidades novas: [valor no nivel 0, ganho por nivel].
const NUM := {
	"grito": {"mana": [14, 1.0], "power": [0.63, 0.084], "radius": [3.2, 0.1], "stun": [1.0, 0.05]},
	"terremoto": {"mana": [28, 1.0], "power": [0.70, 0.126], "radius": [2.6, 0.1]},
	"nova": {"mana": [18, 1.0], "power": [0.70, 0.105], "radius": [4.0, 0.1]},
	"cura": {"mana": [20, 1.0], "heal": [0.16, 0.02]},
	"martelo_divino": {"mana": [26, 1.0], "power": [1.54, 0.245], "radius": [2.6, 0.1], "stun": [1.2, 0.05]},
	"redemoinho": {"mana": [9, 0.5], "power": [0.70, 0.098], "radius": [2.6, 0.05]},
	"execucao": {"mana": [20, 1.0], "power": [2.744, 0.343]},
	"adrenalina": {"mana": [14, 1.0], "time": [6.0, 0.5]},
	"frasco": {"mana": [15, 1.0], "power": [0.84, 0.140], "radius": [2.2, 0.08], "time": [4.0, 0.2]},
	"flecha": {"mana": [4, 0.34], "power": [0.9, 0.12]},
	"salva": {"mana": [9, 1.0], "power": [0.527, 0.066]},
	"estilhaco": {"mana": [11, 0.7], "power": [0.63, 0.091], "radius": [3.0, 0.1]},
	"ciclone": {"mana": [18, 1.0], "power": [0.49, 0.070], "radius": [6.0, 0.15]},
	"granada": {"mana": [16, 1.0], "power": [1.19, 0.182], "radius": [2.8, 0.08]},
	"chuva_f": {"mana": [20, 1.0], "power": [0.32, 0.042], "radius": [2.8, 0.08], "time": [3.0, 0.2]},
	"explosiva": {"mana": [16, 1.0], "power": [2.24, 0.35], "radius": [2.8, 0.08]},
	"poderoso": {"mana": [24, 1.0], "power": [4.2, 0.63]},
	"recuo": {"mana": [8, 0.3], "range": [5.0, 0.15]},
	"armadilha": {"mana": [10, 0.5], "power": [1.26, 0.196], "radius": [1.8, 0.05], "stun": [1.5, 0.05]},
	"envenenada": {"mana": [12, 1.0], "time": [8.0, 0.8]},
	"glacial": {"mana": [18, 1.0], "power": [0.70, 0.105], "radius": [2.5, 0.05], "stun": [1.5, 0.1]},
	"misseis": {"mana": [6, 0.5], "power": [0.8, 0.1]},
	"bola": {"mana": [10, 1.0], "power": [1.5, 0.22], "radius": [1.8, 0.05]},
	"nova_a": {"mana": [5, 0.3], "power": [0.30, 0.044], "radius": [3.4, 0.1]},
	"gelo_f": {"mana": [18, 1.0], "power": [0.63, 0.084], "radius": [4.0, 0.1], "stun": [1.6, 0.1]},
	"raio_e": {"mana": [12, 1.0], "power": [2.64, 0.374]},
	"teleporte": {"mana": [12, 0.5], "range": [8.0, 0.3]},
	"barreira": {"mana": [22, 1.0], "time": [5.0, 0.5], "block": [0.4, 0.03]},
	"muro": {"mana": [24, 1.0], "power": [0.24, 0.035], "time": [5.0, 0.3]},
	"meteoro": {"mana": [40, 1.0], "power": [2.80, 0.350], "radius": [3.0, 0.08], "stun": [1.5, 0.0]},
	"consagracao": {"mana": [22, 1.0], "power": [0.21, 0.030], "heal": [0.006, 0.0008], "radius": [3.0, 0.08], "time": [5.0, 0.3]},
	"chakram": {"mana": [8, 0.5], "power": [1.26, 0.176], "range": [7.0, 0.2]},
	"espinhos": {"mana": [14, 0.8], "power": [0.91, 0.130], "range": [6.5, 0.2], "stun": [0.8, 0.05]},
	"orbe_a": {"mana": [16, 0.8], "power": [0.28, 0.040], "radius": [2.8, 0.08], "range": [8.0, 0.15]},
	"singular": {"mana": [26, 1.0], "power": [0.20, 0.028], "radius": [3.6, 0.1], "time": [2.5, 0.12]},
	"nevasca": {"mana": [24, 1.0], "power": [0.30, 0.042], "radius": [3.0, 0.08], "time": [3.5, 0.2], "stun": [0.25, 0.02]},
	"demolidor": {"mana": [16, 1.0], "power": [6.24, 0.912], "stun": [0.5, 0.03], "time": [4.0, 0.2]},
	"estandarte": {"mana": [24, 1.0], "power": [0.26, 0.036], "radius": [3.4, 0.1], "time": [8.0, 0.4]},
	"desafio": {"mana": [14, 1.0], "power": [1.7, 0.25], "range": [9.0, 0.2], "stun": [1.2, 0.05]},
	"lanca": {"mana": [12, 1.0], "power": [4.14, 0.594], "time": [3.0, 0.15]},
	"cruz": {"mana": [20, 1.0], "power": [1.05, 0.15], "range": [5.0, 0.15], "stun": [0.4, 0.02]},
	"sentenca": {"mana": [22, 1.0], "power": [0.95, 0.14], "radius": [3.6, 0.1]},
	"costas": {"mana": [12, 1.0], "power": [5.32, 0.771], "range": [8.0, 0.2]},
	"sangria": {"mana": [11, 0.7], "power": [0.80, 0.12], "radius": [3.0, 0.08], "time": [4.0, 0.2]},
	"mil_cortes": {"mana": [10, 0.6], "power": [0.44, 0.064]},
	"marca": {"mana": [10, 0.6], "power": [1.5, 0.21], "time": [5.0, 0.25]},
	"teia": {"mana": [18, 1.0], "power": [0.22, 0.032], "radius": [2.8, 0.08], "time": [4.0, 0.25]},
	"clones": {"mana": [24, 1.0], "power": [1.037, 0.15], "time": [6.0, 0.4]},
	"rajada": {"mana": [9, 0.6], "power": [0.575, 0.083]},
	"trovejante": {"mana": [16, 1.0], "power": [1.37, 0.195], "radius": [3.0, 0.08]},
	"fatal": {"mana": [16, 1.0], "power": [3.2, 0.46]},
	"falcao": {"mana": [14, 1.0], "power": [0.72, 0.10], "time": [6.0, 0.4]},
	"minas": {"mana": [16, 1.0], "power": [0.92, 0.13], "radius": [1.6, 0.05]},
	"balestra": {"mana": [22, 1.0], "power": [0.941, 0.134], "time": [8.0, 0.4]},
	"sifao": {"mana": [8, 0.5], "power": [0.56, 0.08]},
	"estrelas": {"mana": [26, 1.0], "power": [1.674, 0.237], "radius": [5.0, 0.12], "time": [5.0, 0.3]},
	"implosao": {"mana": [18, 1.0], "power": [2.4, 0.34]},
	"lanca_gelo": {"mana": [12, 0.8], "power": [2.34, 0.338], "stun": [0.8, 0.03]},
	"sopro": {"mana": [20, 1.0], "power": [0.806, 0.116], "radius": [4.6, 0.12]},
	"trovoada": {"mana": [24, 1.0], "power": [0.936, 0.13], "radius": [3.6, 0.1], "time": [5.0, 0.3]},
}


static func num(id: String, key: String, level: int) -> float:
	var pair: Array = NUM[id][key]
	return pair[0] + pair[1] * level


static func new_mana(id: String, level: int) -> int:
	return roundi(num(id, "mana", level))


## Quantas flechas / projeteis / saltos cada habilidade solta, conforme as passivas.
static func salvo_count(saraivada: int) -> int:
	return 5 + saraivada / 3 + int(saraivada >= 10)


static func missile_count(salva_a: int) -> int:
	return 1 if salva_a == 0 else 2 + int(salva_a >= 5) + int(salva_a >= 10)


static func chain_jumps(conduzir: int) -> int:
	return 4 + conduzir / 2


static var _icons := {}


## Enquanto uma habilidade nao tem arte propria (ela vem do ChatGPT), usa o icone da raiz da arvore dela.
const FALLBACK_ROOT := {"paladino": ["giro", "raio"], "ladino": ["estocada", "laminas"], "arqueiro": ["laminas", "estocada"], "mago": ["raio", "chamas"]}


static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://assets/ui/hud/%s.png" % id
		if not ResourceLoader.exists(path):
			path = "res://assets/ui/hud/%s.png" % _fallback_icon(id)
		_icons[id] = load(path)
	return _icons[id]


static func _fallback_icon(id: String) -> String:
	for class_id in CLASSES:
		var trees: Array = CLASSES[class_id]
		for t in trees.size():
			if id in trees[t].skills:
				var root: String = trees[t].skills[0]
				if ResourceLoader.exists("res://assets/ui/hud/%s.png" % root):
					return root
				return FALLBACK_ROOT[class_id][t]
	return "giro"


static func required_level(id: String) -> int:
	return ROW_LEVELS[INFO[id].cell.y]


# --- Golpe Giratorio
static func spin_mana(level: int) -> float:       # por segundo
	return 18.6 - 0.6 * level


static func spin_turns(level: int) -> float:      # voltas por segundo
	return 2.1 + 0.12 * level


static func spin_radius(level: int) -> float:
	return 3.6 + 0.12 * level


static func spin_power(level: int) -> float:      # fracao do dano a cada volta
	return 0.55 + 0.11 * level


# --- Raio Sagrado
static func bolt_mana(level: int) -> int:
	return 9 + level


static func bolt_damage(level: int) -> int:
	return 8 + 6 * level


static func bolt_count(judgement: int) -> int:
	if judgement == 0:
		return 1
	return 2 + int(judgement >= 5) + int(judgement >= 10)


# --- Investida
static func dash_mana(level: int) -> int:
	return 11 + level


static func dash_range(level: int) -> float:
	return 6.0 + 0.25 * level


static func dash_power(level: int) -> float:      # fracao do dano em quem esta no caminho
	return 0.63 + 0.105 * level


# --- Salto Esmagador
static func leap_mana(level: int) -> int:
	return 17 + level


static func leap_radius(level: int) -> float:
	return 2.2 + 0.1 * level


static func leap_power(level: int) -> float:
	return 0.98 + 0.175 * level


# --- Golpe Flamejante
static func flame_mana(level: int) -> int:
	return 9 + level


static func flame_reach(level: int) -> float:
	return 2.6 + 0.08 * level


static func flame_power(level: int) -> float:
	return 0.84 + 0.140 * level


static func burn_power(level: int) -> float:      # fracao do dano a cada segundo de queimadura
	return 0.22 + 0.04 * level


# --- Ladino
static func stab_mana(level: int) -> int:
	return 4 + level / 2


static func stab_reach(level: int) -> float:      # comprimento da estocada
	return 2.4 + 0.05 * level


static func stab_lunge(level: int) -> float:      # quanto avanca antes de furar
	return 1.2 + 0.04 * level


static func stab_power(level: int) -> float:      # cada uma das duas facadas
	return 0.7 + 0.1 * level


static func orbit_mana(level: int) -> int:
	return 14 + level


static func orbit_time(level: int) -> float:
	return 8.0 + 0.6 * level


static func orbit_count(level: int, hurricane: int) -> int:
	return 3 + level / 4 + hurricane / 3


static func orbit_power(level: int) -> float:     # fracao do dano a cada toque de adaga
	return 0.32 + 0.049 * level


static func step_mana(level: int) -> int:
	return 10 + level


static func step_range(level: int) -> float:
	return 6.0 + 0.3 * level


static func step_power(level: int) -> float:      # corte ao reaparecer
	return 0.42 + 0.084 * level


static func poison_mana(level: int) -> int:
	return 12 + level


static func poison_time(level: int) -> float:
	return 8.0 + 0.8 * level


static func knife_mana(level: int) -> int:
	return 8 + level


static func knife_damage(level: int) -> int:
	return 6 + 5 * level


static func knife_count(rain: int) -> int:
	return 3 + int(rain >= 3) + int(rain >= 6) + int(rain >= 10)


static func smoke_mana(level: int) -> int:
	return 17 + level


static func smoke_radius(level: int) -> float:
	return 2.4 + 0.1 * level


static func smoke_time(level: int) -> float:
	return 5.0 + 0.4 * level


static func smoke_block(level: int) -> float:     # dano que some enquanto esta dentro da nuvem
	return 0.25 + 0.03 * level


# --- Escudo Sagrado
static func shield_mana(level: int) -> int:
	return 19 + level


static func shield_time(level: int) -> float:
	return 6.0 + 0.5 * level


static func shield_block(level: int) -> float:    # parte do dano que some
	return 0.3 + 0.03 * level


## Segundos entre um pulso e outro da Nova Arcana ligada.
const AURA_EVERY := 0.8

## Segundos ate poder usar de novo.
const COOLDOWNS := {"investida": 2.0, "salto": 3.0, "chamas": 1.0, "escudo": 12.0, "tempestade": 10.0, "passo": 3.0, "veneno": 10.0, "fumaca": 12.0,
		"grito": 5.0, "terremoto": 8.0, "nova": 4.0, "cura": 9.0, "martelo_divino": 5.0, "redemoinho": 2.0, "execucao": 4.0, "adrenalina": 13.0,
		"frasco": 4.0, "salva": 1.0, "chuva_f": 6.0, "explosiva": 3.0, "poderoso": 5.0, "recuo": 2.0, "armadilha": 3.0, "envenenada": 10.0,
		"estilhaco": 2.0, "ciclone": 4.0, "granada": 4.0, "glacial": 5.0, "gelo_f": 5.0, "raio_e": 1.0, "teleporte": 4.0, "barreira": 13.0, "muro": 6.0, "meteoro": 8.0,
		"consagracao": 12.0, "chakram": 1.5, "espinhos": 4.0, "orbe_a": 4.0, "singular": 10.0, "nevasca": 8.0,
		"demolidor": 2.5, "estandarte": 12.0, "desafio": 3.0, "lanca": 1.2, "cruz": 3.0, "sentenca": 5.0,
		"costas": 3.0, "sangria": 1.5, "mil_cortes": 0.8, "marca": 2.0, "teia": 7.0, "clones": 12.0,
		"rajada": 0.6, "trovejante": 1.5, "fatal": 2.5, "falcao": 8.0, "minas": 5.0, "balestra": 10.0,
		"sifao": 1.0, "estrelas": 9.0, "implosao": 2.0, "lanca_gelo": 0.8, "sopro": 3.0, "trovoada": 8.0}
## Habilidades que exigem uma arma na mao.
const NEEDS_SWORD := ["giro", "salto", "chamas", "terremoto", "demolidor", "desafio"]
## Habilidades do ladino: so funcionam com adagas (e nada alem de adagas) nas maos.
const NEEDS_DAGGERS := ["estocada", "tempestade", "passo", "veneno", "laminas", "fumaca", "redemoinho", "execucao", "chakram",
		"costas", "sangria", "mil_cortes", "marca"]
## Habilidades do arqueiro (arco) e do mago (cajado) que exigem a arma na mao.
const NEEDS_BOW := ["flecha", "salva", "chuva_f", "explosiva", "poderoso", "glacial", "estilhaco", "ciclone", "rajada", "trovejante", "fatal"]
const NEEDS_STAFF := ["misseis", "bola", "nova_a", "gelo_f", "raio_e", "muro", "meteoro", "orbe_a", "singular", "nevasca",
		"sifao", "estrelas", "implosao", "lanca_gelo", "sopro", "trovoada"]
## Habilidades novas, tratadas por ClassSkills (todas tem animacao e nao podem ser cortadas no meio).
const EXTRA_ACTIVES := ["grito", "terremoto", "nova", "cura", "martelo_divino", "redemoinho", "execucao", "adrenalina", "frasco", "flecha",
		"salva", "chuva_f", "explosiva", "poderoso", "recuo", "armadilha", "envenenada", "glacial", "misseis", "bola", "nova_a", "gelo_f",
		"raio_e", "teleporte", "barreira", "muro", "meteoro", "estilhaco", "ciclone", "granada",
		"consagracao", "chakram", "espinhos", "orbe_a", "singular", "nevasca",
		"demolidor", "estandarte", "desafio", "lanca", "cruz", "sentenca", "costas", "sangria", "mil_cortes", "marca", "teia", "clones",
		"rajada", "trovejante", "fatal", "falcao", "minas", "balestra", "sifao", "estrelas", "implosao", "lanca_gelo", "sopro", "trovoada"]


static func cooldown(id: String) -> float:
	return COOLDOWNS.get(id, 0.0)


## Texto com os numeros de um nivel da habilidade.
static func summary(id: String, level: int) -> String:
	match id:
		"giro":
			return "Dano %d%% · %.1f voltas/s · %d mana/s" % [roundi(spin_power(level) * 100), spin_turns(level), roundi(spin_mana(level))]
		"raio":
			return "Dano %d · %d de mana" % [bolt_damage(level), bolt_mana(level)]
		"mestria":
			return "+%d%% de dano" % (5 * level)
		"vendaval":
			return "+%d%% de dano no giro" % (8 * level)
		"pele":
			return "+%d de armadura" % (6 * level)
		"vigor":
			return "+%d de vida" % (12 * level)
		"olho":
			return "-%d%% de mana · +%.1f m de alcance" % [4 * level, 0.1 * level]
		"carrasco":
			return "+%d%% de dano" % (8 * level)
		"devocao":
			return "+%d de mana" % (10 * level)
		"luz":
			return "+%d%% de dano no raio" % (10 * level)
		"fervor":
			return "+%d de mana por segundo" % level
		"egide":
			return "+%d%% em todas as resistências" % (3 * level)
		"julgamento":
			return "%d feixes por disparo" % bolt_count(level)
		"bencao":
			return "+%.1f de vida por segundo" % (0.6 * level)
		"avatar":
			return "+%d de vida · +%d%% nas resistências" % [20 * level, 2 * level]
		"investida":
			return "Dano %d%% · %.1f m · %d de mana · recarga %ds" % [roundi(dash_power(level) * 100), dash_range(level), dash_mana(level), cooldown(id)]
		"salto":
			return "Dano %d%% · área %.1f m · %d de mana · recarga %ds" % [roundi(leap_power(level) * 100), leap_radius(level), leap_mana(level), cooldown(id)]
		"chamas":
			return "Dano %d%% · queima %d%%/s · %d de mana" % [roundi(flame_power(level) * 100), roundi(burn_power(level) * 100), flame_mana(level)]
		"escudo":
			return "-%d%% de dano por %.1fs · %d de mana · recarga %ds" % [roundi(shield_block(level) * 100), shield_time(level), shield_mana(level), cooldown(id)]
		"estocada":
			return "Dano %d%% x2 · avança %.1f m · alcance %.1f m · %d de mana" % [roundi(stab_power(level) * 100), stab_lunge(level), stab_reach(level), stab_mana(level)]
		"tempestade":
			return "%d adagas giram por %.0fs · dano %d%% por toque · %d de mana · recarga %ds" % [orbit_count(level, 0), orbit_time(level), roundi(orbit_power(level) * 100), orbit_mana(level), cooldown(id)]
		"passo":
			return "Some e reaparece a %.0f m · corta %d%% em volta · %d de mana · recarga %ds" % [step_range(level), roundi(step_power(level) * 100), step_mana(level), cooldown(id)]
		"veneno":
			return "Ataques envenenam (%d%%/s) por %.0fs · %d de mana · recarga %ds" % [roundi(burn_power(level) * 100), poison_time(level), poison_mana(level), cooldown(id)]
		"laminas":
			return "Dano %d por adaga · %d de mana" % [knife_damage(level), knife_mana(level)]
		"fumaca":
			return "Nuvem de %.1f m por %.0fs: atordoa quem entra, -%d%% de dano em você · %d de mana · recarga %ds" % [smoke_radius(level), smoke_time(level), roundi(smoke_block(level) * 100), smoke_mana(level), cooldown(id)]
		"afiada":
			return "+%d%% de dano" % (5 * level)
		"ligeireza":
			return "+%d%% de velocidade de ataque" % (4 * level)
		"sede":
			return "+%.1f%% de vida roubada" % (0.6 * level)
		"furacao":
			return "+%d adagas na tempestade · +%d%% de dano nelas" % [level / 3, 8 * level]
		"toxinas":
			return "+%d%% de veneno" % (15 * level)
		"assassino":
			return "+%d%% de dano" % (8 * level)
		"foco":
			return "+%d de mana" % (10 * level)
		"pontaria":
			return "+%d%% de dano nas adagas" % (10 * level)
		"reflexos":
			return "+%d de mana por segundo" % level
		"agilidade":
			return "+%d%% de velocidade de movimento" % (2 * level)
		"chuva":
			return "%d adagas por arremesso" % knife_count(level)
		"instinto":
			return "+%.1f de vida por segundo" % (0.5 * level)
		"sombra":
			return "+%d de vida · +%d%% nas resistências" % [15 * level, 2 * level]
		"olhar", "mira", "poder", "foco_a", "chama_viva":
			return "+%d%% de dano" % (5 * level)
		"cacador", "arquimago", "elemental":
			return "+%d%% de dano" % (8 * level)
		"perfurante":
			return "Tiro Certeiro atravessa · +%d%% de dano nele" % (10 * level)
		"folego", "meditacao":
			return "+%d de mana por segundo" % level
		"saraivada":
			return "%d flechas por salva" % salvo_count(level)
		"vigor_c":
			return "+%d de vida" % (12 * level)
		"pesleves":
			return "+%d%% de velocidade de movimento" % (2 * level)
		"couro":
			return "+%d de armadura" % (6 * level)
		"letais":
			return "+%d%% de dano nas armadilhas" % (15 * level)
		"selvagem":
			return "+%.1f de vida por segundo" % (0.5 * level)
		"mestre_c":
			return "+%d de vida · +%d%% nas resistências" % [15 * level, 2 * level]
		"intelecto":
			return "+%d de mana" % (10 * level)
		"salva_a":
			return "%d mísseis por disparo" % missile_count(level)
		"queimadura":
			return "+%d%% de dano de queimadura · +%.1fs" % [15 * level, 0.3 * level]
		"frio":
			return "+%d%% de dano e +%.1fs de gelo na Nova de Gelo" % [10 * level, 0.1 * level]
		"conduzir":
			return "O Relâmpago salta %d vezes" % chain_jumps(level)
		"nova_a":
			return "Dano %d%% a cada %.1fs · área %.1f m · %d de mana por pulso" % [roundi(num(id, "power", level) * 100), AURA_EVERY, num(id, "radius", level), new_mana(id, level)]
		"gelida":
			return "+%d%% em todas as resistências" % (3 * level)
		"consagracao":
			return "Dano %d%% e cura %.1f%% da vida a cada 0.5s · área %.1f m · %.0fs · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), num(id, "heal", level) * 100, num(id, "radius", level), num(id, "time", level), new_mana(id, level), cooldown(id)]
		"chakram":
			return "Dano %d%% na ida e na volta · alcance %.0f m · %d de mana · recarga %.1fs" % [roundi(num(id, "power", level) * 100), num(id, "range", level), new_mana(id, level), cooldown(id)]
		"orbe_a":
			return "Raios de %d%% a cada 0.3s em até 3 alvos · estouro de %d%% · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), roundi(num(id, "power", level) * 200), new_mana(id, level), cooldown(id)]
		"singular":
			return "Puxa e causa %d%% a cada 0.3s · área %.1f m · %.0fs · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), num(id, "radius", level), num(id, "time", level), new_mana(id, level), cooldown(id)]
		"estandarte":
			return "Dano %d%% a cada 0.5s · +%d%% de dano perto dele · área %.1f m · %.0fs · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), roundi(banner_bonus(level) * 100), num(id, "radius", level), num(id, "time", level), new_mana(id, level), cooldown(id)]
		"demolidor", "lanca", "marca":
			return "Dano %d%% · o alvo recebe +%d%% de dano por %.0fs · %d de mana · recarga %.1fs" % [roundi(num(id, "power", level) * 100), roundi(EXPOSE[id] * 100), num(id, "time", level) if NUM[id].has("time") else 4.0, new_mana(id, level), cooldown(id)]
		"mil_cortes":
			return "6 cortes de %d%% a %d%% · %d de mana · recarga %.1fs" % [roundi(num(id, "power", level) * 100), roundi(num(id, "power", level) * 150), new_mana(id, level), cooldown(id)]
		"rajada":
			return "5 flechas de %d%% · %d de mana · recarga %.1fs" % [roundi(num(id, "power", level) * 100), new_mana(id, level), cooldown(id)]
		"minas":
			return "5 minas de %d%% · área %.1f m · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), num(id, "radius", level), new_mana(id, level), cooldown(id)]
		"clones":
			return "3 sombras · adaga de %d%% a cada 0.5s · %.0fs · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), num(id, "time", level), new_mana(id, level), cooldown(id)]
		"sifao":
			return "5 pulsos de %d%% · cada um devolve 2%% da mana · %d de mana · recarga %ds" % [roundi(num(id, "power", level) * 100), new_mana(id, level), cooldown(id)]
		"sangria":
			return "Dano %d%% · sangra %d%%/s por %.0fs · área %.1f m · %d de mana · recarga %.1fs" % [roundi(num(id, "power", level) * 100), roundi(num(id, "power", level) * 70), num(id, "time", level), num(id, "radius", level), new_mana(id, level), cooldown(id)]
	if NUM.has(id):
		return _numbers_text(id, level)
	return ""


## Texto generico dos numeros de uma habilidade ativa nova.
static func _numbers_text(id: String, level: int) -> String:
	var spec: Dictionary = NUM[id]
	var parts: Array = []
	if spec.has("power"):
		parts.append("Dano %d%%" % roundi(num(id, "power", level) * 100))
	if spec.has("heal"):
		parts.append("Cura %d%% da vida" % roundi(num(id, "heal", level) * 100))
	if spec.has("block"):
		parts.append("-%d%% de dano" % roundi(num(id, "block", level) * 100))
	if spec.has("radius"):
		parts.append("área %.1f m" % num(id, "radius", level))
	if spec.has("range"):
		parts.append("alcance %.0f m" % num(id, "range", level))
	if spec.has("stun"):
		parts.append("atordoa %.1fs" % num(id, "stun", level))
	if spec.has("time"):
		parts.append("%.0fs" % num(id, "time", level))
	if id == "grito":
		parts.append("+%d%% de movimento por %ds" % [cry_speed(level), roundi(CRY_TIME)])
	parts.append("%d de mana" % new_mana(id, level))
	if COOLDOWNS.has(id):
		parts.append("recarga %ds" % cooldown(id))
	return " · ".join(parts)
