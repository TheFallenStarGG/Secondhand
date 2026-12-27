extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "3. Dead Consoles"
	hint = "Power your pads with weight, then step them in an order only your partner can read."
	exit_at = Vector3(0, 0, -9)
	sends = 3
	wall_color = Color(0.58, 0.47, 0.3)
	wall_type = "stone"
	door_color = Color(0.6, 0.4, 0.18)
	floor_color = Color(0.3, 0.34, 0.28)
	floor_type = "stone"
	floor_tiles = true
	atmosphere(Color.BLACK, Color(0.02, 0.07, 0.07), Color(0.35, 0.55, 0.55), 0.35, 0.015, Vector3.ZERO, Color.WHITE, 0.0)
	for side in 2:
		enclose(side, 18, 12, -14, false)
		floor_slab(side, 18, 12, -14, 0)
		_scenery(side)
	door(0, -4.0, [plate(0, Vector3(-5, 0, -1), 70, 90)], secret(0, 5))
	door(1, -4.0, [plate(1, Vector3(5, 0, -1), 25, 35)], secret(1, 5))
	keypad(0, doors[0].code)
	keypad(1, doors[1].code)
	words(1, "PARTNER'S POWER PLATE NEEDS 70-90 kg", Vector3(0, 4.6, 11.9)).rotation.y = PI
	words(0, "PARTNER'S POWER PLATE NEEDS 25-35 kg", Vector3(0, 4.6, 11.9)).rotation.y = PI
	item(0, "crate", "Crate", Vector3(1, 1, 1), 40, Vector3(-4, 0.5, 8))
	item(0, "anvil", "Small anvil", Vector3(0.5, 0.5, 0.5), 10, Vector3(4, 0.25, 8))
	item(1, "barrel", "Barrel", Vector3(1, 1, 1), 30, Vector3(4, 0.5, 8))
	item(1, "crate", "Tiny box", Vector3(0.5, 0.5, 0.5), 15, Vector3(-4, 0.25, 8))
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
