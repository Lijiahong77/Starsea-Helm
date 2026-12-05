extends Control
## Presentation only; owner validates and commits requests, then calls set_loadout.
signal equip_requested(sector: String, index: int, model_id: String)
signal closed
const IDS = ["point_defense", "rapid", "heavy", "spread", "anti_air", "area", "interference"]
const NAMES = ["点防", "速射", "重炮（试验）", "散射（试验）", "防空导弹（试验）", "范围（试验）", "干扰炮（试验）"]
const SECTOR_NAMES = {"port": "左舷", "starboard": "右舷", "dorsal": "顶部"}
var selected_sector := "port"
var selected_index := 0
var loadout := {"port": ["", ""], "starboard": ["", ""], "dorsal": ["", ""]}
var slot_buttons := {}
var selection: Label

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
	var grid := GridContainer.new()
	grid.columns = 4
	column.add_child(grid)
	for i in range(IDS.size()):
		var b := Button.new()
		b.name = "Model_" + IDS[i]
		b.text = NAMES[i]
		b.custom_minimum_size = Vector2(150, 44)
		b.pressed.connect(_request.bind(IDS[i]))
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
	selected_sector = sector
	selected_index = index
	_refresh()

func _request(model_id: String) -> void:
	equip_requested.emit(selected_sector, selected_index, model_id)

func _refresh() -> void:
	for sector in slot_buttons:
		for i in range(2):
			var id: String = loadout[sector][i]
			var label := display_name(id)
			slot_buttons[sector][i].text = "%s %s %d号: %s" % ["▶" if sector == selected_sector and i == selected_index else "", SECTOR_NAMES[sector], i + 1, label]
	selection.text = "选中 %s %d号 · Tab/Enter 或鼠标" % [SECTOR_NAMES[selected_sector], selected_index + 1]
