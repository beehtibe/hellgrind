class_name RemoteHero
extends Node2D
## O boneco de outro jogador. Tem `pos` e `state` como o Player, para os monstros do dono poderem caca-lo.

var peer := 0
var display_name := ""
var level := 1
var shop := ""                       # nome da lojinha aberta ("" = nenhuma)
var life := 1.0                      # parte da vida que resta
var es := -1.0                       # parte do escudo de energia (-1 = nao tem)
var mana := -1.0                     # parte da mana (-1 = ainda nao avisou)
var pos := Vector3.ZERO
var state: int = Player.State.FREE
var in_air := false
var body := HeroSprite.new()
var fx := SkillFx.new()              # os efeitos das habilidades dele
var spin_angle := 0.0
var spin_turns := 2.2

var _spin: SpinEffect
var _orbit := DaggerOrbit.new()

var _goal := Vector3.ZERO
var _height := 0.0
var _anim := "idle"
var _facing := 0.0
var _index := 0
var _seen := false


func _ready() -> void:
	var shadow := Sprite2D.new()
	shadow.texture = Iso.spot(22, 12, Color(0, 0, 0, 0.6), 3)
	shadow.z_index = -1
	add_child(shadow)
	add_child(body)
	add_child(_orbit)
	visible = _seen


## Prepara o rastro do giro e a redoma do escudo (depois de estar no mundo).
func arm(world: World) -> void:
	fx.player = self
	fx.hero = Hero.new()
	fx.world = world
	fx.setup()
	_spin = SpinEffect.new()
	_spin.player = self
	_spin.setup(world.stage)


func _exit_tree() -> void:
	fx.dispose()
	if is_instance_valid(_spin):
		_spin.queue_free()


## Nome, nivel, classe e o que esta vestido.
func dress(data: Dictionary) -> void:
	display_name = data.name
	level = data.level
	shop = data.get("shop", "")
	if fx.hero != null:
		fx.hero.class_id = data["class"]
	body.set_class(data["class"])
	for slot: String in Array(Armor.PIECES) + ["arma", "arma2"]:
		var piece: Array = data.look.get(slot, ["", "arma", ""])
		body.wear(slot, piece[0], piece[1], piece[2])


## [posicao, altura, animacao, angulo, quadro, empunhadura do giro, caido, no ar, extras]
## extras = [escudo (s), adagas, angulo delas, cor delas, voltas do giro, cor do giro, raio do giro, parte da vida, raio da Nova Arcana,
## parte do escudo de energia, parte da mana]
func apply(data: Array) -> void:
	if data.size() != 9:
		return
	_goal = data[0]
	_height = data[1]
	_anim = data[2]
	_facing = data[3]
	_index = data[4]
	body.spin_grip(data[5])
	state = Player.State.DEAD if data[6] else (Player.State.SPIN if _anim == "spin" else Player.State.FREE)
	in_air = data[7]
	var extra: Array = data[8]
	if extra.size() > 7:
		life = extra[7]
	if extra.size() > 10:
		es = extra[9]
		mana = extra[10]
	fx.hero.shield_left = extra[0]
	fx.aura = extra[8] if extra.size() > 8 else 0.0
	_orbit.count = extra[1]
	_orbit.left = 0.5 if extra[1] > 0 else 0.0
	_orbit.angle = extra[2]
	_orbit.tint = extra[3]
	spin_turns = extra[4]
	if _spin != null:
		_spin.color = extra[5]
		_spin.reach = extra[6]
	if _anim == "spin":
		spin_angle = _facing
	if not _seen:
		_seen = true
		visible = true
		pos = _goal


func ready_to_hunt() -> bool:
	return _seen


func _process(delta: float) -> void:
	if not _seen:
		return
	pos = _goal if pos.distance_to(_goal) > 3.0 else pos.lerp(_goal, 1.0 - exp(-18.0 * delta))
	position = Iso.place(pos)
	body.position.y = -_height * Iso.PPY
	if state == Player.State.SPIN:
		# gira por conta propria entre um aviso e outro, para nao dar saltos
		spin_angle = wrapf(spin_angle - TAU * spin_turns * delta, -PI, PI)
	if body.sheet.anims.has(_anim):
		body.show_frame(_anim, spin_angle if state == Player.State.SPIN else _facing, _index)
	if _spin != null:
		_spin.advance(delta)
		fx.advance(delta)
