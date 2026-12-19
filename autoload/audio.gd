extends Node
## Sons provisoires générés par le code (une note sinusoïdale). À remplacer par de
## vrais sons ; l'interface (note, sfx) reste la même.

const SCALE := [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]

var _tone: AudioStreamWAV
var _thump: AudioStreamWAV
var _knock: AudioStreamWAV
var _noise: AudioStreamWAV
var _sigh: AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _scrub: AudioStreamPlayer
var _scrub_to := -60.0
var _coin: AudioStreamWAV
var _next := 0

func _ready() -> void:
	_tone = _make_tone(440.0, 0.16)
	_thump = _make_hit(70.0, 0.35, 0.6)
	_knock = _make_hit(180.0, 0.12, 0.9)
	_noise = _make_noise(0.35, 9.0, 0.25)
	_sigh = _make_noise(0.6, 4.0, 0.9)
	_coin = _make_tone(1320.0, 0.09)
	# Le frottement : un souffle filtré en boucle, dont le volume suit la vitesse du geste.
	var loop := _make_noise(1.0, 0.0, 0.55)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = 22050
	_scrub = AudioStreamPlayer.new()
	_scrub.stream = loop
	_scrub.volume_db = -60
	add_child(_scrub)
	_scrub.play()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.stream = _tone
		p.volume_db = -10
		add_child(p)
		_players.append(p)

## Frottement de la toile : level 0 (main immobile) à 1 (geste rapide).
func scrub(level: float) -> void:
	_scrub_to = -60.0 if level <= 0.01 else lerpf(-24.0, -8.0, clampf(level, 0.0, 1.0))

func _process(dt: float) -> void:
	if _scrub:
		_scrub.volume_db = move_toward(_scrub.volume_db, _scrub_to, dt * 240.0)
		_scrub.pitch_scale = 0.9 + clampf((_scrub.volume_db + 24.0) / 16.0, 0.0, 1.0) * 0.4

## Pièces qui tombent dans la poche.
func coins(n: int = 3) -> void:
	for i in n:
		_play(randf_range(0.9, 1.25), _coin, -12)
		await get_tree().create_timer(0.06).timeout

## On frappe à la porte (Vautrin).
func knock() -> void:
	_play(0.8, _knock, -2)
	await get_tree().create_timer(0.14).timeout
	_play(0.75, _knock, -2)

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

## Clic d'interface : un son distinct pour avancer, confirmer, annuler.
func click(kind := "confirm") -> void:
	match kind:
		"confirm": _play(1.5, _tone, -14)
		"cancel": _play(0.75, _tone, -14)
		_: _play(1.2, _knock, -12)

## Tic de l'enchère : de plus en plus aigu à mesure que le prix monte (n = nombre de pas).
func tick(n: int) -> void:
	_play(minf(1.0 + n * 0.035, 2.4), _knock, -8)

## Un rival lâche : un soupir (souffle grave).
func sigh() -> void:
	_play(0.7, _sigh, -6)

## Faux repéré : un chuchotement, puis le tampon.
func whisper() -> void:
	_play(1.6, _noise, -8)
	stamp()

## Une fois, deux fois…
func going(n: int) -> void:
	_play(0.9 - n * 0.06, _thump, -4)

## Projecteur qui s'allume au vernissage.
func projector() -> void:
	_play(2.2, _knock, -6)

func _play(pitch: float, stream: AudioStream = null, db: float = -10.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream if stream else _tone
	p.pitch_scale = pitch
	p.volume_db = db
	p.play()

## Souffle filtré (chuchotement, soupir) : bruit adouci, enveloppe en cloche.
func _make_noise(dur: float, decay: float, smooth: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var y := 0.0
	for i in n:
		var t := float(i) / rate
		y = lerpf(randf_range(-1, 1), y, smooth)
		var env := minf(1.0, t * 30.0) * exp(-t * decay)
		data.encode_s16(i * 2, int(clampf(y * env * 1.6, -1, 1) * 26000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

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
