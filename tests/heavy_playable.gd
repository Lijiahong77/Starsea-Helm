extends SceneTree

func _initialize() -> void:
	var progression = load("res://features/gameplay/progression_adapter.gd").new()
	if progression.variant_info("heavy").is_empty():
		print("FAIL heavy combat variant missing")
		quit(1)
		return
	print("PASS heavy combat variant exists")
	quit(0)
