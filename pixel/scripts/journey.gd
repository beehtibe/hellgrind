class_name Journey
extends RefCounted
## O que ja foi feito na jornada: waypoints, chefes, missoes e o estado de cada lugar.

var loaded := ""            # lugar montado no mundo agora ("" = nenhum); continua montado enquanto se visita a vila
var places := {}            # id -> {"seed", "dead", "seen", "chest", "drops"}
var waypoints := {"vila": true}
var bosses := {}            # id da DG -> true
var quest := 0              # missao atual (indice em Campaign.QUESTS)
var accepted := false       # ja ouviu a missao
var paused := false         # deixou a missao para depois: sem avisos, ate pegar de novo com a Ilda
var step := 0               # etapa atual da missao
var kills := 0              # quanto da etapa ja foi feito (covas seladas, ondas vencidas)
var portal := {}            # {"area", "at"} do portal para a vila aberto no campo
var difficulty := 0         # a escolhida na vila (Progress.DIFFICULTIES)
var unlocked := 0           # a mais alta ja liberada


func place(id: String) -> Dictionary:
	if not places.has(id):
		places[id] = {"seed": randi(), "dead": [], "seen": PackedByteArray(), "chest": false, "drops": [], "difficulty": difficulty}
	return places[id]


## Sorteia o lugar de novo; o que ficou no chao de la se perde.
func renew(id: String) -> void:
	places.erase(id)
	if portal.get("area", "") == id:
		portal = {}


## O portao para o mapa seguinte abre quando o chefe da DG deste mapa cai.
func unlocked_after(map: String) -> bool:
	return bosses.has(Campaign.AREAS[map].dg)


func finished() -> bool:
	return quest >= Campaign.QUESTS.size()


func current() -> Dictionary:
	return {} if finished() else Campaign.QUESTS[quest]


func talking() -> bool:
	return current().get("goal", "") == "falar"


## A etapa atual: {} se nao ha (missao de conversa, cumprida ou jornada encerrada).
## "where" e sempre o lugar dela (o mapa da missao, ou a DG na etapa do chefe).
func stage() -> Dictionary:
	var steps: Array = current().get("steps", [])
	if step >= steps.size():
		return {}
	var found: Dictionary = steps[step].duplicate()
	if not found.has("where"):
		found["where"] = current().where
	return found


## A missao atual ja foi cumprida?
func complete() -> bool:
	if finished() or not accepted:
		return false
	return talking() or step >= current().steps.size()


func advance() -> void:
	step += 1
	kills = 0


## Larga a missao por enquanto. O que ja foi feito (etapa e contagem) fica guardado.
func pause() -> void:
	accepted = false
	paused = true


func accept() -> void:
	accepted = true
	paused = false


## Encerra a missao atual e devolve o premio dela.
func claim() -> Dictionary:
	var reward: Dictionary = current().reward
	quest += 1
	accepted = false
	paused = false
	step = 0
	kills = 0
	return reward


func save() -> Dictionary:
	return {"loaded": loaded, "places": places.duplicate(true), "waypoints": waypoints.keys(), "bosses": bosses.keys(),
			"quest": quest, "accepted": accepted, "paused": paused, "step": step, "kills": kills, "quests": 2, "portal": portal.duplicate(), "swept": true,
			"difficulty": difficulty, "unlocked": unlocked, "tiers": Progress.DIFFICULTIES.size(), "layout": Campaign.LAYOUT}


static func from(data: Dictionary) -> Journey:
	var journey := Journey.new()
	if data.is_empty():
		return journey
	journey.loaded = data.loaded
	journey.places = data.places
	journey.portal = data.portal
	# Os mapas ficaram maiores: o que foi salvo de cada lugar (bichos mortos, mapa visto, chao) nao vale mais.
	# O heroi volta para a vila; waypoints, chefes e missoes continuam.
	if data.get("layout", 0) != Campaign.LAYOUT:
		journey.places = {}
		journey.loaded = ""
		journey.portal = {}
	for id in data.waypoints:
		journey.waypoints[id] = true
	for id in data.bosses:
		journey.bosses[id] = true
		# As DGs ganharam waypoint: quem ja derrubou o chefe de uma ja esteve la.
		if data.get("layout", 0) < 4:
			journey.waypoints[id] = true
	journey.quest = data.quest
	if not data.has("layout"):
		journey.quest = Campaign.LEGACY_QUESTS[data.quest] if data.quest < Campaign.LEGACY_QUESTS.size() else 11
	elif not data.has("quests"):
		# Eram varias missoes por mapa: volta para a missao unica do mesmo mapa.
		var passed := 0
		journey.quest = 0
		for size in Campaign.OLD_SIZES:
			passed += size
			if data.quest < passed:
				break
			journey.quest += 1
	var unlocked_saved: int = data.get("unlocked", 1 if journey.bosses.has(Progress.LAST_BOSS) else 0)
	var difficulty_saved: int = data.get("difficulty", 0)
	if not data.has("tiers"):
		# Eram tres dificuldades: quem tinha o Pesadelo ou o Inferno continua neles.
		unlocked_saved = Progress.FROM_THREE[unlocked_saved]
		difficulty_saved = Progress.FROM_THREE[difficulty_saved]
		for id in journey.places:
			journey.places[id].difficulty = Progress.FROM_THREE[journey.places[id].get("difficulty", 0)]
	journey.unlocked = unlocked_saved
	journey.difficulty = mini(difficulty_saved, journey.unlocked)
	journey.accepted = data.accepted
	journey.paused = data.get("paused", false)
	if data.has("quests"):
		journey.step = data.get("step", 0)
		journey.kills = data.get("kills", 0)
	return journey
