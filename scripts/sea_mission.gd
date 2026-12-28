class_name SeaMission
extends Mission
## Missão do mar: decolar, defender o porta-aviões, afundar o navio inimigo e pousar.

enum Step { EMBARK, TAKEOFF, RAID, SHIP, LAND, DONE }

const WAVES: Array[Dictionary] = [
	{"bombers": 2, "fighters": 1, "text": "Bombardeiros vindo do norte: proteja o porta-aviões"},
	{"bombers": 2, "fighters": 2, "text": "Segunda onda: bombardeiros com escolta"},
	{"bombers": 3, "fighters": 3, "text": "Última onda: eles vêm com tudo"},
]
const ESCORT := 2
## De onde as ondas vêm.
const SPAWN_Z := -2050.0
## Ponto por onde a volta ao convés começa, em relação ao toque.
const APPROACH := Vector3(0, 75, 620)

var step := Step.EMBARK
var jet: Jet
var carrier: Carrier
var ship: Ship
var raiders: Array[Jet] = []

var _world: SeaWorld
var _wave := 0
var _warn_cd := 0.0
var _used_flares := false


func _begin() -> void:
	_world = main.world
	carrier = _world.carrier
	carrier.destroyed.connect(func(_a: Armor) -> void:
		_hud.banner("O porta-aviões foi destruído")
		_after(3.0, failed.emit))
	carrier.damaged.connect(_on_carrier_hit)
	_hud.ward = carrier
	_hud.ward_name = "PORTA-AVIÕES"
	jet = Jet.new()
	jet.team = Armor.Team.PLAYER
	jet.max_health = 650.0
	jet.world = _world
	jet.position = Vector3(Carrier.CATAPULT.x, Carrier.DECK, Carrier.CATAPULT.y)
	main.add_armor(jet)
	_build_ship()
	_refresh()


func _build_ship() -> void:
	ship = Ship.new()
	ship.position = Vector3(SeaWorld.SHIP.x, 0, SeaWorld.SHIP.y)
	ship.rotation.y = SeaWorld.SHIP_YAW
	ship.destroyed.connect(_on_ship_destroyed)
	main.add_armor(ship)
	var radar := Radar.new()
	_mount(radar, Ship.RADAR, null)
	radar.max_health = 300.0
	radar.health = 300.0
	for at in Ship.FLAKS:
		var f := Flak.new()
		var gunner := ArmorAI.new()
		gunner.sight = 540.0
		gunner.settle = 0.2
		gunner.lead = 1.0
		gunner.tolerance = 0.08
		gunner.error_rate = 0.018
		_mount(f, at, gunner)
		f.shell_speed = 330.0
		f.shell_damage = 20.0
		# No convés não há para onde correr.
		_man(f, true)
	var sam := Sam.new()
	var operator := SamAI.new()
	operator.radar = radar
	_mount(sam, Ship.SAM, operator)
	operator.sight = 780.0
	sam.missile_speed = 215.0
	sam.missile_turn = 0.7
	sam.reload_time = 7.0
	sam.shell_damage = 190.0


func _mount(part: Armor, at: Vector3, brain: ArmorAI) -> void:
	part.position = ship.to_global(at)
	part.rotation.y = ship.rotation.y
	main.add_armor(part, brain)
	ship.parts.append(part)


func _process(delta: float) -> void:
	_warn_cd -= delta
	_used_flares = _used_flares or jet.flares_left > 0.0
	if step == Step.EMBARK and _player.vehicle:
		step = Step.TAKEOFF
	if step == Step.TAKEOFF and jet.phase == Jet.Phase.FLYING:
		step = Step.RAID
		_hud.banner(Settings.hint("{move_forward}: acelerar     {move_back}: frear     o nariz segue o olhar"))
		_after(4.5, _send_wave)
	if step == Step.LAND and jet.alive and jet.phase == Jet.Phase.PARKED:
		step = Step.DONE
		jet.can_launch = false
		_hud.banner("Bem-vindo de volta!")
		_after(2.2, completed.emit)
	_refresh()


func _send_wave() -> void:
	if not _player.alive or not carrier.alive or _wave >= WAVES.size():
		return
	var wave := WAVES[_wave]
	_wave += 1
	_hud.banner(wave.text)
	var side := randf_range(-500.0, 500.0)
	for i: int in wave.bombers:
		_spawn(JetAI.Job.BOMB, Vector3(side + (i - 1) * 130.0, 130.0 + i * 12.0, SPAWN_Z - i * 260.0))
	for i: int in wave.fighters:
		_spawn(JetAI.Job.HUNT, Vector3(side + 220.0 - i * 440.0, 220.0 + i * 25.0, SPAWN_Z + 300.0))


func _spawn(job: JetAI.Job, at: Vector3) -> void:
	var j := Jet.new()
	j.team = Armor.Team.ENEMY
	j.heavy = job == JetAI.Job.BOMB
	j.stripe = Color(0.68, 0.12, 0.09)
	j.world = _world
	j.position = at
	j.rotation.y = PI
	if j.heavy:
		j.paint = Color(0.27, 0.29, 0.23)
		j.size = 1.3
		j.max_health = 430.0
		j.pace = 0.66
		j.agility = 0.5
		j.missile_damage = 130.0
		j.missile_speed = 135.0
		j.missile_turn = 0.8
	else:
		j.paint = Color(0.29, 0.26, 0.22)
		j.size = 1.6
		j.max_health = 230.0
		j.pace = 0.92
		j.agility = 0.85
		j.missile_damage = 170.0
		j.missile_speed = 215.0
		j.missile_turn = 0.66
	var brain := JetAI.new()
	brain.job = job
	brain.carrier = carrier
	main.add_armor(j, brain)
	j.mg_armor_damage = 9.0
	j.mg_spread = 0.006
	j.airborne()
	j.destroyed.connect(_on_raider_down)
	raiders.append(j)


func _on_raider_down(a: Armor) -> void:
	raiders.erase(a)
	if step != Step.RAID or not raiders.is_empty():
		return
	if _wave < WAVES.size():
		_hud.banner("Onda repelida. Há mais no radar")
		_after(6.0, _send_wave)
	else:
		_go_for_ship()


func _go_for_ship() -> void:
	if not ship.alive:
		_go_home()
		return
	step = Step.SHIP
	_hud.banner("Céu limpo: afunde o navio que comanda o ataque")
	_after(5.0, func() -> void:
		if step == Step.SHIP and _player.alive:
			for i in ESCORT:
				_spawn(JetAI.Job.HUNT, ship.global_position + Vector3(-300.0 + i * 600.0, 260.0, -500.0)))


func last_secrets() -> void:
	if not _used_flares:
		reveal(1)


func _on_ship_destroyed(_a: Armor) -> void:
	# A guarnição dos canhões afunda com o navio.
	for e: Enemy in main.enemies.duplicate():
		e.take_damage(99999.0, ship.global_position)
		e.reparent(ship)
	if step < Step.SHIP:
		reveal(0)
	if step == Step.SHIP:
		_go_home()
	elif step < Step.SHIP:
		_hud.banner("Navio inimigo afundado!")


## Sem o navio que os comanda, os caças que sobraram vão embora.
func _go_home() -> void:
	step = Step.LAND
	jet.runway = carrier
	for r in raiders:
		for n in r.get_children():
			if n is JetAI:
				n.queue_free()
		r.machine_gun = false
		r.throttle = 1.0
		r.wish_dir = Vector3(randf_range(-0.3, 0.3), 0.12, -1).normalized()
		r.remove_from_group("armor")
	raiders.clear()
	_hud.banner("Navio afundado! Volte e pouse no porta-aviões")


func _on_carrier_hit(_from: Vector3) -> void:
	if _warn_cd <= 0.0 and carrier.alive:
		_warn_cd = 9.0
		_hud.banner("O porta-aviões foi atingido!")


## Entrada da rampa de descida, atrás do navio.
func approach() -> Vector3:
	return carrier.touchdown() + APPROACH


func _refresh() -> void:
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	match step:
		Step.EMBARK:
			goals = [{"text": "Entre no caça", "done": false}]
			marks.append({"pos": jet.center() + Vector3(0, 3.0, 0), "text": "Caça"})
		Step.TAKEOFF:
			goals = [{"text": "Decole", "done": false}]
		Step.RAID:
			goals = [{"text": "Proteja o porta-aviões: onda %d / %d" % [maxi(_wave, 1), WAVES.size()], "done": false}]
			if not raiders.is_empty():
				goals.append({"text": "Inimigos no ar: %d" % raiders.size(), "done": false})
		Step.SHIP:
			goals = [{"text": "Afunde o navio inimigo", "done": false}]
			# Com os mísseis já travados no navio, os colchetes bastam.
			var aimed := is_instance_valid(jet.lock_target) and (jet.lock_target == ship or jet.lock_target in ship.parts)
			if not aimed:
				marks.append({"pos": ship.center() + Vector3(0, 22.0, 0), "text": "Navio"})
		Step.LAND, Step.DONE:
			goals = [{"text": "Pouse no porta-aviões", "done": step == Step.DONE}]
			if step == Step.LAND and jet.phase == Jet.Phase.FLYING:
				var close := jet.can_land()
				marks.append({"pos": carrier.touchdown() + Vector3(0, 8, 0) if close else approach(), "text": "Convés" if close else "Aproximação"})
	for r in raiders:
		marks.append({"pos": r.center() + Vector3(0, 7.0, 0), "text": "Bombardeiro" if r.heavy else "Caça inimigo", "armor": r})
	_hud.set_objectives("OBJETIVO", goals)
	_hud.markers = marks
