class_name BaseWorld
extends SeaWorld
## A base: o porta-aviões em mar calmo, com o convés em atividade e as salas embaixo dele.

var interior: BaseInterior
var traffic: DeckTraffic
var lift: DeckLift


func _configure() -> void:
	super()
	player_spawn = Vector3(0.6, 0, 33.0)


## O navio em repouso não tem como afundar, e as ilhas ficam só como paisagem.
func _build() -> void:
	carrier = BaseCarrier.new()
	add_child(carrier)
	interior = BaseInterior.new()
	add_child(interior)
	traffic = DeckTraffic.new()
	add_child(traffic)
	lift = DeckLift.new()
	var hole := BaseCarrier.LIFT
	lift.size = hole.size
	lift.high = Carrier.DECK
	lift.low = BaseInterior.FLOOR + 0.03
	lift.position = Vector3(hole.get_center().x, Carrier.DECK, hole.get_center().y)
	add_child(lift)
	_build_clouds()
