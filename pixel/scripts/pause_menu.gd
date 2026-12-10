class_name PauseMenu
extends Control
## ESC sem nada aberto: pausa o jogo e oferece continuar, configurar, trocar de personagem, voltar ao menu ou sair.

const SettingsWindow := preload("res://scripts/settings_window.gd")
const WIDTH := 380.0
const BUTTON := 52.0
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const RED := Color(0.9, 0.35, 0.3)

var on_options := Callable()     # algo mudou nas configuracoes
var on_characters := Callable()  # salva e volta a selecao de personagens
var on_title := Callable()       # salva e volta ao menu inicial
var on_quit := Callable()        # salva e fecha o jogo

var _options := [["Continuar", GOLD], ["Configurações", PARCHMENT], ["Trocar de personagem", PARCHMENT], ["Voltar ao menu", PARCHMENT], ["Sair do jogo", RED]]
var settings := SettingsWindow.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS     # continua ouvindo o mouse com o jogo parado
	z_index = 30
	visible = false
	add_child(settings)
	settings.changed.connect(func():
		if on_options.is_valid():
			on_options.call())


func open_menu() -> void:
	visible = true
	get_tree().paused = not Net.online()      # online o mundo dos outros continua
	queue_redraw()


func close_menu() -> void:
	settings.visible = false
	visible = false
	get_tree().paused = false


func _panel() -> Rect2:
	var view := get_viewport_rect().size
	var size_now := Vector2(WIDTH, 84.0 + _options.size() * (BUTTON + 12.0) + 10.0)
	return Rect2(((view - size_now) * 0.5).floor(), size_now)


func _button(index: int) -> Rect2:
	var panel := _panel()
	return Rect2(panel.position.x + 40.0, panel.position.y + 76.0 + index * (BUTTON + 12.0), WIDTH - 80.0, BUTTON)


func _input(event: InputEvent) -> void:
	if not visible or settings.visible:      # com as configuracoes abertas, quem ouve sao elas
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		for i in _options.size():
			if _button(i).has_point(event.position):
				_choose(i)
				return


func _choose(index: int) -> void:
	if index == 0:
		close_menu()
		return
	if index == 1:
		settings.open()
		return
	visible = false
	get_tree().paused = false
	var action: Callable = [on_characters, on_title, on_quit][index - 2]
	if action.is_valid():
		action.call()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if settings.visible:
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.55))
	var panel := _panel()
	draw_rect(panel.grow(3), Color(0, 0, 0, 0.6))
	draw_rect(panel, Color(0.065, 0.048, 0.04, 0.98))
	draw_rect(panel, BRONZE, false, 3.0)
	draw_rect(panel.grow(-6), Color(BRONZE, 0.45), false, 1.0)
	_centered(font, Vector2(panel.get_center().x, panel.position.y + 44), "Pausado", 26, GOLD)
	var mouse := get_viewport().get_mouse_position()
	for i in _options.size():
		var rect := _button(i)
		var over := rect.has_point(mouse)
		draw_rect(rect, Color(0.32, 0.19, 0.08) if over else Color(0.12, 0.085, 0.05))
		draw_rect(rect, GOLD if over else BRONZE, false, 2.0)
		_centered(font, rect.get_center() + Vector2(0, 7), _options[i][0], 20, _options[i][1])


func _centered(font: Font, center: Vector2, text: String, size_px: int, color: Color) -> void:
	var at := center - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
