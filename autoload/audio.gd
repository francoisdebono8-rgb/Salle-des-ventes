extends Node
## Sons provisoires générés par le code (une note sinusoïdale). À remplacer par de
## vrais sons ; l'interface (note, sfx) reste la même.

const SCALE := [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]

var _tone: AudioStreamWAV
var _thump: AudioStreamWAV
var _knock: AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	_tone = _make_tone(440.0, 0.16)
	_thump = _make_hit(70.0, 0.35, 0.6)
	_knock = _make_hit(180.0, 0.12, 0.9)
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

## Coup de marteau : grave, avec un claquement de bois.
func hammer() -> void:
	_play(1.0, _thump)
	_play(1.0, _knock)

## Tampon de l'expert.
func stamp() -> void:
	_play(randf_range(0.9, 1.1), _thump)

## Un rival lève sa palette.
func paddle() -> void:
	_play(randf_range(1.3, 1.6), _knock)

## Arpège montant quand le vernissage couvre la dette.
func fanfare() -> void:
	for i in 4:
		note(7 + i * 2)
		await get_tree().create_timer(0.07).timeout

func _play(pitch: float, stream: AudioStream = null) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream if stream else _tone
	p.pitch_scale = pitch
	p.play()

## Choc percussif : sinus qui descend + bruit, enveloppe très sèche.
func _make_hit(freq: float, dur: float, noise: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var f := freq * (1.0 + 2.0 * exp(-t * 40.0))
		phase += TAU * f / rate
		var env := exp(-t * 14.0)
		var v := (sin(phase) * (1.0 - noise * 0.5) + randf_range(-1, 1) * noise * exp(-t * 60.0)) * env
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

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
