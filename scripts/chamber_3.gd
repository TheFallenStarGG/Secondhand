extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "3. The Doorstop"
	hint = "What holds one door open could open another. Mind the timing."
	exit_at = Vector3(0, 2, -12)
	for side in 2:
		shell(side, 18, 12, -14)
		floor_slab(side, 18, 12, -9, 0)
		floor_slab(side, 18, -9, -14, 2)
	door(0, 18, -4, Vector3.ZERO, 0)
	door(1, 18, -4, Vector3(0, 0, -1), 200)
	item(0, "boulder", "Boulder", Vector3(2, 2.4, 2), 100, Vector3(-1, 1.2, -4))
	item(0, "crate", "Freight crate", Vector3(2, 2, 2), 80, Vector3(-6, 1, 5))
	item(1, "statue", "Statue", Vector3(1.2, 3, 1.2), 90, Vector3(5, 1.5, 6))
	item(1, "crate", "Tiny box", Vector3(0.5, 0.5, 0.5), 5, Vector3(-4, 0.25, 4))
	exit_pads()
