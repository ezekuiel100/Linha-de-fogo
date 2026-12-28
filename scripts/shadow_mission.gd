class_name ShadowMission
extends Mission
## Infiltração solo. O primeiro grito chama uma dupla, mas a extração continua possível.

const NAMES := ["Oeste", "Leste"]

## Caixa do alarme, na face de dentro do muro do norte.
const FUSE_BOX := Vector3(-14, 1.3, -27.6)

var alarm := false
## Sem a linha, o alarme ainda soa, mas ninguém de fora responde.
var line_cut := false
var _world: ShadowWorld
var _links: Array[Interactable] = []
var _escape: Interactable


func _begin() -> void:
	_world = main.world
	for i in _world.terminals.size():
		var link := _add(_world.terminals[i], 1.9, "copiar dados", 2.0, _copy.bind(i))
		link.blocked = _check_visor
		_links.append(link)
	_escape = _add(ShadowWorld.EXIT, 2.4, "embarcar no caminhão", 0.6, _leave)
	_escape.enabled = false
	_build_fuse_box()
	for guard: Enemy in main.enemies:
		guard.alarm_raised.connect(_raise_alarm)
	_hud.night_vision_changed.connect(_refresh)
	Settings.keys_changed.connect(func() -> void: _refresh(_hud.night_vision_on()))
	_refresh(_hud.night_vision_on())


func _build_fuse_box() -> void:
	var box := Node3D.new()
	box.position = FUSE_BOX
	_world.add_child(box)
	Kit.box(box, Vector3(0.7, 0.9, 0.22), Vector3.ZERO, ShadowWorld.STEEL)
	Kit.box(box, Vector3(0.56, 0.76, 0.03), Vector3(0, 0, 0.12), ShadowWorld.RUST)
	Kit.box(box, Vector3(0.06, 1.6, 0.06), Vector3(0, 1.2, 0), World.METAL)
	var lamp := Kit.box(box, Vector3.ONE * 0.08, Vector3(0.18, 0.26, 0.15), Color.RED)
	lamp.material_override = Kit.mat(Color(1.0, 0.15, 0.1), 3.0)
	var cut := _add(FUSE_BOX + Vector3(0, 0, 0.3), 1.8, "cortar a linha do alarme", 1.5, func() -> void: pass)
	cut.used.connect(func() -> void:
		cut.enabled = false
		line_cut = true
		lamp.hide()
		Sfx.play("click")
		reveal(1))


func last_secrets() -> void:
	if main.kills() == 0:
		reveal(0)


func _check_visor() -> String:
	return "" if _hud.night_vision_on() else Settings.hint("[{night_vision}] Ligue o visor para copiar os dados")


func _raise_alarm(guard: Enemy) -> void:
	if alarm or main.finished:
		return
	alarm = true
	_world.alarm_lights.show()
	Sfx.play("beep")
	if line_cut:
		_hud.banner("Alarme! Com a linha cortada, ninguém virá")
	else:
		send_backup(guard)
		_hud.banner("Alarme! Reforços a caminho")
	_refresh(_hud.night_vision_on())


func _copy(i: int) -> void:
	_links[i].enabled = false
	_world.screens[i].material_override = Kit.mat(ShadowWorld.GREEN, 1.5)
	_escape.enabled = _links.all(func(link: Interactable) -> bool: return not link.enabled)
	objective_done.emit()
	Sfx.play("done", -4.0, 0.0)
	_hud.banner("Volte ao caminhão de extração" if _escape.enabled else "Dados copiados · Falta um terminal")
	_refresh(_hud.night_vision_on())


func _leave() -> void:
	_escape.enabled = false
	_hud.markers.clear()
	_hud.banner("")
	completed.emit()


func victory_text() -> String:
	return super.victory_text() if alarm else "Dados recuperados sem disparar o alarme."


func _refresh(visor: bool) -> void:
	var title := "INFILTRAÇÃO · ALARME DISPARADO" if alarm else "INFILTRAÇÃO · SEM ALARME"
	_hud.markers.clear()
	if _escape.enabled:
		_hud.set_objectives(title, [{"text": "Embarque no caminhão", "done": false}])
		_hud.markers.append({"pos": ShadowWorld.EXIT + Vector3.UP * 2, "text": "Extração"})
		return
	var goals: Array[Dictionary] = []
	for i in _links.size():
		var link := _links[i]
		goals.append({"text": "Copie os dados · " + NAMES[i], "done": not link.enabled})
		if visor and link.enabled:
			_hud.markers.append({"pos": link.pos + Vector3.UP, "text": "Terminal " + NAMES[i]})
	if not visor:
		title += Settings.hint("   [{night_vision}] Localizar terminais")
	_hud.set_objectives(title, goals)
