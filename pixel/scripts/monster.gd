class_name Monster
extends Node2D
## Um monstro: desenho em pixel art e comportamento.
## As folhas saem de ferramentas/monstros.py, em assets/monstros/.

signal attacked(damage: int, element: String, who: Node2D)
signal died(monster: Monster)
signal scorched(monster: Monster, amount: int)

## range = distancia do ataque; ranged = atira de longe; windup = segundos ate o golpe acertar;
## height = altura onde fica o nome, em metros.
const KINDS := {
	# --- esqueletos (primeiro mapa). heavy = premio melhor; kite = recua de quem chega perto
	"ossinho": {"name": "Ossinho", "life": 24, "damage": Vector2i(3, 5), "element": "fisico", "speed": 2.8, "range": 0.95, "pause": 1.4, "windup": 0.4, "radius": 0.32, "height": 1.3, "stride": 1.5, "xp": 7},
	"guerreiro": {"name": "Esqueleto Guerreiro", "life": 52, "damage": Vector2i(5, 8), "element": "fisico", "speed": 1.35, "range": 1.2, "pause": 1.9, "windup": 0.55, "radius": 0.42, "height": 1.85, "stride": 1.4, "xp": 11},
	"arqueiro": {"name": "Esqueleto Arqueiro", "life": 34, "damage": Vector2i(4, 7), "element": "fisico", "speed": 1.4, "range": 6.3, "pause": 2.4, "windup": 0.7, "radius": 0.4, "height": 1.85, "stride": 1.4, "xp": 12, "ranged": true, "arrow": true, "kite": true},
	"piromante": {"name": "Mago de Brasas", "life": 34, "damage": Vector2i(5, 9), "element": "fogo", "speed": 1.0, "range": 5.8, "pause": 2.8, "windup": 0.75, "radius": 0.4, "height": 2.1, "stride": 1.4, "xp": 14, "ranged": true, "shot": Color(1.0, 0.5, 0.15)},
	"criomante": {"name": "Mago de Gelo", "life": 34, "damage": Vector2i(5, 8), "element": "gelo", "speed": 1.0, "range": 5.8, "pause": 2.7, "windup": 0.75, "radius": 0.4, "height": 2.1, "stride": 1.4, "xp": 14, "ranged": true, "shot": Color(0.45, 0.85, 1.0)},
	"guardiao": {"name": "Guardião de Ossos", "life": 95, "damage": Vector2i(7, 11), "element": "fisico", "speed": 0.85, "range": 1.3, "pause": 2.5, "windup": 0.75, "radius": 0.52, "height": 2.1, "stride": 1.3, "xp": 20, "heavy": true},
	"colosso": {"name": "Colosso de Ossos", "life": 180, "damage": Vector2i(10, 15), "element": "fisico", "speed": 1.4, "range": 1.65, "pause": 2.9, "windup": 0.8, "radius": 0.72, "height": 2.65, "stride": 1.9, "xp": 34, "heavy": true},
	"rei": {"name": "Rei Ossudo", "life": 460, "damage": Vector2i(12, 18), "element": "maldito", "speed": 1.5, "range": 1.8, "pause": 2.3, "windup": 0.7, "radius": 0.68, "height": 3.0, "stride": 1.9, "xp": 160, "heavy": true, "boss": true, "giant": true},
	# --- bichos do Ato 1 (ferramentas/bichos_novos.py). leap = da um bote de longe; burst = estoura ao morrer (raio)
	"rato": {"name": "Ratazana de Cripta", "life": 20, "damage": Vector2i(3, 5), "element": "fisico", "speed": 3.0, "range": 0.95, "pause": 1.2, "windup": 0.35, "radius": 0.3, "height": 0.65, "stride": 0.9, "xp": 7, "leap": true},
	"corvo": {"name": "Corvo de Cova", "life": 22, "damage": Vector2i(3, 6), "element": "fisico", "speed": 2.9, "range": 1.05, "pause": 1.5, "windup": 0.4, "radius": 0.3, "height": 1.3, "stride": 1.4, "xp": 8, "leap": true},
	"morcego": {"name": "Morcego das Fendas", "life": 26, "damage": Vector2i(4, 7), "element": "maldito", "speed": 2.7, "range": 1.05, "pause": 1.4, "windup": 0.4, "radius": 0.32, "height": 1.55, "stride": 1.4, "xp": 9, "leap": true},
	"sapo": {"name": "Sapo Bolhoso", "life": 50, "damage": Vector2i(5, 8), "element": "maldito", "speed": 1.2, "range": 4.8, "pause": 2.6, "windup": 0.7, "radius": 0.4, "height": 0.95, "stride": 1.2, "xp": 14, "ranged": true, "shot": Color(0.55, 0.95, 0.2), "burst": 1.5},
	"cogumelo": {"name": "Cogumelo Pestilento", "life": 62, "damage": Vector2i(5, 9), "element": "maldito", "speed": 0.95, "range": 1.15, "pause": 2.2, "windup": 0.65, "radius": 0.38, "height": 1.4, "stride": 1.1, "xp": 14, "burst": 2.2},
	"escorpiao": {"name": "Escorpião de Brasa", "life": 58, "damage": Vector2i(6, 10), "element": "fogo", "speed": 1.7, "range": 1.4, "pause": 2.0, "windup": 0.65, "radius": 0.45, "height": 1.05, "stride": 1.2, "xp": 15, "leap": true},
	# --- guardados para os proximos mapas
	"diabrete": {"name": "Diabrete", "life": 30, "damage": Vector2i(4, 6), "element": "fogo", "speed": 2.7, "range": 0.95, "pause": 1.5, "windup": 0.45, "radius": 0.38, "height": 1.3, "stride": 1.5, "xp": 9},
	"esfolado": {"name": "Esqueleto Carniceiro", "life": 46, "damage": Vector2i(5, 8), "element": "fisico", "speed": 1.15, "range": 1.2, "pause": 2.1, "windup": 0.6, "radius": 0.42, "height": 1.8, "stride": 1.4, "xp": 10},
	"podre": {"name": "Soldado Podre", "life": 55, "damage": Vector2i(5, 9), "element": "maldito", "speed": 0.9, "range": 1.2, "pause": 2.4, "windup": 0.7, "radius": 0.42, "height": 1.8, "stride": 1.3, "xp": 11},
	"parasita": {"name": "Parasita", "life": 42, "damage": Vector2i(5, 8), "element": "gelo", "speed": 2.2, "range": 1.15, "pause": 1.9, "windup": 0.5, "radius": 0.42, "height": 1.7, "stride": 1.9, "xp": 11},
	"demonio": {"name": "Demônio Pálido", "life": 36, "damage": Vector2i(5, 8), "element": "raio", "speed": 1.0, "range": 6.0, "pause": 2.6, "windup": 0.7, "radius": 0.4, "height": 2.0, "stride": 1.4, "xp": 13, "ranged": true},
	"brutamontes": {"heavy": true, "name": "Brutamontes", "life": 120, "damage": Vector2i(8, 13), "element": "fisico", "speed": 1.7, "range": 1.5, "pause": 2.7, "windup": 0.75, "radius": 0.65, "height": 2.4, "stride": 1.8, "xp": 24},
	# --- Ato 2
	"aranha": {"name": "Aranha Viúva", "life": 44, "damage": Vector2i(6, 9), "element": "maldito", "speed": 2.6, "range": 1.15, "pause": 1.6, "windup": 0.45, "radius": 0.5, "height": 1.2, "stride": 1.1, "xp": 13},
	"lobo": {"name": "Lobo Gélido", "life": 48, "damage": Vector2i(6, 10), "element": "gelo", "speed": 3.0, "range": 1.25, "pause": 1.7, "windup": 0.45, "radius": 0.48, "height": 1.35, "stride": 2.0, "xp": 13},
	"salamandra": {"name": "Salamandra de Magma", "life": 55, "damage": Vector2i(6, 10), "element": "fogo", "speed": 1.8, "range": 5.0, "pause": 2.5, "windup": 0.6, "radius": 0.52, "height": 1.1, "stride": 1.4, "xp": 15, "ranged": true, "shot": Color(1.0, 0.45, 0.1)},
	"espectro": {"name": "Espectro Ceifador", "life": 50, "damage": Vector2i(7, 11), "element": "maldito", "speed": 1.6, "range": 1.4, "pause": 2.0, "windup": 0.6, "radius": 0.42, "height": 2.2, "stride": 1.4, "xp": 15},
	"sentinela": {"name": "Sentinela de Prisma", "life": 46, "damage": Vector2i(7, 11), "element": "raio", "speed": 1.1, "range": 6.0, "pause": 2.6, "windup": 0.7, "radius": 0.45, "height": 2.1, "stride": 1.4, "xp": 16, "ranged": true, "shot": Color(1.0, 0.45, 0.85)},
	"golem": {"name": "Golem de Pedra", "life": 145, "damage": Vector2i(9, 14), "element": "fisico", "speed": 0.95, "range": 1.55, "pause": 2.8, "windup": 0.85, "radius": 0.72, "height": 2.4, "stride": 1.6, "xp": 31, "heavy": true},
	"carniceiro": {"name": "Carniceiro de Sangue", "life": 125, "damage": Vector2i(9, 14), "element": "fisico", "speed": 1.5, "range": 1.6, "pause": 2.6, "windup": 0.75, "radius": 0.65, "height": 2.35, "stride": 1.7, "xp": 28, "heavy": true},
	"automato": {"name": "Autômato de Ferro", "life": 148, "damage": Vector2i(10, 15), "element": "fisico", "speed": 0.9, "range": 1.65, "pause": 2.8, "windup": 0.85, "radius": 0.68, "height": 2.7, "stride": 1.5, "xp": 33, "heavy": true},
	"gargula": {"name": "Gárgula da Tormenta", "life": 58, "damage": Vector2i(7, 11), "element": "raio", "speed": 2.3, "range": 1.25, "pause": 1.8, "windup": 0.5, "radius": 0.48, "height": 2.0, "stride": 1.7, "xp": 16},
	"anjo": {"name": "Anjo Caído", "life": 82, "damage": Vector2i(8, 13), "element": "raio", "speed": 1.6, "range": 1.7, "pause": 2.1, "windup": 0.6, "radius": 0.46, "height": 2.4, "stride": 1.5, "xp": 23},
	# --- o Chefe Mundial (ferramentas/mundial.py). world = conta o dano de cada jogador para o placar
	"vorgrath": {"name": "Vorgrath, o Devorador", "life": 10400, "damage": Vector2i(32, 48), "element": "maldito", "speed": 2.1, "range": 2.9, "pause": 1.6, "windup": 0.75, "radius": 1.25, "height": 6.2, "stride": 2.3, "xp": 900, "heavy": true, "boss": true, "giant": true, "world": true, "leash": 40.0, "sight": 13.0},
	"serafim": {"name": "Serafim Caído", "life": 600, "damage": Vector2i(13, 20), "element": "fogo", "speed": 1.6, "range": 2.1, "pause": 2.2, "windup": 0.7, "radius": 0.72, "height": 3.4, "stride": 1.9, "xp": 220, "heavy": true, "boss": true, "giant": true},
}
## Poderes de elite (o campeao de cada horda): quantos, depende da dificuldade (Progress.DIFFICULTIES).
## veloz, robusto e furioso mudam os numeros; vampiro se cura ao atacar; escudo reduz o dano de tempos em tempos;
## explosivo estoura ao morrer; gelido e ardente ferem quem fica perto; tempestuoso marca raios no chao.
## Os tres ultimos e o explosivo sao feitos no BossMechanics.
const POWERS := {
	"veloz": "Veloz", "robusto": "Robusto", "furioso": "Furioso", "vampiro": "Vampiro", "escudo": "Escudo",
	"explosivo": "Explosivo", "gelido": "Gélido", "ardente": "Ardente", "tempestuoso": "Tempestuoso",
}
const AURAS := {"gelido": ["gelo", Color(0.45, 0.85, 1.0)], "ardente": ["fogo", Color(1.0, 0.45, 0.1)]}
const AURA_RADIUS := 2.4
const VAMPIRE_HEAL := 0.06        # da vida maxima, a cada golpe
const SHIELD_EVERY := 7.0
const SHIELD_TIME := 2.5
const SHIELD_TAKES := 0.25        # parte do dano que passa pelo escudo

# Chefe: mais ligeiro que os bichos comuns, com investida, e ainda mais abaixo de metade da vida.
# O heroi correndo faz 4,6 m/s: o chefe chega perto disso, mas nao passa (fora a investida curta).
const BOSS_LIFE := 1.5
const BOSS_SPEED := 1.7           # multiplica a velocidade do bicho, dentro de BOSS_SPEED_RANGE
const BOSS_SPEED_RANGE := Vector2(2.9, 3.7)
const BOSS_PAUSE := 0.6           # intervalo entre golpes
const BOSS_WINDUP := 0.65         # preparacao do golpe
const BOSS_STUN := 0.35           # atordoamento que pega num chefe
const RAGE_SPEED := 1.15
const RAGE_PAUSE := 0.75
const CHARGE_SPEED := 7.5
const LEAP_TIME := 0.35              # o bote dos bichos pequenos: quanto dura,
const LEAP_SPEED := 2.6              # quantas vezes mais rapido
const LEAP_WAIT := Vector2(2.2, 3.8) # e de quanto em quanto tempo
const CHARGE_TIME := 0.65
const CHARGE_WAIT := 4.5
const SIGHT := 6.5
const LEASH := 13.0
const FOLDER := "res://assets/monstros/"
const CORPSE_TIME := 3.0
const BODY := 0.32              # folga usada para nao atravessar objetos
const SLEEP := 18.0             # longe do heroi o bicho fica parado, para poupar o computador

static var _sheet: Dictionary

var kind := "diabrete"
var info: Dictionary
var world: World
var pos := Vector3.ZERO
var home := Vector3.ZERO
var level := 1
var champion := false           # o lider da horda: maior, mais forte e com premio melhor
var title := ""                 # nome do chefe de DG ("" = bicho comum)
var nick := ""                  # alvo de missao, com nome proprio (nao e chefe)
var powers: Array = []           # poderes de elite (chaves de POWERS)
var _auras: Array = []
var horde: Array = []           # companheiros, que acordam juntos
var horde_id := 0
var life := 1.0
var crowd := 1                  # jogadores no mapa (grupo): quanto mais, mais vida
var _solo_life := 0             # a vida maxima com um jogador so
## Pedaco branco da barra: onde a vida estava antes dos ultimos golpes (fracao de 0 a 1).
var trail := 1.0
var _trail_hold := 0.0
var _trail_last := 1.0
const TRAIL_HOLD := 0.45             # segundos que o branco fica parado antes de encolher
const TRAIL_SPEED := 0.6             # fracao da barra que ele encolhe por segundo
var dead := false
var quarry                      # quem esta sendo cacado: o Player ou, no co-op, um RemoteHero
var hunters: Array = []          # todos os herois do lugar (a lista e do Bestiary)
var slot := -1                   # numero do bicho no mapa, igual no computador de todo o grupo
var puppet := false              # co-op: outro computador comanda; aqui so desenha e repassa os golpes
var link := Callable()           # (monstro, golpe, argumentos) -> para o dono

var _retarget := 0.0
var _net_pos := Vector3.INF
var _net_flags := 0

var _sprite := Sprite2D.new()
var _shadow := Sprite2D.new()
var _timing: Dictionary
var _facing := 0.0
var _turn_to := 0.0
var _cooldown := 1.0
var _windup := -1.0
var _swing := -1.0              # tempo desde o inicio do golpe
var _angry := 0.0
var _flash := 0.0
var _wander := Vector3.ZERO
var _wander_in := 0.0
var _path := PackedVector3Array()
var _repath := 0.0
var _pace := 0.0
var _push := Vector3.ZERO
var _phase := randf()
var _clock := randf() * 10.0
var _gone := 0.0                # tempo desde a morte
# Contra o piscar: o desenho so troca de andar/parar e de direcao quando a mudanca e de verdade.
var _engaged := false           # ja esta na distancia do golpe
var _returning := false         # passou da coleira e esta voltando para casa
var _stride_hold := 0.0         # segura a passada por um instante depois de parar
var _stride_pace := 0.0
var _direction := 0             # qual dos 8 desenhos esta na tela
var _blocked := 0.0             # quanto tempo andando sem sair do lugar
var _net_moving := 0.0          # marionete: o dono mexeu o bicho ha pouco
var _stun := 0.0                # atordoado: nao anda nem ataca
var _charge := 0.0              # chefe investindo
var _charge_in := 2.0           # quanto falta para poder investir de novo
var floor_life := 0.0           # chefe: a vida nao baixa disto ate o golpe da arena sair (BossMechanics)
var _cast := 0.0                # chefe preparando um ataque marcado: fica parado
var _cast_at := Vector3.ZERO
var _rush_from := Vector3.ZERO  # chefe saltando para um ponto
var _rush_to := Vector3.ZERO
var _rush_left := 0.0
var _rush_total := 0.0
var _burn_left := 0.0
var _burn_damage := 0
var _burn_tick := 0.0
var _embers: CPUParticles2D
var _poison_left := 0.0
var _poison_damage := 1
var _poison_tick := 0.5
var _bubbles: CPUParticles2D     # bolhas verdes do veneno
var exposed := 0.0               # parte de dano a mais que recebe (Golpe Demolidor, Lanca Celestial, Marca da Morte)
var exposed_left := 0.0
var marked_left := 0.0           # Marca da Morte: explode em sombras se morrer marcado
var mark_power := 0.0
var _bleed_left := 0.0           # sangramento (Sangria, Teia de Aco): perde vida a cada meio segundo
var _bleed_damage := 1
var _bleed_tick := 0.5
var _drops: CPUParticles2D       # gotas vermelhas do sangramento


func _ready() -> void:
	info = KINDS[kind].duplicate()
	var hardy := Progress.life_factor(level) * (3.0 if champion else 1.0)
	var fierce := Progress.damage_factor(level) * (1.35 if champion else 1.0)
	hardy *= float(Progress.mode().life) * (1.8 if "robusto" in powers else 1.0)
	fierce *= float(Progress.mode().damage) * (1.4 if "furioso" in powers else 1.0)
	if "veloz" in powers:
		info.speed *= 1.45
		info.pause *= 0.75
	# Nas dificuldades altas os bichos andam e batem mais depressa.
	var haste: float = Progress.mode().get("speed", 1.0)
	info.speed *= haste
	info.pause /= haste
	info.windup /= sqrt(haste)
	info.life = roundi(info.life * hardy)
	info.damage = Vector2i(maxi(roundi(info.damage.x * fierce), 1), maxi(roundi(info.damage.y * fierce), 2))
	info.xp = roundi(info.xp * Progress.xp_factor(level) * (3.0 if champion else 1.0))
	if champion:
		info.xp = roundi(info.xp * (1.0 + 0.25 * maxi(powers.size() - 1, 0)))
		info.name = info.name + " Campeão"
		info.height *= 1.25
		info.radius *= 1.15
	if nick != "":
		info.name = nick
		info.life = roundi(info.life * 1.8)
		info.xp *= 2
	if title != "":
		info.name = title
		info.boss = true
		info.act2 = Campaign.act_of(Dungeon.current.get("id", "")) == 2
		info.heavy = true
		var big: bool = info.get("giant", false)
		info.life = roundi(info.life * (1.6 if big else (9.0 if info.life < 150 else 4.0)))
		info.damage = Vector2i(roundi(info.damage.x * 1.3), roundi(info.damage.y * 1.3))
		info.xp *= 5
		if not big:
			info.height *= 1.4
			info.radius *= 1.3
	if info.get("boss", false):
		info.life = roundi(info.life * BOSS_LIFE)
		info.speed = clampf(info.speed * BOSS_SPEED, BOSS_SPEED_RANGE.x, BOSS_SPEED_RANGE.y)
		info.pause *= BOSS_PAUSE
		info.windup *= BOSS_WINDUP
	if info.get("leap", false):
		_charge_in = randf_range(0.1, 0.8)      # o primeiro bote sai logo
	_solo_life = info.life
	info.life = roundi(_solo_life * Progress.party_life(crowd))
	life = info.life
	pos = home
	_wander = home
	_facing = randf() * TAU
	_turn_to = _facing
	if _sheet.is_empty():
		_sheet = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "monstros.json"))
	_timing = _sheet[kind]
	var wide: float = info.radius * Iso.PPM * 2.0
	_shadow.texture = Iso.spot(int(wide), int(wide * 0.55), Color(0, 0, 0, 0.6), 3)
	_shadow.z_index = -1
	add_child(_shadow)
	_sprite.texture = load(FOLDER + kind + ".png")
	_sprite.centered = false
	_sprite.region_enabled = true
	_sprite.offset = -Vector2(_timing.ancora[0], _timing.ancora[1])
	add_child(_sprite)
	_sprite.self_modulate = _tint()
	for power in powers:
		if AURAS.has(power):
			_add_aura(AURAS[power][1])
	if title != "":
		var aura := Sprite2D.new()           # luz da cor do chefe no chao
		aura.texture = Iso.spot(int(wide * 2.2), int(wide * 1.2), Color(Campaign.boss_color(title), 0.6), 6)
		aura.material = Iso.additive()
		aura.z_index = -1
		add_child(aura)
	if champion or (title != "" and not info.get("giant", false)):
		_sprite.scale = Vector2.ONE * (1.25 if champion else 1.4)
		_shadow.scale = _sprite.scale
	_show("idle", 0)
	position = Iso.place(pos)
	# Aparece aos poucos ao nascer.
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.7)


## Entrou ou saiu alguem do mapa: muda a vida maxima sem mudar o quanto da barra falta.
func set_crowd(players: int) -> void:
	if players == crowd:
		return
	crowd = players
	var before: float = info.life
	info.life = roundi(_solo_life * Progress.party_life(crowd))
	life *= info.life / before
	floor_life *= info.life / before


## O circulo no chao que mostra ate onde a aura fere.
func _add_aura(color: Color) -> void:
	var ring := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		ring.append(Iso.to_screen(Vector3(cos(a), 0, sin(a)) * AURA_RADIUS))
	var node := Node2D.new()
	node.z_index = -1
	node.draw.connect(func():
		node.draw_colored_polygon(ring, Color(color, 0.13))
		node.draw_polyline(ring, Color(color, 0.7), 2.0))
	add_child(node)
	_auras.append(node)


## Escudo de elite de pe agora? Na marionete vale o que o dono avisou.
static var relayed := false
## Dano que o heroi deste computador fez no Chefe Mundial desde o ultimo aviso (WorldBoss manda ao servidor).
static var world_damage := 0
## "Dano em chefes" do equipamento do heroi deste computador (0.3 = +30%).
static var boss_bonus := 0.0
## Reducao de dano do Chefe Mundial: menor com poucos herois na arena, maior com a arena cheia.
const WORLD_GUARD := Vector2(0.45, 0.8)   # [sozinho, com WORLD_FULL ou mais]
const WORLD_FULL := 10


## O quanto o Chefe Mundial ignora do dano, com `players` herois na arena.
static func world_guard(players: int) -> float:
	return lerpf(WORLD_GUARD.x, WORLD_GUARD.y, clampf((players - 1) / float(WORLD_FULL - 1), 0.0, 1.0))       # aplicando o golpe de um companheiro, que ja foi conferido la


## O chefe nao leva nada de quem esta do lado de fora da barreira dele.
func warded() -> bool:
	return not relayed and title != "" and world.dungeon != null and world.dungeon.arena != Vector3.INF \
			and not world.dungeon.world_boss and not hunters.is_empty() and hunters[0].fence == Vector3.INF


func shielded() -> bool:
	if dead or not "escudo" in powers:
		return false
	if puppet:
		return _net_flags & 8 != 0
	return fmod(_clock, SHIELD_EVERY) > SHIELD_EVERY - SHIELD_TIME


## Nomes dos poderes, para a barra de vida.
func power_names() -> String:
	return " · ".join(powers.map(func(power): return POWERS[power]))


## Acertou um golpe: o vampiro se cura.
func _fed() -> void:
	if "vampiro" in powers and not dead:
		life = minf(life + info.life * VAMPIRE_HEAL, info.life)


func _show(anim: String, index: int) -> void:
	var data: Dictionary = _timing.anims[anim]
	var count := int(data.quadros)
	# So vira o desenho quando passa com folga da divisa entre duas direcoes.
	if absf(angle_difference(_direction * TAU / 8.0, _facing)) > TAU / 16.0 + 0.14:
		_direction = Iso.direction(_facing, 8)
	var k := int(data.inicio) + _direction * count + clampi(index, 0, count - 1)
	var w := int(_timing.celula[0])
	var h := int(_timing.celula[1])
	var columns := int(_timing.colunas)
	_sprite.region_rect = Rect2((k % columns) * w, (k / columns) * h, w, h)


func hurt(amount: int, from: Vector3) -> void:
	if dead or warded():
		return
	if not relayed and info.get("boss", false) and boss_bonus > 0.0:
		amount = roundi(amount * (1.0 + boss_bonus))
	if not relayed and info.get("world", false):
		amount = maxi(roundi(amount * (1.0 - world_guard(crowd))), 1)
		world_damage += amount          # o placar do Chefe Mundial: so os golpes deste computador
	if puppet:
		_flash = 0.12
		life = maxf(life - amount, maxf(floor_life, 1.0))      # quem decide a morte e o dono
		link.call(self, "hurt", [amount, from])
		return
	life = maxf(life - amount, floor_life)
	_flash = 0.12
	rouse()
	for mate in horde:
		if is_instance_valid(mate) and not mate.dead:
			mate.rouse()
	var away := pos - from
	away.y = 0
	# Os grandes quase nao recuam.
	_push = away.normalized() * (0.8 if info.radius > 0.5 else 2.0)
	if life <= 0.0:
		_die()


## Chefe: para, encara o ponto e solta o gesto do golpe no fim da preparacao.
func cast(seconds: float, toward: Vector3) -> void:
	if dead or puppet:
		return
	_cast = seconds
	_cast_at = toward
	_windup = -1.0
	_charge = 0.0
	_cooldown = maxf(_cooldown, seconds + 0.4)


## Chefe: vai ate o ponto em `seconds` (0 = some e aparece la). No co-op quem move e o dono.
func rush(to: Vector3, seconds: float) -> void:
	if dead or puppet:
		return
	if seconds <= 0.0:
		pos = to
		position = Iso.place(pos)
		return
	_rush_from = pos
	_rush_to = to
	_rush_total = seconds
	_rush_left = seconds


## Atordoa e interrompe o golpe que estava sendo preparado.
func stun(seconds: float) -> void:
	if dead or warded():
		return
	if puppet:
		link.call(self, "stun", [seconds])
		return
	if info.get("boss", false):
		seconds *= BOSS_STUN
	_stun = maxf(_stun, seconds)
	_charge = 0.0
	_windup = -1.0
	_swing = -1.0


## Empurrao (os grandes quase nao saem do lugar).
func knock(direction: Vector3, force: float) -> void:
	if warded():
		return
	if puppet:
		link.call(self, "knock", [direction, force])
		return
	_push = direction.normalized() * force * (0.4 if info.radius > 0.5 else 1.0)


## Pega fogo: perde `damage` a cada meio segundo.
func burn(damage: int, seconds: float) -> void:
	if dead or warded():
		return
	if puppet:
		link.call(self, "burn", [damage, seconds])
		return
	# Renovar nao reinicia o relogio: senao, acertando sem parar, a queimadura nunca batia.
	if _burn_left <= 0.0:
		_burn_tick = 0.5
	_burn_left = seconds
	_burn_damage = maxi(damage, 1)
	if _embers == null:
		_embers = SkillFx.embers()
		_embers.position.y = -info.height * Iso.PPY * 0.45
		add_child(_embers)
	_embers.emitting = true


## Envenenado: perde `damage` a cada meio segundo, fica esverdeado e solta bolhas.
func poison(damage: int, seconds: float) -> void:
	if dead or warded():
		return
	if puppet:
		link.call(self, "poison", [damage, seconds])
		return
	_poison_left = maxf(_poison_left, seconds)
	_poison_damage = maxi(damage, _poison_damage if _poison_left > 0.0 else 1)
	if _bubbles == null:
		_bubbles = SkillFx.embers()
		_bubbles.color_ramp = SkillFx._ramp(Color(0.6, 1.0, 0.35), Color(0.1, 0.5, 0.1, 0.0))
		_bubbles.position.y = -info.height * Iso.PPY * 0.4
		add_child(_bubbles)
	_bubbles.emitting = true


## Recebe `share` a mais de dano por `seconds` (fica com o maior que estiver valendo).
func expose(share: float, seconds: float) -> void:
	if dead:
		return
	if exposed_left <= 0.0 or share >= exposed:
		exposed = share
	exposed_left = maxf(exposed_left, seconds)


func stunned() -> bool:
	return _stun > 0.0


## Multiplicador do dano que entra agora.
func taken_factor() -> float:
	return 1.0 + (exposed if exposed_left > 0.0 else 0.0)


## Sangra: perde `damage` a cada meio segundo; renovar com mais forca fica com o maior.
func bleed(damage: int, seconds: float) -> void:
	if dead or warded():
		return
	if puppet:
		link.call(self, "poison", [damage, seconds])
		return
	if _bleed_left <= 0.0:
		_bleed_tick = 0.5
		_bleed_damage = 1
	_bleed_left = maxf(_bleed_left, seconds)
	_bleed_damage = maxi(damage, _bleed_damage)
	if _drops == null:
		_drops = SkillFx.embers()
		_drops.color_ramp = SkillFx._ramp(Color(0.95, 0.12, 0.1), Color(0.4, 0.0, 0.0, 0.0))
		_drops.gravity = Vector2(0, 160)
		_drops.position.y = -info.height * Iso.PPY * 0.5
		add_child(_drops)
	_drops.emitting = true


func _bleeding(delta: float) -> void:
	if _bleed_left <= 0.0:
		return
	_bleed_left -= delta
	_bleed_tick -= delta
	if _bleed_tick <= 0.0:
		_bleed_tick += 0.5
		var amount := mini(_bleed_damage, ceili(life))
		life = maxf(life - amount, floor_life)
		scorched.emit(self, amount)
		if life <= 0.0:
			_die()
	if (_bleed_left <= 0.0 or dead) and _drops:
		_drops.emitting = false


func _poisoned(delta: float) -> void:
	if _poison_left <= 0.0:
		return
	_poison_left -= delta
	_poison_tick -= delta
	if _poison_tick <= 0.0:
		_poison_tick += 0.5
		var amount := mini(_poison_damage, ceili(life))
		life = maxf(life - amount, floor_life)
		scorched.emit(self, amount)
		if life <= 0.0:
			_die()
	if _poison_left <= 0.0 or dead:
		_poison_damage = 1
		if _bubbles:
			_bubbles.emitting = false


func _burning(delta: float) -> void:
	if _burn_left <= 0.0:
		return
	_burn_left -= delta
	_burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick += 0.5
		var amount := mini(_burn_damage, ceili(life))
		life = maxf(life - amount, floor_life)
		scorched.emit(self, amount)
		if life <= 0.0:
			_die()
	if _burn_left <= 0.0 or dead:
		_embers.emitting = false


func _die() -> void:
	dead = true
	for aura in _auras:
		aura.visible = false
	if _embers:
		_embers.emitting = false
	if _bubbles:
		_bubbles.emitting = false
	_sprite.self_modulate = _tint()
	died.emit(self)


func rouse() -> void:
	_angry = 6.0


## Chefe abaixo de metade da vida.
func enraged() -> bool:
	return info.get("boss", false) and life < info.life * 0.5


## A cor normal do bicho; o campeao e dourado.
func _tint() -> Color:
	if title != "":
		# O chefe tem a cor dos itens que solta.
		# No Ato 2 a tinta e mais leve, para os detalhes do desenho aparecerem.
		var strength := 0.45 if info.get("act2", false) else 0.8
		return Color.WHITE.lerp(Campaign.boss_color(title), strength) * Color(1.35, 1.35, 1.35)
	return Color(1.45, 1.15, 0.65) if champion else Color.WHITE


# -------------------------------------------------------------------- cerebro

func update_trail(delta: float) -> void:
	var share := clampf(life / info.life, 0.0, 1.0)
	# A espera so recomeca quando o branco ja tinha alcancado o vermelho: apanhando sem parar (o grupo
	# todo no chefe), recomecar a cada golpe congelava o branco e ele tomava a barra.
	if share < _trail_last and trail <= _trail_last + 0.001:
		_trail_hold = TRAIL_HOLD
	_trail_last = share
	_trail_hold -= delta
	if _trail_hold <= 0.0:
		trail = move_toward(trail, share, delta * TRAIL_SPEED)
	trail = maxf(trail, share)


func _process(delta: float) -> void:
	_clock += delta
	if dead:
		_rot(delta)
		return
	exposed_left = maxf(exposed_left - delta, 0.0)
	marked_left = maxf(marked_left - delta, 0.0)
	if puppet:
		_follow(delta)
		return
	_choose_quarry(delta)
	if _angry <= 0.0 and _burn_left <= 0.0 and _poison_left <= 0.0 and _bleed_left <= 0.0 and Iso.flat(quarry.pos, pos) > SLEEP:
		return
	_burning(delta)
	if dead:
		return
	_poisoned(delta)
	if dead:
		return
	_bleeding(delta)
	if dead:
		return
	_cooldown -= delta
	_angry -= delta
	_flash -= delta
	var look := _tint()
	if _burn_left > 0.0:
		look *= Color(1.5, 0.9 + 0.15 * sin(_clock * 22.0), 0.6)
	if _poison_left > 0.0:
		look *= Color(0.7, 1.35, 0.6)
	if shielded():
		look *= Color(0.55, 0.9, 1.9)
	_sprite.self_modulate = Color(2.4, 1.3, 1.1) if _flash > 0.0 else look
	_pace = 0.0

	var to_player: Vector3 = quarry.pos - pos
	var distance := to_player.length()
	var huntable: bool = quarry.state != Player.State.DEAD and quarry.pos.x >= Dungeon.SPLIT
	var from_home := pos.distance_to(home)
	# Quem avista o heroi chama a horda inteira.
	var sight: float = info.get("sight", SIGHT)
	if huntable and distance < sight and _angry <= 0.0:
		for mate in horde:
			if is_instance_valid(mate) and not mate.dead:
				mate.rouse()
		rouse()
	elif huntable and distance < sight:
		_angry = maxf(_angry, 1.0)
	# Folga na coleira e no alcance: na divisa o bicho ficava indo e voltando a cada quadro.
	var leash: float = info.get("leash", LEASH)
	if from_home > leash and distance > info.range:
		_returning = true
	elif from_home < leash - 3.0 or distance < info.range:
		_returning = false
	if distance <= info.range:
		_engaged = true
	elif distance > info.range + 0.3:
		_engaged = false
	var hunting: bool = huntable and (distance < sight or _angry > 0.0) and not _returning

	if _rush_left > 0.0:
		_rush_left -= delta
		# Arranca e freia (sem deslizar duro), com as pernas acompanhando.
		pos = _rush_from.lerp(_rush_to, smoothstep(0.0, 1.0, 1.0 - maxf(_rush_left, 0.0) / _rush_total))
		_pace = minf(Iso.flat(_rush_from, _rush_to) / _rush_total, info.speed * 3.0)
		_sprite.self_modulate *= Color(1.5, 1.15, 1.0)
		_look(_rush_to - _rush_from)
	elif _cast > 0.0:
		_cast -= delta
		_look(_cast_at - pos)
		if _cast <= info.windup and _swing < 0.0:
			_swing = 0.0
	elif _stun > 0.0:
		# Atordoado: so cambaleia, mais apagado.
		_stun -= delta
		_sprite.self_modulate *= Color(0.75, 0.8, 1.25)
	elif _windup >= 0.0:
		_windup += delta
		_look(to_player)
		if _windup >= info.windup:
			_windup = -1.0
			_strike(distance)
	elif _swing >= 0.0:
		pass                    # termina o movimento do golpe parado
	elif hunting:
		if info.get("kite", false) and distance < 2.6 and _cooldown > 0.7:
			_walk(pos - to_player.normalized() * 2.0, info.speed, delta)      # o arqueiro abre distancia
		elif _engaged:
			_charge = 0.0
			_look(to_player)
			if _cooldown <= 0.0:
				_windup = 0.0
				_swing = 0.0
				_cooldown = info.pause * (RAGE_PAUSE if enraged() else 1.0)
		else:
			var speed: float = info.speed * (RAGE_SPEED if enraged() else 1.0)
			# Investida: o chefe corpo a corpo encurta a distancia num arranque.
			if info.get("boss", false) and not info.get("ranged", false):
				_charge_in -= delta
				if _charge_in <= 0.0 and distance > 3.0:
					_charge = CHARGE_TIME
					_charge_in = CHARGE_WAIT * (RAGE_PAUSE if enraged() else 1.0)
				if _charge > 0.0:
					_charge -= delta
					speed = CHARGE_SPEED
					_sprite.self_modulate *= Color(1.5, 1.15, 1.0)
			elif info.get("leap", false):
				_charge_in -= delta
				if _charge_in <= 0.0 and distance > 2.4 and distance < 6.0:
					_charge = LEAP_TIME
					_charge_in = randf_range(LEAP_WAIT.x, LEAP_WAIT.y)
				if _charge > 0.0:
					_charge -= delta
					speed = info.speed * LEAP_SPEED
			_walk(quarry.pos, speed, delta)
	else:
		_wander_in -= delta
		if _wander_in <= 0.0:
			_wander_in = randf_range(3.0, 7.0)
			_wander = home + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
		if _returning:
			_walk(home, info.speed * 0.8, delta)
		elif pos.distance_to(_wander) > 0.3:
			var before := pos
			_walk(_wander, info.speed * 0.55, delta)
			# Passeio barrado por um objeto: desiste em vez de se debater contra ele.
			_blocked = _blocked + delta if before.distance_to(pos) < info.speed * 0.55 * delta * 0.2 else 0.0
			if _blocked > 0.3:
				_blocked = 0.0
				_wander = pos

	if _push.length() > 0.05:
		shift(_push * delta)
		_push = _push.move_toward(Vector3.ZERO, delta * 10.0)
	_facing = lerp_angle(_facing, _turn_to, 1.0 - exp(-12.0 * delta))
	_animate(delta)
	position = Iso.place(pos)


func _walk(goal: Vector3, speed: float, delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		# Caminho livre: vai reto. So calcula desvio quando ha algo no meio.
		if world.sight(pos, goal):
			_path = PackedVector3Array([pos, goal])
			_repath = 0.3 + randf() * 0.2
		elif world.take_budget():
			_path = world.path(pos, goal)
			_repath = 0.7 + randf() * 0.5
	while _path.size() > 1 and Iso.flat(_path[1], pos) < 0.15:
		_path.remove_at(1)
	if _path.size() < 2:
		return
	var step := _path[1] - pos
	step.y = 0
	_look(step)
	var stretch := Iso.stretch(step)
	shift(step.normalized() * minf(speed * stretch * delta, step.length()))
	_pace = speed * sqrt(stretch)


## Move sem sair do mapa onde esta nem atravessar objetos.
func shift(offset: Vector3) -> void:
	var next := world.step(pos, offset, BODY)
	var area := Dungeon.area().grow(-1.0)
	next.x = clampf(next.x, area.position.x, area.end.x)
	next.z = clampf(next.z, area.position.y, area.end.y)
	next.y = 0.0
	# O chefe nao sai da sala dele.
	if title != "" and world.dungeon != null and world.dungeon.arena != Vector3.INF:
		var out := Iso.flat(next, world.dungeon.arena)
		if out > world.dungeon.arena_radius - 0.6 and out > Iso.flat(pos, world.dungeon.arena):
			return
	pos = next


func _look(direction: Vector3) -> void:
	if Vector2(direction.x, direction.z).length() > 0.05:
		_turn_to = atan2(direction.x, direction.z)


func _animate(delta: float) -> void:
	if _swing >= 0.0:
		# O quadro do impacto cai exatamente no fim da preparacao.
		var rate: float = float(_timing.golpe) / info.windup
		_swing += delta
		var index := int(_swing * rate)
		if index < int(_timing.anims.attack.quadros):
			_show("attack", index)
			return
		_swing = -1.0
	if _pace > 0.0:
		_stride_hold = 0.15
		_stride_pace = _pace
	else:
		_stride_hold -= delta
	if _stride_hold > 0.0 and _stun <= 0.0:
		_phase = fposmod(_phase + _stride_pace * delta / info.stride, 1.0)
		_show("walk", int(_phase * int(_timing.anims.walk.quadros)))
	else:
		_show("idle", int(_clock * float(_timing.anims.idle.fps)) % int(_timing.anims.idle.quadros))


## Cai, fica um tempo no chao e some.
func _rot(delta: float) -> void:
	_gone += delta
	var count := int(_timing.anims.death.quadros)
	var index := int(_gone * float(_timing.anims.death.fps))
	_show("death", index)
	position = Iso.place(pos)
	if index >= count:
		_sprite.z_index = -1
	var fall := count / float(_timing.anims.death.fps)
	modulate.a = clampf(1.0 - (_gone - fall - CORPSE_TIME) / 1.4, 0.0, 1.0)
	_shadow.modulate.a = 0.4
	if modulate.a <= 0.0:
		queue_free()


func _strike(distance: float) -> void:
	var damage := randi_range(info.damage.x, info.damage.y)
	if info.get("ranged", false):
		_shoot(damage)
		return
	if kind == "podre":
		_cloud()
	if distance <= info.range + 0.35 and quarry.state != Player.State.DEAD:
		attacked.emit(damage, info.element, quarry)
		_fed()


## Projetil que voa ate onde o heroi estava; da para desviar.
func _shoot(damage: int) -> void:
	var arrow: bool = info.get("arrow", false)
	var color: Color = info.get("shot", Color(0.55, 0.8, 1.0))
	var shot := Orb.new()
	shot.color = color
	shot.arrow = arrow
	var toward: Vector3 = (quarry.pos - pos).normalized()
	var origin: Vector3 = pos + Vector3.UP * info.height * 0.65 + toward * 0.6
	var aim: Vector3 = quarry.pos + Vector3.UP * 1.0
	shot.from = origin
	shot.to = aim
	shot.duration = origin.distance_to(aim) / ((13.0 if arrow else 10.0) * (1.4 if info.get("boss", false) else 1.0))
	var element: String = info.element
	var hero = quarry
	# Preso ao heroi, para o disparo continuar valendo mesmo se o atirador morrer.
	shot.arrived.connect(func():
		if is_instance_valid(hero) and hero.state != Player.State.DEAD and Iso.flat(hero.pos, aim) < 0.75:
			attacked.emit(damage, element, hero)
			if is_instance_valid(self):
				_fed())
	world.stage.add_child(shot)
	if not arrow:
		world.add_light(Vector3.ZERO, color, 2.5, 0.8, shot)


# ---------------------------------------------------------------------- co-op

## Caca o heroi vivo mais perto.
func _choose_quarry(delta: float) -> void:
	_retarget -= delta
	if is_instance_valid(quarry) and _retarget > 0.0:
		return
	_retarget = 0.4
	var best = null
	var nearest := INF
	for hunter in hunters:
		if not is_instance_valid(hunter) or hunter.state == Player.State.DEAD or (hunter is RemoteHero and not hunter.ready_to_hunt()):
			continue
		var distance := Iso.flat(hunter.pos, pos)
		if distance < nearest:
			nearest = distance
			best = hunter
	if best != null:
		quarry = best
	elif not is_instance_valid(quarry):
		quarry = hunters[0]


const SNAPSHOT := 7               # quantos numeros tem o aviso de um bicho


## [numero, x, z, direcao, vida, golpeando, efeitos]
func snapshot() -> PackedFloat32Array:
	var flags := int(_stun > 0.0) + 2 * int(_burn_left > 0.0) + 4 * int(_poison_left > 0.0) + 8 * int(shielded())
	return PackedFloat32Array([slot, pos.x, pos.z, _turn_to, life, float(_swing >= 0.0), flags])


func apply_snapshot(data: PackedFloat32Array) -> void:
	var next := Vector3(data[1], 0, data[2])
	# O aviso chega 12 vezes por segundo: quem anda continua andando entre um e outro.
	if _net_pos != Vector3.INF and Iso.flat(next, _net_pos) > 0.02:
		_net_moving = 0.25
	_net_pos = next
	_turn_to = data[3]
	if data[4] < life:
		_flash = 0.12
	life = data[4]
	if data[5] > 0.0 and _swing < 0.0:
		_swing = 0.0
	_net_flags = int(data[6])


## O dono avisou que este bicho caiu.
func fall(at: Vector3) -> void:
	if dead:
		return
	pos = at
	position = Iso.place(pos)
	life = 0.0
	_die()


## Marionete: anda ate onde o dono disse que esta.
func _follow(delta: float) -> void:
	_flash -= delta
	_pace = 0.0
	if _net_pos != Vector3.INF:
		var gap := Iso.flat(pos, _net_pos)
		if gap > 4.0:
			pos = _net_pos
		elif gap > 0.01:
			pos = pos.lerp(_net_pos, 1.0 - exp(-12.0 * delta))
	_net_moving -= delta
	if _net_moving > 0.0:
		_pace = info.speed
	var look := _tint()
	if _net_flags & 1:
		look *= Color(0.75, 0.8, 1.25)
	if _net_flags & 2:
		look *= Color(1.5, 0.9, 0.6)
	if _net_flags & 4:
		look *= Color(0.7, 1.35, 0.6)
	if _net_flags & 8:
		look *= Color(0.55, 0.9, 1.9)
	_sprite.self_modulate = Color(2.4, 1.3, 1.1) if _flash > 0.0 else look
	_facing = lerp_angle(_facing, _turn_to, 1.0 - exp(-12.0 * delta))
	_animate(delta)
	position = Iso.place(pos)


## Nuvem podre do soldado.
func _cloud() -> void:
	var spores := CPUParticles2D.new()
	spores.position = Iso.to_screen(pos + Vector3(sin(_facing), 0, cos(_facing)) * 0.6 + Vector3.UP * 1.1)
	spores.one_shot = true
	spores.amount = 40
	spores.lifetime = 0.8
	spores.explosiveness = 0.95
	spores.spread = 180.0
	spores.initial_velocity_min = 12.0
	spores.initial_velocity_max = 40.0
	spores.damping_min = 30.0
	spores.damping_max = 55.0
	spores.gravity = Vector2(0, 8)
	spores.scale_amount_min = 1.0
	spores.scale_amount_max = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.6, 0.3, 0.8, 0.9))
	fade.set_color(1, Color(0.3, 0.15, 0.4, 0.0))
	spores.color_ramp = fade
	spores.z_index = 2
	world.add_child(spores)
	spores.emitting = true
	spores.create_tween().tween_callback(spores.queue_free).set_delay(1.2)
