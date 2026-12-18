extends PanelContainer
## Only the active observation sector belongs here. The full roster remains at the bridge.
var stats: Label
var contacts: Label
var condition: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left=20; offset_right=360; offset_bottom=-22
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	var skin:=StyleBoxFlat.new();skin.bg_color=Color("101f2be8")
	skin.border_color=Color("87c0ba");skin.border_width_left=3
	skin.content_margin_left=13;skin.content_margin_right=12;skin.content_margin_top=7;skin.content_margin_bottom=8
	add_theme_stylebox_override("panel",skin)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",2);add_child(col)
	stats=_row(col,15,Color("a8d6d1"));contacts=_row(col,20,Color("edf5f4"));condition=_row(col,16,Color("ffcf88"));hide()

func _row(col: Container, font_size:int, color:Color) -> Label:
	var label_:=Label.new();label_.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label_.add_theme_font_size_override("font_size",font_size);label_.add_theme_color_override("font_color",color);col.add_child(label_);return label_

func present(seat:String, bearing:String, contacts_by_side:Dictionary, affected:PackedStringArray) -> void:
	stats.text=seat
	var local:String=contacts_by_side.get(bearing,"")
	contacts.text=bearing+"　"+(local if not local.is_empty() else "未见接触")
	var alert:=""
	if not affected.is_empty():
		alert="受干扰："+affected[0]+(" 等 %d 门"%affected.size() if affected.size()>1 else "")
	else:
		for side in contacts_by_side:
			if side!=bearing and "母机正在开舱" in contacts_by_side[side]:
				alert=side+"　母机正在开舱";break
	condition.text=alert;condition.visible=not alert.is_empty();show()
