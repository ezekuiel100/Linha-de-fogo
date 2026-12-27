extends RefCounted
## Poses no espaço da arma, amostradas pelos relógios de Weapon.
## t é a fração da recarga e cycle é a fração do intervalo entre tiros.

var offset := Vector3.ZERO
var tilt := Vector3.ZERO
var _g: Gun
var _shell_pose := 0.0
var _shell_hand := Transform3D.IDENTITY


static func _hold(t: float, start: float, grab: float, release: float, end: float) -> float:
	return smoothstep(start, grab, t) - smoothstep(release, end, t)


func pose(gun: Gun, delta: float, t: float, cycle: float, kick: float) -> void:
	_g = gun
	var g := gun
	offset = Vector3.ZERO
	tilt = Vector3.ZERO
	g.mag.position = Vector3.ZERO
	g.mag.visible = not g.shell_by_shell and (not g.rocket or g.ammo > 0)
	g.cover.rotation.x = 0.0
	g.slide.transform = Transform3D.IDENTITY
	g.left.transform = g.left.rest
	g.right.transform = g.right.rest
	g.right.index.rotation.y = -0.32 * kick
	g.held_grenade.hide()
	_shell_pose = move_toward(_shell_pose, 1.0 if g.shell_by_shell and t >= 0 else 0.0, delta * 7.5)
	match g.kind:
		Gun.Kind.PISTOL:
			g.slide.position.z = 0.035 * (1.0 if g.ammo == 0 else 1.0 - smoothstep(0.06, 0.58, cycle))
			if t >= 0:
				_pistol(t)
		Gun.Kind.SHOTGUN:
			_shotgun(t, cycle)
		Gun.Kind.SNIPER:
			if t >= 0:
				_sniper(t)
			else:
				_bolt(cycle)
		Gun.Kind.LAUNCHER:
			if t >= 0:
				_rocket(t)
		Gun.Kind.MACHINE_GUN:
			if t >= 0:
				_belt(t)
			else:
				g.mag.position.y = -0.005 * kick
		Gun.Kind.RIFLE:
			if t >= 0:
				_rifle(t)
			else:
				g.slide.position.z = 0.036 * (1.0 - smoothstep(0, 0.8, cycle))


func _raise(t: float, move: Vector3, turn: Vector3) -> void:
	var amount := _hold(t, 0.0, 0.2, 0.81, 1.0)
	offset = move * amount
	tilt = turn * amount


func _reach(at: Vector3, weight: float, angle := 0.0) -> void:
	var target := Transform3D(Basis(Vector3.RIGHT, angle), at)
	_g.left.transform = _g.left.transform.interpolate_with(target, weight)


## Sai pelo eixo do encaixe, cruza fora da tela e volta com o carregador cheio.
func _exchange(t: float, grip: Vector3, drop: Vector3, angle := 0.0) -> void:
	var out := _hold(t, 0.15, 0.3, 0.34, 0.53)
	var across := _hold(t, 0.2, 0.31, 0.39, 0.49)
	_g.mag.position = drop * out + Vector3(-0.115, -0.11, 0.045) * across
	_reach(grip + _g.mag.position, _hold(t, 0, 0.14, 0.57, 0.73), angle)


func _charge(t: float) -> void:
	_g.slide.position.z = 0.092 * _hold(t, 0.75, 0.825, 0.85, 0.89)
	_reach(Vector3(-0.083, 0.018, 0.012) + _g.slide.position, _hold(t, 0.6, 0.75, 0.85, 0.99))


func _rifle(t: float) -> void:
	_raise(t, Vector3(-0.052, 0.086, -0.04), Vector3(0.09, 0.39, -0.56))
	_exchange(t, Vector3(0, -0.121, -0.063), Vector3(0, -0.21, -0.032), -0.15)
	_charge(t)


func _pistol(t: float) -> void:
	_raise(t, Vector3(-0.055, 0.083, -0.075), Vector3(0.18, 0.44, -0.4))
	_exchange(t, Vector3(0, -0.166, 0.072), Vector3(0, -0.176, 0.039), 0.22)
	var back := 1.0 if _g.ammo == 0 else smoothstep(0.76, 0.825, t)
	_g.slide.position.z = 0.035 * (back - smoothstep(0.85, 0.89, t))
	_reach(Vector3(-0.01, -0.003, 0.044) + _g.slide.position, _hold(t, 0.61, 0.76, 0.85, 1.0), -0.45)


func _sniper(t: float) -> void:
	_raise(t, Vector3(-0.046, 0.064, -0.016), Vector3(0.065, 0.29, -0.48))
	_exchange(t, Vector3(0, -0.09, -0.05), Vector3(0, -0.235, 0))
	_bolt(inverse_lerp(0.54, 1.0, t))


func _bolt(t: float) -> void:
	var grip := _hold(t, 0.1, 0.24, 0.81, 0.97)
	var lift := _hold(t, 0.24, 0.35, 0.7, 0.81)
	var back := _hold(t, 0.35, 0.48, 0.54, 0.7)
	_g.slide.rotation.z = lift * 0.86
	_g.slide.position.z = back * _g.slide_travel
	var knob := _g.slide.transform * Vector3(0.068, -0.005, 0.13)
	var hand := Transform3D(Basis(Vector3.RIGHT, -0.48), knob + Vector3(0.008, 0.0, 0.012))
	_g.right.transform = _g.right.rest.interpolate_with(hand, grip)
	tilt.z += 0.21 * grip
	offset += Vector3(-0.042, 0.012, -0.035) * grip


func _shotgun(t: float, cycle: float) -> void:
	var pump := _hold(cycle, 0.29, 0.49, 0.54, 0.76)
	_g.slide.position.z = pump * _g.slide_travel
	_g.left.position.z += _g.slide.position.z
	offset = Vector3(-0.061, 0.059, -0.047) * _shell_pose
	tilt = Vector3(0.06, 0.28, -1.0) * _shell_pose + Vector3(-0.046, 0, 0.09) * pump
	if t < 0:
		_g.left.transform = _g.left.transform.interpolate_with(_shell_hand, _shell_pose)
		return
	# Entre cartuchos a mão volta à bolsa, sem desfazer a inclinação.
	var insert := smoothstep(0.18, 0.68, t)
	var shell := Vector3(-0.115, -0.26, 0.105).lerp(Vector3(0, -0.045, 0.021), insert)
	shell.z -= 0.09 * smoothstep(0.63, 0.84, t)
	_g.mag.visible = t > 0.14 and t < 0.84
	_g.mag.position = shell
	var palm := shell + Vector3(-0.009, -0.042, 0.003)
	palm = palm.lerp(Vector3(-0.133, -0.296, 0.111), smoothstep(0.76, 1.0, t))
	_shell_hand = Transform3D(Basis(Vector3.RIGHT, -PI / 2), palm)
	_g.left.transform = _g.left.rest.interpolate_with(_shell_hand, _shell_pose)


func _belt(t: float) -> void:
	_raise(t, Vector3(-0.033, 0.052, -0.06), Vector3(-0.01, 0.37, -0.37))
	_g.cover.rotation.x = -1.08 * _hold(t, 0.055, 0.16, 0.55, 0.65)
	var latch := _g.cover.transform * Vector3(-0.038, 0.015, 0.216)
	_reach(latch, _hold(t, 0, 0.05, 0.16, 0.23))
	var out := _hold(t, 0.235, 0.33, 0.355, 0.46)
	_g.mag.position = Vector3(-0.11, -0.39, 0.03) * out
	_reach(Vector3(-0.1, -0.104, -0.06) + _g.mag.position, _hold(t, 0.16, 0.23, 0.465, 0.54))
	_reach(latch, _hold(t, 0.47, 0.55, 0.65, 0.73))
	_charge(t)


func _rocket(t: float) -> void:
	_raise(t, Vector3(-0.035, 0.022, 0.06), Vector3(0.08, 0.45, -0.32))
	_g.mag.visible = t >= 0.18
	var align := smoothstep(0.21, 0.53, t)
	var seat := smoothstep(0.55, 0.835, t)
	_g.mag.position = Vector3(-0.37, -0.75, 0.27).lerp(Vector3(0, 0, -0.17), align)
	_g.mag.position.z += 0.17 * seat
	var grip := Vector3(-0.017, -0.01, -0.535) + _g.mag.position
	_reach(grip, _hold(t, 0.02, 0.2, 0.835, 1.0), -PI / 2)


## A mão que lança se move no espaço da câmera, independente da arma abaixada.
func finish(view: Transform3D, elapsed: float, release: float, origin: Vector3, holding: bool) -> void:
	var inv := view.affine_inverse()
	if elapsed > 0:
		var at := Vector3(-0.32, -0.16, -0.28).lerp(origin, smoothstep(0.07, release, elapsed))
		at += Vector3(-0.08, -0.36, 0.07) * smoothstep(release, release + 0.21, elapsed)
		_g.held_grenade.transform = inv * Transform3D(Basis.IDENTITY, at)
		_g.held_grenade.visible = holding
		var palm := inv * Transform3D(Basis.IDENTITY, at + Vector3(-0.02, -0.016, 0.02))
		_g.left.transform = _g.left.transform.interpolate_with(palm, _hold(elapsed, 0, 0.075, 0.33, 0.53))
	_g.left.point_sleeve(inv * Vector3(-0.35, -0.62, -0.14))
	_g.right.point_sleeve(inv * Vector3(0.38, -0.4, 0.04))
