extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "1. Loading Dock"
	hint = "The dock is 3 m up. One step will not be enough."
	spawn_z = 8.0
	exit_at = Vector3(0, 3, -10)
	wall_color = Color(0.3, 0.38, 0.46)
	wall_type = "metal"
	door_color = Color(0.75, 0.55, 0.1)
	floor_color = Color(0.45, 0.45, 0.46)
	atmosphere(Color(0.3, 0.5, 0.75), Color(0.72, 0.8, 0.86), Color(0.75, 0.8, 0.9), 0.55, 0.004, Vector3(-52, 30, 0), Color(1.0, 0.96, 0.9), 1.3)
	for side in 2:
		enclose(side, 20, 12, -12)
		floor_slab(side, 20, 12, -6, 0)
		floor_slab(side, 20, -6, -12, 3)
		ledge(side, 20, -6, 3)
		_scenery(side)
	item(0, "crate", "Freight crate", Vector3(2, 2, 2), 80, Vector3(-6, 1, 2))
	item(0, "crate", "Parcel", Vector3(0.7, 0.7, 0.7), 8, Vector3(5, 0.35, 4))
	item(1, "crate", "Giant crate", Vector3(4, 4, 4), 400, Vector3(-6, 2, 2))
	item(1, "crate", "Tiny box", Vector3(0.5, 0.5, 0.5), 5, Vector3(5, 0.25, 4))
	exit_pads()

func _scenery(side: int) -> void:
	var o := OFFSET * side
	var accent := tint(side)
	for x in [-9.9, 9.9]:
		for i in 24:
			decor(o + Vector3(x, 3.0, -11.5 + i), Vector3(0.2, 8, 0.35), wall_color.darkened(0.2), "metal")
		decor(o + Vector3(x * 0.98, 1.0, 0), Vector3(0.1, 0.25, 23), accent, "metal")
	for i in 20:
		decor(o + Vector3(-9.5 + i, 2.6, -5.93), Vector3(0.45, 0.5, 0.05), Color(0.08, 0.08, 0.08), "metal")
	for i in 9:
		decor(o + Vector3(0, 3.4 + i * 0.36, -11.92), Vector3(7, 0.3, 0.12), Color(0.6, 0.63, 0.66), "metal")
	decor(o + Vector3(0, 6.75, -11.85), Vector3(7.6, 0.4, 0.25), Color(0.9, 0.7, 0.1), "metal")
	for x in [-3.0, 3.0]:
		decor(o + Vector3(x, 0.02, 3), Vector3(0.15, 0.03, 17), Color(0.95, 0.75, 0.1), "plaster")
	var paints := [Color(0.6, 0.2, 0.15), Color(0.15, 0.35, 0.55), Color(0.2, 0.45, 0.25), Color(0.8, 0.45, 0.1)]
	for x in [-1.0, 1.0]:
		for i in 4:
			var at := o + Vector3(x * 12.0, 7.2 + 2.6 * (i % 2), -9.0 + i * 6.0)
			decor(at, Vector3(2.6, 2.5, 5.6), paints[(i + side) % 4], "metal")
			decor(at + Vector3(0, -4.0, 0), Vector3(2.6, 5.4, 5.6), paints[(i + 2) % 4], "metal")
	decor(o + Vector3(0, 10.5, -4), Vector3(30, 0.6, 0.8), Color(0.95, 0.7, 0.05), "metal")
	decor(o + Vector3(4, 9.2, -4), Vector3(0.1, 2.2, 0.1), Color(0.1, 0.1, 0.1), "metal")
	decor(o + Vector3(4, 8.0, -4), Vector3(1.2, 0.4, 0.8), Color(0.2, 0.2, 0.22), "metal")
	for x in [-9.0, 9.0]:
		cylinder(o + Vector3(x, 4.0, 10.5), 0.12, 8.0, Color(0.2, 0.22, 0.25))
		decor(o + Vector3(x * 0.96, 7.9, 10.5), Vector3(0.8, 0.4, 0.5), Color(1.0, 0.95, 0.8), "plaster", true)
		cylinder(o + Vector3(x * 0.93, 0.6, -2.0 + side), 0.45, 1.2, Color(0.15, 0.3, 0.6))
