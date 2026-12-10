class_name ServerList
## A lista de servidores do "Jogar Online". O jogador escolhe pelo nome ("Mascote"); o endereco nunca aparece na tela.
## Vem de res://servidores.json (vai junto com o jogo) e da copia mais nova no GitHub, buscada ao abrir o jogo online,
## para um endereco novo chegar aos amigos sem precisar de outra versao.

const FILE := "res://servidores.json"
const REMOTE := "https://raw.githubusercontent.com/beehtibe/hellgrind/main/pixel/servidores.json"
const HOSTING := "user://servidor_ligado.json"     # a janela do servidor anota aqui o nome e o endereco publico dela

static var _remote: Array = []


## [{"nome", "descricao", "endereco", "trancado"}].
static func servers() -> Array:
	# A lista do jogo, com o que veio do GitHub por cima (pelo nome): endereco novo ou servidor novo.
	var list: Array = _read(FileAccess.get_file_as_string(FILE))
	for fresh in _remote:
		if not fresh is Dictionary:
			continue
		var same := list.filter(func(entry): return entry is Dictionary and entry.get("nome", "") == fresh.get("nome", ""))
		if same.is_empty():
			list.append(fresh)
		else:
			for field in fresh:
				if str(fresh[field]) != "":
					same[0][field] = fresh[field]
	return list.filter(func(entry): return entry is Dictionary and str(entry.get("nome", "")) != "")


static func names() -> Array:
	return servers().map(func(entry): return entry.nome)


## Endereco para conectar. Se o servidor escolhido esta ligado NESTE computador, entra pelo 127.0.0.1
## (o roteador costuma nao deixar o PC entrar nele mesmo pelo endereco publico). here = a consulta achou ele aqui.
static func address_of(server_name: String, here := false) -> String:
	if here:
		return "127.0.0.1"
	for entry in servers():
		if entry.nome != server_name or entry.get("trancado", false):
			continue
		var address := str(entry.get("endereco", ""))
		var hosting = _read_dict(FileAccess.get_file_as_string(HOSTING))
		if hosting.get("endereco", "") == address and address != "":
			return "127.0.0.1"
		return address
	return ""


## Guarda a lista baixada do GitHub (texto do servidores.json).
static func take_remote(text: String) -> void:
	var list := _read(text)
	if not list.is_empty():
		_remote = list


## A janela do servidor: anota o endereco publico e, se mudou, atualiza o servidores.json do projeto
## (que vai para os amigos na proxima "Publicar atualizacao"). Devolve true se mudou.
static func hosting(server_name: String, address: String) -> bool:
	var note := FileAccess.open(HOSTING, FileAccess.WRITE)
	if note:
		note.store_string(JSON.stringify({"nome": server_name, "endereco": address}))
	var list := _read(FileAccess.get_file_as_string(FILE))
	var changed := false
	var found := false
	for entry in list:
		if entry.get("nome", "") == server_name:
			found = true
			if entry.get("endereco", "") != address:
				entry.endereco = address
				changed = true
	if not found:
		list.append({"nome": server_name, "endereco": address})
		changed = true
	if changed:
		var out := FileAccess.open(FILE, FileAccess.WRITE)
		if out == null:
			return false          # jogo instalado (res:// so de leitura): nao e o PC do servidor
		out.store_string(JSON.stringify(list, "\t") + "\n")
	return changed


static func _read(text: String) -> Array:
	var data = JSON.parse_string(text) if text != "" else null
	return data if data is Array else []


static func _read_dict(text: String) -> Dictionary:
	var data = JSON.parse_string(text) if text != "" else null
	return data if data is Dictionary else {}
