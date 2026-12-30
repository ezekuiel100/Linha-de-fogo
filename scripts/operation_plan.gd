extends RefCounted
## O plano só passa para Game quando o jogador embarca.

enum Route { HELI, FERRY, RUNWAY, PORT }
enum KitChoice { AMMO, GRENADES, NONE }
const Roster := preload("res://scripts/roster.gd")
const STATIONS := ["Heliponto", "Garagem", "Pista de voo", "Porto"]
const ROUTES := [Route.HELI, Route.FERRY, Route.HELI, Route.PORT, Route.RUNWAY, Route.FERRY, Route.PORT]
const SQUAD_MISSIONS := [0, 1, 5, 6]
const VEHICLES := [PatrolVehicle.Kind.TRUCK, PatrolVehicle.Kind.JEEP, PatrolVehicle.Kind.APC]
const NOTES := [
	"Desembarque a oeste do acampamento. O helicóptero volta para buscar você após o sinal.",
	"O caminhão segue por navio até a base avançada. Na Planície, assuma o tanque.",
	"Embarque para a base da Selva. Lá você pilota o helicóptero de resgate.",
	"A lancha leva você ao porta-aviões. Decole do convés com o caça.",
	"Embarque para uma infiltração solo. Encontre o caminhão após copiar os dados.",
	"O navio leva o caminhão até a cidade. Desça a pé e traga os reféns de volta ao caminhão.",
	"A lancha deixa a equipe no cais da Ilha do Farol. O resgate sai do heliponto ao sul."
]

var index: int
var night: bool
var route: Route
var pilot := false
var vehicle := PatrolVehicle.Kind.TRUCK
var drive := false
## Uma vaga por função. Os modelos do transporte só precisam das funções ocupadas.
var soldiers: Array[String] = []
## Cada nome mantém seu equipamento mesmo ao trocar o titular durante a edição.
var gear: Dictionary[String, String] = {}
var roles: Array[int]:
	get:
		var active: Array[int] = []
		for role in soldiers.size():
			if not soldiers[role].is_empty():
				active.append(role)
		return active
var weapon := 0
var difficulty := 1
var kit := KitChoice.AMMO


func _init(mission: int, at_night: bool) -> void:
	index = mission
	night = at_night
	route = ROUTES[index]
	if index in SQUAD_MISSIONS:
		gear.assign(Progress.roster.gear)
		for pair: Array in Roster.BY_ROLE:
			soldiers.append(pair[0])
	if index == 3:
		kit = KitChoice.NONE
	weapon = Game.primary
	difficulty = Game.difficulty


func gear_for(role: int) -> String:
	return gear[soldiers[role]]


func team_names() -> String:
	var names := PackedStringArray()
	for role in roles:
		names.append(Roster.surname(soldiers[role]))
	return ", ".join(names)


func station() -> String:
	if route == Route.FERRY:
		return "Garagem  ·  " + PatrolVehicle.LABELS[vehicle]
	return STATIONS[route]


func note() -> String:
	if index == 0 and route == Route.FERRY:
		match vehicle:
			PatrolVehicle.Kind.JEEP:
				return "Jipe rápido com metralhadora. Os aliados seguem a pé."
			PatrolVehicle.Kind.APC:
				return "Leva até três aliados, tem metralhadora e resiste a armas leves."
			_:
				return "Caminhão de transporte sem armamento. Leva até três aliados."
	if pilot:
		return "Decole da ilha e pouse a oeste do acampamento. O mapa abrevia a travessia. A extração continua a cargo da tripulação."
	return NOTES[index]


func copy() -> RefCounted:
	var draft := new(index, night)
	draft.route = route
	draft.pilot = pilot
	draft.vehicle = vehicle
	draft.drive = drive
	draft.soldiers.assign(soldiers)
	draft.gear.assign(gear)
	draft.weapon = weapon
	draft.difficulty = difficulty
	draft.kit = kit
	return draft
