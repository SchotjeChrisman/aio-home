extends SceneTree
## Checks which part of the tiger feels a finger: godot --headless --script res://check/touch_check.gd
## The places are read from a picture of the home screen, as parts of its size.

const SCREEN := Vector2i(1080, 2424)
const PLACES: Dictionary[Vector2, StringName] = {
	Vector2(0.5, 0.27): &"head", Vector2(0.36, 0.24): &"head", Vector2(0.64, 0.24): &"head",
	Vector2(0.5, 0.47): &"belly",
	Vector2(0.42, 0.58): &"left paw", Vector2(0.58, 0.58): &"right paw",
	Vector2(0.25, 0.57): &"left foot", Vector2(0.75, 0.57): &"right foot",
	Vector2(0.86, 0.565): &"tail",
	Vector2(0.5, 0.1): &"", Vector2(0.1, 0.3): &"", Vector2(0.9, 0.4): &"", Vector2(0.5, 0.75): &"",
}


func _initialize() -> void:
	# Without a display the window itself stays tiny.
	var screen := SubViewport.new()
	screen.size = SCREEN
	root.add_child(screen)
	var home: Node3D = (load("res://home/tiger_home.tscn") as PackedScene).instantiate()
	screen.add_child(home)
	await process_frame
	var tiger: PlushTiger = home.get_node("Tiger")
	var camera: Camera3D = home.get_node("Camera")
	var wrong := 0
	for place in PLACES:
		var spot := tiger.spot_at(place * Vector2(SCREEN), camera)
		if spot != PLACES[place]:
			wrong += 1
			printerr("at %s the finger meets '%s' instead of '%s'" % [place, spot, PLACES[place]])
	print("touch: %d of %d places right" % [PLACES.size() - wrong, PLACES.size()])
	quit(mini(wrong, 1))
