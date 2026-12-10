class_name QuestArt
extends RefCounted
## O que as telas de missao dividem: a arte (assets/ui/missoes), o objetivo resumido e a recompensa.

const FOLDER := "res://assets/ui/missoes/"
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const MUTED := Color(0.72, 0.6, 0.4)
const GREEN := Color(0.6, 1.0, 0.65)
const FRAME := 28            # margem da moldura que nao estica, em pixels da arte
const BUTTON := 12
const BANNER := 26

static var _cache := {}


static func tex(art: String) -> Texture2D:
	if not _cache.has(art):
		_cache[art] = load(FOLDER + art + ".png")
	return _cache[art]


## Estica uma peca sem deformar os cantos. `margin` em pixels da arte (x e y); `s` = quanto ampliar.
static func nine(on: CanvasItem, texture: Texture2D, rect: Rect2, margin: Vector2, s: float, tint := Color.WHITE) -> void:
	var size := texture.get_size()
	var edge := (margin * s).min(rect.size * 0.5)
	var from_x := [0.0, margin.x, size.x - margin.x, size.x]
	var from_y := [0.0, margin.y, size.y - margin.y, size.y]
	var to_x := [rect.position.x, rect.position.x + edge.x, rect.end.x - edge.x, rect.end.x]
	var to_y := [rect.position.y, rect.position.y + edge.y, rect.end.y - edge.y, rect.end.y]
	for i in 3:
		for k in 3:
			var source := Rect2(from_x[i], from_y[k], from_x[i + 1] - from_x[i], from_y[k + 1] - from_y[k])
			var target := Rect2(to_x[i], to_y[k], to_x[i + 1] - to_x[i], to_y[k + 1] - to_y[k])
			if source.has_area() and target.has_area():
				on.draw_texture_rect_region(texture, target, source, tint)


## Desenha a figura centrada, cabendo num quadrado de lado `side`.
static func icon(on: CanvasItem, texture: Texture2D, center: Vector2, side: float, tint := Color.WHITE) -> void:
	var size := texture.get_size() * (side / maxf(texture.get_width(), texture.get_height()))
	on.draw_texture_rect(texture, Rect2((center - size * 0.5).round(), size), false, tint)


static func text(on: CanvasItem, center: Vector2, content: String, size_px: int, color: Color, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if width > 0.0 and wide > width:      # nome comprido: letra menor em vez de cortar
		size_px = maxi(int(size_px * width / wide), 10)
		wide = font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var at := (center - Vector2(wide * 0.5, 0)).round()
	on.draw_string_outline(font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	on.draw_string(font, at, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


## Botao do jogo: couro e bronze, ou verde para confirmar.
static func button(on: CanvasItem, rect: Rect2, caption: String, green: bool, over: bool, picture: Texture2D = null) -> void:
	var s := rect.size.y / 24.0
	nine(on, tex("botao_verde" if green else "botao"), rect, Vector2(BUTTON, 8), s,
			Color(1.35, 1.35, 1.25) if over else Color.WHITE)
	var size_px := clampi(int(rect.size.y * 0.4), 13, 20)
	var center := rect.get_center() + Vector2(0, size_px * 0.35)
	if picture != null:
		var wide := ThemeDB.fallback_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var side := rect.size.y - 12.0
		icon(on, picture, Vector2(rect.get_center().x - wide * 0.5 - 6.0, rect.get_center().y), side)
		center.x += side * 0.5
	text(on, center, caption, size_px, Color.WHITE if over or green else PARCHMENT)


## O que uma etapa pede, em tres pedacos: figura, verbo e onde.
static func goal(stage: Dictionary) -> Dictionary:
	match stage.get("goal", "falar"):
		"selar":
			return {"icon": "cacar", "verb": stage.verb, "target": Campaign.name_of(stage.where), "hint": stage.hint}
		"ondas":
			return {"icon": "waypoint", "verb": stage.verb, "target": Campaign.name_of(stage.where), "hint": stage.hint}
		"elite":
			return {"icon": "cacar", "verb": "CACE O ALVO", "target": stage.nick, "hint": stage.hint}
		"chefe":
			var area: Dictionary = Campaign.AREAS[stage.where]
			return {"icon": "chefe", "verb": "DERROTE O CHEFE", "target": area.boss[1],
					"hint": "%s, no mapa %s" % [area.name, Campaign.name_of(area.map)]}
	return {"icon": "falar", "verb": "FALE COM ILDA", "target": "Vila", "hint": "A sacerdotisa fica perto do poço"}


## O proximo passo agora: igual ao goal, mais "step" (0 aceitar, 1 cumprir, 2 entregar; -1 acabou).
static func now(journey: Journey) -> Dictionary:
	if journey.finished():
		return {"icon": "cumprida", "verb": "JORNADA CONCLUÍDA", "target": "Os mortos descansam", "hint": "Volte aos mapas quando quiser", "step": -1}
	if journey.complete() and not journey.talking():
		return {"icon": "voltar", "verb": "VOLTE PARA ILDA", "target": "Vila", "hint": "Entregue a missão e receba o prêmio", "step": 2}
	if not journey.accepted:
		return {"icon": "falar", "verb": "FALE COM ILDA", "target": "Vila", "hint": "Há uma missão esperando por você", "step": 0}
	var info := goal(journey.stage())
	if not journey.talking():
		info.hint = "Etapa %d de %d  ·  %s" % [journey.step + 1, journey.current().steps.size(), info.hint]
	info["step"] = 1
	return info


## O premio, um quadrinho por coisa: [figura, legenda, cor].
static func rewards(reward: Dictionary, class_id: String) -> Array:
	var list: Array = []
	if reward.has("gold"):
		list.append([tex("ouro"), "%d ouro" % reward.gold, Color(1.0, 0.84, 0.35)])
	if reward.has("scrolls"):
		list.append([load("res://assets/ui/icones/pergaminho.png"), "%d portais" % reward.scrolls, Color(0.65, 0.8, 1.0)])
	for kind: String in Campaign.gear_kinds(reward, class_id):
		var item := Items.make(kind, "pano", "comum", 1, 1, "es" if class_id == "mago" else "armadura")
		list.append([Items.icon(item), Inventory.SLOT_NAMES.get(item.slot, ""), Color.WHITE])
	if reward.has("item"):
		var names := {"magico": ["Mágico", Color(0.45, 0.62, 1.0)], "raro": ["Raro", Color(1.0, 0.86, 0.2)],
				"conjunto": ["Conjunto", Color(0.3, 0.95, 0.4)], "unico": ["Único", Color(1.0, 0.42, 0.16)]}
		list.append([tex("bau"), names[reward.item][0], names[reward.item][1]])
	return list


## Os quadrinhos da recompensa lado a lado, centrados em `center_x`.
static func slots(on: CanvasItem, list: Array, center_x: float, top: float, cell: Vector2, gap: float) -> void:
	var x := center_x - (list.size() * (cell.x + gap) - gap) * 0.5
	for entry in list:
		var box := Rect2(roundf(x), top, cell.x, cell.y)
		on.draw_rect(box, Color(0.02, 0.015, 0.012, 0.8))
		on.draw_rect(box, Color(entry[2], 0.55), false, 2.0)
		icon(on, entry[0], Vector2(box.get_center().x, box.position.y + (cell.y - 18.0) * 0.5), minf(cell.x - 10.0, cell.y - 24.0))
		text(on, Vector2(box.get_center().x, box.end.y - 6.0), entry[1], 12, entry[2], cell.x - 4.0)
		x += cell.x + gap


## Aceitar → Cumprir → Entregar, com o passo atual aceso.
static func steps(on: CanvasItem, step: int, rect: Rect2) -> void:
	var names := ["Aceitar", "Cumprir", "Entregar"]
	var each := rect.size.x / 3.0
	var y := rect.position.y + 7.0
	on.draw_line(Vector2(rect.position.x + each * 0.5, y), Vector2(rect.end.x - each * 0.5, y), Color(MUTED, 0.5), 2.0)
	for i in 3:
		var at := Vector2(rect.position.x + each * (i + 0.5), y)
		var color := GREEN if i < step else (GOLD if i == step else Color(0.35, 0.3, 0.24))
		on.draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Color.BLACK)
		on.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), color)
		text(on, at + Vector2(0, 22), names[i], 12, color if i <= step else MUTED)
