extends Node

# Voice chat. A child of Net, so it keeps running through level reloads.
# The add-on is reached through ClassDB, so the game still runs without it.

const RATE := 48000
const CHUNK := 960 # 20 ms
const THRESHOLDS := [0.03, 0.012, 0.004]
const THRESHOLD_NAMES := ["Low", "Medium", "High"]
const VOLUMES := [1.0, 1.5, 2.0, 0.0, 0.5]

var muted := false
var push_to_talk := false
var sensitivity := 1
var volume := 0
var touch_talk := false

var active := false
var talking := false
var heard := 0.0
var problem := ""
var mic_on := false
var encoder
var encode_args: Array = []
var need := 0
var player: AudioStreamPlayer
var hang := 0.0
var lead: Array = []
var batch: Array = []
var incoming: Array = []
var waited := 0.0

func start() -> void:
	if active:
		return
	active = true
	problem = ""
	if not ClassDB.class_exists("TwovoipOpusEncoder") or not ClassDB.class_exists("AudioStreamOpus"):
		problem = "Voice add-on missing from this build"
		return
	var stream = ClassDB.instantiate("AudioStreamOpus")
	stream.set("opus_sample_rate", RATE)
	stream.set("opus_channels", 1)
	stream.set("buffer_length", 1.0)
	player = AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.volume_db = linear_to_db(VOLUMES[volume])
	player.play()
	if OS.get_name() == "Android":
		OS.request_permission("RECORD_AUDIO")

func stop() -> void:
	if mic_on:
		AudioServer.set_input_device_active(false)
	if player:
		player.queue_free()
	player = null
	encoder = null
	mic_on = false
	active = false
	talking = false
	touch_talk = false
	heard = 0.0
	lead.clear()
	batch.clear()
	incoming.clear()

func cycle_volume() -> void:
	volume = (volume + 1) % VOLUMES.size()
	if player:
		player.volume_db = linear_to_db(VOLUMES[volume])

func label() -> String:
	var text := "Mic on"
	if problem:
		text = problem
	elif not mic_on:
		text = "Allow microphone access"
	elif muted:
		text = "Mic muted"
	elif talking:
		text = "You're talking"
	elif push_to_talk:
		text = "Hold TALK (T) to speak"
	if heard > 0.0:
		text += "  •  Partner talking"
	return text

func _unhandled_input(event: InputEvent) -> void:
	if active and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B:
		muted = not muted

func _process(delta: float) -> void:
	if not active or not player:
		return
	heard -= delta
	_play(delta)
	if problem:
		return
	if not mic_on:
		if OS.get_name() != "Android" or "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
			_open_mic()
		return
	for i in 25:
		var frames: PackedVector2Array = AudioServer.get_input_frames(need)
		if frames.size() < need or encoder.process_chunk(frames) < 0:
			break
		var packet: PackedByteArray = encoder.callv("encode_chunk", encode_args)
		_gate(packet, encoder.get_rms())

func _open_mic() -> void:
	if AudioServer.set_input_device_active(true) != OK:
		problem = "Microphone unavailable"
		return
	mic_on = true
	encoder = ClassDB.instantiate("TwovoipOpusEncoder")
	var denoise := ClassDB.class_get_integer_constant("TwovoipOpusEncoder", "DENOISER_RNNOISE")
	var no_agc := ClassDB.class_get_integer_constant("TwovoipOpusEncoder", "AGC_DISABLED")
	if encoder.initialize(AudioServer.get_input_mix_rate(), RATE, 1, denoise, no_agc, CHUNK) != OK:
		problem = "Voice encoder failed to start"
		return
	encoder.create_opus_encoder(24000, 5, true)
	need = encoder.get_required_input_chunk_size()
	# Some add-on versions take a packet prefix here and some take nothing.
	encode_args = []
	for method in ClassDB.class_get_method_list("TwovoipOpusEncoder", true):
		if method.name == "encode_chunk" and method.args.size() > 0:
			encode_args = [PackedByteArray()]

func _gate(packet: PackedByteArray, loudness: float) -> void:
	var held := touch_talk or Input.is_physical_key_pressed(KEY_T)
	if muted or (push_to_talk and not held):
		talking = false
		hang = 0.0
		lead.clear()
		_flush()
		return
	var open: bool = push_to_talk or loudness >= THRESHOLDS[sensitivity]
	hang = 0.4 if open else hang - 0.02
	talking = hang > 0.0
	lead.append(packet)
	if talking:
		for waiting_packet in lead:
			_queue(waiting_packet)
		lead.clear()
	else:
		# Keep 100 ms so the first syllable isn't cut off.
		if lead.size() > 5:
			lead.pop_front()
		_flush()

func _queue(packet: PackedByteArray) -> void:
	if packet.is_empty():
		return
	batch.append(packet)
	# The relay is billed per message, so it gets 60 ms at a time.
	if batch.size() >= (3 if get_parent().relay else 1):
		_flush()

func _flush() -> void:
	if not batch.is_empty():
		get_parent().send_voice(batch)
		batch = []

func receive(packet: PackedByteArray) -> void:
	if player:
		incoming.append(packet)
		waited = 0.0
		heard = 0.3

func _play(delta: float) -> void:
	waited += delta
	if incoming.is_empty():
		return
	if not player.playing:
		player.play()
	var playback = player.get_stream_playback()
	# A small cushion at the start of speech smooths out uneven arrival.
	if playback.queue_length_frames() == 0 and incoming.size() < 3 and waited < 0.1:
		return
	for packet in incoming:
		# Drop audio rather than let the delay grow.
		if playback.queue_length_frames() < RATE * 0.4 and playback.available_space_frames() >= CHUNK:
			playback.push_opus_packet(packet, 0, 0)
	incoming.clear()
