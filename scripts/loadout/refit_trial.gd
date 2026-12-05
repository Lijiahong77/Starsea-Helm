extends Control

signal closed
signal loadout_changed(sector: String, index: int, gun_type: String)

const SECTORS := ["port", "starboard", "dorsal"]
const SECTOR_LABELS := {"port": "左舷", "starboard": "右舷", "dorsal": "舰顶"}

var _loadout: Dictionary = {}
var _selected_sector := "port"
var _selected_index := 0
var _slot_buttons: Dictionary = {}
var _selection_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	hide()

func open_refit(loadout: Dictionary) -> void:
	# Never retain arrays owned by the caller.
	_loadout = loadout.duplicate(true)
	_selected_sector = "port"
	_selected_index = 0
	_refresh()
	show()
	_slot_buttons["port"][0].grab_focus()

func close_refit() -> void:
	if not visible:
		return
	hide()
	closed.emit()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.025, 0.04, 0.065, 0.96)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(620, 0)
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	var title := Label.new()
	title.text = "战前炮位改装（试玩）"
	title.add_theme_font_size_override("font_size", 30)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "选择炮位安装或卸下；返回后按空格开战。也可用 Tab 和 Enter。"
	hint.add_theme_font_size_override("font_size", 18)
	column.add_child(hint)
	for sector: String in SECTORS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		column.add_child(row)
		var label := Label.new()
		label.text = SECTOR_LABELS[sector]
		label.custom_minimum_size.x = 70
		label.add_theme_font_size_override("font_size", 20)
		row.add_child(label)
		var buttons: Array = []
		for index in range(2):
			var button := Button.new()
			button.name = "Slot_%s_%d" % [sector, index]
			button.custom_minimum_size = Vector2(220, 44)
			button.add_theme_font_size_override("font_size", 20)
			button.pressed.connect(_select_slot.bind(sector, index))
			row.add_child(button)
			buttons.append(button)
		_slot_buttons[sector] = buttons
	_selection_label = Label.new()
	_selection_label.add_theme_font_size_override("font_size", 20)
	column.add_child(_selection_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	_add_action(actions, "InstallRapid", "安装速射炮", _install.bind("速射炮"))
	_add_action(actions, "InstallHeavy", "安装重炮", _install.bind("重炮"))
	_add_action(actions, "RemoveGun", "卸下", _install.bind(""))
	_add_action(column, "Back", "返回", close_refit)

func _add_action(parent: Container, node_name: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(150, 44)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	parent.add_child(button)

func _select_slot(sector: String, index: int) -> void:
	_selected_sector = sector
	_selected_index = index
	_refresh()

func _install(gun_type: String) -> void:
	_loadout[_selected_sector][_selected_index] = gun_type
	_refresh()
	loadout_changed.emit(_selected_sector, _selected_index, gun_type)

func _refresh() -> void:
	for sector: String in SECTORS:
		for index in range(2):
			var gun: String = _loadout[sector][index]
			var selected := sector == _selected_sector and index == _selected_index
			_slot_buttons[sector][index].text = "%s炮位 %d：%s" % ["▶ " if selected else "", index + 1, "未安装" if gun.is_empty() else gun]
	_selection_label.text = "当前选择：%s · 炮位 %d" % [SECTOR_LABELS[_selected_sector], _selected_index + 1]
