extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "3. The Doorstop"
	hint = "Lock an object to mark the floor under it. A door waits for nobody."
	exit_at = Vector3(0, 2, -12)
	for side in 2:
		shell(side, 18, 12, -14)
		floor_slab(side, 18, 12, -9, 0)
		floor_slab(side, 18, -9, -14, 2)
	door(0, 18, -4, Vector3.ZERO, 0)
	door(1, 18, -4, Vector3(0, 0, -1), 1200)
	item(0, "boulder", "Fallen slab", Vector3(4, 2.4, 1), 300, Vector3(0, 1.2, -4))
	item(0, "crate", "Empty crate", Vector3(2, 2, 2), 2, Vector3(-6, 1, 5))
	item(1, "statue", "Statue", Vector3(1.2, 3, 1.2), 90, Vector3(5, 1.5, 6))
	item(1, "crate", "Tiny box", Vector3(0.4, 0.4, 0.4), 3, Vector3(-4, 0.2, 4))
	exit_pads()
