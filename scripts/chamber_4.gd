extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "4. Flooded Sluice"
	hint = "One room is flooding. The wheel that drains it is holding the other door open."
	exit_at = Vector3(0, 0, -9)
	sends = 3
	wall_color = Color(0.22, 0.3, 0.32)
	wall_type = "brick"
	door_color = Color(0.45, 0.28, 0.16)
	floor_color = Color(0.3, 0.32, 0.34)
	floor_type = "stone"
	floor_tiles = true
	atmosphere(Color.BLACK, Color(0.03, 0.08, 0.1), Color(0.45, 0.6, 0.7), 0.5, 0.012, Vector3.ZERO, Color.WHITE, 0.0)
	for side in 2:
		enclose(side, 18, 12, -14, false)
		floor_slab(side, 18, 12, -14, 0)
		_scenery(side)
	door(0, -4.0, [plate(0, Vector3(-5, 0, 0), 130, 250)])
	door(1, -4.0, [plate(1, Vector3(5, 0, -1), 80, 120, "wheel")], secret(1, 5))
	keypad(1, doors[1].code)
	gauge = live(0, Vector3(0, 5.2, 11.9))
	gauge.rotation.y = PI
	words(1, "PARTNER'S DOOR NEEDS 130-250 kg", Vector3(0, 4.6, 11.9)).rotation.y = PI
	words(1, "FIT THE WHEEL, THEN TREAD THE VALVES", Vector3(0, 5.2, -3.6), 56)
	words(0, "PARTNER'S SOCKET TAKES AN 80-120 kg WHEEL", Vector3(0, 4.4, 11.9), 56).rotation.y = PI
	item(0, "wheel", "Sluice wheel", Vector3(1.4, 0.35, 1.4), 160, Vector3(-5, 0.18, 0))
	item(1, "crate", "Light crate", Vector3(1, 1, 1), 20, Vector3(-5, 0.5, 8))
	flood(1, 200.0)
	exit_pads()

func _scenery(side: int) -> void:
	var o := OFFSET * side
	var stone := wall_color.lightened(0.1)
	var moss := Color(0.2, 0.4, 0.18)
	for x in [-1.0, 1.0]:
		for i in 5:
			var z := 9.0 - i * 5.0
			cylinder(o + Vector3(x * 8.7, 3.5, z), 0.45, 7.0, stone, "stone")
			decor(o + Vector3(x * 8.6, 0.25, z), Vector3(1.2, 0.5, 1.2), stone, "stone")
			decor(o + Vector3(x * 8.6, 6.6, z), Vector3(1.3, 0.6, 1.3), stone, "stone")
			rock(o + Vector3(x * 8.6, 0.15, z + 2.0 + side), Vector3(0.9, 0.5, 1.4), moss)
		for z in [6.5, -1.5, -11.5]:
			var at := o + Vector3(x * 8.75, 3.4, z)
			decor(at, Vector3(0.25, 0.7, 0.2), DARKWOOD, "wood")
			orb(at + Vector3(0, 0.55, 0), 0.2, Color(1.0, 0.5, 0.12))
			orb(at + Vector3(0, 0.8, 0), 0.11, Color(1.0, 0.85, 0.35))
			lamp(at + Vector3(-x * 0.5, 0.8, 0), Color(1.0, 0.55, 0.2), 2.2, 9.0)
		decor(o + Vector3(x * 8.93, 5.4, -1), Vector3(0.08, 0.5, 25), tint(side).darkened(0.25), "stone")
	for i in 5:
		decor(o + Vector3(0, 6.75, 9.0 - i * 5.0), Vector3(18, 0.5, 0.7), stone.darkened(0.2), "stone")
	for i in 7:
		var x := -6.0 + i * 2.0
		decor(o + Vector3(x, 5.0, -13.93), Vector3(0.9, 0.9, 0.08), stone, "stone")
		decor(o + Vector3(x, 5.0, -13.85), Vector3(0.3, 0.3, 0.06), Color(0.25, 0.9, 0.8), "plaster", true)
