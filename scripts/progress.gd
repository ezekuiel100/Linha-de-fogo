extends Node
## Autoload: histórico das missões, recorde do treino e medalhas, gravados entre uma sessão e outra.

const PATH := "user://progresso.cfg"

## `goal` é quanto falta juntar; quem conta é count(), pela chave `count`.
const MEDALS: Array[Dictionary] = [
	{"name": "Batismo de Fogo", "text": "Conclua uma missão", "count": "clears", "goal": 1, "ribbon": Color("9c3b2e")},
	{"name": "Raposa do Deserto", "text": "Conclua a missão do Deserto", "count": "mission_0", "goal": 1, "ribbon": Color("d9a24a")},
	{"name": "Punho de Aço", "text": "Conclua a missão da Planície", "count": "mission_1", "goal": 1, "ribbon": Color("6d8b45")},
	{"name": "Ninguém Fica", "text": "Resgate a equipe na Selva", "count": "mission_2", "goal": 1, "ribbon": Color("2f7a57")},
	{"name": "Ás dos Mares", "text": "Salve o porta-aviões no Mar", "count": "mission_3", "goal": 1, "ribbon": Color("2f6ea3")},
	{"name": "Sem Rastro", "text": "Conclua a Operação Sombra", "count": "mission_4", "goal": 1, "ribbon": Color("4b4a86")},
	{"name": "Força Especial", "text": "Conclua todas as missões", "count": "missions", "goal": 0, "ribbon": Color("c8ccd2")},
	{"name": "Senhor da Noite", "text": "Conclua todas as missões à noite", "count": "nights", "goal": 0, "ribbon": Color("252a4d")},
	{"name": "Veterano", "text": "Abata 100 inimigos", "count": "kills", "goal": 100, "ribbon": Color("7a2438")},
	{"name": "Olho de Águia", "text": "Acerte 25 tiros na cabeça", "count": "headshots", "goal": 25, "ribbon": Color("e07b2c")},
	{"name": "Quebra-aço", "text": "Destrua 40 veículos e canhões", "count": "wrecks", "goal": 40, "ribbon": Color("5b6470")},
	{"name": "Mestre de Tiro", "text": "Faça 600 pontos no desafio do treino", "count": "range_best", "goal": 600, "ribbon": Color("d8c13a")},
]

const EMPTY := {"won": 0, "lost": 0, "time": 0.0, "kills": 0, "headshots": 0, "wrecks": 0, "shots": 0, "hits": 0}

var stats := EMPTY.duplicate()
## Melhor tempo de cada missão concluída: a chave junta o índice e o período, como "0_dia".
var clears := {}
var range_best := 0
## Lugares da base que o jogador já conheceu.
var visited: Array[String] = []


func _ready() -> void:
	# Os testes rodam ao mesmo tempo e não podem mexer no histórico de quem joga.
	if Game.testing:
		return
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key: String in EMPTY:
		stats[key] = cfg.get_value("numeros", key, EMPTY[key])
	for key in (cfg.get_section_keys("missoes") if cfg.has_section("missoes") else PackedStringArray()):
		clears[key] = float(cfg.get_value("missoes", key))
	range_best = int(cfg.get_value("base", "treino", 0))
	visited.assign(cfg.get_value("base", "visitados", []))


func save() -> void:
	if Game.testing:
		return
	var cfg := ConfigFile.new()
	for key: String in stats:
		cfg.set_value("numeros", key, stats[key])
	for key: String in clears:
		cfg.set_value("missoes", key, clears[key])
	cfg.set_value("base", "treino", range_best)
	cfg.set_value("base", "visitados", visited)
	cfg.save(PATH)


static func key_of(mission: int, night: bool) -> String:
	return "%d_%s" % [mission, "noite" if night else "dia"]


## Melhor tempo em segundos, ou 0 se a missão ainda não foi concluída nesse período.
func best_time(mission: int, night: bool) -> float:
	return clears.get(key_of(mission, night), 0.0)


func cleared(mission: int) -> bool:
	return best_time(mission, false) > 0.0 or best_time(mission, true) > 0.0


## Soma o resultado de uma partida e devolve o nome das medalhas novas.
func record_mission(mission: int, night: bool, won: bool, time: float, numbers: Dictionary) -> Array[String]:
	var before := _earned()
	stats["won" if won else "lost"] += 1
	stats.time += time
	for key: String in numbers:
		stats[key] += numbers[key]
	if won:
		var key := key_of(mission, night)
		clears[key] = minf(clears.get(key, INF), maxf(time, 0.1))
	save()
	return _news(before)


## Devolve as medalhas novas; o recorde só muda se for superado.
func record_range(score: int) -> Array[String]:
	var before := _earned()
	range_best = maxi(range_best, score)
	save()
	return _news(before)


func visit(place: String) -> void:
	if place not in visited:
		visited.append(place)
		save()


func accuracy() -> float:
	return float(stats.hits) / stats.shots if stats.shots > 0 else 0.0


func goal(medal: Dictionary) -> int:
	return medal.goal if medal.goal > 0 else MissionList.ALL.size()


func count(medal: Dictionary) -> int:
	var what: String = medal.count
	var done := 0
	match what:
		"clears":
			return clears.size()
		"range_best":
			return range_best
		"missions", "nights":
			for i in MissionList.ALL.size():
				if best_time(i, true) > 0.0 or (what == "missions" and cleared(i)):
					done += 1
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


func _news(before: Array[String]) -> Array[String]:
	return _earned().filter(func(medal: String) -> bool: return medal not in before)
