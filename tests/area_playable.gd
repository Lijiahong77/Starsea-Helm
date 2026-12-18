extends SceneTree
func _initialize() -> void:
	var progression = load("res://features/gameplay/progression_adapter.gd").new()
	var cfg: Dictionary = progression.variant_info("area")
	if cfg.is_empty():
		print("FAIL area trial combat variant missing")
		quit(1)
		return
	print("PASS area trial combat variant exists")
	quit(0)
