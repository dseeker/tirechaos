extends SceneTree
# Actual named mapped ROI local-release QA. No injected solver impulse,
# collision, score or trajectory after staged release. No raster claim.
const Policy=preload("res://scripts/mapped_surface_particle_policy.gd")
const Atlas=preload("res://scripts/surface_particle_atlas.gd")
var game:Node3D
var count:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	count+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _roi(world:MountainWorld,site:Vector2,expected_class:int,speed:float,label:String,active:bool,drop:float=.65,normal_speed:float=5.,rolling:bool=false)->void:
	var source:=world.regional_profile as IrishMappedTerrain
	check(source.class_at(site)==expected_class,"actual source class at named "+label)
	game._select_tire(1);game.launch();await ticks(2)
	var spec:Dictionary=game.effective_spec()
	var p:=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,0)+drop,site.y)
	var n:=world.normal_at(p.x,p.z);var v:=Vector3.RIGHT.slide(n).normalized()*speed-n*normal_speed
	world.sync_region(p,v)
	game.tire.global_position=p;game.last_position=p;game.last_x=p.x;game.tire.rotation=Vector3.ZERO;game.tire.linear_velocity=v;game.tire.angular_velocity=Vector3(0,0,-speed/float(spec.radius)) if rolling else Vector3.ZERO
	world.trail.reset_run();game.terrain_fx.reset_run()
	var actual_count:=0;var actual_site_count:=0;var actual_soil:=0;var peak_slip:=0.0;var peak_j:=0.;var peak_post:=0.;var all_site_classes:=true;var height_agreement:=false;var actual_eligible:=0
	var peak_dry_extent:=0.;var under_receiver:=0;var physical_receiver_predicate:=false;var prior_births:=0;var silent_airborne_births:=0
	var rows:Array=[];var emissions:Array=[];var witness:Dictionary={}
	for i in 100:
		await physics_frame
		var tire:TireDeformableBody=game.tire;var manifolds:Array=[]
		for m in tire.surface_manifolds:
			if m.collider!=world.surface:continue
			var cls:=source.class_at(Vector2(m.point.x,m.point.z));actual_count+=1
			if cls==expected_class:actual_site_count+=1
			else:all_site_classes=false
			if cls in [20,21]:
				actual_soil+=1;peak_slip=maxf(peak_slip,float(m.slip));peak_j=maxf(peak_j,float(m.impulse))
				var normal:=world.normal_at(m.point.x,m.point.z)
				peak_post=maxf(peak_post,Vector3(m.velocity).slide(normal).length())
				if Policy.qualifies(m.slip,m.impulse,tire.mass,m.dt):actual_eligible+=1
			var y:=world.surface_fx_height(m.point.x,m.point.z)
			var q:=PhysicsRayQueryParameters3D.create(Vector3(m.point.x,y+3,m.point.z),Vector3(m.point.x,y-3,m.point.z),1);q.exclude=[tire.get_rid()]
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider==world.surface and absf(hit.position.y-y)<.035:
				height_agreement=true
				if active and cls in [20,21] and game.terrain_fx.surface_sprites.mapped_receiver==world:
					physical_receiver_predicate=physical_receiver_predicate or (game.terrain_fx.surface_sprites.mapped_above_receiver(hit.position+Vector3.UP*.1) and not game.terrain_fx.surface_sprites.mapped_above_receiver(hit.position-Vector3.UP*.1))
			manifolds.append({"class":cls,"point":LabTrace.vec(m.point),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity),"incoming":LabTrace.vec(m.incoming)})
		rows.append({"position":LabTrace.vec(tire.position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":game.stage_score,"legacy_count":world.trail.run_count,"legacy_peak":world.trail.run_peak,"solver_tick":tire.fitting_contact_tick,"manifolds":manifolds,"camera":LabTrace.vec(game.camera.global_position),"camera_shot":game.camera.shot})
		var fx:RollingSurfaceParticles=game.terrain_fx.surface_sprites
		var snap:=fx.snapshot();emissions.append(snap)
		if active and snap.has("mapped_solver_policy"):
			var mapped:Dictionary=snap.mapped_solver_policy
			var births:int=mapped.actual_mapped_births
			if not mapped.last.eligible and births>prior_births:silent_airborne_births+=1
			prior_births=births
			if mapped.last.eligible and mapped.last.solver_high_slip:witness=mapped.last
			for i2 in fx.items.size():
				for item in fx.items[i2]:
					if not item.get("mapped_receiver",false):continue
					if i2==2:peak_dry_extent=maxf(peak_dry_extent,item.size)
					if item.p.y<world.surface_fx_height(item.p.x,item.p.z)-.00801:under_receiver+=1
		if game.state!="RUNNING":break
	var snap:Dictionary=game.terrain_fx.textured_snapshot()
	print("MAPPED_SLIP_PHYS ",JSON.stringify({"label":label,"rows":rows}))
	print("MAPPED_SLIP_FX ",JSON.stringify({"label":label,"rows":emissions}))
	print("MAPPED_SLIP_WITNESS ",JSON.stringify({"label":label,"site":[site.x,site.y],"actual_manifolds":actual_count,"actual_site_manifolds":actual_site_count,"all_site_classes":all_site_classes,"actual_soil_manifolds":actual_soil,"actual_eligible":actual_eligible,"peak_slip_mps":peak_slip,"peak_impulse_ns":peak_j,"peak_post_tangent_mps":peak_post,"actual_ray_height_agreement":height_agreement,"snapshot":snap,"last_eligible_witness":witness,"peak_dry_extent_m":peak_dry_extent,"under_receiver":under_receiver,"physical_receiver_predicate":physical_receiver_predicate,"airborne_births":silent_airborne_births,"fine_peak":world.regional_stream.peak_fine}))
	check(actual_count>0 and actual_site_count>0 and height_agreement,"actual named material Jolt contact and actual receiver-ray agreement")
	check(world.regional_stream.peak_fine<=10,"existing regional collision residency stays bounded")
	if label=="dry21":
		check(actual_soil>5 and actual_eligible>0 and peak_slip>=7. and peak_j>0 and peak_post<10.,"actual high-slip soil post tangent does not pass original dry speed gate")
		if active:
			var m:Dictionary=snap.mapped_solver_policy
			check(m.extra_pulses_over_post_gate>0 and m.actual_high_slip_pulses>0 and snap.emitted_dry_grains>0 and m.actual_mapped_births>0,"new true solver-driven dry pulse from existing fine source atlas")
			check(snap.emitted_grass_blades==0 and snap.emitted_wet_mud==0 and snap.wetness_from_actual_water==0.,"no false grass or guessed mud on mapped bare soil")
			check(under_receiver==0 and silent_airborne_births==0 and peak_dry_extent<=.02601 and peak_dry_extent>0. and physical_receiver_predicate,"actual real receiver plane predicate and bounded fine particles, no airborne birth")
		else:check(not snap.has("mapped_solver_policy") and snap.actual_high_contact_pulses==0,"default/negative retains original dry post-speed gate")
	elif label=="soil_settle21":
		check(actual_soil>5,"separate actual gentle soil rolling contact")
		if active:
			var m:Dictionary=snap.mapped_solver_policy
			check(m.actual_mapped_births>0 and m.settled_on_receiver>0 and under_receiver==0 and silent_airborne_births==0 and physical_receiver_predicate,"actual lower-energy particles reach real receiver and are culled at fixed ticks")
	elif active:
		var m:Dictionary=snap.mapped_solver_policy
		check(int(m.rejections.get("non_loose_source_class",0))>0,"actual class13 road contact rejected as loose soil source")
		if all_site_classes:check(m.actual_mapped_births==0 and snap.emitted_dry_grains==0 and snap.emitted_grass_blades==0 and snap.emitted_wet_mud==0,"actual road contact has no invented loose terrain sprites")
func run()->void:
	var active:=Policy.requested(OS.get_cmdline_user_args())
	check(not Policy.requested(PackedStringArray()) and not Policy.requested(PackedStringArray([Policy.FLAG,Policy.OFF])),"explicit negative and default off")
	check(Policy.role_for_class(1)=="GRASS" and Policy.role_for_class(2)=="GRASS" and Policy.role_for_class(3)=="GRASS" and Policy.role_for_class(4)=="GRASS" and Policy.role_for_class(20)=="DIRT" and Policy.role_for_class(21)=="DIRT","explicit source classes only")
	for cls in [0,5,6,12,13,14,15,16,22]:check(Policy.role_for_class(cls).is_empty(),"no loose source inference class %d"%cls)
	check(not Policy.qualifies(12.,.01,100.,1./120.) and not Policy.qualifies(2.,400.,100.,1./120.),"low measured impulse or low slip cannot force extra pulse")
	check(Policy.medium_budget(3,false)==3 and Policy.medium_budget(7,false)==5 and Policy.medium_budget(3,true)==2 and Policy.medium_budget(6,true)==5,"new extra-pulse Web/native budget retains source grain and actual optional shards; old allocation unchanged")
	for web in [false,true]:
		var mesh:=Atlas.quad(Atlas.DRY_SOIL,web,1.,.07);var mat:ShaderMaterial=mesh.material
		check(mat.get_shader_parameter("particle_atlas").resource_path==Atlas.SOURCE and mat.get_shader_parameter("atlas_row")==Atlas.DRY_SOIL and ("_web" in mat.shader.resource_path)==web,"existing authentic authored source atlas and actual renderer-specific shader resources")
		check("hint_depth_texture" in mat.shader.code if not web else not "hint_depth_texture" in mat.shader.code,"native soft depth, Web ordinary depth fallback")
	game=load("res://scenes/descent.tscn").instantiate();root.add_child(game);game.practice_mode=true;await ticks(4);game.slow_enabled=false
	var world:MountainWorld=game.world
	check(world.regional_profile is IrishMappedTerrain and is_instance_valid(game.terrain_fx.surface_sprites),"actual Irish source terrain and existing atlas runtime dependency")
	if not world.regional_profile is IrishMappedTerrain or not is_instance_valid(game.terrain_fx.surface_sprites):quit(1);return
	var source:=world.regional_profile as IrishMappedTerrain;var site:=Vector2(-215,629);var classes_ok:=true
	for dx in range(-2,3):
		for dz in range(-2,3):classes_ok=classes_ok and source.class_at(site+Vector2(dx,dz)*2)==21
	check(classes_ok,"actual 25 contiguous bare soil source cells")
	await _roi(world,site,21,12.,"dry21",active)
	game.prepare();await ticks(4);game.slow_enabled=false
	await _roi(world,Vector2(-599,-33),13,1.8,"road13",active)
	game.prepare();await ticks(4);game.slow_enabled=false
	await _roi(world,site,21,4.0,"soil_settle21",active,.06,1.0,true)
	print("MAPPED SLIP PARTICLE QA ",count," checks, ",failed," failures active=",active)
	quit(int(failed>0))
