class_name SquadMember
extends Ally
## Os três usam o mesmo corpo e movimento da equipe de resgate.

enum Role { MEDIC, SNIPER, DEMO }
const TITLES := ["Médico", "Atirador de elite", "Explosivos"]
const KINDS := [Enemy.Kind.SOLDIER, Enemy.Kind.SNIPER, Enemy.Kind.ROCKET]
const REACH := [42.0, 135.0, 115.0]
const INTERVAL := [0.85, 3.6, 5.5]
## Submetralhadora do especialista: defesa própria, enquanto o foguete espera o F4.
const SMG_REACH := 40.0
const SMG_INTERVAL := 0.45
const SMG_DAMAGE := 10.0
const ROCKET_SPEED := 85.0
## Foguetes por conta própria: mais espaçados que os do F4, que só esperam a recarga.
const TANK_GAP := 8.0
const GROUP_GAP := 14.0
const GROUP_SIZE := 2
## Quem está a até esta distância do alvo sente a explosão.
const GROUP_RADIUS := 3.0
## Tempo de mira, para o jogador ler o aviso antes do disparo.
const LINE_UP := 0.8
const SAFE_DISTANCE := 9.0
const HEAL_RANGE := 4.5

var squad: Squad
var role := Role.MEDIC
var soldier_id: String
var gear := "leve"
var dressing_used := false
var level := 1
var health := 100.0
var exposed := 0.0
var _agent := NavigationAgent3D.new()
var _think := 0.0
var _heal_cd := 0.0
## Separado de _shot_cd, que no especialista é a recarga do foguete.
var _smg_cd := 0.0
var _smg_out := false
var _rocket_gap := 0.0
## Há quanto tempo mira um foguete sem ordem; zero fora disso.
var _lining := 0.0
var _focus: CollisionObject3D
var _point := Vector3.ZERO


func _ready() -> void:
	add_to_group("squad")
	_equip(KINDS[role], Game.LAYER_SQUAD)
	_body.equip_squad(gear, role == Role.MEDIC)
	# A 8 m/s o soldado precisa de 1,33 m para frear antes de uma curva.
	_agent.path_desired_distance = 1.5
	_agent.target_desired_distance = 0.8
	add_child(_agent)
	_think = role * 0.06
	_shot_cd = 1.0


func title() -> String:
	return "%s · %s" % [Progress.Roster.surname(soldier_id), "Atirador" if role == Role.SNIPER else TITLES[role]]


static func healing(rank: int) -> int:
	return 30 + 3 * (rank - 1)


static func accuracy(rank: int) -> int:
	return 85 + 3 * (rank - 1)


static func reload_time(rank: int, item := "leve") -> float:
	return INTERVAL[Role.DEMO] - 0.5 * (rank - 1) - (1.0 if item == "suporte" else 0.0)


static func specialty(role_index: int, rank: int, item := "leve") -> String:
	match role_index:
		Role.MEDIC:
			return "Cura até %d de vida" % healing(rank)
		Role.SNIPER:
			return "%d%% de precisão" % accuracy(rank)
		_:
			return ("Recarga em %.1f s" % reload_time(rank, item)).replace(".", ",")


func reach() -> float:
	return REACH[role] + (25.0 if gear == "luneta" else 0.0)


func chest() -> Vector3:
	return global_position + Vector3.UP * 1.25


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount * (0.8 if gear == "colete" else 1.0))
	if health > 0.0:
		if gear == "curativo" and not dressing_used and health <= 40.0:
			dressing_used = true
			health += 35.0
		return
	remove_from_group("squad")
	collision_layer = 0
	set_physics_process(false)
	var fall := create_tween().set_parallel()
	fall.tween_property(_body, "rotation:x", PI / 2, 0.5)
	fall.tween_property(_body, "position:y", 0.16, 0.5)
	squad.casualty(self)


func _physics_process(delta: float) -> void:
	_think -= delta
	_shot_cd -= delta
	_heal_cd -= delta
	_smg_cd -= delta
	_rocket_gap -= delta
	exposed -= delta
	if _think <= 0.0:
		_think = 0.2
		_decide()
	var dir := Vector3.ZERO
	if not _agent.is_navigation_finished():
		var to := _agent.get_next_path_position() - global_position
		to.y = 0.0
		dir = to.normalized()
	if _focus and not squad.quiet:
		var aim := _point - chest()
		_face = atan2(-aim.x, -aim.z)
		_aim = atan2(aim.y, Vector2(aim.x, aim.z).length())
	else:
		_face = atan2(-dir.x, -dir.z) if dir != Vector3.ZERO else squad.player.yaw
		_aim = -0.45
	var speed := 8.0 if global_position.distance_to(_agent.target_position) > 5.0 else 4.8
	_move(dir, speed if gear == "leve" else speed * 0.9, delta)


func _decide() -> void:
	var goal := squad.slot(role)
	_focus = null
	var lined := _lining
	_lining = 0.0
	if role == Role.MEDIC and _heal_cd <= 0.0:
		var patient := _patient()
		if patient:
			if global_position.distance_to(patient.global_position) <= HEAL_RANGE and _clear(patient.chest()):
				patient.health = minf(100.0, patient.health + healing(level))
				_heal_cd = 7.0 if gear == "bolsa" else 9.0
				if not squad.quiet:
					squad.radio.say("heal", self)
			else:
				goal = patient.global_position
	if not squad.quiet:
		var marked := squad.target
		if marked and (role == Role.DEMO or marked is Enemy):
			_draw_smg(false)
			var point := squad.aim_point()
			var dist := chest().distance_to(point)
			if role == Role.DEMO and squad.player.chest().distance_to(point) < SAFE_DISTANCE:
				squad.notify_order("Fique a pelo menos 9 m do alvo")
			elif role == Role.DEMO and dist < SAFE_DISTANCE:
				squad.notify_order("Especialista recuando para disparar")
				goal = global_position + point.direction_to(chest()) * 4.0
			elif dist <= reach() and _clear(point, marked):
				_focus = marked
				_point = point
				goal = global_position
				if role == Role.DEMO and _shot_cd > 0.0:
					squad.notify_order("Recarregando foguete · %d s" % ceili(_shot_cd))
			else:
				# Fecha a distância até conseguir linha de tiro.
				if role == Role.DEMO:
					squad.notify_order("Especialista fora de alcance" if dist > reach() else "Especialista sem linha de tiro")
				goal = point
		elif role == Role.DEMO and _pick_rocket_target():
			if lined == 0.0:
				squad.notify_order("Foguete no blindado!" if _focus is Tank else "Foguete no grupo!")
			_lining = lined + 0.2
			_draw_smg(false)
			goal = global_position
		else:
			_watch()
	if _agent.target_position.distance_to(goal) > 0.65:
		_agent.target_position = goal
	if _focus and (_smg_cd if _smg_out else _shot_cd) <= 0.0 and (_lining == 0.0 or _lining > LINE_UP):
		var aim := _point - chest()
		if absf(angle_difference(rotation.y, atan2(-aim.x, -aim.z))) < 0.18:
			_fire()


func _patient() -> Node3D:
	var best: Node3D
	var lowest := 95.0
	var candidates: Array = []
	candidates.append_array(squad.members)
	if not squad.player.vehicle:
		candidates.append(squad.player)
	for p in candidates:
		if p == self or p.health <= 0.0 or p.health >= lowest:
			continue
		if global_position.distance_to(p.global_position) > 13.0:
			continue
		if squad.holding and squad.anchor.distance_to(p.global_position) > 6.0:
			continue
		lowest = p.health
		best = p
	return best


func _clear(point: Vector3, intended: CollisionObject3D = null) -> bool:
	var mask := Game.LAYER_SIGHT | Game.LAYER_VEHICLE | Game.LAYER_CIVILIAN
	if intended:
		mask |= Game.LAYER_ENEMY | Game.LAYER_PLAYER
	var query := PhysicsRayQueryParameters3D.create(chest(), point, mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit:
		return true
	if hit.collider != intended:
		return false
	# Uma elevação do mesmo terreno pode bloquear o ponto marcado.
	return intended is Enemy or intended is Armor or hit.position.distance_to(point) < 0.5


## O primeiro contato não quebra a furtividade. Só reage a quem já entrou em combate.
func _watch() -> void:
	var nearest := reach()
	for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
		var point := enemy.global_position + Vector3.UP * 1.2
		var dist := chest().distance_to(point)
		if dist > nearest or not _clear(point, enemy):
			continue
		squad.contact(self, enemy)
		if enemy.raised_alarm() and (role != Role.DEMO or dist <= SMG_REACH):
			nearest = dist
			_focus = enemy
			_point = point
	if _focus:
		_draw_smg(true)


## Escolhe um tanque ou um grupo já em combate. Um inimigo sozinho fica para a submetralhadora.
func _pick_rocket_target() -> bool:
	if _shot_cd > 0.0 or _rocket_gap > 0.0:
		return false
	var nearest: float = REACH[role]
	for armor: Armor in get_tree().get_nodes_in_group("armor"):
		if not armor is Tank or armor.team != Armor.Team.ENEMY or not _fighting(armor):
			continue
		var dist := chest().distance_to(armor.center())
		var point := _lead(armor.center(), armor.velocity)
		if dist < nearest and _safe_rocket(point) and _clear(point, armor):
			nearest = dist
			_focus = armor
			_point = point
	if _focus:
		return true
	var most := GROUP_SIZE - 1
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy: Enemy in enemies:
		if not enemy.raised_alarm() or chest().distance_to(enemy.global_position) > REACH[role]:
			continue
		var count := enemies.filter(func(e: Enemy) -> bool:
			return e.is_alive() and e.global_position.distance_to(enemy.global_position) <= GROUP_RADIUS).size()
		if count <= most:
			continue
		var point := _lead(enemy.global_position + Vector3.UP * 1.2, enemy.velocity)
		if _safe_rocket(point) and _spares_walls(point) and _clear(point, enemy):
			most = count
			_focus = enemy
			_point = point
	return _focus != null


func _fighting(armor: Armor) -> bool:
	return armor.get_children().any(func(n: Node) -> bool: return n is ArmorAI and n.alert)


func _lead(point: Vector3, speed: Vector3) -> Vector3:
	return point + speed * (chest().distance_to(point) / ROCKET_SPEED)


func _civilian_near(point: Vector3) -> bool:
	for civil: Hostage in get_tree().get_nodes_in_group("hostages"):
		if civil.chest().distance_to(point) < SAFE_DISTANCE:
			return true
	return false


func _safe_rocket(point: Vector3) -> bool:
	if _civilian_near(point):
		return false
	if squad.player.chest().distance_to(point) < SAFE_DISTANCE:
		return false
	for member in squad.members:
		if member.health > 0.0 and member.chest().distance_to(point) < SAFE_DISTANCE:
			return false
	return not get_tree().get_nodes_in_group("armor").any(func(a: Armor) -> bool:
		return a.team == Armor.Team.PLAYER and a.center().distance_to(point) < SAFE_DISTANCE)


## Abrir passagem nas paredes muda a rota da missão: só com ordem.
func _spares_walls(point: Vector3) -> bool:
	return not get_tree().get_nodes_in_group("masonry").any(func(wall: Node) -> bool:
		return wall.exposed(point, GROUP_RADIUS))


## Depois do combate ele segue com a arma que já tem nas mãos.
func _draw_smg(on: bool) -> void:
	if role != Role.DEMO or _smg_out == on:
		return
	_smg_out = on
	_body.use_smg(on)
	_smg_cd = 0.4


func _fire() -> void:
	var from := chest()
	var dir := from.direction_to(_point)
	if role == Role.DEMO and not _smg_out:
		if _civilian_near(_point):
			squad.notify_order("Civil a menos de 9 m do alvo")
			return
		if squad.player.chest().distance_to(_point) < SAFE_DISTANCE:
			squad.notify_order("Fique a pelo menos 9 m do alvo")
			return
		for member in squad.members:
			if member.health > 0.0 and member.chest().distance_to(_point) < SAFE_DISTANCE:
				squad.notify_order("Aliado a menos de 9 m do alvo")
				return
		squad.rocket_launched()
		Shell.launch(from, dir * ROCKET_SPEED, 140.0, self, Shell.Kind.ROCKET).thin_trail()
		Sfx.play_at("rocket", from, 1.0, 200.0)
		_shot_cd = reload_time(level, gear)
		_rocket_gap = TANK_GAP if _focus is Tank else GROUP_GAP
	else:
		Fx.root.soldier_casing(_body.muzzle, velocity)
		var sniper := role == Role.SNIPER
		var hit := randf() < (accuracy(level) / 100.0 if sniper else 0.55)
		if hit:
			_focus.take_damage(75.0 if sniper else SMG_DAMAGE if _smg_out else 18.0, from, false, _point)
			Fx.root.impact(_point, -dir, Color(0.5, 0.08, 0.06))
		Fx.root.tracer(_body.muzzle.global_position, _point if hit else _point + Vector3.RIGHT, Color("8ddeff"))
		Sfx.play_at("sniper_shot" if sniper else "enemy_shot", from, -4.0)
		if _smg_out:
			_smg_cd = SMG_INTERVAL
		else:
			_shot_cd = INTERVAL[role]
	exposed = 5.0
	Fx.root.flash(_body.muzzle.global_position)
	get_tree().call_group("enemies", "hear", from, 65.0)
