extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "2. Broken Bridge"
	hint = "Span the drop from the middle pier. The far door wants 150 kg."
	exit_at = Vector3(0, 0, -14)
	snaps = [Vector3(0, 0, -3)]
	for side in 2:
		shell(side, 18, 14, -16)
		floor_slab(side, 18, 14, 2, 0)
		floor_slab(side, 18, -8, -16, 0)
		box(OFFSET * side + Vector3(0, -3, -3), Vector3(1, 6, 1), Color(0.55, 0.55, 0.6))
		door(side, 18, -12, Vector3(-4, 0, -10), 150)
	item(0, "plank", "Plank", Vector3(4, 0.2, 0.6), 20, Vector3(-4, 0.1, 9))
	item(0, "anvil", "Anvil", Vector3(0.6, 0.6, 0.6), 10, Vector3(4, 0.3, 9))
	item(1, "girder", "Girder", Vector3(16, 0.8, 2), 300, Vector3(0, 0.4, 11.5))
	item(1, "barrel", "Barrel", Vector3(1, 1, 1), 30, Vector3(5, 0.5, 5))
	exit_pads()
