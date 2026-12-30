class_name TrainingTarget
extends Armor
## Alvo do treino de veículos: um tanque de madeira que sai do chão, corre no trilho e some com um tiro.
## Só cede a canhão, foguete e míssil, para a metralhadora não fazer o trabalho deles.

const WOOD := Color("a98a58")
const INK := Color("b8392b")
const PALE := Color("eee9d5")
## Quanto desce para ficar escondido no fosso.
const SUNK := 2.7

## Direção, meia extensão e velocidade no trilho; parado com `reach` zero.
var along := Vector3.BACK
var reach := 0.0
var pace := 0.0
## Segundos para se levantar de novo; zero fica no chão.
var comeback := 0.0

var _mid := Vector3.ZERO
var _off := 0.0
var _way := 1.0
var _rise := 0.0
var _down := 0.0


func _ready() -> void:
	team = Team.ENEMY
	max_health = 100.0
	directional = false
	soft = true
	super()
	collision_mask = 0
	_mid = position
	_off = randf_range(-0.7, 0.7) * reach
	_way = 1.0 if randf() < 0.5 else -1.0
	model.position.y = -SUNK


func _physics_process(delta: float) -> void:
	if not alive:
		_down += delta
		if comeback > 0.0 and _down >= comeback:
			stand()
	_rise = move_toward(_rise, 1.0 if alive else 0.0, delta * (2.2 if alive else 4.0))
	model.position.y = -SUNK * (1.0 - _rise)
	if reach <= 0.0 or not alive:
		velocity = Vector3.ZERO
		return
	_off += _way * pace * delta
	if absf(_off) >= reach:
		_off = _way * reach
		_way = -_way
	velocity = along * _way * pace
	position = _mid + along * _off


func stand() -> void:
	alive = true
	health = max_health
	_down = 0.0
	collision_layer = Game.LAYER_VEHICLE
	add_to_group("armor")
	Sfx.play_at("ping", center(), -8.0)


func _destroy() -> void:
	alive = false
	_down = 0.0
	remove_from_group("armor")
	collision_layer = 0
	Fx.root.impact(center(), Vector3.UP, WOOD)
	Sfx.play_at("crack", center(), 2.0)
	destroyed.emit(self)


## Tábuas recortadas em forma de tanque, com um alvo pintado dos quatro lados.
func _build() -> void:
	Kit.box(model, Vector3(3.4, 1.1, 4.4), Vector3(0, 0.85, 0), WOOD)
	for x: float in [-1.5, 1.5]:
		Kit.box(model, Vector3(0.6, 0.75, 4.9), Vector3(x, 0.45, 0), WOOD.darkened(0.45))
	Kit.box(model, Vector3(2.3, 0.85, 2.4), Vector3(0, 1.8, 0.2), WOOD.lightened(0.08))
	Kit.cylinder(model, 0.11, 0.11, 2.6, Vector3(0, 1.85, -2.2), WOOD.darkened(0.45), Vector3(PI / 2.0, 0, 0))
	for yaw: float in [0.0, PI / 2.0, PI, -PI / 2.0]:
		var face := Basis(Vector3.UP, yaw)
		var out := 2.24 if absf(face.z.z) > 0.5 else 1.74
		for ring: Array in [[0.62, INK], [0.42, PALE], [0.2, INK]]:
			Kit.cylinder(model, ring[0], ring[0], 0.05, face * Vector3(0, 0.95, out + 0.05 - ring[0] * 0.06), ring[1],
				face.get_euler() + Vector3(PI / 2.0, 0, 0), 14)
	var hull := BoxShape3D.new()
	hull.size = Vector3(3.6, 2.2, 5.0)
	Kit.collider(self, hull, Vector3(0, 1.15, 0))
