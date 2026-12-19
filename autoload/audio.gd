extends Node
## Sons provisoires générés par le code (une note sinusoïdale). À remplacer par de
## vrais sons ; l'interface (note, sfx) reste la même.

const SCALE := [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]

var _tone: AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	_tone = _make_tone(440.0, 0.16)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.stream = _tone
		p.volume_db = -10
		add_child(p)
		_players.append(p)

## Joue la note n de la gamme : chaque déclenchement du vernissage monte d'un cran.
func note(n: int) -> void:
	var semis: int = SCALE[mini(n, SCALE.size() - 1)]
	_play(pow(2.0, semis / 12.0) * randf_range(0.99, 1.01))

func _play(pitch: float) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.pitch_scale = pitch
	p.play()

func _make_tone(freq: float, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, t * 200.0) * exp(-t * 18.0)
		var v := int(clampf(sin(TAU * freq * t) * env, -1, 1) * 32000)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
