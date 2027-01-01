extends Node
## Teste automático: joga trechos da missão e salva imagens em tests/out.
## Uso: tests/run.sh (roda as partes ao mesmo tempo) ou uma parte só:
##   godot --path . res://tests/smoke.tscn -- --test --part=movement

var main: Node
var player: Player
var failures := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://tests/out")
	var part := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	Game.night = "--night" in OS.get_cmdline_user_args()
	# Os testes de armas contam com o arsenal inteiro; o da carreira começa do zero.
	for i in Gun.PRIMARIES.size():
		Progress.owned.append(Career.gun_id(i))
		for slot: String in GunMods.FITS[i]:
			for k in range(1, Career.PARTS[slot].size()):
				Progress.owned.append(Career.part_id(i, slot, k))
	var parts := {
		"tactics": _tactics, "roster": _roster, "city": _city, "quarantine": _quarantine,
		"career": _career, "secrets": _secrets, "dossiers": _dossiers, "career_views": _career_views, "title_views": _title_views, "weather": _weather, "shadow": _shadow, "squad": _squad,
		"effects": _effects, "impact": _impact, "movement": _movement, "views": _views, "shooting": _shooting,
		"pistol": _pistol, "arsenal": _arsenal, "hands": _hands, "grenade": _grenade, "mission": _mission, "antenna": _antenna,
		"stealth": _stealth_and_patrol, "combat": _combat_and_defeat, "kinds": _kinds, "kinds_views": _kinds_views, "voices": _voices,
		"patrol": _patrol, "boat": _patrol, "handling": _handling, "tank": _tank, "crew": _gun_crew, "flak": _flak_crew, "plains": _plains, "chopper": _chopper, "missile": _missile,
		"jungle": _jungle, "jungle_views": _jungle_views, "desert_views": _desert_views,
		"jet": _jet, "jet_safety": _jet_safety, "dogfight": _dogfight, "sea": _sea, "sea_views": _sea_views, "fps": _fps, "options": _options, "options_views": _options_views, "restart": _restart,
		"base": _base, "base_views": _base_views}
	var missions := {"patrol": 1, "handling": 1, "boat": 2, "tank": 1, "crew": 1, "flak": 2, "plains": 1, "chopper": 2, "missile": 2, "jungle": 2, "jungle_views": 2,
		"jet": 3, "jet_safety": 3, "dogfight": 3, "sea": 3, "sea_views": 3, "shadow": 4, "city": 5,
		"base": Game.BASE, "base_views": Game.BASE, "career_views": Game.BASE, "title_views": Game.BASE, "quarantine": 6}
	check("parte existe", part == "" or parts.has(part), part)
	for key: String in parts:
		if part == "" or part == key:
			Game.mission = missions.get(key, 0)
			await _load_main()
			await parts[key].call()
	# Em tempo acelerado, o áudio ainda pode estar tocando ao terminar a cena.
	# Dê tempo ao mixer para liberar as vozes antes de encerrar o Godot.
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in get_tree().root.find_children("*", kind, true, false):
			sound.stop()
	get_tree().paused = true
	for i in 6:
		OS.delay_msec(20)
		await get_tree().process_frame
	print("RESULTADO: ", "OK" if failures == 0 else "%d FALHA(S)" % failures)
	get_tree().quit(failures)


func check(what: String, ok: bool, detail := "") -> void:
	print("[ok]    " if ok else "[FALHA] ", what, "  ", detail)
	if not ok:
		failures += 1


func _load_main() -> void:
	get_tree().paused = false
	if main:
		main.queue_free()
		await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_to_play:
		await get_tree().process_frame
	player = main.player
	await wait(0.4)


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Passa pela fila de eventos, como uma tecla real, para valer um quadro inteiro.
func press(action: String, on := true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func release(action: String) -> void:
	press(action, false)


func shot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tests/out/%s.png" % file)


func place(pos: Vector3, target: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	aim_at(target)


func aim_at(target: Vector3) -> void:
	var to := target - (player.global_position + Vector3(0, 1.62, 0))
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func freeze(on: bool) -> void:
	for e: Enemy in main.enemies:
		e.set_physics_process(not on)


func _impact() -> void:
	freeze(true)
	main.squad.stand_down()
	var soldier := await target_at(4, 7)
	soldier.rotation.y = PI
	soldier._face = PI
	var ear := player.eyes()
	var right := ear + Vector3(0.7, 0, -9)
	var left := ear + Vector3(-0.7, 0, -9)
	var hud: Hud = main.hud
	if Game.night:
		hud.toggle_night_vision()
	check("efeitos usam o volume escolhido", player._flyby.bus == Settings.EFFECTS and player._pulse.bus == Settings.EFFECTS)
	for sound: String in ["shot", "machine_gun", "enemy_shot"]:
		var bank := Sfx.stream(sound) as AudioStreamRandomizer
		check("variações de " + sound, bank != null and bank.streams_count >= 2 and bank.get_stream(0).data != bank.get_stream(1).data)
	var cover := Kit.body(main, ear + Vector3.FORWARD)
	Kit.solid_box(cover, Vector3(2.4, 2.4, 0.1), Vector3.ZERO, World.dirt)
	await wait(0.05)
	soldier._fire_bullet(right, Vector3.BACK, 6)
	await wait(0.12)
	check("bala para antes da cabeça", player.suppression == 0 and player._pass_cd == 0)
	cover.global_position = ear + Vector3.RIGHT * 0.5
	cover.rotation.y = PI / 2
	await wait(0.05)
	soldier._fire_bullet(right, Vector3.BACK, 6)
	await wait(0.12)
	check("cobertura protege também de tiro paralelo", player.suppression == 0)
	cover.queue_free()
	await wait(0.05)
	soldier._fire_bullet(ear + Vector3(4, 0, -9), Vector3.BACK, 6)
	Fx.root.tracer(left, left + Vector3.BACK * 15, Color.WHITE)
	player.bullet_pass(right, right)
	player.bullet_pass(right, ear + Vector3(0.7, 0, -0.1))
	await wait(0.12)
	check("tiro distante, aliado ou interrompido não suprime", player.suppression == 0)
	var aim := -player.camera.global_basis.z
	soldier._fire_bullet(right, Vector3.BACK, 6)
	await wait(0.07)
	var first := player.suppression
	check("passagem à direita sem dano", first > 0.3 and player._pass_cd > 0 and player.pass_direction.x > 0
		and player._flyby.position.x > 0 and player.health == Player.MAX_HEALTH and hud._hurt == 0)
	await shot("impacto_direita")
	await wait(0.14)
	soldier._fire_bullet(left, Vector3.BACK, 6)
	await wait(0.07)
	check("rajada à esquerda intensifica a supressão", player.suppression > first and player.pass_direction.x < 0
		and player._flyby.position.x < 0 and hud._pressure.visible and hud.night_vision_on() == Game.night)
	var cooldown := player._pass_cd
	for i in 8:
		player.bullet_pass(right, right + Vector3.BACK * 15)
	check("limita a pressão e preserva o assobio em curso", player.suppression == 1 and player._pass_cd == cooldown and player._flyby.position.x < 0)
	await wait(0.05)
	check("mira permanece no alvo", aim.distance_to(-player.camera.global_basis.z) < 0.0001)
	await shot("impacto_rajada")
	await wait(1.4)
	check("efeito desaparece", player.suppression == 0 and player.pass_direction.is_zero_approx() and not hud._pressure.visible)
	var close := ear + Vector3(0.65, 0, -0.65)
	Fx.root.tracer(close, close + Vector3.BACK * 1.3, Color.WHITE, 260, 0.018, true)
	var pressure := player.suppression
	check("passagem curta sem traçante visível", pressure > 0.3 and player._pass_cd > 0.0)
	get_tree().paused = true
	await wait(0.1)
	check("pausa conserva a supressão", player.suppression == pressure)
	get_tree().paused = false
	await wait(0.8)
	soldier._fire_bullet(ear + Vector3.FORWARD * 9, Vector3.BACK, 6)
	await wait(0.1)
	check("acerto direto tem só o aviso de dano", player.health < Player.MAX_HEALTH and hud._hurt > 0 and player.suppression == 0)
	player.safe = true
	player.bullet_pass(left, left + Vector3.BACK * 15)
	check("jogador protegido não sofre supressão", player.suppression == 0)
	player.safe = false
	await _impact_poses(soldier)
	await _impact_vehicle()


func _impact_poses(soldier: Enemy) -> void:
	var body := soldier._model
	soldier.stationary = true
	soldier._enter_combat(player.global_position)
	soldier._shot_cd = 10
	soldier.set_physics_process(true)
	for y: float in [1.3, 0.5, 1.62]:
		aim_at(soldier.to_global(Vector3(0.14, y, 0)))
		await wait(0.55)
		check("sem desvio residual do tronco", body.torso.rotation.is_zero_approx())
		player.weapon.spread = 0.0
		player.weapon._fire()
		await wait(0.08)
		if y == 1.3:
			check("ombro gira com o impacto", absf(body.torso.rotation.y) > 0.15 and body.legs[1].rotation.x == 0)
			await shot("impacto_ombro")
		elif y == 0.5:
			check("joelho atingido perde apoio", body.knees[1].rotation.x < -1.0 and body.torso.position.y < 0.83)
			await shot("impacto_perna")
		else:
			check("cabeça reage na baixa", not soldier.is_alive() and absf(body.head.rotation.x) > 0.3 and soldier.collision_layer == 0)
	await wait(0.6)
	check("queda acompanha a direção do disparo", body.global_basis.y.z < -0.9)
	await shot("impacto_queda")
	var heavy := find_kind(Enemy.Kind.HEAVY)
	var front := heavy.to_global(Vector3.FORWARD * 10)
	heavy.take_damage(40, front)
	heavy._model.animate(0, 0, 0.06)
	var plate := heavy._model.torso.rotation.length()
	heavy.take_damage(40, front, true)
	heavy._model.animate(0, 0, 0.06)
	check("placa amortece o tranco e novo acerto reage na cabeça", plate > 0 and plate < 0.1
		and heavy._model.head.rotation.x > 0.35 and heavy.health == Enemy.HEAVY_HEALTH - 60)
	heavy.take_damage(15, heavy.to_global(Vector3.BACK), false, heavy.to_global(Vector3(0.1, 0.4, 0)))
	for i in 40:
		heavy._model.animate(2, 0, 1.0 / 60.0)
	check("rajada não deixa desvio na passada", heavy._model.head.rotation.is_zero_approx()
		and heavy._model.knees[1].rotation.is_zero_approx() and is_equal_approx(heavy._model.legs[1].position.y, 0.86))
	var crawler := Infected.new(Infected.Stage.CRAWLER)
	crawler.position = player.global_position + Vector3(3, 0, -5)
	main.add_enemy(crawler)
	crawler.set_physics_process(false)
	crawler.body.pose(0.016, crawler.stage, 0, 0, 0, 0)
	crawler.take_damage(100, player.global_position, true)
	await wait(0.42)
	check("rastejante tomba sem se erguer", crawler.body.spine.position.y < 0.2
		and crawler.body.spine.rotation.x < -1.3 and crawler.body.rotation.is_zero_approx())


func _impact_vehicle() -> void:
	var tank := Tank.new()
	tank.world = main.world
	tank.team = Armor.Team.PLAYER
	tank.position = player.global_position + Vector3(0, 0, -14)
	tank.rotation.y = PI
	main.add_armor(tank)
	tank.set_physics_process(false)
	tank.aim_point = player.eyes() + Vector3.LEFT * 0.8
	tank.mg_spread = 0
	tank.machine_gun = true
	tank._fire_machine_gun(1.0)
	await wait(0.1)
	check("metralhadora aliada não suprime", player.suppression == 0)
	tank.team = Armor.Team.ENEMY
	tank._fire_machine_gun(1.0)
	await wait(0.1)
	check("metralhadora hostil suprime", player.suppression > 0.25)
	await wait(0.8)
	Shell.launch(player.eyes() + Vector3(1, 0, -5), Vector3.BACK * 135, 10, tank, Shell.Kind.FLAK)
	await wait(0.1)
	check("bala antiaérea passa uma vez", player.suppression > 0.25 and player.suppression < 0.56)
	tank.team = Armor.Team.PLAYER
	player.enter(tank)
	await wait(0.05)
	check("embarcar interrompe a supressão", player.suppression == 0 and not player._flyby.playing and not main.hud._pressure.visible)


func _effects() -> void:
	freeze(true)
	main.squad.anchor = player.global_position
	main.squad.holding = true
	var fx := Fx.root
	var at := Vector3(-10.5, 1.5, -27.5)
	place(Vector3(-10.5, 0.1, -24), at)
	await wait(0.3)
	var outside := Sfx.play("shot", -30.0)
	check("tiro ao ar livre", outside.bus == Settings.EFFECTS)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.BACK, at + Vector3.FORWARD, Game.LAYER_WORLD)
	var space := player.get_world_3d().direct_space_state
	var wall: Node3D = space.intersect_ray(q).collider
	check("F4 aceita a parede como alvo", main.squad._valid(wall))
	check("alvenaria protege o interior", wall.is_in_group("masonry")
		and Blast._damage_at(q.from, q.to, 7, 165) == 0)
	press("fire")
	await wait(0.05)
	release("fire")
	check("marca presa à parede", not fx._holes.is_empty() and fx._holes.back().get_parent() == wall)
	check("ejeção de cápsula", not fx._casings.is_empty())
	await shot("fx_disparo")
	if fx._casings.is_empty() or fx._holes.is_empty():
		return
	var casing: RigidBody3D = fx._casings.back()
	await wait(1.5)
	check("cápsula fica no piso", absf(casing.global_position.y) < 0.08, str(casing.global_position))
	await shot("fx_parede")
	place(Vector3(-10.5, 0.1, -20), at)
	await wait(0.2)
	var mark: Node3D = fx._holes.back()
	Blast.at(at + Vector3.BACK * 0.4, Grenade.RADIUS, Grenade.DAMAGE)
	await wait(0.24)
	await shot("fx_explosao")
	check("brecha remove colisão e marca", space.intersect_ray(q).is_empty() and not is_instance_valid(mark))
	check("tiro e explosão atravessam a brecha", Blast._damage_at(q.from, q.to, 7, 165) > 0)
	check("destroços e onda de poeira", not fx._debris.is_empty() and fx.get_children().any(func(p: Node) -> bool:
		return p is CPUParticles3D and p.emission_shape == CPUParticles3D.EMISSION_SHAPE_RING))
	var roof := PhysicsRayQueryParameters3D.create(q.to, q.to + Vector3.UP * 4, Game.LAYER_WORLD)
	check("telhado preservado", not space.intersect_ray(roof).is_empty())
	await wait(2.4)
	await shot("fx_brecha")
	var route := NavigationServer3D.map_get_path(player.get_world_3d().navigation_map,
		Vector3(-10.6, 0, -25), Vector3(-10.6, 0, -30), true)
	var direct := not route.is_empty()
	for point in route:
		direct = direct and absf(point.x + 10.6) < 0.7
	check("rota da infantaria pela abertura", direct, str(route))
	check("jogador atravessa a brecha", await walk_to(Vector3(-10.5, 0, -30), 3.0))
	await wait(0.6)
	var inside := Sfx.play("shot", -30.0)
	check("reverberação na casa", inside.bus == Sfx.ROOM_BUS and Sfx._wind_player.volume_db < -34)
	check("casa girada e área externa", Sfx.indoors(Vector3(13, 1, -33)) and not Sfx.indoors(Vector3(0, 1, -33)))
	await wait(4.2)
	check("fragmentos temporários", not is_instance_valid(casing) and not is_instance_valid(fx._debris.back()))
	# A rajada ultrapassa o limite da fila quando a primeira cápsula já expirou.
	for i in Fx.MAX_CASINGS + 1:
		fx.casing(at, Vector3.UP, false)
	await wait(0.1)
	check("limite de cápsulas", fx._casings.size() == Fx.MAX_CASINGS and is_instance_valid(fx._casings.front()))
	var first: MeshInstance3D = fx._casings.front().get_child(1)
	var last: MeshInstance3D = fx._casings.back().get_child(1)
	check("cápsulas distintas compartilham a malha", first != last and first.mesh == last.mesh)
	var dust := Fx.puffs(Color.WHITE, 8, 1.0)
	var smoke := Fx.puffs(Color.BLACK, 12, 2.0)
	check("fumaça e poeira compartilham só os recursos fixos", dust.mesh == smoke.mesh
		and dust.color_ramp != smoke.color_ramp and dust.scale_amount_curve != smoke.scale_amount_curve)
	dust.free()
	smoke.free()


func _roster() -> void:
	fresh_career()
	var path := "user://teste_esquadrao_%d.cfg" % OS.get_process_id()
	var old := ConfigFile.new()
	old.set_value("numeros", "won", 7)
	old.set_value("carreira", "experiencia", 1234)
	old.set_value("carreira", "dinheiro", 560)
	old.set_value("carreira", "compras", ["arma_1"])
	old.save(path)
	Progress.roster.records.vaz.xp = 600
	check("carreira antiga abre com seis fichas novas", Progress.load_from(path) and Progress.roster.records.size() == 6
		and Progress.roster.level("vaz") == 1 and Progress.stats.won == 7 and Progress.xp == 1234 and Progress.cash == 560 and Progress.owns_gun(1))
	check("carreira antiga mantém a carga leve", Progress.roster.gear.values().count("leve") == 6)
	old.set_value("esquadrao", "lima", {"xp": 100})
	old.set_value("carga_esquadrao", "lima", "luneta")
	old.set_value("carga_esquadrao", "vaz", 55)
	old.set_value("carga_esquadrao", "reis", "colete")
	old.save(path)
	check("carga inválida não apaga XP nem a carga de outro soldado", Progress.load_from(path)
		and Progress.roster.gear.lima == "leve" and Progress.roster.gear.vaz == "leve"
		and Progress.roster.level("lima") == 2 and Progress.roster.gear.reis == "colete")
	var loadout := Game.Plan.new(0, false)
	loadout.gear.lima = "bolsa"
	loadout.gear.vaz = "luneta"
	loadout.gear.cruz = "suporte"
	Progress.equip_squad(loadout)
	check("itens da equipe são gratuitos", Progress.cash == 560 and not Progress.has_gear("colete"))
	for i in 6:
		var team := {"lima": true}
		if i < 3:
			team.vaz = true
		if i == 0:
			team.cruz = true
		Progress.record_mission(i % 2, false, true, 300, {}, {"squad": team})
	var kept := Progress.roster.records.duplicate(true)
	var equipment := Progress.roster.gear.duplicate()
	check("grava fichas e cópia", Progress.save_to(path) and Progress.save_to(path))
	fresh_career()
	check("recupera titulares e reservas", Progress.load_from(path) and Progress.roster.records == kept and Progress.roster.records.reis.missions == 0)
	check("carga por nome depois de reabrir", Progress.roster.gear == equipment)
	fresh_career()
	check("cópia recupera o esquadrão", Progress.load_from(path + Progress.BACKUP) and Progress.roster.records == kept and Progress.roster.gear == equipment)
	for file: String in [path, path + Progress.BACKUP]:
		DirAccess.remove_absolute(file)
	await _load_main()
	freeze(true)
	var members: Array = main.squad.members
	check("cada soldado entra no seu nível", members[0].level == 4 and members[1].level == 3 and members[2].level == 2)
	check("especialidades evoluem", SquadMember.accuracy(members[1].level) == 91 and SquadMember.reload_time(members[2].level) == 5.0)
	members[0].global_position = player.global_position + Vector3.RIGHT
	player.take_damage(50, player.global_position)
	await wait(0.5)
	check("médico veterano cura 39", player.health == 89.0, str(player.health))
	check("bolsa encurta o intervalo sem aumentar a cura", members[0]._heal_cd > 6 and members[0]._heal_cd <= 7)
	check("cartão usa a luneta da ficha", members[1].gear == "luneta" and members[1].reach() == 160.0)
	check("rádio identifica quem curou", main.squad.radio.caption.begins_with("Lima"))
	await shot("efetivo_hud")
	members[2]._point = members[2].chest() + Vector3.UP * 50
	members[2]._fire()
	check("porta-foguetes soma com o nível e mantém intervalo automático", members[2]._shot_cd == 4.0 and members[2]._rocket_gap == SquadMember.GROUP_GAP)
	members[1].take_damage(100)
	main._finish(true)
	await wait(0.9)
	check("baixa temporária e teto de nível", Progress.roster.records.vaz.down == 1 and Progress.roster.level("lima") == 4)
	check("resultado com os três cabe", main.hud.screen.tall() <= 900, str(main.hud.screen.tall()))
	await shot("efetivo_resultado")
	var panel := BasePanels.records()
	panel._fill_records(BasePanels.TABS.find("Esquadrão"))
	main.hud.open_panel(panel)
	await _snap("efetivo_fichas")
	var plan := Game.Plan.new(0, false)
	plan.route = Game.Plan.Route.FERRY
	plan.vehicle = PatrolVehicle.Kind.APC
	plan.drive = true
	var planner := BaseMission.Planner.new(plan)
	main.hud.open_panel(planner)
	await _snap("efetivo_mesa")
	for b: Button in planner.find_children("*", "Button", true, false):
		if b.text == "Equipar esquadrão":
			await _hover_at(b.get_global_rect().get_center())
			await _click_at(b.get_global_rect().get_center())
			break
	await _snap("efetivo_equipar")
	var bounds: Rect2 = planner.get_child(0).get_global_rect()
	check("aba de equipamento abre e cabe na tela", planner._equipment.is_visible_in_tree() and bounds.end.y <= planner.size.y and bounds.end.x <= planner.size.x,
		"%s %s %s" % [planner._equipment.visible, bounds, planner.size])
	for b: Button in planner._equipment.find_children("*", "Button", true, false):
		if b.text == "Colete":
			await _hover_at(b.get_global_rect().get_center())
			await _click_at(b.get_global_rect().get_center())
			break
	check("clique troca só o item do médico", plan.gear.lima == "colete" and plan.gear.vaz == "luneta"
		and plan.gear.cruz == "suporte" and Progress.roster.gear.lima == "bolsa" and "Lima (Colete)" in planner._manifest.text)
	main.hud.hide_menu()
	get_tree().paused = false
	var protection := Game.Plan.new(0, false)
	protection.gear.lima = "colete"
	protection.gear.vaz = "curativo"
	protection.gear.cruz = "curativo"
	Progress.equip_squad(protection)
	await _load_main()
	freeze(true)
	members = main.squad.members
	members[0].take_damage(50)
	check("colete absorve 20% do dano", members[0].health == 60)
	members[1].take_damage(59)
	check("curativo espera o limite", members[1].health == 41 and not members[1].dressing_used)
	members[1].take_damage(1)
	members[1].take_damage(35)
	check("curativo só é usado uma vez", members[1].health == 40 and members[1].dressing_used)
	members[2].take_damage(100)
	check("curativo não reanima o abatido", members[2].health == 0 and not members[2].dressing_used)
	fresh_career()


func _squad() -> void:
	freeze(true)
	var team: Squad = main.squad
	var medic := team.members[SquadMember.Role.MEDIC]
	var sniper := team.members[SquadMember.Role.SNIPER]
	var demo := team.members[SquadMember.Role.DEMO]
	check("três especialidades em formação", team.members.size() == 3 and not team.holding)
	place(main.world.ground(0, 60, 0.1), Vector3.ZERO)
	for member in team.members:
		member.global_position = main.world.ground(-2 + 2 * member.role, 63, 0.1)
	await wait(0.4)
	var keys := {"squad_follow": KEY_F1, "squad_hold": KEY_F2, "squad_attack": KEY_F4, "squad_quiet": KEY_F5}
	for action in keys:
		var key := InputEventKey.new()
		key.physical_keycode = keys[action]
		check(action, InputMap.event_is_action(key, action))
	var clips := 0
	for list in team.radio._clips.values():
		for clip in list:
			if clip and clip.get_length() > 0.4:
				clips += 1
	check("áudios do rádio", clips == 16, str(clips))
	await tap("squad_hold")
	var here := player.global_position
	player.global_position = main.world.ground(0, 70, 0.2)
	await wait(1.5)
	check("F2 guarda a posição anterior", team.holding and team.anchor.distance_to(here) < 0.5
		and medic.global_position.distance_to(here) < 5.0)
	await tap("squad_follow")
	await wait(2.8)
	check("F1 reagrupa", not team.holding and medic.global_position.distance_to(player.global_position) < 5.5,
		str(medic.global_position))
	player.take_damage(44, here)
	await wait(0.5)
	check("cura antes da regeneração", player.health == 86.0, str(player.health))
	await wait(2.6)
	var foe: Enemy = main.enemies[2]
	foe.global_position = main.world.ground(0, 58, 0.1)
	team._contact_cd = 0.0
	team._last_contact = null
	await wait(0.4)
	check("avisa pelo rádio sem denunciar a equipe", team.radio.caption != "" and foe.health == 100.0
		and foe.state == Enemy.State.PATROL, team.radio.caption)
	await tap("squad_quiet")
	foe.health = 500.0
	foe._enter_combat(player.global_position)
	foe._shout_t = 0.0
	await wait(1.0)
	check("F5 corta voz e fogo", team.quiet and team.radio.caption == "" and not team.radio.playing
		and foe.health == 500.0)
	check("especialista não atira antes do alarme nem em silêncio", demo.exposed <= 0.0 and not demo._smg_out)
	await tap("squad_quiet")
	await wait(1.5)
	check("especialista revida sem ordem com a submetralhadora", demo._smg_out and demo.exposed > 0.0
		and demo._shot_cd <= 0.0 and foe.health < 500.0, str(foe.health))
	await shot("squad_smg")
	await tap("squad_quiet")
	foe.health = 500.0
	player.pitch = 1.0
	await wait(0.2)
	await _press_key(KEY_T)
	check("T avisa sobre mira vazia sem quebrar o silêncio", team.quiet and not team.target and team.notice.begins_with("Mire"))
	aim_at(foe.global_position + Vector3.UP * 1.1)
	await wait(0.4)
	await _press_key(KEY_F4)
	check("F4 indica o alvo e rompe o silêncio", team.target == foe and not team.quiet and team.notice != "")
	await shot("squad_attack")
	await wait(1.3)
	check("F4 devolve o lança-foguetes às mãos", not demo._smg_out)
	check("atirador cobre a equipe", sniper.exposed > 0.0, str(sniper.exposed))
	foe._look(0.12)
	check("inimigo pode revidar contra aliado", foe._opponent != null)
	foe._fire_bullet(foe.mouth(), foe.mouth().direction_to(medic.chest()), 12.0)
	check("balas inimigas ferem o médico", medic.health == 88.0, str(medic.health))
	await tap("squad_quiet")
	sniper.take_damage(65.0)
	await wait(9.5)
	check("médico trata também o colega em silêncio", sniper.health == 65.0 and team.radio.caption == "", str(sniper.health))
	await tap("squad_quiet")
	main.mission._on_docs_taken()
	check("rádio comemora os documentos", team.radio.caption != "" and team.radio.stream != null, team.radio.caption)
	await shot("squad")
	place(main.world.ground(-3, 21, 0.1), Vector3(9, 0.55, 4))
	await wait(8.0)
	await _press_key(KEY_F4)
	var entrance := team.target
	check("F4 marca sacos na entrada do Deserto", entrance is Crushable, team.notice)
	await wait(3.0)
	check("especialista abre passagem no Deserto", demo.exposed > 0.0 and not team.target, team.notice)
	aim_at(Vector3(0, 0, 4))
	await wait(3.5)
	var tap_f4 := InputEventKey.new()
	tap_f4.keycode = KEY_F4
	tap_f4.pressed = true
	Input.parse_input_event(tap_f4)
	var up := tap_f4.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait(1.5)
	check("toque rápido em F4 lança um foguete no chão", demo.exposed > 3.0 and not team.target and team.notice == "Foguete lançado", team.notice)
	aim_at(main.world.ground(-3, 17))
	await wait(0.3)
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	Input.parse_input_event(middle)
	await wait(0.3)
	middle = middle.duplicate()
	middle.pressed = false
	Input.parse_input_event(middle)
	check("clique do meio respeita distância mínima", team.target != null and team.notice.contains("9 m"), team.notice)
	demo.take_damage(150.0)
	check("baixa sai da ação", not demo.is_in_group("squad") and not demo.is_physics_processing())
	medic.take_damage(150.0)
	sniper.take_damage(150.0)
	await tap("squad_attack")
	check("sem sobreviventes não há nova ordem", team.wiped_out and not team.target and team.radio.caption == "")

	Game.mission = 1
	await _load_main()
	freeze(true)
	freeze_armor(true)
	team = main.squad
	await shot("squad_plains")
	var bags: Crushable
	for item: Crushable in get_tree().get_nodes_in_group("crushable"):
		if item.global_position.distance_to(main.world.ground(12, 128)) < 0.2:
			bags = item
	# Do ponto de partida, os veículos estacionados bloqueiam a mira e os foguetes.
	# Reagrupe o esquadrão fora do estacionamento, com visão dos dois alvos.
	place(main.world.ground(-19, 114, 0.1), bags.global_position + Vector3.UP * 0.55)
	await wait(6.0)
	await _press_key(KEY_T)
	check("T marca sacos de areia", team.target == bags)
	await wait(2.0)
	check("foguete abre passagem", not bags.is_in_group("crushable") and not team.target)
	var tank: Tank = main.mission.tanks[0]
	tank.global_position = main.world.ground(0, 122)
	aim_at(tank.center())
	await wait(0.6)
	await tap("squad_attack")
	check("marca blindado hostil", team.target == tank)
	await wait(6.0)
	check("foguete danifica blindado", tank.health < tank.max_health, str(tank.health))
	await tap("squad_follow")
	var demo2 := team.members[SquadMember.Role.DEMO]
	var brain: ArmorAI = tank.get_children().filter(func(n: Node) -> bool: return n is ArmorAI)[0]
	brain.alert = false
	tank.health = 500.0
	demo2._shot_cd = 0.0
	demo2._rocket_gap = 0.0
	await wait(3.0)
	check("não dispara sozinho contra tanque que não os notou", tank.health == 500.0)
	brain.alert = true
	await wait(3.0)
	check("foguete sem ordem contra tanque em combate", tank.health < 500.0 and not team.target, str(tank.health))
	await tap("squad_quiet")
	tank.health = 500.0
	demo2._shot_cd = 0.0
	demo2._rocket_gap = 0.0
	await wait(3.0)
	check("F5 suspende também o foguete sem ordem", tank.health == 500.0)
	brain.alert = false
	var spot := tank.global_position
	tank.global_position = main.world.ground(60, 0)
	var pair: Array[Enemy] = [main.enemies[0], main.enemies[1]]
	for i in 2:
		pair[i].health = 900.0
		pair[i].global_position = main.world.ground(spot.x + i * 20.0, spot.z, 0.1)
		pair[i]._enter_combat(player.global_position)
		pair[i]._shout_t = 0.0
	await tap("squad_quiet")
	await wait(3.0)
	check("inimigos separados não gastam foguete", demo2._rocket_gap <= 0.0)
	pair[1].global_position = main.world.ground(spot.x + 1.5, spot.z, 0.1)
	await wait(3.0)
	check("foguete sem ordem contra grupo", demo2._rocket_gap > 8.0 and pair[1].health < 900.0, str(pair[1].health))
	await wait(1.0)
	check("volta à submetralhadora na recarga", demo2._smg_out)
	for e in pair:
		e.take_damage(9999.0, player.global_position)
	tank.global_position = spot
	await wait(0.3)
	player.enter(main.mission.player_tank)
	await wait(0.4)
	aim_from_hatch(tank.center())
	await wait(0.5)
	await tap("squad_attack")
	check("F4 também funciona no tanque", team.target == tank)


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await wait(0.08)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await wait(0.08)


func _weather() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_N
	key.pressed = true
	check("N aciona o visor", key.is_action_pressed("night_vision"))
	main.hud.show_title()
	await wait(0.1)
	await shot("periodos")
	main.hud.hide_menu()
	for i in MissionList.ALL.size():
		for night: bool in [false, true]:
			if not night and MissionList.ALL[i].get("night_only", false):
				continue
			Game.mission = i
			Game.night = night
			await _load_main()
			freeze(true)
			var hud: Hud = main.hud
			var world: World = main.world
			var env := world.get_world_3d().environment
			var name_tag := str(i) + ("_noite" if night else "_dia")
			check("ambiente " + name_tag, world.weather.is_empty() == (not night) and
				is_equal_approx(env.fog_density, world.weather.get("density", world.fog_density)))
			if main.mission is ShadowMission:
				check("objetivos sem visor " + name_tag, hud._goals.size() == 2 and hud.markers.is_empty())
			else:
				check("objetivos " + name_tag, not hud.markers.is_empty())
			if i == 0:
				place(Vector3(0, 0.1, 15), Vector3(0, 2, -20))
				await wait(0.25)
			await shot(name_tag)
			await _sample_frames(name_tag)
			if not night:
				await tap("night_vision")
				check("dia sem filtro", hud._visor == null)
				continue
			hud.show_briefing(i)
			await wait(0.1)
			await shot(name_tag + "_briefing")
			hud.hide_menu()
			check("inicia sem visor", not hud._visor.visible)
			await tap("night_vision")
			check("liga o visor", hud._visor.visible)
			await shot(name_tag + "_visor")
			await _sample_frames(name_tag + "_visor")
			main._pause()
			await tap("night_vision")
			check("pausa preserva o visor", hud._visor.visible)
			main._resume()
			if i == 0:
				var guard: Enemy = main.enemies[4]
				guard.global_position = Vector3(0, 0.1, -2)
				guard.rotation.y = PI
				guard._look(0.1)
				check("guarda vê de perto", guard.sees_player())
				place(Vector3(0, 0.1, 43), guard.global_position)
				guard._look(0.1)
				check("areia encurta alcance", not guard.sees_player())
				guard.sight_factor = 1.0
				guard._look(0.1)
				check("mesma linha de visão de dia", guard.sees_player())
			elif i in [1, 2, 3]:
				var vehicle: Vehicle
				match i:
					1: vehicle = main.mission.player_tank
					2: vehicle = main.mission.chopper
					3: vehicle = main.mission.jet
				player.enter(vehicle)
				await wait(0.2)
				await shot(name_tag + "_interna")
				await tap("camera")
				check("visor e câmera externa", player.vehicle == vehicle and player.third_person and hud._visor.visible)
				await shot(name_tag + "_externa")
				var start := vehicle.global_position
				var action := "jump" if vehicle is Chopper else "move_forward"
				press(action)
				await wait(3.5)
				release(action)
				check("veículo em movimento com visor", vehicle.global_position.distance_to(start) > 10 and hud._visor.visible)
				await shot(name_tag + "_movimento")
			await tap("night_vision")
			check("desliga o visor", not hud._visor.visible)
			await shot(name_tag + "_normal")
	Game.night = false


## Mediana de tempo real por quadro, sem incluir a gravação de imagens.
func _sample_frames(tag: String) -> void:
	if "--profile-weather" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	await wait(0.2)
	var samples: Array[int] = []
	for i in 60:
		var start := Time.get_ticks_usec()
		await get_tree().process_frame
		samples.append(Time.get_ticks_usec() - start)
	samples.sort()
	print("Quadro %s: %.2f ms" % [tag, samples[30] / 1000.0])


func _movement() -> void:
	freeze(true)
	check("jogador nasce no chão", player.is_on_floor(), str(player.global_position))
	await shot("01_inicio")
	var z := player.global_position.z
	press("move_forward")
	await wait(1.0)
	var walked := z - player.global_position.z
	check("anda para a frente", walked > 3.5 and walked < 5.5, "%.1f m em 1 s" % walked)
	press("sprint")
	z = player.global_position.z
	await wait(1.0)
	check("corre mais rápido", z - player.global_position.z > walked, "%.1f m em 1 s" % (z - player.global_position.z))
	release("sprint")
	release("move_forward")
	var y := player.global_position.y
	press("jump")
	await wait(0.25)
	release("jump")
	check("pula", player.global_position.y > y + 0.4)
	await wait(0.8)
	press("crouch")
	await wait(0.4)
	check("agacha", player.crouching)
	release("crouch")
	await wait(0.2)
	check("levanta", not player.crouching)
	# O limite do mapa segura o jogador.
	place(main.world.ground(4.4, main.world.limit - 3.0, 0.3), main.world.ground(4.4, main.world.limit + 20.0, 1))
	press("move_forward")
	await wait(1.5)
	release("move_forward")
	check("limite do mapa", player.global_position.z < main.world.limit + 0.5, "z=%.1f" % player.global_position.z)


func _views() -> void:
	freeze(true)
	place(Vector3(0, 0.1, 14), Vector3(0, 1.5, -20))
	await wait(0.4)
	await shot("02_entrada")
	place(Vector3(-4, 0.1, 0.5), Vector3(-13, 1.5, -30))
	await wait(0.3)
	await shot("03_patio")
	place(Vector3(-13, 0.1, -30), Vector3(-13, 1.2, -20))
	await wait(0.3)
	await shot("04_dentro_da_casa")
	var over := Camera3D.new()
	main.add_child(over)
	over.look_at_from_position(Vector3(38, 34, 34), Vector3(0, 0, -14))
	over.make_current()
	await wait(0.2)
	await shot("05_vista_aerea")
	player.camera.make_current()
	over.queue_free()


func _shooting() -> void:
	freeze(true)
	var e: Enemy = main.enemies[4]
	# Tira os outros da linha de tiro.
	for other: Enemy in main.enemies:
		if other != e:
			other.collision_layer = 0
	place(e.global_position + Vector3(0, 0, 9), e.global_position + Vector3(0, 1.2, 0))
	e.rotation.y = PI
	press("aim")
	await wait(0.5)
	await shot("06_mirando")
	check("mira fecha", player.weapon.aim_amount > 0.95)
	press("fire")
	await wait(0.06)
	await shot("07_tiro")
	await wait(0.6)
	release("fire")
	release("aim")
	check("tiros matam", not e.is_alive(), "vida=%.0f, munição=%d" % [e.health, player.weapon.ammo])
	check("contador da missão", main.enemies.size() == main.world.enemy_spawns.size() - 1)
	await wait(0.6)
	await shot("08_abatido")
	var before := player.weapon.ammo + player.weapon.reserve
	press("reload")
	await wait(0.9)
	release("reload")
	await shot("09_recarga")
	await wait(1.6)
	check("recarrega sem criar balas", player.weapon.ammo == 30 and player.weapon.ammo + player.weapon.reserve == before)
	var head: Enemy = main.enemies[3]
	head.take_damage(0.0, Vector3.ZERO)
	check("reconhece cabeça", head.is_head(head.global_position + Vector3(0, 1.6, 0)) and not head.is_head(head.global_position + Vector3(0, 1.2, 0)))
	player.global_position = main.world.ammo_points[0] + Vector3(0, 0.1, 1.3)
	await wait(0.2)
	press("interact")
	await wait(0.1)
	release("interact")
	check("caixa de munição", player.weapon.is_full(), "reserva=%d" % player.weapon.reserve)


func tap(action: String) -> void:
	press(action)
	await wait(0.06)
	release(action)


func _pistol() -> void:
	freeze(true)
	await tap("weapon_2")
	await wait(0.6)
	var w := player.weapon
	check("troca para a pistola", w.gun == w.guns[1] and w.gun.visible and not w.guns[0].visible)
	place(Vector3(0, 0.1, 14), Vector3(0, 1.5, -20))
	await wait(0.3)
	await shot("14_pistola")
	press("aim")
	await wait(0.5)
	await shot("15_pistola_mira")
	# Um tiro por clique, mesmo segurando o botão.
	press("fire")
	await wait(0.6)
	release("fire")
	check("pistola é semiautomática", w.ammo == 11, "munição=%d" % w.ammo)
	var near: Enemy = main.enemies[2]
	place(near.global_position + Vector3(0, 0, 8), near.global_position)
	await wait(0.4)
	aim_at(near.global_position + Vector3(0, 1.6, 0))
	await wait(0.1)
	await tap("fire")
	await wait(0.2)
	check("tiro na cabeça com a pistola mata", not near.is_alive(), "vida=%.0f" % near.health)
	release("aim")
	var alert := 0
	for e: Enemy in main.enemies:
		alert += 1 if e.state != Enemy.State.PATROL else 0
	check("pistola não alerta o acampamento", alert <= 2, "%d alertas" % alert)
	await tap("weapon_1")
	await wait(0.6)
	check("volta para o fuzil", w.gun == w.guns[0] and w.ammo == 30)
	w._fire()
	alert = 0
	for e: Enemy in main.enemies:
		alert += 1 if e.state != Enemy.State.PATROL else 0
	check("fuzil alerta o acampamento", alert >= 8, "%d alertas" % alert)


## Escolhe a arma pelo botão do menu, como o jogador faria.
func choose_gun(index: int) -> Gun:
	main.hud.show_briefing(0)
	var button: Button = main.hud.screen.guns[index]
	button.button_pressed = true
	button.pressed.emit()
	await wait(0.1)
	if index == Gun.PRIMARIES.size() - 1:
		await shot("120_escolha_de_arma")
	main.hud.hide_menu()
	await wait(0.2)
	return player.weapon.gun


## Alvo parado e sozinho na linha de tiro, à distância pedida.
func target_at(index: int, dist: float) -> Enemy:
	var e: Enemy = main.enemies[index]
	e.collision_layer = Game.LAYER_ENEMY
	e.health = 100.0
	e.global_position = main.world.ground(0, 62 - dist)
	place(main.world.ground(0, 62, 0.1), e.global_position + Vector3(0, 1.15, 0))
	await wait(0.4)
	aim_at(e.global_position + Vector3(0, 1.15, 0))
	return e


func _arsenal() -> void:
	freeze(true)
	for e: Enemy in main.enemies:
		e.collision_layer = 0
	var w := player.weapon
	var hits := [0, 0]
	w.hit_enemy.connect(func(killed: bool, _head: bool) -> void:
		hits[0] += 1
		hits[1] += 1 if killed else 0)
	check("começa com o fuzil", w.gun.title == "FUZIL")
	for i in Gun.PRIMARIES.size():
		var g := await choose_gun(i)
		check("menu equipa: %s" % Gun.PRIMARIES[i].title, Game.primary == i and w.guns[0] == g and g.visible and w.guns.size() == 2 and w.get_child_count() == 2, g.title)
		place(main.world.ground(0, 14, 0.1), Vector3(0, 1.5, -20))
		await wait(0.4)
		await shot("121_%d_na_mao" % i)
		press("aim")
		await wait(0.6)
		await shot("122_%d_mirando" % i)
		check("luneta só no rifle de precisão", w.scoped() == (i == 2) and g.visible == (i != 2))
		release("aim")
		await wait(0.4)

	# Escopeta: mata de perto, arranha de longe, e cada tiro conta uma vez.
	var gun := await choose_gun(1)
	var e := await target_at(4, 6.0)
	await tap("fire")
	await shot("123_escopeta_tiro")
	await wait(0.25)
	await shot("124_escopeta_telha")
	check("escopeta mata de perto com um tiro", not e.is_alive() and gun.ammo == 6, "vida=%.0f" % e.health)
	check("um tiro conta como um acerto", hits[0] == 1 and hits[1] == 1, str(hits))
	e = await target_at(3, 35.0)
	press("aim")
	await wait(0.6)
	await tap("fire")
	release("aim")
	await wait(0.2)
	check("escopeta é fraca de longe", e.health > 60.0, "vida=%.0f" % e.health)
	await wait(0.8)
	press("fire")
	await wait(1.2)
	release("fire")
	check("segurar o botão dá um tiro só", gun.ammo == 4, "munição=%d" % gun.ammo)
	var total := gun.ammo + gun.reserve
	await tap("reload")
	await wait(0.75)
	await shot("125_escopeta_recarga")
	check("recarrega um cartucho por vez", w.reloading and gun.ammo == 5, "munição=%d" % gun.ammo)
	await tap("fire")
	await wait(0.1)
	check("atirar interrompe a recarga", not w.reloading and gun.ammo == 4, "munição=%d" % gun.ammo)
	await wait(0.8)
	await tap("reload")
	await wait(1.9)
	check("enche sem criar cartuchos", not w.reloading and gun.ammo == 7 and gun.ammo + gun.reserve == total - 1, "%d / %d" % [gun.ammo, gun.reserve])

	# Rifle de precisão: um tiro no corpo, de longe.
	gun = await choose_gun(2)
	e = await target_at(3, 55.0)
	press("aim")
	await wait(0.8)
	aim_at(e.global_position + Vector3(0, 1.15, 0))
	await wait(0.1)
	await shot("126_luneta")
	await tap("fire")
	await wait(0.2)
	check("precisão mata de longe com um tiro", not e.is_alive() and gun.ammo == 4, "vida=%.0f" % e.health)
	await tap("fire")
	check("precisão espera o ferrolho", gun.ammo == 4)
	release("aim")
	await wait(0.4)
	check("a arma volta ao baixar a luneta", gun.visible and player.camera.fov > 70.0)

	# Metralhadora: não para, e pesa.
	gun = await choose_gun(3)
	press("fire")
	await wait(2.0)
	await shot("127_metralhadora")
	release("fire")
	check("metralhadora não para", gun.ammo < 80 and gun.ammo > 70, "munição=%d" % gun.ammo)
	place(main.world.ground(0, 62, 0.1), Vector3(0, 1.5, -20))
	var z := player.global_position.z
	press("move_forward")
	await wait(1.0)
	release("move_forward")
	check("metralhadora deixa mais lento", z - player.global_position.z < Player.WALK * 0.86, "%.1f m em 1 s" % (z - player.global_position.z))

	# Lança-foguete: grupo, veículo e recarga automática.
	gun = await choose_gun(4)
	e = await target_at(2, 25.0)
	var other: Enemy = main.enemies[1]
	other.global_position = e.global_position + Vector3(2.0, 0, 0)
	press("aim")
	await wait(0.6)
	await tap("fire")
	await wait(0.12)
	await shot("128_foguete_no_ar")
	await wait(0.5)
	await shot("129_foguete_explode")
	check("foguete mata o grupo", not e.is_alive() and not other.is_alive(), "vidas=%.0f e %.0f" % [e.health, other.health])
	check("foguete de longe não fere quem atira", player.health == 100.0)
	release("aim")
	await wait(1.2)
	await shot("130_foguete_recarga")
	await wait(1.9)
	check("lança-foguete recarrega sozinho", gun.ammo == 1 and gun.reserve == 4, "%d / %d" % [gun.ammo, gun.reserve])
	var tank := Tank.new()
	tank.world = main.world
	tank.position = main.world.ground(0, 32, 0.2)
	main.add_armor(tank)
	place(main.world.ground(0, 62, 0.1), tank.position + Vector3(0, 1.2, 0))
	await wait(0.3)
	aim_at(tank.center())
	await wait(0.1)
	var before := tank.health
	await tap("fire")
	await wait(0.8)
	check("foguete fere o tanque", tank.health <= before - 200.0, "%.0f de %.0f" % [tank.health, before])
	# Colado na parede, o foguete não pode atravessar.
	var wall := Kit.body(main.world, main.world.ground(0, 60.9))
	Kit.solid_box(wall, Vector3(8, 6, 0.3), Vector3(0, 1, 0), World.METAL)
	place(main.world.ground(0, 61.6, 0.1), main.world.ground(0, 40, 1.7))
	await wait(3.2)
	player.health = 100.0
	before = tank.health
	await tap("fire")
	await wait(0.7)
	check("foguete não atravessa a parede", tank.health == before and player.health < 60.0, "vida=%.0f" % player.health)

	gun = await choose_gun(0)
	check("volta ao fuzil pelo menu", gun.title == "FUZIL" and gun.ammo == 30)


func _grenade() -> void:
	freeze(true)
	var target: Enemy = main.enemies[4]
	target.global_position = main.world.ground(0, 11.5)
	var hidden: Enemy = main.enemies[3]
	# Atrás dos sacos de areia da entrada (z = 4): protegido de uma explosão do outro lado.
	place(main.world.ground(0, 30, 0.3), Vector3.ZERO)
	await wait(0.4)
	aim_at(player.global_position + Vector3(0, 1.7, -15))
	await wait(0.1)
	await tap("grenade")
	await wait(0.35)
	await shot("16_granada_no_ar")
	check("gasta uma granada", player.weapon.grenades == 2)
	var live: Grenade = null
	for n in Fx.root.get_children():
		if n is Grenade:
			live = n
	check("granada existe", live != null)
	var touch := Vector3.INF
	for i in 32:
		await wait(0.05)
		if touch == Vector3.INF and live.linear_damp > 1.0:
			touch = live.global_position
	var fell := live.global_position
	check("granada rola pouco", fell.distance_to(touch) < 4.0, "%.1f m depois de tocar o chão, arremesso de %.1f m" % [
		fell.distance_to(touch), fell.distance_to(player.global_position)])
	check("granada cai perto do alvo", fell.distance_to(target.global_position) < 4.0 and fell.y > -0.5, "a %.1f m" % fell.distance_to(target.global_position))
	while is_instance_valid(live):
		await get_tree().process_frame
	await wait(0.05)
	await shot("17_explosao")
	await wait(0.4)
	await shot("18_explosao_fumaca")
	check("explosão mata", not target.is_alive(), "vida=%.0f" % target.health)
	hidden.health = 100.0
	hidden.global_position = Vector3(9, 0, 2.6)
	await wait(0.1)
	Blast.at(Vector3(9, 0.1, 5.6), 7.0, 165.0)
	check("sacos de areia protegem", hidden.health > 99.0, "vida=%.0f" % hidden.health)
	player.health = 100.0
	Blast.at(player.global_position + Vector3(3.5, 0, 0), 7.0, 165.0)
	check("explosão fere o jogador", player.health < 80.0 and player.alive, "vida=%.0f" % player.health)
	# Solto, o inimigo corre da granada (cada um tem 65% de chance de perceber).
	var ran := 0
	for i in 5:
		var e: Enemy = main.enemies[2 + i]
		e.set_physics_process(true)
		for k in 12:
			e.flee_grenade(e.global_position + Vector3(1, 0, 1))
		ran += 1 if e._flee_t > 0.0 else 0
	check("inimigos fogem da granada", ran == 5, "%d de 5" % ran)


## Espera mantendo parados também os reforços que forem chegando.
func calm_wait(t: float) -> void:
	while t > 0.0:
		freeze(true)
		await wait(0.1)
		t -= 0.1


func hold(action: String, t: float) -> void:
	press(action)
	await calm_wait(t)
	release(action)
	await calm_wait(0.1)


func _use_island(at: Vector3, label: String, seconds: float) -> void:
	var pos := Vector3(at.x, 0.1, at.z + 1.65)
	var path := long_path(player.position, pos)
	check("rota até " + label, not path.is_empty() and path[-1].distance_to(pos) < 0.75, str(pos))
	place(pos, at)
	await wait(0.16)
	check("ação " + label, player.prompt.contains(label), player.prompt)
	await hold("interact", seconds)


func _quarantine() -> void:
	const W := preload("res://scripts/quarantine_world.gd")
	var m: QuarantineMission = main.mission
	check("quarentena noturna e esquadrão", Game.night and main.squad.members.size() == 3 and m.island.weather == World.Night.STORM)
	await shot("zona_cais")
	main.squad.quiet = true
	player.safe = true
	await wait(2)
	check("cais seguro", main.enemies.all(func(e: Enemy) -> bool: return not e.raised_alarm()))
	var lone := m._spawn(Infected.Stage.WALKER, player.position + Vector3.FORWARD * 16)
	lone.hear(player.position, 5)
	check("ruído fraco não alcança", lone.state == Enemy.State.PATROL)
	lone.hear(player.position, 50)
	check("ouviu o disparo", lone.state == Enemy.State.SEARCH)
	lone.take_damage(1, player.position, true)
	check("tiro na cabeça", not lone.is_alive())
	freeze(true)
	await _use_island(W.SAMPLE, "Faltam", 1.3)
	check("laboratório trancado", m.phase == QuarantineMission.Phase.EXPLORE and not m.zero)
	m._clinic.set_physics_process(true)
	place(W.CLINIC + Vector3(0, 0.1, 5), W.CLINIC + Vector3.UP)
	await wait(3.1)
	check("mutação da clínica", m._clinic.stage == Infected.Stage.RUNNER)
	freeze(true)
	m._bite(player)
	m._bite(main.squad.members[0])
	await _use_island(m._kits[0].pos, "tratar", 0.74)
	check("caixa médica trata toda a equipe uma vez", m.infection == 0 and m._exposure.is_empty() and not m._kits[0].enabled)
	await _use_island(W.CARD, "cartão", 0.8)
	await _use_island(W.SWITCH, "gerador", 1.5)
	await _use_island(W.RELAY, "sirene", 1.15)
	check("preparação da fuga", m.card and m.power and m.connected)
	place(W.CINEMA + Vector3(0, 0.1, 5), W.CINEMA + Vector3(4, 1, 0))
	await wait(0.35)
	check("apagão acorda a plateia", m._dark and m._cinema[0].is_physics_processing())
	freeze(true)
	await _use_island(W.SAMPLE, "amostra", 1.4)
	var z := m.zero
	check("a amostra libera o Paciente Zero", is_instance_valid(z) and m.alarmed and m._radio.enabled)
	if not z:
		return
	freeze(true)
	place(W.PAD, W.PAD + Vector3.FORWARD * 8)
	z.global_position = W.PAD + Vector3.FORWARD * 7
	z.rotation.y = PI
	z.reset_physics_interpolation()
	z.set_physics_process(true)
	aim_at(z.position + Vector3.UP * 2.1)
	player.safe = false
	await wait(0.33)
	await shot("zona_paciente")
	player.safe = true
	await wait(1.02)
	check("persegue até o heliponto", z.global_position.distance_to(player.global_position) < 5, str(z.position))
	z.windup = 0.8
	check("peito exposto durante ataque", z.bullet_scale(z.body.heart.global_position) > 3.0)
	z.take_damage(730, player.position)
	check("ferido procura cobertura", z.mode == PatientZero.Mode.RETREAT and z.retreats == 1)
	var wounded := z.health
	await wait(1.0)
	check("sem cura à vista", z.health == wounded)
	place(W.STATION, W.CARD)
	await wait(2.2)
	check("recuperação parcial escondido", z.health > wounded and z.health < Infected.LIFE[z.stage], str(z.health))
	z.take_damage(1, player.position)
	check("tiro interrompe a regeneração", z.mode != PatientZero.Mode.HEAL)
	await wait(4.5)
	check("retorna após a cura", z.mode not in [PatientZero.Mode.RETREAT, PatientZero.Mode.HEAL])
	freeze(true)
	await _use_island(W.GARAGE, "Caminhão", 0.25)
	check("fuga motorizada", player.vehicle == m.truck)
	z.global_position = PatientZero.ROAD_CUT + Vector3.FORWARD
	z.set_physics_process(true)
	await wait(1.7)
	check("antecipa o caminhão e derruba a árvore", z.tree_down and m.island.road_tree.rotation.z < -1.4)
	if player.vehicle:
		player.leave()
	freeze(true)
	await _use_island(W.RADIO, "helicóptero", 1.2)
	z.set_physics_process(true)
	await wait(0.3)
	check("rádio revela o heliponto após perder o rastro", z._destination.distance_to(W.RADIO) < 2, str(z._destination))
	await _use_island(W.RADIO, "sirene", 0.6)
	check("desvia só a horda", m.siren_used and not m._horn.enabled and z.lure_left <= 0 and main.enemies.any(func(e: Infected) -> bool: return e.lure_left > 0))
	await _use_island(m.turret.position, "metralhadora", 0.3)
	var target := m._spawn(Infected.Stage.WALKER, m.turret.position + Vector3.FORWARD * 8)
	target.mutate()
	await wait(0.45)
	var sight := target.body.head.global_position + Vector3.UP * 0.06 - player.camera.global_position
	player.yaw = atan2(-sight.x, -sight.z)
	player.pitch = atan2(sight.y, Vector2(sight.x, sight.z).length())
	m.turret.mg_spread = 0
	await calm_wait(0.3)
	await hold("fire", 0.05)
	check("metralhadora montada", player.vehicle == m.turret and m.turret.heat > 0)
	check("metralhadora também impede a mutação com um tiro na cabeça", not target.is_alive())
	if player.vehicle:
		player.leave()
	check("defesa dura dois minutos", m.remaining > 114 and not m._board.enabled)
	for t: int in [104, 89, 74, 59, 44, 29, 17, 8, 0]:
		m.remaining = t
		await wait(0.28)
	check("nove ondas e pouso", m.wave == 9 and m.airframe and m._board.enabled and main.enemies.size() <= m.MAX_ACTIVE)
	for i in 5:
		m._bite(main.squad.members[0])
	check("aliado infectado deixa o esquadrão", main.squad.members[0].health == 0 and not main.squad.members[0].is_in_group("squad"))
	await shot("zona_pouso")
	m._bite(main.squad.members[1])
	m._bite(main.squad.members[2])
	m._bite(main.squad.members[2])
	main.hud.toggle_night_vision()
	await _use_island(W.PAD, "embarcar", 0.7)
	if not m.flight:
		check("iniciou a decolagem", false)
		return
	var f := m.flight
	var time_at_pad: float = main._time
	check("embarcam só os sobreviventes", m.airframe.passengers.size() == 2 and f.patient == Progress.Roster.surname(main.squad.members[2].soldier_id))
	check("mesma amostra na cabine", m.island.sample_model.visible and m.island.sample_model.get_parent() == m.airframe)
	await tap("night_vision")
	check("voo sem visor nem painel de combate", main.hud.in_transit and not main.hud.night_vision_on() and not main.hud._canvas.visible)
	await wait(2.0)
	check("transmissão da Central", f._audio.stream == load(f.RADIO))
	await shot("zona_decolagem")
	var rounds := player.weapon.ammo
	await tap("fire")
	check("atirar abre a porta no resgate", player.at_door() and player.camera.is_current() and player.weapon.ammo < rounds)
	check("mira sem interromper o rádio", main.hud._canvas.visible and f._audio.stream == load(f.RADIO))
	await shot("zona_tiro_na_porta")
	main._pause()
	var paused_at := f.elapsed
	rounds = player.weapon.ammo
	await tap("fire")
	await tap("jump")
	check("pausa suspende voo e disparos", f.elapsed == paused_at and not main.finished and player.weapon.ammo == rounds)
	main._resume()
	await tap("camera")
	check("volta à cena sem arma", f._camera.is_current() and player.weapon.holstered and not main.hud._canvas.visible)
	await tap("camera")
	check("câmera alternativa no resgate", f._cabin)
	await tap("camera")
	await wait(f.RESPONSE + 0.33 - f.elapsed)
	check("tosse do aliado mais exposto", f._audio.stream == load(f.COUGH) and f._subject == m.airframe.passengers[0] and f._subject.torso.rotation.x < -0.25)
	await shot("zona_cabine")
	await wait(2.7)
	check("tempo da missão parou no embarque", not main.finished and main._time == time_at_pad)
	await shot("zona_continua")
	await wait(2.6)
	check("extração sem matar o chefe", main.finished and main._won and z.is_alive() and player.seat != null)
	check("resultado depois da cena", main.hud.screen is ResultMenu and not main.hud.in_transit and not m._air_sound.playing)
	await shot("zona_resultado")
	await _quarantine_passengers()
	Game.operation = Game.Plan.new(6, true)
	Game.operation.soldiers.fill("")
	await _load_main()
	m = main.mission
	check("reinício solo sem estado residual", not main.squad and not m.zero and not m.siren_used and m.infection == 0)
	player.safe = true
	freeze(true)
	await _quarantine_scream(m)
	m._start_power()
	m._get_card()
	m._release()
	freeze(true)
	await _quarantine_flank(m.zero)
	await _quarantine_bell(m)
	m.zero.take_damage(4000, player.position)
	check("chefe pode morrer e não impede a fuga", m.patient_dead and 0 in m.secrets and m._radio.enabled)
	for i in 9:
		m._bite(player)
	check("infecção máxima provoca derrota", main.finished and not main._won)
	Game.operation = null
	Game.night = false


func _quarantine_passengers() -> void:
	for solo in [false, true]:
		Game.operation = Game.Plan.new(6, true)
		if solo:
			Game.operation.soldiers.fill("")
		await _load_main()
		var m: QuarantineMission = main.mission
		freeze(true)
		player.safe = true
		m._get_card()
		m._start_power()
		m._release()
		m._defend()
		m.remaining = 0
		await wait(0.1)
		freeze(true)
		m._bite(player)
		if not solo:
			m._bite(main.squad.members[0])
			m._kits[2].used.emit()
			m._bite(main.squad.members[1])
			main.squad.members[1].take_damage(500)
		m._extract()
		var f := m.flight
		m._extract()
		check("um voo por tentativa", m.flight == f and not main.finished)
		await wait(f.RESPONSE + 0.33)
		if solo:
			check("tosse do jogador em missão solo", f.patient == "Você" and not f._subject and f._audio.stream == load(f.COUGH) and m.airframe.passengers.is_empty())
			await shot("zona_solo")
		else:
			check("tratados e baixas não provocam tosse", f.patient.is_empty() and f._audio.stream == Sfx.stream("click") and m.airframe.passengers.size() == 2)
			await shot("zona_equipe")
		await tap("jump")
		await wait(0.8)
		check("pular encerra áudio e preserva a vitória", main.finished and main._won and main.hud.screen is ResultMenu and not f._audio.playing and not m._air_sound.playing)


func _quarantine_scream(m: QuarantineMission) -> void:
	const PAD := QuarantineWorld.PAD
	place(PAD + Vector3(0, 0.1, 3.6), PAD + Vector3.UP * 1.1)
	var first := m._spawn(Infected.Stage.SCREAMER, PAD + Vector3(4, 0, -4))
	await wait(0.5)
	check("gritador avisa antes de chamar", first.windup > 0 and first._shrieking)
	first.take_damage(25, player.position)
	await wait(1.8)
	check("acerto forte interrompe o grito", first.windup <= 0 and m._scream_left <= 0)
	first.take_damage(200, player.position)
	var pack: Array[Infected] = []
	for offset: Vector3 in [Vector3(-1.6, 0, -0.6), Vector3(0, 0, -0.25), Vector3(1.6, 0, -1), Vector3(-6, 0, -2)]:
		var walker := m._spawn(Infected.Stage.WALKER, PAD + offset)
		walker.set_physics_process(false)
		pack.append(walker)
	var lured := m._spawn(Infected.Stage.WALKER, PAD + Vector3(1, 0, -4))
	lured.divert(QuarantineWorld.TOWER, 12)
	var caller := m._spawn(Infected.Stage.SCREAMER, PAD + Vector3(-0.8, 0, -3))
	var total: int = main.enemies.size()
	await wait(2.1)
	check("grito transforma os três mais próximos sem somar reforços", pack[0].turning > 0 and pack[1].turning > 0
		and pack[2].turning > 0 and pack[3].turning == 0 and main.enemies.size() == total)
	check("sirene tem prioridade sobre a mutação", lured.lure_left > 0 and lured.turning == 0)
	caller.set_physics_process(false)
	for i in 3:
		pack[i].set_physics_process(true)
	pack[0].take_damage(30, player.position)
	await wait(0.45)
	await shot("zona_mutacao")
	var victim := pack[1]
	check("o tronco não conta como cabeça na mutação", not victim.is_head(victim.global_position + Vector3.UP * 0.8))
	aim_at(victim.body.head.global_position + Vector3.UP * 0.06)
	await wait(0.1)
	press("fire")
	await wait(0.05)
	release("fire")
	check("um tiro na cabeça abaixada interrompe a mutação", not victim.is_alive())
	await wait(2.55)
	check("corredor preserva o dano recebido", pack[0].stage == Infected.Stage.RUNNER and pack[0].health == Infected.LIFE[Infected.Stage.RUNNER] - 30)
	freeze(true)


func _quarantine_flank(z: PatientZero) -> void:
	const PAD := QuarantineWorld.PAD
	place(PAD, PAD + Vector3(10, 1.3, -4))
	z.global_position = PAD + Vector3.FORWARD * 32
	z.reset_physics_interpolation()
	z.set_physics_process(true)
	await wait(1.0)
	check("observa antes de flanquear", z.mode != PatientZero.Mode.FLANK)
	await wait(1.3)
	check("flanqueia pelo lado oposto à mira", z.mode == PatientZero.Mode.FLANK and z._destination.x < PAD.x - 8, str(z._destination))
	var side := z._destination
	aim_at(PAD + Vector3(-10, 1.3, -4))
	await wait(0.55)
	check("mantém o flanco e se desloca pela ilha", z._destination == side and z.position.x < PAD.x - 2, str(z.position))
	place(PAD + Vector3(7, 0.1, 3), z.mouth())
	await wait(0.45)
	check("retoma a perseguição se o alvo mudar de posição", z.mode != PatientZero.Mode.FLANK and z._destination.distance_to(player.position) < 2)


func _quarantine_bell(m: QuarantineMission) -> void:
	const W := preload("res://scripts/quarantine_world.gd")
	var z := m.zero
	var bell := m.island.bell
	var last := z._last_seen
	m._chase_in = 60
	place(W.STATION, W.CARD)
	await wait(4.3)
	check("sem visão nem ruído, não adivinha a posição", z.mode == PatientZero.Mode.SEARCH
		and z._last_seen.is_equal_approx(last) and z._destination.distance_to(player.position) > 70)
	var lookout := W.RUIN + Vector3(0, 0, -15)
	var cover := W.RUIN + Vector3(0, 0, 4)
	var aim := bell.global_position + Vector3.DOWN * 1.2
	z.global_position = lookout
	z.rotation.y = PI
	z.reset_physics_interpolation()
	place(lookout + Vector3.FORWARD * 12, z.mouth())
	z.hear(lookout + Vector3.BACK * 10, 15)
	await wait(0.35)
	check("permite passar em silêncio pelas costas enquanto investiga", z.mode == PatientZero.Mode.SOUND
		and not z._sees and z._clear_line(z.mouth(), player.chest()))
	place(lookout + Vector3.BACK * 11, z.mouth())
	bell.strike()
	await wait(0.35)
	check("contato visual vence o sino e preserva o truque", z._sees and not z.fooled_by_bell)
	bell.cooldown = 0.1
	place(cover, aim)
	z.global_position = lookout
	z.reset_physics_interpolation()
	z.hear(lookout, 5)
	await tap("weapon_2")
	await wait(0.55)
	check("muro do cemitério bloqueia a visão do chefe", not z._sees and not z._clear_line(z.mouth(), player.chest()))
	var path := long_path(W.TRAIL[1], W.BELFRY)
	check("rota da trilha até o sino", not path.is_empty() and path[-1].distance_to(W.BELFRY) < 1)
	var runner := m._spawn(Infected.Stage.RUNNER, W.BELFRY + Vector3(7, 0, -6))
	var brute := m._spawn(Infected.Stage.BRUTE, W.BELFRY + Vector3(4, 0, -7))
	var diverted := m._spawn(Infected.Stage.WALKER, W.BELFRY + Vector3(6, 0, -9))
	diverted.divert(W.TOWER, 25)
	var far := m._spawn(Infected.Stage.WALKER, W.GARAGE)
	var hits := player.weapon.hits
	await tap("fire")
	await wait(0.32)
	check("tiro no sino faz o bronze balançar sem contar acerto", bell.cooldown > 0 and absf(bell.rotation.z) > 0.1 and player.weapon.hits == hits)
	check("sino desvia só infectados próximos e preserva a sirene", runner.lure_left > 0 and runner._lure_at == W.BELFRY
		and brute.lure_left <= 0 and far.lure_left <= 0 and diverted._lure_at == W.TOWER)
	check("pistola silenciada despista o chefe", z.fooled_by_bell and z.action_text() == "Indo ao sino" and z._destination == W.BELFRY, str(z._destination))
	await shot("zona_sino")
	var delay := bell.cooldown
	bell.strike()
	check("tiros seguidos não renovam o sino", bell.cooldown == delay)
	await tap("weapon_1")
	await wait(0.55)
	aim_at(cover + Vector3(0, 50, 8))
	await wait(0.1)
	await tap("fire")
	await wait(0.12)
	check("disparo audível denuncia a posição atrás do muro", not z._sees and z._destination.distance_to(cover) < 1, str(z._destination))
	place(W.STATION, W.CARD)
	await wait(CemeteryBell.DURATION)
	check("fim do toque libera a horda e o chefe volta a buscar", runner.lure_left <= 0 and z.mode == PatientZero.Mode.SEARCH)
	bell.cooldown = 0.1
	await wait(0.2)
	bell.strike()
	await wait(0.25)
	check("segundo toque ainda desvia a horda, mas o chefe aprendeu", runner.lure_left > 0 and z.mode != PatientZero.Mode.SOUND)
	freeze(true)


func _city() -> void:
	var m: CityMission = main.mission
	var tag := "cidade_noite" if Game.night else "cidade_dia"
	var world: CityWorld = main.world
	check("período e equipe da Cidade", (world.weather == World.Night.FOG) == Game.night and main.squad.members.size() == 3)
	check("três civis e três marcadores", m.civilians.size() == 3 and main.hud.markers.size() == 3)
	await wait(2)
	await shot(tag + "_inicio")
	await wait(2)
	check("entrada protegida", not m.alarmed and player.health == Player.MAX_HEALTH)
	var sniper: Enemy = main.enemies.back()
	check("atirador na marquise", sniper.stationary and sniper.kind == Enemy.Kind.SNIPER and sniper.position.y > 3.7)
	var demo: SquadMember = main.squad.members[SquadMember.Role.DEMO]
	check("especialista evita explosões perto de civis", not demo._safe_rocket(m.civilians[2].chest()))
	freeze(true)
	place(CityWorld.EXIT, Vector3.ZERO)
	await wait(0.4)
	check("caminhão vazio não encerra a missão", not main.finished and m.aboard == 0)
	for i: int in [2, 0, 1]:
		var c := m.civilians[i]
		var pos := c.position + Vector3.BACK * 1.35
		var path := long_path(player.global_position, pos)
		check("rota até " + CityMission.NAMES[i], not path.is_empty() and path[-1].distance_to(pos) < 0.6)
		place(pos, c.chest())
		await wait(0.15)
		check("ação de resgate " + CityMission.NAMES[i], player.prompt.contains(CityMission.NAMES[i]), player.prompt)
		if i == 2:
			await shot(tag + "_civil")
			await hold("interact", 0.35)
			check("soltar antes cancela", m.freed == 0 and player.use_progress == 0)
		await hold("interact", 1.4)
		check("soltou " + CityMission.NAMES[i], c.pose == Crew.Pose.CIVILIAN and player.prompt.is_empty())
		if i == 2:
			place(Vector3(0, 0.1, -23), c.chest())
			await wait(3.5)
			check("contorna balcão e passa pela porta", c.position.z > -28 and c.position.distance_to(player.position) < 3, str(c.position))
			await shot(tag + "_cinema")
	check("três libertados ainda precisam de escolta", not main.finished and m.freed == 3 and m.aboard == 0 and 0 in m.secrets)
	place(CityWorld.EXIT, Vector3.FORWARD)
	await wait(0.5)
	check("aguarda os civis de verdade", m.aboard == 0 and not main.finished)
	for j in 160:
		if main.finished:
			break
		await wait(0.1)
	check("todos embarcam e a missão acaba", main.finished and main._won and m.aboard == 3 and m.settled, str(m.aboard))
	check("sem feridos e sem civis expostos", 1 in m.secrets and get_tree().get_nodes_in_group("hostages").is_empty())
	await wait(0.9)
	check("vitória, medalha e esquadrão", Progress.best_time(5, Game.night) > 0 and "Corredor Seguro" in Progress._earned()
		and Progress.roster.records.lima.wins == 1)

	# Outra tentativa solo, com retorno parcial e fogo cruzado.
	Game.operation = Game.Plan.new(5, Game.night)
	Game.operation.soldiers.fill("")
	await _load_main()
	freeze(true)
	m = main.mission
	check("reinício solo repõe os três", not main.squad and m.freed == 0 and m.aboard == 0 and m.secrets.is_empty())
	var first := m.civilians[0]
	place(first.position + Vector3.BACK * 1.25, first.chest())
	await hold("interact", 1.4)
	check("saída a pé pelos fundos", await walk_to(Vector3(-18, 0, 7)) and await walk_to(Vector3(-18, 0, 2.5)))
	await wait(1.5)
	check("civil acompanha pela saída dos fundos", first.position.distance_to(player.position) < 3)
	place(CityWorld.EXIT, Vector3.FORWARD)
	await wait(11)
	check("viagem parcial não encerra a missão", first.aboard and not main.finished and m.aboard == 1)
	first.take_damage(150)
	check("embarcado está protegido", first.health == 100 and not main.finished)
	var civil := m.civilians[1]
	var eye := civil.chest() + Vector3.RIGHT * 2
	main.enemies[0]._fire_bullet(eye, Vector3.LEFT, 10)
	check("fogo cruzado atinge o civil", civil.health == 90 and not main.finished)
	place(civil.position + Vector3.BACK * 1.5, civil.chest())
	await wait(0.4)
	await tap("fire")
	await wait(0.2)
	check("fogo amigo não conta como acerto", civil.health < 90 and player.weapon.hits == 0 and main.kills() == 0)
	place(CityWorld.EXIT, Vector3.FORWARD)
	Blast.at(civil.chest(), 4, 150)
	check("perder civil reprova mesmo com jogador vivo", main.finished and not main._won and player.alive)
	await wait(2.0)
	check("derrota chega ao resultado", get_tree().paused and main.hud._menu.visible and Progress.stats.lost == 1)

	# Sem congelar a IA, sair da cobertura expõe o jogador ao posto do cinema.
	await _load_main()
	sniper = main.enemies.back()
	place(Vector3(4, 0.1, -3), sniper.mouth())
	var aiming := false
	for i in 40:
		await wait(0.1)
		if sniper.aiming > 0 and main.mission.alarmed:
			aiming = true
			break
	check("avenida sob fogo", aiming and sniper.sees_player())
	await shot(tag + "_avenida")
	Game.operation = null


func _shadow() -> void:
	var m: ShadowMission = main.mission
	var w: ShadowWorld = main.world
	var hud: Hud = main.hud
	check("infiltração solo à noite", Game.night and w.weather == World.Night.STORM and main.squad == null)
	hud.show_title()
	await wait(0.1)
	var starts: Dictionary = hud.screen.starts[Game.mission]
	check("menu oferece apenas a noite", starts.size() == 1 and "noite" in starts[true].text)
	await shot("sombra_menu")
	starts[true].pressed.emit()
	await wait(0.1)
	await shot("sombra_instrucoes")
	hud.hide_menu()
	await wait(5)
	await shot("sombra_entrada")
	check("partida em segurança", main.enemies.all(func(e: Enemy) -> bool: return e.awareness == 0.0))
	freeze(true)
	check("sem visor não há sinais", hud.markers.is_empty())
	await tap("night_vision")
	check("dois sinais infravermelhos", hud.markers.size() == 2)
	await shot("sombra_visor")
	place(ShadowWorld.EXIT, w.terminals[0])
	await hold("interact", 1.0)
	check("sem extração antecipada", not main.finished)
	var map := w.get_world_3d().navigation_map
	for i: int in [1, 0]:
		var pos := w.terminals[i] + Vector3(0, -1.3, 1.2)
		var path := NavigationServer3D.map_get_path(map, player.global_position, pos, true)
		check("caminho até o terminal %d" % i, not path.is_empty() and path[-1].distance_to(pos) < 0.5)
		place(pos, w.terminals[i])
		await wait(0.1)
		if i == 1:
			await shot("sombra_terminal")
			press("interact")
			await wait(0.8)
			check("cópia em andamento", player.use_progress > 0.25)
			await tap("night_vision")
			await wait(1.6)
			check("desligar interrompe a cópia", player.use_progress == 0 and m._links[i].enabled)
			release("interact")
			await tap("night_vision")
		await hold("interact", 2.2)
		check("dados copiados uma vez", not m._links[i].enabled and m._escape.enabled == (i == 0))
	await tap("night_vision")
	check("extração sem visor", hud.markers.size() == 1 and hud.markers[0].text == "Extração")
	place(ShadowWorld.EXIT, ShadowWorld.EXIT + Vector3.FORWARD)
	await hold("interact", 0.8)
	check("vitória sem alarme", main.finished and player.alive and not m.alarm and "sem disparar" in m.victory_text())
	await _load_main()
	m = main.mission
	var count: int = main.enemies.size()
	var guard: Enemy = main.enemies[1]
	guard.take_damage(1, player.global_position)
	await wait(0.25)
	check("antes do grito ainda há silêncio", not m.alarm)
	await wait(1)
	check("grito chama dois reforços", m.alarm and main.enemies.size() == count + 2)
	main.enemies[2].take_damage(1, player.global_position)
	await wait(1)
	check("alarme não se repete", main.enemies.size() == count + 2)
	freeze(true)
	await tap("night_vision")
	for terminal: Vector3 in main.world.terminals:
		place(terminal + Vector3(0, -1.3, 1.2), terminal)
		await hold("interact", 2.2)
	place(ShadowWorld.EXIT, ShadowWorld.EXIT + Vector3.FORWARD)
	await hold("interact", 0.8)
	check("extração após o alarme", main.finished and player.alive and m.victory_text() == MissionList.ALL[4].won)
	await wait(2.0)
	check("resultado da extração", get_tree().paused and main.hud._menu.visible)
	Game.night = false


func _mission() -> void:
	freeze(true)
	var m: DesertMission = main.mission
	var w: DesertWorld = main.world
	check("dois objetivos no início", m.step == DesertMission.Step.CAMP and main.hud.markers.size() == 2)
	# Do lado de fora, com a parede no meio, não pode dar para pegar os documentos.
	place(w.docs_point + Basis(Vector3.UP, -0.25) * Vector3(0, 0, -1.75) - Vector3(0, w.docs_point.y - 0.1, 0), w.docs_point)
	await calm_wait(0.3)
	check("parede bloqueia os documentos", player.prompt == "", player.prompt)

	place(w.radio_point + Vector3(0.2, -0.5, 1.3), w.radio_point + Vector3(0, 0.3, 0))
	await calm_wait(0.3)
	check("aviso para armar o explosivo", player.prompt.contains("explosivo"), player.prompt)
	await hold("interact", 1.0)
	check("soltar a tecla cancela", m._fuse <= 0.0 and player.use_progress == 0.0)
	press("interact")
	await calm_wait(1.4)
	await shot("19_armando_explosivo")
	await calm_wait(1.4)
	release("interact")
	check("explosivo armado", m._fuse > 0.0)
	place(Vector3(-3, 0.1, -9.5), Vector3(-3, 4.0, -29))
	await calm_wait(DesertMission.FUSE - 0.7)
	while not m.radio_down:
		await get_tree().process_frame
	await calm_wait(0.1)
	await shot("20_antena_explode")
	await calm_wait(1.5)
	await shot("21_antena_caindo")
	check("antena destruída", m.radio_down and w._mast.rotation.x < -0.3)
	check("reforços chegam", main.enemies.size() > w.enemy_spawns.size(), "%d inimigos" % main.enemies.size())
	var close := INF
	for e: Enemy in main.enemies:
		if e.hunter:
			close = minf(close, e.global_position.distance_to(player.global_position))
	check("reforços nascem longe", close > 30.0, "%.0f m" % close)

	place(w.docs_point + Basis(Vector3.UP, -0.25) * Vector3(0.4, 0, 1.4) - Vector3(0, w.docs_point.y - 0.1, 0), w.docs_point)
	await calm_wait(0.4)
	await shot("22_documentos")
	check("aviso dos documentos", player.prompt.contains("documentos"), player.prompt)
	await hold("interact", 1.5)
	check("documentos recuperados", m.has_docs and m.step == DesertMission.Step.SIGNAL)
	await calm_wait(3.0)

	place(m.landing(0.2) + Vector3(2, 0, 1), m.landing(1.0) + Vector3(20, 1, 0))
	await calm_wait(0.4)
	await hold("interact", 1.5)
	check("fumaça solta", m.step == DesertMission.Step.DEFEND)
	place(m.landing(0.2) + Vector3(9, 0, 5), m.landing(6.0) + Vector3(-3, 0, 6))
	await calm_wait(8.0)
	aim_at(m.helicopter.global_position)
	await calm_wait(0.1)
	await shot("23_helicoptero_chegando")
	await calm_wait(10.0)
	aim_at(m.landing(4.0))
	await calm_wait(0.1)
	await shot("24_helicoptero_descendo")
	while m.step == DesertMission.Step.DEFEND:
		await calm_wait(0.1)
	await calm_wait(0.5)
	await shot("25_helicoptero_pousado")
	check("helicóptero pousa no lugar", m.helicopter.global_position.distance_to(m.landing()) < 0.1)
	check("nunca passa do teto de inimigos", m.near_count() <= DesertMission.MAX_NEAR, "%d por perto, %d vivos" % [m.near_count(), main.enemies.size()])
	place(m.landing(0.2) + Vector3(2.6, 0, 0), m.landing(1.5))
	await calm_wait(0.3)
	check("aviso para embarcar", player.prompt.contains("embarcar"), player.prompt)
	await tap("interact")
	await calm_wait(0.1)
	check("a bordo", player.seat != null and m.step == DesertMission.Step.LEAVING)
	var alive: int = main.squad.members.filter(func(b: SquadMember) -> bool: return b.health > 0.0).size()
	check("esquadrão sentado no helicóptero", m.helicopter._model.passengers.size() == alive, "%d a bordo" % alive)
	player.take_damage(500.0, Vector3.ZERO, true)
	check("a bordo não leva dano", player.alive)
	check("porta direita livre e arma pronta", 0 not in m.helicopter._model.passengers and player.at_door() and player.weapon.is_visible_in_tree())
	var target := Enemy.new()
	target.position = m.landing() + m.helicopter.global_basis.x * 7.5
	main.add_enemy(target)
	var health := target.health
	var rounds := player.weapon.ammo
	var hits := player.weapon.hits
	press("aim")
	await calm_wait(0.3)
	check("mira a bordo", player.weapon.aim_amount > 0.9 and player.camera.fov < Settings.fov)
	aim_at(target.position + Vector3.UP)
	await tap("fire")
	release("aim")
	check("tiro da porta acerta o inimigo", target.health < health and player.weapon.hits == hits + 1 and main.hud._hit_t > 0)
	check("gasta uma bala a bordo", player.weapon.ammo == rounds - 1)
	var grenades := player.weapon.grenades
	await tap("grenade")
	check("granada guardada na cabine", player.weapon.grenades == grenades)
	await calm_wait(0.4)
	await shot("26_embarcado")
	await tap("reload")
	check("recarga a bordo", player.weapon.reloading)
	await calm_wait(3.4)
	check("termina a recarga em voo", player.weapon.ammo == rounds and not player.weapon.reloading)
	await shot("27_decolagem")
	await calm_wait(1.8)
	await get_tree().create_timer(1.2, true).timeout
	check("vitória ao fugir", main.finished and get_tree().paused)
	await shot("12_vitoria")
	main.hud.show_briefing(0)
	await wait(0.2)
	await shot("13_menu")


func _drop_grenade(at: Vector3) -> void:
	var g := Grenade.new()
	Fx.root.add_child(g)
	g.global_position = at
	while is_instance_valid(g):
		await calm_wait(0.05)


func _antenna() -> void:
	freeze(true)
	freeze_armor(true)
	var base: Vector3 = main.world.mast_base()
	Shell.launch(base + Vector3(5, 2, 0), Vector3.DOWN * 85, 140, player, Shell.Kind.ROCKET)
	await wait(0.3)
	check("foguete distante preserva a antena", not main.mission.radio_down)
	Shell.launch(base + Vector3(2, 2, 0), Vector3.DOWN * 85, 140, player, Shell.Kind.ROCKET)
	await wait(0.3)
	check("bazuca na base derruba a antena", main.mission.radio_down)

	await _load_main()
	freeze(true)
	freeze_armor(true)
	place(Vector3(-3, 0.1, -9.5), base + Vector3.UP * 7)
	for member: SquadMember in main.squad.members:
		member.global_position = player.global_position + Vector3(2 + member.role, 0, 1)
	await wait(0.4)
	await _press_key(KEY_F4)
	await wait(3.0)
	check("F4 no alto do mastro derruba a antena", main.mission.radio_down, main.squad.notice)

	await _load_main()
	freeze(true)
	var m: DesertMission = main.mission
	var w: DesertWorld = main.world
	check("objetivo cita a granada", main.hud._goals[0].text.contains("granada"))
	place(Vector3(-3, 0.1, -9.5), Vector3(-3, 1.0, -29))
	await _drop_grenade(w.mast_base() + Vector3(0, 0.3, 7))
	check("granada longe não derruba", not m.radio_down)
	await _drop_grenade(w.mast_base() + Vector3(0.3, 0.3, 2.2))
	check("granada derruba a antena", m.radio_down and not m._radio.enabled)
	check("marcador da antena some", main.hud.markers.size() == 1 or m.step != DesertMission.Step.CAMP)
	await calm_wait(2.5)
	check("antena no chão", w._mast.rotation.x < -1.4)
	var count: int = main.enemies.size()
	await _drop_grenade(w.mast_base() + Vector3(0.3, 0.3, 2.2))
	check("segunda granada não repete", main.enemies.size() == count)

	await _load_main()
	freeze(true)
	m = main.mission
	w = main.world
	m._on_charge_armed()
	place(Vector3(-3, 0.1, -9.5), Vector3(-3, 1.0, -29))
	await _drop_grenade(w.mast_base() + Vector3(0.3, 0.3, 2.2))
	await calm_wait(0.2)
	check("granada detona o explosivo armado", m.radio_down and m._fuse <= 0.0 and not is_instance_valid(m._charge))
	await calm_wait(DesertMission.FUSE)
	check("contagem não explode de novo", m._fuse <= 0.0 and m.radio_down)


## Caminho de ponta a ponta do mapa: map_get_path desiste ao visitar 4096 polígonos.
func long_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = player.get_world_3d().navigation_map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0
	var r := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, r)
	return r.path


## A malha de caminhos precisa ligar o interior das casas ao resto do mapa.
func _check_doors(houses: Array[Vector3]) -> void:
	var nav := player.get_world_3d().navigation_map
	for house in houses:
		var inside := NavigationServer3D.map_get_closest_point(nav, house)
		var way := long_path(player.global_position, inside)
		check("infantaria passa pela porta da casa", Vector2(inside.x - house.x, inside.z - house.z).length() < 1.0
			and not way.is_empty() and way[-1].distance_to(inside) < 0.6, str(house.round()))


## Do começo dá para chegar a pé a cada lugar, e as patrulhas e os reforços têm chão onde pisar.
func _check_ways() -> void:
	var nav := player.get_world_3d().navigation_map
	var w: DesertWorld = main.world
	var goals := {"pouso": w.ground(DesertWorld.LANDING.x, DesertWorld.LANDING.y), "forte": w.ground(DesertWorld.FORT.x, DesertWorld.FORT.y + 7),
		"torre do forte": w.ground(DesertWorld.FORT.x - 1, DesertWorld.FORT.y, 2.4),
		"depósito": w.ground(DesertWorld.DEPOT.x + 9, DesertWorld.DEPOT.y), "oásis": w.ground(DesertWorld.OASIS.x - 10, DesertWorld.OASIS.y),
		"cargueiro": w.ground(DesertWorld.CRASH.x + 6, DesertWorld.CRASH.y), "brecha norte": Vector3(-2, 0, -61),
		"leito seco": w.ground(w.wadi_x(-40), -40), "portão leste": Vector3(37, 0, -27), "portão oeste": Vector3(-37, 0, -10)}
	for i in w.ammo_points.size():
		goals["munição %d" % i] = w.ammo_points[i] + Vector3(0, 0, 1.3)
	for p in DesertMission.WAVE_POINTS:
		goals["reforço %s" % p] = w.ground(p.x, p.z)
	for e: Enemy in main.enemies:
		for p: Vector3 in e.route:
			goals["patrulha %s" % p.round()] = p
	var lost: Array[String] = []
	for what: String in goals:
		var near := NavigationServer3D.map_get_closest_point(nav, goals[what])
		var way := long_path(player.global_position, near)
		if near.distance_to(goals[what]) > (5.0 if what.begins_with("reforço") else 1.6) or way.is_empty() or way[-1].distance_to(near) > 0.8:
			lost.append(what)
	check("tudo no mapa se alcança a pé", lost.is_empty(), "%d lugares %s" % [goals.size(), lost])


func _stealth_and_patrol() -> void:
	var village := func(x: float, z: float) -> Vector3: return main.world.ground(DesertWorld.VILLAGE.x + x, DesertWorld.VILLAGE.y + z)
	_check_doors([Vector3(-13, 0, -31), Vector3(13, 0, -33), Vector3(17, 0, -14), Vector3(-24, 0, -49), Vector3(-10, 0, -50),
		village.call(-11, -13), village.call(2, -15), village.call(15, -8), village.call(-16, 3), village.call(-6, 15), village.call(9, 14)])
	_check_ways()
	var starts: Array[Vector3] = []
	for e: Enemy in main.enemies:
		starts.append(e.global_position)
	var farthest: Array[float] = []
	farthest.resize(starts.size())
	farthest.fill(0.0)
	for i in 80:
		await wait(0.1)
		for k in starts.size():
			farthest[k] = maxf(farthest[k], main.enemies[k].global_position.distance_to(starts[k]))
	var moved := 0
	for d in farthest:
		moved += 1 if d > 2.0 else 0
	check("patrulhas andam", moved >= 5, "%d de 6 com rota" % moved)
	var calm := 0
	for e: Enemy in main.enemies:
		calm += 1 if e.state == Enemy.State.PATROL else 0
	check("não notam o jogador no ponto de partida", calm == main.enemies.size(), "%d calmos de %d" % [calm, main.enemies.size()])
	check("sentinelas ficam nas torres", main.enemies[0].global_position.y > 3.8 and main.enemies[1].global_position.y > 3.8)
	get_tree().call_group("enemies", "hear", Vector3(0, 0, 20), 65.0)
	await wait(3.0)
	var close := INF
	for e: Enemy in main.enemies:
		close = minf(close, e.global_position.distance_to(Vector3(0, 0, 20)))
	check("investigam barulho", close < 11.0, "mais próximo a %.1f m" % close)


func _tactics() -> void:
	freeze(true)
	main.squad.stand_down()
	var soldiers: Array[Enemy] = []
	for e: Enemy in main.enemies:
		calm_at(e, 60.0)
		if e.kind == Enemy.Kind.SOLDIER and not e.stationary:
			soldiers.append(e)
	var left := soldiers[0]
	var right := soldiers[1]
	place(Vector3(0, 0.1, 14), Vector3(0, 1, 0))
	# Um aliado que acaba de abrir fogo é uma segunda ameaça, mesmo se virar o alvo principal.
	var member: SquadMember = main.squad.members[0]
	member.add_to_group("squad")
	member.global_position = Vector3(1, 0, 7)
	member.exposed = 3.0
	calm_at(left, 0.0)
	left._enter_combat(player.global_position)
	left._look(0.12)
	check("soldado isolado reconhece desvantagem numérica", left.tactics._outmatched(left))
	member.remove_from_group("squad")
	calm_at(left, -3.0)
	calm_at(right, 3.0)
	for e in [left, right]:
		e._enter_combat(player.global_position)
		e._shot_cd = 30.0
		e._move_cd = 30.0
		e._go(e.global_position)
		e.velocity = Vector3.ZERO
		e.set_physics_process(true)
	await wait(1.2)
	check("flancos opostos depois do grito", left._agent.target_position.x < -8.0 and right._agent.target_position.x > 8.0)
	await wait(4.0)
	check("dupla avança pelos lados e fecha por trás", left.global_position.x < -8.0 and right.global_position.x > 8.0
		and left._agent.target_position.z > 14.0 and right._agent.target_position.z > 14.0,
		str([left.global_position, right.global_position, left._agent.target_position, right._agent.target_position]))
	# Uma granada lançada agora ainda explodiria na próxima etapa.
	left.tactics._grenade_cd = 60.0
	right.tactics._grenade_cd = 60.0
	place(main.world.ground(0, 110, 0.1), Vector3.ZERO)
	await wait(4.5)
	check("emboscada nas duas saídas após perder contato", left.tactics.order == left.tactics.Order.AMBUSH
		and right.tactics.order == right.tactics.Order.AMBUSH, str([left.tactics.order, right.tactics.order]))
	freeze(true)
	var reserve := soldiers[2]
	calm_at(reserve, 40.0)
	calm_at(left, 0.0)
	left.tactics.cancel()
	left.velocity = Vector3.ZERO
	left._go(left.global_position)
	place(Vector3(0, 0.1, 14), Vector3(0, 1, 0))
	left.take_damage(70.0, player.global_position)
	left._move_cd = 10.0
	left.set_physics_process(true)
	await wait(2.0)
	check("ferido recua e chama patrulha além do grito", left.tactics.retreating() and left.global_position.z < -2.0
		and reserve.state == Enemy.State.SEARCH and left.tactics._sent_request,
		str([left.tactics.order, left.global_position, reserve.state, left.tactics._sent_request]))
	await wait(3.0)
	check("recuo temporário", not left.tactics.retreating())
	freeze(true)
	for e in soldiers:
		calm_at(e, 60.0)
	var thrower := soldiers[3]
	calm_at(thrower, 0.0)
	thrower.tactics._grenade_cd = 0.0
	thrower._enter_combat(player.global_position)
	thrower._go(thrower.global_position)
	thrower._move_cd = 30.0
	thrower._shot_cd = 30.0
	thrower.set_physics_process(true)
	await wait(1.6)
	check("sem granada em campo aberto", thrower.sees_player() and get_tree().get_first_node_in_group("hostile_grenades") == null)
	var wall := Kit.body(main.world, Vector3(0, 1, 9))
	Kit.solid_box(wall, Vector3(6, 2, 0.4), Vector3.ZERO, Color.GRAY)
	reserve.global_position = player.global_position + Vector3.RIGHT * 2.0
	await wait(1.5)
	check("evita lançar perto de um companheiro", get_tree().get_first_node_in_group("hostile_grenades") == null)
	calm_at(reserve, 60.0)
	await wait(1.2)
	var g := get_tree().get_first_node_in_group("hostile_grenades") as Grenade
	check("granada após perder a linha de tiro", is_instance_valid(g) and not thrower.sees_player())
	if g:
		await wait(1.7)
		check("granada passa sobre a parede e cai perto do alvo", g.global_position.z > 9.0
			and g.global_position.distance_to(player.global_position) < Grenade.RADIUS, str(g.global_position))
		var before := player.health
		await wait(Grenade.FUSE * (1.0 - g.fuse_progress()) + 0.2)
		check("explosão fere quem ficou na cobertura", player.health < before and not is_instance_valid(g))


func _combat_and_defeat() -> void:
	place(Vector3(0, 0.1, 16), Vector3(0, 1.4, 0))
	var t := 0.0
	var first_hit := -1.0
	var took := false
	while player.alive and t < 45.0:
		await wait(0.1)
		t += 0.1
		if player.health < 100.0 and first_hit < 0.0:
			first_hit = t
		if player.health < 60.0 and not took:
			took = true
			await shot("10_sob_fogo")
	check("inimigos acertam o jogador", first_hit > 0.0, "primeiro dano em %.1f s" % first_hit)
	check("jogador parado em campo aberto morre", not player.alive, "em %.1f s" % t)
	check("há tempo para reagir", t - first_hit > 3.0, "%.1f s entre o primeiro dano e a morte" % (t - first_hit))
	await get_tree().create_timer(2.4, true).timeout
	check("tela de derrota pausa o jogo", get_tree().paused)
	await shot("11_derrota")


## Deixa só um inimigo agindo; os outros nem ficam na linha de tiro.
func only(e: Enemy) -> void:
	freeze(true)
	for other: Enemy in main.enemies:
		other.collision_layer = Game.LAYER_ENEMY if other == e else 0
	e.set_physics_process(true)


func find_kind(kind: Enemy.Kind) -> Enemy:
	for e: Enemy in main.enemies:
		if e.kind == kind:
			return e
	return null


## Leva o jogador a um ponto no chão que o inimigo enxerga, à distância pedida.
func face_enemy(e: Enemy, dist: float) -> bool:
	for i in 72:
		var o := Vector2.from_angle(PI / 2.0 + i * 0.0436 * (1 if i % 2 == 0 else -1)) * dist
		var p: Vector3 = main.world.ground(e.global_position.x + o.x, e.global_position.z + o.y, 0.1)
		if sees(e._eye_pos(), p + Vector3(0, 0.9, 0)) and sees(e._eye_pos(), p + Vector3(0, 1.6, 0)):
			place(p, e.global_position + Vector3(0, 1.3, 0))
			return true
	return false


func _kinds() -> void:
	# Duelo isolado para medir o laser e o dano sem cobertura nem cura.
	main.squad.stand_down()
	var sniper := find_kind(Enemy.Kind.SNIPER)
	var heavy := find_kind(Enemy.Kind.HEAVY)
	var officer := find_kind(Enemy.Kind.OFFICER)
	check("os três tipos estão no acampamento", sniper != null and heavy != null and officer != null)

	# Atirador de elite: acerta quem fica parado e erra quem anda de lado.
	only(sniper)
	check("há de onde ver o atirador", face_enemy(sniper, 34.0))
	sniper._enter_combat(player.global_position)
	var t := 0.0
	while sniper.aiming <= 0.0 and t < 5.0:
		await wait(0.05)
		t += 0.05
	await wait(0.1)
	check("laser avisa antes do tiro", sniper._laser.visible and player.health == 100.0, "mira=%.2f" % sniper.aiming)
	await wait(Enemy.AIM_TIME + 0.2)
	check("tiro de elite fere quem fica parado", player.health <= 100.0 - Enemy.SNIPER_DAMAGE and player.alive, "vida=%.0f" % player.health)
	player.health = 100.0
	var shots := 0
	var before := 0.0
	t = 0.0
	var side := "move_left"
	press(side)
	var turn := 0.0
	while t < 14.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		turn += get_physics_process_delta_time()
		aim_at(sniper.global_position + Vector3(0, 1.3, 0))
		shots += 1 if before > 0.9 and sniper.aiming == 0.0 else 0
		before = sniper.aiming
		# Só muda de lado entre um tiro e outro.
		if turn > 2.0 and sniper.aiming == 0.0:
			turn = 0.0
			release(side)
			side = "move_right" if side == "move_left" else "move_left"
			press(side)
	release(side)
	check("quem anda de lado escapa", shots >= 2 and player.health == 100.0, "%d tiros, vida=%.0f" % [shots, player.health])
	face_enemy(sniper, 34.0)
	t = 0.0
	while sniper.aiming < 0.3 and t < 6.0:
		await wait(0.05)
		t += 0.05
	sniper.take_damage(10.0, player.global_position)
	check("levar um tiro desfaz a mira", t < 6.0 and sniper.aiming == 0.0)

	# Blindado: placa na frente, fraco na cabeça e nas costas.
	only(heavy)
	heavy.set_physics_process(false)
	var ahead := heavy.global_position - heavy.global_basis.z * 5.0
	var behind := heavy.global_position + heavy.global_basis.z * 5.0
	var hits: Array[float] = []
	for hit: Array in [[ahead, false], [behind, false], [ahead, true]]:
		heavy.health = Enemy.HEAVY_HEALTH
		heavy.take_damage(40.0, hit[0], hit[1])
		hits.append(Enemy.HEAVY_HEALTH - heavy.health)
	check("placa protege só a frente do corpo", hits == ([20.0, 40.0, 40.0] as Array[float]), str(hits))
	heavy.health = Enemy.HEAVY_HEALTH
	for i in 12:
		heavy.flee_grenade(heavy.global_position + Vector3(1, 0, 0))
	check("blindado não foge de granada", heavy._flee_t <= 0.0)
	heavy.global_position = Vector3(0, 0.1, -6)
	heavy.rotation.y = PI
	place(Vector3(0, 0.1, 8), heavy.global_position + Vector3(0, 1.3, 0))
	await wait(0.3)
	press("aim")
	await wait(0.5)
	aim_at(heavy.global_position + Vector3(0, 1.2, 0))
	press("fire")
	await wait(0.5)
	release("fire")
	release("aim")
	check("tiro de verdade passa pela placa pela metade", heavy.is_alive() and heavy.health < Enemy.HEAVY_HEALTH, "vida=%.0f" % heavy.health)
	heavy.set_physics_process(true)
	heavy._enter_combat(player.global_position)
	var fired := 0
	var left := heavy._burst
	t = 0.0
	while t < 5.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		# No último tiro da rajada, a contagem volta ao começo da próxima.
		fired += 1 if heavy._burst != left else 0
		left = heavy._burst
	check("blindado atira rajadas longas", fired >= 16, "%d tiros em 5 s" % fired)

	# Oficial: chama reforços, recomeça se for ferido e para se morrer.
	player.health = 100.0
	only(officer)
	place(main.world.ground(0, 60, 0.1), Vector3.ZERO)
	var count: int = main.enemies.size()
	heavy.state = Enemy.State.COMBAT
	heavy.global_position = officer.global_position + Vector3(-12, 0, 0)
	await wait(0.5)
	check("oficial não chama com o jogador longe", officer.state != Enemy.State.CALL and officer.call == 0.0)
	place(main.world.ground(0, 30, 0.1), Vector3.ZERO)
	await wait(1.0)
	check("oficial reage a combate por perto", officer.state == Enemy.State.CALL and officer.call > 0.0, "%.2f" % officer.call)
	await wait(3.0)
	var reached := officer.call
	officer.take_damage(10.0, player.global_position)
	check("ferir o oficial interrompe a chamada", reached > 0.3 and officer.call == 0.0 and officer.state == Enemy.State.CALL)
	await wait(Enemy.CALL_TIME - 0.5)
	check("reforços ainda não vieram", main.enemies.size() == count)
	await wait(1.0)
	check("reforços chegam ao fim da chamada", main.enemies.size() == count + 2, "%d inimigos" % main.enemies.size())
	only(officer)
	officer._call_cd = 0.0
	await wait(1.5)
	check("segunda chamada começa", officer.state == Enemy.State.CALL and officer.call > 0.0)
	officer.take_damage(500.0, player.global_position)
	count = main.enemies.size()
	await wait(Enemy.CALL_TIME)
	check("oficial morto não chama ninguém", main.enemies.size() == count and officer.call == 0.0)

	# O oficial do posto de comando da planície usa a chamada comum às missões.
	Game.mission = 1
	await _load_main()
	freeze(true)
	freeze_armor(true)
	officer = find_kind(Enemy.Kind.OFFICER)
	count = main.enemies.size()
	check("oficial no posto de comando", officer != null and main.mission.send_backup(officer) and main.enemies.size() == count + 3)
	freeze(true)
	var near: Enemy = main.enemies[count]
	check("reforço da planície traz lança-foguete", near.kind == Enemy.Kind.ROCKET and near.hunter)
	var gap := near.global_position.distance_to(officer.global_position)
	check("reforço da planície surge longe do oficial, no chão", gap > 25.0 and gap < 70.0
		and absf(near.global_position.y - main.world.height(near.global_position.x, near.global_position.z)) < 1.5, "%.0f m" % gap)


func _kinds_views() -> void:
	freeze(true)
	var sniper := find_kind(Enemy.Kind.SNIPER)
	var heavy := find_kind(Enemy.Kind.HEAVY)
	var officer := find_kind(Enemy.Kind.OFFICER)
	var row: Array[Enemy] = [main.enemies[2], sniper, heavy, officer]
	player.weapon.visible = false
	place(Vector3(0, 0.1, 11.6), Vector3(0, 1.0, 7))
	for back: bool in [false, true]:
		for i in row.size():
			row[i].global_position = Vector3(-2.1 + i * 1.4, 0, 7)
			row[i].rotation.y = 0.35 if back else PI + 0.35
			row[i].reset_physics_interpolation()
			row[i]._model.arms.rotation.x = -0.15
		await wait(0.3)
		await shot("141_tipos_costas" if back else "140_tipos_frente")
	officer.rotation.y = PI + 0.3
	officer.call = 0.6
	for i in 40:
		officer._model.use_radio(true, 0.05)
	place(Vector3(2.1, 0.1, 9.6), Vector3(2.1, 1.2, 7))
	await wait(0.2)
	await shot("142_oficial_no_radio")
	officer.call = 0.0
	player.weapon.visible = true
	sniper.global_position = Vector3(21, 4.1, -1)
	sniper.reset_physics_interpolation()
	only(sniper)
	face_enemy(sniper, 34.0)
	sniper._enter_combat(player.global_position)
	while sniper.aiming < 0.6:
		await wait(0.02)
	await shot("143_laser")
	while sniper.aiming < 0.9:
		await wait(0.02)
	await shot("144_laser_travado")


## Deixa o soldado calmo e parado num ponto, sem nenhuma fala no ar.
func calm_at(e: Enemy, x: float) -> void:
	e.global_position = Vector3(x, 0.1, 0)
	e.state = Enemy.State.PATROL
	e.awareness = 0.0
	e._shout_t = 0.0
	hush()


func hush() -> void:
	var v := Voices.root
	if v.speaker:
		v.hush(v.speaker)
	v._pause = 0.0
	v._rank = -1
	v._rest.clear()


func said(line: Voices.Line) -> bool:
	return Voices.LINES[line].texts.any(func(text: String) -> bool: return Voices.root.caption.ends_with(": " + text))


func _voices() -> void:
	# Só o grito inimigo deve gerar ruído neste teste.
	main.squad.stand_down()
	var v := Voices.root
	var missing: Array[String] = []
	for line: Voices.Line in Voices.LINES:
		for i in Voices.LINES[line].texts.size():
			if not ResourceLoader.exists(Voices.file_of(line, i)):
				missing.append(Voices.file_of(line, i))
	check("todas as falas têm arquivo", missing.is_empty() and v._streams.size() == 24, "%d falas %s" % [v._streams.size(), missing])

	# O alarme vai com o grito, e não com o olhar.
	freeze(true)
	var squad: Array[Enemy] = []
	for e: Enemy in main.enemies:
		if e.kind == Enemy.Kind.SOLDIER and not e.stationary:
			squad.append(e)
	var a := squad[0]
	var b := squad[1]
	var c := squad[2]
	place(Vector3(0, 0.1, 16), Vector3(0, 1.4, 0))
	calm_at(a, 0.0)
	calm_at(b, 14.0)
	calm_at(c, 60.0)
	a.set_physics_process(true)
	a._enter_combat(player.global_position)
	await wait(Enemy.SHOUT_DELAY - 0.3)
	check("ninguém sabe antes do grito", b.state == Enemy.State.PATROL and v.caption == "")
	await wait(0.5)
	check("o grito avisa quem está perto", b.state == Enemy.State.SEARCH and v.speaker == a and said(Voices.Line.CONTACT), v.caption)
	check("e não avisa quem está longe", c.state == Enemy.State.PATROL)
	check("a voz sai de quem fala", v._mouth.stream != null and v._mouth.global_position.distance_to(a.mouth()) < 0.5
		and is_equal_approx(v._mouth.pitch_scale, a.voice))
	await shot("120_legenda")
	# O primeiro grito alertou o acampamento inteiro.
	for e: Enemy in main.enemies:
		e.state = Enemy.State.PATROL
	calm_at(b, 14.0)
	a._enter_combat(player.global_position)
	await wait(0.3)
	a.take_damage(500.0, player.global_position)
	await wait(1.0)
	check("morto antes do grito, não avisa ninguém", b.state == Enemy.State.PATROL and v.caption == "", v.caption)

	# Cada barulho tem a sua reação.
	b.hear(b.global_position + Vector3(3, 0, 0), 11.0)
	check("barulho baixo desperta suspeita", said(Voices.Line.NOISE), v.caption)
	calm_at(b, 14.0)
	b.hear(b.global_position + Vector3(20, 0, 0), 65.0)
	check("tiro desperta o alarme", said(Voices.Line.ALARM), v.caption)
	hush()
	b.stationary = true
	b._wait = 0.05
	b.set_physics_process(true)
	b.rotation.y = 0.0 # de costas para o jogador
	place(Vector3(14, 0.1, 50), Vector3.ZERO)
	await wait(0.3)
	check("quem desiste da busca se acalma", b.state == Enemy.State.PATROL and said(Voices.Line.CALM), v.caption)
	b.set_physics_process(false)
	place(Vector3(0, 0.1, 16), Vector3(0, 1.4, 0))

	# Uma voz por vez; só o mais urgente interrompe.
	calm_at(c, 5.0)
	check("fala quando há silêncio", c.is_alive() and v.say(c, Voices.Line.CONTACT))
	check("ninguém fala por cima", not v.say(b, Voices.Line.LOST) and v.speaker == c)
	check("granada interrompe", v.say(b, Voices.Line.GRENADE) and v.speaker == b and said(Voices.Line.GRENADE))
	c.state = Enemy.State.COMBAT
	b.take_damage(500.0, player.global_position)
	check("a morte corta a fala", v.caption == "" and v.speaker == null and not v._mouth.playing)
	await wait(1.0)
	check("companheiro avisa da baixa", v.speaker == c and said(Voices.Line.DOWN), v.caption)

	hush()
	v.say(c, Voices.Line.CONTACT)
	var length := v._left
	await wait(length + 0.1)
	check("a legenda some com a voz", length > 0.8 and length < 4.0 and v.caption == "", "%.1f s" % length)
	check("há um respiro entre as falas", not v.say(c, Voices.Line.LOST))
	await wait(Voices.PAUSE)
	check("depois do respiro, outra fala sai", v.say(c, Voices.Line.LOST))
	var repeated := 0
	var before := ""
	for i in 30:
		hush()
		v.say(c, Voices.Line.CONTACT)
		repeated += 1 if v.caption == before else 0
		before = v.caption
	check("a mesma frase não sai duas vezes seguidas", repeated == 0)
	hush()
	place(main.world.ground(5, Voices.RANGE + 5.0, 0.1), Vector3.ZERO)
	await wait(0.1)
	check("de longe não se ouve", not v.say(c, Voices.Line.CONTACT) and v.caption == "")

	main._pause()
	await wait(0.2)
	var option := open_option(0, "Legendas")
	check("menu mostra a opção de legendas", option.text.begins_with("Legendas") and option.button_pressed)
	await shot("121_legenda_opcao")
	option.button_pressed = false
	check("menu desliga as legendas", not Game.captions)
	option.button_pressed = true
	main._resume()


func freeze_armor(on: bool) -> void:
	for a in get_tree().get_nodes_in_group("armor"):
		for n in a.get_children():
			if n is ArmorAI:
				n.set_physics_process(not on)


func _tank() -> void:
	freeze(true)
	freeze_armor(true)
	var w: PlainsWorld = main.world
	var m: PlainsMission = main.mission
	var t := m.player_tank
	await wait(0.2)
	await shot("30_planicie_base")
	check("mapa de navegação dos tanques", w.tank_path(t.global_position, w.ground(PlainsWorld.HQ.x, PlainsWorld.HQ.y + 20)).size() > 3)
	place(t.global_position + Vector3(3.2, 0.3, 0), t.global_position + Vector3(0, 1, 0))
	await wait(0.3)
	check("aviso para entrar", player.prompt.contains("tanque"), player.prompt)
	await tap("grenade")
	check("granada ainda na mão antes de embarcar", player.weapon.gun.held_grenade.visible)
	await tap("interact")
	await wait(0.4)
	check("jogador no tanque", player.vehicle == t and t.driver == player and m.step == PlainsMission.Step.GUNS)
	check("embarque cancela o arremesso antes de soltar", not player.weapon.visible
		and player.weapon.hands_free() and player.weapon.grenades == Weapon.MAX_GRENADES)
	await shot("31_escotilha")
	var from := t.global_position
	press("move_forward")
	await wait(3.0)
	check("tanque anda", from.distance_to(t.global_position) > 18.0, "%.1f m em 3 s" % from.distance_to(t.global_position))
	press("camera")
	await wait(0.3)
	release("camera")
	await shot("32_camera_externa")
	var yaw := t.rotation.y
	press("move_left")
	await wait(1.0)
	release("move_left")
	check("tanque vira", angle_difference(yaw, t.rotation.y) > 0.6, "%.2f rad em 1 s" % angle_difference(yaw, t.rotation.y))
	release("move_forward")
	await wait(1.5)
	check("tanque para", absf(t.speed) < 0.1)
	var gap := absf(t.global_position.y - w.height(t.global_position.x, t.global_position.z))
	check("tanque apoiado no terreno", gap < 0.8, "folga de %.2f m" % gap)

	# W anda para o lado que se vê na tela, mesmo olhando para trás do casco; S, ao contrário.
	for turned: float in [0.0, 2.6, PI, -2.6]:
		player.yaw = wrapf(t.rotation.y + turned, -PI, PI)
		await wait(0.1)
		for action: String in ["move_forward", "move_back"]:
			var view := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD
			from = t.global_position
			press(action)
			await wait(1.0)
			release(action)
			var went := (t.global_position - from).dot(view) * (1.0 if action == "move_forward" else -1.0)
			check("%s olhando a %d graus do casco" % ["W" if action == "move_forward" else "S", rad_to_deg(turned)], went > 1.0, "%.1f m" % went)
			await wait(1.0)
	# Olhar em volta com o W apertado não inverte a marcha.
	player.yaw = t.rotation.y
	await wait(0.1)
	press("move_forward")
	await wait(0.8)
	player.yaw = wrapf(t.rotation.y + PI, -PI, PI)
	await wait(0.8)
	check("olhar para trás andando não inverte", t.speed > 5.0, "velocidade=%.1f" % t.speed)
	release("move_forward")
	player.yaw = t.rotation.y
	await wait(1.5)

	# Contra uma parede, para e a velocidade mostrada cai junto.
	var wall := Kit.body(w, t.global_position - t.global_basis.z * 8.0, t.rotation.y)
	Kit.solid_box(wall, Vector3(12, 6, 1), Vector3(0, 1, 0), World.METAL)
	press("move_forward")
	await wait(2.5)
	check("parede segura o tanque", absf(t.speed) < 1.0 and t.global_position.distance_to(wall.global_position) > 3.0, "velocidade=%.1f" % t.speed)
	release("move_forward")
	press("move_back")
	await wait(0.6)
	release("move_back")
	wall.queue_free()
	await wait(1.0)

	# Árvore no caminho.
	var ahead := t.global_position - t.global_basis.z * 9.0
	var tree := Crushable.make(w, w.ground(ahead.x, ahead.z), 0.0, true)
	Kit.cylinder(tree, 0.2, 0.3, 3.5, Vector3(0, 1.7, 0), World.WOOD)
	Kit.cylinder(tree, 0.0, 1.6, 3.0, Vector3(0, 4.0, 0), Color(0.3, 0.45, 0.2))
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.3
	trunk.height = 3.0
	Kit.collider(tree, trunk, Vector3(0, 1.5, 0))
	from = t.global_position
	press("move_forward")
	await wait(1.7)
	await shot("33_derruba_arvore")
	await wait(0.8)
	release("move_forward")
	check("derruba árvore e segue", tree._down and from.distance_to(t.global_position) > 10.0, "%.1f m" % from.distance_to(t.global_position))

	# Blindagem conforme o lado.
	await wait(1.0)
	var hits: Array[float] = []
	for side: Vector3 in [Vector3(0, 0, -20), Vector3(20, 0, 0), Vector3(0, 0, 20)]:
		t.health = 1000.0
		t.take_damage(100.0, t.to_global(side))
		hits.append(1000.0 - t.health)
	check("frente resiste mais que lado e traseira", hits[0] < hits[1] and hits[1] < hits[2], str(hits))
	t.health = 1000.0

	# Tiro num canhão antitanque.
	var g: AtGun = m.guns[1]
	var spot := Vector3.INF
	for i in 40:
		var a := -0.8 + 0.04 * i
		var p := w.ground(g.global_position.x + sin(a) * 45.0, g.global_position.z + cos(a) * 45.0)
		if sees(p + Vector3(0, 2.1, 0), g.center()) and sees(p + Vector3(0, 3.2, 0), g.center()):
			spot = p
			break
	check("há de onde atirar no canhão", spot != Vector3.INF)
	t.global_position = spot
	t.rotation.y = 0.0
	t.reset_physics_interpolation()
	player.third_person = false
	await wait(0.2)
	aim_from_hatch(g.center())
	await wait(3.0)
	aim_from_hatch(g.center())
	await wait(0.4)
	await shot("34_mirando_canhao")
	press("aim")
	await wait(0.5)
	aim_from_hatch(g.center())
	await wait(0.4)
	await shot("35_luneta")
	press("fire")
	await wait(0.08)
	release("fire")
	await shot("36_disparo")
	release("aim")
	check("canhão recarrega", t.reload_left > 1.5)
	await wait(1.0)
	await shot("37_canhao_destruido")
	check("um tiro destrói o canhão antitanque", not g.alive and m.guns.size() == 5, "vida=%.0f" % g.health)

	# Nenhuma rota de tanque pode atravessar caixas, barreiras ou destroços.
	var blocked := 0
	for i in m.guns.size():
		var path := w.tank_path(w.ground(0, 120), m.guns[i].global_position)
		for k in path.size() - 1:
			var q := PhysicsRayQueryParameters3D.create(path[k] + Vector3(0, 0.7, 0), path[k + 1] + Vector3(0, 0.7, 0), Game.LAYER_SOLID)
			blocked += 0 if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty() else 1
	check("rotas dos tanques desviam de obstáculos", blocked == 0, "%d trechos bloqueados" % blocked)

	# Um tiro nos sacos de areia também acaba com o canhão atrás deles.
	var behind: AtGun = m.guns[0]
	Blast.at(behind.global_position + Vector3(0, 0.6, 4.2), 5.0, 150.0, null, 0.25)
	check("explosão nos sacos de areia destrói o canhão", not behind.alive, "vida=%.0f" % behind.health)

	# Metralhadora na infantaria.
	var e: Enemy = main.enemies[8]
	for i in 24:
		var p := t.global_position + Vector3(0, 0, 22).rotated(Vector3.UP, i * TAU / 24.0)
		e.global_position = w.ground(p.x, p.z)
		if sees(player.eyes(), e.global_position + Vector3(0, 0.5, 0)):
			break
	await wait(0.1)
	aim_from_hatch(e.global_position + Vector3(0, 1.1, 0))
	await wait(3.2)
	aim_from_hatch(e.global_position + Vector3(0, 1.1, 0))
	press("machine_gun")
	await wait(0.5)
	await shot("38_metralhadora")
	await wait(3.0)
	release("machine_gun")
	check("metralhadora mata soldado", not e.is_alive())
	check("metralhadora superaquece", t.overheated or t.heat > 0.6, "calor=%.2f" % t.heat)
	# Atropelamento
	var victim: Enemy = main.enemies[3]
	victim.global_position = w.ground(t.global_position.x, t.global_position.z - 9.0)
	player.yaw = t.rotation.y
	await wait(0.1)
	press("move_forward")
	await wait(2.0)
	release("move_forward")
	check("atropela soldado", not victim.is_alive())
	await wait(1.5)
	await tap("interact")
	await wait(0.4)
	check("sai do tanque", player.vehicle == null and player.weapon.visible and player.is_on_floor(),
		"a %.1f m do tanque" % player.global_position.distance_to(t.global_position))
	await shot("39_fora_do_tanque")
	# Vazio e destruído: vem outro.
	t.health = 1.0
	t.take_damage(50.0, t.global_position + Vector3(0, 0, -30))
	await wait(3.5)
	check("tanque reserva na base", m.player_tank != t and m.player_tank.alive and player.alive)


## Guarnição dos canhões antitanque: sem soldados, eles não miram nem atiram.
func _gun_crew() -> void:
	var m: PlainsMission = main.mission
	var w: PlainsWorld = main.world
	main.squad.anchor = player.global_position
	main.squad.holding = true
	freeze(true)
	freeze_armor(true)
	check("dois soldados em cada canhão", m.guns.all(func(a: AtGun) -> bool: return a.hands() == 2 and a.manned()))
	var g: AtGun = m.guns[1]
	var brain: ArmorAI = g.get_children().filter(func(n: Node) -> bool: return n is ArmorAI)[0]
	var gunner := g.crew[0]
	var loader := g.crew[1]
	for e: Enemy in main.enemies:
		if e.post != g and e.global_position.distance_to(g.global_position) < 40.0:
			e.global_position = w.ground(150, 150)
	for e in g.crew:
		e.set_physics_process(true)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50
	cam.make_current()
	var c := g.global_position
	cam.look_at_from_position(c + Vector3(-4.5, 2.6, -5.5), c + Vector3(0, 0.9, 0))
	await wait(0.4)
	await shot("crew_posto")
	cam.look_at_from_position(c + Vector3(5.5, 2.4, 6.5), c + Vector3(0, 0.9, 0))
	await wait(0.2)
	await shot("crew_frente")

	# Pelas costas, um jogador a pé e em silêncio não é percebido.
	brain.set_physics_process(true)
	place(w.ground(c.x, c.z - 20.0, 0.1), c)
	await wait(2.0)
	check("não percebe quem vem por trás", not brain.alert and gunner.state == Enemy.State.PATROL)

	# A guarnição gira com o canhão.
	brain.set_physics_process(false)
	g.aim_point = c + Vector3(60, 1, 0)
	await wait(3.5)
	check("guarnição acompanha a torre", g.on_target(0.1) and gunner.global_position.distance_to(g.seat(gunner)) < 0.2
		and loader.global_position.distance_to(g.seat(loader)) < 0.2 and gunner.global_position.x < c.x - 0.5, str(gunner.global_position - c))
	cam.look_at_from_position(c + Vector3(-6.5, 2.6, -3.0), c + Vector3(0, 0.9, 0))
	check("dispara com a guarnição", g.fire())
	await wait(1.0)
	await shot("crew_recarga")
	await wait(3.4)
	check("recarrega no ritmo normal", g.reload_left == 0.0)
	var space := player.get_world_3d().direct_space_state
	var behind := loader.global_position + g.turret.global_basis.z * 6.0 + Vector3.UP * 1.1
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(behind, loader.global_position + Vector3.UP * 1.1,
		Game.LAYER_ENEMY | Game.LAYER_VEHICLE))
	check("costas da guarnição expostas", hit and hit.collider == loader)

	# Sem o artilheiro, o municiador assume e demora mais.
	gunner.take_damage(500.0, player.global_position)
	check("municiador assume o canhão", g.manned() and g.is_gunner(loader) and g.fire())
	await wait(4.4)
	check("sozinho, recarrega mais devagar", g.reload_left > 0.8, "%.1f s" % g.reload_left)
	check("municiador vai ao lugar do artilheiro", loader.global_position.distance_to(g.seat(loader)) < 0.2)

	# De perto, larga o canhão e luta com o fuzil; depois volta.
	player.safe = true
	g.aim_point = c + Vector3(0, 1, 60)
	place(w.ground(c.x - 1.0, c.z - 9.0, 0.1), c)
	loader._enter_combat(player.global_position)
	await wait(2.5)
	check("de perto, larga o canhão", not loader.manning and not g.manned() and not g.fire())
	cam.look_at_from_position(c + Vector3(-7, 3.0, -8), c + Vector3(0, 0.9, 0))
	await shot("crew_fuzil")
	place(w.ground(0, 140, 0.1), c)
	await wait(12.0)
	check("volta ao canhão quando o perigo passa", loader.manning and g.manned(), "a %.1f m, estado %d" % [loader.global_position.distance_to(c), loader.state])

	# Sem ninguém, o canhão se cala, mas continua sendo um objetivo.
	loader.take_damage(500.0, player.global_position)
	g.reload_left = 0.0
	brain.alert = true
	brain.set_physics_process(true)
	player.enter(m.player_tank)
	m.player_tank.global_position = w.ground(c.x, c.z + 40.0)
	await wait(6.0)
	check("canhão sem guarnição não atira", not g.manned() and g.reload_left == 0.0 and not g.fire())
	check("marcador avisa", main.hud.markers.any(func(k: Dictionary) -> bool: return k.text == "Canhão sem guarnição"))
	check("ainda precisa ser destruído", m.guns.size() == 6 and m.step == PlainsMission.Step.GUNS)
	cam.look_at_from_position(c + Vector3(-5.5, 3.0, -6.5), c + Vector3(0, 0.6, 0))
	await wait(0.2)
	await shot("crew_abandonado")

	# Com a guarnição viva, o mesmo canhão ataca o tanque; e quem sobrevive a ele vira infantaria.
	var other: AtGun = m.guns[2]
	var survivor := other.crew[1]
	other.take_damage(9999.0, player.global_position)
	survivor.set_physics_process(true)
	await wait(0.3)
	check("sobrevivente vira infantaria", not survivor.is_alive() or (survivor.post == null and not survivor.manning))
	var armed: AtGun = m.guns[2]
	c = armed.global_position
	for e in armed.crew:
		e.set_physics_process(true)
	for n in armed.get_children():
		if n is ArmorAI:
			n.set_physics_process(true)
	var tank := m.player_tank
	for i in 40:
		var a := -0.8 + 0.04 * i
		var p := w.ground(c.x + sin(a) * 45.0, c.z + cos(a) * 45.0)
		if sees(p + Vector3(0, 2.1, 0), armed.center()) and sees(p + Vector3(0, 3.2, 0), armed.center()):
			tank.global_position = p
			break
	var life := tank.health
	await wait(9.0)
	check("canhão com guarnição atira no tanque", armed.reload_left > 0.0 or tank.health < life, "vida %.0f" % tank.health)
	cam.queue_free()


## Guarnição dos antiaéreos: na selva, em terra; no mar, no convés do navio.
func _flak_crew() -> void:
	freeze(true)
	freeze_armor(true)
	player.safe = true
	var flaks := get_tree().get_nodes_in_group("armor").filter(func(a: Armor) -> bool: return a is Flak)
	check("dois soldados em cada antiaéreo", flaks.size() == 4 and flaks.all(func(f: Flak) -> bool: return f.hands() == 2))
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50
	cam.make_current()
	for f: Flak in flaks:
		# Foge e volta: a barreira de sacos precisa ter passagem.
		var c := f.global_position
		for e in main.enemies.duplicate():
			if e.post == f:
				e.set_physics_process(true)
				e._flee(c + Vector3(0, 0, 3))
		await wait(1.2)
		var away := f.hands() == 0
		var t := 0.0
		while f.hands() < 2 and t < 12.0:
			await wait(0.2)
			t += 0.2
		check("foge e volta ao antiaéreo", away and f.hands() == 2, "em %.1f s" % t)
	var g: Flak = flaks[0]
	var at := g.global_position
	var gunner := g.crew[0]
	var loader := g.crew[1]
	await wait(1.0)
	cam.look_at_from_position(at + Vector3(-3.6, 2.8, -4.6), at + Vector3(0, 1.1, 0))
	await shot("flak_costas")
	cam.look_at_from_position(at + Vector3(4.6, 2.4, 4.4), at + Vector3(0, 1.1, 0))
	await wait(0.1)
	await shot("flak_frente")
	g.aim_point = at + Vector3(60, 45, 10)
	await wait(2.5)
	check("guarnição gira com a torre", g.on_target(0.1) and gunner.global_position.distance_to(g.seat(gunner)) < 0.15
		and loader.global_position.distance_to(g.seat(loader)) < 0.15)
	check("dispara com a guarnição", g.fire())
	await wait(0.3)
	cam.look_at_from_position(at + Vector3(-5.2, 2.6, -3.0), at + Vector3(0, 1.2, 0))
	await shot("flak_atirando")
	await wait(3.3)
	check("recarrega no ritmo normal", g.reload_left == 0.0)
	var space := player.get_world_3d().direct_space_state
	for e: Enemy in [gunner, loader]:
		var chest := e.global_position + Vector3.UP * 1.2
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest + g.turret.global_basis.z * 5.0 + Vector3.UP * 3.0, chest,
			Game.LAYER_ENEMY | Game.LAYER_VEHICLE))
		check("exposto por trás e pelo alto", hit and hit.collider == e)
	gunner.take_damage(500.0, player.global_position)
	await wait(1.0)
	check("municiador assume o assento", g.manned() and loader.global_position.distance_to(g.seat(loader)) < 0.15
		and g.seat(loader).y < at.y + 0.2)
	check("corpo cai fora da plataforma", gunner.global_position.y < at.y + 0.1 and Vector2(gunner.global_position.x - at.x,
		gunner.global_position.z - at.z).length() > 1.8)
	g.fire()
	await wait(0.25)
	loader.take_damage(500.0, player.global_position)
	var left := g._burst
	await wait(1.5)
	check("sem guarnição, a rajada para", left > 0 and g._burst == 0 and not g.fire() and g.alive)
	cam.look_at_from_position(at + Vector3(-4.6, 3.2, -4.6), at + Vector3(0, 0.8, 0))
	await wait(0.1)
	await shot("flak_abandonado")

	Game.mission = 3
	await _load_main()
	freeze_armor(true)
	var m: SeaMission = main.mission
	var deck := m.ship.parts.filter(func(a: Armor) -> bool: return a is Flak)
	check("navio com guarnição", main.enemies.size() == 4 and deck.all(func(f: Flak) -> bool: return f.hands() == 2))
	cam = Camera3D.new()
	main.add_child(cam)
	cam.far = 3000.0
	cam.fov = 50
	cam.make_current()
	var aft: Flak = deck[1]
	aft.aim_point = m.ship.to_global(Vector3(200, 90, 60))
	await wait(2.0)
	check("guarnição no convés", aft.crew.all(func(e: Enemy) -> bool: return e.global_position.distance_to(aft.seat(e)) < 0.15))
	cam.look_at_from_position(m.ship.to_global(Vector3(-6, 10, 45)), aft.global_position + Vector3.UP)
	await wait(0.1)
	await shot("flak_navio")
	var men: Array = main.enemies.duplicate()
	m.ship.take_damage(99999.0, player.global_position)
	await wait(1.0)
	var height: float = men[0].global_position.y
	await wait(5.0)
	check("guarnição afunda com o navio", main.enemies.is_empty() and men.all(func(e: Enemy) -> bool: return not e.is_alive())
		and men[0].global_position.y < height - 0.5)
	cam.queue_free()


func sees(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.LAYER_WORLD)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Aponta a câmera do tanque, que fica na escotilha.
func aim_from_hatch(target: Vector3) -> void:
	var to := target - player.camera.global_position
	player.yaw = atan2(-to.x, -to.z)
	player.pitch = atan2(to.y, Vector2(to.x, to.z).length())


func _plains() -> void:
	var m: PlainsMission = main.mission
	var w: PlainsWorld = main.world
	var houses: Array[Vector3] = []
	for i in PlainsWorld.FARMS.size():
		var p: Vector2 = PlainsWorld.FARMS[i] + Vector2(-6, -4).rotated(-i * 0.7)
		houses.append(w.ground(p.x, p.y))
	_check_doors(houses)
	check("seis canhões, dois blindados e o posto", m.guns.size() == 6 and m.tanks.size() == 2 and m.bunker.alive)
	await wait(0.2)
	# Parte do campo ao sul, entre 30 e 110 m, que cada canhão enxerga.
	var worst := 1.0
	var fields: Array[String] = []
	for g in m.guns:
		var seen := 0
		for i in 13:
			for k in 9:
				var a := -1.2 + 0.2 * i
				var p := w.ground(g.global_position.x + sin(a) * (30.0 + k * 10.0), g.global_position.z + cos(a) * (30.0 + k * 10.0), 1.8)
				seen += 1 if sees(g.turret.global_position + Vector3(0, 0.9, 0), p) else 0
		fields.append("%d%%" % (seen * 100 / 117))
		worst = minf(worst, seen / 117.0)
	check("canhões dominam o campo, mas deixam cobertura", worst > 0.25 and worst < 0.9, ", ".join(fields))
	var over := Camera3D.new()
	main.add_child(over)
	over.far = 600.0
	over.look_at_from_position(Vector3(70, 60, 130), Vector3(0, 0, -10))
	over.make_current()
	freeze(true)
	freeze_armor(true)
	await wait(0.3)
	await shot("40_planicie_aerea")
	over.look_at_from_position(w.ground(-24, 14, 5), w.ground(-31, -8, 1))
	await wait(0.2)
	await shot("41_ninho_de_canhao")
	over.look_at_from_position(w.ground(PlainsWorld.HQ.x - 16, PlainsWorld.HQ.y + 34, 7), w.ground(PlainsWorld.HQ.x, PlainsWorld.HQ.y, 2))
	await wait(0.2)
	await shot("42_posto_de_comando")
	player.camera.make_current()
	over.queue_free()
	player.enter(m.player_tank)
	await wait(0.2)
	for g in m.guns.duplicate():
		g.take_damage(999.0, player.global_position)
	check("contra-ataque começa", m.step == PlainsMission.Step.COUNTER)
	for i in 115:
		await wait(0.2)
		freeze_armor(true)
	check("cinco blindados em campo", m.tanks.size() == 5, str(m.tanks.size()))
	for t in m.tanks.duplicate():
		t.take_damage(9999.0, player.global_position)
	check("caminho livre para o posto", m.step == PlainsMission.Step.HQ)
	m.bunker.take_damage(9999.0, player.global_position)
	await wait(1.0)
	check("missão espera o posto desabar", m.step == PlainsMission.Step.DONE and not main.finished)
	await wait(4.0)
	check("vitória", main.finished and get_tree().paused)
	await shot("43_vitoria_planicie")
	main.hud.show_title()
	await wait(0.1)
	await shot("44_lista_de_missoes")

	# Tanque destruído com o jogador dentro é derrota.
	await _load_main()
	m = main.mission
	freeze(true)
	freeze_armor(true)
	player.enter(m.player_tank)
	await wait(0.2)
	m.player_tank.take_damage(5000.0, player.global_position + Vector3(0, 0, -30))
	check("morre com o tanque", not player.alive)
	await wait(1.0)
	await shot("45_tanque_perdido")
	await get_tree().create_timer(2.0, true).timeout
	check("derrota", main.finished and get_tree().paused)


## Coloca o helicóptero voando num ponto, virado para um alvo.
func fly_at(c: Chopper, pos: Vector3, target: Vector3) -> void:
	c.global_position = pos
	c.velocity = Vector3.ZERO
	c.landed = false
	var to := target - pos
	c.rotation.y = atan2(-to.x, -to.z)
	c.reset_physics_interpolation()
	player.yaw = c.rotation.y
	player.pitch = atan2(to.y, Vector2(to.x, to.z).length())


## Ponto no ar de onde se enxerga o alvo, a uma certa distância e altura.
func vantage(target: Vector3, dist: float, up: float, ignore: Armor = null) -> Vector3:
	for i in 40:
		var a := PI / 2.0 + (i / 2) * 0.16 * (1.0 if i % 2 == 0 else -1.0)
		var p := target + Vector3(cos(a) * dist, up, sin(a) * dist)
		var skip: Array[RID] = []
		if ignore:
			skip.append(ignore.get_rid())
		var q := PhysicsRayQueryParameters3D.create(p, target, Game.LAYER_SIGHT, skip)
		if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return p
	check("há de onde ver o alvo", false, str(target))
	return target + Vector3(0, up, dist)


## Só com vídeo: fotografa cada lugar do Deserto.
func _desert_views() -> void:
	freeze(true)
	var w: DesertWorld = main.world
	var at := func(c: Vector2, x: float, z: float, y: float) -> Vector3: return w.ground(c.x + x, c.y + z, y)
	var over := Camera3D.new()
	main.add_child(over)
	over.far = 900.0
	over.make_current()
	main.hud.visible = false
	await wait(0.3)
	var views := {
		"deserto_aereo": [Vector3(0, 210, 190), Vector3(0, 0, 15)],
		"deserto_acampamento": [Vector3(34, 42, 40), Vector3(0, 0, -26)],
		"deserto_fundo": [Vector3(-6, 14, -80), Vector3(2, 0, -36)],
		"deserto_partida": [w.ground(0, 126, 1.7), w.ground(3, 90, 3)],
		"deserto_posto": [w.ground(17, 90, 2.2), w.ground(10, 70, 1)],
		"deserto_aldeia": [at.call(DesertWorld.VILLAGE, 24, 27, 11.0), at.call(DesertWorld.VILLAGE, -2, -2, 0.5)],
		"deserto_praca": [at.call(DesertWorld.VILLAGE, 11, 4, 1.7), at.call(DesertWorld.VILLAGE, -8, -4, 1.5)],
		"deserto_deposito": [at.call(DesertWorld.DEPOT, -27, 20, 9.0), at.call(DesertWorld.DEPOT, 3, -3, 1.0)],
		"deserto_oasis": [at.call(DesertWorld.OASIS, -20, 16, 5.0), at.call(DesertWorld.OASIS, 3, 0, 1.0)],
		"deserto_forte": [at.call(DesertWorld.FORT, 20, 22, 8.0), at.call(DesertWorld.FORT, 0, 0, 1.0)],
		"deserto_vista_do_forte": [at.call(DesertWorld.FORT, -1, 0, 4.1), Vector3(0, 1, -30)],
		"deserto_cargueiro": [at.call(DesertWorld.CRASH, 14, 16, 5.0), at.call(DesertWorld.CRASH, 0, 0, 1.0)],
		"deserto_leito": [w.ground(w.wadi_x(48), 48, 1.7), w.ground(w.wadi_x(14), 14, 1.2)],
		"deserto_pouso": [w.ground(-124, 32, 6), w.ground(-96, 6, 1)],
	}
	for file: String in views:
		over.look_at_from_position(views[file][0], views[file][1])
		# Do alto, a névoa esconderia o mapa.
		w._env.fog_enabled = file != "deserto_aereo"
		await wait(0.2)
		await shot(file)
	main.hud.visible = true
	player.camera.make_current()
	over.queue_free()


func _jungle_views() -> void:
	freeze(true)
	freeze_armor(true)
	var w: JungleWorld = main.world
	var over := Camera3D.new()
	main.add_child(over)
	over.far = 900.0
	over.fov = 51.0
	over.make_current()
	main.hud.visible = false
	await wait(0.3)
	var views := {
		"50_selva_aerea": [Vector3(-60, 95, 235), Vector3(0, 0, -20)],
		"51_selva_base": [Vector3(-6, 34, 201), Vector3(-22, 15, 178)],
		"52_radar": [w.ground(145, 22, 28), w.ground(112, -24, 4)],
		"52_deposito": [w.ground(-86, 104, 32), w.ground(-112, 44, 4)],
		"52_serra": [w.ground(9, -100, 40), w.ground(44, -146, 4)],
		"53_rio": [Vector3(w.river_x(110), 12, 110), Vector3(w.river_x(40), 3, 40)],
		"53_cachoeira": [Vector3(16, 19, 60), Vector3(52, 7, -2)],
		"53_ponte": [Vector3(-47, 15, -52), Vector3(-65, 3, -92)],
		"54_equipe": [w.ground(-116, -93, 13), w.ground(-140, -122, 2)],
	}
	for file: String in views:
		over.look_at_from_position(views[file][0], views[file][1])
		await wait(0.4)
		await shot(file)
	player.camera.make_current()
	main.hud.visible = true
	over.queue_free()


func _chopper() -> void:
	freeze(true)
	freeze_armor(true)
	var w: JungleWorld = main.world
	var m: JungleMission = main.mission
	var c := m.chopper
	await wait(0.4)
	check("helicóptero pousado na base", c.landed and absf(c.altitude) < 0.3, "altitude=%.2f" % c.altitude)
	place(c.global_position + Vector3(3.0, 0.2, 0), c.center())
	await wait(0.4)
	check("aviso para entrar", player.prompt.contains("helicóptero"), player.prompt)
	await tap("interact")
	await wait(0.4)
	check("jogador no helicóptero", player.vehicle == c and m.step == JungleMission.Step.RADARS)
	await wait(0.4) # O vento começa na metade da rotação de voo.
	var rotor: Vector4 = w._foliage.get_shader_parameter("rotor_a")
	check("vento do rotor na folhagem", rotor.w > 0 and Vector3(rotor.x, rotor.y, rotor.z).distance_to(c._airframe.rotor.global_position) < 0.5)
	check("vento do rotor na água", w._wind_materials.any(func(m: ShaderMaterial) -> bool:
		return m.shader == preload("res://scripts/jungle_water.gdshader") and m.get_shader_parameter("rotor_a") == rotor))
	await shot("55_cabine_no_chao")
	press("move_forward")
	await wait(1.0)
	release("move_forward")
	check("no chão não desliza", c.velocity.length() < 0.1)
	press("jump")
	await wait(2.5)
	release("jump")
	check("sobe", c.altitude > 18.0, "%.1f m em 2,5 s" % c.altitude)
	await wait(1.0)
	var y := c.global_position.y
	await wait(1.0)
	check("mantém a altura sozinho", absf(c.global_position.y - y) < 0.3)
	await tap("interact")
	check("no ar não sai", player.vehicle == c)
	await shot("56_cabine_voando")
	var from := c.global_position
	press("move_forward")
	await wait(3.0)
	check("voa para a frente", from.distance_to(c.global_position) > 55.0, "%.0f m em 3 s" % from.distance_to(c.global_position))
	press("camera")
	await wait(0.3)
	release("camera")
	await shot("57_helicoptero_externo")
	release("move_forward")
	await wait(2.5)
	check("para sozinho no ar", c.velocity.length() < 0.5, "%.1f m/s" % c.velocity.length())
	player.yaw = wrapf(player.yaw + 1.6, -PI, PI)
	await wait(1.6)
	check("acompanha o olhar", absf(angle_difference(c.rotation.y, player.yaw)) < 0.1)
	press("camera")
	await wait(0.1)
	release("camera")

	# Impulso: corre mais por pouco tempo e depois recupera.
	fly_at(c, w.ground(-22, 178, 45), w.ground(-22, 0, 45))
	press("move_forward")
	press("sprint")
	await wait(2.0)
	await shot("impulso_helicoptero")
	check("impulso passa da velocidade normal", c.velocity.length() > Chopper.SPEED * 1.2, "%.0f m/s" % c.velocity.length())
	await wait(1.5)
	check("impulso acaba", c.surge < 0.5 and not (c.surging and c.surge <= 0.0), "reserva %.2f" % c.surge)
	release("sprint")
	release("move_forward")
	await wait(2.0)

	# Teto e limite do mapa.
	press("jump")
	await wait(6.0)
	check("teto de voo", c.altitude < Chopper.CEILING + 6.0, "%.0f m" % c.altitude)
	release("jump")
	fly_at(c, w.ground(200, 60, 45), w.ground(400, 60, 45))
	press("move_forward")
	await wait(4.0)
	release("move_forward")
	check("limite do mapa segura o helicóptero", c.global_position.x < w.limit + 2.0, "x=%.0f" % c.global_position.x)

	# Voar baixo de encontro a um morro: sobe sozinho.
	var worst := INF
	for path: Array in [[Vector2(-20, 130), Vector2(-112, 44)], [Vector2(20, -60), Vector2(44, -146)]]:
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		# Só o terreno: as copas não entram nesta conta.
		c.collision_mask = 0
		fly_at(c, w.ground(a.x, a.y, 7), w.ground(b.x, b.y, 7))
		player.pitch = 0.0
		press("move_forward")
		for i in 32:
			await wait(0.1)
			worst = minf(worst, c.global_position.y - w.height(c.global_position.x, c.global_position.z))
		release("move_forward")
		await wait(0.8)
	c.collision_mask = Game.LAYER_SIGHT | Game.LAYER_VEHICLE
	check("não bate em morro voando reto", worst > 1.0, "folga mínima de %.1f m" % worst)

	# Em voo baixo sobre a água, o assistente precisa enxergar as estruturas.
	for landmark: Vector2 in [JungleWorld.River.BRIDGE, JungleWorld.River.FALLS]:
		var over := Vector3(landmark.x, JungleWorld.WATER + 5, landmark.y)
		var start_z := over.z + 50.0
		var start := Vector3(w.river_x(start_z), over.y, start_z)
		fly_at(c, start, over)
		c.health = c.max_health
		press("move_forward")
		await wait(start.distance_to(over) / Chopper.SPEED + 1.2)
		release("move_forward")
		check("sobrevoa o rio sem bater em %s" % landmark, c.global_position.z < over.z - 4 and c.health == c.max_health,
			"posição %s, vida %.0f" % [c.global_position, c.health])

	# Batida
	c.health = c.max_health
	fly_at(c, w.ground(-22, 178, 6), w.ground(-22, 100, 6))
	var wall := Kit.body(w, w.ground(-22, 150))
	Kit.solid_box(wall, Vector3(30, 40, 2), Vector3(0, 10, 0), World.METAL)
	press("move_forward")
	await wait(2.0)
	release("move_forward")
	check("bater machuca, mas não mata", c.health < 780.0 and c.health > 400.0 and c.alive, "vida=%.0f" % c.health)
	wall.queue_free()
	c.health = c.max_health

	# Armas
	var r := m.radars[0]
	fly_at(c, vantage(r.center() + Vector3(0, 2, 0), 85, 14, r) - Vector3(0, 2, 0), r.dish())
	await wait(0.6)
	aim_from_hatch(r.dish())
	await wait(0.4)
	await shot("58_mirando_radar")
	press("fire")
	await wait(1.4)
	await shot("59_metralhadora")
	release("fire")
	check("metralhadora danifica o radar", r.health < r.max_health, "vida=%.0f" % r.health)
	aim_from_hatch(r.center() + Vector3(0, 2, 0))
	press("aim")
	await wait(0.35)
	await shot("60_foguetes")
	await wait(0.9)
	release("aim")
	check("foguetes gastam e saem em série", c.rockets <= 8, "%d restantes" % c.rockets)
	await wait(1.2)
	await shot("61_radar_destruido")
	check("foguetes destroem o radar", not r.alive and m.radars.size() == 2)
	await wait(18.0)
	check("foguetes recarregam", c.rockets == Chopper.ROCKETS, str(c.rockets))
	var foe: Enemy = main.enemies[0]
	fly_at(c, vantage(foe.global_position + Vector3(0, 1, 0), 40, 22), foe.global_position)
	await wait(0.5)
	aim_from_hatch(foe.global_position + Vector3(0, 1, 0))
	press("fire")
	await wait(2.0)
	release("fire")
	check("metralhadora mata soldado", not foe.is_alive())

	# Pouso e saída
	fly_at(c, w.ground(-22, 178, 25), w.ground(-22, 100, 25))
	var before := c.health
	press("crouch")
	await wait(6.0)
	release("crouch")
	check("pousa sem dano", c.landed and c.health >= before, "altitude=%.2f" % c.altitude)
	await tap("interact")
	await wait(0.4)
	check("sai do helicóptero", player.vehicle == null and player.is_on_floor() and player.weapon.visible)
	await shot("62_fora_do_helicoptero")

	# Vazio e destruído: vem outro.
	c.take_damage(9999.0, c.global_position)
	await wait(6.0)
	check("helicóptero reserva na base", m.chopper != c and m.chopper.alive and player.alive)


func _missile() -> void:
	freeze(true)
	freeze_armor(true)
	var w: JungleWorld = main.world
	var m: JungleMission = main.mission
	var c := m.chopper
	var brain: SamAI = get_tree().get_nodes_in_group("sam_ai")[0]
	var sam: Sam = brain.armor
	player.enter(c)
	await wait(0.2)
	# Parado no ar, à vista do radar: trava, dispara e acerta.
	var spot := vantage(brain.radar.dish(), 110, 14, brain.radar)
	fly_at(c, spot, brain.radar.dish())
	brain.set_physics_process(true)
	var t := 0.0
	while c.threat != Aircraft.Threat.LOCK and t < 6.0:
		await wait(0.1)
		t += 0.1
	check("aviso de radar travando", c.threat == Aircraft.Threat.LOCK, "em %.1f s" % t)
	await wait(0.6)
	await shot("63_radar_travando")
	while get_tree().get_nodes_in_group("missiles").is_empty() and t < 12.0:
		await wait(0.1)
		t += 0.1
	check("lança o míssil", t < 12.0, "em %.1f s" % t)
	brain.set_physics_process(false)
	await wait(1.0)
	check("aviso de míssil", c.threat == Aircraft.Threat.MISSILE)
	await shot("64_missil")
	await wait(4.0)
	check("parado, o míssil acerta", c.health < 700.0 and c.alive, "vida=%.0f" % c.health)

	# Com iscas, erra.
	c.health = c.max_health
	fly_at(c, spot, brain.radar.dish())
	sam.launch(c)
	await wait(1.4)
	await tap("grenade")
	await wait(0.3)
	await shot("65_iscas")
	check("iscas gastam e recarregam", c.flares_left > 6.0)
	await wait(4.0)
	check("iscas enganam o míssil", c.health == c.max_health, "vida=%.0f" % c.health)

	# Descer para trás das árvores também o despista.
	await wait(4.5)
	fly_at(c, spot, brain.radar.dish())
	sam.launch(c)
	await wait(1.3)
	var ground := w.ground(c.global_position.x, c.global_position.z)
	c.collision_mask = 0
	fly_at(c, ground + Vector3(0, 2.0, 0), brain.radar.dish())
	await wait(6.0)
	check("esconder-se nas árvores despista o míssil", c.health > 700.0, "vida=%.0f" % c.health)
	c.collision_mask = Game.LAYER_SIGHT | Game.LAYER_VEHICLE

	# Sem radar, não trava.
	brain.radar.take_damage(9999.0, c.global_position)
	sam.reload_left = 0.0
	fly_at(c, spot, brain.radar.dish())
	brain.set_physics_process(true)
	await wait(5.0)
	check("sem radar os mísseis ficam cegos", brain.lock == 0.0 and get_tree().get_nodes_in_group("missiles").is_empty())
	brain.set_physics_process(false)

	# Rajada antiaérea contra um alvo parado.
	c.health = c.max_health
	var gunner: ArmorAI
	for a in get_tree().get_nodes_in_group("armor"):
		if a is Flak and gunner == null:
			gunner = a.get_children().filter(func(n: Node) -> bool: return n is ArmorAI)[0]
	fly_at(c, vantage(gunner.armor.global_position + Vector3(0, 1.4, 0), 65, 26, gunner.armor), gunner.armor.global_position)
	gunner.set_physics_process(true)
	await wait(2.6)
	await shot("66_antiaereo")
	# A mira é sorteada a cada rajada: algumas passam longe, então espera várias.
	t = 2.6
	while c.health >= c.max_health - 40.0 and t < 30.0:
		await wait(0.2)
		t += 0.2
	check("antiaéreo acerta alvo parado", c.health < c.max_health - 40.0, "vida=%.0f em %.1f s" % [c.health, t])

	# Abatido com o jogador dentro: cai e é derrota.
	c.take_damage(9999.0, gunner.armor.global_position)
	check("morre com o helicóptero", not player.alive)
	await wait(1.2)
	await shot("67_caindo")
	await get_tree().create_timer(1.5, true).timeout
	check("derrota", main.finished and get_tree().paused)


## Simula o espaço varrido pelas pás durante uma aproximação baixa sobre as copas menores.
func _check_approaches(w: JungleWorld) -> void:
	var disc := CylinderShape3D.new()
	disc.height = 0.5
	disc.radius = 4.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = disc
	query.collision_mask = Game.LAYER_SIGHT
	var space := w.get_world_3d().direct_space_state
	for path: Array in JungleWorld.APPROACHES:
		var a: Vector2 = path[0]
		var b: Vector2 = path[1]
		var samples := ceili(a.distance_to(b) / 2.0)
		var blocked := Vector2.INF
		for i in samples + 1:
			var p := a.lerp(b, float(i) / samples)
			var y := maxf(w.height(p.x, p.y) + 9.0, 12.0)
			query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y, p.y))
			if not space.intersect_shape(query, 1).is_empty():
				blocked = p
				break
		check("espaço para o rotor de %s a %s" % [a, b], blocked == Vector2.INF,
			"bloqueio em %s" % blocked if blocked.is_finite() else "")


func _jungle() -> void:
	freeze(true)
	freeze_armor(true)
	var m: JungleMission = main.mission
	var w: JungleWorld = main.world
	var c := m.chopper
	check("três radares e a equipe", m.radars.size() == 3 and m.team.size() == 4 and main.enemies.size() == 20)
	var clear := INF
	for s in JungleWorld.SITES:
		clear = minf(clear, absf(s.center.x - w.river_x(s.center.y)))
	check("locais longe do rio", clear > 40.0, "%.0f m" % clear)
	_check_approaches(w)
	player.enter(c)
	await wait(0.2)
	var labels := {}
	for mark in main.hud.markers:
		labels[mark.text] = true
	check("radares identificados pelo local", JungleWorld.SITES.all(func(site: Dictionary) -> bool: return labels.has(site.label)))
	for r in m.radars.duplicate():
		r.take_damage(9999.0, player.global_position)
	check("hora do resgate", m.step == JungleMission.Step.PICKUP)
	fly_at(c, m.pickup(22), m.pickup(22) + Vector3(0, -4, -20))
	await calm_wait(0.5)
	# A equipe cercada revida na hora e pode já ter abatido alguém: conte também os mortos.
	check("emboscada começa", main.enemies.size() + main._kills == 24, "%d vivos e %d abatidos" % [main.enemies.size(), main._kills])
	await shot("68_resgate_do_alto")
	press("crouch")
	await calm_wait(4.0)
	release("crouch")
	check("pousado junto da equipe", c.landed)
	player.yaw = wrapf(c.rotation.y + 1.2, -PI, PI)
	await calm_wait(0.3)
	await shot("69_equipe_embarcando")
	check("embarcam um de cada vez", m.aboard < 4, "%d a bordo" % m.aboard)
	await calm_wait(8.0)
	check("equipe a bordo", m.aboard == 4 and m.step == JungleMission.Step.RETURN, str(m.aboard))
	check("equipe sentada nas portas", c._airframe.passengers.size() == 4
		and c._airframe.passengers.values().all(func(b: SoldierBody) -> bool: return b.is_visible_in_tree()))
	if DisplayServer.get_name() != "headless":
		var over := Camera3D.new()
		main.add_child(over)
		over.make_current()
		for s: float in [-1.0, 1.0]:
			over.look_at_from_position(c.to_global(Vector3(s * 5.0, 2.4, -3.0)), c.to_global(Vector3(0, 1.5, 0.2)))
			await calm_wait(0.2)
			await shot("69_equipe_a_bordo_%s" % ("esquerda" if s < 0.0 else "direita"))
		player.camera.make_current()
		over.queue_free()
	press("jump")
	await calm_wait(3.0)
	release("jump")
	for i in 35:
		await calm_wait(0.1)
		freeze_armor(true)
	check("interceptador a caminho", m.interceptor != null and m.interceptor.alive)
	fly_at(m.interceptor, c.global_position + Vector3(6, 3, -38), c.global_position + Vector3(20, 0, 10))
	fly_at(c, c.global_position, m.interceptor.global_position)
	await calm_wait(0.3)
	await shot("70_helicoptero_inimigo")
	m.interceptor.take_damage(9999.0, c.global_position)
	await calm_wait(1.0)
	await shot("71_inimigo_abatido")
	fly_at(c, m.pad(12), m.pad(12) + Vector3(0, 0, -20))
	press("crouch")
	for i in 60:
		if m.step == JungleMission.Step.DONE:
			break
		await calm_wait(0.1)
	release("crouch")
	check("pousou na base", m.step == JungleMission.Step.DONE)
	var clock: float = main._time
	var most := 0
	var ended := 0.0
	var pics := DisplayServer.get_name() != "headless"
	var tall := Camera3D.new()
	if pics:
		main.add_child(tall)
		tall.look_at_from_position(m.pad(11) + Vector3(13, 0, -13), m.pad(0) + Vector3(-2, 0, 5))
		tall.make_current()
	press("jump")
	while not main.finished and ended < 12.0:
		await calm_wait(0.1)
		ended += 0.1
		most = maxi(most, m._running)
		if pics and int(round(ended * 10)) % 10 == 0:
			await shot("71_desembarque_%d" % int(round(ended)))
	release("jump")
	tall.queue_free()
	player.camera.make_current()
	check("equipe desce e chega às barracas", most >= 2 and m._running == 0 and not c.has_passengers(),
		"%d correndo juntos, fim em %.1f s" % [most, ended])
	check("não decola com a equipe descendo", c.landed)
	check("o desembarque não conta no tempo", absf(main._time - clock) < 0.1)
	await get_tree().create_timer(1.2, true).timeout
	check("vitória", main.finished and get_tree().paused)
	await shot("72_vitoria_selva")

	# Perder o helicóptero vazio com a equipe a bordo também é derrota.
	await _load_main()
	m = main.mission
	freeze(true)
	freeze_armor(true)
	m.aboard = 2
	m.chopper.take_damage(9999.0, Vector3.ZERO)
	await get_tree().create_timer(2.6, true).timeout
	check("equipe perdida é derrota", main.finished and player.alive)
	await shot("73_equipe_perdida")
	main.hud.show_briefing(2)
	await get_tree().create_timer(0.2, true).timeout
	await shot("74_instrucoes_selva")


## Coloca o jato voando num ponto, virado para um alvo.
func jet_at(j: Jet, pos: Vector3, target: Vector3) -> void:
	var to := target - pos
	j.global_position = pos
	j.rotation = Vector3(atan2(to.y, Vector2(to.x, to.z).length()), atan2(-to.x, -to.z), 0)
	j.airborne()
	j._rate = Vector2.ZERO
	j.reset_physics_interpolation()
	if j.driver:
		player.yaw = j.rotation.y
		player.pitch = j.rotation.x


## Acompanha um alvo com o olhar por um tempo.
func track(target: Armor, t: float) -> void:
	while t > 0.0 and is_instance_valid(target) and target.alive:
		aim_from_hatch(target.center())
		await get_tree().physics_frame
		t -= get_physics_process_delta_time()


func _sea_views() -> void:
	var w: SeaWorld = main.world
	freeze_armor(true)
	await wait(0.4)
	await shot("80_conves")
	var over := Camera3D.new()
	main.add_child(over)
	over.far = 7000.0
	over.make_current()
	var views := {
		"81_porta_avioes": [Vector3(150, 75, 190), Vector3(0, 10, 0)],
		"82_porta_avioes_proa": [Vector3(-85, 28, -215), Vector3(0, 12, -40)],
		"83_mar_do_alto": [Vector3(200, 330, 900), Vector3(0, 0, -700)],
		"84_ilha": [Vector3(-420, 45, -260), Vector3(-720, 45, -480)],
		"85_navio": [Vector3(SeaWorld.SHIP.x + 75, 26, SeaWorld.SHIP.y + 70), Vector3(SeaWorld.SHIP.x, 8, SeaWorld.SHIP.y)],
		"86_caca": [main.mission.jet.center() + Vector3(-9, 4, -13), main.mission.jet.center()],
		"87_caca_tras": [main.mission.jet.center() + Vector3(8, 5, 14), main.mission.jet.center()],
	}
	for file: String in views:
		over.look_at_from_position(views[file][0], views[file][1])
		await wait(0.3)
		await shot(file)
	var m: SeaMission = main.mission
	m._spawn(JetAI.Job.BOMB, Vector3(0, 200, 700))
	m._spawn(JetAI.Job.HUNT, Vector3(40, 205, 700))
	freeze_armor(true)
	for r in m.raiders:
		r.set_physics_process(false)
	await wait(0.3)
	over.look_at_from_position(Vector3(-22, 212, 728), Vector3(12, 201, 700))
	await wait(0.3)
	await shot("88_inimigos")
	player.camera.make_current()
	over.queue_free()


func _jet() -> void:
	freeze_armor(true)
	var w: SeaWorld = main.world
	var m: SeaMission = main.mission
	var j := m.jet
	m._wave = 9 # sem ondas de ataque
	await wait(0.3)
	check("jogador nasce no convés", player.is_on_floor() and absf(player.global_position.y - Carrier.DECK) < 0.3, "y=%.2f" % player.global_position.y)
	place(j.global_position + Vector3(4.0, 0.2, 0), j.center())
	await wait(0.3)
	check("aviso para entrar", player.prompt.contains("caça"), player.prompt)
	# A borda do convés segura quem anda a pé.
	place(Vector3(-15, Carrier.DECK + 0.2, 40), Vector3(-60, Carrier.DECK, 40))
	press("move_forward")
	await wait(2.0)
	release("move_forward")
	check("não cai do convés", player.global_position.x > -20.5 and player.is_on_floor(), "x=%.1f" % player.global_position.x)
	place(j.global_position + Vector3(4.0, 0.2, 0), j.center())
	await wait(0.2)
	await tap("interact")
	await wait(0.4)
	check("jogador no caça", player.vehicle == j and m.step == SeaMission.Step.TAKEOFF)
	check("aviso para decolar", player.prompt.contains("decolar"), player.prompt)
	await shot("90_cabine_no_conves")
	await tap("interact")
	await wait(0.3)
	check("sai no convés antes de decolar", player.vehicle == null and player.is_on_floor() and player.global_position.y > Carrier.DECK - 0.2)
	player.enter(j)
	await wait(0.2)

	press("move_forward")
	await wait(1.2)
	await shot("91_catapulta")
	var t := 1.2
	var lowest := INF
	while j.phase == Jet.Phase.LAUNCH and t < 6.0:
		await wait(0.05)
		t += 0.05
	check("decola", j.phase == Jet.Phase.FLYING and j.speed > 80.0, "%.0f m/s em %.1f s" % [j.speed, t])
	for i in 20:
		await wait(0.1)
		lowest = minf(lowest, j.global_position.y)
	check("não afunda ao sair do convés", lowest > 8.0, "mínimo de %.1f m" % lowest)
	check("missão avança ao decolar", m.step == SeaMission.Step.RAID)
	await tap("interact")
	check("no ar não sai", player.vehicle == j)
	await wait(2.0)
	check("acelera", j.speed > Jet.FAST - 3.0, "%.0f m/s" % j.speed)
	release("move_forward")
	press("move_back")
	await wait(3.5)
	check("freia", j.speed < Jet.SLOW + 3.0, "%.0f m/s" % j.speed)
	release("move_back")

	# Segue o olhar
	jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
	player.yaw = 1.5
	player.pitch = 0.3
	await wait(0.9)
	await shot("92_cabine_curva")
	press("camera")
	await wait(0.1)
	release("camera")
	await wait(0.2)
	await shot("93_curva_externa")
	await wait(1.6)
	check("nariz alcança o olhar", absf(angle_difference(j.rotation.y, 1.5)) < 0.05 and absf(j.rotation.x - 0.3) < 0.05,
		"%.2f / %.2f" % [j.rotation.y, j.rotation.x])
	press("camera")
	await wait(0.1)
	release("camera")
	press("move_right")
	jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
	await wait(1.0)
	release("move_right")
	check("escorrega para o lado", j.global_position.x > 20.0 and absf(j.rotation.y) < 0.05, "%.0f m" % j.global_position.x)

	# Curva fechada com o impulso
	var turned: Array[float] = []
	for hard: bool in [false, true]:
		jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
		j.surge = 1.0
		if hard:
			press("sprint")
		player.yaw = 2.8
		await wait(1.6)
		turned.append(absf(j.rotation.y))
		if hard:
			await shot("impulso_caca")
		release("sprint")
	check("impulso fecha a curva", turned[1] > turned[0] * 1.25, str(turned))

	# Limites
	jet_at(j, Vector3(0, 500, 1200), Vector3(0, 900, 800))
	player.pitch = 1.2
	await wait(8.0)
	check("teto de voo", j.global_position.y < Jet.CEILING + 40.0, "%.0f m" % j.global_position.y)
	jet_at(j, Vector3(1800, 200, 0), Vector3(3000, 200, 0))
	await wait(1.6)
	check("aviso de fora da área", j.returning and player.prompt.contains("Fora"), player.prompt)
	await wait(9.0)
	check("volta sozinho para a área", not j.returning and Vector2(j.global_position.x, j.global_position.z).length() < w.limit,
		"%.0f m do centro" % Vector2(j.global_position.x, j.global_position.z).length())


## O piloto automático evita o mar, as ilhas e os navios, sem impedir uma batida de verdade.
func _jet_safety() -> void:
	freeze_armor(true)
	var w: SeaWorld = main.world
	var m: SeaMission = main.mission
	var j := m.jet
	m._wave = 9 # sem ondas de ataque
	player.enter(j)
	var lowest := INF
	for path: Array in [[Vector3(0, 400, 1200), Vector3(0, 0, 900)], [Vector3(200, 60, 1500), Vector3(200, -200, 1200)]]:
		jet_at(j, path[0], path[1])
		press("move_forward")
		for i in 60:
			await wait(0.1)
			lowest = minf(lowest, j.global_position.y)
			player.pitch = -1.2
		release("move_forward")
	check("mergulho não bate no mar", lowest > 1.0 and j.alive and j.health == j.max_health, "mínimo de %.1f m" % lowest)
	var worst := INF
	for i in SeaWorld.ISLANDS:
		var c := Vector3(i.center.x, 0, i.center.y)
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-0.7, 0, -0.7)]:
			j.health = j.max_health
			jet_at(j, c + side * 650.0 + Vector3(0, 30, 0), c + Vector3(0, 30, 0))
			for k in 75:
				await wait(0.1)
				worst = minf(worst, j.global_position.y - w.height(j.global_position.x, j.global_position.z))
			check("passa por cima da ilha", j.alive and j.health == j.max_health, "ilha %s, vida=%.0f" % [i.center, j.health])
	check("folga sobre as ilhas", worst > 1.0, "%.1f m" % worst)
	for spot: Vector3 in [m.ship.global_position, Vector3(24, 0, 10)]:
		for side: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0.7, 0, -0.7)]:
			j.health = j.max_health
			jet_at(j, spot + side * 500.0 + Vector3(0, 35, 0), spot + Vector3(0, 8, 0))
			await wait(6.0)
			check("não bate no navio", j.health == j.max_health, "vida=%.0f" % j.health)

	# Batida de verdade, sem o piloto automático.
	j.health = j.max_health
	var wall := Kit.body(w, Vector3(0, 300, 900))
	Kit.solid_box(wall, Vector3(300, 300, 4), Vector3.ZERO, World.METAL)
	jet_at(j, Vector3(0, 300, 1200), Vector3(0, 300, 900))
	await wait(3.0)
	check("bater de frente destrói o caça", not j.alive and not player.alive)
	await get_tree().create_timer(2.5, true).timeout
	check("derrota", main.finished and get_tree().paused)


func _dogfight() -> void:
	var m: SeaMission = main.mission
	var j := m.jet
	freeze_armor(true)
	player.enter(j)
	jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
	m.step = SeaMission.Step.DONE # sem ondas: os alvos são postos à mão
	await wait(0.2)
	m._spawn(JetAI.Job.HUNT, Vector3(30, 255, 760))
	var foe := m.raiders[0]
	freeze_armor(true)
	foe.rotation.y = 0.0
	foe.airborne()
	await track(foe, 0.3)
	check("escolhe o alvo", j.lock_target == foe and j.lock < 1.0, "%.2f" % j.lock)
	await shot("94_travando")
	await track(foe, 0.9)
	check("trava o míssil", j.lock >= 1.0)
	await shot("95_travado")
	await tap("aim")
	check("dispara o míssil", j.missiles == 3 and get_tree().get_nodes_in_group("missiles").size() == 1)
	await track(foe, 0.5)
	await shot("96_missil_no_ar")
	await track(foe, 4.0)
	check("míssil derruba o caça inimigo", not is_instance_valid(foe) or not foe.alive)
	await wait(0.3)
	await shot("97_abatido")
	await wait(6.5)
	check("mísseis recarregam", j.missiles == Jet.MISSILES)

	# Canhão num bombardeiro
	jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
	m._spawn(JetAI.Job.BOMB, Vector3(10, 262, 850))
	var bomber := m.raiders[0]
	freeze_armor(true)
	bomber.rotation.y = 0.0
	bomber.airborne()
	await track(bomber, 0.6)
	press("fire")
	await track(bomber, 0.6)
	await shot("98_canhao")
	await track(bomber, 3.0)
	release("fire")
	check("canhão derruba o bombardeiro", not is_instance_valid(bomber) or not bomber.alive, "vida=%.0f" % (bomber.health if is_instance_valid(bomber) else 0.0))

	# Iscas do inimigo enganam o míssil
	jet_at(j, Vector3(0, 250, 1200), Vector3(0, 250, 0))
	m._spawn(JetAI.Job.HUNT, Vector3(0, 250, 700))
	foe = m.raiders[-1]
	freeze_armor(true)
	foe.rotation.y = 0.0
	foe.airborne()
	await track(foe, 1.3)
	await tap("aim")
	await track(foe, 0.7)
	foe.drop_flares()
	await wait(4.0)
	check("iscas do inimigo enganam o míssil", is_instance_valid(foe) and foe.health == foe.max_health)

	# Míssil inimigo: voando reto acerta; com iscas ou curva fechada, erra.
	j.health = j.max_health
	for way: String in ["reto", "iscas", "curva"]:
		j.health = j.max_health
		j.flares_left = 0.0
		jet_at(j, Vector3(0, 250, 1000), Vector3(0, 250, 0))
		jet_at(foe, Vector3(0, 250, 1550), Vector3(0, 250, 0))
		foe.launch_missile(j)
		await wait(0.7)
		check("aviso de míssil (%s)" % way, j.threat == Aircraft.Threat.MISSILE)
		if way == "reto":
			await shot("99_alerta_de_missil")
		if way == "iscas":
			await tap("grenade")
		for i in 60:
			if way == "curva":
				# Vira de lado quando ele chega perto.
				var near := false
				for x: Missile in get_tree().get_nodes_in_group("missiles"):
					near = near or x.global_position.distance_to(j.center()) < 260.0
				if near:
					player.yaw = wrapf(j.rotation.y + 1.4, -PI, PI)
			await wait(0.1)
		check("míssil inimigo (%s)" % way, (j.health < j.max_health) == (way == "reto") and j.alive, "vida=%.0f" % j.health)
		foe.missiles = 4

	# O piloto inimigo persegue, atira e trava mísseis.
	foe.max_health = 9999.0
	foe.health = 9999.0
	j.health = 9999.0
	j.max_health = 9999.0
	jet_at(j, Vector3(0, 250, 1000), Vector3(0, 250, 0))
	jet_at(foe, Vector3(0, 250, 1500), Vector3(0, 250, 0))
	freeze_armor(false)
	var hits := [0, 0]
	j.damaged.connect(func(_from: Vector3) -> void: hits[1 if j.last_damage > 50.0 else 0] += 1)
	var locked := false
	var closest := INF
	for i in 450:
		await wait(0.1)
		player.yaw = wrapf(player.yaw + 0.035 * sin(i * 0.05), -PI, PI)
		player.pitch = 0.0
		locked = locked or j.threat == Aircraft.Threat.LOCK
		closest = minf(closest, foe.global_position.distance_to(j.global_position))
	check("piloto inimigo acerta tiros", hits[0] > 3, "%d tiros e %d mísseis em 45 s" % hits)
	check("piloto inimigo trava mísseis", locked)
	check("não fica colado no jogador", closest < 400.0, "mínimo de %.0f m" % closest)

	# Abatido, cai no mar.
	j.health = 1.0
	j.take_damage(50.0, foe.global_position)
	check("morre com o caça", not player.alive)
	await wait(0.9)
	await shot("100_caindo")


func _sea() -> void:
	var m: SeaMission = main.mission
	var w: SeaWorld = main.world
	var j := m.jet
	freeze_armor(true)
	check("navio com radar, canhões e mísseis", m.ship.parts.size() == 4)
	var close := INF
	for i in SeaWorld.ISLANDS:
		close = minf(close, minf(i.center.length(), i.center.distance_to(SeaWorld.SHIP)) - i.radius)
	check("ilhas longe dos navios", close > 150.0, "%.0f m" % close)
	player.enter(j)
	jet_at(j, Vector3(0, 200, 300), Vector3(0, 200, -900))
	await wait(4.8)
	check("primeira onda", m.raiders.size() == 3, str(m.raiders.size()))
	check("só o caça do jogador monta a cabine", j._cockpit != null and j._cockpit.is_inside_tree()
		and m.raiders.all(func(r: Jet) -> bool: return r._cockpit == null))
	# Ninguém defende: o bombardeiro chega, dispara e fere o navio.
	for r in m.raiders:
		if not r.heavy:
			r.set_physics_process(false)
	var t := 0.0
	while m.carrier.health == m.carrier.max_health and t < 40.0:
		jet_at(j, Vector3(-600, 200, 900), Vector3(-600, 200, 0))
		await wait(0.2)
		t += 0.2
	check("há tempo de interceptar os bombardeiros", t > 12.0 and t < 35.0, "primeiro impacto em %.0f s" % t)
	aim_from_hatch(m.carrier.center())
	await shot("101_porta_avioes_atingido")
	for r in m.raiders.duplicate():
		r.take_damage(9999.0, j.global_position)
	for i in range(1, SeaMission.WAVES.size()):
		check("intervalo entre ondas", m.raiders.is_empty() and m.step == SeaMission.Step.RAID)
		await wait(6.5)
		var wave := SeaMission.WAVES[i]
		check("onda %d" % (i + 1), m.raiders.size() == wave.bombers + wave.fighters, str(m.raiders.size()))
		freeze_armor(true)
		for r in m.raiders.duplicate():
			r.take_damage(9999.0, j.global_position)
	check("hora do navio", m.step == SeaMission.Step.SHIP)
	var ship := m.ship.global_position
	jet_at(j, ship + Vector3(150, 90, 520), ship)
	freeze_armor(false)
	await track(m.ship, 0.9)
	await shot("102_navio_inimigo")
	freeze_armor(true)
	check("trava em peças do navio", j.lock_target != null and j.lock_target.global_position.distance_to(ship) < 60.0)
	m.ship.take_damage(99999.0, j.global_position)
	check("peças afundam com o navio", m.ship.parts.filter(func(p: Armor) -> bool: return p.alive).is_empty())
	check("hora de pousar", m.step == SeaMission.Step.LAND and j.runway != null)
	jet_at(j, ship + Vector3(150, 90, 420), ship)
	await wait(1.2)
	await shot("103_navio_afundando")

	# Pouso, de vários pontos da rampa
	for from: Array in [[m.approach(), 0.0], [m.approach() + Vector3(-260, 60, 200), -0.5], [m.approach() + Vector3(150, -50, -300), 0.4]]:
		m.step = SeaMission.Step.TAKEOFF
		j.health = j.max_health
		jet_at(j, from[0], from[0] + Vector3(0, 0, -100).rotated(Vector3.UP, from[1]))
		await wait(0.2)
		check("aviso de pouso", player.prompt.contains("pousar"), player.prompt)
		press("move_back")
		await wait(3.5)
		release("move_back")
		if from[1] == 0.0:
			await shot("104_pousando")
		t = 3.5
		while j.phase != Jet.Phase.PARKED and t < 30.0:
			await wait(0.1)
			t += 0.1
		check("pousa no convés", j.phase == Jet.Phase.PARKED and absf(j.global_position.y - Carrier.DECK) < 0.3 \
			and absf(j.global_position.x - Carrier.TOUCHDOWN.x) < 1.5 and j.health == j.max_health and Carrier.deck_at(j.global_position.x, j.global_position.z),
			"%s em %.1f s" % [j.global_position.round(), t])
	m.step = SeaMission.Step.LAND
	await wait(0.3)
	check("missão termina no convés", m.step == SeaMission.Step.DONE)
	await shot("105_pousado")
	await wait(2.0)
	await get_tree().create_timer(1.2, true).timeout
	check("vitória", main.finished and get_tree().paused)
	await shot("106_vitoria_mar")
	main.hud.show_briefing(3)
	await get_tree().create_timer(0.2, true).timeout
	await shot("107_instrucoes_mar")
	main.hud.show_title()
	await get_tree().create_timer(0.2, true).timeout
	await shot("108_lista_de_missoes")

	# Perder o porta-aviões é derrota, mesmo com o jogador vivo.
	await _load_main()
	m = main.mission
	freeze_armor(true)
	player.enter(m.jet)
	jet_at(m.jet, Vector3(-300, 160, 420), Vector3(0, 10, 0))
	m.carrier.take_damage(9999.0, Vector3.ZERO)
	await wait(1.6)
	await shot("109_porta_avioes_perdido")
	await get_tree().create_timer(3.6, true).timeout
	check("porta-aviões perdido é derrota", main.finished and player.alive)


## O contador de FPS liga pela tecla e pelo menu, e a escolha fica gravada.
## Abre uma aba das opções por cima da pausa e devolve a chave com aquele nome.
func open_option(page: int, title: String) -> CheckButton:
	main.hud.open_over_menu(OptionsPanel.options(page), main.hud.show_pause)
	for b: CheckButton in main.hud.panel.find_children("*", "CheckButton", true, false):
		if b.text.begins_with(title):
			return b
	return null


func _options() -> void:
	freeze(true)
	var hud: Hud = main.hud
	check("dicas usam as teclas padrão", Settings.hint("{move} {crouch+} {interact}") == "W A S D Ctrl ou C E", Settings.hint("{move} {crouch+} {interact}"))
	check("nenhuma tecla repetida no padrão", _clashes().is_empty(), str(_clashes()))
	var texts := ""
	for m in MissionList.ALL:
		for part: String in ["controls", "hint", "night_hint", "order"]:
			texts += Settings.hint(m.get(part, ""))
	check("nenhuma dica ficou sem traduzir", not "{" in texts and not "—" in texts)

	main._pause()
	var open: Button
	for b: Button in hud.screen.find_children("*", "Button", true, false):
		if b.text == "Opções":
			open = b
	check("pausa tem o botão Opções", open != null)
	open.pressed.emit()
	var panel: OptionsPanel = hud.panel
	check("botão abre as opções", panel != null)
	panel._fill(1)

	# Troca simples: a tecla nova vale, a antiga não.
	panel._wait_key("interact", 0)
	await _press_key(KEY_F)
	check("E vira F", Settings.keys.interact[0] == KEY_F and panel._waiting.is_empty() and panel._slots.interact[0].text == "F")
	check("aviso acompanha a troca", Interactable.new(Vector3.ZERO, 1.0, "abrir").label() == "[F] abrir")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	check("jogo aceita F", key.is_action_pressed("interact"))
	key.physical_keycode = KEY_E
	check("jogo ignora E", not key.is_action_pressed("interact"))

	# Tecla em uso: sai da ação antiga, que fica marcada.
	panel._wait_key("reload", 0)
	await _press_key(KEY_G)
	check("G passa para recarregar", Settings.keys.reload[0] == KEY_G and not Settings.is_bound("grenade") and panel._note.text.contains("Granada"), panel._note.text)
	panel._wait_key("grenade", 0)
	await _click(MOUSE_BUTTON_XBUTTON1)
	check("botão lateral do mouse", Settings.key("grenade") == "Mouse 4", Settings.key("grenade"))
	# Shift corre a pé e pode atirar no tanque: não é conflito.
	panel._wait_key("machine_gun", 1)
	await _press_key(KEY_SHIFT)
	check("teclas de lugares diferentes convivem", KEY_SHIFT in Settings.keys.sprint and KEY_SHIFT in Settings.keys.machine_gun)
	panel._wait_key("weapon_swap", 1)
	await _press_key(KEY_DELETE)
	check("Delete deixa vazio", Settings.keys.weapon_swap == [KEY_Q, 0, 0])
	panel._wait_key("weapon_swap", 1)
	await _click(MOUSE_BUTTON_WHEEL_DOWN)
	check("roda volta nos dois sentidos", InputMap.action_get_events("weapon_swap").size() == 3)
	var fps := Game.show_fps
	panel._wait_key("jump", 0)
	await _press_key(KEY_F3)
	check("tecla fixa é recusada", Settings.keys.jump[0] == KEY_SPACE and not panel._waiting.is_empty() and Game.show_fps == fps)
	await _press_key(KEY_ESCAPE)
	check("Esc cancela sem fechar", hud.panel == panel and panel._waiting.is_empty() and Settings.keys.jump[0] == KEY_SPACE)

	# Gravação em um arquivo à parte.
	var path := "user://opcoes_teste.cfg"
	Settings.volumes[Settings.SPEECH] = 0.3
	Settings.fov = 85.0
	Settings.save_to(path)
	Settings.reset_keys()
	check("restaurar padrão", Settings.keys.interact[0] == KEY_E and Settings.keys.grenade[0] == KEY_G)
	Settings.volumes[Settings.SPEECH] = 1.0
	Settings.fov = Settings.FOV_DEFAULT
	Settings.load_from(path)
	check("opções voltam do arquivo", Settings.keys.interact[0] == KEY_F and Settings.keys.move_left[0] == KEY_A
		and is_equal_approx(Settings.volumes[Settings.SPEECH], 0.3) and Settings.fov == 85.0)
	DirAccess.remove_absolute(path)
	Settings.reset_keys()

	# Vídeo: o jogo parado já mostra a mudança.
	panel._fill(2)
	Settings.set_fov(90.0)
	check("campo de visão muda na pausa", is_equal_approx(player.camera.fov, 90.0), str(player.camera.fov))
	Settings.set_fov(Settings.FOV_DEFAULT)
	Settings.set_quality(0)
	check("qualidade baixa", not main.world._env.ssao_enabled and get_tree().root.msaa_3d == Viewport.MSAA_DISABLED
		and main.world._sun.directional_shadow_max_distance < main.world.shadow_distance)
	Settings.set_quality(2)
	check("qualidade alta", main.world._env.ssao_enabled and get_tree().root.msaa_3d == Viewport.MSAA_4X
		and main.world._sun.directional_shadow_max_distance == main.world.shadow_distance)

	# Som: cada canal com o seu volume, e nada fora deles.
	panel._fill(3)
	Settings.set_volume(Settings.EFFECTS, 0.0)
	check("efeitos mudos, falas não", AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.EFFECTS))
		and not AudioServer.is_bus_mute(AudioServer.get_bus_index(Settings.SPEECH)))
	check("sala segue os efeitos", AudioServer.get_bus_send(AudioServer.get_bus_index(Sfx.ROOM_BUS)) == Settings.EFFECTS)
	Settings.set_volume(Settings.EFFECTS, 1.0)
	for m in range(Game.BASE, MissionList.ALL.size()):
		Game.mission = m
		await _load_main()
		var loose := []
		for kind in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
			loose.append_array(get_tree().root.find_children("*", kind, true, false).filter(func(p: Node) -> bool: return p.bus == &"Master"))
		check("sons nos canais, missão %d" % m, loose.is_empty(), str(loose))
	Game.mission = 0
	await _load_main()
	main._pause()
	main.hud._open_options(main.hud.show_pause)
	await _press_key(KEY_ESCAPE)
	check("Esc fecha as opções e volta à pausa", main.hud.panel == null and main.hud._menu.visible and get_tree().paused)


## Teclas usadas por duas ações que valem no mesmo lugar.
func _clashes() -> Array:
	var out := []
	for a: String in Settings.ACTIONS:
		for b: String in Settings.ACTIONS:
			if a < b and Settings.ACTIONS[a].where & Settings.ACTIONS[b].where:
				for code: int in Settings.keys[a]:
					if code != 0 and code in Settings.keys[b]:
						out.append([a, b])
	return out


func _click(button: MouseButton) -> void:
	for on: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = on
		Input.parse_input_event(event)
		await wait(0.08)


## Só com vídeo: fotografa as opções e mede cada qualidade no mesmo ponto do mapa.
func _options_views() -> void:
	freeze(true)
	main._pause()
	await _snap("opcoes_pausa")
	for page in OptionsPanel.PAGES.size():
		main.hud.open_over_menu(OptionsPanel.options(page), main.hud.show_pause)
		if page == 1:
			Settings.set_key("reload", 0, KEY_G)
			main.hud.panel._show_keys()
			main.hud.panel._wait_key("jump", 0)
		await _snap("opcoes_%d" % page)
		main.hud.panel._waiting = []
		Settings.reset_keys()
	main.hud.show_title()
	await _snap("opcoes_inicio")
	main._resume()
	for wide: float in [60.0, 75.0, 90.0]:
		Settings.set_fov(wide)
		await wait(0.3)
		await shot("opcoes_fov_%d" % wide)
		press("aim")
		await wait(0.6)
		await shot("opcoes_fov_%d_mira" % wide)
		release("aim")
		await wait(0.4)
	Settings.set_fov(Settings.FOV_DEFAULT)
	var view := get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for setup: Array in [[2, 1.0], [1, 1.0], [0, 1.0], [0, 0.7]]:
		Settings.set_quality(setup[0])
		Settings.set_render_scale(setup[1])
		await wait(1.0)
		var times := []
		for i in 90:
			await get_tree().process_frame
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		times.sort()
		print("qualidade %s, resolução %d%%: %.2f ms de GPU" % [Settings.QUALITY[setup[0]].title, setup[1] * 100, times[45]])
		await shot("opcoes_qualidade_%d_%d" % [setup[0], setup[1] * 100])
	Settings.set_render_scale(1.0)
	Settings.set_quality(2)
	for m in [2, 3]:
		Game.mission = m
		await _load_main()
		freeze_armor(true)
		player.enter(main.mission.jet if m == 3 else main.mission.chopper)
		Settings.set_fov(90.0)
		await wait(0.6)
		await shot("opcoes_cabine_%d" % m)
		Settings.set_fov(Settings.FOV_DEFAULT)


func _fps() -> void:
	var before := Game.show_fps
	Game.set_show_fps(false)
	var label: Label = main.hud._fps
	check("FPS começa escondido", not label.visible)
	press("show_fps")
	await wait(1.2)
	release("show_fps")
	check("tecla mostra o FPS", label.visible and label.text.ends_with(" FPS") and label.text.to_int() > 0, label.text)
	await shot("110_fps_jogo")
	var cfg := ConfigFile.new()
	cfg.load(Game.CONFIG_PATH)
	check("escolha gravada", cfg.get_value("video", "mostrar_fps", false))
	main._pause()
	await wait(0.2)
	var option := open_option(2, "Mostrar FPS")
	check("menu mostra a opção ligada", option.button_pressed and label.is_visible_in_tree())
	await shot("111_fps_pausa")
	press("show_fps")
	await wait(0.1)
	release("show_fps")
	check("tecla atualiza o menu", not option.button_pressed and not label.visible)
	option.button_pressed = true
	check("menu liga o FPS", Game.show_fps and label.visible)
	main.hud.show_title()
	await wait(0.2)
	await shot("112_fps_lista")
	Game.set_show_fps(before)


## Reinicia pelo mesmo caminho do botão "Jogar de novo".
func _restart() -> void:
	main.queue_free()
	main = null
	var tree := get_tree()
	# Sem isto, a troca de cena apagaria o próprio teste.
	tree.current_scene = null
	Game.briefing_seen = true
	tree.change_scene_to_file("res://scenes/main.tscn")
	await wait(0.5)
	var first := tree.current_scene
	while not first.ready_to_play:
		await tree.process_frame
	first._equip(2)
	first.player.take_damage(500.0, Vector3.ZERO)
	await wait(2.4)
	check("derrota antes de reiniciar", first.finished and tree.paused)
	first._restart()
	await wait(0.5)
	var second := tree.current_scene
	while not second.ready_to_play:
		await tree.process_frame
	await wait(0.5)
	check("reinicia do zero", not tree.paused and not second.finished and second.player.health == 100.0 and second.enemies.size() == second.world.enemy_spawns.size())
	check("mantém a arma escolhida", second.player.weapon.gun.scoped)
	second._to_briefing()
	await wait(0.5)
	while not tree.current_scene.ready_to_play:
		await tree.process_frame
	check("trocar de arma volta às instruções da mesma missão", Game.mission == 0 and not Game.show_title and not Game.briefing_seen)
	# Da missão à base, da tela inicial ao convés, e da base a uma missão só noturna e de volta.
	for turn in 2:
		tree.current_scene._to_base()
		await wait(0.5)
		while not tree.current_scene.ready_to_play:
			await tree.process_frame
		var base := tree.current_scene
		check("volta à base de dia", Game.at_base() and not Game.night and base.mission is BaseMission and not tree.paused)
		tree.paused = true
		base.hud.show_title()
		base.mission.title_view()
		check("tela inicial mostra o navio", not base.player.camera.is_current())
		base.hud.screen.base.pressed.emit()
		check("entra no porta-aviões", not tree.paused and base.player.camera.is_current() and not base.hud._menu.visible)
		if turn == 0:
			base.mission.open_map()
			base.hud.panel.mission_chosen.emit(4, true)
			base.hud.panel.confirmed.emit()
			check("Sombra parte da pista", base.mission.plan.route == Game.Plan.Route.RUNWAY)
			base.mission._boarding.used.emit()
			await wait(0.15)
			await tap("jump")
			await wait(0.5)
			while not tree.current_scene.ready_to_play:
				await tree.process_frame
			check("parte da base para a Operação Sombra", Game.mission == 4 and Game.night and tree.current_scene.world is ShadowWorld)
	# Escolher outra missão no menu troca o mapa; voltar traz o deserto.
	var worlds := [DesertWorld, PlainsWorld, JungleWorld, SeaWorld, ShadowWorld]
	for index: int in [4, 3, 2, 1, 0]:
		tree.current_scene._choose(index)
		await wait(0.5)
		var chosen := tree.current_scene
		while not chosen.ready_to_play:
			await tree.process_frame
		check("menu abre a missão %d" % index, Game.mission == index and is_instance_of(chosen.world, worlds[index]))

	# Mesma missão, períodos diferentes. Passe pelos botões reais e reinicie à noite.
	for night: bool in [true, false]:
		var hud: Hud = tree.current_scene.hud
		hud.show_title()
		await tree.process_frame
		var button: Button = hud.screen.starts[0][night]
		button.pressed.emit()
		await tree.scene_changed
		while not tree.current_scene.ready_to_play:
			await tree.process_frame
		check("troca o período no deserto", Game.night == night and Game.mission == 0 and
			tree.current_scene.world.weather.is_empty() == (not night))
		if night:
			await tap("night_vision")
			check("visor antes de reiniciar", tree.current_scene.hud._visor.visible)
			tree.current_scene._restart()
			await tree.scene_changed
			while not tree.current_scene.ready_to_play:
				await tree.process_frame
			check("reinício mantém a noite e desliga o visor", Game.night and not tree.current_scene.hud._visor.visible)


## Amostra pontos específicos de cada gesto sem depender da taxa de quadros.
func _hands() -> void:
	freeze(true)
	place(main.world.ground(0, 14, 0.1), Vector3(0, 1.5, -20))
	await wait(0.35)
	var w := player.weapon
	w.set_process(false)
	for i in 6:
		w.equip(i if i < 5 else 0)
		if i == 5:
			w.select(1)
			w._update_hands(Weapon.SWAP_TIME)
		var g := w.gun
		w._animate(0.2, 0.0)
		await shot("grip%d" % i)
		w.aim_amount = 1.0
		w._animate(0.2, 0.0)
		await wait(0.06)
		await shot("sights%d" % i)
		w.aim_amount = 0.0
		await wait(0.06)
		g.ammo -= 1
		w._cooldown = g.interval * (0.49 if g.slide_travel > 0 else 0.95)
		w._kick = 0.0 if g.slide_travel > 0 else 1.0
		w._animate(0.2, 0.0)
		await shot("cycle%d" % i)
		if g.rocket:
			check("tubo vazio depois do disparo", not g.mag.visible)
		if g.kind == Gun.Kind.PISTOL:
			check("ferrolho da pistola recua", g.slide.position.z > 0.03)
		if g.slide_travel > 0:
			check("ciclo de " + g.title, g.slide.position.z > 0.05)
			if g.shell_by_shell:
				check("mão acompanha a telha", is_equal_approx(g.left.position.z - g.left.rest.origin.z, g.slide.position.z))
			else:
				check("mão direita no ferrolho", g.right.position.y > 0.02)
		w._cooldown = 0
		w._kick = 0
		w.reloading = true
		for step in [17, 32, 44, 53, 65, 83]:
			w._reload_t = g.reload_time * step / 100.0
			w._animate(0.2, 0.0)
			if step == 32 and not g.rocket and not g.shell_by_shell:
				check("retira carregador de " + g.title, g.mag.position.y < -0.12 and g.left.position.y < -0.18)
			if step == 53:
				check("mão manipula " + g.title, g.left.position.distance_to(g.left.rest.origin) > 0.05)
				if g.kind == Gun.Kind.MACHINE_GUN:
					check("tampa aberta", g.cover.rotation.x < -0.9)
				if g.rocket or g.shell_by_shell:
					check("munição em mãos", g.mag.visible)
			await shot("load%d_%d" % [i, step])
		w.reloading = false
		w._animate(0.2, 0.0)
		check("retoma a empunhadura de " + g.title, g.left.transform.is_equal_approx(g.left.rest)
			and g.right.transform.is_equal_approx(g.right.rest) and g.mag.position.is_zero_approx())
	w.set_process(true)
	w.gun.ammo = 1
	await tap("fire")
	await wait(0.2)
	check("pistola vazia trava aberta", w.gun.slide.position.z > 0.03)
	await tap("reload")
	await wait(0.5)
	await tap("grenade")
	await wait(0.04)
	check("granada cancela recarga", not w.reloading and w.ammo == 0 and w.gun.held_grenade.visible)
	await shot("throw_hand")
	await wait(0.2)
	check("granada saiu da mão", not w.gun.held_grenade.visible and w.grenades == 2)
	await wait(0.3)
	await tap("reload")
	await wait(1.55)
	check("pistola fecha com munição", w.ammo == 12 and w.gun.slide.position.is_zero_approx())
	w.select(0)
	await wait(0.11)
	w.stow()
	w.draw()
	await wait(0.5)
	check("troca cancelada não reaparece", w.gun == w.guns[1] and w.hands_free() and w.gun.visible)
	w.equip(1)
	await tap("fire")
	await tap("reload")
	await wait(0.26)
	check("termina de puxar a telha antes de recarregar", not w.reloading and w.gun.slide.position.z > 0.05)
	await wait(0.47)
	check("lembra do R durante o ciclo", w.reloading and w.ammo == 6)
	await tap("weapon_2")
	await wait(0.5)
	check("troca interrompe sem gastar cartucho", w.gun == w.guns[1] and w.guns[0].ammo == 6 and w.guns[0].reserve == 35)


## Direção dos veículos de rodas e as armas novas do tanque.
func _handling() -> void:
	freeze(true)
	freeze_armor(true)
	var w: PlainsWorld = main.world
	var m: PlainsMission = main.mission
	main.squad.holding = true
	var fleet := {}
	for v in get_tree().get_nodes_in_group("armor"):
		if v is PatrolVehicle:
			fleet[v.kind] = v
	var pad := _open_ground(w)
	for kind: int in [PatrolVehicle.Kind.JEEP, PatrolVehicle.Kind.TRUCK, PatrolVehicle.Kind.APC, PatrolVehicle.Kind.BIKE]:
		var v: PatrolVehicle = fleet[kind]
		var label: String = PatrolVehicle.LABELS[kind]
		player.enter(v)
		_reset_car(v, pad, 0.0)
		press("move_left")
		await wait(1.0)
		check(label + " não gira parado", absf(v.rotation.y) < 0.01, "%.2f rad" % v.rotation.y)
		press("move_forward")
		await wait(1.4)
		# Depois de um salto, os pneus levam um instante para segurar.
		var normal := INF
		for i in 5:
			await wait(0.05)
			normal = minf(normal, absf(v._slip))
		check(label + " vira andando", v.rotation.y > 0.35, "%.2f rad" % v.rotation.y)
		check(label + " segura na curva", normal < 1.0, "%.1f m/s de lado" % normal)
		check(label + " olhar acompanha a curva", absf(angle_difference(player.yaw, v.rotation.y)) < 0.05)
		player.third_person = true
		press("crouch")
		var slide := 0.0
		for i in 8:
			await wait(0.05)
			slide = maxf(slide, absf(v._slip))
		await shot("derrapagem_%d" % kind)
		check(label + " derrapa com o freio de mão", slide > normal + 1.0, "%.1f m/s de lado" % slide)
		release("move_forward")
		await wait(2.5)
		check(label + " freio de mão para", absf(v._speed) < 0.5, "%.1f m/s" % v._speed)
		release("crouch")
		_reset_car(v, pad, 0.0)
		press("move_back")
		await wait(1.6)
		check(label + " inverte na ré", v._speed < -1.0 and v.rotation.y < -0.1, "%.2f rad" % v.rotation.y)
		release("move_back")
		release("move_left")
		await wait(0.1)

		# Bater machuca pouco, e a velocidade vai embora.
		_reset_car(v, pad, 0.0)
		v.health = v.max_health
		var wall := Kit.body(w, v.global_position - v.global_basis.z * 22.0, 0.0)
		Kit.solid_box(wall, Vector3(14, 8, 1), Vector3(0, 1, 0), World.METAL)
		press("move_forward")
		await wait(3.2)
		release("move_forward")
		check(label + " sente a batida", v.alive and v.health < v.max_health and v.health > v.max_health * 0.5 and absf(v._speed) < 2.0,
			"vida %d%%, %.1f m/s" % [100 * v.health / v.max_health, v._speed])
		wall.queue_free()
		await wait(0.1)
		var victim: Enemy = main.enemies[kind]
		_reset_car(v, pad, 0.0)
		victim.global_position = w.ground(v.global_position.x, v.global_position.z - 20.0)
		press("move_forward")
		await wait(2.4)
		release("move_forward")
		check(label + " atropela", not victim.is_alive())
		v.global_position = w.ground(150, 150)
		player.leave()
		await wait(0.1)

	player.third_person = false
	# Tanque: munições, aviso do lado atingido e fumaça.
	var t := m.player_tank
	var foe := m.tanks[0]
	player.enter(t)
	t.global_position = pad
	t.rotation.y = 0.0
	t.reset_physics_interpolation()
	var taken := []
	for load_type in 2:
		for yaw: float in [PI, 0.0]:
			foe.global_position = w.ground(pad.x, pad.z - 38.0)
			foe.rotation.y = yaw
			foe.health = foe.max_health
			foe.reset_physics_interpolation()
			t.choose_load(load_type)
			t.reload_left = 0.0
			await wait(0.1)
			aim_from_hatch(foe.center())
			await wait(2.4)
			aim_from_hatch(foe.center())
			await wait(0.5)
			press("fire")
			await wait(0.1)
			release("fire")
			await wait(0.6)
			if load_type == 0 and yaw == PI:
				check("aviso do lado atingido", t.report == Tank.SIDES[0], t.report)
				await shot("tanque_aviso")
			taken.append(int(foe.max_health - foe.health))
			if not foe.alive:
				break
	check("perfurante fura mais que explosiva", taken.size() == 4 and taken[2] > taken[0], str(taken))
	check("traseira cai com um perfurante", not foe.alive, str(taken))
	# Com o nariz numa rampa, o cano ainda baixa até o alvo.
	t.global_position = w.ground(12, -66)
	t.rotation.y = -0.2
	t.reset_physics_interpolation()
	press("move_left")
	await wait(0.1)
	release("move_left")
	await wait(0.4)
	for i in 2:
		aim_from_hatch(m.guns[5].center())
		await wait(1.6)
	check("mira para baixo na rampa", t.on_target(0.03), "nariz a %.2f rad, cano a %.2f" % [t.model.rotation.x, t.gun.rotation.x])
	t.global_position = pad
	t.rotation.y = 0.0
	t.reset_physics_interpolation()
	t.choose_load(1)
	t.reload_left = 0.0
	await tap("weapon_1")
	check("trocar a munição custa parte da recarga", t.load_type == 0 and t.reload_left > t.reload_time * 0.4, "%.1f s" % t.reload_left)
	var hidden := t.global_position + Vector3(0, 1.6, -35)
	check("sem fumaça há visão", not Fx.root.smoke_blocks(hidden, t.center()))
	player.yaw = 0.0
	await tap("grenade")
	await wait(1.2)
	await shot("tanque_fumaca")
	check("fumaça tapa a visão da frente", Fx.root.smoke_blocks(hidden, t.center()) and t.smoke_left > 15.0)
	check("fumaça não cobre as costas", not Fx.root.smoke_blocks(t.global_position + Vector3(0, 1.6, 35), t.center()))
	await wait(9.5)
	check("fumaça se desfaz", not Fx.root.smoke_blocks(hidden, t.center()))


## Trecho aberto e quase plano, com espaço para manobrar.
func _open_ground(w: PlainsWorld) -> Vector3:
	var best := Vector3.ZERO
	var best_score := INF
	var space := player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(56, 5, 84)
	for x in range(-120, 121, 15):
		for z in range(-90, 121, 15):
			var p := w.ground(x, z)
			var rough := 0.0
			for s: Vector2 in [Vector2(0, -38), Vector2(-24, -20), Vector2(0, -20), Vector2(24, -20), Vector2(0, 12)]:
				rough = maxf(rough, absf(w.height(x + s.x, z + s.y) - p.y))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis(), p + Vector3(0, 3.5, -12))
			q.collision_mask = Game.LAYER_SOLID | Game.LAYER_WORLD | Game.LAYER_VEHICLE
			for found in space.intersect_shape(q, 32):
				rough += 0.0 if found.collider.collision_layer & Game.LAYER_GROUND else 1.0
			if rough < best_score:
				best_score = rough
				best = p
	print("        área de manobra em %s, irregularidade %.1f" % [best.round(), best_score])
	return best


func _reset_car(v: PatrolVehicle, at: Vector3, yaw: float) -> void:
	v.global_position = at
	v.rotation.y = yaw
	v._speed = 0.0
	v._slip = 0.0
	v._yaw_rate = 0.0
	v._wheel_turn = 0.0
	v._level = at.y
	v.reset_physics_interpolation()
	player.yaw = yaw
	player.pitch = -0.1


func _patrol() -> void:
	freeze(true)
	var count := 0
	for v in get_tree().get_nodes_in_group("armor"):
		if not v is PatrolVehicle:
			continue
		count += 1
		var start: Vector3 = v.global_position
		for member: SquadMember in get_tree().get_nodes_in_group("squad"):
			member.global_position = start + Vector3.RIGHT * 5
		player.global_position = start + Vector3.RIGHT * 2
		player.enter(v)
		if v.kind in [PatrolVehicle.Kind.TRUCK, PatrolVehicle.Kind.APC]:
			check("embarque", v._passengers.size() == 3)
		if v.armed:
			press("fire")
		press("move_forward")
		press("jump")
		await wait(0.65)
		release("move_forward")
		release("jump")
		release("fire")
		if v.kind == PatrolVehicle.Kind.DRONE:
			v.global_position = main.mission.guns[0].global_position + Vector3.UP * 30
			await wait(0.4)
			check("reconhecimento", v.contacts.has(main.mission.guns[0]))
		check(v.hull_name, v.global_position.distance_to(start) > 1)
		if v.armed:
			check("rajada", v.heat > 0)
		if v.kind == PatrolVehicle.Kind.BOAT:
			var bridge := JungleWorld.River.BRIDGE
			_reset_car(v, Vector3(bridge.x, JungleWorld.WATER, bridge.y + 14), 0.0)
			press("move_forward")
			await wait(2.9)
			release("move_forward")
			check("lancha passa sob a ponte sem encalhar", v.global_position.z < bridge.y - 8 and v.health == v.max_health,
				str(v.global_position))
		v.direct_hit(v.max_health * 0.2, start, v.to_global(v.engine_pos))
		await wait(0.1)
		check("motor e fumaça", v.power_factor() < 0.5 and v._damage_smoke != null)
		player.leave()
		check("saída", not player.vehicle and v._passengers.is_empty())
		if v.kind == PatrolVehicle.Kind.DRONE:
			check("retorno", player.global_position.distance_to(start) < 6)
		await wait(0.1)
	if main.world is JungleWorld:
		var boat: PatrolVehicle = main.mission.boat
		await wait(11)
		check("motor recuperado", boat.engine_damage == 0 and boat._damage_smoke == null)
	check("frota", count == (1 if main.world is JungleWorld else 5))
	if main.world is PlainsWorld:
		var tank: Tank = main.mission.player_tank
		tank.direct_hit(80, tank.global_position, tank.to_global(Vector3(1.6, 0.6, 0)))
		check("esteira", tank.broken_track > 0)
		await wait(11)
		check("reparo", tank.broken_track == 0 and tank.health == tank.max_health)


# --- Base ----------------------------------------------------------------------

## Anda até o ponto pelas próprias teclas, para provar que o caminho existe.
func walk_to(target: Vector3, limit := 12.0) -> bool:
	var t := 0.0
	press("move_forward")
	while t < limit:
		var to := target - player.global_position
		if Vector2(to.x, to.z).length() < 0.6:
			break
		player.yaw = atan2(-to.x, -to.z)
		player.pitch = 0.0
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	release("move_forward")
	return t < limit and absf(target.y - player.global_position.y) < 1.2


## Arma que não é do jogador: um toque empresta, segurar compra.
func _borrow(m: BaseMission, w: BaseWorld) -> void:
	var owned := Progress.owned.duplicate()
	var purse := Vector2i(Progress.xp, Progress.cash)
	Progress.owned.erase("arma_1")
	Progress.owned.erase("arma_4")
	Progress.xp = 0
	Progress.cash = 0
	place(Vector3(w.interior.gun_spots[4].x, 6.05, 19.9), w.interior.gun_spots[4])
	await wait(0.3)
	check("empresta mesmo sem patente", player.prompt.contains("treinar com: Lança-foguete") and player.prompt.contains("Exige"), player.prompt)
	await tap("interact")
	await wait(0.2)
	check("emprestada nas mãos, sem virar a das missões", player.weapon.gun.rocket and Game.primary == 2 and not Progress.owns_gun(4) and player.weapon.holstered)
	check("avisa que está emprestada", player.prompt.contains("emprestada"), player.prompt)

	Progress.cash = 1000
	place(Vector3(w.interior.gun_spots[1].x, 6.05, 19.9), w.interior.gun_spots[1])
	await wait(0.3)
	check("oferece emprestar e comprar", player.prompt.contains("treinar com") and player.prompt.contains("Segure para comprar"), player.prompt)
	await get_tree().process_frame
	var label: Label = main.hud._prompt
	check("aviso longo fica no centro", absf(label.get_rect().get_center().x - main.hud._canvas.size.x / 2.0) < 2.0, str(label.get_rect()))
	await shot("base_emprestar")
	await tap("interact")
	await wait(0.2)
	check("o toque empresta sem cobrar", player.weapon.gun.shell_by_shell and Progress.cash == 1000 and not Progress.owns_gun(1) and Game.primary == 2)
	await hold("interact", 1.1)
	await wait(0.2)
	check("segurar compra", Progress.owns_gun(1) and Progress.cash == 200 and Game.primary == 1 and m._lent == -1)

	m._lend(4)
	Progress.owned.append("arma_4")
	m.panel_closed()
	check("comprada na loja deixa de ser emprestada", Game.primary == 4 and m._lent == -1)
	m._equip(2)
	Progress.owned.assign(owned)
	Progress.xp = purse.x
	Progress.cash = purse.y


func _base() -> void:
	var m: BaseMission = main.mission
	var w: BaseWorld = main.world
	var hud: Hud = main.hud
	check("acústica do treino e do convés", Sfx.indoors(Vector3(0, 7, 3)) and not Sfx.indoors(player.camera.global_position))
	check("começa na ilha, desarmado", m.place == "Ilha" and player.weapon.holstered and not player.weapon.visible)
	m.transfer(true)
	check("transporte até o convés", m.place == "Convés")
	await tap("fire")
	check("não atira fora do treino", player.weapon.ammo == 30 and player.weapon.shots == 0)

	# Do convés às salas, a pé, pela escada
	place(Vector3(11.4, 17.1, 5.0), Vector3(11.4, 18, 20))
	for step: Array in [[Vector3(11.4, 17, 9.8), "porta da escada"], [Vector3(11.4, 11.5, 19.6), "patamar"], [Vector3(9.2, 11.5, 19.6), "volta do patamar"],
			[Vector3(9.2, 6, 9.4), "pé da escada"], [Vector3(6.2, 6, 9.4), "saída da escada"], [Vector3(4.5, 6, 12.5), "saguão"], [Vector3(0, 6, 12.5), "corredor"],
			[Vector3(0, 6, 17), "frente do arsenal"], [Vector3(-5, 6, 17), "arsenal"]]:
		check("a pé: " + step[1], await walk_to(step[0]), str(player.global_position.round()))
	check("reconhece o arsenal", m.place == "Arsenal" and "Arsenal" in Progress.visited)

	# Armas da parede e bancada
	var spot := w.interior.gun_spots[2]
	place(Vector3(spot.x, 6.05, 19.9), spot)
	await wait(0.3)
	check("oferece a arma da parede", player.prompt.contains("Precisão"), player.prompt)
	await tap("interact")
	await wait(0.2)
	check("equipa a arma da parede", Game.primary == 2 and player.weapon.gun.scoped and player.weapon.holstered and not player.weapon.visible)
	await _borrow(m, w)
	place(Vector3(-12.2, 6.05, 13.2), w.interior.bench)
	await wait(0.3)
	check("oferece a bancada", player.prompt.contains("personalizar"), player.prompt)
	await tap("interact")
	check("bancada abre com o jogo parado", get_tree().paused and hud.panel is BasePanels)
	main._resume()
	check("bancada fecha", not get_tree().paused and hud.panel == null and player.camera.is_current())
	await wait(0.2)
	for i in Gun.PRIMARIES.size():
		var stock := Gun._stock(i)
		for slot: String in GunMods.FITS[i]:
			for part in range(1, GunMods.SLOTS[slot].parts.size()):
				var g := Gun._stock(i)
				GunMods.fit(g, i, {slot: part})
				var changed := g.noise != stock.noise or g.kick != stock.kick or g.mag_size != stock.mag_size or g.aim_fov != stock.aim_fov
				check("peça %s/%d em %s" % [slot, part, g.title], changed == (slot != "pintura"))
				g.free()
		stock.free()
	m.open_bench()
	m._show_on_bench(0)
	hud.panel.part_changed.emit(0)
	Game.set_mod(0, "carregador", 1)
	Game.set_mod(0, "cano", 1)
	main._equip(0)
	hud.panel.part_changed.emit(0)
	for i in Gun.PRIMARIES.size():
		for part in [1, 2]:
			for slot: String in GunMods.FITS[i]:
				Game.set_mod(i, slot, mini(part, GunMods.SLOTS[slot].parts.size() - 1))
			var bench := BasePanels.bench(i)
			hud.add_child(bench)
			await get_tree().process_frame
			await get_tree().process_frame
			var tall: float = bench._column.get_combined_minimum_size().y + 68.0
			check("bancada cabe na tela: arma %d, peças %d" % [i, part], tall <= 900.0, str(tall))
			var area: Rect2 = bench._column.get_global_rect()
			check("bancada não passa da borda: arma %d, peças %d" % [i, part], area.end.x <= bench.size.x - 33.0 and area.size.x <= 520.0, str(area))
			bench.queue_free()
	Game.mods = {0: {"carregador": 1, "cano": 1}}
	main._equip(0)
	check("peças valem na arma equipada", player.weapon.ammo == 40 and not player.weapon.gun.flash, str(player.weapon.ammo))
	main._resume()

	# Do arsenal ao treino por dentro
	place(Vector3(-8, 6.05, 11), Vector3(-8, 7.6, 0))
	check("a pé: treino", await walk_to(Vector3(-8, 6, 6)))
	await wait(0.2)
	check("arma liberada no treino", m.place == "Campo de treinamento" and not player.weapon.holstered and player.weapon.visible)
	var t := m.training
	for target in t.targets:
		target.reach = 0.0
	var near := t.targets[0]
	place(Vector3(near.global_position.x, 6.05, 5.2), near.global_position + Vector3(0, 1.0, 0))
	await wait(0.3)
	press("aim")
	await wait(0.6)
	press("fire")
	await wait(0.6)
	release("fire")
	check("rajada derruba o alvo", not near.is_up())
	await wait(1.6)
	check("alvo volta a ficar de pé", near.is_up() and near.health == PracticeTarget.HEALTH)
	aim_at(near.global_position + Vector3(0, 1.6, 0))
	await wait(0.15)
	await tap("fire")
	await wait(0.1)
	check("um tiro na cabeça derruba", not near.is_up())
	release("aim")
	await wait(0.4)
	player.weapon.guns[0].ammo = 1
	await wait(0.1)
	check("reserva não acaba", player.weapon.reserve == player.weapon.gun.max_reserve)
	Blast.at(t.targets[2].global_position + Vector3(0, 0.3, 1), 7.0, 165.0)
	check("explosão derruba o alvo e não fere na base", not t.targets[2].is_up())
	player.take_damage(50.0, Vector3.ZERO)
	check("ninguém se machuca", player.health == 100.0)

	# Desafio
	place(w.interior.range_console + Vector3(0, 0.05, 1.2), w.interior.range_console + Vector3(0, 1, 0))
	await wait(0.3)
	check("oferece o desafio", player.prompt.contains("começar o desafio"), player.prompt)
	await tap("interact")
	check("desafio em contagem", t.running())
	await wait(TrainingRange.COUNTDOWN + 0.3)
	check("desafio valendo", t.left > 0.0)
	t.targets[0].stand()
	t.targets[0].take_hit(200.0, true)
	t.targets[6].stand()
	t.targets[6].take_hit(200.0, false)
	check("pontos por distância e cabeça", t.score == 70, str(t.score))
	t.left = 0.05
	await wait(0.3)
	check("recorde gravado", not t.running() and Progress.range_best == 70)
	t.start()
	place(Vector3(0, 6.05, 12), Vector3(0, 7, 20))
	await wait(0.3)
	check("sair cancela o desafio e guarda a arma", not t.running() and player.weapon.holstered)

	# Salas
	check("a pé: operações", await walk_to(Vector3(0, 6, 27.9)) and await walk_to(Vector3(-4.4, 6, 27.9)))
	await wait(0.2)
	check("oferece o mapa", player.prompt.contains("mapa"), player.prompt)
	await tap("interact")
	check("mapa aberto", hud.panel != null and get_tree().paused)
	var map: OpsMap = hud.panel.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c is OpsMap)[0]
	check("um ponto por missão", map._pins.size() == MissionList.ALL.size())
	for i in MissionList.ALL.size():
		map._pins[i].pressed.emit()
		await get_tree().process_frame
		var title: Label = hud.panel._column.get_child(0)
		check("mapa mostra " + MissionList.ALL[i].title, title.text == MissionList.ALL[i].title)
	main._resume()
	check("a pé: alojamento", await walk_to(Vector3(0, 6, 27.9)) and await walk_to(Vector3(4, 6, 27.9)))
	place(Vector3(7, 6.05, 23.6), w.interior.cabinet)
	await wait(0.3)
	check("oferece as medalhas", player.prompt.contains("medalhas"), player.prompt)
	await tap("interact")
	check("medalhas abertas", hud.panel != null)
	main._resume()

	# Hangar e elevador
	place(Vector3(0, 6.05, 31), Vector3(0, 7, 60))
	check("a pé: hangar", await walk_to(Vector3(0, 6, 40)))
	check("um exemplar de cada veículo", w.interior.hangar.exhibits.size() == 9)
	check("veículos do hangar não são alvos", get_tree().get_nodes_in_group("armor").size() == 1)
	for item in w.interior.hangar.exhibits:
		place(Vector3(item.pos.x * 0.4, 6.05, item.pos.z), item.pos)
		await wait(0.12)
		check("ficha: " + item.info.name, player.prompt.contains(item.info.name), player.prompt)
		m.open_card(item)
		await get_tree().process_frame
		main._resume()
	check("todos os lugares visitados", BaseMission.PLACES.all(func(p: String) -> bool: return p in Progress.visited), str(Progress.visited))
	var lift := w.lift
	place(Vector3(1.0, 6.05, 90), Vector3(2, 7, 90))
	await wait(0.3)
	check("chama o elevador", player.prompt.contains("chamar"), player.prompt)
	await tap("interact")
	await wait(9.0)
	check("elevador desceu", not lift.moving() and lift.is_down(), str(lift.position.y))
	check("sobe na plataforma a pé", await walk_to(Vector3(1.0, 6, 87)) and await walk_to(Vector3(4.2, 6, 87)) and await walk_to(Vector3(3.6, 6, 90)))
	check("usa o elevador da plataforma", player.prompt.contains("usar"), player.prompt)
	await tap("interact")
	await wait(9.0)
	check("sobe com o jogador", not lift.moving() and absf(player.global_position.y - Carrier.DECK) < 0.2, str(player.global_position))
	check("a pé: volta ao convés", await walk_to(Vector3(4.2, 17, 87)) and await walk_to(Vector3(1.0, 17, 87)))
	place(Vector3(8, 6.05, 90), Vector3(8, 7, 70))
	lift.toggle()
	await wait(9.0)
	check("elevador não esmaga quem está embaixo", lift.position.y > player.global_position.y + 1.7, str(lift.position.y))

	# Convés
	place(Vector3(0.6, 17.05, 33), Vector3(-6, 18, -8))
	for j in w.traffic.jets:
		j._leave()
		j.timer = 999.0
	var jet := w.traffic.jets[0]
	jet.position = DeckJet._catapult()
	jet.rotation = Vector3.ZERO
	jet.phase = DeckJet.Phase.READY
	jet.timer = 0.2
	jet.visible = true
	await wait(0.6)
	check("caça decola", jet.phase == DeckJet.Phase.LAUNCH)
	await wait(4.0)
	check("caça sobe", jet.phase == DeckJet.Phase.CLIMB and jet.position.y > 25.0, str(jet.position))
	jet._begin_approach()
	await wait(14.6)
	check("caça pousa", jet.phase in [DeckJet.Phase.ROLL, DeckJet.Phase.TAXI], str(jet.position))
	await wait(17.0)
	check("caça taxia até a catapulta", jet.phase == DeckJet.Phase.READY and jet.position.distance_to(DeckJet._catapult()) < 0.2, str(jet.position))
	place(Vector3(-6, 17.05, -40), Vector3(-6, 18, -60))
	jet.timer = 0.1
	await wait(1.0)
	check("não decola com alguém na frente", jet.phase == DeckJet.Phase.READY)
	place(Vector3(-9, 17.05, 60), Vector3(-9, 18, 90))
	jet._begin_approach()
	await wait(13.0)
	check("arremete com alguém na pista", jet.phase == DeckJet.Phase.GO_AROUND and jet.position.y > 24.0, str(jet.position))
	place(Vector3(0.6, 17.05, -36), BaseCarrier.HELIPAD)
	if w.traffic.helicopter == null:
		w.traffic._heli_t = 0.0
	await wait(0.2)
	check("helicóptero a caminho", w.traffic.helicopter != null)
	w.traffic.helicopter._approach(1.0)

	# Partir para uma missão e voltar
	Progress.record_mission(0, true, true, 312.0, {"kills": 9, "headshots": 3, "wrecks": 1, "shots": 80, "hits": 40})
	check("medalhas e números", Progress.medals_won() == 2 and Progress.best_time(0, true) == 312.0 and Progress.stats.kills == 9, str(Progress._earned()))
	for i in MissionList.ALL.size():
		Progress.record_mission(i, true, true, 300.0, {})
	check("medalhas de todas as missões", Progress.medals_won() == 9, str(Progress._earned()))
	w.interior.refresh_records()
	hud.show_title()
	check("tela inicial tem a entrada da base", hud.screen.base.text.contains("porta-aviões"))
	Game.mods = {}


func _base_views() -> void:
	var m: BaseMission = main.mission
	var w: BaseWorld = main.world
	Progress.record_mission(0, false, true, 312.0, {"kills": 61, "headshots": 27, "wrecks": 12, "shots": 480, "hits": 171})
	Progress.record_mission(2, true, true, 545.0, {"kills": 12, "headshots": 0, "wrecks": 9, "shots": 0, "hits": 0})
	w.interior.refresh_records()
	main.hud.banner("")
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			only = arg.trim_prefix("--view=")
	var views := {
		"conves": [Vector3(0.6, 17, 33), Vector3(3, 19, 0)],
		"conves_proa": [Vector3(3.5, 17, -30), Vector3(4, 19, -70)],
		"conves_popa": [Vector3(2, 17, 100), Vector3(4, 20, 40)],
		"casinha": [Vector3(6, 17, 2), Vector3(11.4, 18.4, 10)],
		"catapulta": [Vector3(1.0, 17, -2), Vector3(-9, 18.2, -12)],
		"escada": [Vector3(11.4, 17, 9.4), Vector3(11, 12, 20)],
		"escada_baixo": [Vector3(6, 6, 9.2), Vector3(9.6, 9, 14)],
		"corredor": [Vector3(0, 6, 9), Vector3(0, 7.6, 30)],
		"arsenal": [Vector3(-4, 6, 10.5), Vector3(-9.5, 7.6, 21)],
		"arsenal_bancada": [Vector3(-7.5, 6, 11), Vector3(-14, 7.2, 14.4)],
		"operacoes": [Vector3(-3, 6, 24.5), Vector3(-10, 6.9, 29)],
		"mesa": [Vector3(-8.3, 6, 25.6), Vector3(-8.3, 6.6, 28.6)],
		"alojamento": [Vector3(3, 6, 32.5), Vector3(9, 7.4, 22)],
		"alojamento_mural": [Vector3(8, 6, 23), Vector3(7.5, 7.5, 34)],
		"treino": [Vector3(0, 6, 7.4), Vector3(0, 7.8, -20)],
		"hangar": [Vector3(0, 6, 35.5), Vector3(0, 8, 70)],
		"hangar_popa": [Vector3(0, 6, 98), Vector3(-1, 8, 60)],
	}
	for key: String in views:
		if only not in ["", "salas", key]:
			continue
		place(views[key][0] + Vector3(0, 0.05, 0), views[key][1])
		main.hud._banner.modulate.a = 0.0
		await wait(1.3)
		await shot("base_" + key)
	if only in ["", "movimento"]:
		place(Vector3(-1.0, 17.05, 70), Vector3(-9, 19, 92))
		w.traffic.jets[1]._begin_approach()
		await wait(12.4)
		await shot("base_pouso")
		place(Vector3(2, 17.05, -44), BaseCarrier.HELIPAD + Vector3(2, 1.5, 0))
		if w.traffic.helicopter == null:
			w.traffic._heli_t = 0.0
		while w.traffic.helicopter == null or not w.traffic.helicopter._waiting:
			await wait(0.1)
		await wait(3.6)
		await shot("base_tropa_desce")
		await wait(3.0)
		await shot("base_tropa_embarca")
		place(Vector3(1.0, 6.05, 82), Vector3(8, 13, 91))
		w.lift.toggle()
		await wait(4.5)
		await shot("base_elevador")
	if only == "fps":
		for spot: Array in [["conves", Vector3(0.6, 17.05, 33), Vector3(3, 19, 0)], ["popa", Vector3(2, 17.05, 100), Vector3(4, 20, 40)],
				["escada", Vector3(6, 17.05, 2), Vector3(11.4, 18.4, 10)], ["hangar", Vector3(0, 6.05, 35.5), Vector3(0, 8, 70)], ["treino", Vector3(0, 6.05, 7.4), Vector3(0, 7.8, -20)]]:
			place(spot[1], spot[2])
			await wait(1.0)
			var from := Time.get_ticks_usec()
			for i in 120:
				await get_tree().process_frame
			print("fps base ", spot[0], ": %.2f ms por quadro" % ((Time.get_ticks_usec() - from) / 120000.0))
	if only not in ["", "telas"]:
		return
	place(Vector3(0, 6.05, 7.4), Vector3(3.5, 7.4, -6))
	await wait(0.5)
	press("aim")
	await wait(0.5)
	aim_at(m.training.targets[1].global_position + Vector3(0, 1, 0))
	press("fire")
	await wait(0.25)
	await shot("base_treino_tiro")
	release("fire")
	release("aim")
	for open: Array in [["bancada", m.open_bench], ["mapa", m.open_map], ["medalhas", m.open_records]]:
		open[1].call()
		await get_tree().create_timer(0.4, true).timeout
		await shot("base_tela_" + open[0])
		main._resume()
	Game.set_mod(0, "cano", 1)
	Game.set_mod(0, "mira", 1)
	Game.set_mod(0, "carregador", 1)
	Game.set_mod(0, "pintura", 1)
	m._show_on_bench(0)
	m.open_bench()
	await get_tree().create_timer(0.4, true).timeout
	await shot("base_tela_bancada_pecas")
	main._resume()
	for i in m.interior.hangar.exhibits.size():
		m.open_card(m.interior.hangar.exhibits[i])
		await get_tree().create_timer(0.3, true).timeout
		await shot("base_ficha_%d" % i)
		main._resume()
	main._pause()
	await get_tree().create_timer(0.3, true).timeout
	await shot("base_pausa")
	main.hud.show_title()
	await get_tree().create_timer(0.3, true).timeout
	await shot("base_inicio")
	Game.mods = {}


# --- Carreira ----------------------------------------------------------------

func fresh_career() -> void:
	Progress.stats = Progress.EMPTY.duplicate()
	Progress.roster = Progress.Roster.new()
	for d: Dictionary in [Progress.clears, Progress.stars, Progress.levels]:
		d.clear()
	for list: Array[String] in [Progress.owned, Progress.secrets, Progress.dossiers]:
		list.clear()
	Progress.xp = 0
	Progress.cash = 0


func _hover_at(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _click_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await get_tree().process_frame


## Altura do menu aberto; a tela tem 900.
func menu_height() -> float:
	await get_tree().process_frame
	await get_tree().process_frame
	return main.hud.screen.tall()


func _career() -> void:
	freeze(true)
	fresh_career()
	check("patentes em ordem", range(1, Career.RANKS.size()).all(func(i: int) -> bool: return Career.RANKS[i].xp > Career.RANKS[i - 1].xp)
		and Career.rank_at(0) == 0 and Career.rank_at(599) == 0 and Career.rank_at(600) == 1 and Career.rank_at(999999) == 13)
	check("um preço por arma e por peça", Career.GUNS.size() == Gun.PRIMARIES.size() and GunMods.SLOTS.keys().all(
		func(slot: String) -> bool: return Career.PARTS[slot].size() == GunMods.SLOTS[slot].parts.size()))
	check("números com ponto", Career.cash(1234567) == "$ 1.234.567" and Career.number(999) == "999")
	check("um conjunto de segredos por missão", Secrets.ALL.size() == MissionList.ALL.size() and Secrets.star_total() == 36)

	# Compras
	check("começa só com o fuzil", Progress.owns_gun(0) and not Progress.owns_gun(1) and not Progress.owns_part(0, "cano", 1))
	check("sem dinheiro não compra", not Progress.buy("arma_1", 800) and "Faltam $ 800" == Progress.buy_block(800))
	Progress.cash = 5000
	check("a patente também conta", not Progress.buy("arma_4", 3500, 3) and "3º Sargento" in Progress.buy_block(3500, 3))
	check("compra uma vez só", Progress.buy("arma_1", 800) and not Progress.buy("arma_1", 800) and Progress.cash == 4200)

	# Efeito dos equipamentos e da dificuldade
	var base_delay := player.regen_delay()
	for level in Career.LEVELS.size():
		Game.difficulty = level
		player.health = 100.0
		player.take_damage(20.0, Vector3.ZERO, true)
		check("dano em " + Career.LEVELS[level].title, is_equal_approx(player.health, 100.0 - 20.0 * Career.LEVELS[level].hurt), str(player.health))
	Game.difficulty = 1
	Progress.owned.append_array(["cinto", "mochila", "socorros", "colete", "blindagem"])
	player.health = 100.0
	player.take_damage(20.0, Vector3.ZERO, true)
	check("colete", is_equal_approx(player.health, 84.0), str(player.health))
	check("primeiros socorros", is_equal_approx(player.regen_delay(), base_delay * 0.6))
	var gun := Gun.primary(0)
	check("mochila", gun.max_reserve == 225 and gun.reserve == 180, str(gun.max_reserve))
	gun.free()
	var tank := Tank.new()
	tank.team = Armor.Team.PLAYER
	tank.max_health = 1000.0
	tank.world = main.world
	tank.position = main.world.ground(0, 40, 0.2)
	main.add_armor(tank)
	check("blindagem extra", tank.max_health == 1200.0 and tank.health == 1200.0)
	await _load_main()
	freeze(true)
	check("cinto de granadas", player.weapon.max_grenades == 5 and player.weapon.grenades == 5)
	await shot("carreira_cinco_granadas")
	fresh_career()

	# Recompensa: a dificuldade multiplica, e a primeira vez vale mais.
	var numbers := {"kills": 10, "headshots": 2, "wrecks": 1}
	var first := Progress.record_mission(0, false, true, 200.0, numbers, {"level": 1, "stars": 3, "secrets": [0]})
	check("primeira vitória", first.pay == Vector2i(400 + 300 + 100 + 10 + 25 + 300 + 150, 300 + 300 + 50 + 10 + 20 + 200 + 200), str(first.pay))
	check("promoção e medalhas", first.ranks == 1 and Progress.rank_title() == "Soldado" and "Três Estrelas" in first.medals, str(first.medals))
	check("prêmios somados", Progress.cash == first.pay.y + Career.PROMOTION_CASH + first.medals.size() * Career.MEDAL_CASH, str(Progress.cash))
	var again := Progress.record_mission(0, false, true, 250.0, numbers, {"level": 1, "stars": 2, "secrets": [0]})
	check("repetir ainda rende", again.pay == Vector2i(735, 580) and again.medals.is_empty(), str(again.pay))
	check("melhores marcas não caem", Progress.best_stars(0, false) == 3 and Progress.best_time(0, false) == 200.0 and Progress.secrets == (["0_0"] as Array[String]))
	var elite := Progress.record_mission(0, false, true, 250.0, numbers, {"level": 3, "stars": 2})
	check("elite rende o dobro, e a dificuldade nova conta como primeira vez", elite.pay == Vector2i(735 + 300, 580 + 200) * 2 and "Tropa de Elite" in elite.medals, str(elite.pay))
	var purse := Vector2i(Progress.xp, Progress.cash)
	var lost := Progress.record_mission(1, false, false, 90.0, numbers, {"level": 1, "stars": 0, "secrets": [0]})
	check("derrota não paga nem conta segredo", lost.pay == Vector2i.ZERO and purse == Vector2i(Progress.xp, Progress.cash) and not Progress.has_secret(1, 0) and not Progress.cleared(1))
	check("campanha continua na próxima", Progress.next_mission() == 1)

	# Gravação: ida e volta, cópia de segurança e arquivo antigo.
	var path := "user://teste_carreira_%d.cfg" % OS.get_process_id()
	Progress.owned.assign(["arma_1", "colete"])
	Progress.dossiers.assign(["0_2"])
	check("grava duas vezes", Progress.save_to(path) and Progress.save_to(path))
	var kept := [Progress.xp, Progress.cash, Progress.owned.duplicate(), Progress.stars.duplicate(), Progress.levels.duplicate(), Progress.dossiers.duplicate()]
	fresh_career()
	check("lê o que gravou", Progress.load_from(path) and kept == [Progress.xp, Progress.cash, Progress.owned, Progress.stars, Progress.levels, Progress.dossiers], str(kept))
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("[numeros\nwon=")
	broken.close()
	fresh_career()
	check("arquivo estragado é recusado", not Progress.load_from(path))
	check("a cópia recupera a campanha", Progress.load_from(path + Progress.BACKUP) and Progress.xp == kept[0])
	check("gravar por cima do estragado não perde a cópia", Progress.save_to(path) and Progress.load_from(path + Progress.BACKUP) and Progress.xp == kept[0])
	var old := ConfigFile.new()
	old.set_value("numeros", "won", 1)
	old.set_value("missoes", "0_dia", 312.0)
	old.save(path)
	fresh_career()
	check("arquivo de antes da carreira", Progress.load_from(path) and not Progress._has_career and Progress.best_stars(0, false) == 1 and Progress.xp == 0)
	Game.primary = 3
	Game.mods = {0: {"cano": 1, "mira": 0}}
	Progress._keep_current_kit()
	check("quem já jogava mantém arma e peças", Progress.owns_gun(3) and Progress.owns_part(0, "cano", 1) and not Progress.owns_part(0, "mira", 1) and not Progress.owns_gun(2))
	Game.primary = 0
	Game.mods = {}
	for file: String in [path, path + Progress.BACKUP]:
		DirAccess.remove_absolute(file)

	# Menus: tudo cabe na tela e funciona pelos botões.
	fresh_career()
	var hud: Hud = main.hud
	var lines: Array[Dictionary] = []
	for i in 8:
		lines.append({"text": "Primeira vez neste período e dificuldade", "pay": Vector2i(9999, 9999)})
	hud.show_result(true, "Rádio destruído e documentos a salvo.", "Tempo: 5:00", {"lines": lines, "pay": Vector2i(9999, 9999), "ranks": 2,
		"checks": [true, true, false], "medals": ["Batismo de Fogo", "Raposa do Deserto", "Três Estrelas", "Força Especial", "Segundas Intenções", "Tropa de Elite"]})
	var full := await menu_height()
	check("resultado mais cheio cabe", full <= 900.0, str(full))
	hud.show_title()
	var tall := await menu_height()
	var menu: Rect2 = hud.screen.column.get_global_rect()
	var cards: Rect2 = hud.screen.cards.get_global_rect()
	check("tela inicial cabe", menu.end.y + cards.size.y + 40.0 <= 890.0 and cards.end.x <= 1600.0, "%s %s" % [menu, cards])
	check("oferece a campanha", hud.screen.campaign.text.contains("COMEÇAR A CAMPANHA"), hud.screen.campaign.text)
	# Cliques de verdade: a foto, o título e a linha das estrelas abrem a missão; Dia e Noite, o período.
	var picked := []
	var note := func(i: int, at_night: bool) -> void: picked.append([i, at_night])
	hud.mission_chosen.disconnect(main._choose)
	hud.mission_chosen.connect(note)
	for i in MissionList.ALL.size():
		var only_night: bool = MissionList.ALL[i].get("night_only", false)
		var area: Rect2 = hud.screen.cards.get_child(i).get_global_rect()
		var starts: Dictionary = hud.screen.starts[i]
		var spots := [[area.position + Vector2(40, 60), only_night], [area.position + Vector2(40, 142), only_night],
			[area.position + Vector2(area.size.x - 40, 170), only_night]]
		for at_night: bool in starts:
			spots.append([starts[at_night].get_global_rect().get_center(), at_night])
		for spot: Array in spots:
			picked.clear()
			await _click_at(spot[0])
			check("clique no cartão %d em %s" % [i, spot[0]], picked == [[i, spot[1]]], str(picked))
	var card: Rect2 = hud.screen.cards.get_child(1).get_global_rect()
	# Tempo real: o som usa o relógio do sistema, e o teste roda acelerado.
	OS.delay_msec(200)
	await _hover_at(Vector2(800, 300))
	Sfx.last_ui = ""
	await _hover_at(card.position + Vector2(40, 60))
	check("som ao passar o mouse", Sfx.last_ui == "ui_hover", Sfx.last_ui)
	await _click_at(card.position + Vector2(40, 60))
	check("som ao clicar", Sfx.last_ui == "ui_press", Sfx.last_ui)
	hud.screen.campaign.grab_focus()
	# Tempo real: o som usa o relógio do sistema, e o teste roda acelerado.
	OS.delay_msec(200)
	Sfx.last_ui = ""
	press("ui_down")
	await get_tree().process_frame
	await get_tree().process_frame
	release("ui_down")
	check("som ao andar pelo teclado", Sfx.last_ui == "ui_hover" and hud.screen.base.has_focus(), Sfx.last_ui)
	hud.mission_chosen.disconnect(note)
	hud.mission_chosen.connect(main._choose)
	for night: bool in [false, true]:
		for i in MissionList.ALL.size():
			if not night and MissionList.ALL[i].get("night_only", false):
				continue
			Game.night = night
			hud.show_briefing(i)
			tall = await menu_height()
			check("instruções cabem: %d %s" % [i, night], tall <= 900.0, str(tall))
	Game.night = false
	hud.show_briefing(0)
	await get_tree().process_frame
	var guns: Array[Button] = hud.screen.guns
	var levels: Array[Button] = hud.screen.levels
	check("arma não comprada fica travada", not guns[0].disabled and guns[1].disabled and "800" in guns[1].text)
	levels[2].pressed.emit()
	check("escolhe a dificuldade", Game.difficulty == 2)
	Game.difficulty = 1
	Progress.cash = 1000
	hud._open_store(hud.show_briefing.bind(0))
	await get_tree().process_frame
	var buy: Button = hud.panel.find_children("*", "Button", true, false)[0]
	check("loja oferece a escopeta", buy.text == "Comprar  ·  $ 800" and not buy.disabled, buy.text)
	buy.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check("loja vende", Progress.owns_gun(1) and Progress.cash == 200)
	await tap("pause")
	check("Esc volta às instruções", hud.panel == null and hud._menu.visible)
	check("arma comprada fica livre", not hud.screen.guns[1].disabled)
	hud.hide_menu()

	# Telas cheias, com todos os textos revelados e com nenhum.
	for all: bool in [false, true]:
		fresh_career()
		if all:
			for m in MissionList.ALL.size():
				for k in Secrets.ALL[m].secrets.size():
					Progress.secrets.append("%d_%d" % [m, k])
				for k in Secrets.ALL[m].dossiers.size():
					Progress.dossiers.append("%d_%d" % [m, k])
				for at_night: bool in [false, true]:
					Progress.record_mission(m, at_night, true, 300.0, {}, {"level": 3, "stars": 3})
		var pages := [BasePanels.store()]
		for tab in BasePanels.TABS.size():
			pages.append(BasePanels.records())
			pages.back()._fill_records(tab)
		for m in MissionList.ALL.size():
			pages.append(BasePanels.missions())
			pages.back()._fill_order(m)
		for k in pages.size():
			hud.add_child(pages[k])
			await get_tree().process_frame
			await get_tree().process_frame
			tall = pages[k].get_child(0).get_combined_minimum_size().y
			check("tela cheia %d cabe, completa: %s" % [k, all], tall <= 900.0, str(tall))
			pages[k].queue_free()
	fresh_career()

	# Bancada: a peça só entra na arma depois de comprada.
	Progress.cash = 700
	var bench := BasePanels.bench(0)
	hud.add_child(bench)
	bench._pick_part(1, "cano")
	await get_tree().process_frame
	await get_tree().process_frame
	check("peça em vista não é montada", Game.mods.get(0, {}).get("cano", 0) == 0 and bench._wish == ["cano", 1])
	buy = bench._column.get_child(-1).get_child(0)
	check("bancada oferece a peça", buy.text == "Comprar Silenciador  ·  $ 600", buy.text)
	buy.pressed.emit()
	await get_tree().process_frame
	check("peça comprada já sai montada", Game.mods[0].cano == 1 and Progress.cash == 100 and bench._wish.is_empty())
	bench.queue_free()
	Game.mods = {}

	# Vitória de verdade, com as três estrelas.
	fresh_career()
	await _load_main()
	freeze(true)
	main._watch_health()
	main._finish(true)
	await get_tree().create_timer(1.0, true).timeout
	check("vitória grava as estrelas", Progress.best_stars(0, false) == 3 and Progress.xp > 0 and get_tree().paused)
	tall = await menu_height()
	check("resultado cabe", tall <= 900.0, str(tall))
	hud = main.hud
	hud._open_store(hud._reopen_menu)
	await tap("pause")
	check("Esc volta ao resultado", hud.panel == null and hud._menu.visible)
	# O pior caso: todas as linhas, promoção e medalhas.
	Progress.secrets.clear()
	var report := Progress.record_mission(0, true, true, 100.0, {"kills": 22, "headshots": 5, "wrecks": 2}, {"level": 3, "stars": 3, "secrets": [0, 1]})
	report.checks = [true, true, false]
	hud.show_result(true, "Rádio destruído e documentos a salvo.", "Tempo: 4:12", report)
	tall = await menu_height()
	check("resultado cheio cabe", tall <= 900.0, str(tall))
	get_tree().paused = false
	await _load_main()
	freeze(true)
	player.take_damage(60.0, Vector3.ZERO, true)
	await wait(0.1)
	main._time = Secrets.ALL[0].par + 1.0
	check("tempo e vida tiram estrelas", main.star_checks(true) == ([true, false, false] as Array[bool]), str(main.star_checks(true)))


## Cabe uma pessoa em pé neste ponto do chão.
func stands(p: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform.origin = p + Vector3(0, 1.15, 0)
	q.collision_mask = Game.LAYER_WORLD | Game.LAYER_VEHICLE
	return player.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Anda de verdade até o dossiê, saindo de algum ponto livre a 7 m em volta e, nas casas, passando pela porta.
func reach_on_foot(d: Dossier) -> bool:
	var goal := d.global_position
	var doors := {"-61": [Vector2(-58, 77), Vector2(-58, 72)], "47": [Vector2(55.34, 86.16), Vector2(52.12, 82.34)]}
	var key := str(roundi(goal.x))
	var routes := []
	if doors.has(key):
		routes.append(doors[key])
	else:
		for k in 12:
			var o := Vector2.from_angle(TAU * k / 12.0) * 7.0
			routes.append([Vector2(goal.x + o.x, goal.z + o.y)])
	for route: Array in routes:
		var from: Vector3 = main.world.ground(route[0].x, route[0].y)
		if not stands(from):
			continue
		place(from + Vector3(0, 0.1, 0), goal)
		await wait(0.1)
		for k in range(1, route.size()):
			await walk_to(main.world.ground(route[k].x, route[k].y), 5.0)
		# Para ao alcance da mão, e não em cima.
		var t := 0.0
		press("move_forward")
		while t < 4.0 and not player.prompt.contains("dossiê"):
			var to := goal - player.global_position
			player.yaw = atan2(-to.x, -to.z)
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		release("move_forward")
		await wait(0.1)
		if player.prompt.contains("dossiê"):
			return true
	return false


## Todos os dossiês dá para alcançar e recolher.
func _dossiers() -> void:
	fresh_career()
	for i in MissionList.ALL.size():
		Game.mission = i
		Game.night = MissionList.ALL[i].get("night_only", false)
		await _load_main()
		freeze(true)
		freeze_armor(true)
		player.health = 100.0
		var list: Array = Secrets.ALL[i].dossiers
		check("três dossiês na missão %d" % i, main._dossiers.size() == 3)
		var spawn := player.global_position
		var map := player.get_world_3d().navigation_map
		for d: Dossier in main._dossiers.duplicate():
			var name_tag: String = list[d.index].title
			var space := player.get_world_3d().direct_space_state
			var ball := SphereShape3D.new()
			ball.radius = 0.15
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform.origin = d.global_position + Vector3(0, 0.45, 0)
			q.collision_mask = Game.LAYER_WORLD
			check("%s: não está dentro de nada" % name_tag, space.intersect_shape(q, 1).is_empty())
			var picked := false
			for k in 12:
				var o := Vector2.from_angle(TAU * k / 12.0) * 1.3
				var p := d.global_position + Vector3(o.x, 0, o.y)
				if i in [0, 4, 5, 6]:
					# Nos mapas de infantaria, exige um caminho a pé desde o começo.
					p = NavigationServer3D.map_get_closest_point(map, p)
					var way := long_path(spawn, p)
					if way.is_empty() or way[-1].distance_to(p) > 0.6:
						continue
				else:
					p = main.world.ground(p.x, p.z)
					if not stands(p):
						continue
				place(p + Vector3(0, 0.1, 0), d.global_position + Vector3(0, 0.4, 0))
				await wait(0.12)
				if player.prompt.contains("dossiê"):
					picked = true
					break
			if i not in [0, 4, 5, 6]:
				check("%s: há por onde chegar" % name_tag, await reach_on_foot(d))
			check("%s: dá para alcançar" % name_tag, picked, str(d.global_position.round()))
			await shot("dossie_%d_%d" % [i, d.index])
			check("%s: marcador por perto" % name_tag, main.hud.finds.size() >= 1)
			var index := d.index
			var left: int = main._dossiers.size()
			await tap("interact")
			check("%s: recolhido" % name_tag, Progress.has_dossier(i, index) and main._dossiers.size() == left - 1)
	Game.night = false
	check("arquivo completo", Progress.dossiers.size() == 21 and "Arquivo Completo" in Progress._earned())
	Game.mission = 0
	await _load_main()
	check("dossiê recolhido não volta", main._dossiers.is_empty())


## Os objetivos secretos se cumprem pelo caminho certo, e só por ele.
func _secrets() -> void:
	fresh_career()
	# Deserto: documentos em silêncio e oficial antes da chamada; depois, o contrário.
	freeze(true)
	main.mission._on_docs_taken()
	find_kind(Enemy.Kind.OFFICER).take_damage(900.0, player.global_position, true)
	check("deserto: os dois segredos", 0 in main.mission.secrets and 1 in main.mission.secrets, str(main.mission.secrets))
	await _load_main()
	freeze(true)
	var officer := find_kind(Enemy.Kind.OFFICER)
	officer.call_finished.emit(officer)
	officer.take_damage(900.0, player.global_position, true)
	main.mission._on_docs_taken()
	check("deserto: depois do alarme não vale", main.mission.secrets.is_empty(), str(main.mission.secrets))

	Game.mission = 1
	await _load_main()
	freeze(true)
	freeze_armor(true)
	main.mission.tanks[0].take_damage(9999.0, player.global_position)
	main.mission.bunker.take_damage(9999.0, player.global_position)
	check("planície: os dois segredos", 0 in main.mission.secrets and 1 in main.mission.secrets, str(main.mission.secrets))
	await _load_main()
	freeze(true)
	freeze_armor(true)
	player.enter(main.mission.player_tank)
	main.mission.tanks[0].take_damage(9999.0, player.global_position)
	for g: AtGun in main.mission.guns.duplicate():
		g.take_damage(9999.0, player.global_position)
	main.mission.bunker.take_damage(9999.0, player.global_position)
	check("planície: de tanque e depois dos canhões não vale", main.mission.secrets.is_empty(), str(main.mission.secrets))

	Game.mission = 2
	await _load_main()
	freeze(true)
	freeze_armor(true)
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		if a is Flak or a is Sam:
			check("selva: ainda falta defesa", main.mission.secrets.is_empty())
			a.take_damage(9999.0, player.global_position)
	check("selva: defesas destruídas", main.mission.secrets == ([0] as Array[int]), str(main.mission.secrets))
	main.mission.step = JungleMission.Step.RETURN
	main.mission._send_interceptor()
	main.mission.interceptor.take_damage(9999.0, player.global_position)
	check("selva: duelo", 1 in main.mission.secrets)

	Game.mission = 3
	await _load_main()
	freeze_armor(true)
	check("mar: porta-aviões inteiro vale estrela", main.star_checks(true) == ([true, true, true] as Array[bool]))
	main.mission.ship.take_damage(9999.0, player.global_position)
	main.mission.last_secrets()
	check("mar: os dois segredos", 0 in main.mission.secrets and 1 in main.mission.secrets)
	main.mission.carrier.take_damage(1200.0, Vector3.ZERO)
	check("mar: porta-aviões ferido perde a estrela", main.star_checks(true) == ([true, true, false] as Array[bool]))
	await _load_main()
	main.mission.jet.drop_flares()
	await wait(0.2)
	main.mission.last_secrets()
	check("mar: com iscas não vale", main.mission.secrets.is_empty())

	Game.mission = 4
	Game.night = true
	await _load_main()
	freeze(true)
	place(ShadowMission.FUSE_BOX + Vector3(0, -1.2, 1.4), ShadowMission.FUSE_BOX)
	await wait(0.2)
	check("sombra: caixa do alarme", player.prompt.contains("cortar"), player.prompt)
	await shot("sombra_caixa")
	await hold("interact", 1.8)
	var before: int = main.enemies.size()
	check("sombra: linha cortada", main.mission.line_cut and main.mission.secrets == ([1] as Array[int]))
	main.enemies[1].alarm_raised.emit(main.enemies[1])
	check("sombra: alarme sem reforços custa só a estrela", main.enemies.size() == before and main.mission.alarm and not main.star_checks(true)[2])
	main.mission.last_secrets()
	check("sombra: fantasma", 0 in main.mission.secrets)
	Game.night = false


## Só com vídeo: fotografa as telas da carreira, vazias e com progresso.
func _career_views() -> void:
	var hud: Hud = main.hud
	for full: bool in [false, true]:
		fresh_career()
		var tag := "cheia" if full else "nova"
		if full:
			Progress.record_mission(0, false, true, 262.0, {"kills": 61, "headshots": 27, "wrecks": 12, "shots": 480, "hits": 171}, {"level": 2, "stars": 3, "secrets": [0]})
			Progress.record_mission(1, false, true, 380.0, {"kills": 20, "wrecks": 12}, {"level": 1, "stars": 1})
			Progress.record_mission(2, true, true, 340.0, {"kills": 12, "wrecks": 9}, {"level": 1, "stars": 2, "secrets": [1]})
			Progress.find_dossier(0, 0)
			Progress.find_dossier(2, 1)
			Progress.buy("arma_1", 800)
			Progress.buy("cinto", 900, 1)
		get_tree().paused = true
		hud.show_title()
		await _snap("carreira_inicio_" + tag)
		for i in [0, 3, 4]:
			Game.night = i != 3
			hud.show_briefing(i)
			await _snap("carreira_instrucoes_%d_%s" % [i, tag])
		Game.night = false
		hud.open_panel(BasePanels.store())
		await _snap("carreira_loja_" + tag)
		hud.hide_menu()
		for tab in BasePanels.TABS.size():
			var p := BasePanels.records()
			p._fill_records(tab)
			hud.open_panel(p)
			await _snap("carreira_aba_%d_%s" % [tab, tag])
			hud.hide_menu()
		hud.open_panel(BasePanels.missions())
		await _snap("carreira_mapa_" + tag)
		hud.hide_menu()
		var bench := BasePanels.bench(0)
		hud.open_panel(bench)
		bench._pick_part(1, "cano")
		await _snap("carreira_bancada_" + tag)
		hud.hide_menu()
	get_tree().paused = false
	main.world.interior.refresh_records()
	place(Vector3(-6.5, 6.05, 13.5), Vector3(-4.2, 7.4, 8.6))
	await wait(0.6)
	await shot("carreira_arsenal")
	place(Vector3(-5.8, 6.05, 19.6), main.world.interior.gun_spots[1])
	await wait(0.4)
	await shot("carreira_parede")
	place(Vector3(7, 6.05, 24.6), main.world.interior.cabinet)
	await wait(0.4)
	await shot("carreira_medalheiro")
	place(Vector3(5.6, 6.05, 30.6), Vector3(5.6, 7.9, 33.8))
	await wait(0.4)
	await shot("carreira_mural")
	Game.mission = 0
	fresh_career()
	await _load_main()
	freeze(true)
	main._pause()
	await _snap("carreira_pausa")
	main._resume()
	main._kills = 22
	main._headshots = 5
	main._wrecks = 2
	Game.difficulty = 2
	main.mission.secrets.assign([0, 1])
	main._finish(true)
	await get_tree().create_timer(1.0, true).timeout
	await _snap("carreira_resultado")
	Game.difficulty = 1


## Só com vídeo: refaz as imagens dos cartões de missão e fotografa a tela inicial.
func _title_views() -> void:
	for i in MissionList.ALL.size():
		if "--only-quarantine" in OS.get_cmdline_user_args() and i != 6:
			continue
		if "--only-city" in OS.get_cmdline_user_args() and i != 5:
			continue
		Game.mission = i
		Game.night = MissionList.ALL[i].get("night_only", false)
		await _load_main()
		freeze(true)
		if i in [1, 2, 3]:
			freeze_armor(true)
		var w: World = main.world
		var from := Vector3(-6, 3.2, 6)
		var to := Vector3(-3, 3.2, -30)
		match i:
			1:
				to = main.mission.player_tank.global_position + Vector3(0, 1.6, 0)
				from = to + Vector3(-7, 1.6, -9)
			2:
				main.mission.chopper.global_position = w.ground(-20, 90, 48)
				main.mission.chopper.reset_physics_interpolation()
				to = main.mission.chopper.global_position + Vector3(0, 0.5, 0)
				from = to + Vector3(-11, 3, -14)
			3:
				to = main.mission.jet.center() + Vector3(0, 0.6, 0)
				from = to + Vector3(-9, 2.5, -13)
			4:
				from = Vector3(-2, 3.4, 52)
				to = Vector3(-1, 3.2, 0)
			5:
				from = Vector3(5.3, 4.1, 28)
				to = Vector3(-7, 4, 6)
			6:
				var m := main.mission as QuarantineMission
				for e: Enemy in main.enemies:
					e.hide()
				m.island.lab_lights.show()
				for k in 3:
					var form := [Infected.Stage.RUNNER, Infected.Stage.ZERO, Infected.Stage.SCREAMER]
					var z := m._spawn(form[k], QuarantineWorld.LAB + Vector3((k-1)*3,0,10-abs(k-1)))
					z.rotation.y = PI
					z.body.pose(0,z.stage,0,0.26 if k==1 else 0.0,0,0)
					z.set_physics_process(false)
				from = QuarantineWorld.LAB + Vector3(4,1.2,20)
				to = QuarantineWorld.LAB + Vector3(0,2.2,10)
		main.hud.visible = false
		player.visible = false
		var eye := Camera3D.new()
		main.add_child(eye)
		eye.far = w.view_distance
		eye.fov = 55.0
		eye.look_at_from_position(from, to)
		eye.make_current()
		await wait(0.6)
		if DisplayServer.get_name() == "headless":
			continue
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var size := image.get_size()
		var tall := int(size.x * 0.4)
		image = image.get_region(Rect2i(0, (size.y - tall) / 2, size.x, tall))
		image.resize(700, 280, Image.INTERPOLATE_LANCZOS)
		image.save_jpg("res://images/missions/%d.jpg" % i, 0.9)
	if "--only-city" in OS.get_cmdline_user_args() or "--only-quarantine" in OS.get_cmdline_user_args():
		return
	for sound: String in ["ui_hover", "ui_press"]:
		Sfx.stream(sound).save_to_wav("res://tests/out/%s.wav" % sound)
	Game.mission = Game.BASE
	Game.night = false
	fresh_career()
	for full: bool in [false, true]:
		await _load_main()
		if full:
			Progress.record_mission(0, false, true, 262.0, {"kills": 61}, {"level": 2, "stars": 3})
			Progress.record_mission(1, false, true, 380.0, {"kills": 20}, {"level": 1, "stars": 1})
		get_tree().paused = true
		main.hud.show_title()
		main.mission.title_view()
		await _snap("inicio_" + ("cheia" if full else "nova"))
		if full:
			var over := InputEventMouseMotion.new()
			over.position = main.hud.screen.cards.get_child(3).get_global_rect().position + Vector2(60, 60)
			over.global_position = over.position
			get_viewport().push_input(over, true)
			main.hud.screen.starts[2][false].grab_focus()
			await _snap("inicio_foco")
			main.hud.show_briefing(2)
			await _snap("inicio_instrucoes")


func _snap(file: String) -> void:
	await get_tree().create_timer(0.25, true).timeout
	await shot(file)
