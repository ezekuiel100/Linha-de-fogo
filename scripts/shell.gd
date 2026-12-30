class_name Shell
extends Node3D
## Projétil de canhão, foguete ou bala antiaérea: voa em linha reta até o primeiro obstáculo.

## Um item por alvo atingido: verdadeiro se destruído.
signal landed(kills: Array[bool])

enum Kind { SHELL, ROCKET, FLAK }

var velocity := Vector3.ZERO
var damage := 130.0
var radius := 5.0
var splash := 150.0
var kind := Kind.SHELL
var life := 4.5
## Blindado que levou o impacto direto.
var struck: Armor

var _friendly_rocket := false
var _flak_listener: Player
var _origin := Vector3.ZERO
var _exclude: Array[RID] = []
var _trail: CPUParticles3D
var _t := 0.0


static func launch(from: Vector3, speed: Vector3, hit_damage: float, shooter: CollisionObject3D, style := Kind.SHELL) -> Shell:
	var s := Shell.new()
	s.kind = style
	s._start(from, speed, hit_damage, shooter)
	return s


func _start(from: Vector3, speed: Vector3, hit_damage: float, shooter: CollisionObject3D) -> void:
	_friendly_rocket = kind == Kind.ROCKET and (shooter is Player or shooter is SquadMember)
	velocity = speed
	damage = hit_damage
	_origin = from
	_exclude = [shooter.get_rid()]
	position = from
	Fx.root.add_child(self)
	_face_ahead()
	match kind:
		Kind.ROCKET:
			radius = 4.0
			splash = 85.0
			_build_rocket()
		Kind.FLAK:
			if shooter is Armor and shooter.team == Armor.Team.ENEMY:
				_flak_listener = get_tree().get_first_node_in_group("player")
			life = 1.7
			_build_glow(Vector3(0.09, 0.09, 1.9), Color(1.0, 0.35, 0.2))
		_:
			_build_glow(Vector3(0.12, 0.12, 1.6), Color(1.0, 0.7, 0.3))


func _face_ahead() -> void:
	look_at(global_position + velocity, Vector3.RIGHT if absf(velocity.normalized().y) > 0.98 else Vector3.UP)


func _build_glow(size: Vector3, color: Color) -> void:
	var glow := Kit.box(self, size, Vector3.ZERO, color)
	glow.material_override = Kit.mat(color, 5.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_rocket() -> void:
	Kit.cylinder(self, 0.05, 0.05, 0.6, Vector3.ZERO, Color(0.25, 0.28, 0.2), Vector3(PI / 2.0, 0, 0))
	Kit.box(self, Vector3(0.1, 0.1, 0.25), Vector3(0, 0, 0.4), Color.ORANGE).material_override = Kit.mat(Color(1.0, 0.6, 0.2), 5.0)
	_trail = Fx.puffs(Color(0.75, 0.73, 0.7), 50, 1.3)
	_trail.gravity = Vector3(0.1, 0.4, 0)
	_trail.initial_velocity_max = 0.4
	_trail.scale_amount_min = 0.3
	_trail.scale_amount_max = 0.7
	add_child(_trail)
	_trail.emitting = true


## Rastro fino, para a fumaça não tapar a visão de quem atirou a pé.
func thin_trail() -> void:
	_trail.scale_amount_min = 0.08
	_trail.scale_amount_max = 0.2
	_trail.lifetime = 0.8


func _physics_process(delta: float) -> void:
	_t += delta
	var next := global_position + velocity * delta
	var mask := Game.LAYER_SIGHT | Game.LAYER_VEHICLE | Game.LAYER_ENEMY | Game.LAYER_PLAYER | Game.LAYER_CIVILIAN
	var q := PhysicsRayQueryParameters3D.create(global_position, next, mask, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if _flak_listener and (not hit or hit.collider != _flak_listener):
		# A antiaérea usa um projétil físico. Só o trecho percorrido neste passo conta.
		_flak_listener.bullet_pass(global_position, hit.position if hit else next)
	if hit:
		_land(hit)
	elif _t > life:
		if kind == Kind.FLAK:
			Fx.root.flak_burst(global_position)
		_vanish()
	else:
		global_position = next


func _land(hit: Dictionary) -> void:
	set_physics_process(false)
	var kills: Array[bool] = []
	var target := hit.collider as Armor
	if target and target.alive:
		struck = target
		target.direct_hit(damage, _origin, hit.position)
		kills.append(not target.alive)
	if hit.collider is Crushable and kind != Kind.FLAK:
		hit.collider.crush(velocity)
	if kind == Kind.FLAK:
		if hit.collider is Player:
			hit.collider.take_damage(damage * 0.5, _origin)
		Fx.root.impact(hit.position, hit.normal, Color(1.0, 0.6, 0.3))
		Sfx.play_at("impact", hit.position, -4.0)
	else:
		kills.append_array(Blast.at(hit.position + hit.normal * 0.2, radius, splash, target, 0.25))
	if _friendly_rocket:
		get_tree().call_group("rocket_targets", "rocket_blast", hit.position, hit.collider)
	landed.emit(kills)
	_vanish()


func _vanish() -> void:
	# A fumaça que ficou no caminho termina de sumir sozinha.
	if _trail:
		_trail.reparent(Fx.root)
		_trail.emitting = false
		_trail.create_tween().tween_callback(_trail.queue_free).set_delay(1.5)
	queue_free()
