class_name MissionList
## Missões disponíveis: textos dos menus e qual mapa e roteiro cada uma usa.
## As teclas entram como {interact}: ver Settings.hint().

const Night := preload("res://scripts/night.gd")

const ON_FOOT := "{move}  mover      {sprint+}  correr      {crouch+}  agachar      {jump+}  pular\n{fire+}  atirar      {aim+}  mirar      {reload+}  recarregar      {grenade+}  granada\n{weapon_1}, {weapon_2} ou {weapon_swap}  trocar de arma      {interact+}  usar      Esc  pausar"
const IN_TANK := "{move}  dirigir      Mouse  mirar      {fire+}  canhão      {machine_gun+}  metralhadora\n{weapon_1}, {weapon_2}  explosiva e perfurante      {grenade+}  fumaça      {aim+}  luneta\n{camera+}  câmera externa      {interact+}  entrar e sair      Esc  pausar"

const IN_CHOPPER := "{move}  voar      Mouse  apontar      {jump+}  subir      {crouch+}  descer\n{fire+}  metralhadora      {aim+}  foguetes      {grenade+}  iscas      {sprint+}  impulso\n{camera+}  câmera externa      {interact+}  entrar e sair (pousado)      Esc  pausar"

const IN_JET := "Mouse  apontar o nariz      {move_forward+}  acelerar      {move_back+}  frear      {move_left} {move_right}  deslizar\n{fire+}  canhão      {aim+}  míssil, com o alvo travado      {grenade+}  iscas      {sprint+}  curva fechada\n{camera+}  câmera externa      {interact+}  entrar e sair (pousado)      Esc  pausar"

## `loadout`: a missão tem trechos a pé, e o menu deixa escolher a arma.
const ALL: Array[Dictionary] = [
	{
		"title": "Missão 1 · Deserto", "feature": "Infantaria", "loadout": true,
		"text": "Um grupo armado coordena ataques a partir de um acampamento. Acerte a antena de rádio com a bazuca ou use uma granada ou carga explosiva na base. Pegue os documentos na casa do oficial e fuja para a zona de pouso. Não é preciso eliminar todos.",
		"hint": "Os inimigos ouvem os tiros de longe. A pistola silenciada permite entrar sem alarde.",
		"night_hint": "A areia reduz o alcance de visão dos guardas. Agache-se e use a pistola silenciada para evitar o alarme.",
		"controls": ON_FOOT, "weather": Night.SAND,
		"order": "Derrube a antena e pegue os documentos",
		"won": "Rádio destruído e documentos a salvo.",
		"lost": "Os documentos continuam nas mãos do inimigo.",
	},
	{
		"title": "Missão 2 · Planície", "feature": "Tanque", "loadout": true,
		"text": "O inimigo montou uma linha de canhões antitanque na planície. Assuma o tanque, destrua os canhões, resista ao contra-ataque e derrube o posto de comando ao norte.",
		"hint": "A blindagem é forte na frente e fraca atrás. Use as colinas para esconder o casco e recarregar.",
		"night_hint": "Use a luneta para identificar os canhões na neblina. Proteja o casco atrás das colinas enquanto recarrega.",
		"controls": IN_TANK, "weather": Night.FOG,
		"order": "Entre no tanque",
		"won": "A linha inimiga foi rompida.",
		"lost": "A linha inimiga continua de pé.",
	},
	{
		"title": "Missão 3 · Selva", "feature": "Helicóptero", "loadout": true,
		"text": "Uma equipe nossa está cercada na selva, e três radares impedem o resgate. Assuma o helicóptero, destrua os radares, pouse para embarcar a equipe e volte para a base.",
		"hint": "Use as curvas do rio para se esconder dos radares. Solte iscas quando o alarme acelerar. A equipe está a oeste da ponte vermelha.",
		"night_hint": "A chuva não afeta os radares. Use as iscas. As luzes verdes marcam o resgate e as amarelas indicam onde pousar na base.",
		"controls": IN_CHOPPER, "weather": Night.RAIN,
		"order": "Entre no helicóptero",
		"won": "Radares destruídos e equipe a salvo.",
		"lost": "A equipe continua cercada na selva.",
	},
	{
		"title": "Missão 4 · Mar", "feature": "Caça",
		"text": "O inimigo localizou o nosso porta-aviões. Decole, derrube os bombardeiros antes que eles o alcancem, afunde o navio que comanda o ataque e pouse de volta no convés.",
		"hint": "Os bombardeiros são a prioridade: os caças só querem distrair você. Mantenha o alvo perto da mira para travar os mísseis.",
		"night_hint": "Priorize os bombardeiros. Na volta, alinhe-se com as luzes azuis do convés e segure {move_back} quando receber o aviso.",
		"controls": IN_JET, "weather": Night.SEA,
		"order": "Entre no caça",
		"won": "O porta-aviões está a salvo.",
		"lost": "O ataque ao porta-aviões continua.",
		"wrecks": "Aeronaves e navios",
	},
	{
		"title": "Operação Sombra", "feature": "Infiltração", "loadout": true,
		"night_only": true, "weather": Night.STORM, "controls": ON_FOOT,
		"text": "Entre sozinho no depósito de comunicações. Use o visor para localizar os dois terminais infravermelhos. Copie os dados na ordem que preferir e volte ao caminhão de extração.",
		"night_hint": "Mantenha o visor ligado durante a cópia. Agache-se e use a pistola silenciada. Se um guarda der o alarme, virão reforços.",
		"order": "Pressione {night_vision} para localizar os terminais",
		"won": "Dados recuperados. Extração concluída.",
		"lost": "Os dados não chegaram à equipe de extração.",
	},
	{
		"title": "Cidade Sitiada", "feature": "Combate urbano", "loadout": true,
		"controls": ON_FOOT, "weather": Night.FOG,
		"text": "A Legião mantém três civis no mercado, na clínica e no cinema. Liberte os reféns em qualquer ordem e escolte todos até o caminhão ao sul. Se um civil morrer, a operação fracassa.",
		"hint": "Segure {interact} junto a cada refém. Use as vielas e as portas dos fundos para escapar do atirador. Cuidado com o fogo cruzado e as granadas.",
		"night_hint": "Segure {interact} junto a cada refém. Siga os letreiros na neblina e procure as luzes verdes do caminhão. Evite explosivos perto dos civis.",
		"order": "Liberte os três reféns e leve-os ao caminhão",
		"won": "Os três reféns embarcaram em segurança.",
		"lost": "A equipe não conseguiu retirar todos os reféns.",
	},
	{
		"title": "Operação Zona Morta", "feature": "Sobrevivência", "loadout": true,
		"night_only": true, "optional": true, "weather": Night.STORM, "controls": ON_FOOT,
		"text": "Ilha do Farol, 02h30. Pegue o cartão na delegacia e ligue o gerador. Recupere a amostra no laboratório e volte ao heliponto pela mata ou de caminhão. Defenda o pouso por dois minutos.",
		"night_hint": "O grito causa mutações. Atire quando a garganta brilhar. Use a sirene do farol para desviar a horda. O Paciente Zero se cura escondido. Mire no peito luminoso ou fuja.",
		"order": "Procure a delegacia e o gerador. Use {night_vision} para enxergar na neblina.",
		"won": "Equipe extraída com a amostra.",
		"lost": "A ilha continua em quarentena.",
	},
]


static func make_world(index: int) -> World:
	match index:
		Game.BASE: return BaseWorld.new()
		0: return DesertWorld.new()
		1: return PlainsWorld.new()
		2: return JungleWorld.new()
		3: return SeaWorld.new()
		5: return CityWorld.new()
		6: return QuarantineWorld.new()
	return ShadowWorld.new()


static func make_mission(index: int) -> Mission:
	match index:
		Game.BASE: return BaseMission.new()
		0: return DesertMission.new()
		1: return PlainsMission.new()
		2: return JungleMission.new()
		3: return SeaMission.new()
		5: return CityMission.new()
		6: return QuarantineMission.new()
	return ShadowMission.new()
