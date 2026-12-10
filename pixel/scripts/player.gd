class_name Player
extends Node2D
## Paladino: movimento clique-para-andar, golpes, magia, giro e as animacoes em pixel art.

signal attack_landed
signal cast_released(origin: Vector3, direction: Vector3)
signal spin_hit
signal dash_ended
signal dash_moved
signal leap_landed
signal flame_struck
signal shield_raised

enum State { FREE, ACTION, DEAD, SPIN, DASH, LEAP }

const RADIUS := 0.32
# duracao, instante do efeito, ponto do desenho em que o golpe "sai". O efeito vem cedo (resposta rapida ao
# comando) e a animacao corre ate o desenho do golpe nesse instante; o resto e a volta, que pode ser cortada.
const ACTIONS := {"attack": [0.62, 0.4, 0.5], "attack2": [0.62, 0.4, 0.5], "cast": [0.44, 0.36, 0.5], "hit": [0.3, 2.0, 2.0], "sweep": [0.52, 0.4, 0.48], "raise": [0.5, 0.36, 0.45]}
## Esquivas e investidas saem mesmo no meio do tempo de conjuracao de outro golpe.
const ESCAPES := ["investida", "salto", "passo", "teleporte", "recuo"]
const DASH_SPEED := 15.0
const LEAP_TIME := 0.6          # no ar
const LEAP_LAND := 0.24         # agachado depois da queda
const LEAP_HEIGHT := 2.3
const STRIDE := {"walk": 1.55, "run": 2.7}     # metros por ciclo de passada

var walk_speed := 1.9
var run_speed := 4.6
var acceleration := 34.0
var braking := 24.0
var turn_sharpness := 24.0

var world: World
var pos := Vector3.ZERO
var state: State = State.FREE
var running := true
var sitting := false
var armed := false
var ranged := ""                 # "arco" ou "cajado" na mao: o ataque comum atira em vez de bater
var attack_speed := 1.0          # velocidade de ataque: bonus dos itens e de usar duas espadas
var cast_speed := 1.0            # velocidade de conjuracao: habilidades magicas e cajado
var move_factor := 1.0
var speed := 0.0
var facing := 0.0
var spin_goal := Vector3.ZERO
var spin_turns := 2.2
var spin_angle := 0.0

var body := HeroSprite.new()

var _path := PackedVector3Array()
var _path_index := 0
var _on_arrive := Callable()
var _locomotion := "idle"
var _look := 0.0                # angulo desenhado, que persegue `facing`
var _phase := 0.0               # onde esta na passada (0..1)
var _clock := 0.0
var _sit_time := 0.0
var _action := ""
var _magic := false              # a acao atual anda na velocidade de conjuracao
var _action_time := 0.0
var _event := Callable()
var _queued: Array = []          # destino pedido enquanto a magia ainda nao saiu
var skill := ""                  # habilidade que a acao atual esta fazendo ("" = golpe comum)
var _spin_rate := 0.0
var _spin_turned := 0.0
var _death_time := 0.0
var _stuck := 0.0
var _flash := 0.0
var _blades := {}                # espacos de arma ocupados
var _rhythm := {}                # golpe -> segundos ate poder repetir ("" = ataque comum)
var _busy := 0.0                 # resto do golpe que ja saiu: nenhum outro comeca antes disso acabar
var _off_turn := false           # com duas espadas, a vez da mao esquerda
var _dash_left := 0.0
var _dash_total := 0.0
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_time := 0.0
var _height := 0.0               # altura do salto, em metros


func _ready() -> void:
	var shadow := Sprite2D.new()
	shadow.texture = Iso.spot(22, 12, Color(0, 0, 0, 0.6), 3)
	shadow.z_index = -1
	add_child(shadow)
	add_child(body)
	sync()


func sync() -> void:
	position = Iso.place(pos)


# ------------------------------------------------------------------ comandos

## Da para largar o que esta fazendo agora? So a habilidade que ainda nao saiu segura o paladino.
## O golpe comum, a volta de qualquer golpe e o agachamento depois do salto podem ser cortados.
func interruptible() -> bool:
	if state == State.LEAP:
		return _leap_time >= LEAP_TIME
	return state == State.ACTION and (skill == "" or not _event.is_valid())


## Ja da para comecar a habilidade `id`? Depois que um golpe sai, todos os outros esperam o tempo dele
## (trocar de habilidade nao pula a conjuracao); so as de fuga escapam.
func ready_for(id: String) -> bool:
	return not resting(id) and (not busy() or id in ESCAPES) and (state == State.FREE or interruptible())


## Ainda no tempo do ultimo golpe ou magia.
func busy() -> bool:
	return _busy > 0.0


## O golpe `id` foi usado ha pouco: andar corta a animacao, mas nao adianta o proximo.
func resting(id: String) -> bool:
	return _rhythm.has(id)


## A acao que acabou de comecar e a habilidade `id`.
func mark_skill(id: String) -> void:
	skill = id
	_magic = Skills.is_magic(id)
	_pace(id)


func _pace(id: String) -> void:
	_rhythm[id] = ACTIONS[_action][0] / _haste()


func _haste() -> float:
	if _action == "hit":
		return 1.0
	return cast_speed if _magic else attack_speed


## Esta so no tranco de ter apanhado?
func flinching() -> bool:
	return state == State.ACTION and _action == "hit"


## Corta o golpe (ou a recuperacao dele) na hora.
func cancel() -> void:
	if not interruptible():
		return
	state = State.FREE
	_event = Callable()
	_locomotion = "idle"


## Preso na sala do chefe (o meio dela; INF = solto). Quem liga e desliga e o BossArena.
var fence := Vector3.INF
const FENCE_REACH := Dungeon.ARENA_RADIUS - 0.35


## O ponto, ou o mais perto dele que ainda fica dentro da barreira.
func fenced(point: Vector3) -> Vector3:
	if fence == Vector3.INF or Iso.flat(point, fence) <= FENCE_REACH:
		return point
	return world.free_spot(fence + (point - fence).limit_length(FENCE_REACH))


## Passos, investidas e giros nao atravessam a barreira.
func _keep_in(before: Vector3) -> void:
	if fence == Vector3.INF or Iso.flat(pos, fence) <= FENCE_REACH:
		return
	var back := fence + (pos - fence).limit_length(FENCE_REACH)
	if not world.is_free(back):
		back = before if Iso.flat(before, fence) <= FENCE_REACH else world.free_spot(back)
	pos = back
	stop()


## Um comando de andar interrompe o golpe; durante a magia ou habilidade, fica guardado ate ela sair.
func move_to(point: Vector3, on_arrive := Callable()) -> bool:
	cancel()
	if state in [State.ACTION, State.DASH, State.LEAP]:
		_queued = [point, on_arrive]
	if state != State.FREE:
		return false
	sitting = false
	_path = world.path(pos, fenced(point))
	_on_arrive = on_arrive
	_path_index = 1
	return true


## Senta no chao ou levanta. Andar, agir ou apanhar tambem levanta.
func toggle_sit() -> void:
	if sitting:
		sitting = false
		return
	cancel()
	if state != State.FREE:
		return
	stop()
	speed = 0.0
	_queued = []
	_locomotion = "idle"
	_sit_time = 0.0
	sitting = true


func stop() -> void:
	sitting = false
	_path = PackedVector3Array()
	_on_arrive = Callable()


func face(point: Vector3) -> void:
	var d := point - pos
	if Vector2(d.x, d.z).length() > 0.05:
		facing = atan2(d.x, d.z)


func forward() -> Vector3:
	return Vector3(sin(facing), 0, cos(facing))


func attack(target: Vector3) -> bool:
	if state != State.FREE or resting("") or busy():
		return false
	face(target)
	if ranged != "":
		_start_action("cast", func(): attack_landed.emit())
		_magic = ranged == "cajado"
		_pace("")
		return true
	# Com duas espadas as maos se revezam.
	var off: bool = _blades.has("arma2") and (not _blades.has("arma") or _off_turn)
	_off_turn = not off
	_start_action("attack2" if off else "attack", func(): attack_landed.emit())
	_pace("")
	return true


## Uma acao qualquer (animacao + efeito no meio dela); false se o heroi esta ocupado.
func act(anim: String, target: Vector3, event: Callable) -> bool:
	if state != State.FREE:
		return false
	face(target)
	_start_action(anim, event)
	return true


## Muda de lugar na hora (Passo Sombrio).
func blink(to: Vector3) -> void:
	stop()
	speed = 0.0
	pos = fenced(to)
	sync()


## Arremesso de adagas: o golpe rapido de uma das maos solta o leque.
func throw_knives(target: Vector3) -> void:
	if state != State.FREE:
		return
	face(target)
	var off: bool = _blades.has("arma2") and (not _blades.has("arma") or _off_turn)
	_off_turn = not off
	_start_action("attack2" if off else "attack", func(): cast_released.emit(pos + forward() * 0.6 + Vector3.UP * 1.2, forward()))


func cast(target: Vector3) -> void:
	if state != State.FREE:
		return
	face(target)
	_start_action("cast", func(): cast_released.emit(pos + forward() * 0.6 + Vector3.UP * 1.2, forward()))


## Investida: corre em linha reta ate `distance` metros na direcao do alvo.
func dash(target: Vector3, distance: float) -> bool:
	if state != State.FREE:
		return false
	face_toward(target)
	stop()
	speed = 0.0
	_queued = []
	skill = ""
	state = State.DASH
	_dash_left = distance
	_dash_total = distance
	return true


## Salto: voa ate o ponto (no maximo `reach` metros) e cai batendo.
func leap(target: Vector3, reach: float) -> bool:
	if state != State.FREE:
		return false
	face_toward(target)
	var to := target - pos
	to.y = 0
	stop()
	speed = 0.0
	_queued = []
	skill = ""
	state = State.LEAP
	_leap_from = pos
	_leap_to = fenced(world.free_spot(pos + to.limit_length(reach)))
	_leap_time = 0.0
	return true


func flame(target: Vector3) -> bool:
	if state != State.FREE:
		return false
	face_toward(target)
	_start_action("sweep", func(): flame_struck.emit())
	return true


func raise_shield() -> bool:
	if state != State.FREE:
		return false
	_start_action("raise", func(): shield_raised.emit())
	return true


## No ar ninguem alcanca o paladino.
func airborne() -> bool:
	return state == State.LEAP and _leap_time < LEAP_TIME


## Vira na hora para o alvo.
func face_toward(target: Vector3) -> void:
	face(target)
	_look = facing


func take_hit() -> void:
	# Girando, o paladino nao e interrompido.
	if state == State.DEAD or state == State.SPIN:
		return
	_flash = 0.2
	# Em movimento ou agindo, so pisca: apanhar nao pode prender o jogador.
	if state != State.FREE or speed > 0.1:
		return
	_start_action("hit", Callable())


func die_or_revive() -> void:
	if state == State.DEAD:
		state = State.FREE
		_locomotion = "idle"
		return
	stop()
	# Caindo no meio de um salto, o corpo volta ao chao num lugar valido.
	if state == State.LEAP:
		pos = world.free_spot(pos)
	_height = 0.0
	speed = 0.0
	_event = Callable()
	state = State.DEAD
	_death_time = 0.0


func start_spin(turns: float) -> bool:
	if state != State.FREE or not armed:
		return false
	stop()
	speed = 0.0
	state = State.SPIN
	spin_turns = turns
	spin_goal = pos
	spin_angle = _look
	_spin_rate = 0.0
	_spin_turned = PI          # o primeiro golpe sai com meia volta
	return true


func stop_spin() -> void:
	if state != State.SPIN:
		return
	state = State.FREE
	_locomotion = "idle"
	# Termina embalado, mais um pedaco de volta, antes de parar.
	_look = spin_angle
	facing = wrapf(spin_angle - 1.2, -PI, PI)


## Veste, troca ou tira uma peca. set_id vazio = sem nada.
func set_piece(slot: String, set_id: String, kind := "arma", art := "") -> void:
	if slot == "arma":
		ranged = kind if set_id != "" and kind in ["arco", "cajado"] else ""
	if slot.begins_with("arma"):
		if set_id == "":
			_blades.erase(slot)
		else:
			_blades[slot] = true
		armed = not _blades.is_empty()
		if not armed:
			stop_spin()
	body.wear(slot, set_id, kind, art)


func face_now(angle: float) -> void:
	facing = angle
	_look = angle


func _start_action(name: String, event: Callable) -> void:
	stop()
	speed = 0.0
	_queued = []
	skill = ""
	state = State.ACTION
	_action = name
	_magic = false
	_action_time = 0.0
	_event = event


# --------------------------------------------------------------------- quadro

func advance(delta: float) -> void:
	_clock += delta
	_sit_time += delta
	for id in _rhythm.keys():
		_rhythm[id] -= delta
		if _rhythm[id] <= 0.001:
			_rhythm.erase(id)
	_busy -= delta
	_flash -= delta
	body.flash(clampf(_flash * 6.0, 0.0, 1.0))
	if state != State.SPIN:
		_look = lerp_angle(_look, facing, 1.0 - exp(-turn_sharpness * delta))
	var before := pos
	match state:
		State.FREE:
			_move(delta)
		State.ACTION:
			var timing: Array = ACTIONS[_action]
			_action_time += delta * _haste() / timing[0]
			if _event.is_valid() and _action_time >= timing[1]:
				var event := _event
				_event = Callable()
				# Andar ainda corta a animacao, mas o proximo golpe so sai quando este tempo passar.
				_busy = maxf(1.0 - _action_time, 0.0) * timing[0] / _haste()
				event.call()
				_walk_queued()
			if state == State.ACTION and _action_time >= 1.0:
				state = State.FREE
				_locomotion = "idle"
		State.SPIN:
			_spin(delta)
		State.DASH:
			_dash(delta)
		State.LEAP:
			_jump(delta)
		State.DEAD:
			_death_time += delta
	_keep_in(before)
	body.position.y = -_height * Iso.PPY
	sync()
	_draw_body()


func _draw_body() -> void:
	body.spin_grip(state == State.SPIN and armed)
	match state:
		State.SPIN:
			body.show_frame("spin", spin_angle, 0)
		State.DASH:
			# os quadros acompanham a distancia: impulso, voo e pouso, qualquer que seja o alcance
			var done := 1.0 - _dash_left / maxf(_dash_total, 0.01)
			body.show_frame("dash", _look, clampi(int(done * body.frames("dash")), 0, body.frames("dash") - 1))
		State.LEAP:
			body.show_frame("leap", _look, int(_leap_time / (LEAP_TIME + LEAP_LAND) * body.frames("leap")))
		State.ACTION:
			body.show_frame(_action, _look, int(_pose(_action_time) * body.frames(_action)))
		State.DEAD:
			body.show_frame("death", _look, int(_death_time * body.sheet.anims.death.fps))
		_:
			if sitting:
				body.show_frame("sit", _look, int(_sit_time * body.sheet.anims.sit.fps))
			elif _locomotion == "idle":
				body.show_frame("idle", _look, int(_clock * body.sheet.anims.idle.fps) % body.frames("idle"))
			else:
				body.show_frame(_locomotion, _look, int(_phase * body.frames(_locomotion)) % body.frames(_locomotion))


## Onde o desenho esta para o tempo `t` da acao: o preparo e acelerado, a volta, mais solta.
func _pose(t: float) -> float:
	var timing: Array = ACTIONS[_action]
	if timing[1] >= 1.0:
		return t
	if t < timing[1]:
		return t / timing[1] * timing[2]
	return lerpf(timing[2], 1.0, (t - timing[1]) / (1.0 - timing[1]))


## O destino clicado enquanto o heroi estava ocupado.
func _walk_queued() -> void:
	if _queued.is_empty():
		return
	var next := _queued
	_queued = []
	move_to(next[0], next[1])


func _move(delta: float) -> void:
	var direction := Vector3.ZERO
	var remaining := 0.0
	while _path_index < _path.size():
		var to := _path[_path_index] - pos
		to.y = 0
		var is_last := _path_index == _path.size() - 1
		if to.length() < (0.07 if is_last else 0.15):
			_path_index += 1
			continue
		direction = to.normalized()
		remaining = to.length()
		for i in range(_path_index + 1, _path.size()):
			remaining += _path[i].distance_to(_path[i - 1])
		break

	var target_speed := 0.0
	if direction != Vector3.ZERO:
		var top := (run_speed if running else walk_speed) * move_factor
		target_speed = minf(top, sqrt(2.0 * braking * remaining) + 0.25)
		facing = atan2(direction.x, direction.z)
		# Em curvas fechadas reduz a velocidade em vez de "patinar" de lado.
		var alignment := cos(angle_difference(_look, facing))
		target_speed *= clampf(0.75 + 0.35 * alignment, 0.55, 1.0)

	speed = move_toward(speed, target_speed, (acceleration if target_speed > speed else braking) * delta)
	if direction == Vector3.ZERO:
		speed = 0.0
		_arrive()
		if state != State.FREE:
			return
	else:
		var before := pos
		var stretch := Iso.stretch(direction)
		pos = world.step(pos, direction * minf(speed * stretch * delta, remaining), RADIUS)
		# Preso em alguma quina: desiste em vez de correr no lugar.
		_stuck = _stuck + delta if before.distance_to(pos) < speed * stretch * delta * 0.15 else 0.0
		if _stuck > 0.4:
			_stuck = 0.0
			_path = PackedVector3Array()
			_arrive()

	var wanted := "idle"
	if speed > 0.12:
		var threshold := walk_speed + (0.5 if _locomotion == "run" else 0.9)
		wanted = "run" if running and speed > threshold else "walk"
	if wanted != "idle":
		# A passada anda junto com o chao, para o pe nao deslizar.
		var cadence := sqrt(Iso.stretch(forward()))      # meio termo: pe sem deslizar e pernas sem disparar
		_phase = fposmod(_phase + speed * cadence * delta / STRIDE[wanted], 1.0)
	_locomotion = wanted


func _dash(delta: float) -> void:
	var stride := minf(DASH_SPEED * delta, _dash_left)
	var before := pos
	pos = world.step(pos, forward() * stride, RADIUS)
	_dash_left -= stride
	dash_moved.emit()
	# Bateu numa parede: para ali.
	if _dash_left <= 0.01 or before.distance_to(pos) < stride * 0.2:
		state = State.FREE
		_locomotion = "idle"
		dash_ended.emit()
		_walk_queued()


func _jump(delta: float) -> void:
	var was_up := _leap_time < LEAP_TIME
	_leap_time += delta
	var t := clampf(_leap_time / LEAP_TIME, 0.0, 1.0)
	pos = _leap_from.lerp(_leap_to, t)
	_height = 4.0 * LEAP_HEIGHT * t * (1.0 - t)
	if was_up and t >= 1.0:
		_height = 0.0
		leap_landed.emit()
	# Quem clicou no ar sai andando assim que toca o chao.
	if _leap_time >= LEAP_TIME + LEAP_LAND or (t >= 1.0 and not _queued.is_empty()):
		state = State.FREE
		_locomotion = "idle"
		_walk_queued()


func _arrive() -> void:
	if _on_arrive.is_valid():
		var arrived := _on_arrive
		_on_arrive = Callable()
		arrived.call()


func _spin(delta: float) -> void:
	var full := TAU * spin_turns
	_spin_rate = move_toward(_spin_rate, full, full * 4.0 * delta)
	spin_angle = wrapf(spin_angle - _spin_rate * delta, -PI, PI)     # sentido horario visto de cima
	_spin_turned += _spin_rate * delta
	if _spin_turned >= TAU:
		_spin_turned -= TAU
		spin_hit.emit()
	var to := spin_goal - pos
	to.y = 0
	if to.length() > 0.3:
		# Gira andando na mesma velocidade do heroi (correr/andar, itens, passivas e Adrenalina).
		var top := (run_speed if running else walk_speed) * move_factor
		pos = world.step(pos, to.normalized() * minf(top * Iso.stretch(to) * delta, to.length()), RADIUS)
