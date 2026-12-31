extends SceneTree
# Actual fresh career and genuine default launch. Read-only ecology,
# physical-world and native viewport witnesses; no staging/entitlement edits.
var g:Node3D
var checks:=0
var failures:=0
var out:=""
var arm:=""
var rev:=""
var native:=false
var draws:=0
var frames:Array[Dictionary]=[]
var rows:Array[Dictionary]=[]
var ready:Dictionary={}

func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_hash()->String:
	return FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
func wildlife()->Dictionary:
	var animals:Array[Dictionary]=[]
	for a in g.world.wildlife:animals.append({"id":a.target_id,"kind":a.kind,"position":vec(a.global_position)})
	var birds:Array[Dictionary]=[]
	for b in g.world.birds:birds.append({"id":b.bird_id,"anchor":vec(b.anchor),"span":b.wing_span,"mass":b.bird_mass})
	return {"animals":animals,"birds":birds}
func ecology()->IrishLivingMeadow:
	var landscape:RegionalUplandLandscape=g.world.regional_upland_landscape
	return landscape.living_meadow if is_instance_valid(landscape) else null
func inspect(e:IrishLivingMeadow)->Dictionary:
	if not is_instance_valid(e):return {"active":false}
	var snap:Dictionary=e.snapshot()
	var actual_instances:=0
	var actual_tris:=0
	var root_errors:=0
	var wet_roots:=0
	var min_insects:=1000.0
	var max_insects:=0.0
	var butterfly_offsets:Array[Array]=[]
	var butterfly_witness:Array[Dictionary]=[]
	for part in e.live.values():
		for node in part.node.get_children():
			if node is MultiMeshInstance3D:
				actual_instances+=node.multimesh.instance_count
				actual_tris+=floori(float(node.multimesh.mesh.get_faces().size())/3.0)*node.multimesh.instance_count
		for row in part.records:
			var p:Vector2=row.p
			var y:float=row.pose.origin.y
			if absf(y-g.world.surface_fx_height(p.x,p.y))>.025:root_errors+=1
			if g.world.in_lake(p.x,p.y):wet_roots+=1
		for b:IrishMeadowButterfly in part.insects:
			var h:float=b.position.y-g.world.surface_fx_height(b.position.x,b.position.z)
			min_insects=minf(h,min_insects);max_insects=maxf(h,max_insects)
			butterfly_offsets.append(vec(b.position))
			butterfly_witness.append({"anchor":[b.anchor.x,b.anchor.y],"position":vec(b.position),"wing":b.wings[0].rotation.z})
	var collisions:=e.find_children("*","CollisionObject3D",true,false).size()
	var scenic_overlap:=0
	var rendered_corvids:=0
	for b in e.birds:
		if b in g.world.birds:scenic_overlap+=1
		if is_instance_valid(b.bird_model) and is_instance_valid(b.bird_skeleton):rendered_corvids+=1
	snap.merge({"active":true,"actual_instances":actual_instances,"actual_triangles":actual_tris,"root_errors":root_errors,"wet_roots":wet_roots,"collision_objects":collisions,"scenic_physical_overlap":scenic_overlap,"actual_rigged_scenic_birds":rendered_corvids,"min_insect_clearance":min_insects,"max_insect_clearance":max_insects,"butterfly_positions":butterfly_offsets,"butterfly_witness":butterfly_witness},true)
	return snap
func state(tick:int)->Dictionary:
	return {"tick":tick,"position":vec(g.tire.global_position),"linear":vec(g.tire.linear_velocity),"angular":vec(g.tire.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.keys(),"state":g.state,"camera":vec(g.camera.global_position),"distance":g.distance,"time":g.time,"scale":Engine.time_scale}
func on_draw()->void:draws+=1
func capture(label:String,tick:int)->void:
	RenderingServer.render_loop_enabled=true
	var before:=draws
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var fname:=label+".png"
	var path:=out.path_join(fname)
	ck(draws>before and img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720),"actual original viewport draw "+label)
	if img!=null and not img.is_empty():
		ck(img.save_png(path)==OK,"save actual native image "+label)
		frames.append({"file":fname,"sha256":FileAccess.get_sha256(path),"draw":draws,"state":state(tick),"ecology":inspect(ecology()),"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"scale":root.scaling_3d_scale,"pixels":[img.get_width(),img.get_height()],"draw_calls":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"primitives":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)})
	RenderingServer.render_loop_enabled=false
func snapshot_check(snap:Dictionary,expected:bool)->void:
	ck(bool(snap.active)==expected,"actual feature activation/negative precedence")
	if not expected:return
	ck(snap.source_ok and snap.live_cells>0 and snap.plants>=500 and snap.plants==snap.actual_instances and snap.triangles==snap.actual_triangles,"real source multimesh instance and triangle readback")
	ck(snap.kinds.has("short_turf") and snap.kinds.has("medium_grass") and snap.kinds.has("flower"),"actual differentiated short turf, grass and flower roots")
	ck(snap.root_errors==0 and snap.wet_roots==0,"actual all roots seated on collision height and never submerged")
	ck(snap.butterflies>0 and snap.butterflies<=16 and snap.min_insect_clearance>.08 and snap.max_insect_clearance<1.1,"actual articulated insects at plausible terrain clearance")
	ck(snap.scenic_birds>0 and snap.actual_rigged_scenic_birds==snap.scenic_birds and snap.scenic_physical_overlap==0,"actual rigged scenic birds separate from gameplay birds")
	ck(snap.collision_objects==0,"no additional collision objects from scenic ecology")
	ck(snap.plants<=14500 and snap.triangles<=1480000,"bounded native visual budgets")
func save_result()->void:
	var f:=FileAccess.open(out.path_join("route.json"),FileAccess.WRITE)
	if f==null:failures+=1;return
	f.store_string(JSON.stringify({"revision":rev,"arm":arm,"native":native,"ready":ready,"rows":rows,"frames":frames,"final_ecology":inspect(ecology()),"final_wildlife":wildlife(),"save_hash":save_hash(),"checks":checks,"failures":failures}));f.close()
func run()->void:
	out=arg("--capture-dir");rev=arg("--source-sha");arm=arg("--ecology-arm")
	native=DisplayServer.get_name()!="headless"
	if out.is_empty() or rev.length()!=40 or arm not in ["stock","positive","negative"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false;RenderingServer.frame_post_draw.connect(on_draw)
	ck(save_hash()=="absent","fresh untouched profile")
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 12:await physics_frame
	if not is_instance_valid(g.world) or not is_instance_valid(g.tire):
		ck(false,"actual world and tire failed startup");quit(1);return
	ck(g.next_gen_career and g.biome==0 and g.state=="READY" and g.career.mode==0,"actual fresh career Ireland READY")
	ck(g.career.selected_id=="child_bike" and g.career_hits.hits.is_empty() and g.stage_score==0 and is_equal_approx(g.speed,12.0) and is_zero_approx(g.aim),"real untouched legal starter launch")
	ck(ExperimentalFeatures.runtime_requested(&"irish_living_meadow")== (arm=="positive"),"actual registry precedence")
	ready={"ecology":inspect(ecology()),"physical":wildlife(),"score":g.stage_score,"position":vec(g.tire.global_position)}
	snapshot_check(ready.ecology,arm=="positive")
	if native:
		ck(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and is_equal_approx(root.scaling_3d_scale,1.0),"actual native full rendering quality")
		await capture("ready",0)
	var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_SPACE;g._unhandled_input(key)
	ck(g.state=="RUNNING","actual ordinary Space launch accepted")
	for i in range(1,1201):
		await physics_frame
		if i%12==0 or g.state!="RUNNING":rows.append(state(i))
		if i==24 and arm=="positive":
			var after:Dictionary=inspect(ecology());var moved:=false
			for a in ready.ecology.butterfly_witness:
				for b in after.butterfly_witness:
					if a.anchor!=b.anchor:continue
					var ap:=Vector3(float(a.position[0]),float(a.position[1]),float(a.position[2]))
					var bp:=Vector3(float(b.position[0]),float(b.position[1]),float(b.position[2]))
					if ap.distance_to(bp)>.01 and absf(float(a.wing)-float(b.wing))>.02:moved=true
			ck(moved,"same real butterfly anchor has changing position and articulated wing pose")
		if native and i in [72,240,480]:await capture("run-%03d"%i,i)
		if native and i>=480:break
		if g.state!="RUNNING":break
	ck(rows.size()>5 and g.tire.global_position.is_finite() and g.tire.linear_velocity.is_finite(),"real physical continued route")
	ck(g.career_hits.launches==1,"one real launch only")
	snapshot_check(inspect(ecology()),arm=="positive")
	if native:ck(frames.size()>=4,"actual ready and three gameplay native frames")
	g.trace.close();RenderingServer.render_loop_enabled=false
	save_result();quit(1 if failures>0 else 0)
