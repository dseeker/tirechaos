extends SceneTree
## Actual legal current named Irish default child route, fixed 120Hz. No score,
## physical launch, scene, camera-ROI or tire injection. Headless allocations
## and authoritative CPU root records are not GPU readback or rendered proof.
var g:Node3D
var eco:RegionalGroundEcology
var source:IrishMappedTerrain
var candidate:=false
var checks:=0
var fails:=0
var physical:=0
var contacts:=0
var airborne:=0
var unexpected_stamps:=0
var prev_positive:=false
var prev_stamps:=0
var previous_roots:Dictionary={}
var previous_center:=Vector2.INF
var common_added:=0
var common_removed:=0
const REJECTED_EYE:=Vector2(-13.5512018203735,-2.35204696655273)
const REJECTED_HIT:=Vector2(-11.8441524505615,-1.27356135845184)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func roots_at(center:Vector2,radius:float)->Dictionary:
	var roots:Dictionary={};var counts:Array[int]=[0,0,0];var support:=0.;var packets:=0;var mesh_nodes:=0;var cell_instances:=0;var allocated_instances:=0;var mesh_count_equal:=true;var blade_shaders:Dictionary={};var centroid_class:Dictionary={}
	for layer in 3:
		for k in eco.stable_layers[layer]:
			if eco._stable_cell_center(k,layer).distance_to(center)>radius+eco._stable_size(layer)*.707107:continue
			var part:Dictionary=eco.stable_layers[layer][k];packets+=1
			var nn:=0
			for node:MultiMeshInstance3D in part.nodes:
				var mm:MultiMesh=node.multimesh;mesh_nodes+=1;nn+=mm.instance_count
				var mat:=mm.mesh.surface_get_material(0)
				if mat is ShaderMaterial:blade_shaders[mat.shader.resource_path]=int(blade_shaders.get(mat.shader.resource_path,0))+mm.instance_count
			allocated_instances+=nn;cell_instances+=part.records.size();mesh_count_equal=mesh_count_equal and nn==part.records.size()
			for d in part.records:
				if Vector2(d.p).distance_to(center)>radius:continue
				if candidate and int(d.role)<10:continue
				var p:Vector3=d.pose.origin;var id:="%d:%d:%d:%d:%d"%[layer,int(d.role),roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)]
				roots[id]=d.p;counts[layer]+=1;centroid_class[source.class_at(d.p)]=int(centroid_class.get(source.class_at(d.p),0))+1
				if candidate:support=maxf(support,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)))
	var ids:=roots.keys();ids.sort()
	return {"roots":roots,"count":roots.size(),"layer_counts":counts,"hash":sha(JSON.stringify(ids).to_utf8_buffer()),"support_error":support,"intersecting_packets":packets,"mesh_nodes":mesh_nodes,"intersecting_cell_allocated_instances":allocated_instances,"intersecting_cell_cpu_records":cell_instances,"all_allocated_counts_match":mesh_count_equal,"allocated_shader_counts":blade_shaders,"class_counts":centroid_class}
func measure(label:String,center:Vector2,radius:float,moving:=false)->void:
	var row:=roots_at(center,radius);var roots:Dictionary=row.roots;row.erase("roots")
	if moving and previous_center.is_finite():
		for id in roots:
			if Vector2(roots[id]).distance_to(previous_center)<radius-1.5 and not previous_roots.has(id):common_added+=1
		for id in previous_roots:
			if Vector2(previous_roots[id]).distance_to(center)<radius-1.5 and not roots.has(id):common_removed+=1
	if moving:previous_center=center;previous_roots=roots
	row["center"]=[center.x,center.y];row["radius"]=radius;row["tick"]=g.tick;row["common_added"]=common_added;row["common_removed"]=common_removed;row["ecology"]=eco.snapshot()
	print("CURRENT RESIDENCY ",label," ",JSON.stringify(row))
	check(row.all_allocated_counts_match and row.count>0,"actual committed MultiMesh allocated counts equal CPU packets at "+label)
	if candidate:
		check(row.support_error<.002 and row.count>1000 and row.ecology.blocked_near==0,"actual named source root coverage, support and no denied near cells at "+label)
func record()->void:
	var mrows:Array=[];var pos:Vector3=g.tire.global_position;var positive:=false
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
		var p:Vector3=m.point;var cls:=source.class_at(Vector2(p.x,p.z));mrows.append({"class":cls,"point":LabTrace.vec(p),"impulse":float(m.impulse),"dt":float(m.dt),"slip":float(m.slip),"velocity":LabTrace.vec(m.velocity)})
		if cls in [1,2,3,4]:positive=true;contacts+=1
	if not positive and pos.y-g.world.surface_fx_height(pos.x,pos.z)-float(g.effective_spec().radius)>.025:airborne+=1
	if candidate:
		var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
		if atlas.stats.stamps>prev_stamps and not positive and not prev_positive:unexpected_stamps+=1
		prev_stamps=atlas.stats.stamps;prev_positive=positive
	print("CURRENT PHYSICAL ", JSON.stringify({"game_tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"position":LabTrace.vec(pos),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"distance":g.distance,"time":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"legacy_count":g.world.trail.run_count,"state":g.state,"manifolds":mrows}));physical+=1
func run()->void:
	candidate=OS.get_cmdline_user_args().has("--expect-open-current")
	var begin:=Time.get_ticks_msec();g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8);g.career.read_only=true
	print("CURRENT READY STARTUP_MS ",Time.get_ticks_msec()-begin)
	source=g.world.regional_profile as IrishMappedTerrain
	if source==null or not source.loaded:check(false,"actual named source loaded");quit(2);return
	eco=g.world.regional_upland_landscape.ground_ecology
	if not is_instance_valid(eco):check(false,"actual regional ecology loaded");quit(3);return
	check(eco.stable_stream and eco.open_grass_enabled==candidate,"real formal Stable runtime and expected OpenGrass gate")
	check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.state=="READY" and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual ordinary legal child READY, no score or unlock injection")
	check(absf(g.aim-IrishMappedTerrain.LAUNCH_AIM)<.001 and g.aim_slider.max_value==360,"actual named source default compass heading")
	var expected_floor:=OS.get_cmdline_user_args().has("--expect-floor-current")
	var expected_ground_shader:="res://shaders/irish_mapped_landcover_sward_floor.gdshader" if expected_floor else "res://shaders/irish_mapped_landcover.gdshader"
	check(g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_landcover_art is IrishMappedLandcoverArt and g.world.ground_material.shader.resource_path==expected_ground_shader,"actual original source terrain and separately expected floor material")
	if candidate:
		var snap:Dictionary=eco.open_grass.snapshot();check(snap.mapped_population_active and snap.corner_cache_active and not snap.ground_contact_active,"actual mapped budget/cache active; separate ground optics OFF")
	g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value;await ticks(8)
	var ready:=eco.snapshot();print("CURRENT READY SNAPSHOT ",JSON.stringify(ready))
	measure("ready_rejected_eye",REJECTED_EYE,8.0);measure("ready_rejected_hit",REJECTED_HIT,4.0);measure("ready_actual_eye",Vector2(g.camera.global_position.x,g.camera.global_position.z),8.0,true)
	g.launch();await ticks(2);check(g.state=="RUNNING","actual legal ordinary child launch")
	for i in 120:
		var target:=i+2
		while g.tick<target:await physics_frame
		if g.tick!=target:check(false,"missed exact active solver tick");quit(4);return
		record()
		if i in [35,95,119]:measure("moving_"+str(i),Vector2(g.camera.global_position.x,g.camera.global_position.z),8.0,true)
		if i==65:
			var transform_before:Transform3D=g.tire.global_transform;var t:float=g.time;var v:Vector3=g.tire.linear_velocity;var s:Vector3=g.tire.angular_velocity;var frame:=Engine.get_physics_frames();var atlas_before:Dictionary=eco.open_grass.trails.snapshot() if candidate else {}
			g._toggle_pause();await ticks(20);g._toggle_pause()
			check(Engine.get_physics_frames()-frame>=19 and transform_before==g.tire.global_transform and t==g.time and v==g.tire.linear_velocity and s==g.tire.angular_velocity,"actual pause preserves physical state across global frames")
			if candidate:check(atlas_before==eco.open_grass.trails.snapshot(),"actual pause preserves entire atlas snapshot")
	var final:=eco.snapshot();check(physical==120 and contacts>0,"complete actual 120 physical rows and genuine contact")
	var cap:=eco._stable_global_limit();check(final.peak_total_instances<=cap.x and final.peak_total_triangles<=cap.y,"actual current cap preserved")
	if candidate:
		var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
		check(atlas.stats.contacts>0 and atlas.stats.stamps>0 and atlas.stats.airborne_writes==0 and unexpected_stamps==0 and atlas.stats.page_denials==0,"actual real solver compression stats, no airborne/unsupported writes")
		check(common_added==0 and common_removed==0,"actual moving shared visible root cohorts do not appear/disappear")
		check(final.near_stream_added==ready.near_stream_added and final.near_stream_removed==ready.near_stream_removed,"actual after-READY no committed near additions/removals")
		print("CURRENT ATLAS ",JSON.stringify({"stats":atlas.snapshot(),"rgba_sha":sha(atlas.image.get_data()),"page_index_sha":sha(atlas.page_index.get_data())}))
	print("CURRENT GAMEPLAY RESULT ",JSON.stringify({"candidate":candidate,"checks":checks,"fails":fails,"physical_rows":physical,"contacts":contacts,"airborne_observations":airborne,"unexpected_stamps":unexpected_stamps,"common_added":common_added,"common_removed":common_removed,"ready":ready,"final":final,"elapsed_ms":Time.get_ticks_msec()-begin,"scope":"actual headless 120 active rows and committed MultiMesh counts, not GPU framebuffer"}))
	g.queue_free();await process_frame;await process_frame;quit(1 if fails else 0)
