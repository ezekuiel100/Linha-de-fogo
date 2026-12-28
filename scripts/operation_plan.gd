extends RefCounted
## O plano só passa para Game quando o jogador embarca.

enum Route { HELI, TRUCK, RUNWAY, PORT }
enum KitChoice { AMMO, GRENADES, NONE }
const STATIONS := ["Heliponto", "Garagem", "Pista de voo", "Porto"]
const ROUTES := [Route.HELI, Route.TRUCK, Route.HELI, Route.PORT, Route.RUNWAY]
const NOTES := [
	"Desembarque a oeste do acampamento. O helicóptero volta para buscar você após o sinal.",
	"O caminhão segue por navio até a base avançada. Na Planície, assuma o tanque.",
	"Embarque para a base da Selva. Lá você pilota o helicóptero de resgate.",
	"A lancha leva você ao porta-aviões. Decole do convés com o caça.",
	"Embarque para uma infiltração solo. Encontre o caminhão após copiar os dados."
]

var index: int
var night: bool
var route: Route
var pilot := false
var roles: Array[int] = []
var weapon := 0
var difficulty := 1
var kit := KitChoice.AMMO


func _init(mission: int, at_night: bool) -> void:
	index = mission
	night = at_night
	route = ROUTES[index]
	if index in [0, 1]:
		roles.assign([0, 1, 2])
	if index == 3:
		kit = KitChoice.NONE
	weapon = Game.primary
	difficulty = Game.difficulty


func note() -> String:
	if index == 0 and route == Route.TRUCK:
		return "Travessia por navio até a base avançada. Você recebe o caminhão ao sul do acampamento e pode dirigir com a equipe."
	if pilot:
		return "Decole da ilha e pouse a oeste do acampamento. O mapa abrevia a travessia. A extração continua a cargo da tripulação."
	return NOTES[index]


func copy() -> RefCounted:
	var draft := new(index, night)
	draft.route = route
	draft.pilot = pilot
	draft.roles.assign(roles)
	draft.weapon = weapon
	draft.difficulty = difficulty
	draft.kit = kit
	return draft
