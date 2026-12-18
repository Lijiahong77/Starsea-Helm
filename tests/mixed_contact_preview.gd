extends SceneTree

const LOGBOOK := preload("res://features/voyage/station_log.gd")
const TACTICS := preload("res://features/gameplay/tactical_waves.gd")
var failures := 0

func check(ok: bool, label_: String) -> void:
	print(("PASS " if ok else "FAIL ") + label_)
	if not ok: failures += 1

func _initialize() -> void:
	var recipes: Dictionary = TACTICS.new().data.recipes
	var cases := {
		"crossfire": ["左舷发现拦截机", "右舷"],
		"high_cover": ["前方发现重甲机", "上方"],
		"support_screen": ["左舷发现无人机母机", "右舷"],
		"side_jammer": ["右舷发现干扰机", "左舷"],
	}
	for id in cases:
		var recipe: Dictionary = recipes[id].duplicate(true)
		var wave := {"tactical": {"recipe": recipe}, "interceptor": 3}
		for group in recipe.groups: wave[group.kind] = int(wave.get(group.kind, 0)) + int(group.count)
		var text := LOGBOOK.forecast(wave)
		print("FORECAST ", id, " ", text)
		check(text.contains(cases[id][0]) and not text.contains(cases[id][1]) and not text.contains(recipe.name), id + " identifies one initial contact only")
		for group in recipe.groups:
			group.target = "main"
			group.target_policy = "initial"
		check(LOGBOOK.forecast(wave) == text, id + " forecast independent of target and policy")
	var unknown := {"kind":"extension", "direction":"port"}
	var wave := {"bomber":1, "tactical":{"recipe":{"groups":[unknown]}}}
	check(not LOGBOOK.forecast(wave).contains("左舷"), "never borrow the base roster's bomber for an unknown group")
	wave.tactical.recipe.groups.append({"kind":"jammer", "direction":"starboard"})
	wave.jammer = 1
	check(LOGBOOK.forecast(wave).contains("右舷发现干扰机"), "skip unknown group in favor of first identified contact")
	check(LOGBOOK.forecast({"interceptor":3, "tactical":{"legacy":true}}) == "识别到拦截机。未确认额外来袭方位。", "legacy wave keeps its unknown direction")
	print("MIXED_CONTACT failures=", failures)
	quit(failures)
