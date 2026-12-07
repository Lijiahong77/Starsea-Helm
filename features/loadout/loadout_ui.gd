extends Control
## Presentation only; owner validates and commits requests, then calls set_loadout.
signal equip_requested(sector: String, index: int, model_id: String)
signal main_equip_requested(id: String)
signal closed
const IDS = ["point_defense", "rapid", "heavy", "spread", "anti_air", "area", "interference"]
const NAMES = ["点防", "速射", "重炮（试验）", "散射（试验）", "防空导弹（试验）", "范围（试验）", "干扰炮（试验）"]
const SECTOR_NAMES = {"port": "左舷", "starboard": "右舷", "dorsal": "顶部"}
var selected_sector := "port"
var selected_index := 0
var loadout := {"port": ["", ""], "starboard": ["", ""], "dorsal": ["", ""]}
var slot_buttons := {}
var gate_reason: Callable
var selection: Label
var preview_text: Callable
var comparison := Label.new()
var _candidate := ""
var main_options: Dictionary = {}
var current_main: String = "standard"
var main_buttons := {}

static func display_name(id: String) -> String:
	if id.is_empty():
		return "空"
	var index: int = IDS.find(id)
	return NAMES[index] if index >= 0 else id

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.025, 0.04, 0.065, 0.96)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	center.add_child(column)
	var title := Label.new()
	title.text = "炮位装配（白盒试验） · 待定型号仅展示"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	if not main_options.is_empty():
		var header := Label.new()
		header.text = "舰首固定主炮位 · 选择一型装配"
		column.add_child(header)
		var main_row := HBoxContainer.new()
		column.add_child(main_row)
		for id: String in main_options:
			var b := Button.new()
			b.name = "Main_" + id
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(main_equip_requested.emit.bind(id))
			main_row.add_child(b)
			main_buttons[id] = b
		var sub_header := Label.new()
		sub_header.text = "副炮 · 先选炮位，再选型号或卸下"
		column.add_child(sub_header)
	for sector in ["port", "starboard", "dorsal"]:
		var row := HBoxContainer.new()
		column.add_child(row)
		slot_buttons[sector] = []
		for i in range(2):
			var b := Button.new()
			b.name = "Slot_%s_%d" % [sector, i]
			b.custom_minimum_size = Vector2(230, 40)
			b.pressed.connect(_select.bind(sector, i))
			row.add_child(b)
			slot_buttons[sector].append(b)
	selection = Label.new()
	column.add_child(selection)
	column.add_child(comparison)
	comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comparison.custom_minimum_size = Vector2(620, 74)
	comparison.visible = preview_text.is_valid()
	var grid := GridContainer.new()
	grid.columns = 4
	column.add_child(grid)
	for i in range(IDS.size()):
		var b := Button.new()
		b.name = "Model_" + IDS[i]
		b.text = NAMES[i]
		b.custom_minimum_size = Vector2(150, 44)
		b.pressed.connect(_request.bind(IDS[i]))
		b.mouse_entered.connect(_preview.bind(IDS[i]))
		b.focus_entered.connect(_preview.bind(IDS[i]))
		grid.add_child(b)
	var remove := Button.new()
	remove.name = "Remove"
	remove.text = "卸下"
	remove.pressed.connect(_request.bind(""))
	column.add_child(remove)
	var close := Button.new()
	close.name = "Back"
	close.text = "返回"
	close.pressed.connect(close_refit)
	column.add_child(close)
	_refresh()
	hide()

func open_refit(current: Dictionary) -> void:
	_candidate = ""
	if gate_reason.is_valid() and not str(gate_reason.call(selected_sector, selected_index, "")).is_empty():
		selected_index = 0
	set_loadout(current)
	show()
	slot_buttons[selected_sector][selected_index].grab_focus()

func close_refit() -> void:
	if visible:
		hide()
		closed.emit()

func set_loadout(current: Dictionary) -> void:
	loadout = current.duplicate(true)
	if is_node_ready():
		_refresh()

func _select(sector: String, index: int) -> void:
	_candidate = ""
	selected_sector = sector
	selected_index = index
	_refresh()

func _request(model_id: String) -> void:
	equip_requested.emit(selected_sector, selected_index, model_id)

func _preview(id: String) -> void:
	_candidate = id
	if preview_text.is_valid(): comparison.text = preview_text.call(selected_sector, selected_index, id)

func _refresh() -> void:
	for id: String in main_buttons:
		var gate := str(gate_reason.call("main", 0, id))
		var label := str(main_options[id].display_name)
		main_buttons[id].disabled = not gate.is_empty() or current_main == id
		main_buttons[id].text = label + (" · 已装" if current_main == id else ("\n" + gate if not gate.is_empty() else ""))
	for sector in slot_buttons:
		for i in range(2):
			var id: String = loadout[sector][i]
			var label := display_name(id)
			if gate_reason.is_valid():
				var gate := str(gate_reason.call(sector, i, ""))
				slot_buttons[sector][i].disabled = not gate.is_empty()
				if not gate.is_empty(): label = gate
			slot_buttons[sector][i].text = "%s %s %d号: %s" % ["▶" if sector == selected_sector and i == selected_index else "", SECTOR_NAMES[sector], i + 1, label]
	if gate_reason.is_valid():
		for i in range(IDS.size()):
			var button := find_child("Model_" + IDS[i], true, false) as Button
			var gate := str(gate_reason.call(selected_sector, selected_index, IDS[i]))
			button.disabled = not gate.is_empty()
			button.text = NAMES[i] if gate.is_empty() else "%s\n%s" % [NAMES[i], gate]
	selection.text = "选中 %s %d号 · Tab/Enter 或鼠标" % [SECTOR_NAMES[selected_sector], selected_index + 1]
	_preview(_candidate)
