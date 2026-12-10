class_name LoadingScreen
extends CanvasLayer
## A tela entre um lugar e outro: a pintura do destino (feita no ChatGPT), o nome e uma barra.
## O lugar e montado com a tela ja coberta.

const FADE_IN := 0.18
const HOLD := 1.7
const FADE_OUT := 0.3
const ENTRY_MIN := 1.6       # entrando no jogo: tempo minimo coberto (a janela e a placa de video assentam)
const ENTRY_MAX := 12.0      # e o maximo, para nunca ficar preso
const ENTRY_SMOOTH := 30     # quadros seguidos sem engasgo antes de mostrar o jogo

var place := ""
var hold := Callable()       # online: so monta o lugar depois que isto devolver true

var _covered := 0            # quadros ja vistos com a tela coberta
var _time := -1.0            # -1 = fora de cena
var _arrive := Callable()
var _art: Texture2D
var _wait_for := Callable()  # entrando no jogo: devolve quanto ja esta pronto (0 a 1)
var _bar := -1.0             # barra da entrada; -1 = anda pelo tempo
var _waited := 0.0
var _smooth := 0
var _page := Control.new()


func _ready() -> void:
	layer = 20
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# As pinturas vem em resolucao cheia e sao ajustadas a tela com suavizacao.
	_page.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_page.draw.connect(_draw_page)
	_page.visible = false
	add_child(_page)


func busy() -> bool:
	return _time >= 0.0


## Cobre a tela com o destino `id` e chama `arrive` quando ninguem mais ve o mundo.
func start(id: String, arrive: Callable) -> void:
	place = id
	_art = load(Campaign.loading_art(id))
	_arrive = arrive
	_wait_for = Callable()
	_bar = -1.0
	_covered = 0
	_time = 0.0
	_page.visible = true
	_page.modulate.a = 0.0


## Entrada no jogo: cobre na hora e so abre quando as artes chegaram e os quadros estao lisos.
func cover(id: String, ready_share: Callable) -> void:
	place = id
	_art = load(Campaign.loading_art(id))
	_arrive = Callable()
	_wait_for = ready_share
	_bar = 0.1
	_waited = 0.0
	_smooth = 0
	_time = FADE_IN
	_page.visible = true
	_page.modulate.a = 1.0
	_page.queue_redraw()


# Enquanto carrega, nada do jogo recebe cliques ou teclas.
func _input(event: InputEvent) -> void:
	if busy() and (event is InputEventKey or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not busy():
		return
	if _wait_for.is_valid():
		_hold_entry(delta)
		return
	# Um quadro longo (a montagem do mapa) nao pode comer a espera.
	_time += minf(delta, 0.05)
	if _arrive.is_valid() and _time >= FADE_IN:
		# A tela cheia aparece de verdade antes de o mundo ser montado (a montagem trava um instante).
		_page.modulate.a = 1.0
		_page.queue_redraw()
		_covered += 1
		if _covered >= 3 and (not hold.is_valid() or hold.call()):
			var arrive := _arrive
			_arrive = Callable()
			arrive.call()
			_time = FADE_IN
		return
	var end := FADE_IN + HOLD
	if _time < FADE_IN:
		_page.modulate.a = _time / FADE_IN
	elif _time < end:
		_page.modulate.a = 1.0
	else:
		_page.modulate.a = 1.0 - (_time - end) / FADE_OUT
		if _time >= end + FADE_OUT:
			_time = -1.0
			_page.visible = false
	_page.queue_redraw()


func _hold_entry(delta: float) -> void:
	_waited += delta
	var share: float = _wait_for.call()
	_bar = maxf(_bar, 0.1 + 0.9 * minf(share, _waited / ENTRY_MIN))
	_smooth = _smooth + 1 if share >= 1.0 and delta < 0.025 else 0
	if (_waited >= ENTRY_MIN and _smooth >= ENTRY_SMOOTH) or _waited >= ENTRY_MAX:
		_wait_for = Callable()
		_bar = 1.0
		_time = FADE_IN + HOLD       # daqui so falta sumir
	_page.queue_redraw()


func _draw_page() -> void:
	var view := _page.get_viewport_rect().size
	_page.draw_rect(Rect2(Vector2.ZERO, view), Color.BLACK)
	# A pintura cobre a tela inteira, aproximando devagar.
	var size := _art.get_size()
	var scale := maxf(view.x / size.x, view.y / size.y) * (1.0 + 0.025 * clampf(_time / (HOLD + 0.5), 0.0, 1.0))
	_page.draw_texture_rect(_art, Rect2((view - size * scale) * 0.5, size * scale), false)
	for i in 24:
		var h := 11.0
		_page.draw_rect(Rect2(0, view.y - 264.0 + i * h, view.x, h + 1.0), Color(0, 0, 0, pow(i / 23.0, 0.8) * 0.93))
	var font := ThemeDB.fallback_font
	var level := "Lugar seguro"
	var tagline := "Descanse, venda, compre e ouça a sacerdotisa."
	if place != "vila":
		var spec: Dictionary = Campaign.AREAS[place]
		level = ("Masmorra  ·  monstros nível %d" if Campaign.is_dg(place) else "Monstros nível %d") % Progress.scaled_level(Campaign.level_of(place))
		tagline = spec.tagline
		level = "Ato %d  ·  %s" % [Campaign.act_of(place), level]
		if Campaign.hostile_text(place) != "":
			level += "  ·  " + Campaign.hostile_text(place)
		if place == Net.BOSS_AREA:
			level = "Chefe Mundial  ·  nível %d  ·  foge em %s" % [Campaign.level_of(place), WorldBoss.clock(Net.boss_left())]
	_text(font, Vector2(view.x * 0.5, view.y - 138), Campaign.name_of(place).to_upper(), 46, Color(1.0, 0.82, 0.42))
	_text(font, Vector2(view.x * 0.5, view.y - 102), tagline, 20, Color(0.93, 0.86, 0.72))
	_text(font, Vector2(view.x * 0.5, view.y - 74), level, 15, Color(0.7, 0.64, 0.54))
	var bar := Rect2(view.x * 0.5 - 200.0, view.y - 48, 400, 12)
	_page.draw_rect(bar.grow(3), Color(0, 0, 0, 0.9))
	_page.draw_rect(Rect2(bar.position, Vector2(bar.size.x * (_bar if _bar >= 0.0 else clampf(_time / (FADE_IN + HOLD), 0.0, 1.0)), bar.size.y)), Color(0.82, 0.5, 0.16))
	_page.draw_rect(bar.grow(3), Color(0.55, 0.4, 0.22), false, 1.5)


func _text(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	_page.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 8, Color(0, 0, 0, 0.95))
	_page.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
