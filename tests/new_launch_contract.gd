extends SceneTree
## F5 使用的项目主场景必须是整合试玩入口。
func _initialize() -> void:
	var actual: String = ProjectSettings.get_setting("application/run/main_scene", "")
	var expected := "res://features/gameplay/playable.tscn"
	var ok := actual == expected and ResourceLoader.exists(expected)
	print("MAIN_SCENE=", actual, " EXPECTED=", expected, " ENTRY_FAILURES=", 0 if ok else 1)
	quit(0 if ok else 1)
