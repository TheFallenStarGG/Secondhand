extends Node

signal status(text: String)
signal connected
signal received(data: Dictionary)

const SERVER := "__SIGNAL_URL__"

var socket: WebSocketPeer
var conn: WebRTCPeerConnection
var online := false
var side := 0
var remote_pose: Array = []
var notice := ""
var waiting := 0.0
var linger := 0.0
var relay := false
var epoch := 0
var since_pose := 0.0
var last_pose: Array = []

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_gone)

func host() -> void:
	_open("/host", 0)

func join(code: String) -> void:
	_open("/join?code=" + code.strip_edges().to_upper().uri_encode(), 1)

func _open(path: String, as_side: int) -> void:
	cancel()
	var base := SERVER.replace("https://", "wss://").trim_suffix("/")
	if not base.begins_with("wss://"):
		status.emit("This build has no server address. Set SIGNAL_URL and rebuild")
		return
	side = as_side
	socket = WebSocketPeer.new()
	if socket.connect_to_url(base + path) != OK:
		socket = null
		status.emit("Could not reach the server")
		return
	status.emit("Contacting server...")

func cancel() -> void:
	if socket:
		socket.close()
	socket = null
	conn = null
	online = false
	remote_pose = []
	waiting = 0.0
	linger = 0.0
	relay = false
	epoch = 0
	last_pose = []
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func leave(reason := "") -> void:
	cancel()
	notice = reason
	Engine.remove_meta("mode")
	get_tree().reload_current_scene()

func _fail(reason: String) -> void:
	cancel()
	status.emit(reason)

func _process(delta: float) -> void:
	since_pose += delta
	if waiting > 0.0 and not online:
		waiting -= delta
		if waiting <= 0.0:
			_fail("Could not connect the two devices")
		elif side == 0 and conn and waiting < 17.0:
			_send({"type": "relay"})
			_use_relay()
	if not socket:
		return
	socket.poll()
	while socket and socket.get_available_packet_count() > 0:
		var message = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if message is Dictionary:
			_handle(message)
	if not socket:
		return
	if linger > 0.0:
		linger -= delta
		if linger <= 0.0:
			socket.close()
			socket = null
	elif socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		socket = null
		if relay:
			leave("Lost connection to the server")
		elif not online:
			_fail("Lost connection to the server")

func _handle(message: Dictionary) -> void:
	match message.get("type", ""):
		"code":
			status.emit("Room code: %s\nWaiting for your partner..." % message.code)
		"ready":
			_start(message.ice)
		"sdp":
			if conn:
				conn.set_remote_description(message.kind, message.sdp)
		"ice":
			if conn:
				conn.add_ice_candidate(message.media, int(message.index), message.name)
		"error":
			_fail(message.text)
		"left":
			if relay:
				leave("Partner disconnected")
			elif not online:
				_fail("The other player left")
		"relay":
			_use_relay()
		"pose":
			remote_pose = [Vector3(message.x, message.y, message.z), message.yaw, message.pitch]
		"game":
			received.emit(message.d)

func _start(ice: Array) -> void:
	status.emit("Partner found. Connecting...")
	var rtc := WebRTCMultiplayerPeer.new()
	if side == 0:
		rtc.create_server()
	else:
		rtc.create_client(2)
	conn = WebRTCPeerConnection.new()
	if conn.initialize({"iceServers": ice}) != OK:
		_fail("WebRTC failed to start. Is the plugin in this build?")
		return
	conn.session_description_created.connect(_on_description)
	conn.ice_candidate_created.connect(_on_candidate)
	rtc.add_peer(conn, 2 if side == 0 else 1)
	multiplayer.multiplayer_peer = rtc
	waiting = 25.0
	if side == 0:
		conn.create_offer()

func _use_relay() -> void:
	var was := online
	relay = true
	online = true
	conn = null
	waiting = 0.0
	linger = 0.0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if not was:
		connected.emit()

func send_pose(at: Vector3, yaw: float, pitch: float) -> void:
	if not relay:
		pose.rpc(at, yaw, pitch)
		return
	var now := [at.snapped(Vector3.ONE * 0.01), snappedf(yaw, 0.01), snappedf(pitch, 0.01)]
	if since_pose < 0.1 or now == last_pose:
		return
	since_pose = 0.0
	last_pose = now
	_send({"type": "pose", "x": now[0].x, "y": now[0].y, "z": now[0].z, "yaw": now[1], "pitch": now[2]})

func _send(message: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(message))

func _on_description(type: String, sdp: String) -> void:
	conn.set_local_description(type, sdp)
	_send({"type": "sdp", "kind": type, "sdp": sdp})

func _on_candidate(media: String, index: int, label: String) -> void:
	_send({"type": "ice", "media": media, "index": index, "name": label})

func _on_peer(_id: int) -> void:
	online = true
	linger = 10.0
	connected.emit()

func _on_gone(_id: int) -> void:
	if online and not relay:
		leave.call_deferred("Partner disconnected")

func send_msg(data: Dictionary, reliable := true) -> void:
	if not online:
		return
	if relay:
		_send({"type": "game", "d": data})
	elif reliable:
		_reliable.rpc(data)
	else:
		_fast.rpc(data)

@rpc("any_peer", "call_remote", "reliable")
func _reliable(data: Dictionary) -> void:
	received.emit(data)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _fast(data: Dictionary) -> void:
	received.emit(data)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func pose(at: Vector3, yaw: float, pitch: float) -> void:
	remote_pose = [at, yaw, pitch]
