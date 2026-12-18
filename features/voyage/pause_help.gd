extends CanvasLayer
## Only this layer keeps processing while the voyage tree is paused. It owns no combat state.
signal opened
signal space_changed(down: bool)
var audio: Node
var _owns_pause := false
var _p_down := false
var _mix := Label.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	var veil := ColorRect.new()
	veil.color = Color(0.018, 0.04, 0.055, 0.94)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	center.add_child(list)
	_line(list, "货运航程  /  舰桥值班手册", 17, Color("9bd4cf"))
	_line(list, "已暂停", 38, Color.WHITE)
	_line(list, "观察　　1 舰桥　2 左舷　3 右舷　4 顶部　5 舰尾（仅观察）", 20, Color.WHITE)
	_line(list, "接管　　右键接管／交还　·　Q / E 切换同侧炮位", 20, Color.WHITE)
	_line(list, "开火　　左键单击发射；聚束主炮按住照射，松开即停", 20, Color.WHITE)
	_line(list, "舰桥　　中键切换光标，点击监控屏选择视角", 20, Color.WHITE)
	_line(list, "靠站　　空格只跳过当前过场；停妥后，B 改装或空格出发", 20, Color.WHITE)
	_line(list, "改装　　Esc 返回；不会自动出发", 20, Color.WHITE)
	list.add_child(_mix)
	_mix.add_theme_font_size_override("font_size", 20)
	_line(list, "P　继续航程", 25, Color("9bd4cf"))
	hide()

func _line(parent: Control, words: String, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = tint
	parent.add_child(label)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_P and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		get_viewport().set_input_as_handled()
		if not event.pressed:
			_p_down = false
		elif not event.echo and not _p_down:
			_p_down = true
			if _owns_pause:
				_owns_pause = false
				hide()
				get_tree().paused = false
			elif not get_tree().paused:
				opened.emit()
				_owns_pause = true
				_mix.text = "声音　　" + audio.caption.text
				show()
				get_tree().paused = true
		return
	if not _owns_pause: return
	# Observe both Space edges even though normal gameplay input is suspended.
	if event is InputEventKey and event.keycode == KEY_SPACE: space_changed.emit(event.pressed)
	if audio.handle_key(event): _mix.text = "声音　　" + audio.caption.text
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _p_down = false

func _exit_tree() -> void:
	if _owns_pause: get_tree().paused = false
