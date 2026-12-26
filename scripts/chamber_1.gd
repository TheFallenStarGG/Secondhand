extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "1. Loading Dock"
	hint = "The dock is 3 m up. One step will not be enough."
	spawn_z = 8.0
	exit_at = Vector3(0, 3, -10)
	for side in 2:
		shell(side, 20, 12, -12)
		floor_slab(side, 20, 12, -6, 0)
		floor_slab(side, 20, -6, -12, 3)
	item(0, "crate", "Freight crate", Vector3(2, 2, 2), 80, Vector3(-6, 1, 2))
	item(0, "crate", "Parcel", Vector3(0.7, 0.7, 0.7), 8, Vector3(5, 0.35, 4))
	item(1, "crate", "Giant crate", Vector3(4, 4, 4), 400, Vector3(-6, 2, 2))
	item(1, "crate", "Tiny box", Vector3(0.5, 0.5, 0.5), 5, Vector3(5, 0.25, 4))
	exit_pads()
