class_name PlainsMission
extends Mission
## Missão da planície: romper a linha de canhões, vencer o contra-ataque e derrubar o posto.

enum Step { EMBARK, GUNS, COUNTER, HQ, DONE }

var step := Step.EMBARK
var guns: Array[AtGun] = []
var tanks: Array[Tank] = []
var bunker: Bunker
var player_tank: Tank

var _world: PlainsWorld
var _counter_sent := false
var _tanks_lost := 0


func _begin() -> void:
	_world = main.world
	_backup = [Enemy.Kind.ROCKET, Enemy.Kind.SOLDIER, Enemy.Kind.SOLDIER]
	for p in _world.guns:
		var g := AtGun.new()
		g.position = _world.ground(p.x, p.y)
		g.rotation.y = PI # virado para o sul, de onde vem o jogador
		g.destroyed.connect(_on_gun_destroyed)
		guns.append(g)
		main.add_armor(g, ArmorAI.new())
		for i in AtGun.SEATS.size():
			var e := Enemy.new()
			g.enlist(e)
			main.add_enemy(e)
	for p in PlainsWorld.GUARD_TANKS:
		_spawn_enemy_tank(p, false)
	bunker = Bunker.new()
	bunker.position = _world.ground(PlainsWorld.HQ.x, PlainsWorld.HQ.y)
	bunker.destroyed.connect(func(_a: Armor) -> void:
		if step <= Step.GUNS:
			reveal(0)
		_hud.banner("Posto de comando destruído!")
		_advance())
	main.add_armor(bunker)
	_spawn_player_tank()
	var parking := [Vector2(1, 134), Vector2(6, 135), Vector2(11, 135), Vector2(2, 140), Vector2(-13, 137)]
	for i in parking.size():
		var v := PatrolVehicle.new()
		v.kind = i as PatrolVehicle.Kind
		v.world = _world
		v.position = _world.ground(parking[i].x, parking[i].y)
		main.add_armor(v)
	_refresh()


func _process(_delta: float) -> void:
	if step == Step.EMBARK and _player.vehicle == player_tank:
		step = Step.GUNS
		_hud.banner("Destrua os canhões antitanque")
	_refresh()


func _spawn_player_tank() -> void:
	player_tank = Tank.new()
	player_tank.team = Armor.Team.PLAYER
	player_tank.max_health = 1000.0
	player_tank.reload_time = 2.6
	player_tank.shell_damage = 270.0
	player_tank.turn_rate = 1.15
	player_tank.world = _world
	player_tank.position = _world.ground(PlainsWorld.TANK_START.x, PlainsWorld.TANK_START.y)
	player_tank.destroyed.connect(_on_player_tank_destroyed)
	main.add_armor(player_tank)


## Vazio, o tanque é reposto na base, para a missão nunca ficar sem saída.
func _on_player_tank_destroyed(_a: Armor) -> void:
	if not _player.alive or _player.vehicle == _a:
		return
	_hud.banner("Tanque perdido: um reserva está na base")
	_after(3.0, func() -> void:
		player_tank.queue_free()
		_spawn_player_tank())


func _spawn_enemy_tank(at: Vector2, alert: bool) -> void:
	var t := Tank.new()
	t.paint = Color(0.4, 0.37, 0.31)
	t.max_health = 500.0
	t.reload_time = 5.0
	t.shell_damage = 110.0
	t.turn_rate = 0.7
	t.world = _world
	t.position = _world.ground(at.x, at.y)
	t.rotation.y = PI
	t.destroyed.connect(func(_a: Armor) -> void:
		tanks.erase(t)
		if _player.alive and _player.vehicle == null:
			reveal(1)
		_tanks_lost += 1
		_advance())
	tanks.append(t)
	var brain := ArmorAI.new()
	brain.alert = alert
	main.add_armor(t, brain)
	brain._last_seen = _player.global_position


func _on_gun_destroyed(g: Armor) -> void:
	guns.erase(g)
	if not guns.is_empty():
		_hud.banner("Canhão destruído: faltam %d" % guns.size() if guns.size() > 1 else "Canhão destruído: falta 1")
	_advance()


func _advance() -> void:
	if step == Step.DONE:
		return
	if step <= Step.GUNS and guns.is_empty():
		step = Step.COUNTER
		objective_done.emit()
		_hud.banner("Contra-ataque! Blindados vindo do norte")
		for i in PlainsWorld.COUNTER_TANKS.size():
			_after(1.0 + i * 10.0, func() -> void:
				_spawn_enemy_tank(PlainsWorld.COUNTER_TANKS[i], true)
				_counter_sent = i == PlainsWorld.COUNTER_TANKS.size() - 1)
	if step == Step.COUNTER and _counter_sent and tanks.is_empty():
		step = Step.HQ
		objective_done.emit()
		if bunker.alive:
			_hud.banner("Caminho livre: destrua o posto de comando")
	if step == Step.HQ and not bunker.alive:
		step = Step.DONE
		objective_done.emit()
		_after(3.5, completed.emit)


func _refresh() -> void:
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	var lost := _world.guns.size() - guns.size()
	match step:
		Step.EMBARK:
			goals = [{"text": "Entre no tanque", "done": false}]
		Step.GUNS:
			goals = [{"text": "Destrua os canhões antitanque: %d / %d" % [lost, _world.guns.size()], "done": false}]
			for g in guns:
				marks.append({"pos": g.center() + Vector3(0, 2.5, 0), "text": "Canhão" if g.manned() else "Canhão sem guarnição"})
		Step.COUNTER:
			var total := PlainsWorld.GUARD_TANKS.size() + PlainsWorld.COUNTER_TANKS.size()
			goals = [{"text": "Destrua os blindados: %d / %d" % [_tanks_lost, total], "done": false}]
			for t in tanks:
				marks.append({"pos": t.center() + Vector3(0, 3.0, 0), "text": "Blindado"})
		Step.HQ, Step.DONE:
			goals = [{"text": "Destrua o posto de comando", "done": not bunker.alive}]
			if bunker.alive:
				marks.append({"pos": bunker.center() + Vector3(0, 5.0, 0), "text": "Posto de comando"})
	# A pé, o tanque é sempre a primeira indicação.
	if _player.vehicle == null and player_tank and player_tank.alive:
		marks.push_front({"pos": player_tank.center() + Vector3(0, 2.5, 0), "text": "Tanque"})
	_hud.set_objectives("OBJETIVO", goals)
	_hud.markers = marks
