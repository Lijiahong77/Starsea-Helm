extends SceneTree
## Heavier synthetic load: 30 aircraft through the real factory, then the same
## scene with all four feed viewports paused. No gameplay values are changed.
var g
func _initialize():run.call_deferred()
func pct(a:Array,f:float)->float:
	var b:=a.duplicate();b.sort();return b[clampi(int(b.size()*f),0,b.size()-1)]
func sample(frames:int,label:String):
	var cpu:Array=[];var draw:Array=[];var fps:Array=[]
	for i in frames:
		await process_frame
		cpu.append(Performance.get_monitor(Performance.TIME_PROCESS)+Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		fps.append(Performance.get_monitor(Performance.TIME_FPS))
	print("PERF ",label," cpu_p50=",snappedf(pct(cpu,0.5)*1000,0.01)," cpu_p95=",snappedf(pct(cpu,0.95)*1000,0.01)," draw_p50=",pct(draw,0.5)," draw_p95=",pct(draw,0.95)," fps_p05=",snappedf(pct(fps,0.05),0.1)," enemy=",g.get_node("Interceptors").get_child_count()," shots=",g.get_node("TrialProjectiles").get_child_count())
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	g=current_scene
	var k:=InputEventKey.new();k.keycode=KEY_SPACE;k.pressed=true;root.push_input(k,true);k.pressed=false;root.push_input(k,true)
	g.progression.wave_index=14
	var kinds:=["interceptor","bomber","jammer","drone_carrier","armored"]
	for i in 26:
		g._spawn_wave_member(kinds[i%kinds.size()],g.camera.global_position+Vector3(randf_range(-70,70),randf_range(2,28),-randf_range(50,100)),1.0,"","auto")
	for i in 300:await process_frame
	await sample(480,"30_enemies_feeds_on")
	var feeds:Array=[]
	for v in g.get_node("LiveFeeds").get_children():
		if v is SubViewport:feeds.append(v);v.render_target_update_mode=SubViewport.UPDATE_DISABLED
	for i in 90:await process_frame
	await sample(360,"30_enemies_feeds_off")
	print("PERF feeds=",feeds.size()," window=",DisplayServer.window_get_size())
	quit(0)
