extends PanelContainer
## Non-interactive log at the foot of the bridge; B opens the existing fitting screen.
var title: Label
var technician: Label
var damage: Label
var reward: Label
var warning: Label
var refit_note: Label
var action: Label
var checkpoint_status: Label
const SEA := Color("9bdacf")
const PAPER := Color("eaf4ef")
const AMBER := Color("e9c589")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 24; offset_right = -24; offset_bottom = -18
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("10242ef2")
	skin.border_color = Color("70adab"); skin.border_width_top = 2
	skin.content_margin_left = 20; skin.content_margin_right = 20
	skin.content_margin_top = 10; skin.content_margin_bottom = 10
	add_theme_stylebox_override("panel", skin)
	var col := VBoxContainer.new()
	add_child(col)
	title = label(col, 16, SEA)
	technician = label(col, 22, PAPER)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	col.add_child(columns)
	var left := VBoxContainer.new(); var right := VBoxContainer.new()
	for block in [left, right]:
		columns.add_child(block)
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(left, 15, SEA).text = "01  /  到站时的炮况"
	damage = label(left, 17, PAPER)
	label(right, 15, SEA).text = "02  /  到站时获得的奖励"
	reward = label(right, 17, PAPER)
	label(right, 15, SEA).text = "03  /  下段预警"
	warning = label(right, 17, PAPER)
	refit_note = label(left, 16, SEA)
	refit_note.hide()
	checkpoint_status = label(col, 15, SEA)
	checkpoint_status.hide()
	action = label(col, 17, AMBER)
	action.text = "B  打开装配台　　　空格  保持当前装配并出发"
	hide()

func label(parent: Container, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

## The number keeps callsigns distinct when the open-ended route reuses the name bank.
const CALLSIGNS := ["引潮", "铜铃", "折帆", "北斗", "白礁", "长夜", "浮标", "归雁", "鲸背", "银浦", "风眼", "月弦"]

static func station_name(stop: int) -> String:
	return "维修站「%s-%02d」" % [CALLSIGNS[posmod(stop - 1, CALLSIGNS.size())], stop]

func present(stop: int, line: String, log_: String, receipt: String, forecast: String) -> void:
	title.text = station_name(stop) + "   /   靠泊确认"
	technician.text = "驻站技师　「%s」" % line
	damage.text = log_
	reward.text = receipt if not receipt.is_empty() else "本段无新增奖励。"
	warning.text = forecast
	show()

func checkpoint_feedback(message: String, success: bool) -> void:
	checkpoint_status.text = message
	checkpoint_status.modulate = Color.WHITE if success else Color("ffb38a")
	checkpoint_status.show()
	action.text = "B  打开装配台　　　空格  保持当前装配并出发　　　F8  保存并退出"

func show_refit_note(note: String) -> void:
	refit_note.visible = not note.is_empty()
	refit_note.text = "上站改装回执\n" + note if refit_note.visible else ""
