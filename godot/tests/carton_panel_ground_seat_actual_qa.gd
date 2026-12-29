extends SceneTree
## Held next-version physical source test, not released media. Reproduce
## exact prior mapped carton source route with published-state stock flag off,
## positive bounded release support, and explicit negative. Native later.
const Route=preload("res://tests/carton_panel_ground_seat_route.gd")
const SPEED:=110./3.6
var g:Node3D
var checks:=0
var failures:=0
var out:=""
var source_sha:=""
var trace_path:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func vec(v:Vector3)->Array:return LabTrace.vec(v)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--carton-seat-report="):out=a.trim_prefix("--carton-seat-report=")
		elif a.begins_with("--source-sha="):source_sha=a.trim_prefix("--source-sha=")
		elif a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	var positive:bool="--carton-panel-ground-seat" in OS.get_cmdline_user_args() and "--no-carton-panel-ground-seat" not in OS.get_cmdline_user_args()
	check(ExperimentalFeatures.runtime_requested(&"carton_panel_ground_seat")==positive,"actual source opt-in and explicit negative" )
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g;await ticks(6)
	var p:CareerProgress=g.career.progress;p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	check(g.career.read_only and g._career_set_stage(0,CareerProgress.Mode.MASTERY),"actual read-only source mapped Irish stage eligible")
	g._select_tire(6);await ticks(6)
	check(g.career.selected_id=="suv" and g.state=="READY" and g.world.regional_profile is IrishMappedTerrain,"actual source eligible SUV and mapped geography")
	var chosen:=Route.choose(g)
	if chosen.is_empty():check(false,"actual same mapped carton route");quit(2);return
	var target:DescentTarget=chosen.target;var target_id:=str(target.target_id)
	check(target_id=="B0-SITE-00" and absf(float(target.light_body.mass)-.18)<.00001,"actual same source registered light carton as two prior red routes")
	for i in 8:
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
	g.aim_slider.value=fposmod(float(chosen.heading_deg)+90.,360.);g.power_slider.value=g.power_slider.max_value;g.launch()
	check(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual legal source launch, no prior score")
	var pos:Vector3=chosen.start;var velocity:Vector3=chosen.tangent*SPEED;var basis:=Basis(Vector3.UP,-deg_to_rad(float(chosen.heading_deg)));var spin:=basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(g.effective_spec().radius)))
	g.tire.freeze=true;g.tire.global_transform=Transform3D(basis,pos);g.last_position=pos;g.last_x=pos.x;g.world.sync_region(pos,velocity);g.tire.freeze=false;g.tire.linear_velocity=velocity;g.tire.angular_velocity=spin;g.tire.sleeping=false
	var initial:Dictionary={"position":vec(pos),"velocity":vec(velocity),"spin":vec(spin)}
	var last_id:int=g.debris_id;var refs:Dictionary={};var stats:Dictionary={};var rows:Array=[];var registered:=false
	for i in 150:
		await process_frame
		if target.broken and not registered:
			registered=true
			if g.last_career_prop_impact.get("target","")==target_id and g.debris_id-last_id==6:
				for k in range(last_id+1,g.debris_id+1):
					var b:=g.world.debris.get_node_or_null("Fragment_%d"%k) as RigidBody3D
					if is_instance_valid(b):refs[str(b.name)]=b;stats[str(b.name)]={"mass_kg":b.mass,"first_position":vec(b.global_position),"first_velocity":vec(b.linear_velocity),"min_clearance_m":99999.,"resident_below_terrain_frames":0,"unresident_below_terrain_frames":0,"actual_terrain_contact_frames":0,"max_displacement_m":0.,"max_speed_mps":0.}
		last_id=g.debris_id
		var panels:=[]
		for k in refs:
			var b:RigidBody3D=refs[k]
			if not is_instance_valid(b):continue
			var st:Dictionary=stats[k];var q:=b.global_position;var first:=Vector3(st.first_position[0],st.first_position[1],st.first_position[2]);var clearance:float=q.y-g.world.surface_fx_height(q.x,q.z);var resident:bool=g.world.regional_stream.fine.has(g.world.regional_stream._key(q))
			st.min_clearance_m=minf(st.min_clearance_m,clearance);st.max_displacement_m=maxf(st.max_displacement_m,q.distance_to(first));st.max_speed_mps=maxf(st.max_speed_mps,b.linear_velocity.length())
			if clearance< -1.:
				if resident:st.resident_below_terrain_frames+=1
				else:st.unresident_below_terrain_frames+=1
			if g.world.regional_stream.collider in b.get_colliding_bodies():st.actual_terrain_contact_frames+=1
			panels.append({"id":k,"position":vec(q),"velocity":vec(b.linear_velocity),"clearance_m":clearance,"resident":resident})
		rows.append({"index":i,"physics_tick":Engine.get_physics_frames(),"tire_position":vec(g.tire.global_position),"tire_velocity":vec(g.tire.linear_velocity),"score":g.stage_score,"hits":g.career_hits.hits.keys(),"panels":panels})
	g.trace.close()
	var release:Dictionary={};var hit:Dictionary={}
	for line in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var e=JSON.parse_string(line)
		if e is Dictionary and e.event=="career_hit" and hit.is_empty():hit=e
		if e is Dictionary and e.event=="career_light_carton_impact" and e.data.target==target_id:release=e
	check(not hit.is_empty() and hit.data.target==target_id and hit.data.speed_mps>=25. and hit.data.evidence_type=="solver_manifold" and hit.data.evidence_ns>0.,"same actual first named ≥90km/h source solver impact")
	check(not release.is_empty() and release.data.direct and absf(float(release.data.fragment_mass_kg)-.18)<.0001 and absf(float(release.data.fragment_momentum_error_ns))<.01 and refs.size()==6,"actual six physical panels, original parent momentum and mass")
	var support:Array=release.get("data",{}).get("actual_panel_ground_seat",[])
	var bad_frames:=0;var contact_frames:=0
	for st in stats.values():bad_frames+=int(st.resident_below_terrain_frames);contact_frames+=int(st.actual_terrain_contact_frames)
	if positive:
		var corrected:=0;var valid_support:=true;var corrected_contacts:=0
		for x in support:
			if x.status=="corrected":
				corrected+=1
				valid_support=valid_support and x.support_rays==8 and x.lift_m>0. and x.lift_m<=.16 and x.expected_after_clearance_m>=0.0 and absf(x.original_position[0]-x.corrected_position[0])<.00001 and absf(x.original_position[2]-x.corrected_position[2])<.00001 and float(x.potential_energy_delta_j)<.2
				corrected_contacts+=int(stats.get(x.fragment,{}).get("actual_terrain_contact_frames",0))
		check(support.size()==6 and corrected>0 and valid_support,"one-time actual resident collider support bounded initial correction")
		check(bad_frames==0 and corrected_contacts>0 and contact_frames>0,"all actual panels remain above resident terrain; corrected panel real ground contact")
	else:
		check(support.is_empty(),"default/explicit negative source release has no added correction metadata")
		check(bad_frames>0,"expected stock RED behavior reproduced: actual resident thin panel falls through")
	var report:Dictionary={"source_candidate_commit":source_sha,"availability":"next-version-source-candidate","editorial_accepted":false,"headless":true,"positive":positive,"checks":checks,"failures":failures,"initial":initial,"actual_hit":hit,"actual_release":release,"panel_stats":stats,"resident_below_terrain_frames":bad_frames,"actual_terrain_contact_frames":contact_frames,"rows":rows}
	var file:=FileAccess.open(out,FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(report,"\t")+"\n")
	else:check(false,"actual source proof write")
	print("CARTON SOURCE SUPPORT QA ",checks," checks, ",failures," failures")
	g.career.cancel();quit(failures)
