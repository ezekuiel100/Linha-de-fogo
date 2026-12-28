extends RefCounted
## As chaves da ficha são permanentes. A ordem na mesa e o nome de exibição podem mudar.

const BY_ROLE := [["lima", "reis"], ["vaz", "luz"], ["cruz", "melo"]]
const NAMES := {
	"lima": "Caio Lima", "reis": "André Reis",
	"vaz": "Bruno Vaz", "luz": "Tiago Luz",
	"cruz": "Raul Cruz", "melo": "Diego Melo",
}
const THRESHOLDS := [0, 100, 300, 600]
const WIN_XP := 75
const SURVIVAL_XP := 25
const EMPTY := {"xp": 0, "missions": 0, "wins": 0, "down": 0}

var records := {}


func _init() -> void:
	read(ConfigFile.new())


static func surname(id: String) -> String:
	return NAMES[id].get_slice(" ", 1)


func read(cfg: ConfigFile) -> void:
	for id: String in NAMES:
		var data = cfg.get_value("esquadrao", id, {})
		var file := EMPTY.duplicate()
		if data is Dictionary:
			for key: String in EMPTY:
				var value = data.get(key, 0)
				if value is int and value >= 0:
					file[key] = value
		records[id] = file


func write(cfg: ConfigFile) -> void:
	for id: String in NAMES:
		cfg.set_value("esquadrao", id, records[id])


func level(id: String) -> int:
	var xp: int = records[id].xp
	for i in range(THRESHOLDS.size() - 1, 0, -1):
		if xp >= THRESHOLDS[i]:
			return i + 1
	return 1


## Só os combatentes presentes no resultado contam. Cada chave aparece uma vez,
## inclusive para quem terminou a bordo e saiu do grupo de física "squad".
func record(won: bool, survivors: Dictionary) -> Array[Dictionary]:
	var report: Array[Dictionary] = []
	for id: String in survivors:
		if not records.has(id):
			continue
		var alive: bool = survivors[id]
		var file: Dictionary = records[id]
		var before := level(id)
		var earned := WIN_XP + (SURVIVAL_XP if alive else 0) if won else 0
		file.missions += 1
		file.wins += int(won)
		file.down += int(not alive)
		file.xp += earned
		var after := level(id)
		report.append({"id": id, "alive": alive, "xp": earned, "level": after, "promoted": after > before})
	return report
