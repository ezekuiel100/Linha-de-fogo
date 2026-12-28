class_name Mission
extends Node
## Base das missões: acesso à partida e ferramentas comuns.
## Cada roteiro fica no arquivo *_mission.gd correspondente.

## A que distância do oficial surgem os reforços que ele pede.
const BACKUP_DIST := 45.0

signal completed
signal objective_done
## Fim por outro motivo que não a morte do jogador.
signal failed

## Partida (main.gd), definida antes de entrar na cena.
var main: Node

## Objetivos secretos cumpridos nesta partida; só contam para a carreira com a vitória.
var secrets: Array[int] = []
## Ligado quando algum inimigo consegue gritar ou pedir reforços.
var alarmed := false
## Objetivos cumpridos: o relógio para enquanto a cena final termina.
var settled := false

var _player: Player
var _hud: Hud
## Quem vem quando um oficial chama.
var _backup: Array[Enemy.Kind] = [Enemy.Kind.SOLDIER, Enemy.Kind.SOLDIER]


func _ready() -> void:
	_player = main.player
	_hud = main.hud
	_begin()


## Prepara os objetivos; o mapa e os personagens já existem.
func _begin() -> void:
	pass


## Cumpre o objetivo secreto `index` da lista em secrets.gd. Repetir não faz nada.
func reveal(index: int) -> void:
	if index in secrets or main.finished:
		return
	secrets.append(index)
	Sfx.play("done", -4.0, 0.0, 1.25)
	# Espera o aviso do próprio objetivo passar.
	_after(1.6, func() -> void:
		_hud.banner("Objetivo secreto: %s" % Secrets.ALL[Game.mission].secrets[index].title))


## Segredos que só se decidem no fim, chamados na vitória.
func last_secrets() -> void:
	pass


## Inimigo comum morto. `called` diz se ele já tinha conseguido reforços.
func enemy_down(_enemy: Enemy, _called: bool) -> void:
	pass


func victory_text() -> String:
	return MissionList.ALL[Game.mission].won


## Reforços pedidos por um oficial: surgem em volta dele, longe e fora da vista do jogador.
## Devolve se alguém veio.
func send_backup(officer: Enemy) -> bool:
	if not _player.alive:
		return false
	var world: World = main.world
	var map := world.get_world_3d().navigation_map
	var eye := _player.camera.global_position
	var best := officer.global_position
	var best_score := -INF
	for i in 16:
		var o := Vector2.from_angle(TAU * i / 16.0) * BACKUP_DIST
		var p := NavigationServer3D.map_get_closest_point(map,
			world.ground(officer.global_position.x + o.x, officer.global_position.z + o.y))
		var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3(0, 1.5, 0), Game.LAYER_SIGHT)
		var hidden := not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		var score := p.distance_to(eye) + (200.0 if hidden else 0.0)
		if score > best_score:
			best_score = score
			best = p
	for i in _backup.size():
		_spawn_hunter(best + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), _backup[i])
	return true


## Inimigo que já chega procurando o jogador.
func _spawn_hunter(near: Vector3, kind := Enemy.Kind.SOLDIER) -> void:
	var world: World = main.world
	var e := Enemy.new()
	e.hunter = true
	e.kind = kind
	e.position = NavigationServer3D.map_get_closest_point(
		world.get_world_3d().navigation_map, world.ground(near.x, near.z))
	main.add_enemy(e)


## Dois soldados para operar o canhão, que já precisa estar em cena.
func _man(gun: CrewedGun, stationary := false) -> void:
	for i in gun.seats.size():
		var e := Enemy.new()
		e.stationary = stationary
		gun.enlist(e)
		main.add_enemy(e)


func _add(pos: Vector3, radius: float, action: String, hold: float, done: Callable) -> Interactable:
	var it := Interactable.new(pos, radius, action, hold)
	if done.is_valid():
		it.used.connect(done)
	_player.interactables.append(it)
	return it


## O temporizador para junto com o jogo na pausa.
func _after(seconds: float, action: Callable) -> void:
	create_tween().tween_callback(action).set_delay(seconds)
