extends Node3D

const Ui = preload("res://scripts/ui.gd")
const Chamber = preload("res://scripts/chamber.gd")
const Player = preload("res://scripts/player.gd")
const Avatar = preload("res://scripts/avatar.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

const PAIR_NAMES := ["Loading Dock", "Broken Bridge", "The Doorstop", "Random"]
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
var host_level := 0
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
		note.text = "Stand on a pad. Another player on the pad beside it becomes your partner"
	_connect_lobby()

func _exit_tree() -> void:
	if socket:
		socket.close()
	socket = null

func _build_room() -> void:
	var room := Chamber.new()
	add_child(room)
	room.shell(0, 28.0, 14.0, -14.0)
	room.floor_slab(0, 28.0, 14.0, -14.0, 0.0)
	for pair in 4:
		var centre := Vector3(-9.0 + pair * 6.0, 0.0, -4.0)
		var color := Color.from_hsv(0.08 + pair * 0.22, 0.6, 0.95)
		for half in 2:
			var at := centre + Vector3(-1.15 + half * 2.3, 0.0, 0.0)
			pads.append(at)
			var disc := CylinderMesh.new()
			disc.top_radius = PAD_RADIUS
			disc.bottom_radius = PAD_RADIUS
			disc.height = 0.04
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = color
			var visual := MeshInstance3D.new()
			visual.mesh = disc
			visual.material_override = material
			visual.position = at + Vector3(0.0, 0.02, 0.0)
			add_child(visual)
		_sign(PAIR_NAMES[pair], centre + Vector3(0.0, 2.8, 0.0), 80)
	_sign("Secondhand lobby", Vector3(0.0, 5.0, -13.0), 160)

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

	page.add_child(Ui.label("Host a room", 18, Ui.MUTED))
	page.add_child(_chamber_row(_host_private))
	page.add_child(Ui.label("Practice alone", 18, Ui.MUTED))
	page.add_child(_chamber_row(_solo))
	page.add_child(Ui.button("Resume", _toggle_menu, 60, true))
	page.add_child(Ui.button("Back to title", _title))

func _chamber_row(action: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for level in 3:
		row.add_child(Ui.button(PAIR_NAMES[level], action.bind(level)))
	return row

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

func _host_private(level: int) -> void:
	_reset_match()
	role = "private"
	host_level = level
	_toggle_menu()
	Net.host()

func _join_private() -> void:
	_reset_match()
	role = "private"
	var code := entry.text
	_toggle_menu()
	Net.join(code)

func _solo(level: int) -> void:
	Net.cancel()
	Engine.set_meta("level", level)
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
	Engine.set_meta("level", host_level)
	Engine.set_meta("mode", "online")
	Net.new_level(host_level)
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
	var pair := match_pad >> 1
	host_level = pair if pair < 3 else randi() % 3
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
		note.text = "Waiting for a partner on the other %s pad..." % PAIR_NAMES[now >> 1]
	elif role == "" and now < 0:
		note.text = "Stand on a pad. Another player on the pad beside it becomes your partner"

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
