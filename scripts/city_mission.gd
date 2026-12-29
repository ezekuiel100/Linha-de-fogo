class_name CityMission
extends Mission
## O embarque é individual. O jogador pode ir e voltar ou trazer todos de uma vez.

const NAMES := ["Rosa", "Bento", "Íris"]
const SHIRTS := [Color("edac34"), Color("34a795"), Color("bb74cb")]

var civilians: Array[Hostage] = []
var aboard := 0
var freed := 0
var _refresh_in := 0.0


func _begin() -> void:
	for i in CityWorld.SITES.size():
		var site := CityWorld.SITES[i]
		var civil := Hostage.new(SHIRTS[i])
		civil.appearance = i
		civil.player = _player
		civil.position = site.center + site.offset
		civil.rotation.y = PI
		civil.exit_point = CityWorld.EXIT
		civil.wounded.connect(_wounded.bind(i))
		civil.boarded.connect(_boarded.bind(i))
		civilians.append(civil)
		main.world.add_child(civil)
		civil.rescue = _add(civil.chest(), 1.9, "libertar " + NAMES[i], 1.2, _free_civil.bind(i))
	_refresh()


func _free_civil(i: int) -> void:
	if main.finished or civilians[i].pose != Crew.Pose.CAPTIVE:
		return
	civilians[i].follow()
	freed += 1
	if freed == civilians.size() and aboard == 0:
		reveal(0)
	var message := "%s está seguindo você" % NAMES[i]
	if freed == civilians.size():
		message += ". Volte ao caminhão"
	_hud.banner(message)
	Sfx.play("done", -4.0, 0.0)
	objective_done.emit()
	_refresh()


func _wounded(i: int) -> void:
	if main.finished:
		return
	if civilians[i].health <= 0:
		_hud.banner("%s morreu. Resgate fracassado" % NAMES[i])
		failed.emit()
	else:
		_hud.banner("%s está sob fogo! Procure cobertura" % NAMES[i])
	_refresh()


func _boarded(i: int) -> void:
	if main.finished:
		return
	aboard += 1
	_refresh()
	if aboard == civilians.size():
		settled = true
		_hud.banner("Todos a salvo!")
		completed.emit()
	else:
		Sfx.play("swap", 0.0)
		_hud.banner("%s embarcou · %d de %d a salvo" % [NAMES[i], aboard, civilians.size()])


func last_secrets() -> void:
	if civilians.all(func(c: Hostage) -> bool: return c.health == Hostage.MAX_HEALTH):
		reveal(1)


func _process(delta: float) -> void:
	if main.finished:
		return
	_refresh_in -= delta
	if _refresh_in <= 0.0:
		_refresh()


func _refresh() -> void:
	_refresh_in = 0.2
	var goals: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	var line := 0
	for i in civilians.size():
		var c := civilians[i]
		var status: String = CityWorld.SITES[i].title
		if c.aboard:
			status = "A salvo"
		elif c.health <= 0.0:
			status = "Sem vida"
		elif c.pose == Crew.Pose.CAPTIVE:
			if c.global_position.distance_to(_player.global_position) > c.rescue.radius:
				marks.append({"pos": c.position + Vector3.UP * 2.2, "text": status})
		else:
			c.spacing = 1.9 + line * 1.2
			line += 1
			var dist := c.global_position.distance_to(_player.global_position)
			status = "Seguindo · %d m" % roundi(dist)
			if dist > 10.0:
				marks.append({"pos": c.position + Vector3.UP * 2.2, "text": NAMES[i], "color": Hud.FRIEND})
		if not c.aboard and c.health > 0.0 and c.health < Hostage.MAX_HEALTH:
			status += " · %d%%" % ceili(c.health)
		goals.append({"text": "%s · %s" % [NAMES[i], status], "done": c.aboard})
	var title := "LIBERTE OS REFÉNS" if freed < civilians.size() else "VOLTE AO CAMINHÃO"
	if aboard == civilians.size():
		title = "RESGATE CONCLUÍDO"
	if line:
		marks.append({"pos": CityWorld.EXIT + Vector3.UP * 2.1, "text": "Extração", "color": CityWorld.GREEN})
		if _player.global_position.distance_to(CityWorld.EXIT) <= Hostage.PICKUP_RANGE:
			title = "AGUARDE O EMBARQUE"
	_hud.set_objectives("%s   /   %d DE %d A SALVO" % [title, aboard, civilians.size()], goals, 376)
	_hud.markers = marks
