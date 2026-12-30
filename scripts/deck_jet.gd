class_name DeckJet
extends Node3D
## Caça que opera no convés da base: espera na catapulta, decola, dá a volta, pousa e taxia.
## É só cenário em movimento; o que se pilota é o Jet.

enum Phase { READY, LAUNCH, CLIMB, AWAY, APPROACH, GO_AROUND, ROLL, TAXI }

const LAUNCH_ACCEL := 42.0
const GLIDE_SPEED := 66.0
const BRAKE := 27.0
const TAXI_SPEED := 4.0
## Início da rampa, em relação ao ponto de toque.
const APPROACH := Vector3(0, 78, 950)
## Distância em que o piloto decide se pousa ou arremete.
const DECIDE := 240.0

signal waved_off

var phase := Phase.AWAY
## Tempo na etapa atual, ou até a próxima quando está esperando.
var timer := 0.0
var traffic: DeckTraffic

var _body: PlaneBody
var _speed := 0.0
var _climb := 0.0
var _power := 0.0
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	_body = PlaneBody.new(Color(0.42, 0.47, 0.52), Color(0.93, 0.7, 0.2))
	add_child(_body)
	_body.burn(0.0)
	_sound.stream = Sfx.stream("jet")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 22.0
	_sound.max_distance = 1300.0
	_sound.volume_db = -60.0
	add_child(_sound)
	_sound.play(randf())
	if phase == Phase.READY:
		position = _catapult()
	else:
		_leave()


func on_deck() -> bool:
	return phase in [Phase.READY, Phase.LAUNCH, Phase.ROLL, Phase.TAXI]


func busy() -> bool:
	return phase != Phase.AWAY and phase != Phase.CLIMB


static func _catapult() -> Vector3:
	return Vector3(Carrier.CATAPULT.x, Carrier.DECK + PlaneBody.STANCE, Carrier.CATAPULT.y)


static func _touch() -> Vector3:
	return Vector3(Carrier.TOUCHDOWN.x, Carrier.DECK + PlaneBody.STANCE, Carrier.TOUCHDOWN.y)


func _leave() -> void:
	phase = Phase.AWAY
	visible = false
	_speed = 0.0


func _physics_process(delta: float) -> void:
	timer -= delta
	var power := 0.0
	match phase:
		Phase.READY:
			power = 0.12 if timer > 3.0 else 0.9
			traffic.raise_barrier(true)
			# Com alguém na frente, a catapulta espera.
			if traffic.standing_on(Rect2(-13, -132, 14, 128)):
				timer = maxf(timer, 3.0)
			elif timer <= 0.0:
				phase = Phase.LAUNCH
				_speed = 0.0
				Sfx.play_at("whoosh", global_position, 4.0, 400.0)
		Phase.LAUNCH:
			power = 1.0
			_speed += LAUNCH_ACCEL * delta
			position.z -= _speed * delta
			if position.z < -132.0:
				phase = Phase.CLIMB
				_climb = 0.0
				_body.gear.visible = false
		Phase.CLIMB:
			power = 1.0
			_climb += delta
			_speed = move_toward(_speed, 150.0, 25.0 * delta)
			rotation.x = move_toward(rotation.x, 0.26, 0.22 * delta)
			var turn := smoothstep(2.5, 5.0, _climb)
			rotation.y += 0.3 * turn * delta
			rotation.z = lerpf(rotation.z, 0.8 * turn, 1.0 - exp(-2.0 * delta))
			position -= global_basis.z * _speed * delta
			if _climb > 13.0:
				_leave()
				timer = randf_range(12.0, 20.0)
		Phase.AWAY:
			if timer <= 0.0 and not traffic.deck_busy():
				_begin_approach()
		Phase.APPROACH:
			power = 0.35
			var left := position.z - _touch().z
			position += Vector3(0, -APPROACH.y, -APPROACH.z).normalized() * GLIDE_SPEED * delta
			rotation.z = sin(Time.get_ticks_msec() * 0.0009) * 0.05
			if left < DECIDE and left + GLIDE_SPEED * delta >= DECIDE and traffic.standing_on(Rect2(-17, 8, 14, 112)):
				phase = Phase.GO_AROUND
				waved_off.emit()
			elif left <= 0.0:
				phase = Phase.ROLL
				_speed = GLIDE_SPEED
				position.y = _touch().y
				rotation = Vector3.ZERO
				Sfx.play_at("impact", global_position, 8.0, 300.0)
		Phase.GO_AROUND:
			power = 1.0
			_speed = move_toward(maxf(_speed, GLIDE_SPEED), 150.0, 30.0 * delta)
			position += Vector3(0, 9.0, -_speed) * delta
			rotation.x = move_toward(rotation.x, 0.16, 0.3 * delta)
			if position.z < -900.0:
				_leave()
				timer = 8.0
		Phase.ROLL:
			_speed = move_toward(_speed, 0.0, BRAKE * delta)
			position.z -= _speed * delta
			if _speed <= 0.0:
				phase = Phase.TAXI
				timer = 2.0
		Phase.TAXI:
			power = 0.2
			traffic.raise_barrier(false)
			var to := _catapult() - position
			if timer <= 0.0 and not traffic.standing_on(Rect2(position.x - 4, position.z - 16, 8, 10)):
				_speed = move_toward(_speed, TAXI_SPEED if to.length() > 2.5 else 1.0, 2.0 * delta)
				position += to.limit_length(_speed * delta)
				rotation.y = lerp_angle(rotation.y, clampf(atan2(-to.x, -to.z), -0.3, 0.3) if to.length() > 3.0 else 0.0, 1.0 - exp(-1.5 * delta))
			else:
				_speed = move_toward(_speed, 0.0, 6.0 * delta)
			if to.length() < 0.05:
				rotation.y = 0.0
				phase = Phase.READY
				timer = 11.0
	_power = move_toward(_power, power, delta * 1.2)
	_body.burn(_power)
	_sound.volume_db = lerpf(-30.0, 3.0, sqrt(_power)) if _power > 0.02 else -60.0
	_sound.pitch_scale = 0.7 + 0.55 * _power
	if on_deck():
		traffic.shove(self, Vector2(2.6, 8.0), _speed)


func _begin_approach() -> void:
	phase = Phase.APPROACH
	visible = true
	_body.gear.visible = true
	position = _touch() + APPROACH
	rotation = Vector3(0.03, 0, 0)
	_speed = GLIDE_SPEED
	_power = 0.35
	reset_physics_interpolation()
