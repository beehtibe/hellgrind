class_name ClassSelect
extends Control
## Escolha de classe no portao da cripta: os quatro esperam na sombra e o escolhido
## vem para o meio, na luz. O painel da direita explica a classe e as habilidades.

signal chosen(id: String)
signal closed

const ORIGIN := Vector3(-1000.0, 0, 0)      # canto do mundo so desta tela
const ZOOM := 4.0
const CAMERA := Vector3(1.9, 0, -2.2)       # puxada para a direita, por causa do painel
const FRONT := Vector2(0.0, 1.4)            # o meio, diante da porta
const SPEED := 5.0
const MIST := Color(0.5, 0.48, 0.62)
const DIM := Color(0.45, 0.45, 0.58)        # quem espera fica na sombra

## classe -> [conjunto de armadura, arma, lugar de espera]
const HEROES := {
	"paladino": ["ferro", "arma", Vector2(-4.2, -0.3)],
	"ladino": ["sombria", "adaga", Vector2(-2.4, -1.0)],
	"arqueiro": ["pano", "arco", Vector2(1.7, -1.0)],
	"mago": ["dourada", "cajado", Vector2(3.4, -0.3)],
}

## As habilidades mostradas no painel; as duas primeiras sao as iniciais (Skills.START).
const SHOWN := {
	"paladino": [["giro", "Gira com a arma e segue o mouse."], ["raio", "Dispara luz sagrada à distância."],
			["investida", "Avança, atropela e atordoa."], ["salto", "Salta no alvo e racha o chão."], ["escudo", "Redoma de luz que reduz o dano."]],
	"ladino": [["estocada", "Avança e fura duas vezes."], ["laminas", "Arremessa adagas em leque."],
			["tempestade", "Adagas voam em volta e cortam."], ["passo", "Some e reaparece mais longe."], ["veneno", "Seus golpes passam a envenenar."]],
	"arqueiro": [["flecha", "Flecha precisa na direção do mouse."], ["recuo", "Salta para o mouse e fica intocável."],
			["salva", "Várias flechas em leque."], ["chuva_f", "Flechas caem do céu numa área."], ["armadilha", "Fere e atordoa quem pisar."]],
	"mago": [["misseis", "Dispara energia arcana."], ["bola", "Explode ao acertar e queima."],
			["gelo_f", "Congela quem está em volta."], ["raio_e", "Raio que salta entre inimigos."], ["meteoro", "Cai do céu e devasta a área."]],
}

var _selected := ""
var _cast := {}                 # id -> {"hero", "node", "ring", "home", "at", "anim", "time"}
var _view := SubViewport.new()
var _screen := SubViewportContainer.new()
var _world: World
var _camera := Camera2D.new()
var _tabs := {}                 # id -> medalhao de baixo
var _title := Label.new()
var _about := Label.new()
var _list := VBoxContainer.new()
var _create: Button
var _leaving := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_view()
	_build_scene()
	_build_heroes()
	_build_hud()
	select("paladino")


func select(id: String) -> void:
	if id == _selected or _leaving:
		return
	_selected = id
	for key in _cast:
		_cast[key].ring.visible = key == id
		_tabs[key].picked = key == id
	_title.text = Skills.CLASS_NAMES[id]
	_about.text = Skills.CLASS_TEXT[id]
	_create.text = "Criar %s" % Skills.CLASS_NAMES[id]
	_fill_skills(id)


func _process(delta: float) -> void:
	_world.update(delta, ORIGIN)
	_world._mist = MIST
	for id: String in _cast:
		var data: Dictionary = _cast[id]
		var picked := id == _selected
		var goal: Vector2 = FRONT if picked else data.home
		var way: Vector2 = goal - data.at
		var anim := "idle"
		# parado: o escolhido olha para a camera, os outros olham para o meio
		var facing := 0.0 if picked else (TAU / 8.0 if data.home.x < 0.0 else -TAU / 8.0)
		if way.length() > 0.02:
			anim = "run"
			facing = atan2(way.x, way.y)
			data.at = data.at.move_toward(goal, SPEED * delta)
		if anim != data.anim:
			data.anim = anim
			data.time = 0.0
		data.time += delta
		var hero: HeroSprite = data.hero
		hero.show_frame(anim, facing, int(data.time * float(hero.sheet.anims[anim].fps)) % hero.frames(anim))
		hero.modulate = hero.modulate.lerp(Color.WHITE if picked else DIM, minf(delta * 6.0, 1.0))
		data.node.position = Iso.to_screen(ORIGIN + Vector3(data.at.x, 0, data.at.y)).round()


## Clique direto no boneco.
func _click(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	for id: String in _cast:
		var feet: Vector2 = (_cast[id].node.position - _camera.position) * ZOOM + _screen.size * 0.5
		if Rect2(feet + Vector2(-56, -190), Vector2(112, 210)).has_point(event.position):
			select(id)
			return


func _confirm() -> void:
	if _leaving:
		return
	_leaving = true
	_create.text = "Carregando..."
	chosen.emit(_selected)


# -------------------------------------------------------------------- cenario

func _build_view() -> void:
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.stretch = true
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_screen.gui_input.connect(_click)
	add_child(_screen)
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_screen.add_child(_view)
	_world = World.new()
	_view.add_child(_world)
	var air := CanvasModulate.new()
	air.color = Color(0.42, 0.42, 0.6)
	_view.add_child(air)
	_camera.position = Iso.to_screen(ORIGIN + CAMERA).round()
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_view.add_child(_camera)
	_camera.make_current()


## Calcada de pedra, a porta da cripta, anjos, lapides, arvores secas e dois braseiros verdes.
func _build_scene() -> void:
	var place := Village.new()
	var bounds := Rect2(ORIGIN.x - 20.0, -16.0, 40.0, 32.0)
	var columns := 160
	var rows := 128
	var floor_cells := PackedByteArray()
	var path_cells := PackedByteArray()
	floor_cells.resize(columns * rows)
	path_cells.resize(columns * rows)
	floor_cells.fill(1)
	for y in rows:
		for x in columns:
			path_cells[y * columns + x] = 1 if absf(bounds.position.x + (x + 0.5) * 0.25 - ORIGIN.x) < 1.4 else 0
	place.floor_cells = floor_cells
	place.path_cells = path_cells
	_world._land(place, bounds, columns, rows, 7, 0.2, Color(0.74, 0.72, 0.86), true)

	_prop("vila/cripta", 0.0, -4.0, Color(0.8, 0.78, 0.92))
	_prop("vila/anjo", -4.3, -2.6, Color(0.8, 0.8, 0.95))
	_prop("vila/anjo", 4.3, -2.6, Color(0.8, 0.8, 0.95))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for x: float in [-9.5, -8.0, -6.5, 6.5, 8.0, 9.5]:
		for z: float in [-2.8, -0.6, 1.6]:
			_prop("lapide%d" % rng.randi_range(0, 3), x + rng.randf_range(-0.3, 0.3), z + rng.randf_range(-0.3, 0.3))
	for x: float in [-10.0, -8.2, -6.4, -4.8, 5.0, 6.8, 8.6, 10.4]:
		_prop("seca%d" % rng.randi_range(0, 1), x, -5.4 - rng.randf())
	_prop("ossada0", -2.6, 2.4)
	_prop("ossada2", 3.2, 1.8)
	for x: float in [-2.5, 2.5]:
		_prop("braseiro", x, -2.0)
		_light(x, -1.8, Color(0.45, 1.0, 0.4), 4.5, 1.15)
	_light(FRONT.x, FRONT.y, Color(1.0, 0.85, 0.6), 3.2, 1.35)


func _prop(sprite: String, x: float, z: float, tint := Color.WHITE) -> void:
	_world._add_prop({"s": sprite, "x": ORIGIN.x + x, "z": z}).modulate = tint


func _light(x: float, z: float, color: Color, radius: float, energy: float) -> void:
	_world.add_light(ORIGIN + Vector3(x, 0.9, z), color, radius, energy)


func _build_heroes() -> void:
	for id: String in HEROES:
		var set_id: String = HEROES[id][0]
		var kind: String = HEROES[id][1]
		var home: Vector2 = HEROES[id][2]
		var node := Node2D.new()
		node.position = Iso.to_screen(ORIGIN + Vector3(home.x, 0, home.y)).round()
		var shadow := Sprite2D.new()
		shadow.texture = Iso.spot(30, 12, Color(0, 0, 0, 0.6), 3)
		node.add_child(shadow)
		var ring := _ring()
		node.add_child(ring)
		var hero := HeroSprite.new(true)
		hero.set_class(id)
		for layer in ["elmo", "peitoral", "luvas", "calcas", "botas"]:
			hero.wear(layer, set_id)
		hero.wear("arma", set_id, kind)
		if id == "ladino":
			hero.wear("arma2", set_id, kind)
		hero.modulate = DIM
		node.add_child(hero)
		_world.stage.add_child(node)
		_cast[id] = {"hero": hero, "node": node, "ring": ring, "home": home, "at": home, "anim": "idle", "time": 0.0}


## O circulo dourado nos pes do escolhido.
func _ring() -> Node2D:
	var ring := Node2D.new()
	ring.material = Iso.additive()
	ring.visible = false
	ring.draw.connect(func():
		var points := PackedVector2Array()
		for i in 32:
			points.append(Vector2(cos(TAU * i / 32.0) * 20.0, sin(TAU * i / 32.0) * 11.0))
		ring.draw_colored_polygon(points, Color(1.0, 0.7, 0.25, 0.13))
		points.append(points[0])
		ring.draw_polyline(points, Color(1.0, 0.75, 0.3, 0.95), 1.0))
	return ring


# ------------------------------------------------------------------ interface

func _build_hud() -> void:
	_shade(Control.PRESET_TOP_WIDE, 170.0, 0.88, 0.0)
	_shade(Control.PRESET_BOTTOM_WIDE, 220.0, 0.0, 0.92)

	var heading := Label.new()
	heading.text = "Escolha seu personagem"
	heading.position = Vector2(60, 36)
	TitleScreen._style_text(heading, 38, TitleScreen.GOLD, 8)
	add_child(heading)

	var x := 250.0
	for id: String in HEROES:
		var tab := ClassMedallion.new(id)
		tab.pressed.connect(select.bind(id))
		tab.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		tab.offset_left = x
		tab.offset_right = x + ClassMedallion.SIZE.x
		tab.offset_top = -ClassMedallion.SIZE.y - 6.0
		tab.offset_bottom = -6.0
		add_child(tab)
		_tabs[id] = tab
		x += 180.0
	var back := TitleScreen._button(self, "Voltar", func(): closed.emit(), 20, 46)
	back.custom_minimum_size = Vector2(150, 46)
	back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	back.offset_left = 40
	back.offset_right = 190
	back.offset_top = -94
	back.offset_bottom = -48

	var panel := PanelContainer.new()
	var box := TitleScreen._box(Color(0.06, 0.045, 0.04, 0.9), TitleScreen.BRONZE)
	box.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", box)
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -510
	panel.offset_right = -40
	panel.offset_top = 50
	panel.offset_bottom = -50
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(_title, 46, TitleScreen.GOLD, 8)
	column.add_child(_title)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(_about, 18, TitleScreen.PARCHMENT, 5)
	column.add_child(_about)
	column.add_child(HSeparator.new())
	var caption := Label.new()
	caption.text = "Habilidades"
	TitleScreen._style_text(caption, 22, TitleScreen.GOLD, 5)
	column.add_child(caption)
	_list.add_theme_constant_override("separation", 10)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_list)
	var note := Label.new()
	note.text = "Começa com as duas primeiras. As outras vêm subindo de nível."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	TitleScreen._style_text(note, 14, Color(0.72, 0.66, 0.54), 4)
	column.add_child(note)
	_create = TitleScreen._button(column, "", _confirm, 27, 62)


func _fill_skills(id: String) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for entry: Array in SHOWN[id]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_list.add_child(row)
		var icon := TextureRect.new()
		icon.texture = Skills.icon(entry[0])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(54, 54)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(text)
		var title := Label.new()
		title.text = Skills.INFO[entry[0]].name
		TitleScreen._style_text(title, 19, TitleScreen.GOLD if entry[0] in Skills.START[id] else TitleScreen.PARCHMENT, 5)
		text.add_child(title)
		var about := Label.new()
		about.text = entry[1]
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TitleScreen._style_text(about, 15, Color(0.82, 0.76, 0.64), 4)
		text.add_child(about)


## Faixa escura em cima ou embaixo, para o texto ler bem.
func _shade(preset: Control.LayoutPreset, height: float, top_alpha: float, bottom_alpha: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, top_alpha))
	gradient.set_color(1, Color(0, 0, 0, bottom_alpha))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(preset)
	if preset == Control.PRESET_TOP_WIDE:
		rect.offset_bottom = height
	else:
		rect.offset_top = -height
	add_child(rect)
