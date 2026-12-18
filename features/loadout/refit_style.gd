extends RefCounted
## Workshop visual vocabulary. Status (left edge/icon) is independent of keyboard focus (outline).
var icons:Dictionary={}
var boxes:Dictionary={}
func _init() -> void:
	var paths:={"installed":"M3 9l4 4L15 5","locked":"M5 8V6a4 4 0 0 1 8 0v2M4 8h10v8H4z","ready":"M3 9h11m-5-5 5 5-5 5","selected":"M3 3v12l10-6z"}
	for key in paths:
		var img:=Image.new();img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18"><path d="'+paths[key]+'" fill="none" stroke="white" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/></svg>');icons[key]=ImageTexture.create_from_image(img)
	for spec in [["installed","183731","76d5af"],["locked","182229","43535d"],["ready","243640","7096a5"],["selected","263d48","aad6e6"],["hover","344e59","c9e3e5"]]:
		var s:=StyleBoxFlat.new();s.bg_color=Color(spec[1]);s.border_color=Color(spec[2]);s.border_width_left=3;s.set_corner_radius_all(4);s.content_margin_left=12;s.content_margin_right=10;s.content_margin_top=6;s.content_margin_bottom=6;boxes[spec[0]]=s
	var focus:=StyleBoxFlat.new();focus.draw_center=false;focus.set_border_width_all(2);focus.border_color=Color("f6ca80");focus.set_corner_radius_all(4);boxes.focus=focus

func mark(b:Button, state:String, caption:String, selectable:bool, show_icon:=true) -> void:
	b.text=caption;b.icon=icons[state] if show_icon else null;b.disabled=not selectable
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.add_theme_constant_override("h_separation",9)
	var ink:=Color("aebbc3") if state=="locked" else (Color("b4f1cf") if state=="installed" else Color("e7f0f2"))
	b.add_theme_color_override("font_disabled_color",ink);b.add_theme_color_override("icon_disabled_color",ink);b.add_theme_color_override("font_color",ink)
	for style in ["normal","disabled","pressed"]:b.add_theme_stylebox_override(style,boxes[state])
	b.add_theme_stylebox_override("hover",boxes.hover);b.add_theme_stylebox_override("focus",boxes.focus)
