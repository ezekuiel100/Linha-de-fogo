class_name Secrets
## Estrelas, objetivos secretos e dossiês de cada missão, na ordem de MissionList.ALL.

## `par`: tempo da segunda estrela, em segundos.
## A terceira usa uma das regras: `low` (a vida, sua ou do veículo, nunca abaixo desta parte),
## `ward` (o que a missão protege termina com esta parte da vida) ou `quiet` (sem alarme).
## `secrets`: a pista aparece desde o início, e o objetivo, só depois de cumprido.
## `dossiers`: `at` é x, altura sobre o terreno e z.
const ALL: Array[Dictionary] = [
	{
		"par": 420.0, "feat": "Nunca fique com menos de 50% da vida", "low": 0.5,
		"secrets": [
			{"title": "Linha muda", "clue": "Um oficial morto não telefona", "text": "Elimine o oficial antes que ele consiga reforços"},
			{"title": "Mãos leves", "clue": "Papéis não fazem barulho", "text": "Pegue os documentos antes de qualquer alarme"},
		],
		"dossiers": [
			{"title": "Folha de pagamento", "clue": "Na aldeia, sobre a mesa da casa a oeste do poço", "at": Vector3(-52.25, 0.8, 79.6),
				"text": "A Legião Cinzenta paga mercenários de três países. Todos os recibos levam o mesmo carimbo: um corvo."},
			{"title": "Carta não enviada", "clue": "Nas ruínas do forte, no morro ao norte do acampamento", "at": Vector3(-36.5, 0.0, -103.0),
				"text": "\"Disseram que era só vigiar uma antena. Agora falam em afundar um navio.\""},
			{"title": "Rota dos caminhões", "clue": "No depósito a leste, entre os contêineres e os tanques", "at": Vector3(106.0, 0.0, -46.5),
				"text": "Peças de canhão saem do deserto toda terça-feira, rumo à planície."},
		],
	},
	{
		"par": 300.0, "feat": "Nunca fique com menos de 40% da vida ou da blindagem", "low": 0.4,
		"secrets": [
			{"title": "Golpe direto", "clue": "O posto de comando não precisa ser o último", "text": "Destrua o posto de comando antes do último canhão"},
			{"title": "Caçador de aço", "clue": "Blindados também caem para quem está a pé", "text": "Destrua um blindado estando fora de qualquer veículo"},
		],
		"dossiers": [
			{"title": "Diário do fazendeiro", "clue": "Na casa da fazenda a sudoeste", "at": Vector3(-61.1, 0.8, 67.5),
				"text": "\"Levaram o trator e deixaram um canhão no lugar. O chefe deles nunca tira as luvas.\""},
			{"title": "Mapa rasgado", "clue": "Na casa da fazenda a sudeste", "at": Vector3(46.85, 0.8, 80.9),
				"text": "Três círculos vermelhos no meio da selva, com a legenda \"olhos do Corvo\"."},
			{"title": "Último relato", "clue": "Junto ao tanque queimado, perto da estrada, depois dos canhões", "at": Vector3(-1.0, 0.0, -71.0),
				"text": "A tripulação viu a linha ser montada em duas noites. O pedido de socorro nunca foi transmitido."},
		],
	},
	{
		"par": 360.0, "feat": "Nunca fique com menos de 30% da vida ou da fuselagem", "low": 0.3,
		"secrets": [
			{"title": "Céu limpo", "clue": "Os radares não são a única ameaça em terra", "text": "Destrua todos os antiaéreos e lançadores de mísseis"},
			{"title": "Duelo", "clue": "Nem todo inimigo deve ficar para trás", "text": "Abata o helicóptero inimigo antes de pousar na base"},
		],
		"dossiers": [
			{"title": "Lista de peças", "clue": "Atrás do contêiner da nossa base", "at": Vector3(-38.5, 0.0, 174.5),
				"text": "Alguém da nossa base encomendou peças de radar para a selva. A assinatura foi arrancada."},
			{"title": "Manual do radar", "clue": "Atrás do contêiner do radar a oeste", "at": Vector3(-97.0, 0.0, 26.5),
				"text": "Nas margens, alguém anotou a rota do nosso porta-aviões, dia por dia."},
			{"title": "Caderno da patrulha", "clue": "Atrás das ruínas onde a equipe espera", "at": Vector3(-152.0, 0.0, -116.0),
				"text": "A equipe viu o Corvo embarcar em um navio de guerra, com destino ao norte."},
		],
	},
	{
		"par": 330.0, "feat": "Termine com o porta-aviões acima de 60%", "ward": 0.6,
		"secrets": [
			{"title": "Cabeça cortada", "clue": "O navio pode cair antes da hora", "text": "Afunde o navio inimigo antes de derrubar a última onda"},
			{"title": "Sangue-frio", "clue": "Há quem não precise de iscas", "text": "Conclua a missão sem soltar nenhuma isca"},
		],
		"dossiers": [
			{"title": "Mensagem interceptada", "clue": "No convés, bem na ponta da proa", "at": Vector3(-4.0, 0.0, -126.0),
				"text": "\"O navio 07 estará sozinho ao amanhecer.\" O sinal partiu de dentro do nosso convés."},
			{"title": "Crachá sem foto", "clue": "No convés, entre a torre e a borda", "at": Vector3(30.3, 0.0, 20.0),
				"text": "Acesso total ao navio, emitido para um oficial que não existe."},
			{"title": "Carta náutica", "clue": "No convés, no canto da popa", "at": Vector3(17.0, 0.0, 118.0),
				"text": "Uma linha reta liga o navio inimigo a um depósito de comunicações em terra."},
		],
	},
	{
		"par": 300.0, "feat": "Ninguém pode dar o alarme", "quiet": true,
		"secrets": [
			{"title": "Fantasma", "clue": "Eles nem precisam saber que você esteve lá", "text": "Complete a extração sem abater ninguém"},
			{"title": "Linha cortada", "clue": "Todo alarme depende de um fio, e o deste passa pelo muro do norte", "text": "Corte a linha do alarme"},
		],
		"dossiers": [
			{"title": "Escala de guarda", "clue": "Fora do muro oeste, atrás do contêiner do norte", "at": Vector3(-40.6, 0.0, -23.0),
				"text": "Os guardas trocam de posto a cada noite, para que nenhum saiba o que há nos terminais."},
			{"title": "Fita gravada", "clue": "No pátio, ao lado do caminhão", "at": Vector3(-7.4, 0.0, -10.0),
				"text": "\"Quando os dados chegarem à montanha, o Corvo dará a ordem.\""},
			{"title": "Foto do quartel-general", "clue": "Fora do muro norte, a leste do portão", "at": Vector3(10.0, 0.0, -31.0),
				"text": "Um bunker cavado na rocha, coberto de neve. É para lá que todas as rotas levam."},
		],
	},
	{
		"par": 300.0, "feat": "Nunca fique com menos de 40% da vida", "low": 0.4,
		"secrets": [
			{"title": "Todos juntos", "clue": "Ninguém quer viajar sozinho", "text": "Liberte os três antes do primeiro embarque"},
			{"title": "Sem feridos", "clue": "Confira sua linha de tiro", "text": "Resgate os três civis sem que sofram dano"},
		],
		"dossiers": [
			{"title": "Entrega suspensa", "clue": "Na viela a oeste do mercado", "at": Vector3(-28, 0, 11),
				"text": "O último caminhão de farinha trouxe caixas de munição. O motorista deixou as chaves com Rosa."},
			{"title": "Plantão", "clue": "Atrás do balcão da clínica", "at": Vector3(13, 0, -13),
				"text": "Bento reconheceu o uniforme dos homens que fecharam a avenida. Eram os guardas do depósito de comunicações."},
			{"title": "Ingresso duplo", "clue": "Na saída dos fundos do cinema", "at": Vector3(3, 0, -42),
				"text": "No verso, a projecionista desenhou a rota dos caminhões do Corvo até a serra."},
		],
	},
	{
		"par": 900.0, "feat": "Nunca fique com menos de 30% da vida ou da blindagem", "low": 0.3,
		"secrets": [
			{"title": "Fim da caçada", "clue": "O peito se abre antes do golpe", "text": "Elimine o Paciente Zero"},
			{"title": "Canto do farol", "clue": "O gerador alimenta dois circuitos", "text": "Desvie os infectados com a sirene do farol"},
		],
		"dossiers": [
			{"title": "Plantão da ilha", "clue": "Na clínica, à esquerda da entrada", "at": Vector3(-67, 0, -6),
				"text": "O soldado da cama 12 correu atrás da ambulância. Ontem ele mal conseguia andar."},
			{"title": "Última sessão", "clue": "Junto à tela do cinema", "at": Vector3(2, 0, -40),
				"text": "A sirene do farol tocou. A plateia inteira virou a cabeça ao mesmo tempo."},
			{"title": "Observação 05", "clue": "Nos fundos do laboratório", "at": Vector3(36, 0, -78),
				"text": "Ele recua para fora do campo de visão. Ferimentos fecham no escuro. Quando volta, já sabe por onde fugimos."},
		],
	},
]


static func star_texts(mission: int) -> Array[String]:
	return ["Cumpra a missão", "Termine em até " + Career.clock(ALL[mission].par), ALL[mission].feat]


static func total(what: String) -> int:
	var n := 0
	for m in ALL:
		n += m[what].size()
	return n


## Estrelas que existem: três por missão em cada período.
static func star_total() -> int:
	var n := 0
	for m in MissionList.ALL:
		n += 3 if m.get("night_only", false) else 6
	return n
