extends PanelContainer
## O quadro do grupo no canto da tela: quem esta nele e o que o grupo muda nos monstros.
## Os cliques atravessam o quadro (so os botoes pegam), para nao atrapalhar quem anda por baixo.

const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const FRIEND := Color(0.55, 1.0, 0.6)
const FADED := Color(0.62, 0.57, 0.48)
const LIFE := Color(1.0, 0.46, 0.38)
const WIDTH := 300.0
const LIFE_ICON := preload("res://assets/ui/icones/frasco_vida.png")
const LOOT_ICON := preload("res://assets/ui/icones/ouro.png")

var _box: VBoxContainer


## `follow` recebe o lugar do companheiro (botao "Ir ate").
func build(follow: Callable) -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _skin(Color(0.055, 0.04, 0.035, 0.9), Color(0.55, 0.4, 0.22), 2, 10))
	_box = _column(self, 6)

	var head := _row(_box, 8)
	var title := _text(head, "GRUPO", 18, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(head, "%d/%d" % [Net.party.members.size(), Net.PARTY_MAX], 15, PARCHMENT)

	for id: int in Net.party.members:
		var who: Dictionary = Net.roster.get(id, {})
		if not who.is_empty():
			_member(id, who, follow)

	_bonus()

	var out := OnlineHud.button("Sair do grupo", Net.leave_party, 13)
	out.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(out)


func _member(id: int, who: Dictionary, follow: Callable) -> void:
	var mine := id == Net.my_id()
	var line := _row(_box, 8)
	_picture(line, load("res://assets/ui/classes/%s.png" % who["class"]), 38)
	var info := _column(line, 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _text(info, ("★ " if id == Net.party.leader else "") + str(who.name), 15, PARCHMENT if mine else FRIEND)
	name_label.clip_text = true
	var where: String = "" if who.area == "" else Campaign.name_of(who.area)
	var place := _text(info, "Nv %d  ·  %s" % [who.level, where], 12, FADED)
	place.clip_text = true
	if not mine and who.area != "vila" and who.area != "" and Net.area == "vila":
		var go := OnlineHud.button("Ir até", follow.bind(who.area), 13)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(go)


## O bonus de agora (quem esta junto neste mapa) e a tabela de 2, 3 e 4 jogadores.
func _bonus() -> void:
	var together := 1
	if Net.area != "vila" and Net.area != "":
		for id: int in Net.party.members:
			if id != Net.my_id() and Net.roster.get(id, {}).get("area", "") == Net.area:
				together += 1

	_box.add_child(HSeparator.new())
	_text(_box, "BÔNUS DO MAPA" if together == 1 else "BÔNUS ATIVO  ·  %d juntos" % together, 14, FADED if together == 1 else FRIEND)
	var tiles := _row(_box, 6)
	_tile(tiles, LIFE_ICON, _more(Progress.party_life(together)), "vida dos monstros", LIFE if together > 1 else FADED)
	_tile(tiles, LOOT_ICON, _more(Progress.party_loot(together)), "drop dos monstros", GOLD if together > 1 else FADED)

	var table := GridContainer.new()
	table.columns = Net.PARTY_MAX
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_theme_constant_override("h_separation", 3)
	table.add_theme_constant_override("v_separation", 2)
	_box.add_child(table)
	_cell(table, "Juntos", FADED, false)
	for n in range(2, Net.PARTY_MAX + 1):
		_cell(table, str(n), PARCHMENT, n == together)
	_cell(table, "Vida", LIFE, false)
	for n in range(2, Net.PARTY_MAX + 1):
		_cell(table, _more(Progress.party_life(n)), LIFE, n == together)
	_cell(table, "Drop", GOLD, false)
	for n in range(2, Net.PARTY_MAX + 1):
		_cell(table, _more(Progress.party_loot(n)), GOLD, n == together)

	var note := _text(_box, "O drop do chefe não muda", 11, FADED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if together == 1:
		var hint := _text(_box, "Entrem no mesmo mapa para ativar", 12, FADED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _more(factor: float) -> String:
	return "+%d%%" % roundi((factor - 1.0) * 100.0)


func _tile(to: Control, icon: Texture2D, value: String, caption: String, color: Color) -> void:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _skin(Color(color, 0.14), Color(color, 0.75), 1, 5))
	to.add_child(tile)
	var inside := _column(tile, 0)
	var top := _row(inside, 5)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	_picture(top, icon, 26)
	_text(top, value, 21, color)
	var label := _text(inside, caption, 11, PARCHMENT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Uma casa da tabela; a coluna de quantos estao juntos agora fica acesa.
func _cell(to: Control, content: String, color: Color, lit: bool) -> void:
	var label := _text(to, content, 13, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _skin(Color(0.35, 0.8, 0.4, 0.3) if lit else Color(1, 1, 1, 0.04), Color(0.55, 1.0, 0.6), 1 if lit else 0, 2)
	label.add_theme_stylebox_override("normal", back)


func _picture(to: Control, texture: Texture2D, side: float) -> void:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.custom_minimum_size = Vector2(side, side)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	to.add_child(picture)


func _skin(back: Color, edge: Color, border: int, margin: int) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = back
	skin.border_color = edge
	skin.set_border_width_all(border)
	skin.set_corner_radius_all(3)
	skin.set_content_margin_all(margin)
	return skin


func _row(to: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	to.add_child(row)
	return row


func _column(to: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	to.add_child(column)
	return column


func _text(to: Control, content: String, size_px: int, color: Color) -> Label:
	var label := OnlineHud.text(content, size_px, color)
	to.add_child(label)
	return label
