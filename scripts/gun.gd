class_name Gun
extends Node3D
## Uma arma de mão: características, munição e modelo na tela.
## A lógica de atirar, recarregar e trocar fica em weapon.gd.

const DARK := Color(0.13, 0.14, 0.15)
const DESERT := Color(0.5, 0.42, 0.3)
const Hand := preload("res://scripts/gun_hand.gd")
const STEEL := Color("596069")
const BRASS := Color("daa040")

enum Kind { RIFLE, PISTOL, SHOTGUN, SNIPER, MACHINE_GUN, LAUNCHER }
var kind := Kind.RIFLE
const WOOD := Color(0.42, 0.27, 0.15)
const OLIVE := Color(0.29, 0.33, 0.22)

## Armas principais, na ordem do menu. A pistola silenciada vai sempre junto.
const PRIMARIES: Array[Dictionary] = [
	{"title": "Fuzil", "about": "Equilibrado: serve para qualquer distância."},
	{"title": "Escopeta", "about": "Derruba com um tiro de perto e quase não fere de longe. Recarrega um cartucho por vez."},
	{"title": "Precisão", "about": "Luneta, e um tiro no corpo derruba quase todos. Lento entre os tiros e ruim de perto."},
	{"title": "Metralhadora", "about": "100 balas sem parar. Pesada, demora a recarregar e só acerta longe com você agachado."},
	{"title": "Lança-foguete", "about": "Explode grupos e veículos. São só 6 foguetes, e o estouro perto também fere você."},
]

var title := ""
var mag_size := 30
var max_reserve := 150
var ammo := 30
var reserve := 120
var automatic := true
var interval := 0.09
var reload_time := 2.1
## No lança-foguete, o dano do impacto direto num veículo.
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
## Projéteis por tiro, espalhados pela abertura da mira.
var pellets := 1
## Distância em que o dano começa a cair e em que chega ao mínimo; zero = não cai.
var falloff := Vector2.ZERO
## Atira foguetes em vez de balas.
var rocket := false
## Recarrega uma unidade por vez, e atirar interrompe.
var shell_by_shell := false
## A mira ocupa a tela, como numa luneta.
var scoped := false
## Quanto a telha ou o ferrolho recua entre um tiro e outro; zero = não tem.
var slide_travel := 0.0
## Multiplica a velocidade de quem carrega.
var pace := 1.0
var aim_rate := 6.5
var reload_sound := "reload"

var hip_pos := Vector3.ZERO
var aim_pos := Vector3.ZERO
var sprint_pos := Vector3.ZERO

var muzzle := Marker3D.new()
var mag := Node3D.new()
var left: Hand
var right: Hand
var cover := Node3D.new()
var held_grenade := Node3D.new()
var slide := Node3D.new()


## Arma principal pela posição em PRIMARIES, com as peças escolhidas na bancada.
static func primary(index: int) -> Gun:
	var g := _stock(index)
	GunMods.fit(g, index, Game.mods.get(index, {}))
	if Progress.has_gear("mochila"):
		g.max_reserve = ceili(g.max_reserve * 1.5)
		g.reserve = ceili(g.reserve * 1.5)
	return g


static func _stock(index: int) -> Gun:
	match index:
		1: return shotgun()
		2: return sniper()
		3: return machine_gun()
		4: return launcher()
	return rifle()


static func rifle() -> Gun:
	var g := Gun.new()
	g.kind = Kind.RIFLE
	g.title = "FUZIL"
	g.interval = 60.0 / 680.0
	g.hip_pos = Vector3(0.19, -0.172, -0.505)
	g.aim_pos = Vector3(0.0, -0.1, -0.3)
	g.sprint_pos = Vector3(0.12, -0.26, -0.36)
	g._build_rifle()
	return g


static func shotgun() -> Gun:
	var g := Gun.new()
	g.kind = Kind.SHOTGUN
	g.title = "ESCOPETA"
	g.mag_size = 7
	g.max_reserve = 42
	g.ammo = 7
	g.reserve = 35
	g.automatic = false
	g.interval = 0.8
	g.reload_time = 0.5
	g.shell_by_shell = true
	g.reload_sound = "shell"
	g.pellets = 8
	g.damage = 17.0
	g.head_mult = 1.5
	g.falloff = Vector2(15.0, 42.0)
	g.noise = 70.0
	g.kick = 3.0
	g.hip_spread = 0.05
	g.aim_spread = 0.034
	g.bloom = Vector2(0.02, 0.01)
	g.aim_fov = 60.0
	g.sound = "shot_heavy"
	g.slide_travel = 0.09
	g.hip_pos = Vector3(0.19, -0.155, -0.5)
	g.aim_pos = Vector3(0.0, -0.066, -0.34)
	g.sprint_pos = Vector3(0.12, -0.25, -0.36)
	g._build_shotgun()
	return g


static func sniper() -> Gun:
	var g := Gun.new()
	g.kind = Kind.SNIPER
	g.title = "RIFLE DE PRECISÃO"
	g.mag_size = 5
	g.max_reserve = 30
	g.ammo = 5
	g.reserve = 25
	g.automatic = false
	g.interval = 1.25
	g.reload_time = 2.8
	g.damage = 120.0
	g.noise = 90.0
	g.kick = 3.2
	g.hip_spread = 0.06
	g.aim_spread = 0.0003
	g.bloom = Vector2(0.03, 0.004)
	g.aim_fov = 15.0
	g.aim_rate = 4.5
	g.scoped = true
	g.sound = "shot_long"
	g.slide_travel = 0.07
	g.pace = 0.95
	g.hip_pos = Vector3(0.19, -0.18, -0.52)
	g.aim_pos = Vector3(0.0, -0.085, -0.3)
	g.sprint_pos = Vector3(0.12, -0.26, -0.36)
	g._build_sniper()
	return g


static func machine_gun() -> Gun:
	var g := Gun.new()
	g.kind = Kind.MACHINE_GUN
	g.title = "METRALHADORA"
	g.mag_size = 100
	g.max_reserve = 200
	g.ammo = 100
	g.reserve = 100
	g.interval = 60.0 / 750.0
	g.reload_time = 4.4
	g.reload_sound = "reload_heavy"
	g.damage = 32.0
	g.head_mult = 3.0
	g.noise = 80.0
	g.kick = 0.95
	g.hip_spread = 0.03
	g.aim_spread = 0.005
	g.bloom = Vector2(0.006, 0.0035)
	g.aim_fov = 58.0
	g.aim_rate = 4.0
	g.sound = "machine_gun"
	g.pace = 0.82
	g.hip_pos = Vector3(0.205, -0.185, -0.53)
	g.aim_pos = Vector3(0.0, -0.115, -0.32)
	g.sprint_pos = Vector3(0.13, -0.29, -0.34)
	g._build_machine_gun()
	return g


static func launcher() -> Gun:
	var g := Gun.new()
	g.kind = Kind.LAUNCHER
	g.title = "LANÇA-FOGUETE"
	g.mag_size = 1
	g.max_reserve = 5
	g.ammo = 1
	g.reserve = 5
	g.automatic = false
	g.interval = 0.5
	g.reload_time = 2.9
	g.rocket = true
	g.damage = 200.0
	g.noise = 75.0
	g.kick = 2.4
	g.hip_spread = 0.02
	g.aim_spread = 0.002
	g.bloom = Vector2(0.03, 0.01)
	g.aim_fov = 55.0
	g.aim_rate = 4.0
	g.sound = "rocket"
	g.pace = 0.88
	g.hip_pos = Vector3(0.235, -0.16, -0.335)
	g.aim_pos = Vector3(0.13, -0.08, -0.3)
	g.sprint_pos = Vector3(0.2, -0.28, -0.28)
	g._build_launcher()
	return g


static func pistol() -> Gun:
	var g := Gun.new()
	g.kind = Kind.PISTOL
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
	g.sound = "pistol_silenced"
	g.flash = false
	g.hip_pos = Vector3(0.156, -0.132, -0.435)
	g.aim_pos = Vector3(0.0, -0.036, -0.38)
	g.sprint_pos = Vector3(0.12, -0.24, -0.38)
	g._build_pistol()
	return g


func is_full() -> bool:
	return ammo == mag_size and reserve == max_reserve


## Quanto do dano sobra a esta distância.
func damage_share(dist: float) -> float:
	if falloff == Vector2.ZERO:
		return 1.0
	return lerpf(1.0, 0.3, clampf(inverse_lerp(falloff.x, falloff.y, dist), 0.0, 1.0))


func _hands(grip: Vector3, support: Vector3, angle := -PI / 2) -> void:
	right = Hand.new(1.0, grip, 0.18)
	left = Hand.new(-1.0, support, angle)
	add_child(right)
	add_child(left)
	add_child(held_grenade)
	Grenade.build_model(held_grenade)
	held_grenade.hide()


func _finish_model() -> void:
	add_child(cover)
	if kind == Kind.RIFLE or kind == Kind.MACHINE_GUN:
		# Alavanca lateral e trilho superior.
		Kit.box(slide, Vector3(0.058, 0.012, 0.017), Vector3(-0.036, 0.017, 0.012), STEEL)
		Kit.box(slide, Vector3(0.019, 0.027, 0.023), Vector3(-0.067, 0.017, 0.012), DARK)
		if kind == Kind.MACHINE_GUN:
			Kit.box(self, Vector3(0.026, 0.01, 0.2), Vector3(0, 0.027, -0.28), DARK)
		for i in 9:
			Kit.box(self, Vector3(0.034, 0.005, 0.012), Vector3(0, 0.053 if kind == Kind.RIFLE else 0.034,
				-0.172 - i * 0.023), DARK.lightened(0.06))
		for i in 5:
			Kit.box(self, Vector3(0.069, 0.009, 0.021), Vector3(0, 0.0, -0.19 - i * 0.036), DARK)

	add_child(muzzle)
	add_child(slide)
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
	Kit.box(self, Vector3(0.026, 0.018, 0.41), Vector3(0, 0.042, -0.16), DARK)

	add_child(mag)
	Kit.box(mag, Vector3(0.032, 0.15, 0.065), Vector3(0, -0.1, -0.06), DARK.lightened(0.08), Vector3(-0.15, 0, 0))

	_red_dot(Vector3(0, 0.1, -0.04))

	Kit.box(mag, Vector3(0.039, 0.014, 0.072), Vector3(0, -0.17, -0.071), DARK, Vector3(-0.15, 0, 0))
	Kit.box(self, Vector3(0.057, 0.024, 0.098), Vector3(0, -0.04, -0.057), DESERT)
	Kit.box(self, Vector3(0.054, 0.015, 0.1), Vector3(0, 0.017, 0.032), STEEL)
	_hands(Vector3(0.005, -0.08, 0.1), Vector3(-0.008, -0.01, -0.245))
	muzzle.position = Vector3(0, 0.01, -0.64)
	_finish_model()


## Mira de ponto vermelho; o centro precisa ficar alinhado a aim_pos.
func _red_dot(at: Vector3, mount: Node3D = self) -> void:
	Kit.box(mount, Vector3(0.04, 0.02, 0.05), at + Vector3(0, -0.042, 0), DARK)
	for s: float in [-1.0, 1.0]:
		Kit.box(mount, Vector3(0.005, 0.06, 0.03), at + Vector3(s * 0.029, 0, 0), DARK)
		Kit.box(mount, Vector3(0.063, 0.005, 0.03), at + Vector3(0, s * 0.03, 0), DARK)
	Kit.box(mount, Vector3.ONE * 0.0024, at, Color.RED).material_override = Kit.mat(Color(1, 0.05, 0.05), 6.0)


func _build_shotgun() -> void:
	var along := Vector3(PI / 2.0, 0, 0)
	Kit.box(self, Vector3(0.044, 0.07, 0.24), Vector3.ZERO, DARK)
	Kit.box(self, Vector3(0.004, 0.026, 0.09), Vector3(0.022, 0.008, -0.01), DARK.lightened(0.2))
	Kit.cylinder(self, 0.014, 0.014, 0.54, Vector3(0, 0.018, -0.38), DARK, along)
	Kit.cylinder(self, 0.013, 0.013, 0.44, Vector3(0, -0.014, -0.33), DARK.lightened(0.08), along)
	Kit.box(self, Vector3(0.034, 0.05, 0.02), Vector3(0, 0.002, -0.53), DARK)
	Kit.box(self, Vector3(0.036, 0.05, 0.12), Vector3(0, -0.03, 0.16), WOOD, Vector3(0.3, 0, 0))
	Kit.box(self, Vector3(0.042, 0.1, 0.18), Vector3(0, -0.07, 0.29), WOOD, Vector3(0.12, 0, 0))
	# Massa de mira: fica em y = 0.066, alinhada a aim_pos.
	Kit.box(self, Vector3(0.004, 0.034, 0.006), Vector3(0, 0.047, -0.62), DARK)
	Kit.box(self, Vector3.ONE * 0.007, Vector3(0, 0.066, -0.62), DARK).material_override = Kit.mat(Color(1.0, 0.75, 0.3), 3.0)
	Kit.box(slide, Vector3(0.05, 0.046, 0.17), Vector3(0, -0.014, -0.32), WOOD)
	for i in 4:
		Kit.box(slide, Vector3(0.053, 0.03, 0.01), Vector3(0, -0.014, -0.265 - i * 0.036), WOOD.darkened(0.3))
	add_child(mag)
	Kit.box(self, Vector3(0.034, 0.006, 0.08), Vector3(0, -0.035, 0.008), STEEL)
	Kit.cylinder(mag, 0.012, 0.012, 0.06, Vector3.ZERO, Color("c62e22"), along)
	Kit.cylinder(mag, 0.013, 0.013, 0.014, Vector3(0, 0, 0.03), BRASS, along)
	mag.hide()
	_hands(Vector3(0.006, -0.041, 0.15), Vector3(-0.006, -0.014, -0.302))
	muzzle.position = Vector3(0, 0.018, -0.66)
	_finish_model()


func _build_sniper() -> void:
	var along := Vector3(PI / 2.0, 0, 0)
	Kit.box(self, Vector3(0.046, 0.06, 0.3), Vector3.ZERO, DARK)
	Kit.box(self, Vector3(0.05, 0.05, 0.3), Vector3(0, -0.012, -0.28), OLIVE)
	Kit.cylinder(self, 0.011, 0.014, 0.5, Vector3(0, 0.012, -0.62), DARK, along)
	Kit.box(self, Vector3(0.034, 0.03, 0.07), Vector3(0, 0.012, -0.89), DARK)
	Kit.box(self, Vector3(0.042, 0.06, 0.2), Vector3(0, -0.02, 0.22), OLIVE)
	Kit.box(self, Vector3(0.046, 0.12, 0.09), Vector3(0, -0.04, 0.34), OLIVE)
	Kit.box(self, Vector3(0.036, 0.1, 0.045), Vector3(0, -0.08, 0.11), OLIVE, Vector3(0.35, 0, 0))
	# Luneta
	Kit.cylinder(self, 0.017, 0.017, 0.24, Vector3(0, 0.085, -0.05), DARK, along)
	Kit.cylinder(self, 0.021, 0.027, 0.07, Vector3(0, 0.085, -0.19), DARK, along)
	Kit.cylinder(self, 0.024, 0.02, 0.06, Vector3(0, 0.085, 0.08), DARK, along)
	Kit.box(self, Vector3(0.022, 0.026, 0.03), Vector3(0, 0.112, -0.05), DARK)
	for z: float in [-0.12, 0.02]:
		Kit.box(self, Vector3(0.026, 0.05, 0.022), Vector3(0, 0.05, z), DARK.lightened(0.08))
	# Ferrolho
	Kit.cylinder(slide, 0.009, 0.009, 0.1, Vector3(0.018, 0.018, 0.1), DARK.lightened(0.35), along)
	Kit.box(slide, Vector3(0.05, 0.01, 0.01), Vector3(0.045, 0.008, 0.13), DARK.lightened(0.35), Vector3(0, 0, -0.5))
	Kit.box(slide, Vector3.ONE * 0.02, Vector3(0.068, -0.005, 0.13), DARK)
	add_child(mag)
	Kit.box(mag, Vector3(0.03, 0.07, 0.09), Vector3(0, -0.06, -0.05), DARK.lightened(0.08))
	Kit.box(mag, Vector3(0.038, 0.012, 0.097), Vector3(0, -0.095, -0.05), OLIVE)
	Kit.cylinder(self, 0.019, 0.019, 0.002, Vector3(0, 0.085, 0.111), Color("1a3644"), along)
	_hands(Vector3(0.005, -0.08, 0.11), Vector3(-0.008, -0.012, -0.26))
	muzzle.position = Vector3(0, 0.012, -0.94)
	_finish_model()


func _build_machine_gun() -> void:
	var along := Vector3(PI / 2.0, 0, 0)
	Kit.box(self, Vector3(0.06, 0.085, 0.36), Vector3.ZERO, DARK)
	cover.position = Vector3(0, 0.05, -0.14)
	Kit.box(cover, Vector3(0.066, 0.02, 0.24), Vector3(0, 0, 0.12), DARK.lightened(0.08))
	Kit.box(cover, Vector3(0.071, 0.014, 0.03), Vector3(0, 0.01, 0.215), OLIVE)
	Kit.box(self, Vector3(0.062, 0.06, 0.2), Vector3(0, -0.005, -0.28), OLIVE)
	Kit.cylinder(self, 0.016, 0.018, 0.4, Vector3(0, 0.014, -0.55), DARK, along)
	for i in 4:
		Kit.cylinder(self, 0.023, 0.023, 0.014, Vector3(0, 0.014, -0.42 - i * 0.05), DARK.lightened(0.08), along)
	Kit.cylinder(self, 0.026, 0.02, 0.07, Vector3(0, 0.014, -0.76), DARK, along)
	# Bipé dobrado sob o cano
	for s: float in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.012, 0.012, 0.28), Vector3(s * 0.026, -0.022, -0.54), DARK.lightened(0.15), Vector3(0.05, s * 0.05, 0))
	Kit.box(self, Vector3(0.044, 0.06, 0.14), Vector3(0, -0.005, 0.24), DARK)
	Kit.box(self, Vector3(0.05, 0.12, 0.1), Vector3(0, -0.03, 0.33), OLIVE)
	Kit.box(self, Vector3(0.036, 0.1, 0.045), Vector3(0, -0.085, 0.12), DARK, Vector3(0.35, 0, 0))
	_red_dot(Vector3(0, 0.115, -0.04) - cover.position, cover)
	# Caixa de munição e a fita que sai dela
	add_child(mag)
	Kit.box(mag, Vector3(0.1, 0.11, 0.13), Vector3(-0.045, -0.1, -0.06), OLIVE)
	for i in 5:
		Kit.box(mag, Vector3(0.012, 0.011, 0.05), Vector3(-0.062 + i * 0.006, -0.04 + i * 0.014, -0.06), Color(0.75, 0.55, 0.22))
	Kit.box(mag, Vector3(0.11, 0.016, 0.14), Vector3(-0.045, -0.053, -0.06), OLIVE.darkened(0.3))
	_hands(Vector3(0.005, -0.085, 0.12), Vector3(-0.01, -0.009, -0.273))
	muzzle.position = Vector3(0, 0.014, -0.82)
	_finish_model()


func _build_launcher() -> void:
	var along := Vector3(PI / 2.0, 0, 0)
	Kit.cylinder(self, 0.045, 0.045, 0.8, Vector3(0, 0, -0.08), OLIVE, along, 10)
	Kit.cylinder(self, 0.05, 0.05, 0.16, Vector3(0, 0, -0.02), WOOD, along, 10)
	for z: float in [-0.47, -0.2]:
		Kit.cylinder(self, 0.05, 0.05, 0.03, Vector3(0, 0, z), DARK, along, 10)
	Kit.box(self, Vector3(0.034, 0.1, 0.045), Vector3(0, -0.09, -0.1), DARK, Vector3(0.25, 0, 0))
	Kit.box(self, Vector3(0.034, 0.09, 0.04), Vector3(0, -0.085, -0.3), DARK)
	# Suporte da mira, à esquerda do tubo
	Kit.box(self, Vector3(0.1, 0.016, 0.04), Vector3(-0.08, 0.03, -0.12), DARK)
	_red_dot(Vector3(-0.13, 0.08, -0.12))
	# Foguete: some do tubo depois do tiro.
	add_child(mag)
	Kit.cylinder(mag, 0.036, 0.036, 0.1, Vector3(0, 0, -0.52), DARK, along, 8)
	Kit.cylinder(mag, 0.062, 0.036, 0.08, Vector3(0, 0, -0.6), OLIVE.darkened(0.2), Vector3(-PI / 2.0, 0, 0), 8)
	Kit.cylinder(mag, 0.008, 0.062, 0.17, Vector3(0, 0, -0.725), OLIVE.darkened(0.2), Vector3(-PI / 2.0, 0, 0), 8)
	Kit.cylinder(mag, 0.051, 0.055, 0.018, Vector3(0, 0, -0.667), Color("cda63a"), along)
	_hands(Vector3(0.005, -0.1, -0.09), Vector3(0, -0.09, -0.3), 0)
	muzzle.position = Vector3(0, 0, -0.55)
	_finish_model()


func _build_pistol() -> void:
	Kit.box(slide, Vector3(0.032, 0.036, 0.2), Vector3(0, 0, -0.02), DARK)
	Kit.box(self, Vector3(0.03, 0.022, 0.17), Vector3(0, -0.028, -0.03), DARK.lightened(0.08))
	Kit.box(self, Vector3(0.03, 0.11, 0.046), Vector3(0, -0.08, 0.05), DARK.lightened(0.08), Vector3(0.22, 0, 0))
	Kit.box(self, Vector3(0.008, 0.006, 0.05), Vector3(0, -0.058, 0.0), DARK)
	Kit.cylinder(self, 0.017, 0.017, 0.17, Vector3(0, 0, -0.205), Color(0.08, 0.08, 0.09), Vector3(PI / 2.0, 0, 0), 8)

	# Miras: a linha de visada fica em y = 0.036, alinhada a aim_pos.
	var dot := Kit.mat(Color(0.3, 1.0, 0.35), 2.5)
	for s: float in [-1.0, 1.0]:
		Kit.box(slide, Vector3(0.009, 0.02, 0.008), Vector3(s * 0.0125, 0.026, 0.07), DARK)
		Kit.box(slide, Vector3(0.003, 0.003, 0.002), Vector3(s * 0.0125, 0.032, 0.0745), DARK).material_override = dot
	Kit.box(slide, Vector3(0.007, 0.02, 0.008), Vector3(0, 0.026, -0.11), DARK)
	Kit.box(slide, Vector3(0.0035, 0.0035, 0.002), Vector3(0, 0.032, -0.1055), DARK).material_override = dot

	add_child(mag)
	Kit.box(mag, Vector3(0.024, 0.106, 0.037), Vector3(0, -0.093, 0.053), DARK, Vector3(0.22, 0, 0))
	Kit.box(mag, Vector3(0.034, 0.016, 0.05), Vector3(0, -0.143, 0.064), STEEL, Vector3(0.22, 0, 0))
	for i in 5:
		Kit.box(slide, Vector3(0.034, 0.027, 0.004), Vector3(0, 0.001, 0.026 + i * 0.009), STEEL, Vector3(0.25, 0, 0))
	Kit.box(slide, Vector3(0.022, 0.004, 0.035), Vector3(0, 0.018, -0.012), STEEL)
	_hands(Vector3(0.004, -0.081, 0.054), Vector3(-0.021, -0.094, 0.024), 0.22)
	muzzle.position = Vector3(0, 0, -0.3)
	_finish_model()
