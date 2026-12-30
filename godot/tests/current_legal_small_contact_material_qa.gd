extends SceneTree
# Exact public legal natural small-tire source fixture, derived from actual previously repeated 675a271c. Real public UI and Space only;
# no direct target/physics/score/time/camera/state modification.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
var g:Node3D
var output:FileAccess
var checks:=0
var bad:=0
var launch_frame:=0
var last_tick:=-1
const REVISION="18837fd173b2529ee29340345fc80202096f698d"
const STOP_TICK:=1100
const FIRST_CONTACT_TICK:=546
var arm:=""
var out:=""
var headless:=true
var original_render:=true
var native_draws:=[]
var sampled_native:=false
var actual_rendered_ticks:Array[int]=[]
var actual_warm_draws:Array[Dictionary]=[]
var target:DescentTarget
var native_draw_error:=""
const DRAW_TICKS:=[526,534,542,546,550,558,566,574,590,606,622,650,690,730,770,810,850,890,930,970,1010,1050,1090]
const Fit=preload("res://scripts/impact_framing.gd")
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(p:Vector3)->Array:return v(p)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Dictionary:return {"origin":v(t.origin),"basis":[v(t.basis.x),v(t.basis.y),v(t.basis.z)]}
func record(kind:String,data:Dictionary,flush:=false)->void:
	if output==null:return
	output.store_line(JSON.stringify({"kind":kind,"data":data}))
	if flush:output.flush()
func key(down:bool)->InputEventKey:
	var e:=InputEventKey.new();e.pressed=down;e.keycode=KEY_SPACE;e.physical_keycode=KEY_SPACE
	return e
func shape_row(node:CollisionShape3D)->Dictionary:
	var s:=node.shape
	var data:Dictionary={"transform":tf(node.transform),"disabled":node.disabled,"class":s.get_class() if s!=null else ""}
	if s is BoxShape3D:data["size"]=v(s.size)
	elif s is CylinderShape3D or s is CapsuleShape3D:data["radius"]=s.radius;data["height"]=s.height
	elif s is SphereShape3D:data["radius"]=s.radius
	elif s is ConvexPolygonShape3D:
		var points:Array=[]
		for p in s.points:points.append(v(p))
		data["points"]=points
	return data
func shapes(node:Node)->Array:
	var out:Array=[]
	for n in node.get_children():
		if n is CollisionShape3D:out.append(shape_row(n))
	return out
func target_snapshot(full:=false)->Array:
	var out:Array=[]
	for t:Node in g.world.targets.get_children():
		if not t is DescentTarget:continue
		var actual:=t as DescentTarget
		var row:Dictionary={"id":actual.target_id,"kind":actual.kind,"catalog_id":actual.prop_catalog_id,"material_kind":actual.impact_material_kind(),"broken":actual.broken,"visible":actual.visible,"layer":actual.collision_layer,"mask":actual.collision_mask,"transform":tf(actual.global_transform),"mass":actual.prop_mass,"light_mass":actual.career_light_mass}
		if full:row["shapes"]=shapes(actual)
		if is_instance_valid(actual.light_body):
			row["light_body"]={"transform":tf(actual.light_body.global_transform),"mass":actual.light_body.mass,"parked":actual.light_body.parked,"layer":actual.light_body.collision_layer,"mask":actual.light_body.collision_mask}
			if full:row["light_body"]["shapes"]=shapes(actual.light_body)
		out.append(row)
	out.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id)
	return out
func body_row()->Dictionary:
	return {"tick":int(g.tick),"actual_physics_frame":Engine.get_physics_frames(),"launch_relative_physics_frame":Engine.get_physics_frames()-launch_frame,
		"actual_process_frame":Engine.get_process_frames(),"time":g.time,"time_scale":Engine.time_scale,"paused":paused,
		"distance":g.distance,"path":g.total_path,"tire":tf(g.tire.global_transform),"velocity":v(g.tire.linear_velocity),"angular_velocity":v(g.tire.angular_velocity),
		"world_life_clock":g.world.life_clock,"score":g.stage_score,"impact_count":g.impact_count,"fixed_hits":g.fixed_hit_count,"hits":g.career_hits.hits.duplicate(true),
		"audio_events":g.foley.audio_events,"state":g.state,"shots":g.shots,"run_id":g.run_id}
func projection(tr:Transform3D,box:AABB)->Dictionary:
	var cam:Camera3D=g.camera;var size:=cam.get_viewport().get_visible_rect().size
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 8:
		var p:=tr*box.get_endpoint(i)
		if cam.is_position_behind(p):return {}
		var q:=cam.unproject_position(p)/size
		if not q.is_finite():return {}
		lo=lo.min(q);hi=hi.max(q)
	return {"uv":[lo.x,lo.y,hi.x,hi.y],"whole":lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945,"height":hi.y-lo.y,"width":hi.x-lo.x}
func sha_bytes(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func effects()->Dictionary:
	var bursts:Array[Dictionary]=[]
	for b in get_nodes_in_group(ImpactSpectacle.GROUP):
		if not b is ImpactSpectacle:continue
		var reported:Dictionary=b.actual_chip_sprite.duplicate(true)
		var chips:Array[Dictionary]=[]
		var dust:Array[Dictionary]=[]
		for child in b.get_children():
			if not child is CPUParticles3D or child.mesh==null:continue
			var mat:Material=child.mesh.surface_get_material(0);var shader_path:="";var atlas:=""
			if mat is ShaderMaterial:
				shader_path=mat.shader.resource_path
				var key:="particle_atlas" if is_equal_approx(child.lifetime,1.10) else "chip_atlas"
				var tex:Variant=mat.get_shader_parameter(key)
				if tex is Texture2D:atlas=tex.resource_path
			var aabb:AABB=child.capture_aabb()
			var w:Dictionary={"actual_mesh":child.mesh.get_class(),"actual_source_atlas":atlas,"actual_shader":shader_path,"amount":child.amount,"life":child.lifetime,"scale_max":child.scale_amount_max,"emitting":child.emitting,"actual_aabb_size":vec(aabb.size),"base_size":vec(child.mesh.get_aabb().size),"seed":child.seed,"fixed_seed":child.use_fixed_seed,"actual_projection":projection(child.global_transform,aabb) if aabb.size.length()>0. else {}}
			if is_equal_approx(child.lifetime,1.10):dust.append(w)
			var type_ok:bool=child.mesh.get_class()==str(reported.get("type",""))
			var quantity_ok:bool=child.amount==int(reported.get("actual_particle_count",-1)) and is_equal_approx(child.scale_amount_max,float(reported.get("actual_scale_max",-1.)))
			var texture_ok:bool=(shader_path==str(reported.get("sprite_shader","")) and atlas==str(reported.get("source_atlas","")) and not atlas.is_empty()) if bool(reported.get("texture_only",false)) else not mat is ShaderMaterial and atlas.is_empty()
			if type_ok and quantity_ok and texture_ok:chips.append(w)
		var ring_shader:String=b.ring_material.shader.resource_path if is_instance_valid(b.ring_material) else ""
		bursts.append({"position":vec(b.global_position),"actual_age":b.age,"reported":reported,"semantic_chips":chips,"dust":dust,"ring_shader":ring_shader,"actual_ground_gust":b.textured_ground_gust})
	var shards:Array[Dictionary]=[]
	for p in get_nodes_in_group(MaterialShardFX.GROUP):
		if not p is MaterialShardFX:continue
		var m:Dictionary=p.snapshot()
		var bindings:Array[Dictionary]=[]
		for node in p.batches:
			var mm:MultiMesh=node.multimesh
			var mesh:Mesh=mm.mesh
			var mat:=mesh.surface_get_material(0) as StandardMaterial3D
			var arr:=mesh.surface_get_arrays(0);var visible:Array[Dictionary]=[]
			for i in mini(mm.visible_instance_count,5):
				var tr:Transform3D=node.global_transform*mm.get_instance_transform(i)
				visible.append({"position":vec(tr.origin),"rotation_basis":vec(tr.basis.x),"projected":projection(tr,mesh.get_aabb())})
			bindings.append({"mesh_type":mesh.get_class(),"geometry_sha256":sha_bytes(var_to_bytes(arr)),"vertices":arr[Mesh.ARRAY_VERTEX].size(),"normals":arr[Mesh.ARRAY_NORMAL].size(),"uv":arr[Mesh.ARRAY_TEX_UV].size(),"aabb_size":vec(mesh.get_aabb().size),"actual_texture":mat.albedo_texture.resource_path if is_instance_valid(mat) and is_instance_valid(mat.albedo_texture) else "","emission":mat.emission_enabled if is_instance_valid(mat) else true,"actual_visible":mm.visible_instance_count,"actual_allocated":mm.instance_count,"observed_instances":visible})
		m["bindings"]=bindings;shards.append(m)
	return {"actual_bursts":bursts,"actual_medium_shards":shards}
func body_clear(b:RigidBody3D)->bool:
	var cam:Camera3D=g.camera
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1|2|4|8)
	var hit:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.get("collider")==b
func saves()->Dictionary:
	var ret:Dictionary={}
	for p:String in ["user://descent_career_v2.cfg","user://descent_scores.cfg","user://tirechaos-settings.cfg"]:
		ret[p]=FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "absent"
	return ret
func snapshot_body(b:RigidBody3D)->Dictionary:return {"transform":tf(b.global_transform),"velocity":v(b.linear_velocity),"spin":v(b.angular_velocity),"mass":b.mass,"frozen":b.freeze}
func fragments()->Array[Dictionary]:
	var list:Array[Dictionary]=[]
	for b in g.world.debris.get_children():
		if not b is RigidBody3D:continue
		var m:=snapshot_body(b)
		var board_bound:=false
		for child in b.get_children():
			if child is MeshInstance3D and is_instance_valid(target) and is_instance_valid(target.light_body) and child.material_override==target.light_body.board:board_bound=true
		m.merge({"actual_name":str(b.name),"actual_instance_id":str(b.get_instance_id()),"actual_parent_is_world_debris":b.get_parent()==g.world.debris,"actual_collision_layer":b.collision_layer,"actual_collision_mask":b.collision_mask,"actual_shapes":shapes(b),"actual_source_carton_board_bound":board_bound})
		list.append(m)
	return list
func by_id(rows:Array)->Dictionary:
	var d:Dictionary={}
	for p in rows:d[str(p.actual_instance_id)]=p
	return d
func released_carton_panels(prior:Array,after:Array)->Array[Dictionary]:
	var before_ids:=by_id(prior);var out_panels:Array[Dictionary]=[]
	for p:Dictionary in after:
		if not before_ids.has(str(p.actual_instance_id)):out_panels.append(p)
	return out_panels
func visual_source()->Dictionary:
	var spec:Dictionary=g.effective_spec()
	var f:=Fit.projected(g.camera,g.tire.global_position,g.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=f.bounds
	var tp:Dictionary={}
	var clear:=false
	if is_instance_valid(target) and is_instance_valid(target.light_body) and not target.broken:
		var b:=target.light_body
		for child in b.get_children():
			if child is CollisionShape3D and child.shape!=null:
				tp=projection(child.global_transform,child.shape.get_debug_mesh().get_aabb());break
		clear=body_clear(b)
	return {"camera":tf(g.camera.global_transform),"manual":g.camera.manual,"shot":g.camera.shot,"fov":g.camera.fov,"lens":g.camera.lens_snapshot(),"actual_lens_fx":g.lens_fx.snapshot() if not headless and is_instance_valid(g.lens_fx) else {},"tire_bounds":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"tire_whole":f.full,"tire_line_clear":body_clear(g.tire),"target_projection":tp,"target_line_clear":clear,"target_broken":target.broken}
func sampled_draw_tick(tick:int)->bool:
	# Source simulation/process unchanged. Actual contiguous scene draws
	# 510..622 inclusive, then each declared still has eight preceding
	# contiguous actual warm draws. No fake view, no altered TAA or Q preset.
	if tick>=510 and tick<=622:return true
	for t:int in DRAW_TICKS:
		if t>622 and tick>=t-8 and tick<=t:return true
	return false
func expected_warm_ticks()->Array[int]:
	var expected:Array[int]=[]
	for t in range(1,STOP_TICK+1):
		if sampled_draw_tick(t):expected.append(t)
	return expected
func native_draw()->void:
	if headless or not is_instance_valid(g) or not is_instance_valid(target) or g.state!="RUNNING":return
	var tick:=int(g.tick)
	if sampled_native:
		if not RenderingServer.render_loop_enabled:return
		var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		if not sampled_draw_tick(tick) or actual_rendered_ticks.has(tick) or calls<=0 or primitives<=0 or root.get_camera_3d()!=g.camera or not root.use_taa or not is_equal_approx(root.scaling_3d_scale,1.) or root.msaa_3d!=Viewport.MSAA_2X:
			native_draw_error="actual sampled warm draw/camera/quality mismatch at tick %d"%tick;return
		var tex_size:=root.get_texture().get_size()
		if tex_size!=Vector2(960,540):native_draw_error="actual sampled root texture size mismatch";return
		actual_rendered_ticks.append(tick)
		var warm:Dictionary={"tick":tick,"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_draw_calls":calls,"actual_primitives":primitives,"actual_root_texture_size":[tex_size.x,tex_size.y],"actual_root_taa":root.use_taa,"actual_root_scale":root.scaling_3d_scale,"actual_root_msaa":root.msaa_3d,"actual_source_camera_current":root.get_camera_3d()==g.camera}
		actual_warm_draws.append(warm);record("native_warm_draw",warm,true)
	if tick not in DRAW_TICKS:return
	for old in native_draws:
		if int(old.tick)==tick:return
	var im:=root.get_texture().get_image()
	var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if im==null or im.is_empty() or im.get_size()!=Vector2i(960,540) or calls<=0 or primitives<=0:
		native_draw_error="actual native unresized frame invalid %d"%tick;return
	var p:=out.path_join("tick_%04d.png"%tick)
	if im.save_png(p)!=OK:native_draw_error="actual native PNG write failed";return
	var row:Dictionary={"tick":tick,"actual_body":body_row(),"actual_camera":visual_source(),"actual_effects":effects(),"actual_fragments":fragments(),"name":p.get_file(),"sha256":FileAccess.get_sha256(p),"size":[im.get_width(),im.get_height()],"actual_draw_calls":calls,"actual_primitives":primitives}
	native_draws.append(row);record("native_draw",row,true)
func stop(code:int)->void:
	if sampled_native and RenderingServer.frame_post_draw.is_connected(native_draw):RenderingServer.frame_post_draw.disconnect(native_draw)
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close()
	RenderingServer.render_loop_enabled=original_render
	print("NATURAL SMALL LEGAL HARD CONTACT checks=",checks," errors=",bad," raster_error=",native_draw_error)
	quit(code if bad==0 else 1)
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	var revision:=""
	var trace_path:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--review-arm="):arm=a.trim_prefix("--review-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	headless="--review-physics-only" in args
	sampled_native="--review-native-still-window" in args
	if sampled_native and headless:quit(2);return
	var allowed:PackedStringArray=["--v04-world-preview"]
	if arm!="stock":allowed.append("--impact-material-only")
	if arm in ["textured","scope-negative","dust-negative"]:allowed.append("--impact-textured-dust")
	if arm=="scope-negative":allowed.append("--no-impact-material-only")
	if arm=="dust-negative":allowed.append("--no-impact-textured-dust")
	if headless:allowed.append("--review-physics-only")
	if sampled_native:allowed.append("--review-native-still-window")
	var bare:PackedStringArray=[]
	for a in args:
		if not a.contains("="):bare.append(a)
	bare.sort();allowed.sort()
	if revision!=REVISION or arm not in ["stock","scope","textured","scope-negative","dust-negative"] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or headless!=(DisplayServer.get_name()=="headless") or Engine.physics_ticks_per_second!=120 or bare!=allowed or args.size()!=allowed.size()+5 or "--trace-stride=1" not in args:quit(2);return
	if not headless and (RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	var scope:=arm in ["scope","textured","dust-negative"];var dust:=arm=="textured"
	var setup:Dictionary={"arm":arm,"runtime_revision":REVISION,"engine":Engine.get_version_info(),"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_gpu":RenderingServer.get_video_adapter_name(),"headless":headless,"sampled_native":sampled_native,"cli":Array(args),"scope":ImpactContactAtlas.scoped_impact_only_active(),"dust":ExperimentalFeatures.runtime_requested(&"impact_textured_dust"),"shared_surface":SurfaceParticleAtlas.enabled(),"shared_shards":MaterialShardFX.enabled(),"shared_atlas":ImpactContactAtlas.enabled(),"save_before":saves()}
	record("setup",setup,true)
	check(setup.scope==scope and setup.dust==dust and not setup.shared_surface and not setup.shared_shards and not setup.shared_atlas,"actual distinct reversible desktop arms")
	if bad:stop(2);return
	# Existing actual route kept exact: no QA settings, no camera edit, no
	# repositioning or stage state, ordinary default source renderer policy.
	# Native only skips raster before predeclared window, never physics.
	if not headless:RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 5:await physics_frame
	var profile:RegionalTerrainScale=g.world.regional_profile
	check(Array(WorldPreviewProfile.selected())==FLAGS and profile!=null and profile.stage==0 and profile.dimensions()==Vector2(1440,960),"actual same official map and all 19 flags")
	check(g.state=="READY" and g.next_gen_career and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.shots==5 and g.run_id==0 and g.stage_score==0 and g.career_hits.hits.is_empty() and g.slow_enabled,"actual fresh career and ordinary default cinema")
	check(g.tire.position.distance_to(Vector3(-12,144.323715209961,0))<.001 and g.power_slider.max_value==13.0,"actual fresh map spawn and legal max")
	check(g.trace.file!=null and g.trace.path==trace_path,"actual existing LabTrace started")
	for t in g.world.targets.get_children():
		if t is DescentTarget and t.target_id=="B0-SITE-07":target=t;break
	check(is_instance_valid(target) and is_instance_valid(target.light_body) and not target.broken and is_equal_approx(target.light_body.mass,.18),"actual same named authored mass target")
	if bad:stop(4);return
	g.power_slider.value=g.power_slider.max_value;g.aim_slider.value=0.
	check(g.power_slider.value==13.0 and g.aim_slider.value==0.,"actual public UI values")
	record("before",{"world_flags":Array(WorldPreviewProfile.selected()),"spawn":v(g.tire.position),"aim":g.aim_slider.value,"power":g.power_slider.value,"physics_hz":Engine.physics_ticks_per_second,"slow_enabled":g.slow_enabled,"targets":target_snapshot(true)},true)
	launch_frame=Engine.get_physics_frames()
	root.push_input(key(true),true);root.push_input(key(false),true)
	check(g.state=="RUNNING" and g.run_id==1 and g.shots==4 and not g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),13.0) and g.tick==0,"actual one public Space at legal launch tick0")
	record("launch",body_row(),true)
	if bad:stop(4);return
	if not headless:RenderingServer.frame_post_draw.connect(native_draw)
	var first_hit:Dictionary={}
	var prior_fragments:Array[Dictionary]=[]
	var prefix:Array[int]=[]
	var prefix_ok:=true
	last_tick=0
	for i in STOP_TICK+10:
		await physics_frame
		if g.tick!=last_tick:
			if g.tick!=last_tick+1:check(false,"missing actual consecutive solver tick "+str(g.tick))
			last_tick=g.tick
			var row:=body_row()
			record("tick",row,g.tick%120==0 or g.state!="RUNNING")
			if g.tick>=56 and g.tick<=528 and g.tick%8==0:
				prefix.append(g.tick);prefix_ok=prefix_ok and Engine.time_scale==1.0 and not paused and g.distance>=4.0
			if g.tick in DRAW_TICKS:
				var all_fragments:=fragments()
				record("source_view",{"tick":int(g.tick),"physical":row,"camera":visual_source(),"fragments":all_fragments},true)
				if g.tick==542:prior_fragments=all_fragments
		if not headless:
			if sampled_native:RenderingServer.render_loop_enabled=sampled_draw_tick(int(g.tick)+1)
			elif g.tick>=510:RenderingServer.render_loop_enabled=true
		if first_hit.is_empty() and not g.career_hits.hits.is_empty():
			var after_fragments:=fragments()
			first_hit={"row":body_row(),"target":str(g.career_hits.hits.keys()[0]),"targets":target_snapshot(),"fragments":after_fragments,"preexisting_fragments":prior_fragments,"released_panels":released_carton_panels(prior_fragments,after_fragments)}
			record("first_hit",first_hit,true)
		if g.state!="RUNNING" or g.tick>=STOP_TICK:break
	check(prefix.size()==60 and prefix.front()==56 and prefix.back()==528 and prefix_ok,"same predeclared legal physical prefix")
	check(not first_hit.is_empty() and first_hit.row.tick==FIRST_CONTACT_TICK and first_hit.target=="B0-SITE-07","actual exact prior genuine first hit tick and target")
	if not first_hit.is_empty():
		var entry:Dictionary=first_hit.row.hits[first_hit.target]
		check(entry.category=="BROKEN TARGET" and is_equal_approx(entry.evidence_ns,.942404806613922) and is_equal_approx(entry.speed_mps,7.65817308425903) and first_hit.row.score==320 and first_hit.row.audio_events==2,"actual original solver impulse, speed, score and audio")
		var earlier:Dictionary=by_id(first_hit.preexisting_fragments)
		var later:Dictionary=by_id(first_hit.fragments)
		var panels:Array=first_hit.released_panels
		var kept:=earlier.size()==4 and later.size()==10 and earlier.keys().all(func(id):return later.has(id) and later[id]==earlier[id])
		var panel_valid:=panels.size()==6 and panels.all(func(p):return str(p.actual_name).begins_with("Fragment_") and p.actual_parent_is_world_debris and p.actual_source_carton_board_bound and p.actual_collision_layer==8 and p.actual_collision_mask==15 and p.actual_shapes.size()==1 and p.actual_shapes[0]["class"]=="BoxShape3D")
		check(kept and panel_valid and target.broken,"actual six new identity-distinct original carton panels; four earlier debris bodies exactly retained")
	check(g.state=="RUNNING" and g.tick==STOP_TICK and saves()==setup.save_before,"actual bounded live source route, no persistent changes")
	if not headless:
		check(native_draw_error.is_empty() and native_draws.size()==DRAW_TICKS.size(),"actual predeclared draw frames only")
		if sampled_native:check(actual_rendered_ticks==expected_warm_ticks() and actual_warm_draws.size()==actual_rendered_ticks.size(),"actual complete sampled draw/warm schedule, no missing draw")
	record("result",{"checks":checks,"failures":bad,"last":body_row(),"save_after":saves(),"native_draw_count":native_draws.size(),"native_warm_draw_count":actual_warm_draws.size(),"sampled_native":sampled_native,"native_draw_error":native_draw_error,"art_accepted":false},true)
	stop(int(bad>0))
