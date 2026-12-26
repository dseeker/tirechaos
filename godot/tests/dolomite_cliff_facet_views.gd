extends SceneTree
## Genuine same-camera actual terrain mesh A/B. Hold material, lighting,
## physical stream, tire and camera fixed. Optional marker-aware corrected
## material supplied by integrated caller. Each pair saved consecutively.
var g:Node3D
var cam:Camera3D
var stream:RegionalTerrainStream
var terrain:DolomiteSurveyTerrain
var out:String
var selected_views:Array[String]=[]
var saved:=0
var failed:=0
var combined_photo:=false
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func clear_facets()->void:
	stream.survey_facet_mapwide=false
	# Worker only produces CPU arrays; wait for its one outstanding job
	# before restoring the original reference meshes. No physics effects.
	if stream.survey_facet_worker.is_started():stream.survey_facet_worker.wait_to_finish()
	for k in stream.survey_facet_active.keys():
		if is_instance_valid(stream.coarse.get(k)):stream.coarse[k].mesh=stream.base_meshes[k]
	stream.survey_facet_active.clear();stream.survey_facet_wanted.clear();stream.survey_facet_stats.clear()
func source_face(k:Vector2i,distances:Array[float])->Dictionary:
	# Deterministic reference camera from actual source terrain, not altered
	# geometry or a predetermined cinematic invented wall. Seek a visibly
	# steep face with measured line of sight toward the exposed normal.
	var o:=terrain.minimum+Vector2(k)*160.0;var best:Dictionary={};var best_score:=-INF
	for iz in range(10,151,10):
		for ix in range(10,151,10):
			var q:=o+Vector2(ix,iz);var n:=terrain.normal_at(q.x,q.y)
			if n.y>.48:continue
			var at:=Vector3(q.x,terrain.height(q.x,q.y),q.y)
			var outward:=Vector3(n.x,0,n.z).normalized()
			for d in distances:
				var eye:=at+outward*d;eye.y=maxf(at.y+20.0,terrain.height(eye.x,eye.z)+30.0)
				if eye.y-at.y>120.0:continue
				var clear:=true
				for i in range(1,20):
					var v:=eye.lerp(at,float(i)/20.0)
					if v.y<terrain.height(v.x,v.z)+1.0:clear=false;break
				if not clear:continue
				var score:=(1.0-n.y)*3.0-d*.0004
				if score>best_score:best_score=score;best={"eye":eye,"look":at,"source_normal":n,"distance_m":eye.distance_to(at),"tile":k}
	return best
func snap(name:String,mode:String,eye:Vector3,look:Vector3,fov:float)->void:
	var dest:=out.path_join(mode);DirAccess.make_dir_recursive_absolute(dest)
	RenderingServer.render_loop_enabled=true
	for i in (6 if combined_photo else 3):await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var status:=image.save_png(dest.path_join(name+".png"))
	saved+=int(status==OK);failed+=int(status!=OK)
	print("FACET_ACTUAL_NATIVE ",mode," ",name," save=",status," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov," active=",stream.survey_facet_active.size()," wanted=",stream.survey_facet_wanted.size()," keys=",stream.survey_facet_active.keys()," material=",g.world.ground_material.shader.resource_path," marker=",g.world.ground_material.get_shader_parameter("survey_facet_normals"))
	RenderingServer.render_loop_enabled=false
func set_photo(h:DolomiteSurveyHabitat,enabled:bool)->void:
	if not combined_photo:return
	var lights:Array[Node]=g.world.find_children("*","DirectionalLight3D",true,false)
	if lights.size()!=1:failed+=1;printerr("COMBINED: Expected one sun");return
	var sun:=lights[0] as DirectionalLight3D
	var env:=g.world.env as Environment
	var desktop:=DolomiteVisuals.physical()
	DolomiteSurveyCliffDetail.apply_sky_and_light(env,sun,desktop)
	if enabled:DolomiteSurveyPhotoLight.apply(env,sun,desktop)
	if h!=null and is_instance_valid(h.dense_forest):h.dense_forest.call("set_refined_light",enabled)
	print("COMBINED_PHOTO enabled=",enabled," sun=",sun.basis.z)
func pair(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	if not selected_views.is_empty() and not name.substr(0,2) in selected_views:return
	clear_facets();cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	if h!=null and is_instance_valid(h.dense_forest):h.dense_forest.sync_view(eye,g.tire.global_position,true)
	set_photo(h,false)
	await snap(name,"baseline",eye,look,fov)
	stream.survey_facet_mapwide=true;stream.survey_facet_tick=1.0
	var deadline:=Time.get_ticks_msec()+30000
	stream._update_facet_lod(.05)
	while (stream.survey_facet_active.size()<stream.survey_facet_wanted.size() or stream.survey_facet_worker.is_started()) and Time.get_ticks_msec()<deadline:
		stream._update_facet_lod(.05);await process_frame;OS.delay_msec(10)
	if stream.survey_facet_active.size()!=stream.survey_facet_wanted.size() or (stream.survey_facet_active.is_empty() and not name.begins_with("05-")):
		failed+=1;printerr("FACET_ACTUAL_NATIVE incomplete selected geometry ",name," ",stream.survey_facet_active.size(),"/",stream.survey_facet_wanted.size());return
	set_photo(h,true)
	await snap(name,"facets",eye,look,fov)
func run()->void:
	if "--facet-pose-audit" in OS.get_cmdline_user_args():
		terrain=DolomiteSurveyTerrain.new();terrain.configure(2)
		var audit_count:=0
		for case in [{"key":Vector2i(14,6),"d":[220.0,350.0,500.0]},{"key":Vector2i(16,10),"d":[100.0,180.0,280.0]},{"key":Vector2i(19,30),"d":[180.0,280.0,450.0]}]:
			var distances:Array[float]=[];distances.assign(case.d);var pose:=source_face(case.key,distances)
			if not pose.is_empty():audit_count+=1
			print("FACET_POSE_AUDIT ",pose)
		quit(0 if audit_count==3 else 1);return
	combined_photo="--combined-photo" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--views="):
			for v in a.trim_prefix("--views=").split(","):selected_views.append(v)
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(5)
	terrain=g.world.regional_profile as DolomiteSurveyTerrain;stream=g.world.regional_stream
	if terrain==null or not stream.survey_facet_mapwide or stream.survey_facet_keys.size()!=882:quit(4);return
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();stream.set_process(false);hide_canvas(root)
	var ready:=cam.global_transform;var ready_fov:=cam.fov
	# Same previously documented external 20° approximate Seiser Alm view.
	var e:=Vector3(3039.0,terrain.height(3039,-3422)+5.0,-3422.0)
	await pair("01-seiser-alm-approx-external",e,Vector3(-110,1340,-720),20.0)
	# Two actual measured steep faces, near and mid-range, and one wholly
	# independent southern sector. No physical world/target relocation.
	for case in [{"name":"02-santner-cliff-oblique","key":Vector2i(14,6),"d":[220.0,350.0,500.0],"fov":42.0},{"name":"03-main-plateau-face-near","key":Vector2i(16,10),"d":[100.0,180.0,280.0],"fov":58.0},{"name":"04-south-independent-cliff","key":Vector2i(19,30),"d":[180.0,280.0,450.0],"fov":46.0}]:
		if not selected_views.is_empty() and not str(case.name).substr(0,2) in selected_views:continue
		var distances:Array[float]=[];distances.assign(case.d)
		var pose:=source_face(case.key,distances)
		if pose.is_empty():failed+=1;printerr("FACET_ACTUAL_NATIVE no measured LOS pose: ",case.name);continue
		print("FACET_MEASURED_CAMERA ",case.name," ",pose)
		await pair(case.name,pose.eye,pose.look,case.fov)
	# The actual tire/ready camera remains on original contact-authoritative
	# geometry; this confirms the near playable surface is not displaced.
	await pair("05-actual-ready-contact-protected",ready.origin,ready.origin-ready.basis.z*10.0,ready_fov)
	if combined_photo and (selected_views.is_empty() or "07" in selected_views):
		clear_facets()
		var q:=Vector2(1300,-950);var l:=Vector2(1328,-924)
		var eye:=Vector3(q.x,terrain.height(q.x,q.y)+4.5,q.y)
		var look:=Vector3(l.x,terrain.height(l.x,l.y)+.4,l.y)
		g.world.sync_region(eye,Vector3.ZERO);g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
		await pair("07-east-valley-no-patch",eye,look,63.0)
	clear_facets();g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw
	var expected:=((6 if combined_photo else 5) if selected_views.is_empty() else selected_views.size())*2
	print("FACET_NATIVE_PAIRS ",saved,"/",expected," saved failures=",failed);quit(int(failed>0 or saved!=expected))
