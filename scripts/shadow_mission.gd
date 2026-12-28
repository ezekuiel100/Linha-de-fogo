class_name ShadowMission
extends Mission
## Infiltração solo. O primeiro grito chama uma dupla, mas a extração continua possível.

const NAMES := ["Oeste", "Leste"]

var alarm := false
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
	for guard: Enemy in main.enemies:
		guard.alarm_raised.connect(_raise_alarm)
	_hud.night_vision_changed.connect(_refresh)
	_refresh(_hud.night_vision_on())


func _check_visor() -> String:
	return "" if _hud.night_vision_on() else "[N] Ligue o visor para copiar os dados"


func _raise_alarm(guard: Enemy) -> void:
	if alarm or main.finished:
		return
	alarm = true
	_world.alarm_lights.show()
	send_backup(guard)
	Sfx.play("beep")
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
		title += "   [N] Localizar terminais"
	_hud.set_objectives(title, goals)
