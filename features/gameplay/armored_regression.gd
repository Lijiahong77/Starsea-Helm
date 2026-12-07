extends SceneTree
func _initialize() -> void:
	var p = preload("res://features/gameplay/progression_adapter.gd").new()
	var wave: Dictionary = p.compose(5)
	if int(wave.get("armored", 0)) < 1:
		printerr("FAIL: trial wave 5 must include armored enemy")
		quit(1)
		return
	print("PASS: trial wave 5 includes armored enemy")
	quit(0)
