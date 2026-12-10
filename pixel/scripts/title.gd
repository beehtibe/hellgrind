class_name TitleScreen
extends Control
## Tela de inicio (provisoria): "Jogar Online", "Jogar sozinho" e "Configuracoes".

const GAME := "res://scenes/main.tscn"
const CharacterSelect := preload("res://scripts/character_select.gd")
const SettingsWindow := preload("res://scripts/settings_window.gd")
const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const GREEN := Color(0.45, 0.95, 0.42)
const RED := Color(0.95, 0.4, 0.32)
const ASK_EVERY := 2.0          # de quanto em quanto tempo pergunta aos servidores se estao ligados
const GIVE_UP := 3.5            # sem resposta nesse tempo = desligado
const KNOCK_EVERY := 6.0        # sem a porta da consulta, bate na porta do jogo de quanto em quanto tempo
const KNOCK_WAIT := 3.0
const LEFT := 110.0
const WIDTH := 400.0

## "Trocar de personagem" no menu do Esc: "sozinho" ou "online" abre direto a lista; "" abre o menu inicial.
static var return_to := ""

var main_page := VBoxContainer.new()
var online_page := VBoxContainer.new()
var _name_box := LineEdit.new()
var _server := ""                  # nome do servidor escolhido ("Mascote"); o endereco fica escondido
var _server_row := VBoxContainer.new()
var game_port := Net.PORT          # portas consultadas (o teste troca para nao bater no servidor de verdade)
var status_port := Net.STATUS_PORT
var _probes := {}                  # endereco -> {"udp", "sent", "first", "reply", "ping"}
var _ask_in := 0.0
var _shown := ""                   # o que os cartoes mostram, para so remontar quando mudar
var _connect: Button
var class_page: ClassSelect    # so existe enquanto a escolha de classe esta aberta
var character_page: CharacterSelect    # so existe enquanto a lista de personagens esta aberta
var play: Button
var settings: Button
var options_window := SettingsWindow.new()
var _note: Label
var _shade := Control.new()
var _starting := false


func _ready() -> void:
	Assets.start()          # as artes ja vao carregando enquanto se escolhe o personagem
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = load("res://assets/ui/titulo.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(_draw_shade)
	add_child(_shade)
	_build_motes()
	_label("HELLGRIND", 76, GOLD, 150.0, 14)
	_label("P I X E L", 24, PARCHMENT, 248.0, 6)

	for page in [main_page, online_page]:
		page.position = Vector2(LEFT, 360)
		page.custom_minimum_size = Vector2(WIDTH, 0)
		page.add_theme_constant_override("separation", 16)
		add_child(page)
	play = _button(main_page, "Jogar Online", func(): _show_online(true), 28, 68)
	_button(main_page, "Jogar sozinho", _play, 28, 68)
	settings = _button(main_page, "Configurações", options_window.open, 28, 68)
	_button(main_page, "Sair do jogo", func(): get_tree().quit(), 28, 68)
	_note = Label.new()
	_note.text = "Online ou sozinho, o personagem fica salvo neste computador."
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(WIDTH, 0)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_text(_note, 15, Color(0.72, 0.66, 0.54), 5)
	main_page.add_child(_note)

	_build_online()
	add_child(options_window)
	Options.apply_volume()
	if Options.chosen("tela_cheia"):
		Options.apply_fullscreen(Options.read("tela_cheia"))
	_show_main()
	if return_to == "sozinho":
		_show_slots(true)
	elif return_to == "online":
		_show_online(true)
		_join()          # reconecta com o mesmo nome e servidor; a lista abre ao conectar
	return_to = ""


func _show_main() -> void:
	online_page.visible = false
	_show_classes(false)
	main_page.visible = true


## A escolha de classe e uma cena propria, montada na hora e desfeita ao sair.
func _show_classes(open: bool) -> void:
	if class_page != null:
		class_page.queue_free()
		class_page = null
	if not open:
		return
	main_page.visible = false
	class_page = ClassSelect.new()
	class_page.chosen.connect(_choose)
	class_page.closed.connect(_show_slots.bind(true))
	add_child(class_page)


## A lista de personagens (quatro vagas) tambem e uma cena propria (character_select.gd).
func _show_slots(open: bool) -> void:
	if character_page != null:
		character_page.queue_free()
		character_page = null
	_show_classes(false)
	main_page.visible = not open
	online_page.visible = false
	if not open:
		return
	character_page = CharacterSelect.new()
	character_page.chosen.connect(_pick_slot)
	character_page.closed.connect(_leave_slots)
	add_child(character_page)


## Voltar da lista para o menu inicial desfaz a conexao.
func _leave_slots() -> void:
	Net.leave()
	_show_slots(false)


## Uma vaga cheia entra no jogo, uma vazia pede a classe.
func _pick_slot(number: int, filled: bool) -> void:
	SaveGame.use_slot(number)
	if filled:
		_start()
		return
	_show_slots(false)
	_show_classes(true)


## Abre a lista de personagens (quatro vagas).
func _play() -> void:
	_show_slots(true)


# --------------------------------------------------------------------- online

func _build_online() -> void:
	var title := Label.new()
	title.text = "Seu nome"
	_style_text(title, 16, PARCHMENT, 5)
	online_page.add_child(title)
	_name_box.text = Options.read("nome")
	_name_box.max_length = 16
	_name_box.custom_minimum_size = Vector2(WIDTH, 44)
	_name_box.add_theme_font_size_override("font_size", 20)
	_name_box.text_submitted.connect(func(_text): _join())
	online_page.add_child(_name_box)
	var pick := Label.new()
	pick.text = "Escolha o servidor"
	_style_text(pick, 16, PARCHMENT, 5)
	online_page.add_child(pick)
	_server_row.add_theme_constant_override("separation", 8)
	online_page.add_child(_server_row)
	_server = Options.read("servidor")
	_fill_servers()
	_fetch_servers()
	_connect = _button(online_page, "Conectar", _join, 24, 60)
	_button(online_page, "Voltar", func():
		Net.leave()
		_show_main(), 21, 52)
	Net.connected.connect(_on_connected)
	Net.failed.connect(_on_failed)
	Net.dropped.connect(_on_failed.bind("Conexão perdida"))


## Um cartao por servidor: nome em verde, se esta ligado, quantos jogam e o ping. O endereco nunca aparece.
func _fill_servers(force := true) -> void:
	var list := ServerList.servers()
	var open := list.filter(func(entry): return not entry.get("trancado", false))
	if not open.is_empty() and not open.any(func(entry): return entry.nome == _server):
		_server = open[0].nome
	var cards := []
	for entry: Dictionary in list:
		cards.append([entry, _state_of(entry)])
	var key := str(cards) + _server
	if not force and key == _shown:
		return
	_shown = key
	for old in _server_row.get_children():
		old.queue_free()
	for card in cards:
		_server_card(card[0], card[1])
	if _connect != null and not _connect.disabled:
		_connect.text = "Conectar ao %s" % _server if _server != "" else "Nenhum servidor aberto"


## {"state": "trancado"/"consultando"/"online"/"offline"/"versao", "players", "max", "ping", "here"}
func _state_of(entry: Dictionary) -> Dictionary:
	if entry.get("trancado", false):
		return {"state": "trancado"}
	var local: Dictionary = _probes.get("127.0.0.1", {})
	if local.get("reply", {}).get("nome", "") == entry.nome:
		return _reply_state(local, true)
	var address: String = entry.get("endereco", "")
	if address == "":
		return {"state": "offline", "no_address": true} if local.get("first", -1.0) >= 0.0 and _late(local) else {"state": "consultando"}
	var probe: Dictionary = _probes.get(address, {})
	if probe.get("reply", {}).is_empty():
		# Sem resposta na porta da consulta (7778 fechada no roteador): confirma pela porta do jogo.
		var now := Time.get_ticks_msec() / 1000.0
		if now - float(probe.get("alive", -100.0)) < KNOCK_EVERY * 2.5:
			return {"state": "online", "players": -1, "ping": int(probe.get("knock_ping", 0)), "here": false}
		if probe.get("knocks", 0) >= 1 and _late(probe):
			return {"state": "offline"}
		return {"state": "consultando"}
	return _reply_state(probe, false)


func _reply_state(probe: Dictionary, here: bool) -> Dictionary:
	var reply: Dictionary = probe.reply
	if int(reply.get("versao", 0)) != Net.VERSION:
		return {"state": "versao", "here": here}
	return {"state": "online", "players": int(reply.get("jogadores", 0)), "max": int(reply.get("max", 0)), "here": here,
			"ping": int(probe.get("ping", 0))}


## A porta da consulta nao respondeu: abre e fecha uma conexao na porta do jogo so para ver se o servidor atende.
## (O servidor ignora quem entra e sai sem se apresentar.)
func _knock(probe: Dictionary, now: float) -> void:
	if probe.get("local", false) or not probe.reply.is_empty() or now - float(probe.first) < 1.0:
		return
	var knock = probe.get("knock")
	if knock == null:
		if now - float(probe.get("knocked", -100.0)) < KNOCK_EVERY:
			return
		var host := ENetConnection.new()
		if host.create_host(1) != OK:
			return
		host.compress(ENetConnection.COMPRESS_RANGE_CODER)      # igual ao servidor, senao a resposta nao e entendida
		var port: int = probe.address.get_slice(":", 1).to_int() if probe.address.contains(":") else game_port
		var peer := host.connect_to_host(probe.address.get_slice(":", 0), port)
		if peer == null:
			host.destroy()
			return
		probe.knock = {"host": host, "peer": peer, "start": now}
		probe.knocked = now
		return
	var event: Array = knock.host.service(0)
	if event[0] == ENetConnection.EVENT_CONNECT:
		probe.alive = now
		probe.knock_ping = int((now - float(knock.start)) * 1000.0)
	elif event[0] != ENetConnection.EVENT_DISCONNECT and now - float(knock.start) < KNOCK_WAIT:
		return
	if event[0] == ENetConnection.EVENT_CONNECT:
		knock.peer.peer_disconnect_now()
		knock.host.flush()
	knock.host.destroy()
	probe.erase("knock")
	probe.knocks = int(probe.get("knocks", 0)) + 1


func _late(probe: Dictionary) -> bool:
	return probe.get("reply", {}).is_empty() and probe.get("first", -1.0) >= 0.0 \
			and Time.get_ticks_msec() / 1000.0 - float(probe.first) > GIVE_UP


func _server_card(entry: Dictionary, info: Dictionary) -> void:
	var server_name: String = entry.nome
	var locked: bool = info.state == "trancado"
	var chosen := server_name == _server and not locked
	var card := Button.new()
	card.custom_minimum_size = Vector2(WIDTH, 72)
	card.focus_mode = Control.FOCUS_NONE
	card.disabled = locked
	card.mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND
	var edge := GREEN if chosen else BRONZE
	card.add_theme_stylebox_override("normal", _box(Color(0.06, 0.16, 0.07, 0.95) if chosen else Color(0.075, 0.055, 0.045, 0.92), edge))
	card.add_theme_stylebox_override("hover", _box(Color(0.09, 0.2, 0.08, 0.97), GREEN))
	card.add_theme_stylebox_override("pressed", _box(Color(0.06, 0.16, 0.07, 0.98), GREEN))
	card.add_theme_stylebox_override("disabled", _box(Color(0.04, 0.035, 0.035, 0.85), Color(0.3, 0.27, 0.25)))
	card.pressed.connect(func():
		_server = server_name
		_fill_servers())
	_server_row.add_child(card)

	var color: Color = {"online": GREEN, "offline": RED, "versao": GOLD, "mudo": GOLD, "trancado": Color(0.45, 0.42, 0.4)}.get(info.state, Color(0.7, 0.66, 0.6))
	var light := Control.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.position = Vector2(22, 26)
	light.draw.connect(func():
		light.draw_circle(Vector2.ZERO, 8.0, Color(color, 0.25))
		light.draw_circle(Vector2.ZERO, 5.0, color))
	card.add_child(light)

	var title := Label.new()
	title.text = server_name
	_style_text(title, 22, Color(0.5, 0.48, 0.45) if locked else GREEN, 5)
	title.position = Vector2(40, 6)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title)

	var detail := Label.new()
	var about: String = entry.get("descricao", "")
	match info.state:
		"online":
			var where: String = "neste computador" if info.here else "%d ms" % info.ping
			detail.text = "Ligado  ·  " + where if info.players < 0 else "%d de %d jogando  ·  %s" % [info.players, info.max, where]
		"offline":
			detail.text = "Ainda sem endereço publicado" if info.get("no_address", false) \
					else "Desligado agora" + ("  ·  " + about if about != "" else "")
		"versao":
			detail.text = "Versão diferente: atualize o jogo pelo lançador"
		"mudo":
			detail.text = "Não respondeu à consulta  ·  tente conectar"
		"trancado":
			detail.text = about if about != "" else "Em breve"
		_:
			detail.text = "Consultando..."
	_style_text(detail, 14, Color(0.5, 0.47, 0.44) if locked else Color(0.8, 0.75, 0.64), 4)
	detail.position = Vector2(40, 40)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(detail)

	var tag := Label.new()
	tag.text = {"online": "ONLINE", "offline": "OFFLINE", "versao": "ONLINE", "mudo": "SEM STATUS", "trancado": "TRANCADO"}.get(info.state, "...")
	_style_text(tag, 14, color, 4)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.position = Vector2(WIDTH - 130, 8)
	tag.size = Vector2(114, 20)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tag)


## Pergunta a cada servidor (e a este computador) se esta ligado; a resposta chega em _process.
func _ask_servers() -> void:
	var targets := ["127.0.0.1"]
	for entry in ServerList.servers():
		var address: String = entry.get("endereco", "")
		if not entry.get("trancado", false) and address != "" and not targets.has(address):
			targets.append(address)
	var now := Time.get_ticks_msec() / 1000.0
	for address: String in targets:
		if not _probes.has(address):
			var udp := PacketPeerUDP.new()
			udp.set_dest_address(address.get_slice(":", 0), status_port)
			_probes[address] = {"udp": udp, "first": now, "reply": {}, "sent": now, "address": address, "local": address == "127.0.0.1"}
		var probe: Dictionary = _probes[address]
		probe.sent = now
		probe.udp.put_packet(Net.STATUS_ASK.to_utf8_buffer())


func _process(delta: float) -> void:
	if not online_page.visible:
		return
	_ask_in -= delta
	if _ask_in <= 0.0:
		_ask_in = ASK_EVERY
		_ask_servers()
	var now := Time.get_ticks_msec() / 1000.0
	for probe: Dictionary in _probes.values():
		while probe.udp.get_available_packet_count() > 0:
			var reply = JSON.parse_string(probe.udp.get_packet().get_string_from_utf8())
			if reply is Dictionary:
				probe.reply = reply
				probe.ping = int((now - float(probe.sent)) * 1000.0)
				probe.seen = now
		if not probe.reply.is_empty() and now - float(probe.get("seen", now)) > GIVE_UP + ASK_EVERY:
			probe.reply = {}          # parou de responder: desligou
			probe.first = now - GIVE_UP - 0.01
		_knock(probe, now)
	_fill_servers(false)


## Busca no GitHub a lista mais nova (o endereco do Mascote muda de vez em quando).
func _fetch_servers() -> void:
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			ServerList.take_remote(body.get_string_from_utf8())
			_fill_servers()
		http.queue_free())
	if http.request(ServerList.REMOTE) != OK:
		http.queue_free()


func _show_online(open: bool) -> void:
	_show_main()
	main_page.visible = not open
	online_page.visible = open
	_connect.disabled = false
	_shown = ""
	_ask_in = 0.0
	_fill_servers()


func _join() -> void:
	if _connect.disabled:
		return
	if _name_box.text.strip_edges() == "":
		_connect.text = "Escreva um nome primeiro"
		return
	Options.write("nome", _name_box.text.strip_edges())
	Options.write("servidor", _server)
	if _server == "":
		return
	var entry := {}
	for each in ServerList.servers():
		if each.nome == _server:
			entry = each
	var address := ServerList.address_of(_server, _state_of(entry).get("here", false))
	if address == "":
		_connect.text = "O %s está desligado agora" % _server
		return
	_connect.text = "Conectando..."
	_connect.disabled = true
	Net.join(address, _name_box.text)


func _on_connected() -> void:
	_show_slots(true)


func _on_failed(reason: String) -> void:
	_show_slots(false)
	_show_online(true)
	_connect.text = reason


func _choose(id: String) -> void:
	Hero.next_class = id
	_start()


func _start() -> void:
	if _starting:
		return
	_starting = true
	# A pintura do destino cobre a tela; a partida e montada atras dela (online todos chegam pela vila).
	var loading := LoadingScreen.new()
	add_child(loading)
	loading.start("vila" if Net.online() else SaveGame.place_id(), func(): get_tree().change_scene_to_file(GAME))


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE and class_page != null:
		_show_slots(true)
	elif event.physical_keycode == KEY_ESCAPE and character_page != null:
		if not character_page.cancel():
			_leave_slots()
	elif event.physical_keycode == KEY_ESCAPE and online_page.visible:
		Net.leave()
		_show_main()
	elif event.physical_keycode == KEY_F11:
		Options.write("tela_cheia", not Options.fullscreen())
		Options.apply_fullscreen(Options.read("tela_cheia"))


# --------------------------------------------------------------------- visual

## Escurece o lado esquerdo, onde ficam os botoes.
func _draw_shade() -> void:
	var view := _shade.size
	var dark := Color(0.01, 0.008, 0.02, 0.82)
	var clear := Color(dark, 0.0)
	_shade.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(view.x * 0.58, 0), Vector2(view.x * 0.58, view.y), Vector2(0, view.y)]),
			PackedColorArray([dark, clear, clear, dark]))


## Fagulhas verdes dos braseiros subindo pela tela.
func _build_motes() -> void:
	var motes := CPUParticles2D.new()
	motes.position = Vector2(800, 930)
	motes.amount = 70
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(900, 20)
	motes.direction = Vector2(0, -1)
	motes.spread = 25.0
	motes.gravity = Vector2.ZERO
	motes.initial_velocity_min = 30.0
	motes.initial_velocity_max = 95.0
	motes.scale_amount_min = 2.0
	motes.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 1.0, 0.45, 0.75))
	ramp.set_color(1, Color(0.2, 0.8, 0.3, 0.0))
	motes.color_ramp = ramp
	motes.material = Iso.additive()
	add_child(motes)


static func _style_text(label: Label, size_px: int, color: Color, outline: int) -> void:
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	label.add_theme_constant_override("outline_size", outline)


func _label(text: String, size_px: int, color: Color, top: float, outline: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(LEFT, top)
	label.custom_minimum_size = Vector2(WIDTH, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_text(label, size_px, color, outline)
	add_child(label)


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = 10
	return box


static func _button(page: Control, text: String, pressed: Callable, size_px: int, height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(WIDTH, height)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", size_px)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_hover_pressed_color", GOLD)
	button.add_theme_color_override("font_outline_color", Color.BLACK)
	button.add_theme_constant_override("outline_size", 5)
	button.add_theme_stylebox_override("normal", _box(Color(0.075, 0.055, 0.045, 0.92), BRONZE))
	button.add_theme_stylebox_override("hover", _box(Color(0.3, 0.17, 0.07, 0.96), GOLD))
	button.add_theme_stylebox_override("pressed", _box(Color(0.19, 0.11, 0.05, 0.98), GOLD))
	button.pressed.connect(pressed)
	page.add_child(button)
	return button
