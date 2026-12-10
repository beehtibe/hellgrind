class_name HeroSprite
extends Sprite2D
## O boneco montado em camadas: corpo, cada peca de armadura e as duas espadas.
## Em cada pixel aparece a camada que esta mais perto da camera, entao qualquer mistura funciona.
## As folhas saem de ferramentas/heroi.py.

const FOLDER := "res://assets/heroi/"
const LAYERS := ["elmo", "peitoral", "luvas", "calcas", "botas", "arma", "arma2"]
const BOTH_HANDS := ["corpo", "peitoral", "luvas"]    # camadas que mudam quando a arma pede as duas maos
const CLOTHES := ["elmo", "peitoral", "luvas", "calcas", "botas"]

const SHADER := """
shader_type canvas_item;

uniform sampler2D corpo : filter_nearest;
uniform sampler2D elmo : filter_nearest;
uniform sampler2D peitoral : filter_nearest;
uniform sampler2D luvas : filter_nearest;
uniform sampler2D calcas : filter_nearest;
uniform sampler2D botas : filter_nearest;
uniform sampler2D arma : filter_nearest;
uniform sampler2D arma2 : filter_nearest;
uniform sampler2D paleta : filter_nearest;
// enfeites dos itens unicos, um por peca de roupa, na mesma cor da peca
uniform sampler2D enf_elmo : filter_nearest;
uniform sampler2D enf_peitoral : filter_nearest;
uniform sampler2D enf_luvas : filter_nearest;
uniform sampler2D enf_calcas : filter_nearest;
uniform sampler2D enf_botas : filter_nearest;
uniform bool tem_elmo = false;
uniform bool tem_peitoral = false;
uniform bool tem_luvas = false;
uniform bool tem_calcas = false;
uniform bool tem_botas = false;
uniform int conj_elmo = -1;
uniform int conj_peitoral = -1;
uniform int conj_luvas = -1;
uniform int conj_calcas = -1;
uniform int conj_botas = -1;
uniform int conj_arma = -1;
uniform int conj_arma2 = -1;
uniform int materiais = 11;
uniform float clarao = 0.0;

void test(vec4 c, int set_id, inout float depth, inout ivec2 found) {
	if (c.a > 0.5 && c.b > depth) {
		depth = c.b;
		found = ivec2(int(c.g * 255.0 + 0.5), set_id * materiais + int(c.r * 255.0 + 0.5));
	}
}

// profundidade do que aparece no pixel (-1 = vazio) e onde esta a cor dele
float look(vec2 uv, out ivec2 found) {
	float depth = -1.0;
	found = ivec2(0);
	test(texture(corpo, uv), 0, depth, found);
	if (conj_elmo >= 0) test(texture(elmo, uv), conj_elmo, depth, found);
	if (conj_peitoral >= 0) test(texture(peitoral, uv), conj_peitoral, depth, found);
	if (conj_luvas >= 0) test(texture(luvas, uv), conj_luvas, depth, found);
	if (conj_calcas >= 0) test(texture(calcas, uv), conj_calcas, depth, found);
	if (conj_botas >= 0) test(texture(botas, uv), conj_botas, depth, found);
	if (conj_arma >= 0) test(texture(arma, uv), conj_arma, depth, found);
	if (conj_arma2 >= 0) test(texture(arma2, uv), conj_arma2, depth, found);
	if (tem_elmo) test(texture(enf_elmo, uv), conj_elmo, depth, found);
	if (tem_peitoral) test(texture(enf_peitoral, uv), conj_peitoral, depth, found);
	if (tem_luvas) test(texture(enf_luvas, uv), conj_luvas, depth, found);
	if (tem_calcas) test(texture(enf_calcas, uv), conj_calcas, depth, found);
	if (tem_botas) test(texture(enf_botas, uv), conj_botas, depth, found);
	return depth;
}

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 uv = (floor(UV / px) + 0.5) * px;
	ivec2 here;
	float depth = look(uv, here);
	vec2 sides[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	vec4 color = vec4(0.0);
	bool fold = false;
	for (int i = 0; i < 4; i++) {
		ivec2 other;
		float near = look(uv + sides[i] * px, other);
		if (depth >= 0.0) {
			if (near - depth > 0.026) fold = true;
		} else if (near >= 0.0 && color.a == 0.0) {
			// contorno por fora
			color = vec4(texelFetch(paleta, ivec2(0, other.y), 0).rgb * 0.45, 1.0);
		}
	}
	if (depth >= 0.0) {
		color = texelFetch(paleta, here, 0);
		if (fold) color.rgb *= 0.55;
		color.a = 1.0;
	}
	color.rgb = mix(color.rgb, vec3(1.0, 0.55, 0.45), clarao * 0.6);
	COLOR = color * tint;
}
"""

## Cada folha e grande (2560x5504) e demora a abrir: ela carrega em segundo plano, so quando a peca
## e vestida, e as ultimas usadas ficam na memoria para trocar de volta sem esperar.
const KEEP := 8
static var _recent: Array[Resource] = []
static var _empty: Texture2D       # ocupa o lugar das folhas que ainda nao chegaram
static var _shader: Shader         # um so para todos os bonecos: nao recompila a cada um

var _folder := FOLDER          # de onde vem as folhas: as inteiras ou as pequenas do menu

var _pending := {}             # parametro do shader -> arquivo a caminho
var sheet: Dictionary
var _material := ShaderMaterial.new()
var _sets: Array
var _two_handed := false
var _weapon_two := false       # a arma pede as duas maos
var _has_off := false          # ha uma segunda arma na outra mao
var _spin_grip := false        # girando com uma arma so: segura com as duas maos
var _class := "paladino"       # cada classe tem o seu traje
var _worn := {}                # peca -> [set_id, kind, art], para refazer quando a classe muda
var _weapon_kind := ""
var _pose := ""                # bracos: "", "2m", "_cajado" ou "_arco"
var shown := ["idle", 0.0, 0]  # o ultimo quadro pedido, para mandar aos outros jogadores


## menu = true: folhas pequenas, so com parado, correr e andar de frente (ferramentas/menu.py).
func _init(menu := false) -> void:
	sheet = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "ficha.json"))
	_sets = sheet.conjuntos
	if menu:
		_folder = FOLDER + "menu/"
		sheet.anims = JSON.parse_string(FileAccess.get_file_as_string(_folder + "ficha.json")).anims
	texture = load(_folder + "corpo.png")
	centered = false
	region_enabled = true
	offset = -Vector2(sheet.ancora[0], sheet.ancora[1])
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_material.shader = _shader
	_material.set_shader_parameter("corpo", texture)
	if _empty == null:
		_empty = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	for layer in LAYERS:
		_material.set_shader_parameter(layer, _empty)
		_material.set_shader_parameter("conj_" + layer, -1)
	for layer in CLOTHES:
		_material.set_shader_parameter("enf_" + layer, _empty)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material.set_shader_parameter("paleta", load(FOLDER + "paleta.png"))
	_material.set_shader_parameter("materiais", int(sheet.materiais))
	material = _material
	show_frame("idle", 0.0, 0)


## Poe a folha no shader: na hora se ja esta na memoria, senao quando terminar de carregar.
func _use(parameter: String, path: String) -> void:
	if ResourceLoader.has_cached(path):
		_pending.erase(parameter)
		_put(parameter, load(path))
	elif ResourceLoader.load_threaded_request(path) == OK:
		_pending[parameter] = path
		set_process(true)
	else:
		_put(parameter, load(path))


func _put(parameter: String, sheet_texture: Texture2D) -> void:
	_material.set_shader_parameter(parameter, sheet_texture)
	if parameter.begins_with("enf_"):
		_material.set_shader_parameter("tem_" + parameter.trim_prefix("enf_"), true)
	_recent.erase(sheet_texture)
	_recent.append(sheet_texture)
	if _recent.size() > KEEP:
		_recent.pop_front()


func _process(_delta: float) -> void:
	for parameter: String in _pending.keys():
		var path: String = _pending[parameter]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(parameter)
		_put(parameter, ResourceLoader.load_threaded_get(path) if status == ResourceLoader.THREAD_LOAD_LOADED else load(path))
	if _pending.is_empty():
		set_process(false)


## Como um item aparece no boneco: [set_id, kind, art] para passar ao wear. {} = sem a peca.
static func look_of(item: Dictionary) -> Array:
	var kind: String = item.get("kind", "arma")
	var drawing: String = item.get("icon", "")
	if drawing == "unico_cometa":
		kind = "cometa"
	var art := drawing.trim_prefix("unico_") if drawing.begins_with("unico_") else ""
	return ["" if item.is_empty() else item.set, kind, art]


## set_id vazio = sem a peca. `kind` escolhe o desenho da arma (espada, machado, martelo ou maca)
## e, no elmo, o formato proprio de um item unico ("cometa"). `art` e o desenho de um item unico:
## a peca sai na cor do chefe dele, com o enfeite que ele tiver (ferramentas/enfeites.py).
func wear(layer: String, set_id: String, kind := "arma", art := "") -> void:
	_worn[layer] = [set_id, kind, art]
	if _class != "paladino" and layer in CLOTHES:
		# Cada classe veste o item do seu jeito; sem item, o boneco fica sem a peca.
		if set_id != "":
			_use(layer, _path(layer))
	elif layer.begins_with("arma") and set_id != "":
		var file: String = layer if kind == "arma" else kind + layer.trim_prefix("arma")
		# arma unica tem o formato proprio dela (ferramentas/armas.py)
		var own := "armas/" + art + layer.trim_prefix("arma")
		if art != "" and ResourceLoader.exists(_folder + own + ".png"):
			file = own
		_use(layer, _folder + file + ".png")
	elif layer == "elmo" and set_id != "":
		# Cada desenho de elmo tem o seu formato: ferro, dourado, sombrio e o do Cometa.
		var shape := kind if kind == "cometa" else set_id
		_use(layer, _folder + ("elmo" if shape in ["ferro", "pano"] else "elmo_" + shape) + ".png")
	elif layer in CLOTHES and set_id != "" and layer != "elmo":
		_use(layer, _path(layer))
	if layer == "arma":
		_weapon_two = set_id != "" and kind in Items.TWO_HANDED
		_weapon_kind = kind if set_id != "" else ""
	if layer == "arma2":
		_has_off = set_id != ""
	if layer == "arma" or layer == "arma2":
		_hold()
	var color := set_id
	var dg := Items.dg_of(art)
	if set_id != "" and dg != "":
		color = dg
	_material.set_shader_parameter("conj_" + layer, _sets.find(color) if set_id != "" else -1)
	if layer in CLOTHES:
		_adorn(layer)


## Poe (ou tira) o enfeite do item unico vestido nessa peca.
func _adorn(layer: String) -> void:
	var piece: Array = _worn.get(layer, ["", "arma", ""])
	var path := ""
	if piece[0] != "" and piece[2] != "":
		var suffix := _pose if _follows_pose(layer) else ""
		if layer == "elmo" and _class == "mago":
			suffix = "_mago"
		path = _folder + "enfeites/" + piece[2] + suffix + ".png"
	_material.set_shader_parameter("tem_" + layer, false)
	_pending.erase("enf_" + layer)
	if path != "" and ResourceLoader.exists(path):
		_use("enf_" + layer, path)


## Troca o traje inteiro para o da classe, mantendo o que esta vestido.
func set_class(class_id: String) -> void:
	if class_id == _class:
		return
	_class = class_id
	_use("corpo", _path("corpo"))
	for layer: String in CLOTHES:
		var piece: Array = _worn.get(layer, ["", "arma", ""])
		wear(layer, piece[0], piece[1], piece[2])


## A folha de uma camada do corpo, conforme a classe e o jeito dos bracos.
func _path(layer: String) -> String:
	var pose := _pose if _follows_pose(layer) else ""
	var own := _class != "paladino" and layer in CLOTHES
	var file: String = (_class + "_" + layer if own else layer) + pose
	# trajes e poses de arco e cajado ficam em classes/, fora do carregamento antecipado
	return _folder + ("classes/" if own or pose.begins_with("_") else "") + file + ".png"


## A camada tem folha propria na pose atual? Alem dos bracos, o elmo do arqueiro de arco,
## que anda com o tronco inclinado.
func _follows_pose(layer: String) -> bool:
	return layer in BOTH_HANDS or (layer == "elmo" and _class == "arqueiro" and _pose == "_arco")


## Troca os bracos (e o que os veste) conforme o que esta nas maos.
func _hold() -> void:
	var pose := ""
	if _weapon_kind in ["cajado", "arco"]:
		pose = "_" + _weapon_kind
	elif _weapon_two or (_spin_grip and not _has_off):
		pose = "2m"
	_two_handed = pose != ""
	if pose == _pose:
		return
	var hood := _class == "arqueiro" and "_arco" in [_pose, pose]
	_pose = pose
	for layer: String in BOTH_HANDS + (["elmo"] if hood else []):
		# Peca que nao esta vestida carrega quando for vestida (peito e luvas da paladina e das outras).
		if layer == "corpo" or worn(layer) >= 0:
			_use(layer, _path(layer))
		if layer in CLOTHES:
			_adorn(layer)


## No giro, com uma unica arma, o boneco a segura com as duas maos.
func spin_grip(on: bool) -> void:
	if on == _spin_grip:
		return
	_spin_grip = on
	_hold()


func gripping() -> bool:
	return _spin_grip


func two_handed() -> bool:
	return _two_handed


func worn(layer: String) -> int:
	return _material.get_shader_parameter("conj_" + layer)


func flash(amount: float) -> void:
	_material.set_shader_parameter("clarao", amount)


func frames(anim: String) -> int:
	return int(sheet.anims[anim].quadros)


## Mostra o quadro `index` da animacao, olhando para o angulo `facing`.
func show_frame(anim: String, facing: float, index: int) -> void:
	shown = [anim, facing, index]
	var info: Dictionary = sheet.anims.get(anim + "_mago", sheet.anims[anim]) if _class == "mago" and worn("peitoral") >= 0 else sheet.anims[anim]
	var count := int(info.quadros)
	var k := int(info.inicio) + Iso.direction(facing, int(info.direcoes)) * count + clampi(index, 0, count - 1)
	var w := int(sheet.celula[0])
	var h := int(sheet.celula[1])
	var columns := int(sheet.colunas)
	region_rect = Rect2((k % columns) * w, (k / columns) * h, w, h)
