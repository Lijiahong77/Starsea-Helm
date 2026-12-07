extends Node
## The form survives between runs. The entire combat instance does not.
const ARENA = preload("res://features/test_bench/arena.tscn")
const DATA = preload("res://features/gameplay/progression_adapter.gd")
const GAME = preload("res://features/gameplay/playable.gd")
var menu := ColorRect.new()
var grid := GridContainer.new()
var fields := {}
var info := Label.new()
var strip := Label.new()
var arena
var last := {}
var exhibit

func _ready() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)
	overlay.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.color = Color("10202d")
	var center := CenterContainer.new()
	menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 520
	box.add_theme_constant_override("separation", 9)
	center.add_child(box)
	var title := Label.new()
	title.text = "舰桥测试台"
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)
	info.text = "直接搭建一次交战。所有选项只在测试台有效。"
	box.add_child(info)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	box.add_child(grid)
	var data = DATA.new()
	var weapons := {}
	for id in data.main_variants: weapons[id] = "舰首　" + str(data.main_variants[id].display_name)
	for id in GAME.REFIT_VARIANTS:
		var cfg: Dictionary = data.variant_info(GAME.REFIT_VARIANTS[id])
		if not cfg.is_empty(): weapons[id] = "左舷 1 号　" + str(cfg.display_name) + (" · 仅测试" if int(cfg.unlock_at_crisis) < 0 else "")
	var waves := {0:"自选靶场 · 仅选中炮位可射击"}
	waves.merge(preload("res://features/test_bench/arena.gd").COUNTER_CASES)
	for n in range(1, 12): waves[n] = "第 %d 波 · 实际敌群" % n
	choice("wave", "交战场景", waves)
	choice("weapon", "测试武器", weapons)
	choice("growth", "标准炮成长", {0:"基础", 1:"装填 I", 3:"装填 I + 弹速 I", 8:"装填 II + 弹速 I"})
	choice("enemy", "靶场目标", {"armored":"重甲机（有盾）", "interceptor":"拦截机", "bomber":"轰炸机", "jammer":"干扰机", "drone_carrier":"无人机母机"})
	choice("count", "目标数量", {1:"单机", 3:"三机编组", 5:"五机编组"})
	choice("distance", "初始距离", {40:"40 米", 65:"65 米", 100:"100 米"})
	choice("stationary", "靶场行为", {true:"静止 · 不移动、不还击", false:"活动 · 使用原有 AI"})
	choice("auto_fire", "火力模式", {false:"手动接管 · 关闭自动火力", true:"自动交战 · 旁观"})
	fields.wave.item_selected.connect(func(_i): sync_fields())
	fields.weapon.item_selected.connect(func(_i): sync_fields())
	sync_fields()
	var go := Button.new()
	go.name = "StartTrial"
	go.text = "按当前配置开始测试"
	box.add_child(go)
	go.pressed.connect(start_from_form)
	# These are art IDs, not newly unlocked weapon configurations.
	var samples := HBoxContainer.new()
	box.add_child(samples)
	for item in [["anti_armor", "反甲炮"], ["lance", "长枪炮"]]:
		var button := Button.new()
		button.name = "Inspect_" + str(item[0])
		button.text = "检视%s外观（不实射）" % item[1]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		samples.add_child(button)
		button.pressed.connect(inspect_art.bind(item[0], item[1]))
	var back := Button.new()
	back.text = "离开测试台，回到普通新局"
	box.add_child(back)
	back.pressed.connect(func(): get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")))
	overlay.add_child(strip)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	strip.offset_left = -500
	strip.offset_right = 500
	strip.offset_top = -62
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_theme_constant_override("outline_size", 5)
	strip.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func choice(id: String, caption: String, values: Dictionary) -> void:
	var label := Label.new()
	label.text = caption
	grid.add_child(label)
	var list := OptionButton.new()
	list.name = id
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(list)
	for value in values:
		list.add_item(values[value])
		list.set_item_metadata(list.item_count - 1, value)
	fields[id] = list

func value(id: String) -> Variant:
	var list: OptionButton = fields[id]
	return list.get_item_metadata(list.selected)

func sync_fields() -> void:
	for id in ["enemy", "count", "distance", "stationary"]: fields[id].disabled = value("wave") != 0
	var preset: bool = int(value("wave")) < 0
	fields.growth.disabled = preset or value("weapon") != "standard"
	fields.weapon.disabled = preset
	fields.auto_fire.disabled = preset
	info.text = "固定残局：配置由预设决定，F3 可从相同条件重试。" if preset else "直接搭建一次交战。所有选项只在测试台有效。"

func start_from_form() -> void:
	var options := {}
	for id in fields: options[id] = value(id)
	last = options
	start()

func discard() -> void:
	if is_instance_valid(exhibit):
		remove_child(exhibit)
		exhibit.queue_free()
		exhibit = null
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
		arena = null

func inspect_art(id: String, caption: String) -> void:
	discard()
	exhibit = preload("res://features/test_bench/art_inspection.gd").new()
	add_child(exhibit)
	if not exhibit.setup(id):
		configure()
		info.text = "该外观未能装入检视座。"
		return
	menu.hide()
	strip.text = "%s · 仅检视外观，不改变航程装配\n← / → 环视　·　F2 或 Esc 返回" % caption
	strip.show()

func start() -> void:
	discard()
	menu.hide()
	arena = ARENA.instantiate()
	add_child(arena)
	if not arena.begin(last):
		configure()
		info.text = "此组合加载失败，请更改配置后重试。"
		return
	strip.show()

func configure() -> void:
	discard()
	strip.hide()
	menu.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta: float) -> void:
	if not is_instance_valid(arena): return
	var status := "存活 %d　击毁 %d" % [arena._alive.size(), arena._destroyed_count]
	if arena.counter_case == -1:
		status += "　左舷实射：1号 %d 发 / 2号 %d 发" % arena.port_shots
	if is_instance_valid(arena.sample) and not arena.sample.is_queued_for_deletion():
		status += "　中间目标：机体 %.0f" % arena.sample.hp
		if "shield_hp" in arena.sample: status += "　护盾 %.0f" % arena.sample.shield_hp
	strip.text = "测试台　|　%s\nF2 换条件　·　F3 原配置重测" % status

func _input(event: InputEvent) -> void:
	if is_instance_valid(exhibit):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F2, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			configure.call_deferred()
		return
	if not is_instance_valid(arena) or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode in [KEY_F2, KEY_F3]:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_F2: configure.call_deferred()
		else: start.call_deferred()
