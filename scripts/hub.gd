extends Node3D

const Ui = preload("res://scripts/ui.gd")
const Chamber = preload("res://scripts/chamber.gd")
const Player = preload("res://scripts/player.gd")
const Avatar = preload("res://scripts/avatar.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

const PAD_RADIUS := 0.95

var player
var touch = null
var others := {}
var pads: Array[Vector3] = []
var socket: WebSocketPeer
var said_hello := false
var retry := 0.0
var send_timer := 0.0
var last_sent := ""
var my_id := 0
var my_pad := -1
var role := ""
var partner := ""
var match_pad := -1
var code_sent := false
var starting := false

var menu: Control
var info: Label
var note: Label
var entry: LineEdit

func _ready() -> void:
	Net.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_room()
	var layer := CanvasLayer.new()
	add_child(layer)
	if OS.has_feature("mobile"):
		touch = TouchControls.new()
		touch.lobby = true
		layer.add_child(touch)
		touch.menu_pressed.connect(_toggle_menu)
	player = Player.new()
	player.spawn = Vector3(randf_range(-3.0, 3.0), 0.1, 9.0)
	player.position = player.spawn
	player.touch = touch
	add_child(player)
	player.camera.make_current()
	_build_ui(layer)
	Net.status.connect(_on_status)
	Net.connected.connect(_on_connected)
	if Net.notice:
		note.text = Net.notice
		Net.notice = ""
	else:
		note.text = "Stand on a pad. Your partner takes the other one"
	_connect_lobby()

func _exit_tree() -> void:
	if socket:
		socket.close()
	socket = null

func _build_room() -> void:
	var room := Chamber.new()
	add_child(room)
	room.wall_color = Color(0.18, 0.16, 0.22)
	room.floor_color = Color(0.22, 0.22, 0.28)
	room.floor_type = "stone"
	room.atmosphere(Color(0.01, 0.015, 0.06), Color(0.14, 0.1, 0.26), Color(0.5, 0.5, 0.8), 0.45, 0.004, Vector3(-50, -30, 0), Color(0.55, 0.65, 1.0), 0.35)
	room.enclose(0, 28.0, 14.0, -14.0, true, false)
	room.floor_slab(0, 28.0, 14.0, -14.0, 0.0)
	for i in 90:
		var star := Vector3(fmod(i * 37.0, 80.0) - 40.0, 14.0 + fmod(i * 13.0, 22.0), fmod(i * 53.0, 90.0) - 45.0)
		room.orb(star, 0.06 + fmod(i * 0.013, 0.07), Color(0.9, 0.92, 1.0))
	room.orb(Vector3(18, 24, -40), 2.5, Color(0.95, 0.95, 0.85))
	for x in [-14.0, 14.0]:
		for i in 14:
			room.decor(Vector3(x, 0.7, -13.0 + i * 2.0), Vector3(0.2, 1.4, 0.2), Color(0.3, 0.2, 0.14), "wood")
		room.decor(Vector3(x, 1.1, 0), Vector3(0.1, 0.15, 28), Color(0.3, 0.2, 0.14), "wood")
	for i in 14:
		var x := -26.0 + i * 4.0
		var height := 7.0 + fmod(i * 5.0, 8.0)
		for z in [-22.0, 23.0]:
			room.decor(Vector3(x, height / 2.0, z), Vector3(3.4, height, 2.0), Color(0.08, 0.07, 0.14), "plaster")
			var face: float = z + (1.05 if z < 0.0 else -1.05)
			for j in 3:
				room.decor(Vector3(x - 0.8 + fmod(j * 1.3, 1.8), height - 1.2 - j * 1.6, face), Vector3(0.6, 0.8, 0.05), Color(1.0, 0.78, 0.4), "plaster", true)
	var cloths := [Color(0.85, 0.2, 0.25), Color(0.1, 0.6, 0.65), Color(0.9, 0.6, 0.1), Color(0.55, 0.3, 0.75), Color(0.25, 0.65, 0.3), Color(0.9, 0.4, 0.6)]
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		_stall(room, Vector3(side * 11.0, 0, -8.0 + (i % 3) * 7.0), side, cloths[i], i)
	var bulbs := [Color(1.0, 0.8, 0.35), Color(1.0, 0.35, 0.45), Color(0.35, 0.85, 1.0), Color(0.55, 1.0, 0.45)]
	for z in [-6.0, 1.0, 8.0]:
		for x in [-9.5, 9.5]:
			room.cylinder(Vector3(x, 2.7, z), 0.08, 5.4, Color(0.12, 0.12, 0.15))
		for i in 25:
			var x := -9.5 + i * 0.79
			var sag := 1.0 - pow(x / 9.5, 2.0)
			room.orb(Vector3(x, 5.3 - sag * 1.0, z), 0.09, bulbs[i % 4])
		room.lamp(Vector3(0, 4.0, z), Color(1.0, 0.75, 0.5), 1.4, 12.0)
	room.decor(Vector3(0, 3.0, -13.4), Vector3(13, 6, 0.8), Color(0.12, 0.3, 0.32), "wood")
	for x in [-4.0, 4.0]:
		room.decor(Vector3(x, 1.8, -12.95), Vector3(3.2, 2.4, 0.08), Color(1.0, 0.75, 0.35), "plaster", true)
		for dx in [-0.55, 0.55]:
			room.decor(Vector3(x + dx, 1.8, -12.88), Vector3(0.08, 2.4, 0.05), DARK, "wood")
	room.decor(Vector3(0, 1.5, -12.95), Vector3(2.2, 3.0, 0.1), DARK, "wood")
	room.decor(Vector3(0, 4.7, -12.9), Vector3(8.4, 1.5, 0.15), DARK, "wood")
	_sign("SECONDHAND", Vector3(0, 4.7, -12.75), 220).modulate = Color(1.0, 0.75, 0.3)
	room.cylinder(Vector3(0, 0.005, -3.0), 3.4, 0.02, Color(0.45, 0.28, 0.14), "wood")
	for half in 2:
		var at := Vector3(-1.3 + half * 2.6, 0.0, -3.0)
		pads.append(at)
		var color := Color(1.0, 0.7, 0.35) if half == 0 else Color(0.4, 0.7, 1.0)
		room.cylinder(at + Vector3(0, 0.025, 0), PAD_RADIUS, 0.02, color, "plaster", true)
		room.cylinder(at + Vector3(0, 0.035, 0), PAD_RADIUS - 0.14, 0.02, color.darkened(0.6), "metal")
	_sign("Stand together to start", Vector3(0.0, 2.7, -3.0), 72)

func _stall(room, at: Vector3, side: float, cloth: Color, kind: int) -> void:
	var wood := Color(0.42, 0.28, 0.16)
	room.box(at + Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 3.6), wood, "wood")
	for x in [-1.0, 1.0]:
		for z in [-1.8, 1.8]:
			room.decor(at + Vector3(x, 1.5, z), Vector3(0.12, 3.0, 0.12), DARK, "wood")
	for i in 8:
		var stripe := cloth if i % 2 == 0 else Color(0.95, 0.9, 0.8)
		room.decor(at + Vector3(0, 3.1, -1.75 + i * 0.5), Vector3(2.6, 0.12, 0.5), stripe, "plaster")
		room.decor(at + Vector3(-side * 1.3, 2.9, -1.75 + i * 0.5), Vector3(0.05, 0.35, 0.5), stripe, "plaster")
	for i in 4:
		var spot := at + Vector3(-side * 0.2, 1.0, -1.35 + i * 0.9)
		var shade := Color.from_hsv(fmod(kind * 0.17 + i * 0.23, 1.0), 0.55, 0.75)
		match (kind + i) % 4:
			0:
				room.decor(spot + Vector3(0, 0.25, 0), Vector3(0.5, 0.5, 0.5), shade, "wood")
			1:
				room.cylinder(spot + Vector3(0, 0.35, 0), 0.18, 0.7, shade)
			2:
				room.orb(spot + Vector3(0, 0.25, 0), 0.22, shade)
			3:
				room.decor(spot + Vector3(0, 0.1, 0), Vector3(0.6, 0.2, 0.45), shade, "plaster")
				room.decor(spot + Vector3(0, 0.3, 0), Vector3(0.45, 0.2, 0.35), shade.lightened(0.3), "plaster")

const DARK := Color(0.16, 0.1, 0.07)

func _sign(text: String, at: Vector3, px: int) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.position = at
	made.font_size = px
	made.outline_size = 16
	made.pixel_size = 0.005
	add_child(made)
	return made

func _build_ui(layer: CanvasLayer) -> void:
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 180
	top.offset_right = -180
	top.offset_top = 16
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	info = Ui.label("Connecting to the lobby...", 18, Ui.MUTED)
	note = Ui.label("", 24)
	for made in [info, note]:
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		made.add_theme_constant_override("outline_size", 8)
		made.add_theme_color_override("font_outline_color", Ui.INK)
		top.add_child(made)
	if not touch:
		var keys := Ui.label("Click to look around. WASD move, Space jump, M menu", 16, Ui.MUTED)
		keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top.add_child(keys)

	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.theme = Ui.theme()
	menu.visible = false
	layer.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.8)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(middle)
	var page := VBoxContainer.new()
	page.custom_minimum_size.x = 620
	page.add_theme_constant_override("separation", 12)
	middle.add_child(page)
	page.add_child(Ui.label("Private room", 30))

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 12)
	page.add_child(join_row)
	entry = LineEdit.new()
	entry.max_length = 5
	entry.placeholder_text = "Room code"
	entry.custom_minimum_size = Vector2(300, 60)
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.text_submitted.connect(func(_text): _join_private())
	join_row.add_child(entry)
	join_row.add_child(Ui.button("Join", _join_private, 60, true))

	page.add_child(Ui.button("Host a room", _host_private))
	page.add_child(Ui.button("Play solo", _solo))
	page.add_child(Ui.button("Resume", _toggle_menu, 60, true))
	page.add_child(Ui.button("Back to title", _title))

func _toggle_menu() -> void:
	menu.visible = not menu.visible
	player.active = not menu.visible
	if menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if touch:
		touch.set_process_input(not menu.visible)
		touch.reset()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M or event.physical_keycode == KEY_ESCAPE:
			_toggle_menu()

func _host_private() -> void:
	_reset_match()
	role = "private"
	_toggle_menu()
	Net.host()

func _join_private() -> void:
	_reset_match()
	role = "private"
	var code := entry.text
	_toggle_menu()
	Net.join(code)

func _solo() -> void:
	Net.cancel()
	Engine.set_meta("level", 0)
	Engine.set_meta("mode", "solo")
	get_tree().reload_current_scene.call_deferred()

func _title() -> void:
	Net.cancel()
	Engine.remove_meta("in_lobby")
	get_tree().reload_current_scene.call_deferred()

func _on_status(text: String) -> void:
	note.text = text

func _on_connected() -> void:
	note.text = "Connected. Loading..."
	if Net.side != 0 or starting:
		return
	starting = true
	Engine.set_meta("level", 0)
	Engine.set_meta("mode", "online")
	Net.new_level(0)
	get_tree().reload_current_scene.call_deferred()

func _connect_lobby() -> void:
	var base: String = Net.SERVER.replace("https://", "wss://").trim_suffix("/")
	if not base.begins_with("wss://"):
		info.text = "This build has no server address. Practice alone from the menu"
		return
	said_hello = false
	socket = WebSocketPeer.new()
	if socket.connect_to_url(base + "/lobby") != OK:
		_lost_lobby()

func _lost_lobby() -> void:
	socket = null
	retry = 3.0
	my_id = 0
	info.text = "Lobby connection lost. Retrying..."
	for id in others.keys():
		_remove(id)
	if role == "host" or role == "join":
		if Net.waiting <= 0.0:
			Net.cancel()
			_reset_match()

func _send(message: Dictionary) -> void:
	if socket and socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(message))

func _process(delta: float) -> void:
	for id in others:
		var other: Dictionary = others[id]
		var node: Node3D = other.node
		other.node.waiting = other.pad >= 0
		var blend: float = min(1.0, delta * 12.0)
		node.position = node.position.lerp(other.at, blend)
		node.rotation.y = lerp_angle(node.rotation.y, other.yaw, blend)
	_check_pad()
	if role == "host" and not code_sent and Net.code != "":
		code_sent = true
		_send({"t": "code", "c": Net.code})
	_poll(delta)

func _poll(delta: float) -> void:
	if not socket:
		if retry > 0.0:
			retry -= delta
			if retry <= 0.0:
				_connect_lobby()
		return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not said_hello:
		said_hello = true
		_send({"t": "hello", "n": str(Engine.get_meta("player_name", "Player"))})
	while socket and socket.get_available_packet_count() > 0:
		var message = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if message is Dictionary:
			_handle(message)
	if not socket:
		return
	if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_lost_lobby()
		return
	send_timer += delta
	if my_id == 0 or send_timer < 0.1:
		return
	send_timer = 0.0
	var now := {
		"t": "s",
		"x": snappedf(player.position.x, 0.01),
		"y": snappedf(player.position.y, 0.01),
		"z": snappedf(player.position.z, 0.01),
		"r": snappedf(wrapf(player.rotation.y, -PI, PI), 0.01),
		"p": my_pad,
	}
	var text := JSON.stringify(now)
	if text != last_sent:
		last_sent = text
		_send(now)

func _handle(message: Dictionary) -> void:
	match message.get("t", ""):
		"welcome":
			my_id = int(message.id)
			last_sent = ""
			for data in message.players:
				_add(data)
			_count()
		"join":
			_add(message.player)
			_count()
		"s":
			var id := int(message.id)
			if others.has(id):
				others[id].at = Vector3(message.x, message.y, message.z)
				others[id].yaw = float(message.r)
				var before: int = others[id].pad
				others[id].pad = int(message.p)
				if before == (match_pad ^ 1) and others[id].pad != before and others[id].name == partner:
					_partner_left()
		"gone":
			var id := int(message.id)
			if others.has(id):
				var was_partner: bool = others[id].pad == (match_pad ^ 1) and others[id].name == partner
				_remove(id)
				_count()
				if was_partner:
					_partner_left()
		"match":
			_begin_match(str(message.role), str(message.name))
		"code":
			if role == "join":
				Net.join(str(message.c))
		"full":
			socket.close()
			socket = null
			retry = 10.0
			info.text = "The lobby is full. Trying again shortly"

func _begin_match(as_role: String, name_of_partner: String) -> void:
	if my_pad < 0 or starting:
		return
	_reset_match()
	role = as_role
	partner = name_of_partner
	match_pad = my_pad
	note.text = "Matched with %s. Stay on your pad..." % partner
	if role == "host":
		Net.host()

func _partner_left() -> void:
	if (role != "host" and role != "join") or Net.waiting > 0.0 or Net.online or starting:
		return
	if role == "join" and Net.socket:
		return
	Net.cancel()
	_reset_match()
	note.text = "Your partner left. Step off the pad and back on"

func _reset_match() -> void:
	role = ""
	partner = ""
	match_pad = -1
	code_sent = false

func _check_pad() -> void:
	var now := -1
	for i in pads.size():
		var flat := Vector2(player.position.x - pads[i].x, player.position.z - pads[i].z)
		if flat.length() < PAD_RADIUS and player.position.y < 1.0:
			now = i
	if now == my_pad:
		return
	my_pad = now
	if (role == "host" or role == "join") and now != match_pad and not Net.online and not starting:
		Net.cancel()
		_reset_match()
		note.text = "Pairing cancelled"
	elif role == "" and now >= 0:
		note.text = "Waiting for a partner on the other pad..."
	elif role == "" and now < 0:
		note.text = "Stand on a pad. Your partner takes the other one"

func _add(data: Dictionary) -> void:
	var id := int(data.id)
	if others.has(id):
		_remove(id)
	var node := Avatar.new()
	node.setup(Color.from_hsv(fmod(id * 0.17, 1.0), 0.55, 0.95), true)
	node.position = Vector3(data.x, data.y, data.z)
	node.rotation.y = float(data.r)
	var tag := Label3D.new()
	tag.text = str(data.n)
	tag.position.y = 2.05
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.outline_size = 12
	tag.pixel_size = 0.004
	node.add_child(tag)
	add_child(node)
	others[id] = {"node": node, "name": str(data.n), "pad": int(data.p), "at": node.position, "yaw": node.rotation.y}

func _remove(id: int) -> void:
	others[id].node.queue_free()
	others.erase(id)

func _count() -> void:
	var total := others.size() + 1
	info.text = "%d %s in the lobby" % [total, "player" if total == 1 else "players"]
