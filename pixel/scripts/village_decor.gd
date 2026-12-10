class_name VillageDecor
extends RefCounted
## O que da para colocar na vila pelo editor de mapa (F4).

const GROUPS := ["Enfeites", "Plantas", "Pedras", "Luzes", "Casas", "Monumentos"]
## Folhagens: na camada "Frente" e sem nada atras, ficam rente ao chao para nao cobrir quem passa.
const LEAVES := ["samambaia0", "samambaia1", "samambaia2", "vila/flores", "floresazuis0", "rosas0", "cogumelo0",
		"arbusto0", "arbusto2", "arbusto3", "arbusto5"]
## Altos: ficam transparentes quando o heroi passa por tras.
const TALL := ["vila/casa", "vila/cavaleiro", "vila/obelisco", "vila/fonte", "vila/santo", "vila/torre", "vila/arco_ruina"]

## desenho: [nome, grupo, raio que barra (0 = passa), largura da sombra (px), apoio (fracao da altura; 0 = no pe)]
const ITEMS := {
	"vila/caixotes": ["Caixotes", "Enfeites", 0.75, 66, 0.2],
	"vila/carroca": ["Carroça", "Enfeites", 0.8, 68, 0.2],
	"vila/feno": ["Feno", "Enfeites", 0.75, 64, 0.2],
	"vila/lenha": ["Lenha", "Enfeites", 0.55, 52, 0.2],
	"vila/carrinho": ["Carrinho de mão", "Enfeites", 0.55, 44, 0.18],
	"vila/barril": ["Barril", "Enfeites", 0.4, 30, 0.14],
	"vila/sacos": ["Sacos de grão", "Enfeites", 0.5, 40, 0.18],
	"vila/cestos": ["Cestos", "Enfeites", 0.6, 54, 0.2],
	"vila/mesa": ["Mesa", "Enfeites", 0.55, 44, 0.2],
	"vila/banco": ["Banco", "Enfeites", 0.6, 52, 0.2],
	"vila/bebedouro": ["Bebedouro", "Enfeites", 0.6, 44, 0.25],
	"vila/horta": ["Horta", "Enfeites", 0.9, 58, 0.28],
	"vila/varal": ["Varal", "Enfeites", 0.35, 60, 0.1],
	"vila/armas": ["Armeiro", "Enfeites", 0.7, 54, 0.15],
	"vila/estandarte": ["Estandarte", "Enfeites", 0.25, 28, 0.08],
	"vila/cerca": ["Cerca", "Enfeites", 0.7, 54, 0.2],
	"vila/placa": ["Placa", "Enfeites", 0.2, 34, 0.2],
	"vila/santuario": ["Santuário", "Enfeites", 0.8, 70, 0.2],
	"espantalho": ["Espantalho", "Enfeites", 0.3, 30, 0.0],
	"barricada0": ["Barricada", "Enfeites", 0.55, 36, 0.0],

	"samambaia0": ["Moita", "Plantas", 0.0, 0, 0.0],
	"samambaia1": ["Folhagem", "Plantas", 0.0, 0, 0.0],
	"samambaia2": ["Moita florida", "Plantas", 0.0, 0, 0.0],
	"vila/flores": ["Canteiro", "Plantas", 0.0, 0, 0.2],
	"vila/vaso": ["Vaso", "Plantas", 0.3, 26, 0.1],
	"floresazuis0": ["Flores azuis", "Plantas", 0.0, 0, 0.0],
	"rosas0": ["Flores roxas", "Plantas", 0.0, 0, 0.0],
	"cogumelo0": ["Cogumelo", "Plantas", 0.0, 0, 0.0],
	"arbusto0": ["Broto", "Plantas", 0.0, 0, 0.0],
	"arbusto2": ["Arbusto", "Plantas", 0.38, 0, 0.0],
	"arbusto3": ["Arbusto grande", "Plantas", 0.38, 0, 0.0],
	"arbusto5": ["Arbusto cheio", "Plantas", 0.38, 0, 0.0],
	"arvore0": ["Árvore 1", "Plantas", 0.4, 60, 0.0],
	"arvore1": ["Árvore 2", "Plantas", 0.4, 60, 0.0],
	"arvore2": ["Árvore 3", "Plantas", 0.4, 60, 0.0],
	"arvore3": ["Árvore 4", "Plantas", 0.4, 60, 0.0],
	"pinheiro0": ["Pinheiro", "Plantas", 0.35, 28, 0.0],
	"seca0": ["Árvore seca", "Plantas", 0.3, 30, 0.0],
	"toco0": ["Toco", "Plantas", 0.4, 28, 0.0],

	"vila/pedra": ["Pedra com musgo", "Pedras", 0.6, 46, 0.12],
	"rocha0": ["Rocha grande", "Pedras", 0.7, 56, 0.0],
	"rocha3": ["Rocha", "Pedras", 0.6, 46, 0.0],
	"seixo0": ["Seixo", "Pedras", 0.0, 0, 0.0],
	"menir0": ["Menir", "Pedras", 0.45, 30, 0.0],
	"mureta0": ["Mureta", "Pedras", 0.45, 32, 0.0],
	"coluna0": ["Coluna caída", "Pedras", 0.45, 34, 0.0],
	"pilar": ["Pilar", "Pedras", 0.45, 40, 0.0],
	"estatua": ["Estátua", "Pedras", 0.72, 52, 0.0],
	"vila/anjo": ["Anjo", "Pedras", 0.6, 44, 0.0],
	"lapide0": ["Lápide 1", "Pedras", 0.28, 22, 0.0],
	"lapide1": ["Lápide 2", "Pedras", 0.28, 22, 0.0],

	"lampiao": ["Poste de luz", "Luzes", 0.2, 22, 0.0],
	"braseiro": ["Braseiro", "Luzes", 0.35, 26, 0.0],
	"vila/fogueira": ["Fogueira", "Luzes", 0.5, 40, 0.3],
	"candelabro0": ["Candelabro", "Luzes", 0.3, 24, 0.0],
	"velas0": ["Velas", "Luzes", 0.0, 0, 0.0],

	"vila/casa": ["Casa", "Casas", 0.0, 156, 0.0],
	"vila/barraca": ["Barraca", "Casas", 1.1, 110, 0.0],
	"vila/torre": ["Torre de vigia", "Casas", 1.4, 96, 0.1],
	"vila/banca_paes": ["Banca de pães", "Casas", 1.6, 104, 0.12],
	"vila/tenda": ["Tenda", "Casas", 1.4, 92, 0.14],
	"vila/galinheiro": ["Galinheiro", "Casas", 0.8, 58, 0.15],

	"vila/cavaleiro": ["Cavaleiro", "Monumentos", 1.4, 92, 0.1],
	"vila/obelisco": ["Obelisco rúnico", "Monumentos", 1.1, 78, 0.1],
	"vila/fonte": ["Fonte", "Monumentos", 1.8, 112, 0.16],
	"vila/memorial": ["Memorial", "Monumentos", 1.6, 104, 0.14],
	"vila/santo": ["Santa da lanterna", "Monumentos", 1.2, 84, 0.1],
	"vila/arco_ruina": ["Arco em ruínas", "Monumentos", 0.0, 0, 0.1],
	"vila/gargula": ["Gárgula", "Monumentos", 0.7, 54, 0.08],

	"vila/mural": ["Mural de avisos", "Enfeites", 0.5, 48, 0.08],
	"vila/flores_carro": ["Carro de flores", "Enfeites", 0.8, 62, 0.15],
	"vila/toras": ["Toras", "Enfeites", 0.8, 58, 0.18],
	"vila/poste_duplo": ["Poste duplo", "Luzes", 0.25, 28, 0.08],
}

## desenho: [cor, raio, forca, treme, de onde sai]
const LIGHTS := {
	"lampiao": [Color(1.0, 0.72, 0.38), 4.5, 0.9, true, Vector3.ZERO],
	"braseiro": [Color(1.0, 0.6, 0.28), 4.0, 0.9, true, Vector3.ZERO],
	"vila/fogueira": [Color(1.0, 0.55, 0.2), 4.0, 0.9, true, Vector3.ZERO],
	"candelabro0": [Color(1.0, 0.82, 0.45), 3.0, 0.8, true, Vector3.ZERO],
	"velas0": [Color(1.0, 0.7, 0.35), 2.0, 0.6, true, Vector3.ZERO],
	"vila/santuario": [Color(1.0, 0.7, 0.35), 3.0, 0.7, true, Vector3(0, 0, 0.3)],
	"vila/casa": [Color(1.0, 0.68, 0.32), 4.0, 0.75, false, Vector3(0.6, 0, 0.5)],
	"vila/poste_duplo": [Color(1.0, 0.72, 0.38), 5.5, 1.0, true, Vector3.ZERO],
	"vila/obelisco": [Color(0.35, 0.7, 1.0), 3.5, 0.8, false, Vector3(0, 0, 0.4)],
	"vila/santo": [Color(1.0, 0.75, 0.4), 4.0, 0.8, true, Vector3(0.8, 0, 0.3)],
	"vila/memorial": [Color(1.0, 0.7, 0.35), 3.0, 0.7, true, Vector3(0, 0, 0.4)],
	"vila/fonte": [Color(0.45, 0.7, 1.0), 3.5, 0.5, false, Vector3(0, 0, 0.5)],
	"vila/banca_paes": [Color(1.0, 0.75, 0.4), 3.5, 0.7, false, Vector3(0, 0, 0.4)],
}


static func tint(sprite: String) -> Color:
	if sprite == "vila/casa":
		return Color(0.56, 0.55, 0.68)
	if sprite.begins_with("vila/") and sprite != "vila/anjo" and sprite != "vila/barraca":
		return Color(0.86, 0.84, 0.88)
	return Color(0.72, 0.72, 0.8)
