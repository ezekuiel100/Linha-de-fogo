class_name Voices
extends Node
## Falas dos inimigos: uma voz por vez, sem repetir a mesma frase, com legenda.
## Os arquivos ficam em audio/voices, como contact_1.ogg; a ordem é a das frases abaixo.

enum Line { CALM, NOISE, LOST, DOWN, ALARM, RADIO, CONTACT, TANK, CHOPPER, GRENADE }

## `rank` decide quem interrompe quem, e `gap` é o descanso até a mesma situação ser dita de novo.
const LINES := {
	Line.CALM: {"file": "calm", "rank": 0, "gap": 12.0, "db": -3.0,
		"texts": ["Não era nada.", "Deve ter sido o vento."]},
	Line.NOISE: {"file": "noise", "rank": 1, "gap": 9.0, "db": 0.0,
		"texts": ["Ouviu isso? Tem alguém aí?", "Que barulho foi esse?", "Quem está aí?"]},
	Line.LOST: {"file": "lost", "rank": 1, "gap": 9.0, "db": 3.0,
		"texts": ["Cadê ele? Procurem por aí!", "Perdi ele de vista!", "Ele sumiu! Fiquem atentos!"]},
	Line.DOWN: {"file": "down", "rank": 2, "gap": 10.0, "db": 4.0,
		"texts": ["Homem abatido!", "Perdemos um! Cuidado!"]},
	Line.ALARM: {"file": "alarm", "rank": 2, "gap": 14.0, "db": 4.0,
		"texts": ["O que foi isso? Vamos ver!", "Estamos sendo atacados!"]},
	Line.RADIO: {"file": "radio", "rank": 4, "gap": 0.0, "db": 4.0,
		"texts": ["Central, preciso de reforços!", "Estamos sob ataque! Mandem reforços!"]},
	Line.CONTACT: {"file": "contact", "rank": 3, "gap": 6.0, "db": 5.0,
		"texts": ["Contato! Contato!", "Inimigo à vista!", "Ali! Atirem nele!", "Eu vi ele! Fogo!"]},
	Line.TANK: {"file": "tank", "rank": 3, "gap": 10.0, "db": 5.0,
		"texts": ["Tanque! Se protejam!", "É um tanque! Recuem!"]},
	Line.CHOPPER: {"file": "chopper", "rank": 3, "gap": 10.0, "db": 5.0,
		"texts": ["Helicóptero! Atirem!", "Helicóptero inimigo!"]},
	Line.GRENADE: {"file": "grenade", "rank": 5, "gap": 3.0, "db": 5.0,
		"texts": ["Granada! Sai daí!", "Granada! Corre!"]},
}
## Mais longe que isto do jogador, ninguém fala.
const RANGE := 60.0
## Silêncio depois de cada fala; só uma situação mais urgente o quebra.
const PAUSE := 0.9

static var root: Voices

## Frase no ar, com o nome de quem fala; vazia no silêncio.
var caption := ""
var speaker: Enemy

var _mouth := AudioStreamPlayer3D.new()
var _streams := {}
var _rank := -1
var _left := 0.0
var _pause := 0.0
var _rest := {}
var _last := {}


func _ready() -> void:
	root = self
	for line: Line in LINES:
		for i in LINES[line].texts.size():
			var path := file_of(line, i)
			# Sem o arquivo, a fala continua valendo pela legenda.
			if ResourceLoader.exists(path):
				_streams[path] = load(path)
	_mouth.bus = Settings.SPEECH
	_mouth.unit_size = 14.0
	_mouth.max_distance = RANGE * 1.4
	_mouth.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_mouth)


static func file_of(line: Line, index: int) -> String:
	return "res://audio/voices/%s_%d.ogg" % [LINES[line].file, index + 1]


func _process(delta: float) -> void:
	for line: Line in _rest:
		_rest[line] -= delta
	if _left > 0.0:
		_left -= delta
		_mouth.global_position = speaker.mouth()
		if _left <= 0.0:
			_pause = PAUSE
			_quiet()
	elif _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_rank = -1


## Devolve se a fala saiu: longe demais, repetida ou menos urgente que a atual, ela se perde.
func say(who: Enemy, line: Line) -> bool:
	var data: Dictionary = LINES[line]
	if not who.is_alive() or not who.player.alive or _rest.get(line, 0.0) > 0.0 or data.rank <= _rank:
		return false
	if who.mouth().distance_to(who.player.camera.global_position) > RANGE:
		return false
	var count: int = data.texts.size()
	var pick := randi() % count
	if pick == _last.get(line, -1):
		pick = (pick + 1) % count
	_last[line] = pick
	_rest[line] = data.gap
	_rank = data.rank
	speaker = who
	caption = "%s: %s" % [who.title(), data.texts[pick]]
	var sound: AudioStream = _streams.get(file_of(line, pick))
	_left = sound.get_length() / who.voice if sound else 1.8
	_mouth.stream = sound
	_mouth.volume_db = data.db
	_mouth.pitch_scale = who.voice
	_mouth.global_position = who.mouth()
	if sound:
		_mouth.play()
	return true


## A mesma coisa, depois de um instante de reação.
func say_later(seconds: float, who: Enemy, line: Line) -> void:
	create_tween().tween_callback(say.bind(who, line)).set_delay(seconds)


## Quem morre para de falar no meio da frase.
func hush(who: Enemy) -> void:
	if who == speaker and _left > 0.0:
		_left = 0.0
		_pause = 0.0
		_rank = -1
		_mouth.stop()
		_quiet()


func _quiet() -> void:
	caption = ""
	speaker = null
