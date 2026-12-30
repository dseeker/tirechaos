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
const REVISION="dd07b04f681842775796edee46d57fba90e19275"
const STOP_TICK:=1100
const FIRST_CONTACT_TICK:=546
var arm:=""
var out:=""
var headless:=true
var target:DescentTarget
const DRAW_TICKS:=[526,534,542,546,550,558,566,574,590,606,622,650,690,730,770,810,850,890,930,970,1010,1050,1090]
const DRY_VIEW_TICKS:=[120,136,144,156,172,188,204,220,236,252,268,284,300,316,332,348,364,380,396,406,420]
const Fit=preload("res://scripts/impact_framing.gd")
class PhaseProbe:
	extends Node
	var callback:Callable
	func _physics_process(_delta:float)->void:
		if callback.is_valid():callback.call()
var phase_probes:Array[PhaseProbe]=[]
var phase_active:=false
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
func actual_ground_observation()->Dictionary:
	var best:Dictionary={}
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=0. or not m.point.is_finite() or not m.velocity.is_finite():continue
		if best.is_empty() or float(m.impulse)>float(best.impulse):best=m
	var current:String=g.world.surface_kind(g.tire.global_position.x,g.tire.global_position.z)
	var stats:Dictionary=g.terrain_fx.dry_grit_snapshot()
	if best.is_empty():return {"current_surface":current,"actual_terrain_positive":false,"actual_source":{},"stats":stats}
	var p:Vector3=best.point;var n:Vector3=g.world.normal_at(p.x,p.z);var velocity:Vector3=best.velocity
	var dt:=float(best.get("dt",0.))
	var impulse:=float(best.impulse)
	return {"current_surface":current,"actual_terrain_positive":true,"actual_source":{"position":v(p),"normal":v(n),"terrain_kind":g.world.surface_kind(p.x,p.z),"actual_impulse_ns":impulse,"actual_solver_dt":dt,"actual_load_ratio":impulse/maxf(.0001,g.tire.mass*9.82*dt),"actual_speed_mps":velocity.slide(n).length(),"actual_slip_mps":maxf(0.,float(best.slip)),"actual_mass_kg":g.tire.mass,"actual_width_m":float(g.effective_spec().width),"actual_radius_m":float(g.effective_spec().radius),"actual_wetness":0.0},"actual_ground_in_lake":g.world.in_lake(p.x,p.z),"actual_outside":g.world.outside_map(g.tire.global_position),"stats":stats}
func actual_all_ground_support()->Dictionary:
	# Separate read-only diagnostic: actual individual Jolt manifold source
	# entries, not the formal deformation patch clustering. Keep strongest
	# existing witness unchanged; sum only genuine same-world terrain,
	# dry DIRT point and source ground-facing contact below the tire.
	var samples:Array[Dictionary]=[]
	var eligible:Array[int]=[]
	var sum_j:=0.;var peak_j:=0.;var common_dt:=0.
	var center:Vector3=g.tire.global_position
	var actual_surface:Node=g.world.surface
	for i in g.tire.surface_manifolds.size():
		var m:Dictionary=g.tire.surface_manifolds[i]
		var col:Node=m.get("collider") as Node
		var point:Vector3=m.point;var velocity:Vector3=m.velocity
		var impulse:=float(m.impulse);var dt:=float(m.get("dt",0.))
		if not point.is_finite() or not velocity.is_finite() or not is_finite(impulse) or not is_finite(dt):continue
		var same:=is_instance_valid(col) and col==actual_surface
		var kind:String=g.world.surface_kind(point.x,point.z)
		var n:Vector3=g.world.normal_at(point.x,point.z)
		var below:float=(point-center).dot(n)
		var lake:bool=g.world.in_lake(point.x,point.z)
		var outside:bool=g.world.outside_map(center)
		var qualifies:=same and impulse>0. and dt>0. and kind=="DIRT" and not lake and not outside and n.is_finite() and n.length_squared()>=.9 and below<0.
		var sample:Dictionary={"source_index":i,"collider_id":str(col.get_instance_id()) if is_instance_valid(col) else "absent","actual_same_terrain":same,"point":v(point),"velocity":v(velocity),"normal":v(n),"point_below_center_m":below,"actual_impulse_ns":impulse,"actual_dt":dt,"actual_slip":float(m.slip),"actual_kind":kind,"actual_in_lake":lake,"actual_outside":outside,"eligible":qualifies}
		samples.append(sample)
		if qualifies:
			eligible.append(i);sum_j+=impulse;peak_j=maxf(peak_j,impulse)
			if common_dt==0.:common_dt=dt
	var mass:float=g.tire.mass
	return {"tick":int(g.tick),"actual_world_surface_id":str(actual_surface.get_instance_id()),"actual_tire_center":v(center),"actual_mass_kg":mass,"actual_surface_manifold_count":g.tire.surface_manifolds.size(),"actual_finite_samples":samples,"eligible_source_indices":eligible,"actual_dirt_support_sum_ns":sum_j,"actual_dirt_strongest_ns":peak_j,"actual_dt":common_dt,"actual_dirt_support_ratio":sum_j/maxf(.0001,mass*9.82*common_dt) if common_dt>0. else 0.}
func observe_solver_phase(label:String,priority:int)->void:
	# Two read-only probes bracket original source _physics_process. The
	# real TireDeformableBody integration counter identifies which exact
	# manifold generation was consumed; no time-shift assumption.
	if not phase_active or output==null or not output.is_open() or not is_instance_valid(g) or g.state!="RUNNING" or g.tick>STOP_TICK:return
	var ground:=actual_ground_observation()
	ground["tick"]=int(g.tick)
	record("dry_phase_"+label,{"game_tick":int(g.tick),"actual_engine_physics_frame":Engine.get_physics_frames(),"actual_manifold_generation":int(g.tire.fitting_contact_tick),"actual_tire_instance_id":str(g.tire.get_instance_id()),"actual_source_physics_priority":g.process_physics_priority,"observer_physics_priority":priority,"ground":ground,"support":actual_all_ground_support()},true)
func install_phase_probes()->void:
	phase_active=true
	var pre:=PhaseProbe.new();pre.name="ReadOnlyDrySolverBeforeGame";pre.process_physics_priority=-100
	pre.callback=observe_solver_phase.bind("before",pre.process_physics_priority)
	root.add_child(pre);phase_probes.append(pre)
	var post:=PhaseProbe.new();post.name="ReadOnlyDrySolverAfterGame";post.process_physics_priority=100
	post.callback=observe_solver_phase.bind("after",post.process_physics_priority)
	root.add_child(post);phase_probes.append(post)
func stop(code:int)->void:
	# Final true bracket has already been recorded. Disable both callbacks
	# synchronously before closing the file, even though quit is deferred.
	phase_active=false
	for probe in phase_probes:
		if is_instance_valid(probe):
			probe.set_physics_process(false);probe.callback=Callable();probe.queue_free()
	phase_probes.clear()
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close();output=null
	print("NATURAL LEGAL DRY SOIL SOURCE checks=",checks," errors=",bad)
	quit(code if bad==0 else 1)
func run()->void:
	var revision:=""
	var trace_path:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--review-arm="):arm=a.trim_prefix("--review-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	headless="--review-physics-only" in args
	var allowed:PackedStringArray=["--v04-world-preview"]
	if arm!="stock":allowed.append("--dry-soil-grit")
	if arm=="negative":allowed.append("--no-dry-soil-grit")
	if headless:allowed.append("--review-physics-only")
	var bare:PackedStringArray=[]
	for a in args:
		if not a.contains("="):bare.append(a)
	bare.sort();allowed.sort()
	if revision!=REVISION or arm not in ["stock","grit","negative"] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not headless or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=120 or bare!=allowed or args.size()!=allowed.size()+5 or "--trace-stride=1" not in args:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	var expected_grit:=arm=="grit"
	var setup:Dictionary={"arm":arm,"runtime_revision":REVISION,"engine":Engine.get_version_info(),"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"actual_gpu":RenderingServer.get_video_adapter_name(),"headless":headless,"cli":Array(args),"scope":ImpactContactAtlas.scoped_impact_only_active(),"dust":ExperimentalFeatures.runtime_requested(&"impact_textured_dust"),"dry_grit":DrySoilGrit.active(),"shared_surface":SurfaceParticleAtlas.enabled(),"shared_shards":MaterialShardFX.enabled(),"shared_atlas":ImpactContactAtlas.enabled(),"save_before":saves()}
	record("setup",setup,true)
	check(not setup.scope and not setup.dust and setup.dry_grit==expected_grit and not setup.shared_surface and not setup.shared_shards and not setup.shared_atlas,"actual independent dry grit / shared and hard-contact defaults retained")
	if bad:stop(2);return
	# Existing actual route kept exact: no QA settings, no camera edit, no
	# repositioning or stage state, ordinary default source renderer policy.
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
	install_phase_probes()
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
			var ground_row:=actual_ground_observation()
			ground_row["tick"]=int(g.tick)
			record("dry_contact",ground_row,g.tick%120==0)
			record("all_manifold_support",actual_all_ground_support(),g.tick%120==0)
			if g.tick in DRY_VIEW_TICKS:record("dry_view",{"tick":int(g.tick),"physical":row,"camera":visual_source(),"actual_ground":ground_row},true)
			if g.tick>=56 and g.tick<=528 and g.tick%8==0:
				prefix.append(g.tick);prefix_ok=prefix_ok and Engine.time_scale==1.0 and not paused and g.distance>=4.0
			if g.tick in DRAW_TICKS:
				var all_fragments:=fragments()
				record("source_view",{"tick":int(g.tick),"physical":row,"camera":visual_source(),"fragments":all_fragments},true)
				if g.tick==542:prior_fragments=all_fragments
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
	var final_grit:Dictionary=g.terrain_fx.dry_grit_snapshot()
	if expected_grit:
		check(not final_grit.is_empty() and final_grit.positive_solver_ticks>=80 and final_grit.soil_births>=8 and final_grit.mineral_births>=2 and final_grit.pressure_pulses>0 and final_grit.actual_support_ticks==final_grit.positive_solver_ticks and final_grit.peak_support_load_ratio>=1.8 and final_grit.peak_live<=32 and final_grit.wet_blocked_ticks==0,"actual independent genuine DIRT grit source counters")
	else:check(final_grit.is_empty(),"actual untouched no grit default or explicit negative")
	record("result",{"checks":checks,"failures":bad,"last":body_row(),"save_after":saves(),"final_dry_grit":final_grit,"art_accepted":false},true)
	stop(int(bad>0))
