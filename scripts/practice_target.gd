class_name PracticeTarget
extends AnimatableBody3D
## Alvo do campo de treinamento: corre em um trilho, mostra o dano de cada tiro, cai e volta.
## Aguenta o mesmo que um soldado comum, para servir de comparação entre as armas.

signal dropped(target: PracticeTarget, head: bool)

const HEALTH := 100.0
const DOWN_TIME := 1.5
const HEAD_Y := 1.42

## Pontos por derrubar; na cabeça vale o dobro.
var worth := 10
## Meia largura do trilho e velocidade no treino livre.
var reach := 0.0
var pace := 1.0
## O desafio acelera todos os alvos.
var hurry := 1.0
var health := HEALTH

var _board := Node3D.new()
var _mid := 0.0
var _way := 1.0
var _down := 0.0
var _tilt := 0.0


func _ready() -> void:
	add_to_group("practice")
	collision_layer = Game.LAYER_ENEMY
	collision_mask = 0
	sync_to_physics = false
	_mid = position.x
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.62, 1.0, 0.12)
	Kit.collider(self, shape, Vector3(0, 0.92, 0))
	var head := BoxShape3D.new()
	head.size = Vector3(0.3, 0.38, 0.12)
	Kit.collider(self, head, Vector3(0, 1.61, 0))

	var steel := Color(0.3, 0.33, 0.35)
	Kit.box(self, Vector3(0.8, 0.2, 0.5), Vector3(0, 0.12, 0), steel)
	for x: float in [-0.28, 0.28]:
		Kit.cylinder(self, 0.09, 0.09, 0.56, Vector3(x, 0.09, 0), Color(0.12, 0.12, 0.13), Vector3(PI / 2.0, 0, 0), 9)
	_board.position.y = 0.24
	add_child(_board)
	var paper := Color(0.86, 0.8, 0.66)
	var ink := Color(0.16, 0.18, 0.2)
	for x: float in [-0.18, 0.18]:
		Kit.box(_board, Vector3(0.05, 0.4, 0.05), Vector3(x, 0.1, -0.04), steel)
	Kit.box(_board, Vector3(0.62, 0.98, 0.05), Vector3(0, 0.68, 0), ink)
	Kit.box(_board, Vector3(0.3, 0.38, 0.05), Vector3(0, 1.37, 0), ink)
	Kit.box(_board, Vector3(0.5, 0.84, 0.02), Vector3(0, 0.68, 0.026), paper)
	Kit.box(_board, Vector3(0.22, 0.28, 0.02), Vector3(0, 1.37, 0.026), Color(0.88, 0.42, 0.26))
	for ring: Array in [[0.19, Color(0.78, 0.25, 0.18)], [0.12, paper], [0.055, Color(0.78, 0.25, 0.18)]]:
		Kit.cylinder(_board, ring[0], ring[0], 0.02, Vector3(0, 0.8, 0.05 - ring[0] * 0.07), ring[1], Vector3(PI / 2.0, 0, 0), 14)


func is_head(at: Vector3) -> bool:
	return to_local(at).y > HEAD_Y


func is_up() -> bool:
	return _down <= 0.0


## Devolve se caiu com este tiro.
func take_hit(amount: float, head: bool) -> bool:
	if not is_up():
		return false
	health -= amount
	_show_number(amount, head)
	if health > 0.0:
		return false
	_down = DOWN_TIME
	collision_layer = 0
	Sfx.play_at("ping", global_position + Vector3.UP, -2.0)
	dropped.emit(self, head)
	return true


func stand() -> void:
	_down = 0.0
	health = HEALTH
	collision_layer = Game.LAYER_ENEMY


func _physics_process(delta: float) -> void:
	if _down > 0.0:
		_down -= delta * hurry
		if _down <= 0.0:
			stand()
	_tilt = move_toward(_tilt, 0.0 if is_up() else 1.0, delta * (4.0 if is_up() else 9.0))
	_board.rotation.x = -PI * 0.48 * _tilt
	if reach > 0.0 and is_up():
		position.x += _way * pace * hurry * delta
		if absf(position.x - _mid) >= reach:
			position.x = _mid + _way * reach
			_way = -_way


## O dano sobe do ponto atingido e some.
func _show_number(amount: float, head: bool) -> void:
	var l := Label3D.new()
	l.text = "%d" % roundi(amount)
	l.font_size = 64
	l.outline_size = 16
	# Do mesmo tamanho na tela a qualquer distância.
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = Color(1.0, 0.62, 0.2) if head else Color(0.96, 0.93, 0.85)
	Fx.root.add_child(l)
	l.global_position = global_position + Vector3(randf_range(-0.35, 0.35), 2.0, 0.1)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.7, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.5)
	tw.tween_callback(l.queue_free)
