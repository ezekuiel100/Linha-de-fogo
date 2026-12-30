class_name Aircraft
extends Vehicle
## Base do que voa: aviso de mísseis, iscas e queda em chamas.

const FLARE_RELOAD := 8.0
## Duração do impulso evasivo e tempo para recuperá-lo.
const SURGE_TIME := 2.5
const SURGE_RELOAD := 8.0

enum Threat { NONE, LOCK, MISSILE }

var flares_left := 0.0
## Reserva do impulso, de 0 a 1. O helicóptero corre mais; o caça fecha a curva.
var surge := 1.0
var wants_surge := false
var surging := false
var landed := true
## Altura acima do que estiver embaixo.
var altitude := 0.0
## Aviso de míssil para quem está pilotando.
var threat := Threat.NONE
var threat_pos := Vector3.ZERO

var _alarm_cd := 0.0
var _falling := false
var _fall_t := 0.0
var _smoke: CPUParticles3D


func _physics_process(delta: float) -> void:
	if _falling:
		_fall(delta)
		return
	super(delta)
	flares_left = maxf(flares_left - delta, 0.0)
	# Para começar é preciso um pouco de reserva, senão ele ficaria piscando no fim.
	surging = wants_surge and not landed and surge > (0.0 if surging else 0.25)
	surge = clampf(surge + (-delta / SURGE_TIME if surging else delta / SURGE_RELOAD), 0.0, 1.0)
	if driver:
		_watch_threats(delta)


## Movimento depois de abatido.
func _fall(_delta: float) -> void:
	pass


## Solta iscas que atraem os mísseis já lançados. Devolve se havia iscas prontas.
func drop_flares() -> bool:
	if flares_left > 0.0 or not alive:
		return false
	flares_left = FLARE_RELOAD
	var decoy := Fx.root.flares(center(), velocity)
	for m: Missile in get_tree().get_nodes_in_group("missiles"):
		if m.target == self:
			m.fool(decoy)
	Sfx.play_at("rocket", center(), 2.0)
	return true


## Quem trava mísseis no jogador fica no grupo "lockers" e tem `lock`, de 0 a 1.
func _watch_threats(delta: float) -> void:
	threat = Threat.NONE
	var lock := 0.0
	for s: ArmorAI in get_tree().get_nodes_in_group("lockers"):
		if s.lock > lock:
			lock = s.lock
			threat = Threat.LOCK
			threat_pos = s.armor.global_position
	var closest := INF
	for m: Missile in get_tree().get_nodes_in_group("missiles"):
		var dist := m.global_position.distance_to(center())
		if m.target == self and m.tracking() and dist < closest:
			closest = dist
			threat = Threat.MISSILE
			threat_pos = m.global_position
	_alarm_cd -= delta
	if threat != Threat.NONE and _alarm_cd <= 0.0:
		_alarm_cd = 0.13 if threat == Threat.MISSILE else 0.45
		Sfx.play("beep", -9.0, 0.0, 1.25 if threat == Threat.MISSILE else 0.8)


## Atingido de morte, cai soltando fumaça.
func _destroy() -> void:
	alive = false
	_falling = true
	if _damage_smoke:
		_damage_smoke.queue_free()
	remove_from_group("armor")
	if entry:
		entry.enabled = false
	Fx.root.explosion(center(), 0.9)
	Sfx.play_at("explosion", center(), 6.0, 500.0)
	_smoke = Fx.puffs(Color(0.17, 0.15, 0.14), 60, 1.8)
	_smoke.scale_amount_min = 1.0
	_smoke.scale_amount_max = 2.2
	_smoke.position.y = 2.0
	add_child(_smoke)
	_smoke.emitting = true
	destroyed.emit(self)
	if driver:
		driver.take_damage(9999.0, global_position, true)
