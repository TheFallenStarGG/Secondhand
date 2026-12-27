extends "res://scripts/chamber.gd"

func _ready() -> void:
	title = "2. Cross Wired"
	hint = "Your floor plate powers your partner's door. Both doors must be open to leave."
	exit_at = Vector3(0, 0, -10)
	sends = 5
	wall_color = Color(0.5, 0.26, 0.17)
	wall_type = "stone"
	door_color = Color(0.3, 0.18, 0.1)
	floor_color = Color(0.45, 0.28, 0.14)
	floor_type = "wood"
	atmosphere(Color(0.18, 0.14, 0.38), Color(0.98, 0.5, 0.25), Color(0.85, 0.6, 0.6), 0.5, 0.006, Vector3(-28, 15, 0), Color(1.0, 0.65, 0.4), 1.4)
	for side in 2:
		enclose(side, 18, 14, -16)
		floor_slab(side, 18, 14, -16, 0)
		_scenery(side)
	var mine := plate(0, Vector3(-5, 0, 1), 100, 120, "", 2)
	var theirs := plate(1, Vector3(5, 0, 1), 40, 55, "", 2)
	door(0, -4.0, [theirs])
	door(1, -4.0, [mine])
	words(1, "PARTNER'S PLATE NEEDS 100-120 kg FROM 2 THINGS", Vector3(0, 4.6, 13.9)).rotation.y = PI
	words(0, "PARTNER'S PLATE NEEDS 40-55 kg FROM 2 THINGS", Vector3(0, 4.6, 13.9)).rotation.y = PI
	item(0, "anvil", "Anvil", Vector3(0.6, 0.6, 0.6), 30, Vector3(4, 0.3, 8))
	item(0, "crate", "Hollow crate", Vector3(1, 1, 1), 10, Vector3(-4, 0.5, 8))
	item(1, "barrel", "Barrel", Vector3(1, 1, 1), 20, Vector3(4, 0.5, 8))
	item(1, "statue", "Statue", Vector3(0.8, 2.0, 0.8), 45, Vector3(-4, 1.0, 8))
	exit_pads()

func _scenery(side: int) -> void:
	var o := OFFSET * side
	var rope := Color(0.75, 0.6, 0.35)
	decor(o + Vector3(0, -4.8, -3), Vector3(18, 0.2, 10), Color(0.15, 0.5, 0.65), "plaster", true)
	for i in 14:
		decor(o + Vector3(-7.0 + fmod(i * 5.3, 14.0), -4.65, -7.0 + fmod(i * 3.7, 8.0)), Vector3(1.6, 0.05, 0.12), Color(0.75, 0.9, 0.95), "plaster", true)
	for z in [2.0, -8.0]:
		for x in [-8.6, -4.5, 4.5, 8.6]:
			decor(o + Vector3(x, 0.55, z), Vector3(0.25, 1.1, 0.25), DARKWOOD, "wood")
			decor(o + Vector3(x, -2.5, z), Vector3(0.5, 5, 0.5), DARKWOOD, "wood")
		for x in [-6.55, 6.55]:
			decor(o + Vector3(x, 0.9, z), Vector3(4.1, 0.08, 0.08), rope, "wood")
	for i in 30:
		var z := 13.5 - i
		if z < 2.0 and z > -8.0:
			continue
		decor(o + Vector3(0, 0.005, z), Vector3(18, 0.02, 0.07), DARKWOOD.darkened(0.3), "wood")
	for x in [-1.0, 1.0]:
		for i in 7:
			var z := 12.0 - i * 4.6
			rock(o + Vector3(x * 11.0, 7.5 + fmod(i * 1.7, 2.5), z), Vector3(4.5, 4.0 + fmod(i * 2.3, 3.0), 5.5), wall_color)
			rock(o + Vector3(x * 9.1, -3.5, z + 2.0), Vector3(1.8, 3.0, 3.0), wall_color.darkened(0.25))
		decor(o + Vector3(x * 8.9, 2.0, -1), Vector3(0.08, 0.35, 29), tint(side).darkened(0.2), "stone")
		for z in [9.0, -10.0]:
			cylinder(o + Vector3(x * 8.5, 1.4, z), 0.08, 2.8, DARKWOOD, "wood")
			orb(o + Vector3(x * 8.5, 2.95, z), 0.18, Color(1.0, 0.7, 0.25))
			lamp(o + Vector3(x * 8.1, 3.0, z), Color(1.0, 0.65, 0.3), 1.5, 8.0)
	orb(o + Vector3(-12, 16, -40), 4.0, Color(1.0, 0.8, 0.45))
