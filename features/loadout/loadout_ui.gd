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
var _paint := preload("res://features/loadout/refit_style.gd").new()
var _models := {}
var _remove := Button.new()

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
	title.text = "舰载装配台"
	title.add_theme_font_size_override("font_size", 29)
	column.add_child(title)
	if not main_options.is_empty():
		var header := Label.new()
		header.text = "舰首主炮　/　独立装配"
		header.modulate = Color("a4c9cf")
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
	column.add_child(HSeparator.new())
	var work := HBoxContainer.new(); work.add_theme_constant_override("separation",24);column.add_child(work)
	var slots := VBoxContainer.new(); work.add_child(slots)
	var rack := VBoxContainer.new(); work.add_child(rack)
	var sub_header := Label.new();sub_header.text="01　选择副炮位";sub_header.modulate=Color("a4c9cf");slots.add_child(sub_header)
	for sector in ["port", "starboard", "dorsal"]:
		var row := HBoxContainer.new()
		slots.add_child(row)
		slot_buttons[sector] = []
		for i in range(2):
			var b := Button.new()
			b.name = "Slot_%s_%d" % [sector, i]
			b.custom_minimum_size = Vector2(190, 60)
			b.pressed.connect(_select.bind(sector, i))
			row.add_child(b)
			slot_buttons[sector].append(b)
	selection = Label.new()
	rack.add_child(selection)
	selection.modulate=Color("a4c9cf")
	comparison.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comparison.custom_minimum_size = Vector2(820, 85)
	comparison.visible = preview_text.is_valid()
	var grid := GridContainer.new()
	grid.columns = 3
	rack.add_child(grid)
	for i in range(IDS.size()):
		var b := Button.new()
		b.name = "Model_" + IDS[i]
		b.text = NAMES[i]
		b.custom_minimum_size = Vector2(190, 60)
		b.pressed.connect(_request.bind(IDS[i]))
		b.mouse_entered.connect(_preview.bind(IDS[i]))
		b.focus_entered.connect(_preview.bind(IDS[i]))
		grid.add_child(b)
		_models[IDS[i]]=b
	column.add_child(HSeparator.new())
	column.add_child(comparison)
	var actions:=HBoxContainer.new();column.add_child(actions)
	_remove.name = "Remove"
	_remove.pressed.connect(_request.bind(""))
	actions.add_child(_remove)
	var hint:=Label.new();hint.text="　指向比较 · 点击装配　/　Tab 切换 · Enter 确认";hint.modulate=Color("a4b9be");hint.size_flags_horizontal=SIZE_EXPAND_FILL;actions.add_child(hint)
	var close := Button.new()
	close.name = "Back"
	close.text = "Esc　返回，不出发"
	close.pressed.connect(close_refit)
	actions.add_child(close)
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
		_option(main_buttons[id], label, gate, current_main == id, false)
	for sector in slot_buttons:
		for i in range(2):
			var id: String = loadout[sector][i]
			var label := display_name(id)
			var gate := str(gate_reason.call(sector,i,"")) if gate_reason.is_valid() else ""
			var selected:bool=sector==selected_sector and i==selected_index
			var caption:="%s %d 号%s\n%s" % [SECTOR_NAMES[sector],i+1," · 当前" if selected else "",gate if not gate.is_empty() else ("空槽" if id.is_empty() else label)]
			_paint.mark(slot_buttons[sector][i],"locked" if not gate.is_empty() else ("selected" if selected else "ready"),caption,gate.is_empty(),selected or not gate.is_empty())
	var installed:String=loadout[selected_sector][selected_index]
	for i in IDS.size():
		var id:String=IDS[i];var gate:=str(gate_reason.call(selected_sector,selected_index,id)) if gate_reason.is_valid() else ""
		_option(_models[id],NAMES[i],gate,id==installed,installed.is_empty())
	selection.text = "02　%s %d 号　/　%s" % [SECTOR_NAMES[selected_sector],selected_index + 1,"空槽" if installed.is_empty() else "现装："+display_name(installed)]
	_remove.text="卸下本槽装备";_remove.disabled=installed.is_empty()
	_preview(_candidate)

func _option(button:Button, label:String, gate:String, installed:bool, empty:bool) -> void:
	var state:="installed" if installed else ("locked" if not gate.is_empty() else "ready")
	var status:="已装配" if installed else (gate if not gate.is_empty() else ("可安装" if empty else "可替换"))
	_paint.mark(button,state,label+"\n"+status,not installed and gate.is_empty())
