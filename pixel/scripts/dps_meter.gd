## Medidor de dano do boneco de treino.
## O DPS e o ritmo dos ultimos segundos: o dano que veio depois do primeiro golpe da janela,
## dividido pelo tempo entre ele e o ultimo. Assim o numero nao infla no comeco, nao fica
## subindo com o tempo e nao cai entre um golpe e outro.
extends RefCounted

const WINDOW := 6.0          # segundos considerados no DPS
const IDLE := 5.0            # sem bater por este tempo, a medicao acaba
const SHOW := 12.0           # o ultimo resultado ainda fica na tela ate aqui
const MIN_SPAN := 0.5        # menos que isto nao da para medir ritmo
const SAME := 0.05           # golpes no mesmo instante contam juntos

var _hits: Array = []        # [segundos, dano] dentro da janela
var _last := -1000.0
var _blows := 0              # golpes diretos (queimadura e veneno ficam de fora)
var _blow_sum := 0
var _crits := 0
var _best := 0
var _dps := -1.0


func add(now: float, amount: int, critical := false, direct := true) -> void:
	if now - _last > IDLE:
		reset()
	_last = now
	_hits.append([now, amount])
	while _hits[0][0] < now - WINDOW:
		_hits.pop_front()
	if direct:
		_blows += 1
		_blow_sum += amount
		_crits += int(critical)
		_best = maxi(_best, amount)
	var span: float = now - _hits[0][0]
	if span < MIN_SPAN:
		return
	var total := 0
	for hit in _hits:
		if hit[0] > _hits[0][0] + SAME:
			total += hit[1]
	_dps = total / span


func reset() -> void:
	_hits.clear()
	_last = -1000.0
	_blows = 0
	_blow_sum = 0
	_crits = 0
	_best = 0
	_dps = -1.0


## -1 enquanto ainda nao ha golpes suficientes.
func dps() -> float:
	return _dps


func visible(now: float) -> bool:
	return now - _last <= SHOW


func stopped(now: float) -> bool:
	return now - _last > IDLE


func text(now: float) -> String:
	var top := "DPS medindo..." if _dps < 0.0 else "DPS " + Inventory.short(_dps)
	if stopped(now):
		top += " (parado)"
	if _blows == 0:
		return top
	return "%s\nmédio %s · maior %s · crítico %d%%" % [top, Inventory.short(float(_blow_sum) / _blows), Inventory.short(_best), roundi(100.0 * _crits / _blows)]
