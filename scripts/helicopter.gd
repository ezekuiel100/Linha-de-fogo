class_name Helicopter
extends Node3D
## Helicóptero de resgate: chega, pousa e decola com o jogador a bordo.

signal landed

const HOVER := 13.0
## Parte do voo gasta na aproximação; o resto é a descida.
const CRUISE := 0.72

## Posição dos olhos do jogador a bordo.
var seat := Marker3D.new()

var _model := Airframe.new()
var _body: StaticBody3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _waiting := false


func _ready() -> void:
	# Quem move é a animação, quadro a quadro, e não a física.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_model()
	var sound := AudioStreamPlayer3D.new()
	sound.stream = Sfx.stream("rotor")
	sound.bus = Settings.EFFECTS
	sound.unit_size = 22.0
	sound.max_distance = 400.0
	sound.volume_db = 4.0
	add_child(sound)
	sound.play()


func arrive(from: Vector3, to: Vector3, seconds: float) -> void:
	_from = from
	_to = to
	rotation.y = atan2(from.x - to.x, from.z - to.z)
	_approach(0.0)
	var tw := create_tween()
	tw.tween_method(_approach, 0.0, 1.0, seconds)
	tw.tween_callback(func() -> void:
		_waiting = true
		landed.emit())


## Os sobreviventes do esquadrão sentam nas portas, dois deles do lado do jogador.
func take_aboard(squad: Squad) -> void:
	for member in squad.members:
		if member.health > 0.0:
			_model.take_aboard(member.give_body(), 1.0)


func take_off() -> void:
	_to.y = position.y
	_waiting = false
	_body.collision_layer = 0
	var start := position
	var ahead := -global_basis.z
	create_tween().tween_method(func(t: float) -> void:
		position = start + Vector3.UP * 48.0 * smoothstep(0.0, 1.0, t) + ahead * 110.0 * t * t
		rotation.x = -0.16 * smoothstep(0.05, 0.4, t)
		rotation.z = -0.22 * smoothstep(0.3, 0.8, t), 0.0, 1.0, 9.0)


func _process(delta: float) -> void:
	_model.spin(delta)
	_model.wash(_to.y, HOVER + 1.0)
	# Só vira obstáculo depois que o jogador sai de baixo, para não prendê-lo.
	if _waiting and _body.collision_layer == 0:
		var player: Player = get_tree().get_first_node_in_group("player")
		var off := to_local(player.global_position)
		if absf(off.x) > 1.6 or absf(off.z) > 4.0:
			_body.collision_layer = Game.LAYER_WORLD


func _approach(t: float) -> void:
	var u := 1.0 - pow(1.0 - minf(t / CRUISE, 1.0), 2.0)
	var down := smoothstep(CRUISE, 1.0, t)
	var p := _from.lerp(_to, u)
	# Fica alto até chegar perto, para passar por cima das montanhas.
	p.y = lerpf(_from.y, _to.y + HOVER, u * u) - HOVER * down
	position = p
	# Nariz baixo em cruzeiro, alto na frenagem e nivelado no pouso.
	rotation.x = lerpf(-0.14, 0.16, smoothstep(0.2, 0.62, t)) * (1.0 - smoothstep(0.66, 0.85, t))
	rotation.z = sin(t * 22.0) * 0.03 * (1.0 - down)


func _build_model() -> void:
	add_child(_model)
	seat.position = Vector3(-0.3, 1.85, 0.25)
	add_child(seat)

	_body = Kit.body(self, Vector3.ZERO)
	_body.collision_layer = 0
	var hull := BoxShape3D.new()
	hull.size = Vector3(2.2, 2.6, 5.6)
	Kit.collider(_body, hull, Vector3(0, 1.5, -0.9))
	var boom := BoxShape3D.new()
	boom.size = Vector3(0.6, 1.0, 5.0)
	Kit.collider(_body, boom, Vector3(0, 2.3, 4.4))
