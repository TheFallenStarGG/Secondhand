extends Control

const Ui = preload("res://scripts/ui.gd")
const WIDTH := 460.0

# Two crates trading places behind the menu.
class Backdrop extends Control:
	var age := 0.0

	func _process(delta: float) -> void:
		age += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.INK)
		var clear := Color(Ui.INK, 0.0)
		var corners := PackedVector2Array([Vector2(size.x * 0.4, 0), Vector2(size.x, 0), size, Vector2(size.x * 0.4, size.y)])
		draw_polygon(corners, PackedColorArray([clear, Color(Ui.COOL, 0.14), Color(Ui.WARM, 0.14), clear]))
		var centre := Vector2(size.x * 0.72, size.y * 0.5)
		var swing := age * 0.25
		var offset := Vector2(cos(swing) * 190.0, sin(swing) * 90.0)
		_crate(centre + offset, 95.0 + 25.0 * sin(swing), Ui.WARM)
		_crate(centre - offset, 95.0 - 25.0 * sin(swing), Ui.COOL)

	func _crate(at: Vector2, half: float, color: Color) -> void:
		var turn := Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, age * 0.35)
		var points: Array[Vector2] = []
		for i in 8:
			var corner := turn * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			points.append(at + Vector2(corner.x, -corner.y) * half)
		for i in 8:
			for bit in [1, 2, 4]:
				if not i & bit:
					draw_line(points[i], points[i | bit], Color(color, 0.75), 3.0, true)

const NAME_FILE := "user://name.txt"
# Read by the engine at startup, see project_settings_override.
const RENDERER_FILE := "user://renderer.cfg"

var column: VBoxContainer
var entry: LineEdit

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	Net.cancel()
	var back := Backdrop.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	column = VBoxContainer.new()
	column.position = Vector2(110, 56)
	column.custom_minimum_size = Vector2(WIDTH, 0)
	column.size.x = WIDTH
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	var title := Ui.label("Secondhand", 76)
	var heavy := FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 0.9
	title.add_theme_font_override("font", heavy)
	column.add_child(title)
	column.add_child(Ui.label("Two rooms. Trade what you have for what you need.", 20, Ui.MUTED))
	column.add_child(Ui.label("Your name", 20, Ui.MUTED))
	entry = LineEdit.new()
	entry.max_length = 16
	entry.placeholder_text = "Player"
	entry.custom_minimum_size = Vector2(WIDTH, 68)
	entry.add_theme_font_size_override("font_size", 30)
	if FileAccess.file_exists(NAME_FILE):
		entry.text = FileAccess.get_file_as_string(NAME_FILE)
	entry.text_submitted.connect(func(_text): _play())
	column.add_child(entry)
	column.add_child(Ui.button("Play", _play, 76, true))
	if OS.get_name() == "Android":
		var graphics := "Compatibility" if _compatible() else "Standard"
		column.add_child(Ui.button("Graphics: %s (tap to restart)" % graphics, func(): _use_renderer("mobile" if _compatible() else "gl_compatibility"), 60))

func _compatible() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"

func _use_renderer(method: String) -> void:
	var file := FileAccess.open(RENDERER_FILE, FileAccess.WRITE)
	if not file:
		return
	file.store_string("[rendering]\n\nrenderer/rendering_method.mobile=\"%s\"\n" % method)
	file.close()
	OS.set_restart_on_exit(true)
	get_tree().quit()

func _play() -> void:
	# PowerVR Vulkan drivers can take the whole phone down, so switch before
	# loading any 3D, unless the player has already made a choice.
	if OS.get_name() == "Android" and not FileAccess.file_exists(RENDERER_FILE) and not _compatible() and "PowerVR" in RenderingServer.get_video_adapter_name():
		_use_renderer("gl_compatibility")
		return
	var chosen := entry.text.strip_edges()
	if chosen.is_empty():
		chosen = "Player"
	var file := FileAccess.open(NAME_FILE, FileAccess.WRITE)
	if file:
		file.store_string(chosen)
		file.close()
	# Ask for the mic here, so the prompt never interrupts a game.
	if OS.get_name() == "Android":
		OS.request_permission("RECORD_AUDIO")
	Engine.set_meta("player_name", chosen)
	Engine.set_meta("in_lobby", true)
	get_tree().reload_current_scene()
