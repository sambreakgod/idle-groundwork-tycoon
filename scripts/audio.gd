extends Node

const SAMPLE_RATE := 22050
var sounds: Dictionary = {}
var sfx: AudioStreamPlayer
var music: AudioStreamPlayer
var last_work := -1000

func _ready() -> void:
	sfx = AudioStreamPlayer.new()
	sfx.max_polyphony = 3
	add_child(sfx)
	music = AudioStreamPlayer.new()
	add_child(music)
	sounds.work = synth(0.13, [88.0], 0.65, false)
	sounds.dig = synth(0.18, [73.0, 111.0], 0.76, false)
	sounds.pipe = synth(0.22, [248.0, 189.0], 0.19, false)
	sounds.gravel = synth(0.20, [103.0, 84.0, 69.0], 0.81, false)
	sounds.impact = synth(0.12, [66.0, 132.0], 0.42, false)
	sounds.machine = synth(0.25, [51.0, 102.0], 0.33, false)
	sounds.purchase = synth(0.27, [435.0, 650.0, 870.0], 0.0, false)
	sounds.stage = synth(0.53, [327.0, 435.0, 546.0, 650.0], 0.0, false)
	sounds.contract = synth(0.80, [327.0, 435.0, 546.0, 650.0, 873.0], 0.0, false)
	sounds.event = synth(0.32, [490.0, 733.0, 980.0], 0.0, false)
	music.stream = synth(8.0, [130.8, 164.8, 196.0, 220.0, 146.8, 174.6, 196.0, 246.9,
		130.8, 164.8, 196.0, 261.6, 146.8, 174.6, 220.0, 196.0], 0.0, true)

func settings(state: Dictionary) -> void:
	sfx.volume_db = linear_to_db(maxf(0.0001, state.sfx))
	music.volume_db = linear_to_db(maxf(0.0001, state.music * 0.43))
	if state.music == 0:
		music.stop()

func unlock(state: Dictionary) -> void:
	if DisplayServer.get_name() != "headless" and state.music > 0 and not music.playing:
		music.play()

func play(kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if kind in ["work","dig","impact","machine","pipe","gravel"]:
		if Time.get_ticks_msec() - last_work < 96:
			return
		last_work = Time.get_ticks_msec()
	sfx.stream = sounds.get(kind, sounds.event)
	sfx.play()

func synth(duration: float, notes: Array, noise: float, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var step := duration / notes.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 63
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var beat := fposmod(t,step)
		var frequency := float(notes[mini(int(t/step),notes.size()-1)])
		var body := sin(beat*TAU*frequency) + sin(beat*TAU*frequency*2)*0.23
		var envelope := minf(1.0,beat*130.0) * exp(-beat * (7.0 if loop else 11.0))
		var sample := (body*(1.0-noise) + rng.randf_range(-1,1)*noise) * envelope
		sample *= minf(1.0,(step-beat)*110.0) * (0.19 if loop else 0.28)
		data.encode_s16(i*2,int(sample*32767))
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = frames
	return stream
