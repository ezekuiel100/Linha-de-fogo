class_name SamAI
extends ArmorAI
## Operador dos mísseis: trava a aeronave que o radar enxerga e dispara.

const LOCK_TIME := 2.6
## Intervalo mínimo entre mísseis de lançadores diferentes.
const GAP := 6.0

static var _next_missile := 0

var radar: Radar


func _ready() -> void:
	super()
	sight = 180.0
	add_to_group("sam_ai")
	add_to_group("lockers")


## Vê pelo radar, que fica acima das árvores.
func _look() -> void:
	_sees = false
	var prey := player.vehicle as Aircraft
	if not player.alive or prey == null or prey.landed or not radar.alive:
		return
	var from := radar.dish()
	if from.distance_to(prey.center()) > sight:
		return
	var q := PhysicsRayQueryParameters3D.create(from, prey.center(), Game.LAYER_SIGHT, [radar.get_rid()])
	_sees = armor.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if _sees:
		alert = true
		_last_seen = prey.center()


func _aim_and_fire(delta: float) -> void:
	armor.aim_point = _last_seen
	var ready := _sees and armor.reload_left <= 0.0 and Engine.get_physics_frames() >= _next_missile
	lock = move_toward(lock, 1.0 if ready else 0.0, delta / LOCK_TIME * (1.0 if ready else 2.0))
	if lock < 1.0:
		return
	lock = 0.0
	_next_missile = Engine.get_physics_frames() + int(GAP * Engine.physics_ticks_per_second)
	(armor as Sam).launch(player.vehicle as Aircraft)
