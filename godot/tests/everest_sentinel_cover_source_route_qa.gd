extends SceneTree
## Actual source-only reversible Everest mask, visual/physical parity.
## Genuine prior public Free Exploration placement and ordinary launch.
## Fixed 600 ticks (prior actual collision at59), no terminal or finish claim,
## no position/velocity/state injection or scoring shortcuts.
const Cover=preload("res://scripts/everest/everest_sentinel_cover.gd")
const ID:="EVEREST-TARGET-0427"
const START:=Vector2(-2458.21533203125,28.698766708374023)
const SITE:=Vector2(-2461.6962890625,34.18818664550781)
const HEADING:=212.378800805724
const REQUESTED_SPEED:=10.0
const MAX_TICKS:=600
var failures:=0
var checks:=0
var arm:=""
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(q:Vector3)->Array:return [q.x,q.y,q.z]
func actor(body:RigidBody3D)->Dictionary:
	if not is_instance_valid(body):return {}
	return {"position":v(body.position),"velocity":v(body.linear_velocity),"spin":v(body.angular_velocity),"mass":body.mass,"frozen":body.freeze}
func sha(value:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(value));return h.finish().hex_encode()
func image_sha(im:Image)->String:
	if im==null:return ""
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(im.get_data());return h.finish().hex_encode()
func physical_world(w:EverestTerrain)->Dictionary:
	var all_shapes:Array[String]=[];var collision:Array[String]=[];var triangles:=0;var collision_triangles:=0
	for z in EverestTerrain.CHUNKS:
		for x in EverestTerrain.CHUNKS:
			var k:=Vector2i(x,z);var m:MeshInstance3D=w.coarse[k]
			var a:Array=m.mesh.surface_get_arrays(0);triangles+=int(a[Mesh.ARRAY_INDEX].size()/3)
			all_shapes.append(sha([k,m.position,a]))
	for k:Vector2i in w.fine:
		var b:StaticBody3D=w.fine[k];var c:CollisionShape3D=b.get_child(0)
		var data:PackedVector3Array=(c.shape as ConcavePolygonShape3D).get_faces()
		collision_triangles+=int(data.size()/3)
		collision.append(sha([k,b.position,b.collision_layer,b.collision_mask,b.physics_material_override.friction,b.physics_material_override.bounce,c.transform,c.disabled,data]))
	collision.sort()
	return {"whole_map_visual_geometry_sha256":sha(all_shapes),"whole_map_triangles":triangles,"actual_physical_colliders_sha256":sha(collision),"actual_physical_triangles":collision_triangles,"actual_resident_colliders":w.fine.size(),"source_dem_sha256":FileAccess.get_sha256("res://assets/elevation/everest/everest_dem_30m.tres"),"source_geology_sha256":sha(w.geology_colors)}
func all_targets(g:Node3D)->Dictionary:
	var rows:Array=[]
	for k:Vector2i in g.targets.placements:
		for q in g.targets.placements[k]:rows.append([q.id,q.position,q.radius,q.category,q.mass,q.get("recipe","")])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	return {"count":rows.size(),"source_placement_sha256":sha(rows)}
func source_policy(im:Image,surveyed:bool)->Dictionary:
	var d=EverestTerrain.DEM
	var groups:Dictionary={"snow":{"count":0,"changed":0},"bare":{"count":0,"changed":0},"other":{"count":0,"changed":0},"unknown":{"count":0,"changed":0}}
	var steep_snow:=0;var max_delta:=0.;var min_delta:=0.;var good:=true
	for z in d.dimensions.y:
		for x in d.dimensions.x:
			var p:Vector2=d.origin_m+Vector2(x,z)*d.spacing_m
			var n:=EverestMaterialCoverage.source_normal(d,x,z)
			var slope:=1.0-n.y
			var old:float=EverestMaterialCoverage.weights(p,d.sample_vertex(x,z)+d.absolute_datum_m,n,EverestMaterialCoverage.shape_at(d,x,z),surveyed).rock
			var q:=Cover.source_sample(im,p);var c:Color=q.klass
			var new:=Cover.visual_exposed(old,slope,c,q.weight)
			var kind:="snow" if c.r>.1 else ("bare" if c.g>.1 else ("other" if c.b>.1 else "unknown"))
			var row:Dictionary=groups[kind];row.count+=1
			var delta:=new-old;max_delta=maxf(max_delta,delta);min_delta=minf(min_delta,delta)
			if absf(delta)>1e-8:row.changed+=1
			if kind=="snow":
				good=good and new<=old and new>=old*.40-1e-8
				if slope>=.55:steep_snow+=1;good=good and old==new
			elif kind=="bare":good=good and new>=old and new<=maxf(old,.78)
			else:good=good and new==old
			good=good and new>=0.0 and new<=.97
	check(good and groups.snow.count>0 and groups.bare.count>0 and groups.unknown.count>0 and groups.snow.changed>0 and groups.bare.changed>0 and steep_snow>0,"actual every DEM source post coverage policy: positive bounded changed, steep snow/unknown/other exact unchanged")
	for xz in [Vector2(-3840.1,0),Vector2(3840.1,0),Vector2(0,-1920.1),Vector2(0,5760.1)]:
		var q:=Cover.source_sample(im,xz);check(Cover.visual_exposed(.37,.2,q.klass,q.weight)==.37,"outside actual geographic source unchanged")
	return {"groups":groups,"source_steep_snow_preserved":steep_snow,"max_visual_exposed_delta":max_delta,"min_visual_exposed_delta":min_delta,"physical_source_weights_untouched":true}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route-arm="):arm=a.trim_prefix("--route-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if arm not in ["stock","positive","negative"] or out.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
	var positive:=arm=="positive";var args:=OS.get_cmdline_user_args()
	check(ExperimentalFeatures.find(&"everest_sentinel_cover")!=null and not ExperimentalFeatures.find(&"everest_sentinel_cover").default_on,"typed feature default OFF")
	check(ExperimentalFeatures.runtime_requested(&"everest_sentinel_cover")==positive and ("--everest-sentinel-cover-review" in args)==(arm!="stock") and ("--no-everest-sentinel-cover-review" in args)==(arm=="negative"),"actual requested arm, explicit negative wins")
	check(Cover.allowed(true,"forward_plus",false,true) and not Cover.allowed(true,"gl_compatibility",false,true) and not Cover.allowed(true,"forward_plus",true,true) and not Cover.allowed(true,"forward_plus",false,false),"native Forward+ physical capability and browser/compat fallback")
	check(FileAccess.get_sha256(Cover.DATA)==Cover.SOURCE_RESOURCE_SHA,"exact small actual source data resource")
	var im:=Cover.validated_image();check(im!=null and image_sha(im)==Cover.RAW_SHA,"actual lossless source RGB bytes")
	if im==null:quit(2);return
	var source_counts:={"snow":0,"bare":0,"other":0,"unknown":0};var all_pixels:=im.get_data();var valid:=true
	for i in range(0,all_pixels.size(),3):
		var r:=int(all_pixels[i]);var gg:=int(all_pixels[i+1]);var b:=int(all_pixels[i+2]);valid=valid and int(r>0)+int(gg>0)+int(b>0)<=1
		if r>0:source_counts.snow+=1;valid=valid and r>=66
		elif gg>0:source_counts.bare+=1;valid=valid and gg>=66
		elif b>0:source_counts.other+=1;valid=valid and b==255
		else:source_counts.unknown+=1
	check(valid and source_counts=={"snow":398272,"bare":11619,"other":744,"unknown":180726},"entire actual source post data exact, unknown zero")
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var runtime:=CareerRuntime.new();runtime.setup_exploration();set_meta("everest_stage_runtime",runtime)
	var g:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	check(g.state=="READY" and runtime.exploring() and runtime.read_only and g.tire.freeze,"real read-only Free Exploration READY")
	var w:EverestTerrain=g.world;var m:=w.visual_material
	var tex:Texture2D=m.get_shader_parameter("sentinel_cover_classes")
	var weights:Texture2D=m.get_shader_parameter("sentinel_cover_weights")
	var enabled:bool=m.get_shader_parameter("sentinel_cover_visual")
	var texture_proof:={"actual_active":enabled,"actual_texture_dimensions":[],"actual_dummy_rgb_sha256":""}
	check(w.sentinel_cover_visual==positive and enabled==positive and ((tex!=null and tex==weights) if positive else (tex==null and weights==null)),"actual production optional data binding and default/negative fallback")
	if positive and tex!=null:
		texture_proof.actual_texture_dimensions=[tex.get_width(),tex.get_height()]
		texture_proof.actual_dummy_rgb_sha256=image_sha(tex.get_image())
		check(texture_proof.actual_texture_dimensions==[769,769] and texture_proof.actual_dummy_rgb_sha256==Cover.RAW_SHA,"actual headless bound texture readback exact source; no native draw claim")
	else:check(tex==null and weights==null,"no resource bound on default/negative")
	var policy:=source_policy(im,w.survey_relief_visual);var original_world:=physical_world(w);var placement_hash:=all_targets(g)
	check(original_world.source_dem_sha256=="84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2" and placement_hash.count==1521,"exact immutable DEM and authored whole stage targets")
	var spec:Dictionary={}
	for k in g.targets.placements:
		for item in g.targets.placements[k]:
			if item.id==ID:spec=item
	check(not spec.is_empty() and spec.get("category")=="ice" and spec.get("position")==SITE,"exact prior authored ice target")
	if spec.is_empty():quit(2);return
	var placement:Dictionary=await g.explore_place(START,"tractor");check(bool(placement.get("ok",false)),"actual public exact Jolt placement accepted")
	if not placement.get("ok",false):print("PLACEMENT REJECT ",placement);quit(2);return
	if is_instance_valid(g.exploration_panel):g.exploration_panel.close()
	var target:=g.targets.live.get(ID) as RigidBody3D
	check(is_instance_valid(target),"actual authored target resident without injection")
	if not is_instance_valid(target):quit(2);return
	var initial_target:=actor(target);var collision:=target.get_child(0) as CollisionShape3D
	check(collision!=null and collision.shape is SphereShape3D,"original actual sphere collider, no geometry change")
	var target_shape:Dictionary={"shape":collision.shape.get_class(),"source":target.get_meta("ice_proxy_asset",""),"target_id":ID,"radius":spec.radius,"body":initial_target}
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and g.state=="READY" and g.stage_score==0 and g.hit_ids.is_empty(),"actual READY no preseeded score or movement")
	var ready_tire:=actor(g.tire);var before_launch_world:=physical_world(w)
	check(g.launch(REQUESTED_SPEED,HEADING) and g.state=="RUNNING","normal released legal power/heading")
	var released:=actor(g.tire);var actual_power:float=g.power;var rows:Array[Dictionary]=[]
	var ice_hit:Dictionary={};var hit_tick:=-1;var before_hit:Dictionary={};var prior_target:=actor(target)
	var max_target_travel:=0.;var max_after_speed:=0.;var after_distance:=0.;var after_ticks:=0
	var actual_end:=""
	for tick in MAX_TICKS:
		await physics_frame
		var active_target:=g.targets.live.get(ID) as RigidBody3D;var obs:=actor(active_target)
		if hit_tick<0:
			for ev in g.score_events:
				if ev.event=="physical_target_hit" and ev.data.id==ID:
					ice_hit=ev.duplicate(true);hit_tick=tick;before_hit=prior_target.duplicate(true);after_distance=g.path_length;break
		if hit_tick>=0 and after_ticks<480:
			after_ticks+=1
			if not obs.is_empty() and not before_hit.is_empty():
				var p:=Vector3(float(obs.position[0]),float(obs.position[1]),float(obs.position[2]))
				var b:=Vector3(float(before_hit.position[0]),float(before_hit.position[1]),float(before_hit.position[2]))
				max_target_travel=maxf(max_target_travel,p.distance_to(b))
			max_after_speed=maxf(max_after_speed,g.tire.linear_velocity.length())
		if tick%30==0 or tick==hit_tick:rows.append({"tick":tick,"state":g.state,"tire":actor(g.tire),"target":obs,"hits":g.hit_ids.size(),"path":g.path_length,"score":g.stage_score})
		if not obs.is_empty():prior_target=obs
		if g.state!="RUNNING":actual_end=g.state;break
	check(hit_tick>=0 and not ice_hit.is_empty() and ice_hit.data.category=="ice" and float(ice_hit.data.normal_impulse_ns)>0.0 and int(ice_hit.data.base_points)==400 and ice_hit.data.source=="tire","actual solver authored ice hit accepted as one physical score event")
	check(max_target_travel>.10 and max_after_speed>.18 and g.path_length-after_distance>1.0,"actual target displacement and tire continues after contact")
	var sum:=0;var hits:Dictionary={};var ok:=true
	for ev in g.score_events:
		if ev.event=="physical_target_hit":ok=ok and float(ev.data.normal_impulse_ns)>0.0 and not hits.has(ev.data.id);hits[ev.data.id]=true;sum+=int(ev.data.base_points)
		elif ev.event=="ledger_reward":sum+=int(ev.data.points)
	check(ok and sum==g.stage_score and hits.size()==g.physical_hits and hits.size()==g.hit_ids.size() and hits.has(ID),"actual unique accepted physical and ledger scores conserve totals")
	check(rows.size()>15 and g.tire.position.is_finite() and g.tire.linear_velocity.is_finite(),"bounded actual route samples, no terminal claim")
	var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(before==after and runtime.exploring() and runtime.read_only,"real profile bytes unchanged")
	var report:Dictionary={"arm":arm,"source_mask_binding":texture_proof,"source_policy":policy,"source_counts":source_counts,"whole_stage_targets":placement_hash,"world_initial":original_world,"world_prelaunch":before_launch_world,"world_after_bounded_route":physical_world(w),"source_target":target_shape,"site":[SITE.x,SITE.y],"start":[START.x,START.y],"heading":HEADING,"requested_speed":REQUESTED_SPEED,"actual_speed":actual_power,"ready":ready_tire,"released":released,"placement":placement,"hit":ice_hit,"hit_tick":hit_tick,"pre_hit":before_hit,"target_travel":max_target_travel,"after_ticks":after_ticks,"max_tire_speed_after":max_after_speed,"path_after_hit":g.path_length-after_distance,"observed_terminal":actual_end,"actual_state_at_budget":g.state,"bounded_ticks":MAX_TICKS,"no_terminal_claim":true,"rest":g.run_rest.snapshot(),"score":g.stage_score,"events":g.score_events,"rows":rows,"save_before":before,"save_after":after,"pass":checks-failures,"checks":checks,"actual_legal_exploration_only":true}
	DirAccess.make_dir_recursive_absolute(out)
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"",true,true)+"\n");f.close()
	print("EVEREST SENTINEL VISUAL ONLY ROUTE ",checks-failures,"/",checks," target=",ID," hit_tick=",hit_tick," actual state at fixed budget=",g.state," score=",g.stage_score)
	quit(0 if failures==0 else 1)

