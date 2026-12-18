extends SceneTree
## 验证 features 目录里带 UID 的脚本映射。
var count := 0
var failures := 0
func _initialize() -> void:
 _check("res://features")
 print("FEATURE_UID_COUNT=", count, " FAILURES=", failures)
 quit(failures)
func _check(folder: String) -> void:
 var directory := DirAccess.open(folder)
 if directory == null:
  failures += 1
  return
 directory.list_dir_begin()
 var name := directory.get_next()
 while not name.is_empty():
  var path := folder.path_join(name)
  if directory.current_is_dir():
   _check(path)
  elif name.ends_with(".gd.uid"):
   var script := path.trim_suffix(".uid")
   var id := ResourceUID.text_to_id(FileAccess.get_file_as_string(path).strip_edges())
   if not ResourceUID.has_id(id) or ResourceUID.get_id_path(id) != script:
    print("FAIL UID ", script)
    failures += 1
   count += 1
  name = directory.get_next()
 directory.list_dir_end()
