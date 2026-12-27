extends CanvasLayer

const HOME := "user://update"
const STATE := "user://update/state.json"

var base_build := 0
var build := 0
var shell := ""
var repo := ""
var key := ""
var pack := ""
var overlaid := {}
var busy := false
var checked := false
var progress: HTTPRequest
var progress_text := ""

var screen: Control
var heading: Label
var message: Label
var buttons: HBoxContainer

func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load("res://build.cfg") != OK:
		return
	base_build = int(config.get_value("build", "number", 0))
	shell = str(config.get_value("build", "shell", ""))
	repo = str(config.get_value("build", "repo", ""))
	key = str(config.get_value("build", "key", ""))
	build = base_build
	DirAccess.make_dir_recursive_absolute(HOME + "/blobs")
	_mount()
	_tidy()

func _mount() -> void:
	if not FileAccess.file_exists(STATE):
		return
	var state = JSON.parse_string(FileAccess.get_file_as_string(STATE))
	if not state is Dictionary:
		return
	if int(state.get("build", 0)) <= base_build or str(state.get("shell", "")) != shell:
		DirAccess.remove_absolute(STATE)
		return
	var saved := str(state.get("pack", ""))
	if saved != "" and not ProjectSettings.load_resource_pack(saved):
		DirAccess.remove_absolute(STATE)
		return
	pack = saved
	build = int(state.build)
	overlaid = state.get("files", {})

func _tidy() -> void:
	for file in DirAccess.get_files_at(HOME):
		var path := HOME + "/" + file
		var old_pack := file.ends_with(".pck") and path != pack
		var old_apk := file.ends_with(".apk") and file.get_slice("-", 1).to_int() <= base_build
		if old_pack or old_apk or file.ends_with(".part"):
			DirAccess.remove_absolute(path)
	if pack == "":
		for file in DirAccess.get_files_at(HOME + "/blobs"):
			DirAccess.remove_absolute(HOME + "/blobs/" + file)

func _ready() -> void:
	_build_screen()
	if repo != "":
		_check()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and screen and not screen.visible and repo != "" and not Engine.has_meta("mode"):
		_check()

func _process(_delta: float) -> void:
	if not progress:
		return
	var total := progress.get_body_size()
	var done := progress.get_downloaded_bytes()
	if total > 0:
		message.text = "%s  %d%%" % [progress_text, int(done * 100.0 / total)]

func _build_screen() -> void:
	screen = Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.visible = false
	add_child(screen)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.1, 0.96)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(middle)
	var page := VBoxContainer.new()
	page.custom_minimum_size.x = 720
	page.add_theme_constant_override("separation", 24)
	middle.add_child(page)
	heading = _label(page, 40)
	message = _label(page, 24)
	buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	page.add_child(buttons)

func _label(into: VBoxContainer, px: int) -> Label:
	var made := Label.new()
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_font_size_override("font_size", px)
	into.add_child(made)
	return made

func _show(title: String, text: String, choices: Array = []) -> void:
	screen.visible = true
	heading.text = title
	message.text = text
	for child in buttons.get_children():
		buttons.remove_child(child)
		child.queue_free()
	for choice in choices:
		var made := Button.new()
		made.text = choice[0]
		made.custom_minimum_size = Vector2(240, 76)
		made.add_theme_font_size_override("font_size", 28)
		made.pressed.connect(choice[1])
		buttons.add_child(made)

func _hide() -> void:
	screen.visible = false

func _quit() -> void:
	get_tree().quit()

func _restart() -> void:
	OS.set_restart_on_exit(true)
	get_tree().quit()

func _check() -> void:
	if busy:
		return
	busy = true
	var first := not checked
	if first:
		_show("Checking for updates", "")
	var tag := await _latest()
	var manifest := {}
	var newer := tag != "" and _number(tag) > build
	if newer:
		manifest = await _manifest(tag)
	busy = false
	checked = true
	if tag == "":
		if first:
			_show("Could not check for updates", "Check your connection.", [["Retry", _retry], ["Continue", _hide]])
		return
	if not newer:
		_hide()
		return
	if not manifest.is_empty() and str(manifest.shell) == shell and _changed(manifest).is_empty():
		_save(int(manifest.build), pack, overlaid)
		_hide()
		return
	_require(tag)

func _retry() -> void:
	checked = false
	_check()

func _require(tag: String, problem := "") -> void:
	var text := "A new version of Secondhand is out. Update to keep playing."
	if problem != "":
		text += "\n\n" + problem
	_show("Update required", text, [["Update", _update.bind(tag)], ["Close", _quit]])

func _number(tag: String) -> int:
	return tag.get_slice("-", 1).to_int()

func _url(tag: String, asset: String) -> String:
	return "https://github.com/%s/releases/download/%s/%s" % [repo, tag, asset]

func _platform() -> String:
	return "windows" if OS.get_name() == "Windows" else "android"

func _fetch(url: String, to := "", redirects := 8) -> Dictionary:
	var request := HTTPRequest.new()
	request.max_redirects = redirects
	request.use_threads = true
	request.timeout = 15.0 if to == "" else 0.0
	request.download_file = to
	add_child(request)
	if request.request(url, ["User-Agent: Secondhand"]) != OK:
		request.queue_free()
		return {"ok": false, "code": 0, "headers": PackedStringArray(), "body": PackedByteArray()}
	if to != "":
		progress = request
	var result: Array = await request.request_completed
	progress = null
	request.queue_free()
	return {"ok": result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200, "code": result[1], "headers": result[2], "body": result[3]}

func _latest() -> String:
	var reply := await _fetch("https://github.com/%s/releases/latest" % repo, "", 0)
	for header in reply.headers:
		if header.to_lower().begins_with("location:"):
			var tag: String = header.substr(9).strip_edges().get_file()
			if tag.begins_with("build-"):
				return tag
	return ""

func _manifest(tag: String) -> Dictionary:
	var name_of_list := "manifest-%s" % _platform()
	var data := await _fetch(_url(tag, name_of_list + ".json"))
	var signature := await _fetch(_url(tag, name_of_list + ".sig"))
	if not data.ok or not signature.ok:
		return {}
	var public := CryptoKey.new()
	if public.load_from_string(key, true) != OK:
		return {}
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data.body)
	if not Crypto.new().verify(HashingContext.HASH_SHA256, hashing.finish(), signature.body, public):
		return {}
	var manifest = JSON.parse_string(data.body.get_string_from_utf8())
	if not manifest is Dictionary or int(manifest.get("build", 0)) != _number(tag):
		return {}
	return manifest

func _changed(manifest: Dictionary) -> Array:
	var list: Array = []
	for path in manifest.files:
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != manifest.files[path]:
			list.append(path)
	return list

func _download(url: String, to: String, digest: String, text: String) -> bool:
	if FileAccess.file_exists(to) and FileAccess.get_sha256(to) == digest:
		return true
	var part := to + ".part"
	for attempt in 3:
		progress_text = text
		message.text = text
		var reply := await _fetch(url, part)
		if reply.ok and FileAccess.get_sha256(part) == digest:
			return DirAccess.rename_absolute(part, to) == OK
		message.text = "Bad connection. Trying again..."
		await get_tree().create_timer(2.0).timeout
	return false

func _update(tag: String) -> void:
	if busy:
		return
	busy = true
	_show("Updating", "Checking what changed...", [["Close", _quit]])
	var manifest := await _manifest(tag)
	if manifest.is_empty():
		busy = false
		_require(tag, "Could not read the update. Try again.")
		return
	if str(manifest.shell) != shell:
		await _install(tag, manifest)
		return
	var wanted := {}
	for path in _changed(manifest):
		wanted[path] = manifest.files[path]
	for path in overlaid:
		if manifest.files.has(path):
			wanted[path] = manifest.files[path]
	var done := 0
	for path in wanted:
		done += 1
		var digest: String = wanted[path]
		var got := await _download(_url(tag, "blob-" + digest), HOME + "/blobs/" + digest, digest, "Downloading file %d of %d" % [done, wanted.size()])
		if not got:
			busy = false
			_require(tag, "Download failed. Finished files are kept.")
			return
	var target := "%s/pack-%d.pck" % [HOME, int(manifest.build)]
	var packer := PCKPacker.new()
	var good := packer.pck_start(target) == OK
	for path in wanted:
		good = good and packer.add_file(path, HOME + "/blobs/" + wanted[path]) == OK
	good = good and packer.flush() == OK
	busy = false
	if not good or not _save(int(manifest.build), target, wanted):
		_require(tag, "Could not save the update. Check your free space.")
		return
	_show("Restart required", "The update is downloaded. If the game does not reopen, open it again.", [["Restart", _restart], ["Close", _quit]])

func _install(tag: String, manifest: Dictionary) -> void:
	if OS.get_name() == "Windows":
		OS.shell_open("https://github.com/%s/releases/tag/%s" % [repo, tag])
		busy = false
		_require(tag, "Download the new version from the page that opened.")
		return
	var apk := "%s/update-%d.apk" % [HOME, int(manifest.build)]
	var got := await _download(_url(tag, "Secondhand.apk"), apk, str(manifest.apk), "Downloading the new app")
	busy = false
	if not got:
		_require(tag, "Download failed. Try again.")
		return
	if OS.shell_open(ProjectSettings.globalize_path(apk)) != OK:
		OS.shell_open(_url(tag, "Secondhand.apk"))
	_require(tag, "Tap Update again if the installer did not appear. Allow installs from Secondhand if Android asks.")

func _save(number: int, saved_pack: String, files: Dictionary) -> bool:
	var file := FileAccess.open(STATE, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"build": number, "shell": shell, "pack": saved_pack, "files": files}))
	file.close()
	build = number
	return true
