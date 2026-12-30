class_name Career
## Regras da carreira: patentes, dificuldades, preços, equipamentos e recompensas.
## O que o jogador já ganhou e comprou fica em progress.gd.

## Experiência necessária para cada patente.
const RANKS: Array[Dictionary] = [
	{"title": "Recruta", "xp": 0}, {"title": "Soldado", "xp": 600}, {"title": "Cabo", "xp": 1500},
	{"title": "3º Sargento", "xp": 2800}, {"title": "2º Sargento", "xp": 4500}, {"title": "1º Sargento", "xp": 6600},
	{"title": "Subtenente", "xp": 9200}, {"title": "2º Tenente", "xp": 12300}, {"title": "1º Tenente", "xp": 16000},
	{"title": "Capitão", "xp": 20500}, {"title": "Major", "xp": 26000}, {"title": "Tenente-coronel", "xp": 32500},
	{"title": "Coronel", "xp": 40000}, {"title": "General", "xp": 50000},
]

## `hurt`: dano sofrido, também por veículos e pelo porta-aviões. `aim`: erro de mira do inimigo.
## `notice`: tempo até notarem o jogador. `shooters`: soldados que atiram ao mesmo tempo.
## `regen`: espera até a vida voltar. `pay`: experiência e dinheiro da missão.
const LEVELS: Array[Dictionary] = [
	{"title": "Recruta", "about": "Inimigos lentos e com pontaria ruim. Recompensa de 70%.",
		"hurt": 0.6, "aim": 1.4, "notice": 1.4, "shooters": 1, "regen": 0.7, "pay": 0.7},
	{"title": "Soldado", "about": "O equilíbrio original do jogo. Recompensa de 100%.",
		"hurt": 1.0, "aim": 1.0, "notice": 1.0, "shooters": 2, "regen": 1.0, "pay": 1.0},
	{"title": "Veterano", "about": "Mais dano, mais pontaria e três atirando ao mesmo tempo. Recompensa de 140%.",
		"hurt": 1.25, "aim": 0.85, "notice": 0.8, "shooters": 3, "regen": 1.2, "pay": 1.4},
	{"title": "Elite", "about": "Eles notam depressa, erram pouco, e a vida demora a voltar. Recompensa de 200%.",
		"hurt": 1.55, "aim": 0.7, "notice": 0.65, "shooters": 4, "regen": 1.5, "pay": 2.0},
]

## Preço e patente mínima de cada arma, na ordem de Gun.PRIMARIES. O fuzil é de todos.
const GUNS: Array[Dictionary] = [
	{"price": 0, "rank": 0}, {"price": 800, "rank": 0}, {"price": 2000, "rank": 2},
	{"price": 2200, "rank": 2}, {"price": 3500, "rank": 3},
]
## Preço das peças da bancada, na ordem de GunMods.SLOTS. A primeira de cada encaixe vem com a arma.
const PARTS := {"cano": [0, 600, 500], "mira": [0, 700], "carregador": [0, 600], "pintura": [0, 150, 150, 150, 150]}
## Equipamento permanente: depois de comprado, vale em todas as missões.
const GEAR: Array[Dictionary] = [
	{"id": "cinto", "title": "Cinto de granadas", "about": "Leva cinco granadas em vez de três.", "price": 900, "rank": 1},
	{"id": "mochila", "title": "Mochila de munição", "about": "Metade a mais de reserva para a arma principal.", "price": 1000, "rank": 1},
	{"id": "socorros", "title": "Primeiros socorros", "about": "A pé, a vida volta em 60% do tempo.", "price": 1300, "rank": 2},
	{"id": "colete", "title": "Colete reforçado", "about": "A pé, 20% menos dano sofrido.", "price": 1800, "rank": 3},
	{"id": "blindagem", "title": "Blindagem extra", "about": "20% mais resistência em todos os seus veículos.", "price": 2500, "rank": 4},
	{"id": "oficina", "title": "Equipe de reparos", "about": "Seus veículos começam a se reparar em 4 s, e mais rápido.", "price": 2500, "rank": 5},
]

## Experiência e dinheiro, nesta ordem. Só os da missão seguem a dificuldade.
const PAY_CLEAR := Vector2i(400, 300)
const PAY_STAR := Vector2i(100, 100)
const PAY_KILL := Vector2i(10, 5)
const PAY_HEAD := Vector2i(5, 5)
const PAY_WRECK := Vector2i(25, 20)
## Primeira vitória em cada combinação de missão, período e dificuldade.
const PAY_FIRST := Vector2i(300, 200)
const PAY_SECRET := Vector2i(150, 200)
const PAY_DOSSIER := Vector2i(50, 100)
const MEDAL_CASH := 150

## Provas do treinamento de veículos: tempo, em segundos, para ouro, prata e bronze.
const TRIALS := {"tanque": [110.0, 150.0, 210.0], "helicoptero": [100.0, 135.0, 195.0], "caca": [110.0, 150.0, 210.0]}
const GRADES: Array[String] = ["Ouro", "Prata", "Bronze"]
const PROMOTION_CASH := 200


static func rank_at(xp: int) -> int:
	var at := 0
	for i in RANKS.size():
		if xp >= RANKS[i].xp:
			at = i
	return at


## Quanto falta para a próxima patente, de 0 a 1.
static func rank_share(xp: int) -> float:
	var at := rank_at(xp)
	if at == RANKS.size() - 1:
		return 1.0
	return inverse_lerp(RANKS[at].xp, RANKS[at + 1].xp, xp)


## Número com ponto a cada milhar.
static func number(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return ("-" if n < 0 else "") + out


static func cash(n: int) -> String:
	return "$ " + number(n)


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## Posição em GRADES do tempo de uma prova, ou -1 abaixo do bronze ou sem tempo.
static func grade(trial: String, seconds: float) -> int:
	if seconds <= 0.0:
		return -1
	for i in GRADES.size():
		if seconds <= TRIALS[trial][i]:
			return i
	return -1


## Tempo de prova, com décimos.
static func lap(seconds: float) -> String:
	var tenths := int(seconds * 10.0)
	return "%d:%02d,%d" % [tenths / 600, tenths / 10 % 60, tenths % 10]


static func gun_id(index: int) -> String:
	return "arma_%d" % index


static func part_id(index: int, slot: String, part: int) -> String:
	return "peca_%d_%s_%d" % [index, slot, part]


## Itens da recompensa de uma vitória: {text, pay}, com `pay` já na dificuldade escolhida.
static func mission_pay(level: int, stars: int, numbers: Dictionary, first: bool) -> Array[Dictionary]:
	var scale: float = LEVELS[level].pay
	var lines: Array[Dictionary] = []
	var add := func(text: String, pay: Vector2i, times: int) -> void:
		if times > 0:
			lines.append({"text": text, "pay": Vector2i((Vector2(pay * times) * scale).round())})
	add.call("Missão cumprida  ·  " + LEVELS[level].title, PAY_CLEAR, 1)
	add.call("Estrelas: %d" % stars, PAY_STAR, stars)
	var kills: int = numbers.get("kills", 0)
	var heads: int = numbers.get("headshots", 0)
	var wrecks: int = numbers.get("wrecks", 0)
	add.call("Inimigos abatidos: %d" % kills, PAY_KILL, kills)
	add.call("Tiros na cabeça: %d" % heads, PAY_HEAD, heads)
	add.call("Veículos e canhões: %d" % wrecks, PAY_WRECK, wrecks)
	if first:
		add.call("Primeira vez neste período e dificuldade", PAY_FIRST, 1)
	return lines
