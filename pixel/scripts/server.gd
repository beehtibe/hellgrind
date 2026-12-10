extends Control
## A janela do servidor (scenes/server.tscn, aberta pelo "Ligar Servidor.bat"). Fechar a janela desliga.
## Ao ligar, pede ao roteador (UPnP) para deixar os amigos de fora chegarem ate aqui, sem VPN.

var _log: PackedStringArray = []
var _label := Label.new()
var _router := Thread.new()          # a conversa com o roteador demora: nao pode travar o servidor
var _upnp: UPNP                      # so fica preenchido se a porta foi mesmo aberta
var _public := ""
const NAME := "Mascote"              # o nome do servidor na lista do Jogar Online (servidores.json)


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(760, 520)
	get_window().title = "Hellgrind - servidor"
	Engine.max_fps = 60
	_label.position = Vector2(20, 16)
	_label.add_theme_font_size_override("font_size", 16)
	add_child(_label)
	Net.server_log.connect(_say)
	Net.server_name = NAME
	var error := Net.start_server()
	if error != "":
		_say(error)
		return
	var addresses: PackedStringArray = []
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			addresses.append(address)
	_say("Servidor ligado na porta %d (UDP)." % Net.PORT)
	_say("VOCÊ, neste PC: Jogar Online → %s (entra direto neste computador)." % NAME)
	_say("Amigo na sua casa (mesmo roteador):  %s" % ",  ".join(addresses))
	_say("Amigo em OUTRA casa: perguntando ao roteador, aguarde...")
	_router.start(_open_port)


## Roda em paralelo: so fala com a janela por call_deferred.
func _open_port() -> void:
	var upnp := UPNP.new()
	if upnp.discover() != UPNP.UPNP_RESULT_SUCCESS or upnp.get_gateway() == null or not upnp.get_gateway().is_valid_gateway():
		_router_answered.call_deferred(null, "", "O roteador não respondeu: o UPnP deve estar desligado nele.")
		return
	var result := upnp.add_port_mapping(Net.PORT, Net.PORT, "Hellgrind", "UDP")
	upnp.add_port_mapping(Net.STATUS_PORT, Net.STATUS_PORT, "Hellgrind status", "UDP")     # "online" na lista
	if result != UPNP.UPNP_RESULT_SUCCESS:
		_router_answered.call_deferred(null, "", "O roteador não deixou abrir a porta (erro %d)." % result)
		return
	_router_answered.call_deferred(upnp, upnp.query_external_address(), "")


func _router_answered(upnp: UPNP, address: String, problem: String) -> void:
	_upnp = upnp
	_say("")
	if problem != "":
		_say(problem)
		_say("Abra no roteador as portas UDP %d e %d para este PC (ONLINE.md, \"Se o servidor avisar um problema\")." % [Net.PORT, Net.STATUS_PORT])
		_say("Descobrindo o endereço público pela internet...")
		_ask_internet()
		return
	elif address == "" or _is_inside(address):
		_say("A porta abriu, mas sua operadora não deu um endereço público (CGNAT).")
		_say("Assim ninguém de fora consegue entrar. Veja o ONLINE.md.")
	else:
		_public = address
		_say("PRONTO. Os amigos entram escolhendo o servidor \"%s\" no Jogar Online." % NAME)
		if ServerList.hosting(NAME, address):
			_say("O endereço do %s mudou e já foi salvo no jogo." % NAME)
			_say("Para os amigos receberem, rode \"Publicar atualizacao.bat\".")
	_say("")
	_say("Deixe esta janela aberta. Fechar desliga o servidor.")


## Sem UPnP: pergunta o endereco publico a um servico da internet e salva no Mascote do mesmo jeito.
## (Os amigos so entram se as portas estiverem abertas no roteador.)
func _ask_internet() -> void:
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		http.queue_free()
		var address := body.get_string_from_utf8().strip_edges()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200 or address.count(".") != 3:
			_say("Não consegui descobrir o endereço público (sem internet?).")
		elif _is_inside(address):
			_say("Sua operadora não deu um endereço público (CGNAT): ninguém de fora consegue entrar. Veja o ONLINE.md.")
		else:
			_public = address
			_say("Endereço público encontrado.")
			if ServerList.hosting(NAME, address):
				_say("O endereço do %s mudou e já foi salvo no jogo." % NAME)
				_say("Para os amigos receberem, rode \"Publicar atualizacao.bat\".")
			else:
				_say("O endereço do %s já estava salvo." % NAME)
		_say("")
		_say("Deixe esta janela aberta. Fechar desliga o servidor."))
	if http.request("https://api.ipify.org") != OK:
		http.queue_free()
		_say("Não consegui descobrir o endereço público.")


## Endereco que so vale dentro de uma rede (de casa ou da operadora).
func _is_inside(address: String) -> bool:
	var first := address.get_slice(".", 0).to_int()
	var second := address.get_slice(".", 1).to_int()
	return first == 10 or (first == 192 and second == 168) or (first == 172 and second >= 16 and second <= 31) \
			or (first == 100 and second >= 64 and second <= 127)


## Ao fechar, devolve o roteador como estava.
func _exit_tree() -> void:
	if _router.is_started():
		_router.wait_to_finish()
	if _upnp != null:
		_upnp.delete_port_mapping(Net.PORT, "UDP")
		_upnp.delete_port_mapping(Net.STATUS_PORT, "UDP")


func _say(text: String) -> void:
	print(text)
	_log.append(text)
	while _log.size() > 22:
		_log.remove_at(4)
	_label.text = "\n".join(_log)
