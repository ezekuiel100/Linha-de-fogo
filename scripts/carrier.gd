class_name Carrier
extends Armor
## Porta-aviões aliado: convés com catapulta, pouso e vida própria. A proa aponta para -Z.

const DECK := 17.0
## Onde o caça espera, no começo da catapulta.
const CATAPULT := Vector2(-6.0, -8.0)
const TOUCHDOWN := Vector2(-9.0, 92.0)
## Partes do convés: retângulos (x, z) com o que há embaixo.
const PLATES: Array[Rect2] = [
	Rect2(-20, -105, 40, 227), Rect2(-12, -130, 24, 25), Rect2(-31, -30, 11, 112), Rect2(20, -22, 11, 84)]
const TOWER := Rect2(20.5, 2, 9, 34)
const HULL := Color(0.43, 0.47, 0.51)
const TAR := Color(0.27, 0.29, 0.31)
const WHITE := Color(0.88, 0.87, 0.82)
const YELLOW := Color(0.85, 0.62, 0.2)
const GUNS: Array[Vector3] = [Vector3(27.5, DECK + 1.6, -16), Vector3(-28.5, DECK + 1.6, 72)]

## Anteparo contra o jato da catapulta.
var barrier := Node3D.new()

var _dish: Node3D
var _smokes := 0
var _burst := 0.0
var _shot_cd := 0.0


func _ready() -> void:
	team = Team.PLAYER
	max_health = 2400.0
	directional = false
	super()
	# Conta como cenário: dá para andar em cima e se esconder atrás.
	collision_layer = Game.LAYER_WORLD | Game.LAYER_SOLID | Game.LAYER_VEHICLE
	collision_mask = 0


static func deck_at(x: float, z: float) -> bool:
	for p in PLATES:
		if p.has_point(Vector2(x, z)):
			return true
	return false


func center() -> Vector3:
	return global_position + Vector3(0, 9.0, 0)


func touchdown() -> Vector3:
	return global_position + Vector3(TOUCHDOWN.x, DECK, TOUCHDOWN.y)


func fire() -> bool:
	return false


func _physics_process(delta: float) -> void:
	_dish.rotation.y = fposmod(_dish.rotation.y + delta * 1.3, TAU)
	_defend(delta)


## Canhões de defesa atiram em quem chega perto: avisam onde está o perigo, sem fazer o trabalho do jogador.
func _defend(delta: float) -> void:
	_burst = fposmod(_burst + delta, 2.4)
	_shot_cd -= delta
	if _burst > 1.1 or _shot_cd > 0.0:
		return
	_shot_cd = 0.09
	var near: Aircraft = null
	var best := 560.0
	for a: Armor in get_tree().get_nodes_in_group("armor"):
		if a is Aircraft and a.team != team and a.center().distance_to(center()) < best:
			best = a.center().distance_to(center())
			near = a
	if near == null:
		_burst = 1.2
		return
	for g in GUNS:
		var from := global_position + g
		var to := near.center() + near.velocity * 0.4 + Vector3(randfn(0, 9), randfn(0, 9), randfn(0, 9))
		Fx.root.tracer(from, from + from.direction_to(to) * 620.0, Color(1.0, 0.6, 0.35), 700.0, 0.12)
		Fx.root.flash(from + from.direction_to(to) * 2.0)
	if randf() < 0.5:
		Sfx.play_at("machine_gun", global_position + GUNS[0], 2.0, 500.0)


func take_damage(amount: float, from: Vector3) -> void:
	super(amount, from)
	# Cada quarto da vida perdido deixa um incêndio no convés.
	while alive and health < max_health * (0.75 - _smokes * 0.25) and _smokes < 3:
		var at: Vector3 = [Vector3(13, DECK, -62), Vector3(-26, DECK, 40), Vector3(12, DECK, 108)][_smokes]
		Fx.root.smoke_column(global_position + at, Color(0.16, 0.15, 0.15), 1.7, 60)
		Fx.root.explosion(global_position + at, 1.4)
		_smokes += 1


func _destroy() -> void:
	alive = false
	remove_from_group("armor")
	set_physics_process(false)
	destroyed.emit(self)
	for i in 7:
		create_tween().tween_callback(func() -> void:
			var at := global_position + Vector3(randf_range(-18, 18), DECK, randf_range(-110, 110))
			Fx.root.explosion(at, 2.2)
			Fx.root.smoke_column(at, Color(0.14, 0.13, 0.13), 1.8, 50)
			Sfx.play_at("explosion", at, 12.0, 2500.0)).set_delay(i * 0.35)
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(self, "rotation:z", 0.09, 6.0)


# --- Modelo ------------------------------------------------------------------

func _build() -> void:
	var rings: Array[PackedVector3Array] = []
	for r: Array in [[-129.0, 3.0, 0.6], [-100.0, 14.5, 7.0], [-50.0, 18.0, 12.5], [105.0, 18.0, 13.0], [121.0, 16.0, 11.0]]:
		rings.append(PackedVector3Array([Vector3(r[1], 8.0, r[0]), Vector3(-r[1], 8.0, r[0]), Vector3(-r[2], -11.0, r[0]), Vector3(r[2], -11.0, r[0])]))
	# O convés já fecha o casco. A face superior cobriria a escada e o elevador.
	Kit.loft(model, rings, Vector3(0, 7.5, 0), HULL, 0)
	var line: Array[PackedVector3Array] = []
	for r: Array in [[-119.0, 4.0, 3.0], [-99.0, 11.0, 10.6], [-50.0, 16.0, 15.6], [105.0, 16.3, 15.9], [121.3, 14.4, 14.0]]:
		line.append(PackedVector3Array([Vector3(r[1], 1.0, r[0]), Vector3(-r[1], 1.0, r[0]), Vector3(-r[2], -1.0, r[0]), Vector3(r[2], -1.0, r[0])]))
	Kit.loft(model, line, Vector3(0, 1.4, 0), Color(0.45, 0.17, 0.14))

	# Convés: a placa principal afina na proa; as laterais ficam em balanço.
	var top := DECK - 0.8
	_build_main_deck(top)
	Kit.slab(model, PackedVector2Array([Vector2(-20, -58), Vector2(-20, 104), Vector2(-31, 82), Vector2(-31, -30)]), 1.6, Vector3(0, top, 0), TAR)
	Kit.slab(model, PackedVector2Array([Vector2(20, -34), Vector2(31, -22), Vector2(31, 62), Vector2(20, 74)]), 1.6, Vector3(0, top, 0), TAR)
	Kit.slab(model, PackedVector2Array([Vector2(-18, -45), Vector2(-18, 92), Vector2(-29, 74), Vector2(-29, -26)]), 3.0, Vector3(0, top - 2.2, 0), HULL.darkened(0.12))
	Kit.slab(model, PackedVector2Array([Vector2(18, -26), Vector2(29, -18), Vector2(29, 56), Vector2(18, 66)]), 3.0, Vector3(0, top - 2.2, 0), HULL.darkened(0.12))
	for i in range(1, PLATES.size()):
		_block_plate(PLATES[i])
	_build_markings()
	_build_tower()
	_build_parked()
	for g in GUNS:
		Kit.cylinder(model, 0.8, 1.1, 1.0, g - Vector3(0, 1.1, 0), HULL)
		Kit.cylinder(model, 0.6, 0.6, 1.3, g, WHITE, Vector3.ZERO, 9)
		Kit.cylinder(model, 0.1, 0.12, 2.0, g + Vector3(0, 0.1, -1.0), Color(0.15, 0.15, 0.16), Vector3(-PI / 2.0, 0, 0))


## Placa principal e o casco embaixo dela. A base troca isto por um convés com aberturas.
func _build_main_deck(top: float) -> void:
	Kit.slab(model, PackedVector2Array([Vector2(-12, -130), Vector2(12, -130), Vector2(20, -105), Vector2(20, 122), Vector2(-20, 122), Vector2(-20, -105)]), 1.6, Vector3(0, top, 0), TAR)
	_block_plate(PLATES[0])
	_block(Vector3(35, 20, 215), Vector3(0, 6, 8))


func _block_plate(p: Rect2) -> void:
	_block(Vector3(p.size.x, 1.6, p.size.y), Vector3(p.get_center().x, DECK - 0.8, p.get_center().y))


func _paint_line(size: Vector2, x: float, z: float, color := WHITE) -> void:
	Kit.box(model, Vector3(size.x, 0.04, size.y), Vector3(x, DECK + 0.01, z), color).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_markings() -> void:
	# Faixa de pouso, com os cabos de parada
	for i in 13:
		_paint_line(Vector2(0.5, 7.0), TOUCHDOWN.x, 116.0 - i * 11.0)
	for x: float in [-17.5, -0.5]:
		_paint_line(Vector2(0.45, 150.0), x, 46.0)
	for i in 4:
		_paint_line(Vector2(16.5, 0.3), TOUCHDOWN.x, 60.0 + i * 9.0, Color(0.12, 0.12, 0.12))
	for i in 6:
		_paint_line(Vector2(1.6, 5.0), TOUCHDOWN.x - 6.2 + i * 2.5, 119.0)
	# Catapultas
	for x: float in [CATAPULT.x, 7.0]:
		_paint_line(Vector2(0.7, 116.0), x, -70.0, Color(0.16, 0.17, 0.18))
		for side: float in [-1.0, 1.0]:
			_paint_line(Vector2(0.18, 116.0), x + side * 0.7, -70.0, YELLOW)
	model.add_child(barrier)
	for i in 3:
		Kit.box(barrier, Vector3(2.6, 2.0, 0.15), Vector3(CATAPULT.x + (i - 1) * 2.7, DECK + 0.8, CATAPULT.y + 13.0), HULL.darkened(0.2), Vector3(-0.6, 0, 0))
	var name_tag := Label3D.new()
	name_tag.text = "07"
	name_tag.font_size = 200
	name_tag.pixel_size = 0.075
	name_tag.outline_size = 0
	name_tag.modulate = WHITE
	name_tag.shaded = true
	name_tag.position = Vector3(10.5, DECK + 0.05, -114.0)
	name_tag.rotation = Vector3(-PI / 2.0, 0, 0)
	model.add_child(name_tag)


func _build_tower() -> void:
	var mid := TOWER.get_center()
	var at := Vector3(mid.x, DECK, mid.y)
	var glass := Color(0.12, 0.17, 0.21)
	Kit.box(model, Vector3(9, 9, 34), at + Vector3(0, 4.5, 0), HULL)
	_block(Vector3(9, 9, 34), at + Vector3(0, 4.5, 0))
	_block(Vector3(8, 16, 16), at + Vector3(0, 16, -5))
	Kit.box(model, Vector3(9.6, 0.4, 34.6), at + Vector3(0, 9.1, 0), HULL.darkened(0.15))
	Kit.box(model, Vector3(8, 5, 15), at + Vector3(0, 11.6, -7), HULL.lightened(0.05))
	Kit.box(model, Vector3(8.3, 1.2, 15.3), at + Vector3(0, 12.4, -7), glass)
	Kit.box(model, Vector3(9.4, 0.4, 16.6), at + Vector3(0, 14.2, -7), HULL.darkened(0.15))
	Kit.box(model, Vector3(9.3, 1.0, 26), at + Vector3(0, 7.0, -2), glass)
	Kit.box(model, Vector3(5, 6, 8), at + Vector3(0.6, 12.0, 9), HULL.darkened(0.25))
	Kit.cylinder(model, 0.35, 0.6, 14, at + Vector3(0, 20.5, -6), HULL.darkened(0.1))
	for i in 3:
		Kit.box(model, Vector3(6.5 - i * 1.6, 0.25, 0.25), at + Vector3(0, 19.0 + i * 3.0, -6), HULL.darkened(0.1))
	_dish = Node3D.new()
	_dish.position = at + Vector3(0, 17.4, 0)
	model.add_child(_dish)
	Kit.cylinder(_dish, 0.3, 0.5, 6.0, Vector3(0, -3.0, 0), HULL.darkened(0.1))
	for i in 5:
		Kit.box(_dish, Vector3(1.25, 2.2, 0.15), Vector3((i - 2) * 1.2, 0.8, -0.3 + (i - 2) * (i - 2) * 0.12), WHITE.darkened(0.1), Vector3(0.1, (i - 2) * 0.14, 0))
	var lamp := Kit.box(model, Vector3(0.4, 0.4, 0.4), at + Vector3(0, 27.7, -6), Color.RED)
	lamp.material_override = Kit.mat(Color(1.0, 0.15, 0.08), 5.0)


## Aviões, helicóptero e carrinhos estacionados: só enfeite, mas sólidos.
func _build_parked() -> void:
	for i in 3:
		var p := PlaneBody.new(Color(0.42, 0.47, 0.52), Color(0.3, 0.45, 0.6))
		p.position = Vector3(12.5, DECK + PlaneBody.STANCE, 58.0 + i * 17.0)
		p.rotation.y = 0.75
		model.add_child(p)
		p.burn(0.0)
		_block(Vector3(6, 3.5, 11), p.position)
	var h := Airframe.new(Color(0.42, 0.47, 0.52))
	h.position = Vector3(13, DECK, -48)
	h.rotation.y = 0.4
	model.add_child(h)
	_block(Vector3(3, 3, 9), h.position + Vector3(0, 1.5, 0))
	for spot: Vector3 in [Vector3(15.5, DECK, -14), Vector3(9.5, DECK, 44)]:
		Kit.box(model, Vector3(1.8, 0.8, 3.0), spot + Vector3(0, 0.75, 0), YELLOW)
		Kit.box(model, Vector3(1.6, 0.7, 0.9), spot + Vector3(0, 1.4, 0.7), YELLOW.darkened(0.2))
		for x: float in [-0.85, 0.85]:
			for z: float in [-1.0, 1.0]:
				Kit.cylinder(model, 0.36, 0.36, 0.25, spot + Vector3(x, 0.36, z), Color(0.1, 0.1, 0.1), Vector3(0, 0, PI / 2.0), 9)
		_block(Vector3(2, 1.8, 3.2), spot + Vector3(0, 0.9, 0))


func _block(size: Vector3, at: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = size
	Kit.collider(self, s, at)
