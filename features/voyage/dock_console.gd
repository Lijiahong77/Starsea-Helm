extends Control
## Dock HUD only. The berth owns the camera/rig; gameplay remains the sole loadout/save owner.
const SLOTS := {"main":"舰首主炮","port_0":"左舷 1 号","port_1":"左舷 2 号","starboard_0":"右舷 1 号","starboard_1":"右舷 2 号","dorsal_0":"顶部 1 号","dorsal_1":"顶部 2 号"}
const IDS := {"point_defense":"点防炮","rapid":"速射炮","heavy":"重炮","area":"范围炮","interference":"干扰炮","anti_air":"防空导弹","spread":"散射炮","":"卸下"}
const INK := Color("132329f5")
const WHITE := Color("e8f0e6")
const PALE := Color("a9c4ba")
const GOLD := Color("ffc784")
const CATALOG=preload("res://features/voyage/art_catalog.gd")
var art_index:=0
var g
var stage
var selected := ""
var candidate := ""
var busy := false
var reduced := false
var dragging := false
var moved := false
var drag_from := Vector2.ZERO
var hover := ""
var screen := Control.new()
var page := "berth"
var header: VBoxContainer
var side: VBoxContainer
var footer: HBoxContainer
var work: PanelContainer
var note: Label
var marker: Label
var sockets := {}
var status: Label
var saved: Label
var main_action: Button
var dialogue_left := 0.0
var save_state := ""
var save_ok := true

func setup(game) -> void:
	g=game; set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter=MOUSE_FILTER_IGNORE
	add_child(screen);screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT);screen.mouse_default_cursor_shape=CURSOR_DRAG
	screen.gui_input.connect(_world_input);screen.mouse_exited.connect(func(): _hover(""))
	var h:=_panel(self); _place(h,0,0,0,0,20,15,425,86);header=_column(h)
	# Unlabelled socket pips reveal where a world click works without seven callouts.
	for key:String in SLOTS:
		var pip:=Label.new();pip.text="◇";pip.add_theme_font_size_override("font_size",16);pip.add_theme_constant_override("outline_size",4);pip.modulate=PALE;pip.mouse_filter=MOUSE_FILTER_IGNORE;add_child(pip);sockets[key]=pip;pip.hide()
	marker=Label.new();marker.add_theme_stylebox_override("normal",_skin(INK,GOLD));marker.modulate=GOLD;marker.mouse_filter=MOUSE_FILTER_IGNORE;add_child(marker);marker.hide()
	work=_panel(self);_place(work,1,0,1,0,-307,18,-18,88);side=_column(work)
	var f:=_panel(self);_place(f,0,1,1,1,18,-78,-18,-15);footer=HBoxContainer.new();footer.add_theme_constant_override("separation",10);f.add_child(footer)
	note=Label.new();note.mouse_filter=MOUSE_FILTER_IGNORE;note.modulate=WHITE;note.add_theme_stylebox_override("normal",_skin(INK,PALE));add_child(note);_place(note,0,1,0,1,19,-126,623,-89);note.hide();hide()

func _skin(bg: Color, edge: Color) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new();box.bg_color=bg;box.border_color=edge;box.border_width_left=2;box.set_corner_radius_all(2);box.content_margin_left=12;box.content_margin_right=12;box.content_margin_top=6;box.content_margin_bottom=6;return box
func _panel(parent:Control)->PanelContainer:
	var n:=PanelContainer.new();n.add_theme_stylebox_override("panel",_skin(INK,Color("51756f")));parent.add_child(n);return n
func _column(parent:Control)->VBoxContainer:
	var n:=VBoxContainer.new();n.add_theme_constant_override("separation",5);parent.add_child(n);return n
func _place(n:Control,al:float,at:float,ar:float,ab:float,l:float,t:float,r:float,b:float):
	n.anchor_left=al;n.anchor_top=at;n.anchor_right=ar;n.anchor_bottom=ab;n.offset_left=l;n.offset_top=t;n.offset_right=r;n.offset_bottom=b
func _clear(n:Node):
	for c in n.get_children():n.remove_child(c);c.queue_free()
func _label(parent:Control,words:String,font:=16,tint:=WHITE)->Label:
	var l:=Label.new();l.mouse_filter=MOUSE_FILTER_IGNORE;l.add_theme_font_size_override("font_size",font);l.modulate=tint;l.text=words;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;parent.add_child(l);return l
func _button(parent:Control,id:String,words:String,cb:Callable,primary:=false)->Button:
	var b:=Button.new();b.name=id;b.text=words;b.custom_minimum_size.y=32;b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",_skin(Color("745837") if primary else Color("213a3d"),GOLD if primary else PALE));b.add_theme_stylebox_override("hover",_skin(Color("355155"),GOLD));b.pressed.connect(cb);parent.add_child(b);return b

func enter():
	if stage==null:
		var script=load("res://features/voyage/dock_stage.gd");if script==null:return
		stage=script.new();stage.name="DockStage";g.add_child(stage);stage.setup(g)
	busy=false;dragging=false;hover="";selected="";page="berth";save_state="";save_ok=true;stage.enter();stage.set_reduced_motion(reduced);show();_redraw()
	note.text=g.voyage_panel.technician.text;note.show();dialogue_left=4.5
func leave():
	if not visible:return
	dragging=false;hover="";marker.hide();note.hide();stage.leave();hide()
func _hover(key:String):
	if hover==key:return
	hover=key
	if stage!=null:stage.set_hover(key)
func _world_input(ev:InputEvent):
	if not visible or busy:return
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
		if ev.pressed: dragging=true;moved=false;drag_from=ev.position
		elif dragging:
			dragging=false
			if not moved:
				var key:String=stage.pick_slot(ev.position)
				if not key.is_empty():select(key)
		screen.accept_event()
	elif ev is InputEventMouseMotion:
		if dragging and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT)==0:dragging=false
		if dragging:
			if ev.position.distance_to(drag_from)>5:moved=true
			if moved:_hover("");stage.orbit_drag(ev.relative)
		else:_hover(stage.pick_slot(ev.position))
func _process(dt:float):
	if not visible or stage==null:return
	if dialogue_left>0:
		dialogue_left-=dt
		if dialogue_left<=0:note.hide()
	for id:String in sockets:
		var pip:Label=sockets[id]
		if page!="rack" or busy or id==hover:pip.hide();continue
		var xy:Vector2=stage.marker_position(id)
		pip.visible=screen.get_rect().has_point(xy) and xy.x<work.position.x-12 and xy.y>90 and xy.y<size.y-95
		if pip.visible:pip.position=xy-Vector2(7,11)
	var key:=hover if not hover.is_empty() else selected
	if key.is_empty() or busy:marker.hide();return
	var at:Vector2=stage.marker_position(key)
	marker.visible=screen.get_rect().has_point(at) and at.x<work.position.x-90 and at.y<size.y-100 and at.y>89
	if marker.visible:marker.text="◇  "+str(SLOTS[key]);marker.position=at+Vector2(8,-24)
func _installed(key:String)->String:
	if key=="main":return str(g.progression.main_variant)
	var a:=key.split("_");return str(g.loadout[a[0]][int(a[1])])
func _name(key:String,id:String)->String:
	if key=="main":return str(g.progression.main_variants[id].display_name)
	return "空槽" if id.is_empty() else str(IDS.get(id,id))
func _gate(key:String,id:String)->String:
	if key=="main":return g._refit_gate("main",0,id)
	var a:=key.split("_");return g._refit_gate(a[0],int(a[1]),id)
func overview():
	if busy:return
	page="berth";selected="";_hover("");stage.focus_slot("");_redraw()
func open_rack():
	if busy:return
	page="rack";selected="";_hover("");stage.focus_slot("");_redraw()
func select(key:String):
	if busy or not SLOTS.has(key):return
	page="fit";selected=key;candidate=_installed(key);_hover("");stage.focus_slot(key);note.hide();_redraw()
func _history():
	page="log";selected="";stage.focus_slot("");_redraw()
func _catalog(index:int):
	page="catalog";selected="";_hover("");note.hide();art_index=posmod(index,CATALOG.IDS.size());stage.exhibit(CATALOG.IDS[art_index]);_redraw()
func _toggle_motion():
	reduced=not reduced;stage.set_reduced_motion(reduced);_redraw()
func save_info(message:String,ok:bool):
	save_state=message;save_ok=ok
	if is_instance_valid(saved):saved.text=message;saved.modulate=PALE if ok else GOLD
func _exit_saved():
	if not busy and g._save_berth():g.get_tree().quit()
func _go():
	if not busy and page=="berth":g._start_trial_battle()
func _tag()->String:
	var list:=PackedStringArray()
	for row in g.last_damage_report.values():
		if row.status in ["lost","damaged"]:list.append(row.name)
	if list.is_empty():return "✓  炮组完好 · 无需维修"
	return "✓  "+list[0]+"已修复" if list.size()==1 else "✓  %d 门炮已修复"%list.size()
func _redraw():
	_clear(header);_clear(side);_clear(footer);saved=null;status=null;main_action=null
	_label(header,"SURFACE SERVICE     /     地表泊位",13,PALE);_label(header,g.voyage_panel.title.text.get_slice("   /",0),23)
	var rail:=VBoxContainer.new();rail.size_flags_horizontal=SIZE_EXPAND_FILL;footer.add_child(rail)
	_label(rail,"图鉴  /  拖动环视 · 不改变装配" if page=="catalog" else "维修台  /  拖动环视  ·  点击炮座",15);saved=_label(rail,save_state,13,PALE if save_ok else GOLD)
	if busy:
		_label(side,"03   /   机械作业",14,PALE);_label(side,str(SLOTS[selected]),25);_label(side,"拆装中   ·   "+_name(selected,candidate));_button(footer,"Skip","跳过演出",func():stage.skip_install());return
	if page=="berth":
		_label(side,"01   /   靠泊确认",14,PALE);_label(side,_tag(),22);_label(side,"下段预警",14,GOLD);_label(side,g.voyage_panel.warning.text,16)
		if not g._wave_reward_summary.is_empty():_label(side,"本段所得",14,PALE);_label(side,g._wave_reward_summary,16)
		_button(side,"WorkLog","查看工单",_history);_button(side,"Motion","恢复自转" if reduced else "停止自转",_toggle_motion)
		_button(side,"Catalog","舰船与装备图鉴",_catalog.bind(0))
		_button(footer,"SaveExit","保存并退出",_exit_saved);_button(footer,"Fit","B  整备炮位",open_rack);_button(footer,"Depart","保持装配并出发   ›",_go,true)
	elif page=="catalog":
		_label(side,"美术图鉴   /   %02d · %02d"%[art_index+1,CATALOG.IDS.size()],14,PALE);_label(side,CATALOG.TITLES[art_index],23)
		_label(side,"出厂舰首炮与双顶炮，仅作外观对照。" if art_index==0 else ("美术样件，不代表已解锁。" if art_index<10 else "敌机识别 · 原始机体外观。"),16)
		_button(side,"ShowShip","货船",_catalog.bind(0));_button(side,"ShowTurrets","火炮",_catalog.bind(1));_button(side,"ShowEnemies","敌机",_catalog.bind(10));_button(footer,"PrevArt","‹ 上一件",_catalog.bind(art_index-1));_button(footer,"NextArt","下一件 ›",_catalog.bind(art_index+1));_button(footer,"Back","Esc  返回本舰",overview,true)
	elif page=="log":
		_label(side,"维修工单   /   到站记录",20);_label(side,g.voyage_panel.damage.text);_label(side,g.voyage_panel.technician.text,15,PALE)
		if g.voyage_panel.refit_note.visible:_label(side,g.voyage_panel.refit_note.text)
		_label(side,"下段预警",14,GOLD);_label(side,g.voyage_panel.warning.text);_button(footer,"Back","Esc  返回全景",overview,true)
	elif page=="rack":
		_label(side,"02   /   炮位索引",14,PALE);_label(side,"选一个安装点",23)
		for key:String in SLOTS:
			var id:=_installed(key);_button(side,"Slot_"+key,str(SLOTS[key])+"    /    "+_name(key,id),select.bind(key))
		_button(footer,"Back","Esc  返回全景",overview)
	else:_fit_controls()
func _fit_controls():
	_label(side,"02   /   原位整备",14,PALE);_label(side,str(SLOTS[selected]),23);_label(side,"现装   "+_name(selected,_installed(selected)),16,PALE)
	var grid:=GridContainer.new();grid.columns=2;side.add_child(grid)
	var options:Array=g.progression.main_variants.keys() if selected=="main" else IDS.keys()
	for v:String in options:
		var b:=_button(grid,"Option_"+(v if v!="" else "empty"),str(g.progression.main_variants[v].display_name) if selected=="main" else str(IDS[v]),_choose.bind(v));b.size_flags_horizontal=SIZE_EXPAND_FILL;b.tooltip_text=_gate(selected,v)
	status=_label(side,"",16);_label(side,"下段预警",13,PALE);_label(side,g.voyage_panel.warning.text,14,PALE)
	_button(footer,"PrevSlot","‹ 上一座",_cycle.bind(-1));_button(footer,"NextSlot","下一座 ›",_cycle.bind(1));_button(footer,"Back","Esc  全景",overview);main_action=_button(footer,"Install","确认装配",_install,true);_choose(candidate)
func _cycle(step:int):
	var keys:=SLOTS.keys();select(keys[posmod(keys.find(selected)+step,keys.size())])
func _choose(id:String):
	if busy:return
	candidate=id;var current:=_installed(selected);var gate:=_gate(selected,id);var words:=""
	if current==id:words="当前装配"
	elif not gate.is_empty():words=gate
	elif id.is_empty():words="卸下后保留空座"
	elif selected=="main":words={"beam":"持续照射，松开即停","starburst":"命中后对周围目标造成溅射","standard":"单发实弹，沿用标准主炮强化"}.get(id,"")
	else:
		var old:Dictionary=g.loadout_bridge.config(selected);var cfg:Dictionary=g.loadout_bridge.variants[g.REFIT_VARIANTS[id]];var diff:=PackedStringArray()
		for spec in [["range","射程","米"],["auto_fire_interval","自动间隔","秒"],["hp","耐久",""]]:
			var k:String=spec[0]
			if old.is_empty():diff.append("%s %s%s"%[spec[1],cfg[k],spec[2]])
			elif old[k]!=cfg[k]:diff.append("%s %s → %s%s"%[spec[1],old[k],cfg[k],spec[2]])
		words="\n".join(diff)
		if id=="interference":words+="\n命中后减慢飞行和攻击"
	status.text="候选   "+_name(selected,id)+"\n"+words;main_action.disabled=current==id or not gate.is_empty();main_action.text="确认卸下" if id=="" else "确认装配"
	for b:Button in side.find_children("Option_*","Button",true,false):
		var option:=str(b.name).trim_prefix("Option_");if option=="empty":option=""
		var locked:=not _gate(selected,option).is_empty()
		var caption:="卸下" if option.is_empty() else _name(selected,option)
		b.text=("✓ " if current==option else ("未解锁 · " if locked else ""))+caption
		b.modulate=GOLD if option==id else (PALE if locked else WHITE)
	if stage.has_method("preview_slot"):stage.preview_slot(selected,id if not main_action.disabled else "")
func _commit(key:String,id:String)->bool:
	if g.voyage_phase!="docked" or not _gate(key,id).is_empty():return false
	if key=="main":return g.equip_main_variant(id)
	var a:=key.split("_");g._equip_model(a[0],int(a[1]),id);return _installed(key)==id
func _install():
	if busy or page!="fit" or main_action.disabled:return
	var key:=selected;var id:=candidate;busy=true;_redraw()
	var ok:bool=await stage.run_install(key,_commit.bind(key,id));busy=false
	if not visible:return
	candidate=_installed(key);_redraw();note.text=(str(SLOTS[key])+"   /   "+("已卸下" if id=="" else "已安装「"+_name(key,id)+"」")) if ok else "安装失败，保持原装配";note.show();dialogue_left=3.0
