class_name Squad
extends Node3D
## F4 é uma prioridade temporária sobre a formação de F1 ou F2.

const OFFSETS := [Vector3(-2.6, 0, -2.8), Vector3(-1.8, 0, 4), Vector3(2.6, 0, -2.3)]
const MARK_TIME := 20.0

var world: World
var player: Player
var members: Array[SquadMember] = []
var radio := SquadRadio.new()
var holding := false
var anchor := Vector3.ZERO
var quiet := false
var wiped_out := false
var target: CollisionObject3D
var notice := ""
var _yaw := 0.0
var _impact := Vector3.ZERO
var _mark_left := 0.0
var _notice_left := 0.0
var _contact_cd := 0.0
var _last_contact: Enemy
var _next_voice := 0
var _attack_pending := false
var _point_order := false


func _input(event: InputEvent) -> void:
	# Guarda inclusive um toque que termina antes do próximo passo da física.
	# Alguns teclados mandam F4 sem o código físico.
	if event.is_action_pressed("squad_attack") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in Settings.keys.squad_attack):
		_attack_pending = true


func _ready() -> void:
	add_child(radio)
	for i in OFFSETS.size():
		if Game.operation and i not in Game.operation.roles:
			continue
		var member := SquadMember.new()
		member.role = i as SquadMember.Role
		member.soldier_id = Game.operation.soldiers[i] if Game.operation else Progress.Roster.BY_ROLE[i][0]
		member.gear = Game.operation.gear_for(i) if Game.operation else Progress.roster.gear[member.soldier_id]
		member.level = Progress.roster.level(member.soldier_id)
		member.squad = self
		# A região ainda pode estar sincronizando com o mapa de navegação.
		var spawn: Vector3 = player.global_position + OFFSETS[i]
		member.position = world.ground(spawn.x, spawn.z, 0.35)
		members.append(member)
		add_child(member)


func slot(index: int) -> Vector3:
	var center := anchor if holding else player.global_position
	var angle := _yaw if holding else player.yaw
	var offset: Vector3 = OFFSETS[index]
	if player.vehicle and not holding:
		center = player.vehicle.exit_transform().origin
		angle = player.vehicle.exit_transform().basis.get_euler().y
		offset = Vector3(offset.x * 1.8, 0, 8 if index == SquadMember.Role.SNIPER else 4)
	var point := center + Basis(Vector3.UP, angle) * offset
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, point)


func _physics_process(delta: float) -> void:
	var attack := _attack_pending or Input.is_action_just_pressed("squad_attack")
	_attack_pending = false
	_notice_left -= delta
	if _notice_left <= 0.0:
		notice = ""
	if wiped_out:
		if attack:
			notify_order("Esquadrão abatido")
		return
	_contact_cd -= delta
	_mark_left -= delta
	if target and (_mark_left <= 0.0 or (not _point_order and not _valid(target))):
		target = null
		notify_order("Ordem expirada" if _mark_left <= 0.0 else "Alvo eliminado")
	if Input.is_action_just_pressed("squad_quiet"):
		quiet = not quiet
		if quiet:
			target = null
			radio.hush()
		notify_order("Silêncio. Fogo suspenso" if quiet else "Rádio e cobertura ativos")
	if Input.is_action_just_pressed("squad_follow"):
		notice = ""
		holding = false
		target = null
		_respond("follow")
	elif Input.is_action_just_pressed("squad_hold"):
		notice = ""
		holding = true
		target = null
		anchor = player.global_position
		_yaw = player.yaw
		_respond("hold")
	elif attack:
		_mark()


func _valid(body: CollisionObject3D) -> bool:
	if body is Enemy:
		return body.is_alive()
	if body is Armor:
		return body.alive and body.team == Armor.Team.ENEMY
	return body.is_in_group("masonry") or body.is_in_group("crushable")


func _mark() -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(player.aim_ray())
	if not hit:
		notify_order("Mire no chão, em uma estrutura ou em um inimigo")
		return
	var point_order := not _valid(hit.collider)
	if point_order and not hit.collider is StaticBody3D:
		notify_order("Alvo inválido")
		return
	var demo: SquadMember
	for member in members:
		if member.role == SquadMember.Role.DEMO:
			demo = member
	if not hit.collider is Enemy and (not demo or demo.health <= 0.0):
		notify_order("Especialista em explosivos abatido" if demo else "Sem especialista em explosivos")
		return
	notice = ""
	target = hit.collider
	_point_order = point_order
	_impact = hit.position
	_mark_left = MARK_TIME
	quiet = false
	notify_order("Alvo marcado · Especialista abatido" if demo and demo.health <= 0.0 else "Alvo marcado")
	if target is Enemy:
		_respond("attack")
	else:
		radio.say("attack", demo)


func rocket_launched() -> void:
	if _point_order:
		target = null
	notify_order("Foguete lançado")


func aim_point() -> Vector3:
	if target is Enemy:
		return target.global_position + Vector3.UP * 1.2
	if target is Armor:
		return target.center()
	return _impact


func notify_order(text: String) -> void:
	notice = text
	_notice_left = 2.6


func casualty(member: SquadMember) -> void:
	if member.role == SquadMember.Role.DEMO and target and not target is Enemy:
		target = null
	wiped_out = members.all(func(m: SquadMember) -> bool: return m.health <= 0.0)
	if wiped_out:
		target = null
		notice = ""
		radio.hush()


func contact(who: SquadMember, enemy: Enemy) -> void:
	if quiet or _contact_cd > 0.0 or enemy == _last_contact:
		return
	_last_contact = enemy
	_contact_cd = 12.0
	radio.say("contact", who)


func celebrate() -> void:
	_respond("done")


func _respond(line: String) -> void:
	if quiet or not can_process():
		return
	for i in members.size():
		var who := members[_next_voice]
		_next_voice = (_next_voice + 1) % members.size()
		if who.health > 0.0:
			radio.say(line, who)
			return


func stand_down() -> void:
	radio.hush()
	hide()
	for member in members:
		member.collision_layer = 0
		if member.is_in_group("squad"):
			member.remove_from_group("squad")
	process_mode = Node.PROCESS_MODE_DISABLED


## Retoma a formação no chão depois da aproximação de helicóptero.
func disembark() -> void:
	for member in members:
		member.collision_layer = Game.LAYER_SQUAD
		member.add_to_group("squad")
	process_mode = Node.PROCESS_MODE_INHERIT
