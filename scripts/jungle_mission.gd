class_name JungleMission
extends Mission
## Missão da selva: destruir os radares, pousar para embarcar a equipe e voltar à base.

enum Step { EMBARK, RADARS, PICKUP, RETURN, DONE }

const TEAM := 4
## Distância do ponto em que a equipe aceita embarcar.
const REACH := 17.0
const BOARD_GAP := 1.6
## Intervalo entre os saltos na base, e o máximo que a vitória espera por eles.
const EXIT_GAP := 0.45
const EXIT_LIMIT := 9.0
const TEAM_REPAIR := 350.0
## Por onde a emboscada chega, em relação à equipe.
const AMBUSH_DIST := 46.0
const INTERCEPTOR := Vector2(20, -205)

var step := Step.EMBARK
var chopper: Chopper
var radars: Array[Radar] = []
var team: Array[Ally] = []
var aboard := 0
var interceptor: Chopper
var boat: PatrolVehicle

var _world: JungleWorld
## Antiaéreos e lançadores ainda de pé.
var _threats := 0
var _waves := 0
var _was_landed := false
## Há quanto tempo o helicóptero espera no chão.
var _wait := 0.0
## Quem já desceu na base e ainda corre para as barracas.
var _running := 0
var _exit_t := 0.0
var _exit_cd := 0.6


func _begin() -> void:
	_world = main.world
	for i in JungleWorld.SITES.size():
		_build_defences(i)
	for i in TEAM:
		var a := Ally.new()
		var p := JungleWorld.PICKUP + Vector2(-8.5 + (i % 2) * 2.4, -5.5 + i * 3.6)
		a.position = _world.ground(p.x, p.y, 0.1)
		a.rotation.y = -PI / 2.0
		a.boarded.connect(_on_boarded)
		team.append(a)
		_world.add_child(a)
	_spawn_chopper()
	boat = PatrolVehicle.new()
	boat.kind = PatrolVehicle.Kind.BOAT
	boat.world = _world
	boat.position = Vector3(_world.river_x(194), JungleWorld.WATER, 194)
	boat.rotation.y = -atan(_world.river_x(193) - boat.position.x)
	main.add_armor(boat)
	_refresh()


func _build_defences(i: int) -> void:
	var site := JungleWorld.SITES[i]
	var at := _world.radar_at(i)
	var r := Radar.new()
	r.name = site.label
	r.position = _world.ground(at.x, at.y)
	r.destroyed.connect(_on_radar_destroyed)
	radars.append(r)
	main.add_armor(r)
	for o: Vector2 in site.flaks:
		var f := Flak.new()
		f.position = _world.ground(site.center.x + o.x, site.center.y + o.y)
		f.rotation.y = PI
		var gunner := ArmorAI.new()
		gunner.sight = 135.0
		gunner.settle = 0.25
		gunner.lead = 0.65
		gunner.tolerance = 0.07
		gunner.error_rate = 0.04
		_count_threat(f)
		main.add_armor(f, gunner)
		_man(f)
	for o: Vector2 in site.sams:
		var s := Sam.new()
		s.position = _world.ground(site.center.x + o.x, site.center.y + o.y)
		s.rotation.y = PI
		var operator := SamAI.new()
		operator.radar = r
		_count_threat(s)
		main.add_armor(s, operator)


func _count_threat(a: Armor) -> void:
	_threats += 1
	a.destroyed.connect(func(_a: Armor) -> void:
		_threats -= 1
		if _threats == 0:
			reveal(0))


func _spawn_chopper() -> void:
	chopper = Chopper.new()
	chopper.team = Armor.Team.PLAYER
	chopper.max_health = 800.0
	chopper.world = _world
	chopper.position = _world.ground(JungleWorld.PAD.x, JungleWorld.PAD.y, 0.15)
	chopper.destroyed.connect(_on_chopper_destroyed)
	main.add_armor(chopper)


## Vazio, o helicóptero é reposto na base; com a equipe a bordo, acabou.
func _on_chopper_destroyed(_a: Armor) -> void:
	if not _player.alive or _player.vehicle == _a:
		return
	if aboard > 0:
		failed.emit()
		return
	_hud.banner("Helicóptero perdido: um reserva está na base")
	_after(4.0, func() -> void:
		chopper.queue_free()
		_spawn_chopper())


func pickup(offset := 0.0) -> Vector3:
	return _world.ground(JungleWorld.PICKUP.x, JungleWorld.PICKUP.y, offset)


func pad(offset := 0.0) -> Vector3:
	return _world.ground(JungleWorld.PAD.x, JungleWorld.PAD.y, offset)


func _process(delta: float) -> void:
	if step == Step.EMBARK and _player.vehicle == chopper:
		step = Step.RADARS
		_hud.banner(Settings.hint("{jump}: subir     {crouch}: descer"))
		_after(6.0, func() -> void:
			if step == Step.RADARS and _player.vehicle:
				_hud.banner("Destrua os três radares"))
	if step == Step.PICKUP:
		_pick_up(delta)
	if step == Step.RETURN and chopper.landed and chopper.driver and _flat_dist(pad()) < 14.0:
		step = Step.DONE
		settled = true
		chopper.safe = true
		chopper.unloading = true
		_hud.banner("Equipe a salvo!")
	elif step == Step.DONE and not main.finished:
		_unload(delta)
	_refresh()


func _pick_up(delta: float) -> void:
	var near := _flat_dist(pickup())
	if _waves == 0 and near < 95.0:
		_waves = 1
		_hud.banner("A equipe está sob ataque: pouse e embarque todos")
		_send_wave(4)
	# Pousado e perto: a equipe corre para bordo. Se decolar antes, quem ficou volta.
	var ready := chopper.alive and chopper.landed and near < REACH
	if ready and not _was_landed and _waves < 3:
		_waves += 1
		_send_wave(3)
	_was_landed = ready
	# Embarcam um de cada vez, enquanto os outros dão cobertura.
	_wait = _wait + delta if ready else 0.0
	for i in team.size():
		team[i].ride = chopper if ready and _wait > i * BOARD_GAP + 0.5 else null


## A equipe salta e corre para as barracas; a vitória espera todos entrarem.
func _unload(delta: float) -> void:
	# A bordo, quem o protege é o helicóptero.
	_player.safe = _player.vehicle == null
	_exit_t += delta
	_exit_cd -= delta
	if chopper.has_passengers() and _exit_cd <= 0.0:
		_exit_cd = EXIT_GAP
		var shelters: Array[Vector3] = []
		for t in JungleWorld.TENTS:
			shelters.append(_world.ground(JungleWorld.BASE.x + t.x, JungleWorld.BASE.y + t.y))
		var a := chopper.let_off(shelters)
		a.arrived.connect(func() -> void: _running -= 1)
		_running += 1
		_world.add_child(a)
	if (not chopper.has_passengers() and _running == 0 and _exit_t > 2.0) or _exit_t > EXIT_LIMIT:
		completed.emit()


func _on_boarded(a: Ally) -> void:
	team.erase(a)
	chopper.take_aboard(a)
	aboard += 1
	_wait = 0.5
	Sfx.play("swap", 0.0)
	if team.is_empty():
		step = Step.RETURN
		# O alívio depois do cerco: a volta ainda tem um combate.
		chopper.health = minf(chopper.health + TEAM_REPAIR, chopper.max_health)
		_hud.banner("Todos a bordo! A equipe fez reparos: volte para a base")
		_after(5.0, _send_interceptor)


func _on_radar_destroyed(r: Armor) -> void:
	radars.erase(r)
	if not radars.is_empty():
		_hud.banner("Radar destruído: falta 1" if radars.size() == 1 else "Radar destruído: faltam %d" % radars.size())
		return
	if step > Step.RADARS:
		return
	step = Step.PICKUP
	_hud.banner("Radares destruídos! Pouse na fumaça verde a oeste da ponte")
	Fx.root.smoke_column(pickup(0.1) + Vector3(9.0, 0, 6.0), Color(0.5, 0.88, 0.48), 1.1)


func _send_wave(count: int) -> void:
	if not _player.alive or step != Step.PICKUP:
		return
	var map := _world.get_world_3d().navigation_map
	# Sai da mata de um lado só, para o jogador saber para onde virar.
	var side := randf_range(-0.6, 0.6) + (0.0 if _waves % 2 == 1 else 2.2)
	for i in count:
		var a := side + (i - count / 2.0) * 0.28
		var p := JungleWorld.PICKUP + Vector2(cos(a), -sin(a)) * randf_range(AMBUSH_DIST, AMBUSH_DIST + 8.0)
		var e := Enemy.new()
		e.hunter = true
		e.kind = Enemy.Kind.ROCKET if i == 0 else Enemy.Kind.SOLDIER
		e.position = NavigationServer3D.map_get_closest_point(map, _world.ground(p.x, p.y))
		main.add_enemy(e)


func _send_interceptor() -> void:
	if not _player.alive or step != Step.RETURN:
		return
	_hud.banner("Helicóptero inimigo vindo do norte!")
	interceptor = Chopper.new()
	interceptor.team = Armor.Team.ENEMY
	interceptor.paint = Color(0.36, 0.33, 0.28)
	interceptor.max_health = 340.0
	interceptor.mg_armor_damage = 5.0
	interceptor.rocket_damage = 65.0
	interceptor.world = _world
	interceptor.position = _world.ground(INTERCEPTOR.x, INTERCEPTOR.y, 40.0)
	interceptor.rotation.y = PI
	interceptor.landed = false
	interceptor.destroyed.connect(func(_a: Armor) -> void:
		_hud.banner("Helicóptero inimigo abatido!")
		if step == Step.RETURN:
			reveal(1))
	main.add_armor(interceptor, ChopperAI.new())


func _flat_dist(to: Vector3) -> float:
	return Vector2(chopper.global_position.x - to.x, chopper.global_position.z - to.z).length()


func _refresh() -> void:
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	match step:
		Step.EMBARK:
			goals = [{"text": "Entre no helicóptero", "done": false}]
		Step.RADARS:
			var total := JungleWorld.SITES.size()
			goals = [{"text": "Destrua os radares: %d / %d" % [total - radars.size(), total], "done": false}]
			for r in radars:
				marks.append({"pos": r.dish() + Vector3(0, 3.0, 0), "text": r.name})
		Step.PICKUP:
			goals = [{"text": "Pouse e embarque a equipe: %d / %d" % [aboard, TEAM], "done": false}]
			marks.append({"pos": pickup(5.0), "text": "Equipe"})
		Step.RETURN, Step.DONE:
			goals = [{"text": "Pouse na base com a equipe", "done": step == Step.DONE}]
			marks.append({"pos": pad(5.0), "text": "Base"})
			if interceptor and interceptor.alive:
				marks.append({"pos": interceptor.center() + Vector3(0, 4.0, 0), "text": "Inimigo"})
	if _player.vehicle == null and chopper.alive:
		marks.push_front({"pos": chopper.center() + Vector3(0, 3.5, 0), "text": "Helicóptero"})
	if not _player.vehicle and boat.alive:
		marks.append({"pos": boat.center() + Vector3.UP * 2, "text": "Lancha"})
	_hud.set_objectives("OBJETIVO", goals)
	_hud.markers = marks
