class_name Gun
extends Node3D
## Uma arma de mão: características, munição e modelo na tela.
## A lógica de atirar, recarregar e trocar fica em weapon.gd.

const DARK := Color(0.13, 0.14, 0.15)
const DESERT := Color(0.5, 0.42, 0.3)
const GLOVE := Color(0.2, 0.21, 0.18)
const SLEEVE := Color(0.37, 0.4, 0.28)

var title := ""
var mag_size := 30
var max_reserve := 150
var ammo := 30
var reserve := 120
var automatic := true
var interval := 0.09
var reload_time := 2.1
var damage := 34.0
var head_mult := 3.5
## Distância em que os inimigos ouvem o tiro.
var noise := 65.0
var kick := 1.0
var hip_spread := 0.018
var aim_spread := 0.0012
## Quanto cada tiro abre a mira, sem e com a mira levantada.
var bloom := Vector2(0.007, 0.002)
var aim_fov := 52.0
var sound := "shot"
var flash := true

var hip_pos := Vector3.ZERO
var aim_pos := Vector3.ZERO
var sprint_pos := Vector3.ZERO

var muzzle := Marker3D.new()
var mag := Node3D.new()
var left_arm := Node3D.new()


static func rifle() -> Gun:
	var g := Gun.new()
	g.title = "FUZIL"
	g.interval = 60.0 / 680.0
	g.hip_pos = Vector3(0.2, -0.2, -0.42)
	g.aim_pos = Vector3(0.0, -0.1, -0.3)
	g.sprint_pos = Vector3(0.12, -0.26, -0.36)
	g._build_rifle()
	return g


static func pistol() -> Gun:
	var g := Gun.new()
	g.title = "PISTOLA SILENCIADA"
	g.mag_size = 12
	g.max_reserve = 60
	g.ammo = 12
	g.reserve = 48
	g.automatic = false
	g.interval = 0.16
	g.reload_time = 1.5
	g.damage = 30.0
	g.head_mult = 4.0
	g.noise = 9.0
	g.kick = 0.9
	g.hip_spread = 0.012
	g.aim_spread = 0.0015
	g.bloom = Vector2(0.012, 0.005)
	g.aim_fov = 60.0
	g.sound = "shot_silenced"
	g.flash = false
	g.hip_pos = Vector3(0.17, -0.15, -0.44)
	g.aim_pos = Vector3(0.0, -0.036, -0.38)
	g.sprint_pos = Vector3(0.12, -0.24, -0.38)
	g._build_pistol()
	return g


func is_full() -> bool:
	return ammo == mag_size and reserve == max_reserve


func _finish_model() -> void:
	add_child(muzzle)
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_rifle() -> void:
	Kit.box(self, Vector3(0.05, 0.075, 0.3), Vector3.ZERO, DARK)
	Kit.box(self, Vector3(0.054, 0.06, 0.24), Vector3(0, 0.005, -0.27), DESERT)
	Kit.box(self, Vector3(0.022, 0.022, 0.2), Vector3(0, 0.01, -0.48), DARK)
	Kit.box(self, Vector3(0.034, 0.034, 0.07), Vector3(0, 0.01, -0.58), DARK)
	Kit.box(self, Vector3(0.036, 0.04, 0.16), Vector3(0, 0.0, 0.2), DARK)
	Kit.box(self, Vector3(0.045, 0.11, 0.09), Vector3(0, -0.025, 0.3), DESERT)
	Kit.box(self, Vector3(0.036, 0.1, 0.045), Vector3(0, -0.08, 0.1), DARK, Vector3(0.35, 0, 0))
	Kit.box(self, Vector3(0.026, 0.014, 0.4), Vector3(0, 0.044, -0.15), DARK)

	add_child(mag)
	Kit.box(mag, Vector3(0.032, 0.15, 0.065), Vector3(0, -0.1, -0.06), DARK.lightened(0.08), Vector3(-0.15, 0, 0))

	# Mira de ponto vermelho; o centro fica em y = 0.1, alinhado a aim_pos.
	Kit.box(self, Vector3(0.04, 0.02, 0.05), Vector3(0, 0.058, -0.04), DARK)
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.005, 0.06, 0.03), Vector3(s * 0.029, 0.1, -0.04), DARK)
		Kit.box(self, Vector3(0.063, 0.005, 0.03), Vector3(0, 0.1 + s * 0.03, -0.04), DARK)
	Kit.box(self, Vector3.ONE * 0.0016, Vector3(0, 0.1, -0.04), Color.RED).material_override = Kit.mat(Color(1, 0.05, 0.05), 6.0)

	# Mãos e braços
	Kit.box(self, Vector3(0.06, 0.07, 0.07), Vector3(0.005, -0.08, 0.11), GLOVE)
	Kit.box(self, Vector3(0.08, 0.08, 0.36), Vector3(0.06, -0.16, 0.29), SLEEVE, Vector3(0.45, 0.3, 0))
	add_child(left_arm)
	Kit.box(left_arm, Vector3(0.075, 0.055, 0.09), Vector3(0, -0.045, -0.28), GLOVE)
	Kit.box(left_arm, Vector3(0.08, 0.08, 0.42), Vector3(-0.1, -0.15, -0.1), SLEEVE, Vector3(0.5, -0.5, 0))

	muzzle.position = Vector3(0, 0.01, -0.64)
	_finish_model()


func _build_pistol() -> void:
	Kit.box(self, Vector3(0.032, 0.036, 0.2), Vector3(0, 0, -0.02), DARK)
	Kit.box(self, Vector3(0.03, 0.022, 0.17), Vector3(0, -0.028, -0.03), DARK.lightened(0.08))
	Kit.box(self, Vector3(0.03, 0.11, 0.046), Vector3(0, -0.08, 0.05), DARK.lightened(0.08), Vector3(0.22, 0, 0))
	Kit.box(self, Vector3(0.008, 0.006, 0.05), Vector3(0, -0.058, 0.0), DARK)
	Kit.cylinder(self, 0.017, 0.017, 0.17, Vector3(0, 0, -0.205), Color(0.08, 0.08, 0.09), Vector3(PI / 2.0, 0, 0), 8)

	# Miras: a linha de visada fica em y = 0.036, alinhada a aim_pos.
	var dot := Kit.mat(Color(0.3, 1.0, 0.35), 2.5)
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.009, 0.02, 0.008), Vector3(s * 0.0125, 0.026, 0.07), DARK)
		Kit.box(self, Vector3(0.003, 0.003, 0.002), Vector3(s * 0.0125, 0.032, 0.0745), DARK).material_override = dot
	Kit.box(self, Vector3(0.007, 0.02, 0.008), Vector3(0, 0.026, -0.11), DARK)
	Kit.box(self, Vector3(0.0035, 0.0035, 0.002), Vector3(0, 0.032, -0.1055), DARK).material_override = dot

	add_child(mag)
	Kit.box(mag, Vector3(0.024, 0.03, 0.04), Vector3(0, -0.14, 0.063), DARK, Vector3(0.22, 0, 0))

	Kit.box(self, Vector3(0.052, 0.075, 0.07), Vector3(0.008, -0.08, 0.062), GLOVE)
	Kit.box(self, Vector3(0.08, 0.08, 0.36), Vector3(0.063, -0.17, 0.24), SLEEVE, Vector3(0.45, 0.3, 0))
	add_child(left_arm)
	Kit.box(left_arm, Vector3(0.045, 0.07, 0.08), Vector3(-0.03, -0.088, 0.04), GLOVE)
	Kit.box(left_arm, Vector3(0.08, 0.08, 0.42), Vector3(-0.135, -0.2, 0.22), SLEEVE, Vector3(0.5, -0.5, 0))

	muzzle.position = Vector3(0, 0, -0.3)
	_finish_model()
