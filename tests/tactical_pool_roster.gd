extends SceneTree
## Inspect actual configured selection over a normal progression window.
func _initialize() -> void:
 var tactical = load("res://features/gameplay/tactical_waves.gd").new()
 var factory = load("res://features/gameplay/factory.gd").new()
 tactical.begin_run(123)
 var seen := {}
 for wave in range(8, 36):
  var context := {"cleared_total": wave - 1, "enemy_first_wave": {"interceptor": 1, "bomber": 4, "armored": 5, "jammer": 6, "drone_carrier": 7}}
  var selected: Dictionary = tactical.resolve(wave, factory, "", context)
  if selected.is_empty() or selected.get("legacy", true):
   print("FAIL selection at wave ", wave, " ", tactical.error)
   factory.free()
   quit(1)
   return
  var id: String = selected.id
  seen[id] = int(seen.get(id, 0)) + 1
  tactical.commit_selection(selected)
 print("TACTICAL_ROSTER=", seen)
 var missing := []
 for item in tactical.data.phases[0].pool:
  if not seen.has(item.id): missing.append(item.id)
 print("TACTICAL_UNSEEN=", missing)
 factory.free()
 quit(0 if missing.is_empty() else 1)
