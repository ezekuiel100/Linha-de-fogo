extends RefCounted
## Movimento local sobre a pose do passo ou ataque. Não desloca a colisão nem a IA.

enum Zone { CHEST, HEAD, LEG, PLATE }

var zone := Zone.CHEST
var side := 1.0
var body: Node3D
var torso: Node3D
var head: Node3D
var legs: Array[Node3D]
var knees: Array[Node3D]
var _low := false
var _push := Vector2.DOWN
var _bend := Vector3.ZERO
var _neck := Vector3.ZERO
var _lean := Vector3.ZERO
var _tilt := Vector3.ZERO
var _buckle := 0.0
var _strength := 0.0
var _elapsed := 0.0
var _duration := 0.0


func _init(model: Node3D, spine: Node3D, skull: Node3D, thighs: Array[Node3D], shins: Array[Node3D]) -> void:
	body = model
	torso = spine
	head = skull
	legs = thighs
	knees = shins


func strike(amount: float, from: Vector3, point: Vector3, headshot: bool, plated: bool, low := false) -> void:
	_low = low
	var origin := body.to_local(from)
	_push = -Vector2(origin.x, origin.z).normalized()
	if _push.is_zero_approx():
		_push = Vector2.DOWN
	# Explosões e atropelamentos têm origem, mas não um ponto de entrada.
	var at := body.to_local(point) if point.is_finite() else Vector3.UP * 1.2
	side = signf(at.x) if absf(at.x) > 0.035 else -side
	zone = Zone.CHEST
	if headshot:
		zone = Zone.HEAD
	elif plated:
		zone = Zone.PLATE
	elif not low and at.y < 0.8:
		zone = Zone.LEG
	_strength = clampf(0.48 + amount / 85.0, 0.5, 1.25) / body.scale.y
	_elapsed = 0.0
	_duration = 0.34
	match zone:
		Zone.HEAD:
			_bend = Vector3(0.14 * _push.y, -side * 0.12, -0.15 * _push.x)
			_neck = Vector3(0.55 * _push.y, -side * 0.28, -0.42 * _push.x - side * 0.15)
		Zone.LEG:
			_duration = 0.44
			_bend = Vector3(-0.27, side * 0.15, -side * 0.21)
			_neck = Vector3(0.2, 0, side * 0.11)
		Zone.PLATE:
			_duration = 0.18
			_bend = Vector3(0.07 * _push.y, -side * 0.08, -0.06 * _push.x)
			_neck = Vector3(-0.06, 0, side * 0.06)
		Zone.CHEST:
			var pitch := -0.26 if at.y < 1.08 else 0.22 * _push.y
			_bend = Vector3(pitch, -side * 0.32 * _push.y, -0.24 * _push.x - side * 0.12)
			_neck = Vector3(-pitch * 0.8, side * 0.18, side * 0.14)


func active() -> bool:
	return _elapsed < _duration


## Aplicar uma vez por passo, sobre a pose base recém-calculada. Uma nova bala
## substitui o impulso anterior sem empilhar animações nas mesmas articulações.
func pose(delta: float) -> float:
	_elapsed = minf(_duration, _elapsed + delta)
	var t := _elapsed / _duration
	var onset := smoothstep(0, 0.16, t)
	var weight := _strength * (1.0 - smoothstep(0.16, 1, t))
	# Se já estava reagindo, começa onde o impacto anterior deixou o corpo.
	_lean = _lean.lerp(_bend * weight, onset)
	_tilt = _tilt.lerp(_neck * weight, onset)
	torso.rotation += _lean
	head.rotation += _tilt
	# Um joelho cede e o outro amortece o peso, com o pé de apoio quase no lugar.
	_buckle = lerpf(_buckle, minf(weight, 1.0) if zone == Zone.LEG else 0.0, onset)
	var drop := 0.1 * _buckle * _buckle
	torso.position.y -= drop
	for i in 2:
		var struck := (2 * i - 1) == side
		legs[i].position.y -= drop
		legs[i].rotation.x += (0.6 if struck else 0.52) * _buckle
		knees[i].rotation.x = (-1.47 if struck else -0.96) * _buckle
	return onset * weight * (0.27 if zone == Zone.PLATE else 1.0)


## O primeiro movimento acusa o impacto. Depois o corpo cai na direção do
## golpe, ou perde o apoio e tomba para a frente ao ser atingido na perna.
func fall() -> Tween:
	var tw := body.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if _low:
		# O rastejante já está deitado. Só os ombros cedem e o rosto encosta no chão.
		tw.tween_property(head, "rotation", head.rotation + _neck, 0.07)
		tw.tween_property(torso, "rotation", Vector3(-1.5, side * 0.13, 0), 0.22)
		tw.parallel().tween_property(torso, "position:y", 0.17, 0.22)
		tw.parallel().tween_property(head, "rotation", Vector3(0.15, side * 0.35, 0), 0.22)
		return tw
	var stagger := 0.15 if zone == Zone.LEG else 0.075
	tw.tween_property(torso, "rotation", _bend, stagger).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(head, "rotation", _neck, stagger)
	if zone == Zone.LEG:
		var index := 1 if side > 0 else 0
		tw.parallel().tween_property(legs[index], "rotation:x", 0.7, stagger)
		tw.parallel().tween_property(knees[index], "rotation:x", -1.65, stagger)
		tw.parallel().tween_property(body, "position:y", -0.12, stagger)
	var dir := Vector2(side * 0.4, -1).normalized() if zone == Zone.LEG else _push.rotated(side * 0.16)
	var axis := Vector3(dir.y, 0, -dir.x)
	var duration := 0.34 if zone == Zone.HEAD else 0.46
	var height := lerpf(0.18, 0.26, absf(dir.x)) * body.scale.y
	tw.tween_property(body, "quaternion", Quaternion(axis, PI * 0.5), duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body, "position:y", height, duration)
	tw.parallel().tween_property(torso, "rotation", Vector3(0, side * 0.17, 0), duration)
	tw.parallel().tween_property(head, "rotation", Vector3(-0.06, -side * 0.25, 0), duration)
	for i in 2:
		var s := 2 * i - 1
		tw.parallel().tween_property(legs[i], "rotation", Vector3(0.1 * dir.y, 0, s * 0.12), duration)
		tw.parallel().tween_property(knees[i], "rotation:x", -0.16 if s == side else -0.04, duration)
	return tw
