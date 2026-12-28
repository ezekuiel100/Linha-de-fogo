class_name Hud
extends CanvasLayer
## Interface: mira, vida, munição, avisos e menus.

signal start_pressed
signal resume_pressed
signal restart_pressed
signal title_pressed
signal mission_chosen(index: int, night: bool)
signal night_vision_changed(on: bool)
signal primary_chosen(index: int)
signal loadout_pressed
signal base_pressed
signal map_pressed

const INK := Color(0.96, 0.93, 0.85)
const ACCENT := Color(0.95, 0.65, 0.2)
const DANGER := Color(0.9, 0.2, 0.15)

const FRIEND := Color("85dfff")

var squad: Squad
var player: Player
var enemies: Array[Enemy] = []
## Setas de objetivo no mundo: {pos, text}, com "armor" opcional para quem pode ser travado
var markers: Array[Dictionary] = []
## O que a missão manda proteger: a vida aparece no alto da tela.
var ward: Armor
var ward_name := ""
## Dossiês por perto, que ganham um marcador.
var finds: Array[Vector3] = []
## Devolve a linha com o andamento da partida, para a pausa.
var status := Callable()
## Tela da base aberta por cima do jogo parado.
var panel: Control
## O que fazer ao fechar uma tela aberta por cima de um menu.
var _back := Callable()

var _marker_labels: Array[Rect2] = []
var _visor: ColorRect
var _canvas: Control
var _menu: Control
var _box: VBoxContainer
var _ammo: Label
var _reserve: Label
var _prompt: Label
var _banner: Label
var _fps: Label
var _saved: Label
var _saved_tween: Tween
## Largura do texto do menu aberto.
var _wide := 640.0
var _banner_tween: Tween
var _goal_title := ""
var _goals: Array[Dictionary] = []
var _hit_t := 0.0
var _hit_kill := false
var _hurt := 0.0
var _hits_from: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# O visor lê só a imagem 3D. Mira, alertas, legendas e menus mantêm suas cores.
	if Game.night:
		_visor = ColorRect.new()
		_visor.set_anchors_preset(Control.PRESET_FULL_RECT)
		_visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/night_vision.gdshader")
		_visor.material = mat
		_visor.hide()
		add_child(_visor)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_hud)
	add_child(_canvas)

	_ammo = _label(56, Vector2(1, 1), Vector2(-250, -112), HORIZONTAL_ALIGNMENT_RIGHT, 120)
	_reserve = _label(26, Vector2(1, 1), Vector2(-120, -82), HORIZONTAL_ALIGNMENT_LEFT, 90)
	_prompt = _label(24, Vector2(0.5, 0.5), Vector2(-250, 110), HORIZONTAL_ALIGNMENT_CENTER, 500)
	# Texto mais largo que isso cresce para os dois lados.
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner = _label(34, Vector2(0.5, 0.0), Vector2(-450, 130), HORIZONTAL_ALIGNMENT_CENTER, 900)
	_banner.modulate.a = 0.0

	_menu = ColorRect.new()
	_menu.color = Color(0.07, 0.055, 0.04, 0.82)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size.x = 560
	_box.add_theme_constant_override("separation", 14)
	center.add_child(_box)

	# Fora do _canvas e depois do menu, para aparecer também com o menu aberto.
	_fps = _label(18, Vector2(1, 0), Vector2(-158, 14), HORIZONTAL_ALIGNMENT_RIGHT, 120)
	_fps.reparent(self, false)
	_fps.visible = Game.show_fps
	Game.show_fps_changed.connect(_fps.set_visible)
	_saved = _label(18, Vector2(1, 0), Vector2(-458, 38), HORIZONTAL_ALIGNMENT_RIGHT, 420)
	_saved.reparent(self, false)
	_saved.modulate.a = 0.0
	Progress.saved.connect(_show_saved)


func bind(p: Player) -> void:
	player = p
	player.damaged.connect(func(from: Vector3) -> void:
		_hurt = 1.0
		_hits_from.append({"pos": from, "t": 1.4}))
	player.weapon.hit_enemy.connect(func(killed: bool, _head: bool) -> void:
		_hit_t = 0.3 if killed else 0.16
		_hit_kill = killed)


## Cada objetivo: {text, done}
func set_objectives(title: String, goals: Array[Dictionary]) -> void:
	_goal_title = title
	_goals = goals


func banner(text: String) -> void:
	_banner.text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = _banner.create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	_banner_tween.tween_interval(3.2)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)


func _show_saved(ok: bool) -> void:
	_saved.text = "Progresso salvo" if ok else "Não foi possível salvar o progresso"
	_saved.add_theme_color_override("font_color", INK if ok else DANGER)
	if _saved_tween:
		_saved_tween.kill()
	_saved_tween = _saved.create_tween()
	_saved.modulate.a = 1.0
	_saved_tween.tween_interval(1.8 if ok else 6.0)
	_saved_tween.tween_property(_saved, "modulate:a", 0.0, 0.5)


## No campo de treinamento, o aviso desce para não cobrir o placar.
func lower_banner(on: bool) -> void:
	_banner.position.y = _canvas.size.y * 0.3 if on else 130.0


func hide_menu() -> void:
	_canvas.visible = true
	_menu.visible = false
	_drop_panel()


func open_panel(p: Control) -> void:
	hide_menu()
	panel = p
	add_child(p)
	_canvas.visible = false


## Tela da base aberta a partir de um menu; ao fechar, `back` refaz o menu de antes.
func open_over_menu(p: BasePanels, back: Callable) -> void:
	open_panel(p)
	_back = back
	p.closed.connect(_close_over_menu)


func _close_over_menu() -> void:
	var back := _back
	_drop_panel()
	back.call()


func _input(event: InputEvent) -> void:
	if panel and _back.is_valid() and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close_over_menu()


func _drop_panel() -> void:
	_back = Callable()
	if panel:
		panel.queue_free()
		panel = null


func toggle_night_vision() -> void:
	if _visor:
		_visor.visible = not _visor.visible
		night_vision_changed.emit(_visor.visible)


func night_vision_on() -> bool:
	return _visor != null and _visor.visible


func show_title() -> void:
	_open("LINHA DE FOGO", "%s     %s XP     %s     %d de %d estrelas" % [Progress.rank_title(), Career.number(Progress.xp),
		Career.cash(Progress.cash), Progress.star_count(), Secrets.star_total()])
	_button("ENTRAR NO PORTA-AVIÕES", base_pressed.emit)
	var next := Progress.next_mission()
	_button("%s CAMPANHA  ·  %s" % ["COMEÇAR A" if Progress.clears.is_empty() else "CONTINUAR A", MissionList.ALL[next].title],
		mission_chosen.emit.bind(next, MissionList.ALL[next].get("night_only", false)))
	for i in MissionList.ALL.size():
		var m := MissionList.ALL[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_box.add_child(row)
		var cell := HBoxContainer.new()
		cell.custom_minimum_size.x = 420
		row.add_child(cell)
		var label := Label.new()
		label.text = "%s  ·  %s" % [m.title, m.feature]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", INK)
		cell.add_child(label)
		cell.add_child(StarRow.new(Progress.most_stars(i)))
		for night: bool in [false, true]:
			if not night and m.get("night_only", false):
				continue
			var b := Button.new()
			b.text = "Noite  ·  " + m.weather.title if night else "Dia"
			b.custom_minimum_size = Vector2(270 if night else 100, 52)
			if m.get("night_only", false):
				b.text = "Somente à noite  ·  " + m.weather.title
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 20)
			b.add_theme_color_override("font_color", Color("bde1ff") if night else ACCENT)
			b.pressed.connect(mission_chosen.emit.bind(i, night))
			row.add_child(b)
	_pair([["Equipamentos", _open_store.bind(show_title)], ["Carreira e medalhas", _open_records.bind(show_title)]])
	_sensitivity()
	_options()
	_button("Sair", get_tree().quit)


func _open_store(back: Callable) -> void:
	open_over_menu(BasePanels.store(), back)


func _open_records(back: Callable) -> void:
	open_over_menu(BasePanels.records(), back)


func _period(m: Dictionary) -> String:
	return "Noite  ·  " + m.weather.title if Game.night else "Dia"


func _controls(m: Dictionary) -> void:
	if Game.night:
		_text("[N]  Ligar ou desligar a visão noturna", 20, Color("bde1ff"))
	_text(m.controls, 18, INK.darkened(0.2))
	if squad:
		_text("ESQUADRÃO    F1  Seguir     F2  Defender     F4 / T / clique do meio  Atacar     F5  Silêncio", 16, FRIEND)


func show_briefing(index: int) -> void:
	var m := MissionList.ALL[index]
	_open(m.title.to_upper(), _period(m), 900.0)
	_text(m.text, 19)
	_text(m.night_hint if Game.night else m.hint, 19, ACCENT)
	_challenges(index)
	_controls(m)
	_difficulty()
	if m.has("loadout"):
		_loadout()
	_button("COMEÇAR MISSÃO", start_pressed.emit)
	_pair([["Equipamentos  ·  " + Career.cash(Progress.cash), _open_store.bind(show_briefing.bind(index))], ["Voltar", show_title]])


## O que vale estrela e as pistas do que está escondido.
func _challenges(index: int) -> void:
	var rules := Secrets.ALL[index]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	_box.add_child(row)
	# Guarda-se só quantas estrelas vieram, então a contagem fica no título, e não em cada regra.
	var left := _list(row, "ESTRELAS", StarRow.new(Progress.best_stars(index, Game.night), 3, 8.0))
	for text in Secrets.star_texts(index):
		var dot := Label.new()
		dot.text = "•"
		dot.add_theme_font_size_override("font_size", 17)
		_line(left, text, dot)
	var right := _list(row, "OBJETIVOS SECRETOS  ·  DOSSIÊS: %d de %d" % [Progress.dossiers_in(index), rules.dossiers.size()])
	for i: int in rules.secrets.size():
		var known := Progress.has_secret(index, i)
		_line(right, rules.secrets[i].text if known else "???  " + rules.secrets[i].clue, StarRow.new(1 if known else 0, 1, 8.0))


func _list(row: Control, title: String, mark: Control = null) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	box.custom_minimum_size.x = 435
	box.add_theme_constant_override("separation", 3)
	row.add_child(box)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", ACCENT)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(l)
	if mark:
		head.add_child(mark)
	box.add_child(head)
	return box


func _line(box: Control, text: String, mark: Control) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	line.add_child(mark)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", INK)
	line.add_child(l)


## Botões lado a lado: cada item é [texto, ação].
func _pair(items: Array, columns := 2) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	_box.add_child(grid)
	for item: Array in items:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20 if columns == 2 else 18)
		b.pressed.connect(item[1])
		grid.add_child(b)


## Pausa na base, com atalho para as missões.
func _show_base_pause() -> void:
	_open("PAUSADO", "Porta-aviões")
	_text(MissionList.ON_FOOT, 18, INK.darkened(0.2))
	_text("A arma só sai do coldre no campo de treinamento.", 18, ACCENT)
	_button("Continuar", resume_pressed.emit)
	_button("Mapa das missões", map_pressed.emit)
	_button("Tela inicial", title_pressed.emit)
	_sensitivity()
	_options()
	_button("Sair do jogo", get_tree().quit)


func show_pause() -> void:
	if Game.at_base():
		_show_base_pause()
		return
	var m := MissionList.ALL[Game.mission]
	_open("PAUSADO", "%s  ·  %s  ·  %s" % [m.title, _period(m), Game.level().title])
	if status.is_valid():
		_text(status.call(), 20, ACCENT)
	_controls(m)
	_button("Continuar", resume_pressed.emit)
	_button("Reiniciar missão", restart_pressed.emit)
	_button("Voltar à base", base_pressed.emit)
	_button("Escolher outra missão", title_pressed.emit)
	_sensitivity()
	_options()
	_button("Sair do jogo", get_tree().quit)


## `report` vem de Progress.record_mission(), com as três estrelas da partida em `checks`.
func show_result(won: bool, summary: String, stats: String, report: Dictionary) -> void:
	_open("MISSÃO CUMPRIDA" if won else ("MISSÃO FRACASSADA" if player.alive else "VOCÊ FOI ABATIDO"), summary, 760.0)
	_text(stats, 20)
	if won:
		var goals := VBoxContainer.new()
		goals.add_theme_constant_override("separation", 3)
		goals.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		goals.custom_minimum_size.x = 520
		_box.add_child(goals)
		var texts := Secrets.star_texts(Game.mission)
		for i in texts.size():
			_line(goals, texts[i], StarRow.new(1 if report.checks[i] else 0, 1, 11.0))
		_reward(report)
		_rank_bar(report.ranks)
	else:
		_text("Sem vitória não há recompensa. Os dossiês recolhidos continuam com você.", 18, INK.darkened(0.2))
	if not report.medals.is_empty():
		_text("%s: %s  (+\u2060%s)" % ["Medalha conquistada" if report.medals.size() == 1 else "Medalhas conquistadas",
			", ".join(report.medals), Career.cash(report.medals.size() * Career.MEDAL_CASH).replace(" ", "\u00a0")], 18, ACCENT)
	var actions := [["Jogar de novo" if won else "Tentar de novo", restart_pressed.emit], ["Voltar à base", base_pressed.emit],
		["Arma e dificuldade" if MissionList.ALL[Game.mission].has("loadout") else "Dificuldade", loadout_pressed.emit],
		["Equipamentos", _open_store.bind(_reopen_menu)],
		["Outra missão", title_pressed.emit], ["Sair do jogo", get_tree().quit]]
	_pair(actions, 3)


## Volta ao menu que ficou escondido, sem refazê-lo.
func _reopen_menu() -> void:
	_menu.visible = true
	_canvas.visible = false


func _reward(report: Dictionary) -> void:
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 24)
	table.add_theme_constant_override("v_separation", 1)
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(table)
	var rows: Array = report.lines.map(func(line: Dictionary) -> Array: return [line.text, line.pay, INK, 17])
	rows.append(["Total", report.pay, ACCENT, 20])
	for row: Array in rows:
		var cells := [row[0], "+%s XP" % Career.number(row[1].x), "+" + Career.cash(row[1].y)]
		for k in cells.size():
			var l := Label.new()
			l.text = cells[k]
			l.custom_minimum_size.x = 340 if k == 0 else 90
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			l.add_theme_font_size_override("font_size", row[3])
			l.add_theme_color_override("font_color", row[2])
			table.add_child(l)


func _rank_bar(promotions: int) -> void:
	var at := Progress.rank()
	if promotions > 0:
		_text("PROMOÇÃO: %s  (+%s)" % [Career.RANKS[at].title.to_upper(), Career.cash(promotions * Career.PROMOTION_CASH)], 24, ACCENT)
	var top := at == Career.RANKS.size() - 1
	_text("%s  ·  %s XP" % [Career.RANKS[at].title, Career.number(Progress.xp)] if top else "%s  ·  %s de %s XP para %s" % [
		Career.RANKS[at].title, Career.number(Progress.xp), Career.number(Career.RANKS[at + 1].xp), Career.RANKS[at + 1].title], 18)
	var bar := Control.new()
	bar.custom_minimum_size.y = 10
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.14))
		bar.draw_rect(Rect2(0, 0, bar.size.x * Career.rank_share(Progress.xp), bar.size.y), ACCENT))
	_box.add_child(bar)


func _process(delta: float) -> void:
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if player == null:
		return
	if not get_tree().paused:
		_hit_t = maxf(_hit_t - delta, 0.0)
		_hurt = maxf(_hurt - delta * 1.6, 0.0)
		for h in _hits_from:
			h.t -= delta
		_hits_from = _hits_from.filter(func(h: Dictionary) -> bool: return h.t > 0.0)
	var w := player.weapon
	_ammo.visible = player.seat == null and player.vehicle == null and not w.holstered
	_reserve.visible = _ammo.visible
	_ammo.text = str(w.ammo)
	_ammo.modulate = DANGER if w.ammo <= w.gun.mag_size / 5 else Color.WHITE
	_reserve.text = "/ %d" % w.reserve
	_prompt.text = player.prompt
	if _ammo.visible and not w.reloading and w.ammo == 0 and w.reserve == 0:
		_prompt.text = "Sem munição: procure uma caixa verde"
	_canvas.queue_redraw()


func _draw_hud() -> void:
	if player == null or _menu.visible or player.seat:
		return
	var size := _canvas.size
	var c := size / 2.0

	# Dano: bordas vermelhas, mais fortes com pouca vida
	var low := clampf(1.0 - player.health / 45.0, 0.0, 1.0)
	var strength := clampf(_hurt * 0.4 + low * 0.45, 0.0, 0.7)
	if strength > 0.01:
		var edge := size.y * 0.24
		var on := Color(0.6, 0.02, 0.0, strength)
		var off := Color(0.6, 0.02, 0.0, 0.0)
		var tl := Vector2.ZERO
		var tr := Vector2(size.x, 0)
		var bl := Vector2(0, size.y)
		var cols := PackedColorArray([on, on, off, off])
		var itl := Vector2(edge, edge)
		var itr := Vector2(size.x - edge, edge)
		var ibl := Vector2(edge, size.y - edge)
		var ibr := size - Vector2(edge, edge)
		_canvas.draw_polygon(PackedVector2Array([tl, tr, itr, itl]), cols)
		_canvas.draw_polygon(PackedVector2Array([bl, size, ibr, ibl]), cols)
		_canvas.draw_polygon(PackedVector2Array([tl, bl, ibl, itl]), cols)
		_canvas.draw_polygon(PackedVector2Array([tr, size, ibr, itr]), cols)

	# De onde veio o tiro
	for h in _hits_from:
		var to: Vector3 = h.pos - player.global_position
		var angle := atan2(to.x, -to.z) + player.yaw - PI / 2.0
		_canvas.draw_arc(c, 120.0, angle - 0.28, angle + 0.28, 12, Color(DANGER, clampf(h.t, 0.0, 1.0)), 7.0, true)

	# Quem está começando a notar o jogador: o arco cresce até virar combate.
	for e in enemies:
		if e.aiming > 0.0:
			_draw_aim_warning(e)
		if e.state == Enemy.State.COMBAT or e.state == Enemy.State.CALL or e.awareness < 0.08 or not e.sees_player():
			continue
		var to := e.global_position - player.global_position
		var angle := atan2(to.x, -to.z) + player.yaw - PI / 2.0
		var half := 0.05 + 0.2 * e.awareness
		_canvas.draw_arc(c, 160.0, angle - half, angle + half, 12, Color(1.0, 0.85, 0.3, 0.35 + e.awareness * 0.6), 5.0, true)

	var w := player.weapon
	if w.scoped() and player.alive and not player.vehicle:
		_draw_scope()
	if player.vehicle:
		if player.alive:
			if player.vehicle is Chopper:
				_draw_chopper_sight(player.vehicle)
			elif player.vehicle is Jet:
				_draw_jet_sight(player.vehicle)
			elif player.vehicle is Tank:
				_draw_tank_sight(player.vehicle)
			elif player.vehicle is PatrolVehicle:
				_patrol_sight(player.vehicle)
	elif w.holstered:
		_canvas.draw_circle(c, 3.5, Color(0, 0, 0, 0.45))
		_canvas.draw_circle(c, 2.2, INK)
	# Mira
	elif w.aim_amount < 0.6 and player.alive and not player.sprinting:
		var px_per_rad := size.y / (2.0 * tan(deg_to_rad(player.camera.fov / 2.0)))
		var gap := 4.0 + w.spread * px_per_rad
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_canvas.draw_line(c + d * gap, c + d * (gap + 10.0), Color(0, 0, 0, 0.5), 4.0)
			_canvas.draw_line(c + d * gap, c + d * (gap + 10.0), INK, 2.0)
	if _hit_t > 0.0:
		var color := DANGER if _hit_kill else Color.WHITE
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_canvas.draw_line(c + d * 9.0, c + d * 18.0, color, 3.0)

	# Vida
	var bar := Rect2(38, size.y - 62, 260, 14)
	if not player.safe:
		_canvas.draw_rect(bar.grow(3), Color(0, 0, 0, 0.45))
	var ratio := player.health / Player.MAX_HEALTH
	if player.vehicle:
		ratio = player.vehicle.health / player.vehicle.max_health
	if not player.safe:
		_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), DANGER if ratio < 0.35 else INK)
		_string(bar.position - Vector2(0, 12), player.vehicle.hull_name if player.vehicle else "VIDA", 16)

	if player.vehicle:
		var fault := ""
		if player.vehicle.broken_track > 0:
			fault = "ESTEIRA QUEBRADA  %.1fs   " % player.vehicle.broken_track
		if player.vehicle.engine_damage > 0:
			fault += "MOTOR DANIFICADO"
		_string(bar.position - Vector2(0, 38), fault, 16, DANGER)
	if player.vehicle is Chopper:
		_draw_chopper_panel(player.vehicle)
	elif player.vehicle is Jet:
		_draw_jet_panel(player.vehicle)
	elif player.vehicle is Tank:
		_draw_tank_panel(player.vehicle)
	elif player.vehicle is PatrolVehicle:
		_string(bar.position + Vector2(0, 38), player.vehicle.status(), 16)
	elif not w.holstered:
		_draw_infantry_panel(w)

	if ward:
		var full := Rect2(size.x / 2.0 - 190.0, 58, 380, 12)
		var left := ward.health / ward.max_health
		_string(Vector2(size.x / 2.0 - 190.0, 46), ward_name, 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 380)
		_bar(full, left, DANGER if left < 0.35 else ACCENT)

	if _visor:
		var on := _visor.visible
		var status := "[N]  VISÃO NOTURNA  ·  " + ("LIGADA" if on else "DESLIGADA")
		_string(Vector2(size.x - 360, 67), status, 16, Color("8bffbd") if on else INK,
			HORIZONTAL_ALIGNMENT_RIGHT, 322)

	# Objetivos
	_string(Vector2(38, 48), _goal_title, 16, ACCENT)
	for i in _goals.size():
		var y := 80.0 + i * 32.0
		if _goals[i].get("plain", false):
			_string(Vector2(38, y), _goals[i].text, 21)
			continue
		var done: bool = _goals[i].done
		var check := Rect2(38, y - 15, 16, 16)
		_canvas.draw_rect(check, Color(0, 0, 0, 0.45))
		if done:
			_canvas.draw_rect(check.grow(-3), ACCENT)
		_canvas.draw_rect(check, INK, false, 2.0)
		_string(Vector2(66, y), _goals[i].text, 21, Color(INK, 0.55) if done else INK)
	_marker_labels.clear()
	_marker_labels.append(Rect2(c - Vector2(30, 19), Vector2(60, 38)))
	var locking := player.vehicle as Jet
	for m in markers:
		# O alvo dos mísseis já tem os colchetes em volta.
		if locking and is_instance_valid(locking.lock_target) and m.get("armor") == locking.lock_target:
			continue
		_draw_marker(m.pos, m.text)
	for at in finds:
		_draw_marker(at, "Dossiê", StarRow.GOLD)
	for e in enemies:
		if e.call > 0.0:
			_draw_marker(e.global_position + Vector3(0, 2.6, 0), "Oficial", DANGER, e.call)

	if squad and squad.visible:
		_draw_squad()
	if Game.captions and Voices.root.caption != "":
		_string(Vector2(c.x - 350.0, size.y - 52), Voices.root.caption, 22, INK, HORIZONTAL_ALIGNMENT_CENTER, 700)

	# Ação em andamento
	if player.use_progress > 0.0:
		var at := c + Vector2(0, 80)
		_canvas.draw_arc(at, 20.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 8.0, true)
		_canvas.draw_arc(at, 20.0, -PI / 2.0, -PI / 2.0 + TAU * player.use_progress, 32, ACCENT, 5.0, true)


## Luneta: tudo preto em volta do círculo e uma cruz fina no meio.
func _draw_squad() -> void:
	var y := _canvas.size.y - 210.0
	_canvas.draw_rect(Rect2(28, y - 21, 299, 104), Color(0.02, 0.04, 0.055, 0.46))
	_canvas.draw_rect(Rect2(28, y - 21, 3, 104), FRIEND)
	_marker_labels.append(Rect2(28, y - 21, 299, 104))
	var order := "Defender" if squad.holding else "Seguir"
	if squad.wiped_out:
		order = "Sem apoio"
	elif squad.target:
		order = "Atacar"
		_draw_marker(squad.aim_point() + Vector3.UP, "Alvo", FRIEND)
	elif squad.holding:
		_draw_marker(squad.anchor + Vector3.UP, "Defesa", FRIEND)
	if squad.quiet and not squad.wiped_out:
		order += "  ·  Silêncio"
	_string(Vector2(38, y), "ESQUADRÃO  /  " + order, 16, FRIEND)
	var camera := player.camera
	for member in squad.members:
		y += 24
		var color := FRIEND if member.health > 30.0 else DANGER
		_string(Vector2(38, y), member.title(), 15, INK if member.health > 0.0 else DANGER)
		if member.health <= 0.0:
			_string(Vector2(190, y), "Abatido", 14, DANGER)
			continue
		_bar(Rect2(190, y - 9, 70, 6), member.health / 100.0, color)
		_string(Vector2(265, y), "%d m" % member.global_position.distance_to(player.global_position),
			14, INK, HORIZONTAL_ALIGNMENT_RIGHT, 52)
		var head := member.global_position + Vector3.UP * 2.1
		if member.visible and camera.is_position_in_frustum(head):
			var p := camera.unproject_position(head)
			_canvas.draw_polyline(PackedVector2Array([p + Vector2(-6, -4), p, p + Vector2(6, -4)]), color, 3, true)
	if squad.notice != "":
		var center := _canvas.size * 0.5 + Vector2(0, 115)
		var span := ThemeDB.fallback_font.get_string_size(squad.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_canvas.draw_rect(Rect2(center - Vector2(span / 2 + 10, 21), Vector2(span + 20, 30)), Color(0, 0, 0, 0.75))
		_string(center - Vector2(span / 2, 0), squad.notice, 18, FRIEND)
	if Game.captions and squad.radio.caption != "":
		var line := "RÁDIO  /  " + squad.radio.caption
		var width := ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var at := Vector2((_canvas.size.x - width) * 0.5, _canvas.size.y - 97)
		_canvas.draw_rect(Rect2(at - Vector2(10, 22), Vector2(width + 20, 30)), Color(0.02, 0.04, 0.055, 0.6))
		_string(at, line, 20, FRIEND)


func _draw_scope() -> void:
	var size := _canvas.size
	var c := size / 2.0
	var r := size.y * 0.45
	var thick := size.length() / 2.0 - r + 4.0
	_canvas.draw_arc(c, r + thick / 2.0, 0.0, TAU, 96, Color(0.02, 0.02, 0.02), thick)
	_canvas.draw_arc(c, r, 0.0, TAU, 96, Color(0, 0, 0, 0.5), 8.0, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(c + d * 7.0, c + d * r, Color(0, 0, 0, 0.85), 1.5)
		_canvas.draw_line(c + d * r * 0.45, c + d * r, Color(0, 0, 0, 0.9), 5.0)
	_canvas.draw_circle(c, 1.8, DANGER)


## Arco vermelho do lado do atirador de elite: fecha até o tiro e engrossa quando o ponto trava.
func _draw_aim_warning(e: Enemy) -> void:
	var c := _canvas.size / 2.0
	var to := e.global_position - player.global_position
	var angle := atan2(to.x, -to.z) + player.yaw - PI / 2.0
	var half := lerpf(0.5, 0.05, e.aiming)
	var locked := e.aiming >= 1.0 - Enemy.AIM_LOCK / Enemy.AIM_TIME
	_canvas.draw_arc(c, 140.0, angle - half, angle + half, 16, Color(0, 0, 0, 0.4), 9.0 if locked else 6.0, true)
	_canvas.draw_arc(c, 140.0, angle - half, angle + half, 16, DANGER, 7.0 if locked else 4.0, true)


## Arma e granadas
func _draw_infantry_panel(w: Weapon) -> void:
	var size := _canvas.size
	var title := "RECARREGANDO" if w.reloading else w.gun.title
	_string(Vector2(size.x - 460, size.y - 106), title, 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 424)
	if w.reloading:
		_bar(Rect2(size.x - 222, size.y - 137, 186, 6), w.reload_progress(), ACCENT)
	for i in w.max_grenades:
		var at := Vector2(size.x - 48 - i * 24, size.y - 34)
		_canvas.draw_circle(at, 8.5, Color(0, 0, 0, 0.5))
		if i < w.grenades:
			_canvas.draw_circle(at, 6.0, ACCENT)
	_string(Vector2(size.x - 260, size.y - 28), "GRANADAS", 16, INK, HORIZONTAL_ALIGNMENT_RIGHT, 140)


## A cruz é para onde o jogador olha; o círculo é para onde o cano aponta agora.
func _patrol_sight(v: PatrolVehicle) -> void:
	var cam := player.camera
	if v.armed and not cam.is_position_behind(v.gun_hit):
		var at := cam.unproject_position(v.gun_hit)
		_canvas.draw_arc(at, 10, 0, TAU, 32, DANGER if v.overheated else INK, 2)
		_canvas.draw_circle(at, 2, INK)
	for obj in v.contacts:
		if not is_instance_valid(obj):
			continue
		var contact := obj.global_position
		if not cam.is_position_behind(contact):
			var at := cam.unproject_position(contact)
			_canvas.draw_arc(at, 14, 0, TAU, 4, DANGER, 2)
			_string(at + Vector2(17, 4), "%d m" % v.global_position.distance_to(contact), 14)


func _draw_tank_sight(tank: Tank) -> void:
	var c := _canvas.size / 2.0
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(c + d * 5.0, c + d * 14.0, Color(0, 0, 0, 0.5), 4.0)
		_canvas.draw_line(c + d * 5.0, c + d * 14.0, INK, 2.0)
	var cam := player.camera
	if not cam.is_position_behind(tank.gun_hit):
		var at := cam.unproject_position(tank.gun_hit)
		var loaded := tank.reload_left <= 0.0
		_canvas.draw_arc(at, 22.0, 0.0, TAU, 40, Color(0, 0, 0, 0.45), 5.0, true)
		if loaded:
			_canvas.draw_arc(at, 22.0, 0.0, TAU, 40, INK, 2.5, true)
		else:
			var done := 1.0 - tank.reload_left / tank.reload_time
			_canvas.draw_arc(at, 22.0, -PI / 2.0, -PI / 2.0 + TAU * done, 40, ACCENT, 3.5, true)


## Canhão, metralhadora e a posição do casco em relação ao olhar.
func _draw_tank_panel(tank: Tank) -> void:
	var size := _canvas.size
	var x := size.x - 260.0
	var loaded := tank.reload_left <= 0.0
	_string(Vector2(x, size.y - 88), "CANHÃO", 16)
	_string(Vector2(x, size.y - 88), "PRONTO" if loaded else "%.1f s" % tank.reload_left, 16,
		INK if loaded else ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_bar(Rect2(x, size.y - 78, 222, 8), 1.0 - tank.reload_left / tank.reload_time, INK if loaded else ACCENT)
	_string(Vector2(x, size.y - 40), "METRALHADORA", 16)
	if tank.overheated:
		_string(Vector2(x, size.y - 40), "ESFRIANDO", 16, DANGER, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_bar(Rect2(x, size.y - 30, 222, 8), tank.heat, DANGER if tank.overheated else ACCENT)

	var mid := Vector2(size.x - 325.0, size.y - 62.0)
	var hull := player.yaw - tank.global_rotation.y
	_canvas.draw_set_transform(mid, hull)
	_canvas.draw_rect(Rect2(-13, -22, 26, 44), Color(0, 0, 0, 0.5))
	_canvas.draw_rect(Rect2(-13, -22, 26, 44), INK, false, 2.0)
	_canvas.draw_line(Vector2(-13, -22), Vector2(13, -22), ACCENT, 4.0)
	_canvas.draw_set_transform(mid, hull - tank.turret.rotation.y)
	_canvas.draw_circle(Vector2.ZERO, 7.0, INK)
	_canvas.draw_line(Vector2.ZERO, Vector2(0, -28), INK, 3.0)
	_canvas.draw_set_transform(Vector2.ZERO)


## Cruz de mira, para onde a metralhadora aponta e o aviso de míssil.
func _draw_chopper_sight(c: Chopper) -> void:
	var mid := _canvas.size / 2.0
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(mid + d * 6.0, mid + d * 16.0, Color(0, 0, 0, 0.5), 4.0)
		_canvas.draw_line(mid + d * 6.0, mid + d * 16.0, INK, 2.0)
	for s: float in [-1.0, 1.0]:
		var bracket := PackedVector2Array([mid + Vector2(s * 26, -16), mid + Vector2(s * 34, -16), mid + Vector2(s * 34, 16), mid + Vector2(s * 26, 16)])
		_canvas.draw_polyline(bracket, Color(0, 0, 0, 0.5), 4.0)
		_canvas.draw_polyline(bracket, INK if c.rockets > 0 else DANGER, 2.0)
	var cam := player.camera
	if not cam.is_position_behind(c.gun_hit):
		var at := cam.unproject_position(c.gun_hit)
		if at.distance_to(mid) > 14.0:
			_canvas.draw_arc(at, 7.0, 0.0, TAU, 20, Color(INK, 0.7), 2.0, true)
	_draw_threat(c)


## Arco vermelho ou amarelo do lado de onde vem o míssil ou o radar.
func _draw_threat(c: Aircraft) -> void:
	var mid := _canvas.size / 2.0
	if c.threat == Aircraft.Threat.NONE:
		return
	var missile := c.threat == Aircraft.Threat.MISSILE
	var color := DANGER if missile else ACCENT
	var to := c.threat_pos - c.global_position
	var angle := atan2(to.x, -to.z) + player.yaw - PI / 2.0
	_canvas.draw_arc(mid, 150.0, angle - 0.22, angle + 0.22, 12, Color(0, 0, 0, 0.5), 11.0, true)
	_canvas.draw_arc(mid, 150.0, angle - 0.22, angle + 0.22, 12, color, 7.0, true)
	if missile and Engine.get_physics_frames() / 6 % 4 == 0:
		return
	var text := "RADAR TRAVANDO"
	if missile:
		text = "MÍSSIL!  [G] ISCAS" if c.flares_left <= 0.0 else "MÍSSIL!  DESVIE"
	_string(mid + Vector2(-250, -178), text, 26, color, HORIZONTAL_ALIGNMENT_CENTER, 500)


## Cruz para onde se olha, círculo para onde o nariz aponta e colchetes no alvo dos mísseis.
func _draw_jet_sight(j: Jet) -> void:
	var mid := _canvas.size / 2.0
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_canvas.draw_line(mid + d * 6.0, mid + d * 16.0, Color(0, 0, 0, 0.5), 4.0)
		_canvas.draw_line(mid + d * 6.0, mid + d * 16.0, INK, 2.0)
	if j.phase != Jet.Phase.FLYING:
		return
	var cam := player.camera
	if not cam.is_position_behind(j.gun_hit):
		var nose := cam.unproject_position(j.gun_hit)
		if nose.distance_to(mid) > 14.0:
			_canvas.draw_arc(nose, 20.0, 0.0, TAU, 40, Color(0, 0, 0, 0.45), 5.0, true)
			_canvas.draw_arc(nose, 20.0, 0.0, TAU, 40, Color(INK, 0.85), 2.0, true)
	if is_instance_valid(j.lock_target) and j.lock_target.alive and not cam.is_position_behind(j.lock_target.center()):
		_draw_lock(cam.unproject_position(j.lock_target.center()), j)
	_draw_threat(j)


## Os colchetes fecham sobre o alvo; ao travar, ficam vermelhos.
func _draw_lock(at: Vector2, j: Jet) -> void:
	var locked := j.lock >= 1.0
	var reach := lerpf(58.0, 30.0, j.lock)
	var color := DANGER if locked else ACCENT
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var corner := at + s * reach
		var line := PackedVector2Array([corner - Vector2(s.x * 11.0, 0), corner, corner - Vector2(0, s.y * 11.0)])
		_canvas.draw_polyline(line, Color(0, 0, 0, 0.5), 5.0)
		_canvas.draw_polyline(line, color, 3.0)
	_string(at + Vector2(-120, -reach - 10.0), "%d m" % player.global_position.distance_to(j.lock_target.global_position), 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 240)
	if locked:
		_string(at + Vector2(-120, reach + 24.0), "TRAVADO", 16, color, HORIZONTAL_ALIGNMENT_CENTER, 240)


## Canhão, mísseis, iscas, altitude, velocidade e potência.
func _draw_jet_panel(j: Jet) -> void:
	var size := _canvas.size
	var x := size.x - 260.0
	_string(Vector2(x, size.y - 124), "CANHÃO", 16)
	if j.overheated:
		_string(Vector2(x, size.y - 124), "ESFRIANDO", 16, DANGER, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_bar(Rect2(x, size.y - 114, 222, 8), j.heat, DANGER if j.overheated else ACCENT)
	_string(Vector2(x, size.y - 78), "MÍSSEIS", 16)
	for i in Jet.MISSILES:
		var slot := Rect2(x + i * 57.0, size.y - 69, 51, 10)
		_canvas.draw_rect(slot.grow(2), Color(0, 0, 0, 0.45))
		if i < j.missiles:
			_canvas.draw_rect(slot, INK)
	_draw_flares(j)
	_string(Vector2(38, size.y - 108), "ALTITUDE  %d m" % roundi(j.altitude), 18)
	_string(Vector2(210, size.y - 108), "%d km/h" % roundi(j.speed * 3.6), 18)


func _draw_flares(c: Aircraft) -> void:
	var size := _canvas.size
	var x := size.x - 260.0
	var ready := c.flares_left <= 0.0
	_string(Vector2(x, size.y - 34), "ISCAS", 16)
	_string(Vector2(x, size.y - 34), "PRONTAS" if ready else "%.0f s" % ceilf(c.flares_left), 16,
		INK if ready else ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_bar(Rect2(x, size.y - 25, 222, 8), 1.0 - c.flares_left / Aircraft.FLARE_RELOAD, INK if ready else ACCENT)


## Metralhadora, foguetes, iscas, altitude e velocidade.
func _draw_chopper_panel(c: Chopper) -> void:
	var size := _canvas.size
	var x := size.x - 260.0
	_string(Vector2(x, size.y - 124), "METRALHADORA", 16)
	if c.overheated:
		_string(Vector2(x, size.y - 124), "ESFRIANDO", 16, DANGER, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	_bar(Rect2(x, size.y - 114, 222, 8), c.heat, DANGER if c.overheated else ACCENT)
	_string(Vector2(x, size.y - 78), "FOGUETES", 16)
	for i in Chopper.ROCKETS:
		var slot := Rect2(x + i * 18.6, size.y - 69, 13, 10)
		_canvas.draw_rect(slot.grow(2), Color(0, 0, 0, 0.45))
		if i < c.rockets:
			_canvas.draw_rect(slot, INK)
	_draw_flares(c)
	var speed := Vector2(c.velocity.x, c.velocity.z).length() * 3.6
	_string(Vector2(38, size.y - 108), "ALTITUDE  %d m" % maxi(roundi(c.altitude), 0), 18)
	_string(Vector2(196, size.y - 108), "%d km/h" % roundi(speed), 18)


func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	_canvas.draw_rect(rect.grow(2), Color(0, 0, 0, 0.45))
	_canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)


## Losango sobre o objetivo; fora da tela, fica preso à borda apontando o lado certo.
## `progress` desenha um anel em volta, como o do pedido de reforços.
func _draw_marker(pos: Vector3, text: String, color := ACCENT, progress := 0.0) -> void:
	var cam := player.camera
	var size := _canvas.size
	var area := Rect2(Vector2(70, 150), size - Vector2(140, 330))
	var local := cam.global_transform.affine_inverse() * pos
	var p := Vector2.ZERO
	if local.z < -0.1:
		p = cam.unproject_position(pos)
	if local.z >= -0.1 or not area.has_point(p):
		var dir := Vector2(local.x, -local.y)
		if local.z > 0.0:
			dir.y = maxf(absf(dir.y), local.z * 0.5)
		if dir.length() < 0.01:
			dir = Vector2.DOWN
		var mid := area.get_center()
		var reach := area.size / 2.0
		if local.z < -0.1:
			dir = p - mid
		p = mid + dir * minf(reach.x / maxf(absf(dir.x), 0.001), reach.y / maxf(absf(dir.y), 0.001))
	# Perto do centro fica discreto, para não atrapalhar a mira.
	var alpha := 0.35 if p.distance_to(size / 2.0) < 90.0 else 0.95
	for ring: Array in [[11.0, Color(0, 0, 0, alpha * 0.5)], [8.0, Color(color, alpha)]]:
		var r: float = ring[0]
		_canvas.draw_colored_polygon(PackedVector2Array([
			p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), ring[1])
	if progress > 0.0:
		_canvas.draw_arc(p, 17.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 6.0, true)
		_canvas.draw_arc(p, 17.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 32, color, 4.0, true)
	var title := "%s  %d m" % [text, player.global_position.distance_to(pos)]
	var width := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 14
	var x := clampf(p.x - width * 0.5, 6, size.x - width - 6)
	var label := Rect2(x, p.y - (42 if progress <= 0.0 else 50), width, 23)
	# Separe as legendas dos alvos agrupados sem deslocar os losangos da mira.
	var below := p.y < size.y * 0.35 or (p.y > size.y * 0.5 and p.y < size.y * 0.68)
	var rise := 25.0 if below else -25.0
	if below:
		label.position.y = p.y + (19 if progress <= 0.0 else 27)
	for i in _marker_labels.size():
		var occupied := false
		for other in _marker_labels:
			if label.intersects(other):
				occupied = true
				break
		if not occupied:
			break
		label.position.y += rise
	_marker_labels.append(label)
	var opacity := 0.72 if alpha < 0.5 else 1.0
	_canvas.draw_rect(label, Color(0.01, 0.02, 0.03, 0.5 * opacity))
	_string(label.position + Vector2(7, 17), title, 16, Color(INK, opacity))


func _string(at: Vector2, text: String, font_size: int, color := INK,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	_canvas.draw_string_outline(font, at, text, align, width, font_size, 3, Color(0, 0, 0, 0.55 * color.a))
	_canvas.draw_string(font, at, text, align, width, font_size, color)


func _label(font_size: int, anchor: Vector2, offset: Vector2, align: HorizontalAlignment, width := 600.0) -> Label:
	var l := Label.new()
	l.anchor_left = anchor.x
	l.anchor_right = anchor.x
	l.anchor_top = anchor.y
	l.anchor_bottom = anchor.y
	l.offset_left = offset.x
	l.offset_top = offset.y
	l.offset_right = offset.x + width
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 6)
	_canvas.add_child(l)
	return l


func _open(title: String, subtitle: String, wide := 640.0) -> void:
	_drop_panel()
	_wide = wide
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_text(title, 58, ACCENT)
	if subtitle != "":
		_text(subtitle, 22)
	_menu.visible = true
	_canvas.visible = false


func _text(text: String, font_size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _wide
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	_box.add_child(l)
	return l


## Escolha da arma principal, com a descrição da que está marcada.
func _loadout() -> void:
	var names := []
	var locked := []
	for i in Gun.PRIMARIES.size():
		locked.append(not Progress.owns_gun(i))
		names.append(Gun.PRIMARIES[i].title + ("  " + Career.cash(Career.GUNS[i].price) if locked[i] else ""))
	_choice("ARMA", names, Game.primary,
		func(i: int) -> String: return Gun.PRIMARIES[i].about, primary_chosen.emit, locked)


func _difficulty() -> void:
	_choice("DIFICULDADE", Career.LEVELS.map(func(l: Dictionary) -> String: return l.title), Game.difficulty,
		func(i: int) -> String: return Career.LEVELS[i].about, Game.set_difficulty)


## Linha de botões em que um fica marcado, com a descrição dele embaixo.
func _choice(title: String, names: Array, current: int, describe: Callable, action: Callable, locked := []) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_box.add_child(row)
	var about := _text("%s  ·  %s" % [title, describe.call(current)], 17, ACCENT)
	var chosen := StyleBoxFlat.new()
	chosen.bg_color = ACCENT
	chosen.set_corner_radius_all(3)
	chosen.set_content_margin_all(4)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.disabled = i < locked.size() and locked[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size.y = 42
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		for state: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, chosen)
			b.add_theme_color_override("font_%s_color" % state, Color(0.1, 0.07, 0.03))
		b.pressed.connect(func() -> void:
			about.text = "%s  ·  %s" % [title, describe.call(i)]
			action.call(i))
		row.add_child(b)


func _button(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 52
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(action)
	_box.add_child(b)


func _options() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	_box.add_child(row)
	var fps := _check(row, "Mostrar FPS (F3)", Game.show_fps, Game.set_show_fps)
	# A tecla F3 também funciona com o menu aberto.
	Game.show_fps_changed.connect(fps.set_pressed_no_signal)
	_check(row, "Legendas das falas", Game.captions, Game.set_captions)


func _check(row: Control, text: String, on: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.button_pressed = on
	b.toggled.connect(action)
	row.add_child(b)
	return b


func _sensitivity() -> void:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	label.text = "Sensibilidade do mouse: %.1f" % Game.sensitivity
	_box.add_child(label)
	var s := HSlider.new()
	s.min_value = 0.2
	s.max_value = 3.0
	s.step = 0.1
	s.value = Game.sensitivity
	s.value_changed.connect(func(v: float) -> void:
		Game.sensitivity = v
		label.text = "Sensibilidade do mouse: %.1f" % v
		Game.save_config())
	_box.add_child(s)
