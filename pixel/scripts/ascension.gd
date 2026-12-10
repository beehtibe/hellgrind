class_name Ascension
extends RefCounted
## Ascensao de habilidade: a partir do nivel 30 o Mestre Aldo pede Essencias de Ascensao (e ouro) para
## ascender uma habilidade ativa. Ascender ja muda o jeito dela (BASE) e abre uma trilha de seis degraus,
## um a cada 5 niveis (35, 40 ... 60). Cada degrau custa 1 ponto de ascensao; o heroi ganha um ponto em
## cada um desses niveis e divide os pontos entre as habilidades que ascendeu.
## Tudo vira "poderes" iguais aos dos itens unicos (Hero.power), entao vale nos mesmos lugares.

const QUEST_LEVEL := 30
const TIERS := [35, 40, 45, 50, 55, 60]
const ESSENCE_BASE := 20          # essencias da primeira ascensao
const ESSENCE_STEP := 10          # e quanto cada uma a mais pede a mais
const GOLD_BASE := 4000
const GOLD_STEP := 4000

## O que a ascensao muda logo de cara: [texto, poderes]. A que nao esta aqui ganha dano e recarga.
const BASE := {
	"ciclone": ["Vira liga e desliga: enquanto houver mana, solta voltas de flechas para todos os lados sem parar", {"ciclone_ativo": 1}],
	"armadilha": ["Cada armadilha dispara duas vezes antes de sumir", {"armadilha_rearma": 1}],
	"execucao": ["Matar com a Execução zera a recarga dela", {"execucao_reinicia": 1, "execucao_dano": 30}],
	"explosiva": ["A explosão também lança estilhaços para todos os lados", {"explosiva_estilhaca": 1}],
	"bola": ["A explosão deixa o chão em chamas", {"bola_chao": 1}],
	"misseis": ["Os mísseis atravessam os inimigos", {"misseis_perfura": 1}],
	"salva": ["As flechas da salva atravessam os inimigos", {"salva_perfura": 1}],
	"raio_e": ["O raio não perde força a cada salto e salta 3 vezes a mais", {"raio_e_bifurca": 1}],
	"nova_a": ["Cada pulso congela os inimigos por um instante", {"nova_a_congela": 1}],
	"giro": ["O giro puxa os inimigos para perto", {"giro_puxa": 1}],
	"raio": ["O raio atravessa os inimigos e solta +1 feixe", {"raio_perfura": 1, "raio_extra": 1}],
	"teleporte": ["Explode ao chegar com 150% do dano", {"teleporte_dano": 150}],
	"flecha": ["+2 flechas por disparo", {"flecha_extra": 2}],
	"poderoso": ["+2 flechas por disparo", {"poderoso_extra": 2}],
	"meteoro": ["+1 meteoro", {"meteoro_extra": 1}],
	"laminas": ["+3 adagas no leque", {"laminas_extra": 3}],
	"tempestade": ["+2 adagas voando e +50% de duração", {"tempestade_extra": 2, "tempestade_tempo": 50}],
	"investida": ["Termina numa explosão de 3 m", {"investida_explode": 3}],
	"chamas": ["Queima em volta inteira", {"chamas_circulo": 1}],
	"chuva_f": ["A chuva acompanha você", {"chuva_f_segue": 1}],
	"nevasca": ["A nevasca acompanha você", {"nevasca_segue": 1}],
	"trovoada": ["A trovoada acompanha você", {"trovoada_segue": 1}],
	"consagracao": ["A consagração acompanha você", {"consagracao_segue": 1}],
	"estandarte": ["O estandarte acompanha você", {"estandarte_segue": 1}],
	"estrelas": ["+60% de dano e a chuva dura 60% a mais", {"estrelas_dano": 60, "estrelas_tempo": 60}],
	"clones": ["+1 sombra", {"clones_extra": 1}],
	"balestra": ["+1 balestra de cada vez", {"balestra_extra": 1}],
	"minas": ["+3 minas", {"minas_extra": 3}],
	"rajada": ["+2 flechas na rajada", {"rajada_extra": 2}],
	"falcao": ["+1 falcão", {"falcao_extra": 1}],
	"redemoinho": ["+2 cortes", {"redemoinho_extra": 2}],
	"terremoto": ["+2 ondas de choque", {"terremoto_extra": 2}],
	"granada": ["+2 granadas", {"granada_extra": 2}],
	"frasco": ["+2 frascos", {"frasco_extra": 2}],
	"espinhos": ["+2 fileiras de espinhos", {"espinhos_extra": 2}],
	"chakram": ["+1 lâmina", {"chakram_extra": 1}],
	"estilhaco": ["+1 flecha", {"estilhaco_extra": 1}],
	"orbe_a": ["+1 orbe", {"orbe_a_extra": 1}],
	"nova": ["+2 explosões em volta", {"nova_extra": 2}],
	"martelo_divino": ["+2 colunas de luz", {"martelo_divino_extra": 2}],
	"sentenca": ["Quem morre com o selo passa o selo aos vizinhos", {"sentenca_espalha": 1}],
	"mil_cortes": ["+2 cortes", {"mil_cortes_extra": 2}],
	"sifao": ["O fio salta para mais 2 inimigos perto do alvo", {"sifao_extra": 2}],
	"lanca_gelo": ["A estaca estilhaça em gelo em volta do alvo", {"lanca_gelo_estilhaca": 1}],
	"costas": ["A punhalada envenena e a recarga cai 30%", {"costas_recarga": 30, "costas_veneno": 1}],
	"marca": ["A marca passa para o inimigo mais perto quando o alvo morre", {"marca_salta": 1}],
}

## Trilhas escritas a mao. As outras saem de `_auto`.
const NODES := {
	"armadilha": [["armadilha_extra", 1], ["armadilha_recarga", 20], ["armadilha_area", 30], ["armadilha_extra", 1], ["armadilha_dano", 50], ["armadilha_tempo", 60]],
	"ciclone": [["ciclone_extra", 4], ["ciclone_mana", 25], ["ciclone_area", 30], ["ciclone_dano", 40], ["ciclone_extra", 4], ["ciclone_dano", 60]],
	"minas": [["minas_extra", 2], ["minas_recarga", 25], ["minas_area", 30], ["minas_extra", 2], ["minas_dano", 50], ["minas_dano", 60]],
}

## Habilidades em que "+1" (projeteis, golpes, ondas...) funciona.
const EXTRA_OK := ["armadilha", "terremoto", "bola", "explosiva", "frasco", "laminas", "meteoro", "misseis", "salva", "redemoinho",
		"poderoso", "flecha", "raio_e", "tempestade", "martelo_divino", "granada", "espinhos", "chakram", "estilhaco", "orbe_a",
		"ciclone", "nova", "rajada", "minas", "balestra", "clones", "falcao", "raio", "mil_cortes", "sifao", "lanca", "lanca_gelo"]
## Habilidades antigas (sem Skills.NUM) e o que cada uma le dos poderes.
const OLD := {
	"giro": ["dano", "area"], "raio": ["dano"], "investida": ["dano", "alcance"], "salto": ["dano", "area", "alcance"],
	"chamas": ["dano", "alcance"], "escudo": ["tempo"], "estocada": ["dano", "alcance"], "tempestade": ["dano", "tempo"],
	"passo": ["dano", "alcance"], "veneno": ["dano", "tempo"], "laminas": ["dano"], "fumaca": ["area", "tempo"],
}


static func can_ascend(id: String) -> bool:
	return Skills.INFO.has(id) and Skills.INFO[id].kind == "ativa"


## O que a habilidade sabe ler: "dano", "area", "tempo", "alcance", "extra".
static func reads(id: String, what: String) -> bool:
	if what == "extra":
		return id in EXTRA_OK
	if OLD.has(id):
		return what in OLD[id]
	var spec: Dictionary = Skills.NUM.get(id, {})
	match what:
		"dano":
			return spec.has("power") or spec.has("heal")
		"area":
			return spec.has("radius")
		"tempo":
			return spec.has("time") or spec.has("stun")
		"alcance":
			return spec.has("range")
	return false


static func base_of(id: String) -> Array:
	if BASE.has(id):
		return BASE[id]
	if reads(id, "dano"):
		return ["+40% de dano e -20% de recarga", {id + "_dano": 40, id + "_recarga": 20}]
	return ["+50% de duração e -25% de recarga", {id + "_tempo": 50, id + "_recarga": 25}]


## Os seis degraus: [poder, valor].
static func nodes_of(id: String) -> Array:
	if NODES.has(id):
		return NODES[id]
	return _auto(id)


static func _auto(id: String) -> Array:
	var hurts := reads(id, "dano")
	if hurts and "Um alvo" in Skills.TAGS.get(id, []):
		return _single(id)
	var cools := Skills.cooldown(id) > 0.0 or id == "nova_a"
	var list: Array = []
	list.append([id + "_extra", 1] if reads(id, "extra") else ([id + "_dano", 30] if hurts else [id + "_tempo", 30]))
	list.append([id + "_recarga", 20] if cools else [id + "_mana", 25])
	if reads(id, "area"):
		list.append([id + "_area", 30])
	elif reads(id, "alcance"):
		list.append([id + "_alcance", 30])
	elif reads(id, "tempo"):
		list.append([id + "_tempo", 40])
	else:
		list.append([id + "_dano", 35] if hurts else [id + "_mana", 25])
	list.append([id + "_dano", 40] if hurts else [id + "_tempo", 40])
	list.append([id + "_extra", 1] if reads(id, "extra") else [id + "_mana", 30])
	list.append([id + "_dano", 60] if hurts else [id + "_recarga", 25])
	return list


## Um alvo so: um projetil a mais ja dobra o dano, entao a trilha e mais contida.
static func _single(id: String) -> Array:
	var list: Array = [[id + "_extra", 1] if reads(id, "extra") else [id + "_dano", 25], [id + "_mana", 25], [id + "_dano", 20],
			[id + "_recarga", 15], [id + "_dano", 25]]
	if reads(id, "alcance"):
		list.append([id + "_alcance", 30])
	elif reads(id, "tempo"):
		list.append([id + "_tempo", 30])
	else:
		list.append([id + "_dano", 20])
	return list


## Frase curta de um degrau.
static func node_text(key: String, value: int) -> String:
	var suffix := key.get_slice("_", key.get_slice_count("_") - 1)
	if suffix == "extra":
		var full: String = Items.POWER_SPECIAL.get(key, "")
		if full != "":
			return (full.get_slice(": ", 1) % value) if "%d" in full else full.get_slice(": ", 1)
		return "+%d" % value
	return {"dano": "+%d%% de dano", "area": "+%d%% de área", "tempo": "+%d%% de duração", "recarga": "-%d%% de recarga",
			"alcance": "+%d%% de alcance", "mana": "-%d%% de mana"}.get(suffix, "+%d") % value


## O que a proxima ascensao custa, sabendo quantas o heroi ja fez.
static func essence_cost(done: int) -> int:
	return ESSENCE_BASE + ESSENCE_STEP * done


static func gold_cost(done: int) -> int:
	return GOLD_BASE + GOLD_STEP * done


## Pontos de ascensao ganhos ate o nivel.
static func points_at(level: int) -> int:
	return TIERS.filter(func(t): return level >= t).size()
