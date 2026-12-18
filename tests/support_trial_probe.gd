extends SceneTree

func _initialize() -> void:
	var p = preload("res://features/gameplay/progression_adapter.gd").new()
	var wave: Dictionary = p.compose(6)
	if int(wave.get("jammer", 0)) < 1:
		printerr("FAIL: wave 6 introduces jammer")
		quit(1)
		return
	print("PASS: wave 6 introduces jammer")
	quit(0)
