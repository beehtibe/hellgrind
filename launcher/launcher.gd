extends Control
## Lancador do Hellgrind: antes de jogar, confere no GitHub se ha versao nova, baixa so os
## arquivos que mudaram e depois abre o jogo.
##
## A instalacao fica assim:  Godot.exe, versao.json, launcher/ (este projeto) e pixel/ (o jogo).
## O versao.json diz o numero da versao, as novidades e, de cada arquivo, [sha256, tamanho].
## Sem versao.json (a pasta de desenvolvimento) o lancador nao atualiza nada, so abre o jogo.

const REPO := "beehtibe/hellgrind"
const BRANCH := "main"
const MANIFEST := "versao.json"
const STAGING := ".baixando"          # os arquivos novos esperam aqui ate tudo terminar
const PARALLEL := 6                   # downloads ao mesmo tempo
const TRIES := 3
const AGENT := "User-Agent: Hellgrind-Launcher"

const BRONZE := Color(0.55, 0.4, 0.22)
const GOLD := Color(0.98, 0.8, 0.42)
const PARCHMENT := Color(0.93, 0.85, 0.68)
const DIM := Color(0.72, 0.66, 0.54)
const RED := Color(0.95, 0.45, 0.35)

var root := ""                # pasta da instalacao (a de cima do lancador)
var local := {}               # versao.json instalado
var remote := {}              # versao.json do GitHub
var remote_text := ""
var commit := BRANCH          # commit exato da versao nova (evita o cache do GitHub)
var queue: Array = []         # [caminho, tamanho, sha] que faltam baixar
var downloaded: Array = []    # caminhos ja baixados na pasta de espera
var total_bytes := 0
var done_bytes := 0
var active := {}              # HTTPRequest -> tamanho do arquivo
var workers := 0
var failed := false

var status := Label.new()
var detail := Label.new()
var bar := ProgressBar.new()
var play: Button
var retry: Button
var version := Label.new()
var notes := Label.new()


func _ready() -> void:
	DisplayServer.window_set_title("Hellgrind")
	var icon := Image.load_from_file(ProjectSettings.globalize_path("res://icone.png"))
	if icon:
		DisplayServer.set_icon(icon)
	root = ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	_build()
	local = _read_json(root.path_join(MANIFEST))
	if local.is_empty():
		_show_version(local)
		_ready_to_play("Pasta de desenvolvimento: sem atualização automática.", DIM)
		return
	_show_version(local)
	_fix_shortcuts()
	_check()


## Instalacoes antigas nao tinham atalho na pasta do jogo nem o icone: cria/arruma uma vez.
func _fix_shortcuts() -> void:
	var folder_link := root.path_join("Hellgrind.lnk")
	var ico := root.path_join("launcher/hellgrind.ico")
	if FileAccess.file_exists(folder_link) or not FileAccess.file_exists(ico):
		return
	var win := func(path: String) -> String: return path.replace("/", "\\").replace("'", "''")
	var script := "$s = New-Object -ComObject WScript.Shell; "
	script += "$alvos = @('%s', ([Environment]::GetFolderPath('Desktop') + '\\Hellgrind.lnk'), ([Environment]::GetFolderPath('Programs') + '\\Hellgrind\\Hellgrind.lnk')); " % win.call(folder_link)
	script += "foreach ($a in $alvos) { if ($a -eq $alvos[0] -or (Test-Path -LiteralPath $a)) { "
	script += "$l = $s.CreateShortcut($a); $l.TargetPath = '%s'; " % win.call(OS.get_executable_path())
	script += "$l.Arguments = '--path \"%s\"'; $l.WorkingDirectory = '%s'; " % [win.call(root.path_join("launcher")), win.call(root)]
	script += "$l.IconLocation = '%s,0'; $l.Save() } }" % win.call(ico)
	# Codificado para as aspas e espacos dos caminhos chegarem inteiros no PowerShell.
	var encoded := Marshalls.raw_to_base64(script.to_utf16_buffer())
	OS.create_process("powershell", ["-NoProfile", "-WindowStyle", "Hidden", "-EncodedCommand", encoded])


# ---------------------------------------------------------------- atualizacao

func _check() -> void:
	failed = false
	retry.visible = false
	play.disabled = true
	play.text = "Aguarde..."
	bar.value = 0
	_say("Procurando atualizações...", PARCHMENT)
	detail.text = ""

	# O commit mais novo: baixar por ele garante que nao vem nada de cache velho.
	var answer := await _fetch("https://api.github.com/repos/%s/commits/%s" % [REPO, BRANCH],
			[AGENT, "Accept: application/vnd.github.sha"])
	var sha: String = answer[1].get_string_from_utf8().strip_edges() if answer[0] else ""
	commit = sha if sha.length() == 40 else BRANCH

	answer = await _fetch(_raw(MANIFEST), [AGENT])
	if not answer[0]:
		_ready_to_play("Sem conexão com o servidor de atualizações. Dá para jogar a versão instalada.", RED)
		return
	remote_text = answer[1].get_string_from_utf8()
	var parsed = JSON.parse_string(remote_text)
	if not parsed is Dictionary or not parsed.get("arquivos") is Dictionary:
		_ready_to_play("A atualização no servidor veio estranha. Dá para jogar a versão instalada.", RED)
		return
	remote = parsed
	if int(remote.get("versao", 0)) == int(local.get("versao", 0)):
		_ready_to_play("Tudo atualizado!", GOLD)
		return

	var mine: Dictionary = local.get("arquivos", {})
	queue = []
	total_bytes = 0
	for path: String in remote.arquivos:
		var info: Array = remote.arquivos[path]
		if not _safe(path):
			continue
		var target := root.path_join(path)
		var have = mine.get(path)
		if have is Array and have[0] == info[0] and FileAccess.file_exists(target):
			continue
		if FileAccess.file_exists(target) and FileAccess.get_sha256(target) == info[0]:
			continue
		queue.append([path, int(info[1]), String(info[0])])
		total_bytes += int(info[1])

	_show_version(remote)
	if queue.is_empty():
		_apply()
		return
	_say("Baixando a versão %d..." % int(remote.versao), PARCHMENT)
	done_bytes = 0
	downloaded = []
	_remove_tree(root.path_join(STAGING))
	workers = mini(PARALLEL, queue.size())
	for i in workers:
		_worker()


func _worker() -> void:
	while not queue.is_empty() and not failed:
		var item: Array = queue.pop_back()
		if await _download(item):
			downloaded.append(item[0])
			done_bytes += item[1]
		else:
			failed = true
	workers -= 1
	if workers == 0:
		if failed:
			_remove_tree(root.path_join(STAGING))
			retry.visible = true
			_ready_to_play("Não deu para baixar tudo. Tente de novo ou jogue a versão instalada.", RED)
		else:
			_apply()


func _download(item: Array) -> bool:
	var path: String = item[0]
	var file := root.path_join(STAGING).path_join(path)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	for attempt in TRIES:
		var http := HTTPRequest.new()
		http.use_threads = true
		http.timeout = 60
		http.download_chunk_size = 262144
		http.download_file = file
		add_child(http)
		active[http] = item[1]
		http.request(_raw(path), [AGENT])
		var result: Array = await http.request_completed
		active.erase(http)
		http.queue_free()
		if result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200 and FileAccess.get_sha256(file) == item[2]:
			return true
	return false


## Tudo baixado: troca os arquivos de uma vez, apaga os que sairam do jogo e grava a versao.
func _apply() -> void:
	_say("Instalando...", PARCHMENT)
	var staging := root.path_join(STAGING)
	var touched_launcher := false
	for path: String in downloaded:
		var target := root.path_join(path)
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
		DirAccess.rename_absolute(staging.path_join(path), target)
		touched_launcher = touched_launcher or path.begins_with("launcher/")
	for path: String in local.get("arquivos", {}):
		if _safe(path) and not remote.arquivos.has(path):
			DirAccess.remove_absolute(root.path_join(path))
	_remove_tree(staging)
	var out := FileAccess.open(root.path_join(MANIFEST), FileAccess.WRITE)
	if out:
		out.store_string(remote_text)
		out.close()
	local = remote
	bar.value = 100
	var done := "Atualizado para a versão %d!" % int(remote.versao)
	if touched_launcher:
		done += "  (o lançador muda na próxima vez que abrir)"
	_ready_to_play(done, GOLD)


func _process(_delta: float) -> void:
	if active.is_empty() or total_bytes <= 0:
		return
	var now := done_bytes
	for http: HTTPRequest in active:
		now += mini(http.get_downloaded_bytes(), active[http])
	bar.value = 100.0 * now / total_bytes
	detail.text = "%.1f MB de %.1f MB" % [now / 1048576.0, total_bytes / 1048576.0]


# --------------------------------------------------------------------- jogar

func _ready_to_play(message: String, color: Color) -> void:
	_say(message, color)
	play.disabled = false
	play.text = "Jogar"
	if active.is_empty():
		detail.text = ""


func _play() -> void:
	OS.create_process(OS.get_executable_path(), ["--path", root.path_join("pixel")])
	get_tree().quit()


# ------------------------------------------------------------------ ajudantes

func _fetch(url: String, headers: Array) -> Array:
	var http := HTTPRequest.new()
	http.timeout = 15
	add_child(http)
	if http.request(url, PackedStringArray(headers)) != OK:
		http.queue_free()
		return [false, PackedByteArray()]
	var result: Array = await http.request_completed
	http.queue_free()
	return [result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200, result[3]]


func _raw(path: String) -> String:
	var parts := PackedStringArray()
	for part in path.split("/"):
		parts.append(part.uri_encode())
	return "https://raw.githubusercontent.com/%s/%s/%s" % [REPO, commit, "/".join(parts)]


## So mexe dentro das pastas do jogo e do lancador.
func _safe(path: String) -> bool:
	return (path.begins_with("pixel/") or path.begins_with("launcher/")) and not ".." in path


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_tree(path.path_join(sub))
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


# ------------------------------------------------------------------------ tela

func _build() -> void:
	var art := TextureRect.new()
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://titulo.png"))
	if image:
		art.texture = ImageTexture.create_from_image(image)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)

	# Sombra da esquerda para o texto aparecer em cima da arte.
	var fade := Gradient.new()
	fade.set_color(0, Color(0.02, 0.012, 0.01, 0.94))
	fade.set_color(1, Color(0.02, 0.012, 0.01, 0.0))
	fade.add_point(0.55, Color(0.02, 0.012, 0.01, 0.8))
	var shade := TextureRect.new()
	var ramp := GradientTexture2D.new()
	ramp.gradient = fade
	shade.texture = ramp
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.position = Vector2.ZERO
	shade.size = Vector2(760, 620)
	add_child(shade)

	var column := VBoxContainer.new()
	column.position = Vector2(60, 40)
	column.custom_minimum_size = Vector2(440, 540)
	column.add_theme_constant_override("separation", 12)
	add_child(column)

	var title := Label.new()
	title.text = "HELLGRIND"
	_style(title, 64, GOLD, 12)
	column.add_child(title)
	var sub := Label.new()
	sub.text = "P I X E L"
	_style(sub, 20, PARCHMENT, 6)
	column.add_child(sub)
	_style(version, 16, DIM, 4)
	column.add_child(version)

	var news_title := Label.new()
	news_title.text = "Novidades"
	_style(news_title, 20, GOLD, 5)
	news_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var news := PanelContainer.new()
	news.custom_minimum_size = Vector2(440, 150)
	news.size_flags_vertical = Control.SIZE_EXPAND_FILL
	news.add_theme_stylebox_override("panel", _box(Color(0.06, 0.045, 0.035, 0.85), BRONZE, 14))
	var news_column := VBoxContainer.new()
	news_column.add_child(news_title)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size = Vector2(400, 0)
	_style(notes, 16, PARCHMENT, 4)
	notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	news_column.add_child(notes)
	news.add_child(news_column)
	column.add_child(news)

	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(440, 0)
	_style(status, 18, PARCHMENT, 5)
	column.add_child(status)

	bar.custom_minimum_size = Vector2(440, 22)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _box(Color(0.06, 0.045, 0.035, 0.9), BRONZE, 0))
	bar.add_theme_stylebox_override("fill", _box(Color(0.72, 0.5, 0.18), GOLD, 0))
	column.add_child(bar)
	_style(detail, 14, DIM, 4)
	column.add_child(detail)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	play = _button("Aguarde...", 30, _play)
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.disabled = true
	buttons.add_child(play)
	retry = _button("Tentar de novo", 18, _check)
	retry.visible = false
	buttons.add_child(retry)


func _show_version(data: Dictionary) -> void:
	version.text = "Versão %d" % int(data.versao) if data.has("versao") else "Versão de desenvolvimento"
	var text: String = data.get("notas", "")
	notes.text = text if text != "" else "Nada anotado nesta versão."


func _say(message: String, color: Color) -> void:
	status.text = message
	status.add_theme_color_override("font_color", color)


func _style(label: Label, size_px: int, color: Color, outline: int) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	label.add_theme_constant_override("outline_size", outline)


func _box(fill: Color, border: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(margin)
	return box


func _button(text: String, size_px: int, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 66)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", size_px)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_disabled_color", Color(0.5, 0.45, 0.38))
	button.add_theme_color_override("font_outline_color", Color.BLACK)
	button.add_theme_constant_override("outline_size", 5)
	var normal := _box(Color(0.075, 0.055, 0.045, 0.92), BRONZE, 12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("hover", _box(Color(0.3, 0.17, 0.07, 0.96), GOLD, 12))
	button.add_theme_stylebox_override("pressed", _box(Color(0.19, 0.11, 0.05, 0.98), GOLD, 12))
	button.pressed.connect(pressed)
	return button
