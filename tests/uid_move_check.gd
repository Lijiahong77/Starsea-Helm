extends SceneTree
## 检查整理后的脚本 UID 是否指向当前路径。
func _initialize() -> void:
 var files := ["scripts/loadout/refit_trial.gd", "scripts/combat/trial_auto_turrets.gd", "scripts/whitebox/trial_contact.gd", "scripts/combat/trial_enemy_projectile.gd", "scripts/enemies/trial_interceptor_flight.gd", "scripts/combat/trial_projectile.gd", "scripts/whitebox/whitebox_view.gd"]
 var failures := 0
 for f in files:
  var path: String = "res://" + f
  var text := FileAccess.get_file_as_string(path + ".uid").strip_edges()
  var id := ResourceUID.text_to_id(text)
  var mapped := ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else ""
  var valid: bool = id != ResourceUID.INVALID_ID and mapped == path and ResourceLoader.exists(path)
  print("PASS " if valid else "FAIL ", path, " -> ", mapped)
  if not valid: failures += 1
 print("UID_MOVE_FAILURES=", failures)
 quit(failures)
