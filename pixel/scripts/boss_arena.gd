extends Node
## A barreira da sala do chefe: quem entra so sai com o chefe morto (ou morrendo). De fora, da para entrar.
## Cada computador prende o proprio heroi; a barreira aparece tambem quando ha um companheiro la dentro.

const ENTER := 1.0               # metros para dentro da borda: ai a passagem se fecha as costas
const SPACING := 0.4             # distancia entre os fachos
const HEIGHT := 1.7
const COLOR := Color(1.0, 0.22, 0.08)

var main: Node2D
var _walls: Array[Node2D] = []
var _shown := 0.0                # 0 = apagada, 1 = erguida
var _clock := 0.0


## Planta os fachos onde a borda da sala cruza o chao (a entrada e o que mais abrir para fora).
func build(dungeon: Dungeon) -> void:
	clear()
	if dungeon.arena == Vector3.INF or dungeon.world_boss:
		return                      # o Chefe Mundial nao prende ninguem: da para chegar e sair a qualquer hora
	var count := int(TAU * Dungeon.ARENA_RADIUS / SPACING)
	for i in count:
		var way := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count))
		var at := dungeon.arena + way * Dungeon.ARENA_RADIUS
		var inner := at - way * 0.4
		var outer := at + way * 0.4
		if not dungeon.floor_at(inner.x, inner.z) or not dungeon.floor_at(outer.x, outer.z):
			continue
		var wall := Node2D.new()
		wall.position = Iso.to_screen(at).round()
		wall.material = Iso.additive()
		wall.visible = false
		wall.draw.connect(_draw_wall.bind(wall, i))
		main.world.stage.add_child(wall)
		_walls.append(wall)


func clear() -> void:
	for wall in _walls:
		wall.queue_free()
	_walls.clear()
	_shown = 0.0


func advance(delta: float) -> void:
	var dungeon: Dungeon = main.dungeon
	var player: Player = main.player
	if dungeon == null or dungeon.arena == Vector3.INF or dungeon.world_boss or main.loading.busy():
		return
	_clock += delta
	var alive: bool = not dungeon.dead.has(dungeon.boss_slot)
	if not alive or player.state == Player.State.DEAD:
		player.fence = Vector3.INF
	elif player.fence == Vector3.INF and _inside(player.pos):
		player.fence = dungeon.arena
		main.hotbar.notify("A barreira se fechou: derrote %s para sair" % dungeon.spec.boss[1])
	var up: bool = alive and (player.fence != Vector3.INF
			or (main.online != null and main.online.avatars.values().any(func(other): return other.state != Player.State.DEAD and _inside(other.pos))))
	_shown = move_toward(_shown, 1.0 if up else 0.0, delta * 3.0)
	for wall in _walls:
		wall.visible = _shown > 0.0
		if wall.visible:
			wall.queue_redraw()


func _inside(at: Vector3) -> bool:
	return Iso.flat(at, main.dungeon.arena) < Dungeon.ARENA_RADIUS - ENTER


## Um facho de energia que sobe do chao, tremulando.
func _draw_wall(wall: Node2D, number: int) -> void:
	var wave := sin(_clock * 6.0 + number * 1.9)
	var tall := roundf(HEIGHT * Iso.PPY * _shown * (0.85 + 0.15 * wave))
	wall.draw_rect(Rect2(-6, -2, 12, 4), Color(COLOR, 0.7 * _shown))
	wall.draw_rect(Rect2(-5, -tall * 0.45, 10, tall * 0.45), Color(COLOR, 0.28 * _shown))
	wall.draw_rect(Rect2(-4, -tall, 8, tall), Color(COLOR, 0.2 * _shown))
	wall.draw_rect(Rect2(-1, -tall, 2, tall), Color(1.0, 0.65, 0.25, (0.45 + 0.2 * wave) * _shown))
	var spark := fposmod(_clock * 0.9 + number * 0.37, 1.0)
	wall.draw_rect(Rect2(-2 + (number % 3) * 2, roundf(-tall * (0.3 + spark)), 2, 2), Color(1.0, 0.8, 0.4, (1.0 - spark) * _shown))
