class_name JetAI
extends ArmorAI
## Piloto inimigo a jato: o caça persegue o jogador; o bombardeiro ataca o porta-aviões.

enum Job { HUNT, BOMB }

const LOCK_TIME := 2.4
## Intervalo mínimo entre mísseis de inimigos diferentes contra o jogador.
const GAP := 7.0
## Distância e altura de onde o bombardeiro dispara contra o navio.
const BOMB_RANGE := 720.0
const BOMB_HEIGHT := 105.0
const BOMBS := 2
## De perto demais, passa reto e dá a volta.
const TOO_CLOSE := 110.0

static var _next_missile := 0

var job := Job.HUNT
var carrier: Carrier
## Chance de soltar iscas contra cada míssil do jogador.
var wary := 0.45

var _away := Vector3.ZERO
var _away_t := 0.0
var _chase_t := 0.0
var _burst_t := randf() * 2.6
var _missile_cd := randf_range(3.0, 8.0)
var _bombs := BOMBS
var _bomb_cd := 0.0
var _leaving := false
var _judged := {}


func _ready() -> void:
	super()
	alert = true
	error_rate = 0.013
	add_to_group("lockers")
	armor.damaged.connect(func(_from: Vector3) -> void:
		if job == Job.HUNT and _away_t <= 0.0 and randf() < 0.12:
			_break_off())


func _physics_process(delta: float) -> void:
	if not armor.alive:
		queue_free()
		return
	var jet := armor as Jet
	_missile_cd -= delta
	_dodge(jet)
	if job == Job.BOMB:
		_bomb(jet, delta)
	else:
		_hunt(jet, delta)


# --- Caça --------------------------------------------------------------------

func _hunt(jet: Jet, delta: float) -> void:
	jet.machine_gun = false
	jet.slide = 0.0
	var prey := player.vehicle as Jet
	if prey == null or prey.phase != Jet.Phase.FLYING or not prey.alive:
		# Sem adversário no ar, dá voltas em torno do navio.
		var from := jet.center() - carrier.center()
		var flat := Vector3(from.x, 0, from.z).normalized()
		jet.wish_dir = (flat.cross(Vector3.UP) + flat * clampf((600.0 - from.length()) / 300.0, -1.0, 1.0) + Vector3(0, (160.0 - jet.global_position.y) / 200.0, 0)).normalized()
		jet.throttle = 0.0
		lock = 0.0
		return
	var to := prey.center() - jet.center()
	var dist := to.length()
	var ahead := -jet.global_basis.z
	var angle := ahead.angle_to(to)
	if _away_t > 0.0:
		_away_t -= delta
		jet.wish_dir = _away
		jet.throttle = 0.7
		lock = move_toward(lock, 0.0, delta)
		return
	_chase_t += delta
	if dist < TOO_CLOSE or _chase_t > 14.0:
		_break_off()
		return
	jet.wish_dir = (to + prey.velocity * clampf(dist / 500.0, 0.0, 0.9)).normalized()
	jet.throttle = 0.6 if dist > 420.0 else (-0.4 if dist < 220.0 else 0.0)

	_burst_t += delta
	if _burst_t > 2.8:
		_burst_t = 0.0
		_reroll()
	jet.aim_point = prey.center() + _error * dist * error_rate * Game.level().aim
	jet.machine_gun = _burst_t < 1.0 and angle < 0.13 and dist < 430.0
	_lock_on(jet, prey, angle, dist, delta)


func _lock_on(jet: Jet, prey: Jet, angle: float, dist: float, delta: float) -> void:
	var ready := _missile_cd <= 0.0 and angle < 0.4 and dist > 230.0 and dist < 800.0 \
		and Engine.get_physics_frames() >= _next_missile and _clear(jet, prey)
	lock = move_toward(lock, 1.0 if ready else 0.0, delta / LOCK_TIME * (1.0 if ready else 1.5))
	if lock < 1.0:
		return
	lock = 0.0
	_missile_cd = randf_range(13.0, 19.0)
	_next_missile = Engine.get_physics_frames() + int(GAP * Engine.physics_ticks_per_second)
	jet.launch_missile(prey)


func _clear(jet: Jet, prey: Jet) -> bool:
	var q := PhysicsRayQueryParameters3D.create(jet.center(), prey.center(), Game.LAYER_SIGHT)
	return jet.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Sai da perseguição numa curva aberta e volta depois: é a hora de o jogador virar o jogo.
func _break_off() -> void:
	_chase_t = 0.0
	_away_t = randf_range(2.6, 4.4)
	var turned := (-armor.global_basis.z).rotated(Vector3.UP, randf_range(0.5, 1.3) * (1.0 if randf() < 0.5 else -1.0))
	_away = (turned + Vector3(0, randf_range(-0.15, 0.4), 0)).normalized()


# --- Bombardeiro -------------------------------------------------------------

func _bomb(jet: Jet, delta: float) -> void:
	_bomb_cd -= delta
	var to := carrier.center() - jet.center()
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	jet.throttle = 0.0
	if not carrier.alive:
		_leaving = true
	if _leaving:
		# Afasta-se, recarrega e volta para outra passada.
		jet.wish_dir = (_away + Vector3(0, (BOMB_HEIGHT + 60.0 - jet.global_position.y) / 300.0, 0)).normalized()
		if dist > 1250.0 and carrier.alive:
			_leaving = false
			_bombs = BOMBS
		return
	jet.wish_dir = (flat.normalized() + Vector3(0, (BOMB_HEIGHT - jet.global_position.y) / 300.0, 0)).normalized()
	if dist < BOMB_RANGE and _bombs > 0 and _bomb_cd <= 0.0 and (-jet.global_basis.z).angle_to(to) < 0.35:
		_bombs -= 1
		_bomb_cd = 1.8
		jet.missiles = Jet.MISSILES # quem conta a munição é o piloto
		var m := jet.launch_missile(carrier)
		m.life = 14.0
	if _bombs == 0 and _bomb_cd <= 0.0 or dist < 240.0:
		_leaving = true
		_away = flat.normalized().rotated(Vector3.UP, randf_range(0.7, 1.4) * (1.0 if randf() < 0.5 else -1.0))


# --- Defesa ------------------------------------------------------------------

## Decide uma vez por míssil se percebe a tempo de soltar iscas.
func _dodge(jet: Jet) -> void:
	for m: Missile in get_tree().get_nodes_in_group("missiles"):
		if m.target != jet or not m.tracking() or m.global_position.distance_to(jet.center()) > 210.0:
			continue
		var id := m.get_instance_id()
		if _judged.has(id):
			continue
		_judged[id] = true
		if randf() < wary:
			jet.drop_flares()
		if job == Job.HUNT and _away_t <= 0.0:
			_break_off()
