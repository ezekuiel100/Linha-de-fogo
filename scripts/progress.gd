extends Node
## Autoload: a campanha gravada. Histórico das missões, carreira, compras, segredos e medalhas.
## Tudo é salvo sozinho a cada mudança; as regras e os preços ficam em career.gd.

## Avisa que a campanha foi gravada, ou que a gravação falhou.
signal saved(ok: bool)

const PATH := "user://progresso.cfg"
## Cópia da gravação anterior, usada se a principal se perder ou estragar.
const BACKUP := ".bak"
const Roster := preload("res://scripts/roster.gd")

## `goal` é quanto falta juntar; quem conta é count(), pela chave `count`.
const MEDALS: Array[Dictionary] = [
	{"name": "Batismo de Fogo", "text": "Conclua uma missão", "count": "clears", "goal": 1, "ribbon": Color("9c3b2e")},
	{"name": "Raposa do Deserto", "text": "Conclua a missão do Deserto", "count": "mission_0", "goal": 1, "ribbon": Color("d9a24a")},
	{"name": "Punho de Aço", "text": "Conclua a missão da Planície", "count": "mission_1", "goal": 1, "ribbon": Color("6d8b45")},
	{"name": "Ninguém Fica", "text": "Resgate a equipe na Selva", "count": "mission_2", "goal": 1, "ribbon": Color("2f7a57")},
	{"name": "Ás dos Mares", "text": "Salve o porta-aviões no Mar", "count": "mission_3", "goal": 1, "ribbon": Color("2f6ea3")},
	{"name": "Sem Rastro", "text": "Conclua a Operação Sombra", "count": "mission_4", "goal": 1, "ribbon": Color("4b4a86")},
	{"name": "Corredor Seguro", "text": "Resgate os três reféns na Cidade", "count": "mission_5", "goal": 1, "ribbon": Color("269889")},
	{"name": "Força Especial", "text": "Conclua todas as missões", "count": "missions", "goal": 0, "ribbon": Color("c8ccd2")},
	{"name": "Senhor da Noite", "text": "Conclua todas as missões à noite", "count": "nights", "goal": 0, "ribbon": Color("252a4d")},
	{"name": "Veterano", "text": "Abata 100 inimigos", "count": "kills", "goal": 100, "ribbon": Color("7a2438")},
	{"name": "Olho de Águia", "text": "Acerte 25 tiros na cabeça", "count": "headshots", "goal": 25, "ribbon": Color("e07b2c")},
	{"name": "Quebra-aço", "text": "Destrua 40 veículos e canhões", "count": "wrecks", "goal": 40, "ribbon": Color("5b6470")},
	{"name": "Mestre de Tiro", "text": "Faça 600 pontos no desafio do treino", "count": "range_best", "goal": 600, "ribbon": Color("d8c13a")},
	{"name": "Piloto Completo", "text": "Ganhe ouro nas três provas de veículos", "count": "trials", "goal": 3, "ribbon": Color("3f8f8a")},
	{"name": "Três Estrelas", "text": "Consiga três estrelas em uma missão", "count": "perfect", "goal": 1, "ribbon": Color("c99a2e")},
	{"name": "Constelação", "text": "Consiga todas as estrelas, de dia e à noite", "count": "stars", "goal": 0, "ribbon": Color("3b57a8")},
	{"name": "Segundas Intenções", "text": "Cumpra todos os objetivos secretos", "count": "secrets", "goal": 0, "ribbon": Color("5d3f73")},
	{"name": "Arquivo Completo", "text": "Encontre todos os dossiês", "count": "dossiers", "goal": 0, "ribbon": Color("8a6a43")},
	{"name": "Tropa de Elite", "text": "Conclua uma missão na dificuldade Elite", "count": "elite", "goal": 1, "ribbon": Color("1f1f24")},
	{"name": "Alto Comando", "text": "Chegue à patente de General", "count": "rank", "goal": 13, "ribbon": Color("b0282a")},
]

const EMPTY := {"won": 0, "lost": 0, "time": 0.0, "kills": 0, "headshots": 0, "wrecks": 0, "shots": 0, "hits": 0}

var stats := EMPTY.duplicate()
var roster := Roster.new()
## Melhor tempo de cada missão concluída: a chave junta o índice e o período, como "0_dia".
var clears := {}
## Mais estrelas em uma só partida, com as mesmas chaves de `clears`.
var stars := {}
## Dificuldades já vencidas, um bit para cada, com as mesmas chaves.
var levels := {}
var range_best := 0
## Melhor tempo em cada prova de veículos, com as chaves de Career.TRIALS.
var trials := {}
## Exercícios de veículos já concluídos, como "tanque_pista".
var lessons: Array[String] = []
var xp := 0
var cash := 0
## Compras: ver gun_id() e part_id() em career.gd e os `id` de Career.GEAR.
var owned: Array[String] = []
## Objetivos secretos cumpridos e dossiês encontrados, como "0_1": missão e posição.
var secrets: Array[String] = []
var dossiers: Array[String] = []
## Lugares da base que o jogador já conheceu.
var visited: Array[String] = []

## A gravação lida já tinha carreira; as antigas só tinham tempos e estatísticas.
var _has_career := false


func _ready() -> void:
	# Os testes rodam ao mesmo tempo e não podem mexer no histórico de quem joga.
	if Game.testing:
		return
	var found := load_from(PATH) or load_from(PATH + BACKUP)
	# Quem já jogava antes de haver compras fica com a arma e as peças que usava.
	if not found or not _has_career:
		_keep_current_kit()
		save()
	if not owns_gun(Game.primary):
		Game.set_primary(0)


func load_from(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or not cfg.has_section("numeros"):
		return false
	for key: String in EMPTY:
		stats[key] = cfg.get_value("numeros", key, EMPTY[key])
	for part: Array in [["missoes", clears], ["estrelas", stars], ["dificuldades", levels], ["provas", trials]]:
		part[1].clear()
		for key in (cfg.get_section_keys(part[0]) if cfg.has_section(part[0]) else PackedStringArray()):
			part[1][key] = cfg.get_value(part[0], key)
	range_best = int(cfg.get_value("base", "treino", 0))
	visited.assign(cfg.get_value("base", "visitados", []))
	lessons.assign(cfg.get_value("base", "aulas", []))
	_has_career = cfg.has_section("carreira")
	xp = int(cfg.get_value("carreira", "experiencia", 0))
	cash = int(cfg.get_value("carreira", "dinheiro", 0))
	owned.assign(cfg.get_value("carreira", "compras", []))
	secrets.assign(cfg.get_value("carreira", "segredos", []))
	dossiers.assign(cfg.get_value("carreira", "dossies", []))
	roster.read(cfg)
	return true


func save() -> void:
	if not Game.testing:
		saved.emit(save_to(PATH))


## Grava em um arquivo à parte e só depois troca: uma queda no meio não estraga a campanha.
func save_to(path: String) -> bool:
	var cfg := ConfigFile.new()
	for key: String in stats:
		cfg.set_value("numeros", key, stats[key])
	for part: Array in [["missoes", clears], ["estrelas", stars], ["dificuldades", levels], ["provas", trials]]:
		for key: String in part[1]:
			cfg.set_value(part[0], key, part[1][key])
	cfg.set_value("base", "treino", range_best)
	cfg.set_value("base", "visitados", visited)
	cfg.set_value("base", "aulas", lessons)
	cfg.set_value("carreira", "experiencia", xp)
	cfg.set_value("carreira", "dinheiro", cash)
	cfg.set_value("carreira", "compras", owned)
	cfg.set_value("carreira", "segredos", secrets)
	cfg.set_value("carreira", "dossies", dossiers)
	roster.write(cfg)
	var fresh := path + ".tmp"
	if cfg.save(fresh) != OK:
		return false
	# Só uma gravação que ainda abre vira cópia de segurança.
	var old := ConfigFile.new()
	if old.load(path) == OK and old.has_section("numeros"):
		DirAccess.rename_absolute(path, path + BACKUP)
	return DirAccess.rename_absolute(fresh, path) == OK


func _keep_current_kit() -> void:
	if Game.primary > 0:
		_own(Career.gun_id(Game.primary))
	for index: int in Game.mods:
		for slot: String in Game.mods[index]:
			if int(Game.mods[index][slot]) > 0:
				_own(Career.gun_id(index))
				_own(Career.part_id(index, slot, Game.mods[index][slot]))


# --- Carreira ----------------------------------------------------------------

func rank() -> int:
	return Career.rank_at(xp)


func rank_title() -> String:
	return Career.RANKS[rank()].title


func owns_gun(index: int) -> bool:
	return Career.GUNS[index].price == 0 or Career.gun_id(index) in owned


func owns_part(index: int, slot: String, part: int) -> bool:
	return Career.PARTS[slot][part] == 0 or Career.part_id(index, slot, part) in owned


func has_gear(id: String) -> bool:
	return id in owned


## Só os escalados têm a preferência gravada, uma vez por confirmação.
func equip_squad(plan: Game.Plan) -> void:
	var changed := false
	for role in plan.roles:
		var id := plan.soldiers[role]
		var item := plan.gear_for(role)
		if item in Roster.options(role) and roster.gear[id] != item:
			roster.gear[id] = item
			changed = true
	if changed:
		save()


## Motivo para não poder comprar, ou "" quando pode.
func buy_block(price: int, min_rank := 0) -> String:
	if rank() < min_rank:
		return "Exige a patente " + Career.RANKS[min_rank].title
	if cash < price:
		return "Faltam " + Career.cash(price - cash)
	return ""


func buy(id: String, price: int, min_rank := 0) -> bool:
	if id in owned or buy_block(price, min_rank) != "":
		return false
	cash -= price
	_own(id)
	save()
	return true


func _own(id: String) -> void:
	if id not in owned:
		owned.append(id)


## Soma a recompensa. Cada promoção vem com um prêmio em dinheiro; devolve quantas houve.
func _gain(pay: Vector2i) -> int:
	var before := rank()
	xp += pay.x
	cash += pay.y
	var steps := rank() - before
	cash += steps * Career.PROMOTION_CASH
	return steps


# --- Missões -----------------------------------------------------------------

static func key_of(mission: int, night: bool) -> String:
	return "%d_%s" % [mission, "noite" if night else "dia"]


## Melhor tempo em segundos, ou 0 se a missão ainda não foi concluída nesse período.
func best_time(mission: int, night: bool) -> float:
	return clears.get(key_of(mission, night), 0.0)


func cleared(mission: int) -> bool:
	return best_time(mission, false) > 0.0 or best_time(mission, true) > 0.0


## Cumprir a missão já vale uma estrela, mesmo em gravações de antes das estrelas.
func best_stars(mission: int, night: bool) -> int:
	return maxi(int(stars.get(key_of(mission, night), 0)), 1 if best_time(mission, night) > 0.0 else 0)


func most_stars(mission: int) -> int:
	return maxi(best_stars(mission, false), best_stars(mission, true))


## Dificuldade mais alta já vencida, ou -1.
func best_level(mission: int, night: bool) -> int:
	var won := int(levels.get(key_of(mission, night), 0))
	for i in range(Career.LEVELS.size() - 1, -1, -1):
		if won & (1 << i):
			return i
	return -1


func has_secret(mission: int, index: int) -> bool:
	return "%d_%d" % [mission, index] in secrets


func has_dossier(mission: int, index: int) -> bool:
	return "%d_%d" % [mission, index] in dossiers


func dossiers_in(mission: int) -> int:
	return dossiers.filter(func(id: String) -> bool: return id.begins_with("%d_" % mission)).size()


## Por onde a campanha continua: a primeira missão que falta e, depois, a de menos estrelas.
func next_mission() -> int:
	var best := 0
	for i in MissionList.ALL.size():
		if MissionList.ALL[i].get("optional", false):
			continue
		if not cleared(i):
			return i
		if most_stars(i) < most_stars(best):
			best = i
	return best


## Soma o resultado de uma partida. `feats` traz a dificuldade, as estrelas e os segredos dela.
## Devolve o que mostrar: linhas da recompensa, total, promoções, medalhas novas e segredos novos.
func record_mission(mission: int, night: bool, won: bool, time: float, numbers: Dictionary, feats := {}) -> Dictionary:
	var before := _earned()
	stats["won" if won else "lost"] += 1
	stats.time += time
	for key: String in numbers:
		stats[key] += numbers[key]
	var report := {"lines": [] as Array[Dictionary], "pay": Vector2i.ZERO, "ranks": 0, "medals": [] as Array[String]}
	if won:
		var key := key_of(mission, night)
		var level: int = feats.get("level", 1)
		var shine: int = feats.get("stars", 1)
		var past := int(levels.get(key, 0))
		var lines := Career.mission_pay(level, shine, numbers, past & (1 << level) == 0)
		levels[key] = past | (1 << level)
		stars[key] = maxi(best_stars(mission, night), shine)
		clears[key] = minf(clears.get(key, INF), maxf(time, 0.1))
		for i: int in feats.get("secrets", []):
			if not has_secret(mission, i):
				secrets.append("%d_%d" % [mission, i])
				lines.append({"text": "Objetivo secreto: " + Secrets.ALL[mission].secrets[i].title, "pay": Career.PAY_SECRET})
		for line in lines:
			report.pay += line.pay
		report.lines = lines
		report.ranks = _gain(report.pay)
	if mission in Game.Plan.SQUAD_MISSIONS:
		report.squad = roster.record(won, feats.get("squad", {}))
	report.medals = _news(before)
	save()
	return report


## Dossiê recolhido: vale na hora, mesmo que a missão fracasse depois. Devolve o texto do aviso.
func find_dossier(mission: int, index: int) -> String:
	if has_dossier(mission, index):
		return ""
	var before := _earned()
	dossiers.append("%d_%d" % [mission, index])
	var steps := _gain(Career.PAY_DOSSIER)
	var medals := _news(before)
	save()
	var list: Array = Secrets.ALL[mission].dossiers
	var text := "Dossiê %d de %d: %s" % [dossiers_in(mission), list.size(), list[index].title]
	if steps > 0:
		text += "  ·  Promoção: " + rank_title()
	if not medals.is_empty():
		text += "  ·  Medalha: " + ", ".join(medals)
	return text


## Devolve as medalhas novas; o recorde só muda se for superado.
func record_range(score: int) -> Array[String]:
	var before := _earned()
	range_best = maxi(range_best, score)
	var medals := _news(before)
	save()
	return medals


## Prova de veículos concluída. Devolve as medalhas novas; o tempo só muda se for melhor.
func record_trial(trial: String, seconds: float) -> Array[String]:
	var before := _earned()
	trials[trial] = minf(trials.get(trial, INF), maxf(seconds, 0.1))
	var medals := _news(before)
	save()
	return medals


func learn(lesson: String) -> void:
	if lesson not in lessons:
		lessons.append(lesson)
		save()


## Provas de veículos em que o melhor tempo vale ouro.
func golds() -> int:
	return Career.TRIALS.keys().filter(func(id: String) -> bool: return Career.grade(id, trials.get(id, 0.0)) == 0).size()


func visit(place: String) -> void:
	if place not in visited:
		visited.append(place)
		save()


func accuracy() -> float:
	return float(stats.hits) / stats.shots if stats.shots > 0 else 0.0


# --- Medalhas ----------------------------------------------------------------

func star_count() -> int:
	var n := 0
	for i in MissionList.ALL.size():
		n += best_stars(i, false) + best_stars(i, true)
	return n


func goal(medal: Dictionary) -> int:
	if medal.goal > 0:
		return medal.goal
	match medal.count:
		"stars":
			return Secrets.star_total()
		"secrets", "dossiers":
			return Secrets.total(medal.count)
	return MissionList.ALL.size()


func count(medal: Dictionary) -> int:
	var what: String = medal.count
	var done := 0
	match what:
		"clears":
			return clears.size()
		"range_best":
			return range_best
		"trials":
			return golds()
		"stars":
			return star_count()
		"secrets":
			return secrets.size()
		"dossiers":
			return dossiers.size()
		"rank":
			return rank()
		"perfect", "elite", "missions", "nights":
			for i in MissionList.ALL.size():
				var hit := false
				match what:
					"perfect":
						hit = most_stars(i) == 3
					"elite":
						hit = maxi(best_level(i, false), best_level(i, true)) == Career.LEVELS.size() - 1
					"missions":
						hit = cleared(i)
					"nights":
						hit = best_time(i, true) > 0.0
				done += 1 if hit else 0
			return done
	if what.begins_with("mission_"):
		return 1 if cleared(what.trim_prefix("mission_").to_int()) else 0
	return int(stats[what])


func has_medal(medal: Dictionary) -> bool:
	return count(medal) >= goal(medal)


func medals_won() -> int:
	return _earned().size()


func _earned() -> Array[String]:
	var list: Array[String] = []
	for m in MEDALS:
		if has_medal(m):
			list.append(m.name)
	return list


## Medalhas conquistadas desde `before`, já com o prêmio em dinheiro de cada uma.
func _news(before: Array[String]) -> Array[String]:
	var fresh := _earned().filter(func(medal: String) -> bool: return medal not in before)
	cash += fresh.size() * Career.MEDAL_CASH
	return fresh
