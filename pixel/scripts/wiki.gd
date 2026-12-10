class_name Wiki
extends Control
## Wiki de itens (tecla W): o que cada unico e conjunto faz, para que classe e habilidade serve,
## e de que chefe cai, com a chance. O jogo para enquanto ela esta aberta.
## Tudo sai de Items, Campaign e Progress: item ou DG nova aparece aqui sozinha.

const SIZE := Vector2(1180, 760)
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const FADED := Color(0.66, 0.58, 0.46)
const BLUE := Color(0.62, 0.78, 1.0)
const GREEN := Color(0.45, 0.9, 0.45)
const KIND_NAMES := {"elmo": "Elmo", "peitoral": "Peitoral", "luvas": "Luvas", "calcas": "Calças", "botas": "Botas",
		"arma": "Espada", "machado": "Machado", "martelo": "Martelo", "maca": "Maça", "adaga": "Adaga", "arco": "Arco",
		"cajado": "Cajado", "anel": "Anel", "sinete": "Sinete", "amuleto": "Amuleto"}

var _hero: Hero
var _journey: Journey
var _sets := false                  # aba: false = unicos, true = conjuntos
var _class := ""                    # "" = todas
var _skill := ""                    # "" = qualquer
var _picked := ""                   # nome do item aberto
var _page: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open(hero: Hero, journey: Journey) -> void:
	_hero = hero
	_journey = journey
	_class = hero.class_id
	_skill = ""
	_picked = ""
	visible = true
	get_tree().paused = not Net.online()
	_build()


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_W]:
		close()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.7))


# ---------------------------------------------------------------------- dados

## {"name", "kind", "mods", "powers", "flavor", "set", "index"}
func _entries() -> Array:
	var found := []
	if _sets:
		for set_id in Items.SETS:
			var info: Dictionary = Items.SETS[set_id]
			for kind in info.pieces:
				found.append({"name": info.pieces[kind][0], "kind": kind, "mods": info.pieces[kind][1], "powers": {},
						"flavor": "", "set": set_id, "index": -1, "boss": ""})
	else:
		for i in Items.UNIQUES.size():
			if not Items.unique_ready(i):
				continue
			var info: Array = Items.UNIQUES[i]
			found.append({"name": info[0], "kind": info[1], "mods": info[3], "powers": info[5],
					"flavor": info[4], "set": "", "index": i, "boss": info[7]})
	return found


## Habilidades que um item muda (o comeco do nome do poder e o id da habilidade).
func _skills_of(entry: Dictionary) -> Array:
	var ids := []
	for power in entry.powers:
		var id := Items.power_skill(power)
		if not ids.has(id):
			ids.append(id)
	return ids


func _class_of_skill(skill: String) -> String:
	for class_id in Skills.CLASSES:
		for tree in Skills.CLASSES[class_id]:
			if skill in tree.skills:
				return class_id
	return ""


func _fits_class(entry: Dictionary) -> bool:
	if _class == "":
		return true
	var skills := _skills_of(entry)
	if not skills.is_empty():
		return _class_of_skill(skills[0]) == _class
	var only: String = Items.SETS[entry.set].get("class", "") if entry.set != "" else ""
	if only == "":
		only = Items.WEAPON_CLASS.get(entry.kind, _class)
	return only == _class


func _shown() -> Array:
	var found := _entries().filter(func(e): return _fits_class(e) and (_skill == "" or _skill in _skills_of(e)))
	return found


## Chance de o item `entry` cair numa corrida completa (chefe + bau) da DG `dg`.
## `any` = chance de vir qualquer item da mesma raridade.
func _run_chance(dg: String, entry: Dictionary, any := false) -> float:
	var level: int = Campaign.AREAS[dg].level
	var quality := "conjunto" if entry.set != "" else "unico"
	var share := 1.0
	if not any:
		share = 1.0 / maxi(Items.uniques_of(dg).size(), 1)
		if entry.set != "":
			share = 1.0 / (Items.SETS.size() * Items.SETS[entry.set].pieces.size())
	var luck := 1.0 + _hero.find_bonus() / 100.0
	if entry.set == "":
		luck *= Progress.BOSS_UNIQUE
	# O chefe fica no fundo da DG: +1 de profundidade, +1 por ser grande e +1 por estar dentro.
	var boss := minf(Progress.quality_chance(quality, level + 3 + Progress.BOSS_BONUS) * luck, 1.0) * share
	var chest := minf(Progress.quality_chance(quality, level + Progress.CHEST_BONUS) * luck, 1.0) * share
	var extra := (Progress.CHEST_SET if entry.set != "" else Progress.CHEST_UNIQUE) * share
	return 1.0 - pow(1.0 - boss, Progress.BOSS_ITEMS) * pow(1.0 - chest, Progress.CHEST_ITEMS) * (1.0 - extra)


func _percent(chance: float) -> String:
	return ("%.2f%%" if chance < 0.1 else "%.1f%%") % (chance * 100.0)


func _mod_line(texts: Dictionary, id: String, value: int) -> String:
	var text: String = texts[id]
	return text % value if "%d" in text else text.replace("%%", "%")


# ----------------------------------------------------------------------- tela

func _build() -> void:
	queue_redraw()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	var view := get_viewport_rect().size
	var wide := Vector2(minf(SIZE.x, view.x - 20.0), minf(SIZE.y, view.y - 20.0))
	panel.position = ((view - wide) * 0.5).floor()
	panel.size = wide
	var box := _box(Color(0.055, 0.042, 0.038, 0.99), BRONZE)
	box.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	panel.add_child(_page)

	var top := _row(_page)
	var title := _text(top, "WIKI DE ITENS", 24, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "Únicos", not _sets, func(): _choose(false, _class, ""))
	_button(top, "Conjuntos", _sets, func(): _choose(true, _class, ""))
	_button(top, "Fechar (Esc)", false, close)

	var classes := _row(_page)
	_text(classes, "Classe:", 15, FADED)
	for class_id in Skills.CLASS_NAMES:
		_button(classes, Skills.CLASS_NAMES[class_id], _class == class_id, func(): _choose(_sets, class_id, ""))
	_button(classes, "Todas", _class == "", func(): _choose(_sets, "", ""))

	if _class != "" and not _sets:
		_build_skills()

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(body)
	var list := _column(body, 360.0)
	var detail := _column(body, 0.0)

	var shown := _shown()
	if shown.is_empty():
		_wrapped(detail, "Ainda não existe item que mude essa habilidade.", 16, FADED)
		return
	if not shown.any(func(e): return e.name == _picked):
		_picked = shown[0].name
	for entry in shown:
		var kind_text: String = KIND_NAMES[entry.kind]
		var changed := _skills_of(entry).map(func(id): return Skills.INFO[id].name)
		if not changed.is_empty():
			kind_text += " · " + ", ".join(changed)
		if entry.boss != "":
			kind_text += " · " + Campaign.AREAS[entry.boss].boss[1]
		var button := _button(list, "%s\n%s" % [entry.name, kind_text], entry.name == _picked, func():
			_picked = entry.name
			_build())
		button.icon = Items.icon(_sample(entry))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 40)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.add_theme_color_override("font_color", _color(entry))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.custom_minimum_size = Vector2(0, 52)
		if entry.name == _picked:
			_build_detail(detail, entry)


## As habilidades ativas da classe: clicar mostra os itens que mudam aquela.
func _build_skills() -> void:
	var chips := HFlowContainer.new()
	_page.add_child(chips)
	_button(chips, "Qualquer habilidade", _skill == "", func(): _choose(_sets, _class, ""))
	var items := _entries()
	for tree in Skills.CLASSES[_class]:
		for id in tree.skills:
			if Skills.INFO[id].kind != "ativa":
				continue
			var count := items.filter(func(e): return id in _skills_of(e)).size()
			var label: String = Skills.INFO[id].name + (" (%d)" % count if count > 0 else "")
			var button := _button(chips, label, _skill == id, func(): _choose(_sets, _class, id))
			button.icon = Skills.icon(id)
			button.add_theme_constant_override("icon_max_width", 24)
			if count == 0:
				button.modulate = Color(1, 1, 1, 0.5)


func _build_detail(into: VBoxContainer, entry: Dictionary) -> void:
	var sample := _sample(entry)
	var head := _row(into)
	var picture := TextureRect.new()
	picture.texture = Items.icon(sample)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Sempre o dobro exato do desenho: escala quebrada borra o pixel art.
	picture.custom_minimum_size = Vector2(110, picture.texture.get_height() * 2)
	head.add_child(picture)
	var names := VBoxContainer.new()
	head.add_child(names)
	_text(names, entry.name, 24, _color(entry))
	var kind_text: String = "%s · %s · requer nível %d" % [KIND_NAMES[entry.kind], sample.base, sample.req]
	if Items.TWO_HANDED.has(entry.kind):
		kind_text += " · duas mãos"
	_text(names, kind_text, 14, FADED)
	if entry.flavor != "":
		_text(names, "\"%s\"" % entry.flavor, 14, FADED)

	for power in entry.powers:
		_wrapped(into, Items.power_text(power, entry.powers[power]), 17, Items.QUALITIES.unico.color)
	for mod in entry.mods:
		_wrapped(into, _mod_line(Items.MOD_TEXT, mod, entry.mods[mod]), 15, BLUE)
	if entry.set != "":
		var info: Dictionary = Items.SETS[entry.set]
		_wrapped(into, "Conjunto %s" % info.name, 16, GREEN)
		for pieces in info.bonus:
			var parts := []
			for mod in info.bonus[pieces]:
				parts.append(_mod_line(Items.MOD_TEXT, mod, info.bonus[pieces][mod]))
			_wrapped(into, "%d peças: %s" % [pieces, ", ".join(parts)], 14, GREEN)

	into.add_child(HSeparator.new())
	_text(into, "ONDE DROPA", 18, GOLD)
	var dungeons := Campaign.AREAS.keys().filter(func(id): return Campaign.is_dg(id))
	dungeons.sort_custom(func(a, b): return Campaign.AREAS[a].level < Campaign.AREAS[b].level)
	if entry.set == "":
		# Unico do Ato 1: o chefe dele e o do mesmo elemento no Ato 2. Unico do Ato 2: so o dele.
		dungeons = dungeons.filter(func(id): return id == entry.boss or Campaign.AREAS[id].get("loot", id) == entry.boss)
		var aspect: Array = Campaign.ASPECTS[entry.boss]
		var bosses := dungeons.map(func(id): return Campaign.AREAS[id].boss[1])
		_wrapped(into, "Só %s %s este item (aspecto de %s)." % [" e ".join(bosses), "solta" if bosses.size() == 1 else "soltam", aspect[0]], 18, aspect[1])
		if Campaign.act_of(entry.boss) == 1:
			_wrapped(into, "No Ato 2 ele cai Ascendido: base e bônus %d%% maiores." % roundi((Items.ASCENDED - 1.0) * 100.0), 14, aspect[1])
	else:
		_wrapped(into, "Qualquer chefe pode soltar esta peça.", 15, PARCHMENT)
	_wrapped(into, "A chance é por vez que você mata o chefe e abre o baú, com a sua sorte atual (+%d%% de achar itens)." % _hero.find_bonus(), 14, PARCHMENT)

	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 22)
	table.add_theme_constant_override("v_separation", 3)
	into.add_child(table)
	for header in ["Chefe", "Masmorra (mapa)", "Este item", "Alguma peça" if entry.set != "" else "Algum único dele"]:
		_text(table, header, 13, FADED)
	for id in dungeons:
		var spec: Dictionary = Campaign.AREAS[id]
		var done: bool = _journey.bosses.has(id)
		_text(table, spec.boss[1] + ("  (derrotado)" if done else ""), 14, Campaign.ASPECTS[id][1])
		_text(table, "%s (%s) · nv %d" % [spec.name, Campaign.name_of(spec.map), Campaign.level_of(id)], 14, PARCHMENT)
		_text(table, _percent(_run_chance(id, entry)), 15, GOLD)
		_text(table, _percent(_run_chance(id, entry, true)), 14, FADED)

	_wrapped(into, "Para tentar de novo: Ctrl + botão direito na entrada da masmorra sorteia o lugar outra vez, com chefe e baú de volta.", 14, BLUE)
	if entry.set != "":
		_wrapped(into, "Monstros comuns e campeões também podem soltar, mas é bem mais raro.", 14, FADED)
	else:
		_wrapped(into, "Monstros comuns e campeões nunca soltam únicos.", 14, FADED)
		if entry.boss == "salao":
			_wrapped(into, "A missão A coroa caída dá um dos únicos do Rei Ossudo de presente.", 14, FADED)


func _choose(sets: bool, class_id: String, skill: String) -> void:
	_sets = sets
	_class = class_id
	_skill = skill
	_picked = ""
	_build.call_deferred()


# -------------------------------------------------------------------- pecinhas

## Um exemplar so para pegar o desenho, o nome da base e o nivel pedido.
func _sample(entry: Dictionary) -> Dictionary:
	return Items.make_set(entry.set, entry.kind) if entry.set != "" else Items.make_unique(entry.index)


func _color(entry: Dictionary) -> Color:
	return Items.QUALITIES["conjunto" if entry.set != "" else "unico"].color


func _row(into: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	into.add_child(row)
	return row


## Coluna com rolagem; largura 0 = ocupa o resto.
func _column(into: Control, width: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(width, 0)
	if width == 0.0:
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	return column


func _text(into: Control, text: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	into.add_child(label)
	return label


## Texto que quebra a linha na largura da coluna.
func _wrapped(into: Control, text: String, size_px: int, color: Color) -> Label:
	var label := _text(into, text, size_px, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(into: Control, text: String, lit: bool, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", GOLD if lit else PARCHMENT)
	button.add_theme_stylebox_override("normal", _box(Color(0.3, 0.18, 0.07) if lit else Color(0.1, 0.07, 0.05), GOLD if lit else BRONZE))
	button.add_theme_stylebox_override("hover", _box(Color(0.24, 0.15, 0.07), GOLD))
	button.add_theme_stylebox_override("pressed", _box(Color(0.3, 0.18, 0.07), GOLD))
	# O clique troca a tela inteira: espera o botao terminar de avisar.
	button.pressed.connect(pressed, CONNECT_DEFERRED)
	into.add_child(button)
	return button


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box
