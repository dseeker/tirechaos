extends SceneTree
## Actual named source mixed class21→class1 trajectory; no altered source,
## no force/contact/score injection, actual solver and old trail counters.
const NativeGate=preload("res://tests/native_contact_gate_driver.gd")
var g:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	g=load("res://scenes/descent.tscn").instantiate();root.add_child(g);g.practice_mode=true;await ticks(4);g.slow_enabled=false
	var world:MountainWorld=g.world
	check(world.regional_profile is IrishMappedTerrain and is_instance_valid(world.regional_upland_landscape) and is_instance_valid(world.regional_upland_landscape.ground_ecology),"actual named source and formal ecology")
	if not world.regional_profile is IrishMappedTerrain or not is_instance_valid(world.regional_upland_landscape) or not is_instance_valid(world.regional_upland_landscape.ground_ecology):quit(1);return
	var source:=world.regional_profile as IrishMappedTerrain;var eco:=world.regional_upland_landscape.ground_ecology
	var earth_enabled:=WorldPreviewProfile.enabled("--solver-earth-track");var grass_enabled:=WorldPreviewProfile.enabled("--solver-grass-flatten")
	var native_gate:=NativeGate.new();var assets:Array=["res://assets/terrain/grass_path_2_albedo.jpg","res://assets/terrain/grass_path_2_normal.jpg","res://assets/terrain/grass_path_2_roughness.jpg"]
	for mat in eco.mats:
		for channel in ["plant_color","plant_normal"]:
			var tex:Texture2D=mat.get_shader_parameter(channel)
			if is_instance_valid(tex) and not tex.resource_path.is_empty() and tex.resource_path not in assets:assets.append(tex.resource_path)
	var native_ok:=native_gate.setup(self,g,"mixed_ordinary_roll",earth_enabled and grass_enabled,assets)
	check(native_ok,"native recorder configuration or headless QA")
	if not native_ok:quit(1);return
	var native_trigger:Dictionary={};var native_soil:Dictionary={}
	var owner_filter:=func(c):return c==world.surface
	var native_grass:=func(q):return source.class_at(Vector2(q.x,q.z)) in [1,2,3,4] and world.surface_kind(q.x,q.z)=="GRASS" and eco._is_clear(Vector2(q.x,q.z))
	# Actual closest mapped six-cell run with 3 soil cells then 3 grass cells
	# along north from existing ROI. Source map not modified.
	var site:=Vector2(-219,629);var sequence:Array=[]
	for i in 6:sequence.append(source.class_at(site+Vector2(0,-2*i)))
	check(sequence==[21,21,21,1,1,1],"real contiguous mixed mapped soil/grass source corridor")
	g._select_tire(1);g.launch();await ticks(2)
	var spec:Dictionary=g.effective_spec();var n:=world.normal_at(site.x,site.y)
	var p:=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,-PI/2)+.03,site.y)
	var v:=Vector3(0,0,-1).slide(n).normalized()*6.0-n*.5
	world.sync_region(p,v);g.tire.global_position=p;g.last_position=p;g.last_x=p.x;g.tire.rotation=Vector3(0,PI/2,0);g.tire.linear_velocity=v;g.tire.angular_velocity=-g.tire.global_basis.z*CareerLaunchProfile.launch_spin(6,spec.radius)
	world.trail.reset_run()
	var earth:Node3D=world.trail.earth_track;var bridge:RefCounted=eco.solver_flatten
	var earth_prev:int=earth.stamps if is_instance_valid(earth) else 0;var grass_prev:int=bridge.atlas.stats.stamps if bridge!=null else 0
	var earth_start:=earth_prev;var grass_start:=grass_prev
	var actual_soil:=0;var actual_grass:=0;var other:=0;var wrong:=0;var matched_e:=0;var matched_g:=0;var ring:Dictionary={}
	for i in 240:
		await physics_frame
		var tire:TireDeformableBody=g.tire;var rows:Array=[]
		for m in tire.surface_manifolds:
			if m.collider!=world.surface:continue
			var cls:=source.class_at(Vector2(m.point.x,m.point.z))
			if cls in [20,21]:actual_soil+=1
			elif cls in [1,2,3,4]:actual_grass+=1
			else:other+=1
			rows.append({"class":cls,"point":LabTrace.vec(m.point),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity)})
		ring[tire.fitting_contact_tick]=rows
		if native_gate.requested:
			var w:Dictionary=native_gate.record(owner_filter,native_grass)
			if not (earth_enabled and grass_enabled) and not w.is_empty() and int(w.solver_tick)==native_gate.target_trigger_tick:native_trigger=w
		print("PHYSICAL ",i," ",JSON.stringify({"position":LabTrace.vec(tire.position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":g.stage_score,"legacy_count":world.trail.run_count,"legacy_peak":world.trail.run_peak,"solver_tick":tire.fitting_contact_tick,"manifolds":rows}))
		if is_instance_valid(world.trail.earth_track):earth=world.trail.earth_track
		if is_instance_valid(earth) and earth.stamps>earth_prev:
			var last:Dictionary=earth.last;var r:Array=ring.get(int(last.solver_tick),[]);var j:=0.0
			for m in r:
				if m.class in [20,21]:j+=float(m.impulse)
			if source.class_at(Vector2(last.point[0],last.point[2])) in [20,21] and not r.is_empty() and absf(j-float(last.impulse_ns))<.000001:matched_e+=1
			else:wrong+=1
			earth_prev=earth.stamps
			if native_gate.requested:native_soil=last.duplicate(true)
		if bridge!=null and int(bridge.atlas.stats.stamps)>grass_prev:
			var last:Dictionary=bridge.atlas.stats.last;var r:Array=ring.get(bridge.solver_tick,[]);var j:=0.0
			for m in r:
				if m.class in [1,2,3,4]:j+=float(m.impulse)
			if source.class_at(Vector2(last.point[0],last.point[2])) in [1,2,3,4] and not r.is_empty() and absf(j-float(last.impulse_ns))<.000001:matched_g+=1
			else:wrong+=1
			grass_prev=int(bridge.atlas.stats.stamps)
			if native_gate.requested and native_trigger.is_empty() and not native_soil.is_empty():
				var w:Dictionary=native_gate.witness(bridge.solver_tick)
				if not w.is_empty() and (native_gate.target_trigger_tick<0 or int(w.solver_tick)==native_gate.target_trigger_tick) and Vector2(w.point[0],w.point[2]).distance_to(Vector2(native_soil.point[0],native_soil.point[2]))<=3.0:native_trigger=w
		if native_gate.requested and not native_trigger.is_empty():
			var pt:=Vector2(native_trigger.point[0],native_trigger.point[2]);var uploaded:=false;var earth_near:=false
			if bridge!=null:uploaded=bridge.atlas.uploaded_amount_at(pt)>.05
			if is_instance_valid(earth) and earth.render_enabled:
				var p3:=Vector3(native_trigger.point[0],native_trigger.point[1],native_trigger.point[2])
				for mesh_node in earth.meshes:
					if is_instance_valid(mesh_node.mesh) and (mesh_node.global_transform*mesh_node.mesh.get_aabb()).grow(3.0).has_point(p3):earth_near=true
			if native_gate.ready(native_trigger,uploaded and earth_near):
				var off:=func():
					if is_instance_valid(earth):earth.visible=false
					if bridge!=null:
						for mat in bridge.active_mats:mat.set_shader_parameter("trail_now",bridge.atlas.now+49.0)
				var on:=func():
					if is_instance_valid(earth):earth.visible=true
					if bridge!=null:
						for mat in bridge.active_mats:mat.set_shader_parameter("trail_now",bridge.atlas.now)
				var actual_nodes:Array=[]
				for bucket in [eco.live,eco.close_live]:
					for item in bucket.values():actual_nodes.append_array(item.nodes)
				check(await native_gate.capture(native_trigger,off,on,{"actual_source_class":1,"previous_actual_soil_stamp":native_soil,"ordinary_roll_only":true,"high_slip_claim":false,"actual_legacy_geometry":NativeGate.mesh_summary(world.trail.batches),"actual_earth_geometry":NativeGate.mesh_summary(earth.meshes) if is_instance_valid(earth) else {},"actual_grass_geometry":NativeGate.mesh_summary(actual_nodes),"atlas":bridge.snapshot() if bridge!=null else {}}),"actual native ordinary mixed source capture")
		if g.state!="RUNNING":break
	check(actual_soil>0 and actual_grass>0,"actual solver crosses both mapped soil and grass roles")
	check(is_instance_valid(earth)==earth_enabled and (bridge!=null)==grass_enabled,"independent candidate bindings")
	if earth_enabled:check(earth_prev>earth_start and matched_e>0,"actual source earth stamps matched to soil only")
	if grass_enabled:check(grass_prev>grass_start and matched_g>0,"actual source grass atlas stamps matched to grass only")
	check(wrong==0,"no mismatched actual solver stamp across substrate boundary")
	check(world.trail.run_count>0,"legacy gameplay mark counters retained through mixed source transition")
	print("MIXED SOURCE SUMMARY ",JSON.stringify({"source_sequence":sequence,"actual_soil_manifolds":actual_soil,"actual_grass_manifolds":actual_grass,"other_manifolds":other,"earth_stamps":earth_prev-earth_start,"grass_stamps":grass_prev-grass_start,"matched_earth":matched_e,"matched_grass":matched_g,"wrong":wrong,"legacy_count":world.trail.run_count,"legacy_render_batches":world.trail.batches.size(),"rendered_geometry_proof":DisplayServer.get_name()!="headless"}))
	if native_gate.requested:check(native_gate.captured,"actual mixed ordinary roll capture completed, separate from high-slip earth gate")
	print("MIXED CONTACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
