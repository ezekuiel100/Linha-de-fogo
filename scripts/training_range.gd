class_name TrainingRange
extends Node3D
## Alvos do campo de treinamento, o desafio cronometrado e o placar. A origem fica na linha de tiro,
## com os alvos em -Z.

signal finished(score: int, record: bool, medals: Array[String])

const TIME := 45.0
const COUNTDOWN := 3.0
## Distância, posição no trilho, meia largura do percurso, velocidade e pontos.
const TARGETS: Array[Dictionary] = [
	{"dist": 10.0, "x": -4.0, "reach": 0.0, "pace": 0.0, "worth": 10},
	{"dist": 10.0, "x": 3.5, "reach": 2.0, "pace": 1.0, "worth": 10},
	{"dist": 20.0, "x": -5.5, "reach": 3.2, "pace": 1.7, "worth": 20},
	{"dist": 21.5, "x": 4.5, "reach": 4.0, "pace": 2.2, "worth": 20},
	{"dist": 35.0, "x": 0.0, "reach": 9.0, "pace": 3.0, "worth": 35},
	{"dist": 37.0, "x": -5.0, "reach": 4.0, "pace": 1.4, "worth": 35},
	{"dist": 55.0, "x": 5.0, "reach": 4.5, "pace": 2.0, "worth": 50},
	{"dist": 55.0, "x": -5.0, "reach": 0.0, "pace": 0.0, "worth": 50},
]

var targets: Array[PracticeTarget] = []
## Tempo que falta no desafio; zero no treino livre.
var left := 0.0
var countdown := 0.0
var score := 0
var downs := 0

var _board: Label3D


func _ready() -> void:
	for data in TARGETS:
		var t := PracticeTarget.new()
		t.position = Vector3(data.x, 0, -data.dist)
		t.reach = data.reach
		t.pace = data.pace
		t.worth = data.worth
		t.dropped.connect(_on_dropped)
		targets.append(t)
		add_child(t)
	_build_board()


func running() -> bool:
	return left > 0.0 or countdown > 0.0


func start() -> void:
	score = 0
	downs = 0
	left = 0.0
	countdown = COUNTDOWN
	for t in targets:
		t.stand()
	Sfx.play("beep", -6.0, 0.0)


func cancel() -> void:
	left = 0.0
	countdown = 0.0
	_pace(1.0)


func _physics_process(delta: float) -> void:
	if countdown > 0.0:
		var before := ceili(countdown)
		countdown -= delta
		if countdown <= 0.0:
			left = TIME
			_pace(1.5)
			Sfx.play("beep", -2.0, 0.0, 1.6)
		elif ceili(countdown) != before:
			Sfx.play("beep", -6.0, 0.0)
	elif left > 0.0:
		left -= delta
		if left <= 0.0:
			_finish()
	_refresh()


func _pace(hurry: float) -> void:
	for t in targets:
		t.hurry = hurry


func _finish() -> void:
	left = 0.0
	_pace(1.0)
	var record := score > Progress.range_best
	var medals := Progress.record_range(score)
	Sfx.play("win" if record else "done", -4.0, 0.0)
	finished.emit(score, record, medals)


func _on_dropped(t: PracticeTarget, head: bool) -> void:
	if left > 0.0:
		downs += 1
		score += t.worth * (2 if head else 1)


## Placar pendurado sobre a linha de tiro.
func _build_board() -> void:
	var at := Vector3(0, 4.7, -3.0)
	Kit.box(self, Vector3(7.6, 1.7, 0.2), at, Color(0.09, 0.11, 0.12))
	Kit.box(self, Vector3(7.8, 0.1, 0.26), at + Vector3(0, 0.88, 0), Color(0.45, 0.48, 0.5))
	Kit.box(self, Vector3(7.8, 0.1, 0.26), at - Vector3(0, 0.88, 0), Color(0.45, 0.48, 0.5))
	for x: float in [-3.0, 3.0]:
		Kit.box(self, Vector3(0.08, 0.5, 0.08), at + Vector3(x, 1.1, 0), Color(0.3, 0.33, 0.35))
	_board = Label3D.new()
	_board.font_size = 110
	_board.pixel_size = 0.005
	_board.line_spacing = -14.0
	_board.outline_size = 0
	_board.modulate = Color(1.0, 0.72, 0.3)
	_board.position = at + Vector3(0, 0, 0.12)
	add_child(_board)
	_refresh()


func _refresh() -> void:
	if countdown > 0.0:
		_board.text = "PREPARE-SE\n%d" % ceili(countdown)
	elif left > 0.0:
		_board.text = "%02d s     %d pontos" % [ceili(left), score]
	else:
		_board.text = "TREINO LIVRE\nRecorde  %d" % Progress.range_best
