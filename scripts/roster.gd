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
## Uma escolha por soldado. As chaves também identificam os itens na gravação.
const GEAR := {
	"leve": {"title": "Leve", "about": "Sem carga extra. Mantém a velocidade normal."},
	"colete": {"title": "Colete", "about": "Reduz em 20% o dano de tiros e explosões."},
	"curativo": {"title": "Curativo", "about": "Recupera 35 de vida ao cair para 40 ou menos sem ser abatido. Uso único."},
	"bolsa": {"title": "Bolsa médica", "about": "O intervalo entre curas passa de 9 para 7 segundos."},
	"luneta": {"title": "Luneta", "about": "O alcance do fuzil aumenta de 135 para 160 metros."},
	"suporte": {"title": "Porta-foguetes", "about": "Recarga 1 s mais rápida. Mantém as pausas dos disparos automáticos."},
}
const SPECIAL := ["bolsa", "luneta", "suporte"]

var records := {}
var gear: Dictionary[String, String] = {}


func _init() -> void:
	read(ConfigFile.new())


static func surname(id: String) -> String:
	return NAMES[id].get_slice(" ", 1)


static func options(role: int) -> Array[String]:
	return ["leve", "colete", "curativo", SPECIAL[role]]


func read(cfg: ConfigFile) -> void:
	for role in BY_ROLE.size():
		for id: String in BY_ROLE[role]:
			var item = cfg.get_value("carga_esquadrao", id, "leve")
			gear[id] = item if item is String and item in options(role) else "leve"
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
		cfg.set_value("carga_esquadrao", id, gear[id])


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
