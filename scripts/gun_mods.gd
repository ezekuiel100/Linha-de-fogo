class_name GunMods
## Peças que se trocam na bancada do arsenal. Toda peça tem um custo, menos a pintura.
## A escolha de cada arma fica em Game.mods: {posição da arma: {encaixe: posição da peça}}.

const SLOTS := {
	"cano": {"title": "Cano", "parts": [
		{"title": "Padrão", "about": "Sem mudanças."},
		{"title": "Silenciador", "about": "Ouvido a um terço da distância, sem clarão. 15% menos dano."},
		{"title": "Compensador", "about": "Um terço menos recuo. Mais barulho, e a mira sobe devagar."}]},
	"mira": {"title": "Mira", "parts": [
		{"title": "Ponto vermelho", "about": "Rápida e com a visão aberta."},
		{"title": "Ampliada", "about": "Aproxima bem mais o alvo. A mira sobe mais devagar."}]},
	"carregador": {"title": "Carregador", "parts": [
		{"title": "Padrão", "about": "Sem mudanças."},
		{"title": "Estendido", "about": "Um terço a mais de munição. Recarga e passo mais lentos."}]},
	"pintura": {"title": "Pintura", "parts": [
		{"title": "Original", "about": "As cores de fábrica."},
		{"title": "Areia", "about": "Só muda a aparência.", "color": Color("b79a68")},
		{"title": "Selva", "about": "Só muda a aparência.", "color": Color("45613a")},
		{"title": "Noite", "about": "Só muda a aparência.", "color": Color("2c3550")},
		{"title": "Neve", "about": "Só muda a aparência.", "color": Color("d5dade")}]},
}

## Encaixes de cada arma, na ordem de Gun.PRIMARIES.
const FITS := [
	["cano", "mira", "carregador", "pintura"],
	["cano", "carregador", "pintura"],
	["cano", "carregador", "pintura"],
	["cano", "mira", "carregador", "pintura"],
	["pintura"],
]


static func chosen(mods: Dictionary, slot: String) -> int:
	return clampi(int(mods.get(slot, 0)), 0, SLOTS[slot].parts.size() - 1)


## Aplica as peças a uma arma recém-criada.
static func fit(gun: Gun, index: int, mods: Dictionary) -> void:
	for slot: String in FITS[index]:
		var part := chosen(mods, slot)
		if part == 0:
			continue
		match slot:
			"cano":
				if part == 1:
					_suppress(gun)
				else:
					_compensate(gun)
			"mira":
				gun.aim_fov = 30.0
				gun.aim_rate *= 0.75
				_magnify(gun)
			"carregador":
				_extend(gun)
			"pintura":
				_paint(gun, SLOTS.pintura.parts[part].color)
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _suppress(gun: Gun) -> void:
	gun.noise *= 0.33
	gun.damage *= 0.85
	gun.flash = false
	gun.sound = "shot_silenced"
	var wide := 0.024 if gun.pellets > 1 else 0.019
	Kit.cylinder(gun, wide, wide, 0.23, gun.muzzle.position + Vector3(0, 0, -0.06), Color(0.08, 0.08, 0.09), Vector3(PI / 2.0, 0, 0), 10)
	for z: float in [0.03, -0.15]:
		Kit.cylinder(gun, wide * 1.1, wide * 1.1, 0.012, gun.muzzle.position + Vector3(0, 0, z), Gun.STEEL, Vector3(PI / 2.0, 0, 0), 10)
	gun.muzzle.position.z -= 0.18


static func _compensate(gun: Gun) -> void:
	gun.kick *= 0.67
	gun.bloom *= 0.7
	gun.noise *= 1.15
	gun.aim_rate *= 0.85
	var at := gun.muzzle.position + Vector3(0, 0, -0.03)
	Kit.box(gun, Vector3(0.04, 0.036, 0.085), at, Gun.STEEL)
	for i in 3:
		Kit.box(gun, Vector3(0.043, 0.01, 0.011), at + Vector3(0, 0.012, -0.024 + i * 0.024), Gun.DARK)
	gun.muzzle.position.z -= 0.07


## Moldura mais funda em volta do ponto vermelho: o vão do meio continua livre.
static func _magnify(gun: Gun) -> void:
	# Na metralhadora, a mira fica na tampa, que abre na recarga.
	var heavy := gun.kind == Gun.Kind.MACHINE_GUN
	var mount: Node3D = gun.cover if heavy else gun
	var at := Vector3(0, 0.115, -0.04) - gun.cover.position if heavy else Vector3(0, 0.1, -0.04)
	for s: float in [-1.0, 1.0]:
		Kit.box(mount, Vector3(0.012, 0.082, 0.13), at + Vector3(s * 0.039, 0, 0.01), Gun.DARK)
		Kit.box(mount, Vector3(0.09, 0.012, 0.13), at + Vector3(0, s * 0.039, 0.01), Gun.DARK)
	Kit.cylinder(mount, 0.013, 0.013, 0.022, at + Vector3(0.054, 0, 0.0), Gun.STEEL, Vector3(0, 0, PI / 2.0), 9)
	Kit.cylinder(mount, 0.013, 0.013, 0.02, at + Vector3(0, 0.054, 0.0), Gun.STEEL, Vector3.ZERO, 9)


static func _extend(gun: Gun) -> void:
	gun.mag_size = ceili(gun.mag_size * 1.33)
	gun.ammo = gun.mag_size
	gun.pace *= 0.96
	match gun.kind:
		Gun.Kind.SHOTGUN:
			# Um cartucho por vez: o que cresce é o tubo sob o cano.
			gun.reload_time *= 1.1
			Kit.cylinder(gun, 0.0145, 0.0145, 0.12, Vector3(0, -0.014, -0.6), Gun.STEEL, Vector3(PI / 2.0, 0, 0))
		Gun.Kind.MACHINE_GUN:
			gun.reload_time *= 1.2
			Kit.box(gun.mag, Vector3(0.1, 0.05, 0.13), Vector3(-0.045, -0.178, -0.06), Gun.OLIVE.darkened(0.2))
		Gun.Kind.SNIPER:
			gun.reload_time *= 1.2
			Kit.box(gun.mag, Vector3(0.032, 0.05, 0.092), Vector3(0, -0.12, -0.05), Gun.DARK.lightened(0.08))
		_:
			gun.reload_time *= 1.2
			Kit.box(gun.mag, Vector3(0.033, 0.08, 0.066), Vector3(0, -0.205, -0.077), Gun.DARK.lightened(0.08), Vector3(-0.25, 0, 0))


static func _paint(gun: Gun, color: Color) -> void:
	var stock := [Kit.mat(Gun.DESERT), Kit.mat(Gun.OLIVE), Kit.mat(Gun.WOOD)]
	for mi: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override in stock:
			mi.material_override = Kit.mat(color)


## Números da arma para as barras da bancada, de 0 a 1.
static func bars(gun: Gun) -> Array[Dictionary]:
	var hit := gun.damage * gun.pellets
	return [
		{"title": "Dano por tiro", "value": clampf(hit / 200.0, 0.0, 1.0), "text": "%d" % roundi(hit)},
		{"title": "Munição na arma", "value": clampf(gun.mag_size / 134.0, 0.0, 1.0), "text": str(gun.mag_size)},
		{"title": "Recuo", "value": clampf(gun.kick / 3.2, 0.0, 1.0), "text": "%.1f" % gun.kick},
		{"title": "Barulho", "value": clampf(gun.noise / 105.0, 0.0, 1.0), "text": "%d m" % roundi(gun.noise)},
		{"title": "Recarga", "value": clampf(gun.reload_time / 5.3, 0.0, 1.0), "text": "%.1f s" % gun.reload_time},
	]
