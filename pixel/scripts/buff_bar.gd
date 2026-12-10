class_name BuffBar
extends Control
## Os efeitos ativos no heroi (escudo, veneno, adrenalina, fumaca, tempestade), no canto de cima
## a esquerda. Passar o mouse num deles mostra o que ele esta dando e quanto tempo falta.

const TILE := 44.0
const GAP := 6.0
const ORIGIN := Vector2(14.0, 14.0)
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(1.0, 0.9, 0.45)
const PARCHMENT := Color(0.93, 0.85, 0.68)

var hero: Hero
var orbit: DaggerOrbit
var _longest := {}          # maior duracao vista de cada efeito (para encher a barrinha)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 3


func _process(_delta: float) -> void:
	queue_redraw()


## Efeitos ativos agora: {key, icon, name, text, left}. left < 0 = sem tempo marcado.
func _active() -> Array:
	var list: Array = []
	if hero.shield_left > 0.0:
		var id: String = hero.shield_id
		list.append({"key": "escudo", "icon": id, "name": Skills.INFO[id].name, "left": hero.shield_left,
				"text": "Reduz em %d%% o dano que você recebe." % roundi(hero.shield_power * 100.0)})
	if hero.venom_left > 0.0:
		var id: String = hero.venom_id
		list.append({"key": "veneno", "icon": id, "name": Skills.INFO[id].name, "left": hero.venom_left,
				"text": "Seus golpes e disparos envenenam: o alvo sofre dano a cada segundo."})
	if hero.haste_left > 0.0:
		list.append({"key": "adrenalina", "icon": "adrenalina", "name": "Adrenalina", "left": hero.haste_left,
				"text": "+35% de velocidade de ataque e +25% de velocidade de movimento."})
	if hero.cry_left > 0.0:
		list.append({"key": "grito", "icon": "grito", "name": "Grito de Guerra", "left": hero.cry_left,
				"text": "+%d%% de velocidade de movimento." % Skills.cry_speed(hero.level_of("grito"))})
	if hero.aura_on:
		list.append({"key": "nova_a", "icon": "nova_a", "name": "Nova Arcana", "left": -1.0,
				"text": "Pulsa energia que fere quem está por perto e gasta mana. Aperte a tecla dela para desligar."})
	if hero.in_smoke:
		list.append({"key": "fumaca", "icon": "fumaca", "name": "Dentro da fumaça", "left": -1.0,
				"text": "Reduz em %d%% o dano que você recebe enquanto estiver na nuvem." % roundi(Skills.smoke_block(maxi(hero.level_of("fumaca"), 1)) * 100.0)})
	if orbit != null and orbit.active():
		list.append({"key": "tempestade", "icon": "tempestade", "name": "Tempestade de Lâminas", "left": orbit.left,
				"text": "%d adagas giram em volta de você e cortam quem encostar." % orbit.count})
	if hero.vanish_left > 0.0:
		list.append({"key": "sombra", "icon": "passo", "name": "Intocável", "left": hero.vanish_left,
				"text": "Nenhum ataque te acerta por um instante."})
	return list


func _tile(index: int) -> Rect2:
	return Rect2(ORIGIN + Vector2(index * (TILE + GAP), 0.0), Vector2(TILE, TILE))


func _draw() -> void:
	if hero == null:
		return
	var font := ThemeDB.fallback_font
	var buffs := _active()
	var mouse := get_viewport().get_mouse_position()
	var hovered := -1
	for i in buffs.size():
		var buff: Dictionary = buffs[i]
		var rect := _tile(i)
		if buff.left > 0.0:
			_longest[buff.key] = maxf(_longest.get(buff.key, 0.0), buff.left)
		else:
			_longest.erase(buff.key)
		draw_rect(rect.grow(2), Color(0, 0, 0, 0.65))
		draw_texture_rect(Skills.icon(buff.icon), rect.grow(-2), false)
		if buff.left > 0.0:
			# O que ja passou escurece de cima para baixo.
			var spent := 1.0 - clampf(buff.left / maxf(_longest[buff.key], 0.1), 0.0, 1.0)
			draw_rect(Rect2(rect.position + Vector2(2, 2), Vector2(TILE - 4.0, (TILE - 4.0) * spent)), Color(0, 0, 0, 0.55))
			var seconds := "%d" % ceili(buff.left)
			draw_string_outline(font, rect.position + Vector2(TILE - 4.0 - font.get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, TILE - 5.0), seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
			draw_string(font, rect.position + Vector2(TILE - 4.0 - font.get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, TILE - 5.0), seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.95, 0.75))
		var over := rect.has_point(mouse)
		draw_rect(rect.grow(2), GOLD if over else BRONZE, false, 2.0)
		if over:
			hovered = i
	for key in _longest.keys():
		if not buffs.any(func(b): return b.key == key):
			_longest.erase(key)
	if hovered >= 0:
		_draw_tip(font, buffs[hovered], _tile(hovered))


func _draw_tip(font: Font, buff: Dictionary, anchor: Rect2) -> void:
	var width := 260.0
	var body: String = buff.text
	var detail := "Restam %.1f s" % buff.left if buff.left > 0.0 else "Enquanto durar"
	var body_size := font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width - 20.0, 15)
	var height := 22.0 + 26.0 + body_size.y + 26.0
	var at := Vector2(clampf(anchor.position.x, 8.0, get_viewport_rect().size.x - width - 8.0), anchor.end.y + 10.0)
	draw_rect(Rect2(at, Vector2(width, height)).grow(3), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(at, Vector2(width, height)), Color(0.065, 0.048, 0.04, 0.97))
	draw_rect(Rect2(at, Vector2(width, height)), BRONZE, false, 2.0)
	draw_string(font, at + Vector2(10, 26), buff.name, HORIZONTAL_ALIGNMENT_LEFT, width - 20.0, 18, GOLD)
	draw_multiline_string(font, at + Vector2(10, 52), body, HORIZONTAL_ALIGNMENT_LEFT, width - 20.0, 15, -1, PARCHMENT)
	draw_string(font, at + Vector2(10, height - 10.0), detail, HORIZONTAL_ALIGNMENT_LEFT, width - 20.0, 14, Color(0.6, 0.95, 0.7))
