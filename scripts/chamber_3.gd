extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "3. The Doorstop"
	hint = "Lock an object to mark the floor under it. A door waits for nobody."
	exit_at = Vector3(0, 2, -12)
	wall_color = Color(0.58, 0.47, 0.3)
	wall_type = "stone"
	door_color = Color(0.6, 0.4, 0.18)
	floor_color = Color(0.3, 0.34, 0.28)
	floor_type = "stone"
	floor_tiles = true
	atmosphere(Color.BLACK, Color(0.02, 0.07, 0.07), Color(0.35, 0.55, 0.55), 0.35, 0.015, Vector3.ZERO, Color.WHITE, 0.0)
	for side in 2:
		enclose(side, 18, 12, -14, false)
		floor_slab(side, 18, 12, -9, 0)
		floor_slab(side, 18, -9, -14, 2)
		ledge(side, 18, -9, 2)
		_scenery(side)
	door(0, 18, -4, Vector3.ZERO, 0)
	door(1, 18, -4, Vector3(0, 0, -1), 1200)
	item(0, "boulder", "Fallen slab", Vector3(4, 2.4, 1), 300, Vector3(0, 1.2, -4))
	item(0, "crate", "Empty crate", Vector3(2, 2, 2), 2, Vector3(-6, 1, 5))
	item(1, "statue", "Statue", Vector3(1.2, 3, 1.2), 90, Vector3(5, 1.5, 6))
	item(1, "crate", "Tiny box", Vector3(0.4, 0.4, 0.4), 3, Vector3(-4, 0.2, 4))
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
