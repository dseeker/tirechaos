extends SceneTree
## Actual ordinary child route, native QA only. No injected tire pose, impulse,
## score, physics or camera transform; same real game Skate camera all arms.
var g:Node3D
var eco:RegionalGroundEcology
var candidate:=false
var capture_dir:=""
var revision:=""
var arm:=""
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var frames:Array[Dictionary]=[]
var contacts:Array[Dictionary]=[]
var previous_roots:Dictionary={}
var common_changed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func state()->Dictionary:
	var tire:RigidBody3D=g.tire
	return {"tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"position":vec(tire.global_position),"linear":vec(tire.linear_velocity),"angular":vec(tire.angular_velocity),"distance":g.distance,"time":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"state":g.state,"frozen":tire.freeze}
func write_summary()->void:
	var f:=FileAccess.open(capture_dir.path_join("route.json"),FileAccess.WRITE)
	if f==null:failures+=1;return
	f.store_string(JSON.stringify({"revision":revision,"arm":arm,"checks":checks,"failures":failures,"rows":rows,"frames":frames,"common_changed":common_changed,"sward":eco.plush_sward.snapshot() if is_instance_valid(eco) and is_instance_valid(eco.plush_sward) else {},"editorial_accepted":false}));f.close()
func record()->void:
	var r:=state()
	var ground:Array[Dictionary]=[]
	var tire:RigidBody3D=g.tire
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
		var p:Vector3=m.point
		ground.append({"point":vec(p),"impulse":float(m.impulse),"slip":float(m.slip),"dt":float(m.dt)})
	r["manifolds"]=ground;rows.append(r)
	if candidate:
		var s:IrishPlushSward=eco.plush_sward
		var snap:=s.snapshot()
		var curr:Dictionary=snap.root_hashes
		for k in previous_roots:
			if curr.has(k) and curr[k]!=previous_roots[k]:common_changed+=1
		previous_roots=curr
		var last:Dictionary=s.trail.stats.last
		if not last.is_empty() and not ground.is_empty():
			var p:=Vector2(float(last.point[0]),float(last.point[2]))
			contacts.append({"tick":g.tick,"point":p,"strength":float(last.strength),"impulse":float(last.impulse_ns)})
		if snap.refused>0 or snap.roots>103680 or snap.resident_cells>180:check(false,"native sward exceeded allocation/residency contract")
func native_frame()->void:
	var saved:=state();var transform:Transform3D=g.camera.global_transform;var fov:float=g.camera.fov
	var root_snapshot:Dictionary=eco.plush_sward.snapshot() if candidate else {}
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var draws:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris:=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var good:bool=img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and draws>0 and tris>0 and root.get_camera_3d()==g.camera and g.camera.global_transform==transform and g.camera.fov==fov and state()==saved
	check(good,"actual unchanged native camera and physics full raster tick "+str(g.tick))
	if good:
		var name:="tick-%03d.png"%g.tick
		var p:=capture_dir.path_join(name)
		check(img.save_png(p)==OK,"actual native PNG")
		var witness:Dictionary={}
		if candidate:
			var s:IrishPlushSward=eco.plush_sward
			var atlas:=s.trail
			for c in contacts:
				var age:int=g.tick-int(c.tick)
				if age<10 or age>24:continue
				var q:Vector2=c.point
				var pos:=Vector3(q.x,g.world.surface_fx_height(q.x,q.y),q.y)
				if pos.distance_to(g.tire.global_position)>1.5:continue
				var amount:=atlas.uploaded_amount_at(q)
				if amount>.05 and (witness.is_empty() or amount>float(witness.amount)):
					var uv:Vector2=g.camera.unproject_position(pos)/root.get_visible_rect().size
					witness={"source_tick":c.tick,"point":vec(pos),"impulse":c.impulse,"amount":amount,"visible":not g.camera.is_position_behind(pos) and Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv),"uv":[uv.x,uv.y]}
			check(s.snapshot()==root_snapshot,"same paused actual root and pressure state")
		frames.append({"tick":g.tick,"file":name,"sha256":FileAccess.get_sha256(p),"camera":str(transform),"fov":fov,"pixels":[1280,720],"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"draw_calls":draws,"primitives":tris,"native_scale":root.scaling_3d_scale,"taa":root.use_taa,"msaa":int(root.msaa_3d),"state":saved,"sward":root_snapshot,"pressure_witness":witness})
	RenderingServer.render_loop_enabled=false
	paused=false
	write_summary()
func run()->void:
	capture_dir=arg("--capture-dir");revision=arg("--source-sha");arm=arg("--plush-arm");candidate=arm=="positive"
	if capture_dir.is_empty() or revision.length()!=40 or arm not in ["stock","positive","negative"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var native:=DisplayServer.get_name()!="headless"
	check((not native) or (RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and is_equal_approx(root.scaling_3d_scale,1.0)),"actual native full-quality renderer when requested")
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	g.career.read_only=true
	eco=g.world.regional_upland_landscape.ground_ecology
	check(is_instance_valid(eco) and g.world.regional_profile is IrishMappedTerrain and g.state=="READY" and g.career.selected_id=="child_bike" and g.tire.freeze,"actual ordinary named mapped READY child")
	if failures>0:write_summary();quit(1);return
	check(is_instance_valid(eco.plush_sward)==candidate,"real runtime candidate matches exact arm")
	if failures>0:write_summary();quit(1);return
	g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value
	for i in 8:await physics_frame
	g.launch()
	for i in range(1,121):
		while g.tick<i:await physics_frame
		if g.tick!=i:check(false,"missed true physical tick");break
		record()
		if native and i in [40,80,120]:await native_frame()
		if failures>0:break
	check(rows.size()==120 and g.distance>.1 and g.stage_score>=0,"actual continuation 120 solver rows")
	if candidate:
		var q:=eco.plush_sward.snapshot()
		check(q.roots>1000 and q.refused==0 and common_changed==0,"actual populated stable near field, no denied cells")
		check(q.contact.contacts>0 and q.contact.stamps>0 and q.contact.uploads>0 and q.contact.airborne_writes==0,"actual positive ground manifold contact stamps and no airborne writes")
		if native:
			var visible:=false
			for frame in frames:
				if not frame.pressure_witness.is_empty() and frame.pressure_witness.visible:visible=true
			check(visible,"actual previous pressure contact uploaded and in real Skate camera")
	check(not native or frames.size()==3,"all actual matched native rolling screenshots")
	write_summary();quit(1 if failures>0 else 0)
