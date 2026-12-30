class_name BaseWorld
extends SeaWorld
## A ilha e o porta-aviões compartilham o mesmo mar.

const Island := preload("res://scripts/island_base.gd")
var island := Island.new()
var field := TrainingField.new()

var interior: BaseInterior
var traffic: DeckTraffic
var lift: DeckLift


func _configure() -> void:
	super()
	player_spawn = Island.ORIGIN + Island.START


func height(x: float, z: float) -> float:
	if absf(x - Island.ORIGIN.x) <= 62 and absf(z) <= 98:
		return Island.ORIGIN.y
	if TrainingField.covers(x, z):
		return TrainingField.height(x, z)
	return super(x, z)


## O que os aviões precisam sobrevoar, com as construções das duas ilhas.
func top(x: float, z: float) -> float:
	if absf(x - Island.ORIGIN.x) <= 72 and absf(z) <= 108:
		return Island.ORIGIN.y + 28.0
	if TrainingField.covers(x, z, 10.0):
		return TrainingField.ORIGIN.y + 34.0
	return super(x, z)


func _build() -> void:
	island.position = Island.ORIGIN
	add_child(island)
	add_child(field)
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
