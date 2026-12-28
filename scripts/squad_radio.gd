class_name SquadRadio
extends AudioStreamPlayer
## Rádio local. Cada coluna corresponde a uma especialidade, na ordem da formação.

const LINES := {
	"follow": ["Tô com você!", "Vou na retaguarda.", "Seguindo!"],
	"hold": ["Fico aqui.", "Cobrindo a posição.", "Vamos segurar aqui!"],
	"attack": ["Entendido, abrindo fogo!", "Alvo na mira!", "Preparando o foguete!"],
	"contact": ["Cuidado, tem inimigo por perto!", "Infantaria à vista!", "Atenção, contato!"],
	"done": ["Boa, equipe!", "Conseguimos! Belo trabalho!", "É isso aí! Objetivo cumprido!"],
	"heal": ["Deixa comigo. Vou fazer o curativo."],
}

var caption := ""
var _left := 0.0
var _priority := 0
var _clips := {}


func _ready() -> void:
	bus = Settings.SPEECH
	for line: String in LINES:
		var clips: Array[AudioStream] = []
		for i in LINES[line].size():
			var path := "res://audio/radio/%s_%d.ogg" % [line, i + 1]
			clips.append(load(path) if ResourceLoader.exists(path) else null)
		_clips[line] = clips


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		caption = ""
		_priority = 0


func say(line: String, who: SquadMember) -> void:
	var priority := 1 if line in ["contact", "heal"] else 2
	if priority < _priority or (priority == 1 and _left > 0.0):
		return
	caption = "%s  ·  %s" % [who.title(), LINES[line][who.role]]
	_priority = priority
	stream = _clips[line][who.role]
	_left = maxf(1.8, stream.get_length() + 0.25) if stream else 2.0
	if stream:
		play()


func hush() -> void:
	stop()
	caption = ""
	_left = 0.0
	_priority = 0
