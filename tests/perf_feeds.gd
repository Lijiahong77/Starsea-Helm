extends SceneTree
## Real window, no fixed-fps. Two windows of dense combat: all four live feeds,
## then the same scene with the feeds' render targets disabled. Nothing else changes.
var g
func _initialize():run.call_deferred()
func pct(a:Array,f:float)->float:
	var b:=a.duplicate();b.sort();return b[clampi(int(b.size()*f),0,b.size()-1)]
func sample(frames:int,label:String):
	var cpu:Array=[];var draw:Array=[];var fps:Array=[]
	for i in frames:
		await process_frame
		var d:=Performance.get_monitor(Performance.TIME_PROCESS)+Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		cpu.append(d);draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)));fps.append(Performance.get_monitor(Performance.TIME_FPS))
	print("PERF ",label," cpu_p50=",snappedf(pct(cpu,0.5)*1000,0.01)," cpu_p95=",snappedf(pct(cpu,0.95)*1000,0.01)," cpu_p99=",snappedf(pct(cpu,0.99)*1000,0.01)," draw_p50=",pct(draw,0.5)," draw_p95=",pct(draw,0.95)," fps_p05=",snappedf(pct(fps,0.05),0.1)," enemies=",g.get_node("Interceptors").get_child_count())
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	g=current_scene
	var k:=InputEventKey.new();k.keycode=KEY_SPACE;k.pressed=true;root.push_input(k,true);k.pressed=false;root.push_input(k,true)
	g.progression.wave_index=14
	for kind in ["interceptor","bomber","jammer","drone_carrier","armored","interceptor","bomber","interceptor","armored","bomber","interceptor","jammer"]:
		g._spawn_wave_member(kind,g.camera.global_position+Vector3(randf_range(-60,60),randf_range(4,26),-randf_range(55,95)),1.0,"","auto")
	for i in 240:await process_frame
	await sample(420,"feeds_on")
	for v in g.get_node("LiveFeeds").get_children():
		if v is SubViewport:v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	for i in 60:await process_frame
	await sample(300,"feeds_off")
	quit(0)
