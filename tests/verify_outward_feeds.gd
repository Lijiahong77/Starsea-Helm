extends SceneTree
## 检查方向监控的朝向：左右朝外、顶部朝前、后视向后。
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/whitebox_view.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var failures := 0
	for pair in [["FeedPort", Vector3.LEFT], ["FeedStarboard", Vector3.RIGHT], ["FeedDorsal", Vector3.FORWARD], ["FeedRear", Vector3.BACK]]:
		var cam: Camera3D = scene.get_node("LiveFeeds/" + pair[0] + "/Camera3D")
		var dot: float = (-cam.global_basis.z.normalized()).dot(pair[1])
		# 左右炮的实际初始前向约 78° 朝舷外；不能只沾一点侧向、主要朝前。
		var threshold := 0.94 if pair[0] in ["FeedPort", "FeedStarboard"] else 0.98
		var ok: bool = dot > threshold
		print(pair[0], " outward_dot=", dot, " ok=", ok)
		if not ok:
			failures += 1
	print("OUTWARD_DIRECTION_FAILURES=", failures)
	scene.queue_free()
	quit(failures)
