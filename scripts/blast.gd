class_name Blast
## Explosão: fere quem estiver por perto e sem proteção.

const NOISE := 80.0
const PLAYER_SCALE := 0.75


## Devolve um item por inimigo atingido: verdadeiro se morreu.
## `skip` é o blindado que já levou o impacto direto; `armor_scale` reduz o dano nos demais.
static func at(pos: Vector3, radius: float, damage: float, skip: Armor = null, armor_scale := 1.0) -> Array[bool]:
	var tree := Fx.root.get_tree()
	var kills: Array[bool] = []
	Fx.root.explosion(pos, radius / 7.0)
	Sfx.play_at("explosion", pos, 8.0, 300.0)

	for e: Enemy in tree.get_nodes_in_group("enemies"):
		var amount := _damage_at(pos, e.global_position + Vector3(0, 1.1, 0), radius, damage)
		if amount > 0.0:
			e.take_damage(amount, pos)
			kills.append(not e.is_alive())
	for target: PracticeTarget in tree.get_nodes_in_group("practice"):
		var amount := _damage_at(pos, target.global_position + Vector3(0, 1.1, 0), radius, damage)
		if amount > 0.0:
			kills.append(target.take_hit(amount, false))
	for civil: Hostage in tree.get_nodes_in_group("hostages"):
		var amount := _damage_at(pos, civil.chest(), radius, damage)
		if amount > 0.0:
			civil.take_damage(amount)
	for member: SquadMember in tree.get_nodes_in_group("squad"):
		var amount := _damage_at(pos, member.chest(), radius, damage)
		if amount > 0.0:
			member.take_damage(amount * PLAYER_SCALE)
	for a: Armor in tree.get_nodes_in_group("armor"):
		if a == skip:
			continue
		# A distância conta a partir da lataria, e não do centro.
		var amount := _damage_at(pos, a.center(), radius + 2.0, damage, 1.2 if a.soft else 0.3) * (1.0 if a.soft else armor_scale)
		if amount > 0.0:
			a.take_damage(amount, pos)
			if a.team == Armor.Team.ENEMY:
				kills.append(not a.alive)
	for c: Crushable in tree.get_nodes_in_group("crushable"):
		if c.global_position.distance_to(pos) < radius * 0.6:
			c.crush(c.global_position - pos)
	tree.call_group("enemies", "hear", pos, NOISE)

	var player: Player = tree.get_first_node_in_group("player")
	if player:
		var dist := player.global_position.distance_to(pos)
		player.add_shake(clampf(1.3 - dist / (radius * 5.0), 0.0, 1.0))
		var amount := _damage_at(pos, player.chest(), radius, damage) * PLAYER_SCALE
		if amount > 0.0:
			player.take_damage(amount, pos, true)
	# Primeiro calcula a proteção de todas as paredes intactas. Uma brecha
	# só deixa passar os próximos disparos e explosões.
	var origin := pos + Vector3.UP * 0.2
	var reach := minf(radius * 0.48, damage / 55.0)
	var broken := tree.get_nodes_in_group("masonry").filter(func(panel: Node) -> bool:
		return panel.exposed(origin, reach))
	for panel in broken:
		panel.collapse(origin)
	if not broken.is_empty():
		Sfx.play_at("crack", pos, 1.0)
	return kills


## `lift` é a altura de onde a onda parte: maior passa por cima de proteção baixa.
## Dano cheio bem perto, caindo até zero na borda; paredes e sacos de areia protegem.
static func _damage_at(pos: Vector3, target: Vector3, radius: float, damage: float, lift := 0.3) -> float:
	var origin := pos + Vector3(0, lift, 0)
	var share := clampf(1.15 - origin.distance_to(target) / radius, 0.0, 1.0)
	if share <= 0.0:
		return 0.0
	var q := PhysicsRayQueryParameters3D.create(origin, target, Game.LAYER_WORLD)
	if Fx.root.get_world_3d().direct_space_state.intersect_ray(q):
		return 0.0
	return damage * share
