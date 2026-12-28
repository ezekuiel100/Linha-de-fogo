extends RefCounted
## Voo de transporte com rumo fixo. Coordenadas relativas ao heliponto ou à zona de pouso.

const EXIT := 135.0
const APPROACH := 82.0
const LIFT := 16.0
const CRUISE := 24.0
const RADIUS := 4.0

var outbound: bool
var offset := Vector3.ZERO
var velocity := Vector3.ZERO
var complete := false
var cleared := false
var distance: float


func _init(departing: bool) -> void:
	outbound = departing
	if not outbound:
		offset = Vector3(0, 38, APPROACH)
	distance = EXIT if outbound else APPROACH


func advance(delta: float) -> void:
	if complete:
		return
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var climb := Input.get_axis("crouch", "jump") * Chopper.CLIMB
	if outbound:
		# Libera o voo horizontal acima dos hangares e das copas das árvores.
		if offset.y >= LIFT:
			cleared = true
		if not cleared:
			stick = Vector2.ZERO
	else:
		# Reduz a velocidade perto da zona e estabiliza sobre o centro para o pouso.
		stick *= lerpf(0.2, 1.0, smoothstep(5, 44, distance))
		if distance <= RADIUS:
			stick = Vector2.ZERO
			velocity.x = 0
			velocity.z = 0
		climb = maxf(climb, -offset.y - 1.2)
	var wish := Vector3(stick.x * Chopper.SIDE, climb, stick.y * Chopper.SPEED)
	velocity = velocity.move_toward(wish, 32.0 * delta)
	offset += velocity * delta
	var requested := offset
	offset.x = clampf(offset.x, -20, 20)
	if outbound:
		offset.z = clampf(offset.z, -EXIT, 0)
		offset.y = clampf(offset.y, LIFT if cleared else 0.0, Chopper.CEILING)
		distance = EXIT + offset.z
		complete = distance <= 0 and offset.y >= CRUISE
	else:
		offset.z = clampf(offset.z, 0, APPROACH)
		if distance <= RADIUS:
			offset.x = move_toward(offset.x, 0, 6 * delta)
			offset.z = move_toward(offset.z, 0, 6 * delta)
		distance = Vector2(offset.x, offset.z).length()
		# Margem sobre as dunas na entrada e sobre pedras fora da zona.
		var floor_y := 8.0 * smoothstep(0, RADIUS, distance) + 18.0 * smoothstep(56, APPROACH, offset.z)
		offset.y = clampf(offset.y, floor_y, Chopper.CEILING)
		complete = distance == 0 and offset.y <= 0
	# Não acumule velocidade contra os limites do corredor.
	for axis in 3:
		if complete or offset[axis] != requested[axis]:
			velocity[axis] = 0


func progress() -> float:
	if outbound:
		return 0.1 * minf(offset.y / CRUISE, 1) + 0.45 * (1.0 - distance / EXIT)
	return 0.1 + 0.5 * (1.0 - minf(distance / APPROACH, 1)) + 0.3 * (1.0 - minf(offset.y / 38, 1))


func instruction() -> String:
	if outbound:
		if offset.y < CRUISE:
			return "Suba até %d m" % CRUISE
		return "Avance até a saída da ilha"
	if distance <= RADIUS:
		return "Desça para desembarcar"
	if absf(offset.x) > RADIUS:
		return "Voe para a esquerda" if offset.x > 0 else "Voe para a direita"
	return "Avance até a zona de pouso"
