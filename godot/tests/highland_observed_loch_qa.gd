extends SceneTree
## Genuine legal FreeExplore shoreline launch. Candidate uses the exact source
## footprint; baseline holds the same source query independently but does not
## attach visual water or activate wet gameplay. No injected velocity or pose.
const ROUTES=[
	[Vector2(-690.9962,-545.9969),Vector2(-685.9962,-550.9969)],
	[Vector2(-799.9956,-931.9948),Vector2(-803.9956,-930.9948)],
	[Vector2(-677.9963,-589.9967),Vector2(-671.9963,-589.9967)],
	[Vector2(-755.9958,-871.9951),Vector2(-759.9958,-868.9951)],
	[Vector2(-1178.9935,-668.9963),Vector2(-1171.9935,-671.9962)],
	[Vector2(-1134.9937,-632.9965),Vector2(-1129.9937,-637.9964)]
]
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v);print(("PASS " if v else "FAIL ")+msg)
func save_frame(g:Node3D,cam:Camera3D,name:String,out:String)->void:
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 4:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png(out.path_join(name+".png"))==OK,"actual native framebuffer "+name)
	print("HIGHLAND LOCH NATIVE FRAME ",JSON.stringify({"name":name,"camera":str(cam.global_transform),"tire":str(g.tire.global_transform),"velocity":str(g.tire.linear_velocity),"time":g.time,"tick":g.tick,"score":g.stage_score,"water_entries":g.water_entries,"water_skips":g.water_skips,"native_spray_meshes":g.world.lake_fx.size(),"renderer":RenderingServer.get_current_rendering_method()}))
	RenderingServer.render_loop_enabled=false
	paused=false
func attempt(route_index:int,candidate:bool,native:bool,out:String,wanted_tick:int)->Dictionary:
	set_meta(FreeExplorePlacement.STAGE_META,1)
	var g=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(g)
	for i in 12:await physics_frame
	var w:MountainWorld=g.world
	var p:=w.regional_profile as HighlandSurveyTerrain
	if p==null or (w.highland_survey_water!=null)!=candidate:g.queue_free();await process_frame;return {"ok":false,"reason":"source activation mismatch"}
	var src:=w.highland_survey_water if candidate else HighlandSurveyWater.new()
	if not candidate and not src.load_source(p):g.queue_free();await process_frame;return {"ok":false,"reason":"reference source mask unavailable"}
	var q:Vector2=ROUTES[route_index][0];var target:Vector2=ROUTES[route_index][1];var heading:Vector2=(target-q).normalized()
	if src.contains(q.x,q.y) or not src.contains(-964.475,-740.476) or src.contains(-345.,-645.):g.queue_free();await process_frame;return {"ok":false,"reason":"source dry/wet/rising-river references mismatch"}
	# True solver ground witness within mapped loch, no water collision body.
	var sample:=Vector2(-964.475,-740.476);FreeExplorePlacement.sync_site(g,w,sample)
	for i in 3:await physics_frame
	var ground:=w.surface_fx_height(sample.x,sample.y)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(sample.x,ground+3.,sample.y),Vector3(sample.x,ground-3.,sample.y),1)
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	var collider_ok:bool=not hit.is_empty() and hit.get("collider")==w.surface and absf(float(hit.position.y)-ground)<.01
	var mesh_ok:=not candidate
	if candidate:
		var verts:PackedVector3Array=src.mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		mesh_ok=verts.size()==872*6 and src.mesh.get_child_count()==0
		for k in range(0,verts.size(),3):
			var cen:Vector3=(verts[k]+verts[k+1]+verts[k+2])/3.
			if not src.contains(cen.x,cen.z) or absf(cen.y-src.level)>.0001:mesh_ok=false;break
	if not collider_ok or not mesh_ok:g.queue_free();await process_frame;return {"ok":false,"reason":"exact Jolt/mesh witness failed"}
	g.exploration_panel.close();g.aim_slider.value=fposmod(rad_to_deg(atan2(heading.y,heading.x))+90.,360.)
	g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false
	var placed:Dictionary=await g.explore_place(q,"suv")
	if not placed.get("ok",false):g.queue_free();await process_frame;return {"ok":false,"reason":placed.get("reason","placement rejected")}
	g.exploration_panel.close();g.aim_slider.value=fposmod(rad_to_deg(atan2(heading.y,heading.x))+90.,360.)
	g.power_slider.value=g.power_slider.max_value
	for i in 4:await physics_frame
	var cam:Camera3D
	if native:
		cam=Camera3D.new();cam.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(cam)
		var side:=Vector2(-heading.y,heading.x);var eye:=q-heading*3.0+side*4.8
		cam.global_position=Vector3(eye.x,maxf(w.surface_fx_height(eye.x,eye.y)+2.4,src.level+2.5),eye.y)
		var look_q:=q+heading*6.4;var look:=Vector3(look_q.x,src.level+.65,look_q.y)
		var lens:=w.exposure.duplicate() as CameraAttributesPhysical;lens.frustum_focal_length=42.;lens.frustum_focus_distance=cam.global_position.distance_to(look);lens.frustum_near=.08;lens.frustum_far=18000.;cam.attributes=lens;cam.look_at(look);cam.current=true
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		await save_frame(g,cam,"01-legal-shore-ready",out)
	var initial:Vector3=g.tire.global_position;var trace:Array=[];g.launch();var first_wet_tick:=-1;var first_mask_tick:=-1;var after_tick:=-1;var first_wet:Dictionary={};var native_spray:=false;var saved:=false
	while g.state=="RUNNING" and g.tick<12000:
		await physics_frame
		var pos:Vector3=g.tire.global_position;var vel:Vector3=g.tire.linear_velocity
		if g.tick<150 or g.tick%60==0:trace.append({"tick":g.tick,"p":str(pos),"v":str(vel),"score":g.stage_score})
		if first_mask_tick<0 and src.contains(pos.x,pos.z):first_mask_tick=g.tick
		if first_wet_tick<0 and g.water_entries>0:
			first_wet_tick=g.tick;first_wet={"p":str(pos),"v":str(vel),"score":g.stage_score,"actual_water_records":w.lake_records.size(),"surface_y":src.level,"actual_mask":src.contains(pos.x,pos.z),"radius":g.effective_spec().radius,"kind":w.surface_kind(pos.x,pos.z)}
		if first_wet_tick>=0 and after_tick<0 and g.tick>=first_wet_tick+60:after_tick=g.tick
		if native and not saved and ((candidate and first_wet_tick>=0 and g.tick>=first_wet_tick+6) or (not candidate and wanted_tick>=0 and g.tick>=wanted_tick+6)):
			native_spray=w.lake_fx.size()>0
			await save_frame(g,cam,"02-actual-contact-or-matched-dry",out);saved=true
		if native and saved and ((candidate and after_tick>first_wet_tick) or (not candidate and g.tick>=wanted_tick+60)):break
		if not native and first_mask_tick<0 and g.tick>500:break
	var path:float=g.total_path;var terminal:String=g.state;var rest:Dictionary=g.run_rest.snapshot();var passed:bool=first_mask_tick>0 and ((first_wet_tick>0 and first_wet.actual_mask and first_wet.actual_water_records>0 and after_tick>first_wet_tick and g.water_entries>0 and path>5.) if candidate else g.water_entries==0)
	# Headless is the full natural supported-rest gate; native is a bounded
	# actual contact / continued-motion framebuffer witness, not a second full run.
	if not native:passed=passed and terminal=="RESULTS" and not g.run_failed and float(rest.rest_seconds)>=2. and float(rest.linear_mps)<=.18 and float(rest.rim_mps)<=.18
	if native:passed=passed and saved and (native_spray if candidate else not native_spray)
	var result:Dictionary={"ok":passed,"route":route_index,"candidate":candidate,"source":src.snapshot(),"solver_ground_hit":str(hit.position),"solver_ground_unchanged":collider_ok,"exact_mesh_cell_coverage":mesh_ok,"initial":str(initial),"first_mask_tick":first_mask_tick,"first_wet_tick":first_wet_tick,"first_wet":first_wet,"continued_sixty_ticks":after_tick,"water_entries":g.water_entries,"water_skips":g.water_skips,"path_m":path,"terminal":terminal,"rest":rest,"score":g.stage_score,"native_spray":native_spray,"ticks":g.tick,"trajectory":trace}
	print("HIGHLAND LOCH ACTUAL ATTEMPT ",JSON.stringify(result))
	if native and is_instance_valid(cam):
		# Separate fixed actual source observation after the measured run; not a
		# staged tire shot or a claim that the tire is at the distant camera.
		paused=true
		var eye_q:=Vector2(-1090.,-990.)
		cam.global_position=Vector3(eye_q.x,w.height(eye_q.x,eye_q.y)+12.,eye_q.y)
		var lake_view:=Vector3(-930.,src.level,-730.)
		cam.look_at(lake_view)
		var wide:=w.exposure.duplicate() as CameraAttributesPhysical;wide.frustum_focal_length=31.;wide.frustum_focus_distance=cam.global_position.distance_to(lake_view);wide.frustum_near=.08;wide.frustum_far=18000.;cam.attributes=wide
		w.sync_region(cam.global_position,Vector3.ZERO)
		if w.highland_survey_ecology!=null:w.highland_survey_ecology.sync(cam.global_position,true)
		await process_frame
		await save_frame(g,cam,"03-source-loch-overlook",out)
	if is_instance_valid(cam):cam.queue_free()
	g.queue_free();await process_frame;await physics_frame
	return result
func run()->void:
	var candidate:=HighlandSurveyWater.FLAG in OS.get_cmdline_user_args()
	var out:=OS.get_environment("HIGHLAND_LOCH_NATIVE_OUT");var native:=not out.is_empty()
	if native:DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
	var wanted:=OS.get_environment("HIGHLAND_LOCH_ROUTE")
	var match_tick:=OS.get_environment("HIGHLAND_LOCH_TICK").to_int()
	var result:Dictionary={}
	if not wanted.is_empty():result=await attempt(wanted.to_int(),candidate,native, out,match_tick)
	else:
		for i in ROUTES.size():
			result=await attempt(i,candidate,native,out,match_tick)
			if result.get("ok",false):break
	check(result.get("ok",false),"actual legal source shoreline launch/query/physical wet contact or dry baseline")
	print("HIGHLAND LOCH ACTUAL RESULT ",JSON.stringify(result))
	quit(bad)
