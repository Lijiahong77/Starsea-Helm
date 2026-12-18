extends SceneTree
var failures := 0
func _initialize(): run.call_deferred()
func run():
	var game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(game)
	game.trial_auto_enabled = false
	game._start_trial_battle()
	for kind in ["interceptor","bomber","armored","drone_carrier","jammer"]:
		var enemy = game.enemy_factory.spawn_enemy(kind,Vector3(0,15,-65),game.get_node("Interceptors"))
		var model=enemy.visual.get_node_or_null("ArtV01")
		if model==null or model.scene_file_path!="res://art_v01/combat/enemy_"+kind+".glb":
			print("FAIL playable factory missing v01 ",kind); failures+=1
	game.free()
	print("ENEMY V01 failures=",failures)
	quit(failures)
