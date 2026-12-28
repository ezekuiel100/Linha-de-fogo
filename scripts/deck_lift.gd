class_name DeckLift
extends AnimatableBody3D
## Elevador de aeronaves: leva o jogador entre o convés e o hangar.

const SPEED := 1.9
## Tempo entre chamar e começar a andar, para dar tempo de subir na plataforma.
const DELAY := 1.8
const THICK := 0.5

## Altura do topo da plataforma em cada andar.
var high := 17.0
var low := 6.0
var size := Vector2(11, 14)
var player: Player

var _goal := 0.0
var _wait := 0.0
var _beep := 0.0
var _sound := AudioStreamPlayer3D.new()


func _ready() -> void:
	collision_layer = Game.LAYER_WORLD
	collision_mask = 0
	sync_to_physics = true
	_goal = high
	position.y = high
	Kit.solid_box(self, Vector3(size.x - 0.12, THICK, size.y - 0.12), Vector3(0, -THICK / 2.0, 0), Color(0.24, 0.26, 0.28))
	# Faixa de perigo em volta: blocos amarelos e pretos alternados.
	for side in 4:
		var along := size.x if side % 2 == 0 else size.y
		var out := (size.y if side % 2 == 0 else size.x) / 2.0 - 0.35
		var turn := Basis(Vector3.UP, side * PI / 2.0)
		var n := int(along / 0.8)
		for i in n:
			var p := turn * Vector3((i - (n - 1) / 2.0) * along / n, 0.005, out)
			Kit.box(self, Vector3(along / n * 0.96, 0.02, 0.4), p, Color(0.88, 0.66, 0.16) if i % 2 == 0 else Color(0.1, 0.1, 0.1), Vector3(0, side * PI / 2.0, 0))
	_sound.stream = Sfx.stream("engine")
	_sound.bus = Settings.EFFECTS
	_sound.unit_size = 8.0
	_sound.volume_db = -6.0
	_sound.pitch_scale = 0.6
	add_child(_sound)


func moving() -> bool:
	return _wait > 0.0 or not is_equal_approx(position.y, _goal)


func is_down() -> bool:
	return position.y < (high + low) / 2.0


func toggle() -> void:
	if moving():
		return
	_goal = high if is_down() else low
	_wait = DELAY


func _physics_process(delta: float) -> void:
	if not moving():
		if _sound.playing:
			_sound.stop()
			Sfx.play_at("impact", global_position, 2.0)
		return
	_beep -= delta
	if _beep <= 0.0:
		_beep = 0.8
		Sfx.play_at("beep", global_position, -4.0)
	if _wait > 0.0:
		_wait -= delta
		return
	if _blocked():
		return
	if not _sound.playing:
		_sound.play()
	position.y = move_toward(position.y, _goal, SPEED * delta)


## Alguém embaixo da plataforma: espera a pessoa sair.
func _blocked() -> bool:
	if player == null or _goal > position.y:
		return false
	var p := player.global_position - global_position
	return absf(p.x) < size.x / 2.0 + 0.4 and absf(p.z) < size.y / 2.0 + 0.4 and p.y < -THICK
