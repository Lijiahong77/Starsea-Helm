extends SceneTree
## Real window, no fixed-fps: measures the shipped four-screen view under a dense
## wave. Enemy count is raised only by spawning through the normal factory.
var frames:Array[float]=[]
var draw:Array[int]=[]
var proc:Array[float]=[]
var phys:Array[float]=[]
var peak:=0
func _initialize():run.call_deferred()
func pct(a:Array,f:float)->float:
	var b:=a.duplicate();b.sort();return b[clampi(int(b.size()*f),0,b.size()-1)]
func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed
	var g=current_scene
	var key:=InputEventKey.new();key.keycode=KEY_SPACE;key.pressed=true;root.push_input(key,true);key.pressed=false;root.push_input(key,true)
	g.progression.wave_index=14
	var live:=0
	for kind in ["interceptor","bomber","jammer","drone_carrier","armored","interceptor","bomber","interceptor"]:
		if g._spawn_wave_member(kind,g.camera.global_position+Vector3(randf_range(-60,60),randf_range(4,26),-randf_range(55,90)),1.0,"","auto"):live+=1
	for i in 60:await process_frame
	for i in 600:
		if i%40==0 and live<16:
			if g._spawn_wave_member("interceptor",g.camera.global_position+Vector3(randf_range(-70,70),randf_range(4,26),-randf_range(50,95)),1.0,"","auto"):live+=1
		await process_frame
		frames.append(Performance.get_monitor(Performance.TIME_PROCESS)+Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		draw.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS))
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		peak=maxi(peak,g.get_node("Interceptors").get_child_count())
	print("PERF draw_p50=",draw[draw.size()/2]," draw_p95=",pct(draw,0.95)," enemies_peak=",peak," children=",g.get_node("Interceptors").get_child_count())
	print("PERF cpu_p50_ms=",snappedf(pct(proc+phys,0.5)*1000,0.01)," cpu_p95_ms=",snappedf(pct(proc+phys,0.95)*1000,0.01)," proc_p95=",snappedf(pct(proc,0.95)*1000,0.01)," phys_p95=",snappedf(pct(phys,0.95)*1000,0.01))
	print("PERF shots=",g.get_node("TrialProjectiles").get_child_count()," window=",DisplayServer.window_get_size())
	quit(0)
