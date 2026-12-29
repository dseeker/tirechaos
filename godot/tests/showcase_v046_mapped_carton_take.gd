extends SceneTree
## Exact v046 QA-only staged precontact tire; actual source mapped Ireland,
## physical carton, released public Skate camera. Native source render only.
const Fit=preload("res://scripts/impact_framing.gd")
const Route=preload("res://tests/showcase_v046_carton_route.gd")
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const FPS:=30
const N:=150
const SPEED:=110./3.6 # disclosed staged high-speed candidate; threshold unchanged
var g:Node3D
var target:DescentTarget
var target_body:CareerLightCarton
var target_id:=""
var target_position:=Vector3.ZERO
var target_basis:=Basis.IDENTITY
var out:=""
var trace_path:=""
var source:=""
var tag:=""
var route_only:=false
var candidate_review:=false
var public_tag_verified:=false
var flags:Array=[]
var errors:Array[String]=[]
var rows:Array[Dictionary]=[]
var initial_pose:Array=[]
var initial_vel:Array=[]
var initial_spin:Array=[]
var target_witness:Dictionary={}
var fragment_refs:Dictionary={}
var fragment_metrics:Dictionary={}
var pre_debris_id:=0
var last_debris_id:=0
var previous_target_broken:=false
var event:Dictionary={}
var actual_quality:Dictionary={}
var settings_values:Dictionary={}
var clock:=Clock.new()
var original_render:=true
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func need(ok:bool,msg:String)->bool:
	if not ok:errors.append(msg);printerr(msg)
	return ok
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func pose(b:RigidBody3D)->Array:return [vec(b.global_position),vec(b.global_basis.x),vec(b.global_basis.y),vec(b.global_basis.z)]
func state()->Dictionary:return {"body":pose(g.tire),"velocity":vec(g.tire.linear_velocity),"spin":vec(g.tire.angular_velocity),"time":g.time,"score":g.stage_score,"hits":g.career_hits.hits.keys(),"target":pose(target_body),"target_velocity":vec(target_body.linear_velocity),"parked":target_body.parked,"target_broken":target.broken}
func events()->Array[Dictionary]:
	var a:Array[Dictionary]=[]
	if FileAccess.file_exists(trace_path):
		for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
			var x=JSON.parse_string(l)
			if x is Dictionary:a.append(x)
	return a
func finish(code:int)->void:
	if is_instance_valid(g) and g.trace.file!=null:g.trace.close()
	var doc:Dictionary={"format":1,"source_commit":source,"release_tag":tag,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"quality":"Ultra / native","quality_actual":actual_quality,"settings":settings_values,"flags":flags,"scene":"res://scenes/descent_next_gen.tscn","world":"Irish mapped foothills","tire":"suv","camera":"skate","camera_type":"skate","seed":1234,"staged":true,"initial_pose":initial_pose,"initial_velocity":initial_vel,"initial_spin":initial_spin,"fps":FPS,"frame_size":[1280,720],"frames":rows,"event":event,"trace":{"path":"runtime.jsonl","sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else ""},"expected_class":"mapped-carton-impact","actual_target":target_witness,"actual_fragments":fragment_metrics,"lens_effects":LensObserver.aggregate(rows),"diagnostics":{"errors":errors,"headless_route_only":route_only,"actual_capture_clock":clock.snapshot() if not route_only else {}},"technical_gate_passed":code==0 and not route_only and errors.is_empty(),"editorial_accepted":false,"availability":"candidate" if route_only or candidate_review else "released","public_release_tag_verified":public_tag_verified,"public_media_eligible":not route_only and not candidate_review and public_tag_verified,"camera_timing":"actual released public manual Skate; fixed editor capture cadence, no source time-scale override"}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-proof.json" if route_only else "capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(doc,"\t")+"\n")
		else:errors.append("capture manifest write failed")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g) and g.career!=null:g.career.cancel()
	print("V046 MAPPED CARTON ","PASS" if code==0 and errors.is_empty() else "REJECT"," route_only=",route_only," frames=",rows.size()," event=",event," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func setup()->bool:
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	var p:CareerProgress=g.career.progress;p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	if not need(g.career.read_only and g._career_set_stage(0,CareerProgress.Mode.MASTERY),"Actual read-only eligible stage"):return false
	g._select_tire(6);await ticks(6)
	if not need(g.career.selected_id=="suv" and g.state=="READY" and g.world.regional_profile is IrishMappedTerrain and g.trace.file!=null,"Actual source-mapped Irish world, eligible SUV, real trace"):return false
	var chosen:=Route.choose(g)
	if not need(not chosen.is_empty(),"Actual source registered light-carton first swept route"):return false
	target=chosen.target;target_id=target.target_id;target_body=target.light_body;target_position=target_body.global_position;target_basis=target_body.global_basis
	target_witness={"id":target_id,"actual_target_mass_kg":target_body.mass,"actual_target_pose":pose(target_body),"source_world":g.world.regional_profile.get_script().resource_path,"actual_source_light_carton":target_body is CareerLightCarton,"source_sweep_safe":chosen.safe,"source_sweep_unsafe":chosen.unsafe,"source_sweep_first_named":true,"planned_sun_side_dot":chosen.planned_sun_side_dot,"preflight_only":true,"stats":chosen.stats,"actual_carton_source_art":false}
	if not route_only:
		var material:=target_body.board as ShaderMaterial
		if not need(CartonSurfaceArt.enabled() and material!=null and material.shader==CartonSurfaceArt.SHADER,"Actual released real cardboard material bound"):return false
		var maps:Dictionary={}
		for n in ["paper_color","paper_normal","paper_roughness","print_ink"]:
			var tex=material.get_shader_parameter(n)
			if not need(tex is Texture2D,"Actual bound source carton map "+n):return false
			maps[n]=tex.resource_path
		target_witness["actual_carton_source_art"]=true;target_witness["source_maps"]=maps
	for i in 8:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
	if not need(g.camera.manual==DescentCamera.Shot.SKATE,"Actual released public C Skate selected"):return false
	g.aim_slider.value=fposmod(float(chosen.heading_deg)+90.,360.)
	g.power_slider.value=g.power_slider.max_value;g.launch()
	if not need(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty(),"Actual source legal launch, zero scored hit before staged position"):return false
	var pos:Vector3=chosen.start;var v:Vector3=chosen.tangent*SPEED;var h:=deg_to_rad(float(chosen.heading_deg));var basis:=Basis(Vector3.UP,-h);var spec:Dictionary=g.effective_spec()
	var spin:=basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(spec.radius)))
	# Only the declared initial tire transform, velocity and spin are staged.
	# Do not move or unpark target directly; released actual region proximity
	# and tire physics activate it. Do not write camera state or time scale.
	g.tire.freeze=true;g.tire.global_transform=Transform3D(basis,pos);g.last_position=pos;g.last_x=pos.x
	g.world.sync_region(pos,v)
	g.tire.freeze=false;g.tire.linear_velocity=v;g.tire.angular_velocity=spin;g.tire.sleeping=false
	initial_pose=pose(g.tire);initial_vel=vec(g.tire.linear_velocity);initial_spin=vec(g.tire.angular_velocity)
	pre_debris_id=g.debris_id;last_debris_id=pre_debris_id
	return true
func _fragments()->Array[Dictionary]:
	# Source creates exactly the light-carton panels as consecutively named
	# world.debris fragments during the actual recorded named contact.
	if target.broken and not previous_target_broken:
		if g.last_career_prop_impact.get("target","")==target_id and g.debris_id-last_debris_id==CareerLightCarton.panels().size():
			for i in range(last_debris_id+1,g.debris_id+1):
				var b:=g.world.debris.get_node_or_null("Fragment_%d"%i) as RigidBody3D
				if not is_instance_valid(b):continue
				var k:=str(b.name);fragment_refs[k]=b;fragment_metrics[k]={"mass_kg":b.mass,"first_position":vec(b.global_position),"first_velocity":vec(b.linear_velocity),"max_displacement_m":0.,"max_speed_mps":0.,"visible_frames":0,"height_px_peak":0.,"resident_below_terrain_frames":0,"unresident_below_terrain_frames":0,"visible_below_terrain_frames":0,"min_real_ground_clearance_m":999999.}
		previous_target_broken=true
	last_debris_id=g.debris_id
	var a:Array[Dictionary]=[]
	for k in fragment_refs:
		var b:RigidBody3D=fragment_refs[k]
		if not is_instance_valid(b):continue
		var f:Dictionary=fragment_metrics[k];var first:Vector3=Vector3(f.first_position[0],f.first_position[1],f.first_position[2]);var px:=0.
		for c in b.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D:
				var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var all_in_front:=true
				for x:float in [-1.,1.]:
					for y:float in [-1.,1.]:
						for z:float in [-1.,1.]:
							var corner:Vector3=c.global_transform*(c.shape.size*.5*Vector3(x,y,z))
							if g.camera.is_position_behind(corner) or -g.camera.to_local(corner).z<=g.camera.near:all_in_front=false;continue
							var projected:Vector2=g.camera.unproject_position(corner);lo=lo.min(projected);hi=hi.max(projected)
				if all_in_front and lo.is_finite() and hi.is_finite():
					var visible_box:=Rect2(lo,hi-lo).intersection(root.get_visible_rect())
					if visible_box.has_area():px=maxf(px,visible_box.size.y)
		var visible:bool=g.camera.is_position_in_frustum(b.global_position) and px>=4. and px<=root.get_visible_rect().size.y
		var bp:Vector3=b.global_position;var clearance:float=bp.y-g.world.height(bp.x,bp.z)
		var resident:bool=g.world.regional_stream.fine.has(g.world.regional_stream._key(bp))
		f.min_real_ground_clearance_m=minf(f.min_real_ground_clearance_m,clearance)
		if clearance< -1.:
			if resident:f.resident_below_terrain_frames+=1
			else:f.unresident_below_terrain_frames+=1
			if visible:f.visible_below_terrain_frames+=1
		f.max_displacement_m=maxf(f.max_displacement_m,bp.distance_to(first));f.max_speed_mps=maxf(f.max_speed_mps,b.linear_velocity.length());f.height_px_peak=maxf(f.height_px_peak,px)
		if visible:f.visible_frames+=1
		a.append({"id":k,"position":vec(bp),"velocity":vec(b.linear_velocity),"visible_projected":visible,"height_px":px,"actual_ground_clearance_m":clearance,"actual_collision_tile_resident":resident})
	return a
func target_height_px(camera:Camera3D)->float:
	var lo:=INF;var hi:=-INF
	for x:float in [-1.,1.]:
		for y:float in [-1.,1.]:
			for z:float in [-1.,1.]:
				var p:=target_position+target_basis*(CareerLightCarton.SIZE*.5*Vector3(x,y,z))
				if not camera.is_position_behind(p):
					var py:=camera.unproject_position(p).y;lo=minf(lo,py);hi=maxf(hi,py)
	return hi-lo if is_finite(lo) and is_finite(hi) else 0.
func row(i:int)->bool:
	var camera:Camera3D=g.camera;var spec:Dictionary=g.effective_spec();var p:Vector3=g.tire.global_position
	var fit:=Fit.projected(camera,p,g.tire.global_basis,float(spec.radius),float(spec.width))
	var ray:=PhysicsRayQueryParameters3D.create(camera.global_position,p,1|2|4,[g.tire.get_rid()]);var clear:bool=g.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var fx:Array=[]
	for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
		if burst is ImpactSpectacle and not burst.actual_chip_sprite.is_empty():fx.append(burst.actual_chip_sprite.duplicate(true))
	var r:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":[vec(camera.global_position),vec(camera.global_basis.x),vec(camera.global_basis.y),vec(camera.global_basis.z)],"camera_fov":camera.fov,"observation":{"position":vec(p),"speed_mps":g.tire.linear_velocity.length(),"velocity":vec(g.tire.linear_velocity),"spin":vec(g.tire.angular_velocity),"full_frame":fit.full,"height_ratio":fit.bounds.size.y,"line_clear":clear,"camera_actual":"SKATE CAM" if g.camera.shot==DescentCamera.Shot.SKATE else "OTHER","camera_clearance_m":camera.global_position.y-g.world.height(camera.global_position.x,camera.global_position.z),"target_initial_projected":camera.is_position_in_frustum(target_position),"target_initial_height_px":target_height_px(camera),"target_broken":target.broken,"target_parked":target_body.parked,"actual_fragments":_fragments(),"impact_chip_source":fx,"actual_score":g.stage_score,"hits":g.career_hits.hits.keys()},"lens_effects":LensObserver.read(camera,g.lens_fx,g.camera.lens.snapshot())}
	if not route_only:
		var im:=root.get_texture().get_image();var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"Actual 720p source native frame"):return false
		var fn:="frame_%04d.png"%i
		if not need(im.save_png(out.path_join(fn))==OK,"Actual frame write"):return false
		r.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[im.get_width(),im.get_height()],"draw_calls":draws,"primitives":primitives})
	rows.append(r);return true
func verify()->bool:
	if not need(rows.size()==N,"Complete actual 150-frame route"):return false
	var hits:Array=[];var release:Dictionary={};var first_hit:Dictionary={};var active:Dictionary={};var fx_actual:=false
	for e in events():
		var d:Dictionary=e.get("data",{})
		if e.event=="career_hit" and hits.is_empty():first_hit=e
		if e.event=="career_hit":hits.append(e)
		if e.event=="regional_carton_active" and d.get("target","")==target_id:active=e
		if e.event=="career_light_carton_impact" and d.get("target","")==target_id and d.get("direct",false):release=e
		if e.event=="impact_spectacle" and d.has("actual_bound_chip_mesh") and not release.is_empty() and abs(int(e.physics_tick)-int(release.physics_tick))<=4:
			var actual:Dictionary=d.actual_bound_chip_mesh;fx_actual=actual.get("texture_only",false) and actual.get("visual_only",false) and actual.has("source_atlas") and actual.has("sprite_shader") and not bool(actual.get("shadow_casting",true))
	if not need(not first_hit.is_empty() and first_hit.data.target==target_id and first_hit.data.speed_mps>=25. and first_hit.data.evidence_ns>0. and str(first_hit.data.evidence_type) in ["solver_manifold","solver_body_delta"] and not release.is_empty() and not active.is_empty(),"Actual first named solver hit at >=90 km/h, stock source activation and light-carton release"):return false
	var d:Dictionary=release.data
	need(absf(float(d.fragment_mass_kg)-CareerLightCarton.MASS)<.0001 and absf(float(d.fragment_momentum_error_ns))<.01 and fragment_refs.size()==CareerLightCarton.panels().size(),"Actual six causal panels preserve stock source mass/momentum; no fake fragment")
	event={"name":"career_hit","seq":int(first_hit.seq),"physics_tick":int(first_hit.physics_tick)}
	need(rows.front().physics_tick<=event.physics_tick and event.physics_tick<=rows.back().physics_tick,"Actual named contact in raw take window")
	var qualified:=0;var mass:=0.
	for f in fragment_metrics.values():
		mass+=float(f.mass_kg)
		need(int(f.resident_below_terrain_frames)<=1 and int(f.visible_below_terrain_frames)==0,"Actual panel must not visibly or while resident fall through source terrain: "+str(f))
		if f.max_displacement_m>=.4 and f.max_speed_mps>=2. and f.visible_frames>=3 and f.height_px_peak>=4.:qualified+=1
	need(absf(mass-CareerLightCarton.MASS)<.0001 and qualified>=3,"Actual displaced moving visible source carton pieces ≥3")
	var full:=0;var close:=0;var safe:=0;var pair:=0;var camera_frames:=0;var uniq:Dictionary={}
	for r in rows:
		var o:Dictionary=r.observation
		if o.full_frame and o.line_clear:full+=1
		if o.height_ratio>=.10 and o.height_ratio<=.90:close+=1
		if o.camera_actual=="SKATE CAM":camera_frames+=1
		if o.camera_clearance_m>.25 and is_equal_approx(r.time_scale,1.):safe+=1
		if o.target_initial_projected and o.target_initial_height_px>=7. and o.full_frame and abs(int(r.physics_tick)-int(event.physics_tick))<=28:pair+=1
		if not route_only:uniq[r.sha256]=true
	need(camera_frames>=135 and pair>=5 and full>=113 and close>=90 and safe>=135,"Actual logical public Skate moving close framing and near-contact pair")
	if not route_only:
		var lens:=LensObserver.aggregate(rows)
		need(clock.complete(N) and uniq.size()>=147 and fx_actual and lens.distortion.active and lens.chromatic_aberration.active and lens.film_noise.active,"Actual fixed native sequence and bound source contact/Skate optics")
	return errors.is_empty()
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		elif a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		elif a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
		elif a=="--showcase-headless-route-proof":route_only=true
		elif a=="--candidate-review":candidate_review=true
		elif a=="--showcase-public-release-verified":public_tag_verified=true
		elif a.begins_with("--"):flags.append(a)
	if source!="7ef186d38c6960791298cf261cbce48453a2468e" or tag!="v0.4.6-preview" or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or Engine.physics_ticks_per_second!=120 or route_only!=(DisplayServer.get_name()=="headless") or "--irish-mapped-foothills" not in flags or "--real-carton-material" not in flags or "--capture-mode" not in flags or "--v04-world-preview" not in flags:quit(2);return
	if not route_only and (candidate_review==public_tag_verified):quit(2);return
	if route_only and public_tag_verified:quit(2);return
	if not route_only and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",3,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate()
	if not await setup():finish(4);return
	actual_quality={"profile":int(settings.values.quality),"render_scale":root.scaling_3d_scale,"msaa_3d":int(root.msaa_3d),"taa":root.use_taa,"actual_experimental_state":ExperimentalFeatures.snapshot(settings.experimental_values),"actual_world_preview_flags":WorldPreviewProfile.selected(),"actual_source_sun_direction":vec(g.world.sky_sun_direction)}
	if not route_only:
		var actual_sun:DirectionalLight3D
		for child in g.world.get_children():
			if child is DirectionalLight3D:actual_sun=child;break
			# Never choose the separate Garage SubViewport showroom sun.
		if not need(is_instance_valid(actual_sun) and actual_sun.shadow_contact_shadows_allow,"Actual gameplay world directional source light/contact shadow policy"):finish(4);return
		actual_quality["actual_sun"]={"node":str(g.world.get_path_to(actual_sun)),"lux":actual_sun.light_intensity_lux,"direction":vec(actual_sun.global_basis.z),"contact_shadows":actual_sun.shadow_contact_shadows_allow,"angular_distance":actual_sun.light_angular_distance}
		for layer in root.find_children("*","CanvasLayer",true,false):
			if not layer is CinematicLensFX:layer.visible=false
		var before:=state();paused=true;RenderingServer.render_loop_enabled=true
		if not need(clock.begin(),"Actual source editor capture clock"):finish(4);return
		for i in Clock.WARM_LIMIT:
			await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
			if clock.ready():break
		if not need(clock.ready() and state()==before,"Actual paused render preflight with unchanged physical state"):finish(4);return
		paused=false
	for i in N:
		await process_frame
		if not route_only:
			var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw
			if not need(clock.complete_frame(witness,false),"Actual native postdraw cadence"):break
		if not row(i):break
	g.trace.close();var ok:=verify();finish(0 if ok else 1)
