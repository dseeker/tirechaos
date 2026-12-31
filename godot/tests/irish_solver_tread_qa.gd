extends SceneTree
## Actual ordinary career launch and read-only solver-ground tread witness.
## No pose/velocity/entitlement/contact or score injection. Native frames
## come from the game's actual camera; headless mode proves every sampled tick.
var game:Node3D
var world:MountainWorld
var actor:TireDeformableBody
var pasture:RefCounted
var native:=false
var output:=""
var expected:=true
var frames_out:Array[Dictionary]=[]
var failures:=0
var checks:=0

func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func manifest_rows()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for row in actor.surface_manifolds:
		if not is_instance_valid(row.collider) or row.collider!=world.surface:continue
		var p:Vector3=row.point
		if not p.is_finite() or float(row.impulse)<=.00001:continue
		result.append({"p":p,"impulse":float(row.impulse)})
	return result

func matched(rows:Array[Dictionary],point:Vector3,impulse:float)->bool:
	for row in rows:
		var p:Vector3=row.p
		if p.distance_to(point)<.0025 and is_equal_approx(float(row.impulse),impulse):return true
	return false

func snap_frame(name:String,require_support:bool=false,min_segments:int=0,require_air:bool=false)->bool:
	if not native:return false
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var telemetry:Dictionary=pasture.call("solver_tread_snapshot") if is_instance_valid(pasture) else {}
	if (require_support and not bool(telemetry.get("current_solver_support",false))) or int(telemetry.get("active_segments",0))<min_segments or (require_air and (bool(telemetry.get("current_solver_support",false)) or not manifest_rows().is_empty())):
		RenderingServer.render_loop_enabled=false;return false
	var image:=root.get_texture().get_image()
	if image==null or image.get_width()<1000 or image.get_height()<600:return false
	var path:=output.path_join(name+".png")
	if image.save_png(path)!=OK:return false
	frames_out.append({"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"position":LabTrace.vec(actor.global_position),"velocity":LabTrace.vec(actor.linear_velocity),"camera":LabTrace.vec(game.camera.global_position),"score":game.stage_score,"state":game.state,"telemetry":telemetry})
	RenderingServer.render_loop_enabled=false
	return true

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--irish-tread-native":native=true
		if arg=="--irish-tread-negative":expected=false
		if arg.begins_with("--irish-tread-dir="):output=arg.trim_prefix("--irish-tread-dir=")
	if output.is_empty() or (native and DisplayServer.get_name()=="headless"):quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	ck(not FileAccess.file_exists("user://descent_career_v2.cfg"),"actual isolated fresh career profile")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;actor=game.tire
	ck(is_instance_valid(world) and is_instance_valid(actor) and game.state=="READY" and game.next_gen_career and game.biome==0,"actual ordinary Irish career READY")
	ck(game.career.mode==0 and game.career.selected_id=="child_bike" and game.stage_score==0 and game.career_hits.hits.is_empty(),"clean child tire and real zero ledger")
	var living:Node3D=world.regional_upland_landscape.living_meadow
	pasture=living.get("pasture") as RefCounted if is_instance_valid(living) else null
	ck(is_instance_valid(pasture)==expected,"actual requested solver-pasture instance, explicit OFF respected")
	if failures>0:quit(1);return
	if expected:
		var initial:Dictionary=pasture.call("solver_tread_snapshot")
		ck(initial.actual_solver_support_frames==0 and not initial.current_solver_support and initial.active_segments==0,"READY stationary no fake ground tread")
	if native and not await snap_frame("00-actual-ready"):quit(3);return
	var spec:Dictionary=game.effective_spec()
	var speed:float=game.speed
	var input:=InputEventKey.new();input.pressed=true;input.keycode=KEY_SPACE
	game._unhandled_input(input)
	ck(game.state=="RUNNING" and is_equal_approx(actor.linear_velocity.length(),speed),"actual stock Space launch")
	var sampled:=0;var supported:=0;var unsupported:=0;var matched_count:=0;var false_support:=0;var false_links:=0
	var max_segments:=0;var max_impulse:=0.0;var max_ground_error:=0.0
	var last_front:=-10.0;var captured_support:=false;var captured_trail:=false;var captured_air:=false
	var route:Array[Dictionary]=[]
	for i in range(10*Engine.physics_ticks_per_second):
		await physics_frame
		var before:=manifest_rows()
		await process_frame
		var after:=manifest_rows()
		sampled+=1
		if expected:
			var state:Dictionary=pasture.call("solver_tread_snapshot")
			var hist:Array=pasture.get("history")
			var front:float=float(hist[0].clock) if not hist.is_empty() else -10.0
			max_segments=maxi(max_segments,int(state.active_segments))
			if hist.size()>24 or int(state.active_segments)>24:failures+=1
			if bool(state.current_solver_support):
				supported+=1
				var raw:Array=state.contact_point
				var point:=Vector3(float(raw[0]),float(raw[1]),float(raw[2]))
				var impulse:=float(state.contact_impulse_ns)
				var real_match:=matched(before,point,impulse) or matched(after,point,impulse)
				if real_match:matched_count+=1
				else:false_support+=1
				max_impulse=maxf(max_impulse,impulse)
				max_ground_error=maxf(max_ground_error,absf(point.y-world.surface_fx_height(point.x,point.z)))
				if not is_equal_approx(float(state.contact_width_m),maxf(.016,float(spec.width))):failures+=1
				for mat:ShaderMaterial in pasture.get("material_rows"):
					if float(mat.get_shader_parameter("supported"))<=0.0 or (mat.get_shader_parameter("tire_center") as Vector3).distance_to(point)>.0025:failures+=1
				if native and not captured_support and real_match and state.active_segments>=1:
					captured_support=await snap_frame("01-actual-first-ground-tread",true,1)
					var current_hist:Array=pasture.get("history")
					front=float(current_hist[0].clock) if not current_hist.is_empty() else -10.0
			else:
				unsupported+=1
				if front>last_front+.00001:false_links+=1
			last_front=front
			if native and captured_support and not captured_trail and state.active_segments>=8 and i>18:
				captured_trail=await snap_frame("02-actual-moving-tread-trail",false,8)
				var current_hist:Array=pasture.get("history")
				last_front=float(current_hist[0].clock) if not current_hist.is_empty() else -10.0
			if native and captured_support and not captured_air and before.is_empty() and after.is_empty() and not state.current_solver_support and i>25:
				captured_air=await snap_frame("03-actual-airborne-no-new-tread",false,0,true)
				var current_hist:Array=pasture.get("history")
				last_front=float(current_hist[0].clock) if not current_hist.is_empty() else -10.0
		if i%12==0:route.append({"step":i,"p":LabTrace.vec(actor.global_position),"v":LabTrace.vec(actor.linear_velocity),"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state})
		if game.state!="RUNNING":break
	if expected:
		ck(supported>=20 and matched_count==supported and false_support==0,"every sampled real support corresponds to exact existing solver ground point/impulse")
		ck(false_links==0 and unsupported>0,"no newly linked visual tread segment on unsupported ticks")
		ck(max_segments>=4 and max_segments<=24 and max_impulse>0.0,"actual bounded persistent segments from real contact")
		if native:ck(captured_support and captured_trail,"actual game camera captured supported contact and moving trail, no synthetic scene")
	ck(game.career_hits.launches==1 and game.career.progress.available_tires()==["child_bike"],"exact one legal ordinary launch without fabricated unlock")
	var out={"expected":expected,"native":native,"sampled":sampled,"supported":supported,"unsupported":unsupported,"matched_support":matched_count,"false_support":false_support,"false_links":false_links,"max_segments":max_segments,"max_contact_impulse_ns":max_impulse,"max_contact_ground_error_m":max_ground_error,"actual_camera_frames":frames_out,"route":route,"score":game.stage_score,"ledger":game.career_hits.hits,"checks":checks,"failures":failures}
	var file:=FileAccess.open(output.path_join("solver-tread-qa.json"),FileAccess.WRITE);file.store_string(JSON.stringify(out,"  "));file.close()
	print("IRISH_SOLVER_TREAD_QA "+JSON.stringify(out))
	game.trace.close();Engine.time_scale=1.0;quit(1 if failures>0 else 0)
