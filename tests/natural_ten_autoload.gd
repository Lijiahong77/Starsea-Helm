extends Node
## Installed by run_natural_ten.py in the copy only. No direct combat control or damage calls.
var game: Node
var wave := 0
var deaths := 0
var shots := {}
var hits := {}
var clears: Array[int] = []
var composition := {}
var initial_hp := {}
var initial_count := 0
var baseline := OS.get_environment("TEN_BASELINE") == "1"
var frame := 0
var main_before := ""
var special := {}
const SUB_GATES := {"gatling":2,"heavy":4,"interference":6,"area":7,"anti_air":9}
const SLOT_GATES := {"port2":2,"starboard2":3,"dorsal2":4}
const RECEIPTS := {1:["装填 I"],2:["速射","左舷"],3:["弹速","右舷"],4:["重炮","顶部"],5:["裂星"],6:["干扰"],7:["范围"],8:["装填 II"],9:["防空"],10:["聚束"]}

func check_gates(n: int) -> bool:
    for id in SUB_GATES:
        if game.progression.is_variant_unlocked(id) != (n >= int(SUB_GATES[id])): return fail("unexpected sub gate: " + id)
    for id in SLOT_GATES:
        if game.progression.is_slot_unlocked(id) != (n >= int(SLOT_GATES[id])): return fail("unexpected slot gate: " + id)
    if not baseline:
        if not game.progression.has_method("is_main_variant_unlocked"): return fail("no main variant integration yet")
        if game.progression.is_main_variant_unlocked("starburst") != (n >= 5) or game.progression.is_main_variant_unlocked("beam") != (n >= 10): return fail("unexpected main gate")
    if n > 0 and not (baseline and n in [5,10]):
        for text in RECEIPTS[n]:
            if not game._wave_reward_summary.contains(text) or not game.voyage_panel.reward.is_visible_in_tree() or not game.voyage_panel.reward.text.contains(text): return fail("missing HUD receipt: " + text)
    return true

func _ready() -> void:
    if not Engine.is_editor_hint(): run.call_deferred()

func log_event(kind: String, data: Dictionary) -> void:
    print("TEN ", JSON.stringify({"event": kind, "wave": wave, "data": data}))

func fail(why: String) -> bool:
    log_event("failure", {"reason": why})
    get_tree().quit(1)
    return false

func key(code: Key) -> void:
    for pressed in [true, false]:
        var e := InputEventKey.new()
        e.keycode = code
        e.pressed = pressed
        get_viewport().push_input(e, true)

func click_button(b: Button) -> bool:
    if b == null or not b.is_visible_in_tree() or b.disabled: return fail("missing, invisible or locked refit button: " + str(b))
    var pos := b.get_global_rect().get_center()
    for pressed in [true, false]:
        var e := InputEventMouseButton.new()
        e.button_index = MOUSE_BUTTON_LEFT
        e.position = pos
        e.global_position = pos
        e.pressed = pressed
        get_viewport().push_input(e, true)
    return true

func variant() -> String:
    return str(game.progression.main_variant) if "main_variant" in game.progression else "not-integrated"

func equip_sub(sector: String, idx: int, model: String) -> bool:
    if not click_button(game._refit.find_child("Slot_%s_%d" % [sector, idx], true, false)): return false
    if not click_button(game._refit.find_child("Model_" + model, true, false)): return false
    if game.loadout[sector][idx] != model: return fail("refit did not install " + model)
    return true

func equip_main(id: String) -> bool:
    var before := variant()
    if not click_button(game._refit.find_child("Main_" + id, true, false)): return false
    log_event("main_change", {"from":before,"to":variant()})
    return variant() == id or fail("main refit did not equip " + id)

func refit() -> bool:
    if wave not in [2,3,4,5,6,7,9,10]: return true
    key(KEY_B)
    for i in range(3): await get_tree().process_frame
    if not game._refit.visible: return fail("B did not open refit")
    match wave:
        2: if not equip_sub("port", 1, "rapid"): return false
        3: if not equip_sub("starboard", 1, "rapid"): return false
        4: if not equip_sub("dorsal", 1, "heavy"): return false
        6: if not equip_sub("port", 1, "interference"): return false
        7: if not equip_sub("starboard", 1, "area"): return false
        9: if not equip_sub("port", 1, "anti_air"): return false
        5, 10:
            if not baseline:
                if not equip_main("starburst" if wave == 5 else "beam"): return false
    key(KEY_ESCAPE)
    if game._refit.visible: return fail("Esc did not close refit")
    log_event("refit", {"sub":game.loadout, "main":variant()})
    return true

func on_enemy(enemy: Node) -> void:
    if enemy.has_signal("damaged"): enemy.damaged.connect(on_hit)

func on_hit(_hp: float, dead: bool, source: String) -> void:
    hits[source] = int(hits.get(source, 0)) + 1
    if dead: deaths += 1

func on_shot(shot: Node) -> void:
    if shot.name == &"MainBeam": special["beam_nodes"] = int(special.get("beam_nodes",0)) + 1
    if "auto_source" in shot and shot.auto_source == "main" and shot.explosion_radius > 0:
        special["area_rounds"] = int(special.get("area_rounds",0)) + 1
    if "auto_source" in shot:
        var source := str(shot.auto_source)
        shots[source] = int(shots.get(source, 0)) + 1

func record() -> void:
    var survivors := []
    for enemy in game.get_node("Interceptors").get_children():
        if "hp" in enemy and enemy.hp > 0: survivors.append({"id":str(enemy.name), "hp":enemy.hp})
    log_event("result", {"state":game._battle_state,"ticks":frame,"initial":initial_count,"spawned_including_drones":game._enemy_total,"kills_observed":deaths,"kills_game":game._destroyed_count,"hp_start":initial_hp,"hp_end":game._turret_health,"receipt":game._wave_reward_summary,"main":variant(),"standard_manual_interval_after":game._standard_gun_interval(true),"standard_speed_multiplier_after":game._standard_speed_multiplier(),"special_main":special,"shots":shots,"body_hits":hits,"survivors_still_in_tree":survivors,"cleared_total":game.progression.cleared_total})

func run() -> void:
    for i in range(5): await get_tree().process_frame
    game = get_tree().current_scene
    if not is_instance_valid(game) or game.scene_file_path != ProjectSettings.get_setting("application/run/main_scene") or not game.has_signal("playable_wave_started"):
        fail("default scene missing or wrong"); return
    if game._battle_state != "preparing" or game.progression.cleared_total != 0 or not game._alive.is_empty():
        fail("not fresh"); return
    if not check_gates(0): return
    game.tactical.begin_run(int(OS.get_environment("TEN_SEED"))) # Controls only legal weighted recipe draws.
    log_event("entry", {"scene":game.scene_file_path, "seed":str(game.tactical.run_seed),"baseline":baseline,"policy":"Space / B / GUI / Esc; game automatic fire only; no test aim", "starting_hp":game._turret_health})
    game.playable_wave_cleared.connect(func(index: int): clears.append(index))
    game.playable_wave_started.connect(func(_i: int, c: Dictionary): composition = c.duplicate(true))
    game.get_node("TrialProjectiles").child_entered_tree.connect(on_shot)
    game.get_node("Interceptors").child_entered_tree.connect(on_enemy)
    for n in range(1,12):
        wave = n
        hits.clear(); shots.clear(); special.clear(); deaths = 0; frame = 0
        main_before = variant()
        key(KEY_SPACE)
        if game._battle_state != "active" or game.progression.wave_index != wave or game._alive.is_empty():
            fail("Space did not start wave"); return
        initial_count = game._alive.size()
        initial_hp = game._turret_health.duplicate()
        log_event("start", {"main":variant(),"loadout":game.loadout,"recipe":composition.tactical.get("id","legacy"),"initial":initial_count})
        while game._battle_state == "active" and frame < 14400:
            await get_tree().physics_frame
            frame += 1
            if n == 11 and frame >= 600: break
        record()
        if n == 11:
            if baseline:
                print("TEN_BASELINE_COMPLETE (no beam verified)"); get_tree().quit(); return
            if variant() != "beam" or int(special.get("beam_nodes",0)) < 1 or int(shots.get("main",0)) != 0 or int(hits.get("main",0)) < 2:
                fail("wave 11 beam not observed damaging a live enemy"); return
            print("TEN_BEAM_PASS"); get_tree().quit(); return
        if game._battle_state != "preparing" or game.progression.crisis_cleared != n or clears.count(n) != 1 or game._alive.size() or deaths != game._enemy_total or deaths != game._destroyed_count:
            fail("non-clear, timed out, or death/credit mismatch"); return
        for dock_tick in 900:
            if game.voyage_phase == "docked": break
            await get_tree().physics_frame
        if game.voyage_phase != "docked" or game._wave_active():
            fail("automatic docking did not leave the ship waiting"); return
        if not check_gates(n): return
        if n == 6 and not baseline and (special.get("area_rounds",0) == 0 or hits.get("main",0) == 0):
            fail("wave 6 starburst round/hit missing"); return
        if main_before != variant():
            fail("reward auto-equipped a different main"); return
        if not await refit(): return
