extends SceneTree
## Actual ordinary game scene prototype. Attach visual-only pinned OpenGrass
## adapter after genuine READY. No pose/force/velocity/entitlement or score
## injection, and no existing source script modification.
const ADAPTER:=preload("res://scripts/irish_open_grass_adapter.gd")
var failures:=0
var checks:=0
var game:Node3D
var world:MountainWorld
var actor:TireDeformableBody
var adapter:Node3D

func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func mask_at(p:Vector2,img:Image)->float:
	var uv:Vector2=((p-adapter.grid_min)/(adapter.grid_max-adapter.grid_min)).clamp(Vector2.ZERO,Vector2.ONE)
	var index:=Vector2i((uv*Vector2(img.get_size()-Vector2i.ONE)).round())
	return img.get_pixel(index.x,index.y).r
func match_actual(rows:Array[Dictionary],point:Vector3,impulse:float)->bool:
	for row in rows:
		if not is_instance_valid(row.collider) or row.collider!=world.surface:continue
		var p:Vector3=row.point
		if p.distance_to(point)<.0025 and is_equal_approx(float(row.impulse),impulse):return true
	return false
func run()->void:
	ck(not FileAccess.file_exists("user://descent_career_v2.cfg"),"actual isolated ordinary fresh profile")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;actor=game.tire
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.stage_score==0,"actual ordinary child tire READY")
	var living:Node3D=world.regional_upland_landscape.living_meadow
	ck(is_instance_valid(living),"actual original living meadow source exists")
	if failures>0:quit(1);return
	var before_bodies:=world.find_children("*","CollisionObject3D",true,false).size()
	var start:=actor.global_position;var speed:float=game.speed
	var t0:=Time.get_ticks_msec()
	adapter=ADAPTER.new();living.add_child(adapter)
	ck(adapter.configure(world,living),"actual adapter built real authoritative whole-map collision height and dry mask")
	var setup_ms:=Time.get_ticks_msec()-t0
	if failures>0:quit(1);return
	for i in 4:await process_frame
	ck(world.find_children("*","CollisionObject3D",true,false).size()==before_bodies and adapter.find_children("*","CollisionObject3D",true,false).is_empty(),"zero new actual world physics bodies")
	ck(actor.global_position==start and game.stage_score==0 and game.state=="READY" and game.speed==speed,"actual visual attachment did not change ordinary ready tire/power/score")
	var img:Image=adapter.grass.mask.get_image()
	var wet_samples:=0;var wet_leak:=0
	var profile:=world.regional_profile as IrishRegionalTerrain
	if world.has_irish_meadow_water():
		var x:=IrishRegionalTerrain.MEADOWS.RIVER_START
		while x<=IrishRegionalTerrain.MEADOWS.RIVER_END:
			var middle:=IrishRegionalTerrain.MEADOWS.river_center(x)
			for j in range(-16,17):
				var z:=middle+float(j)*.5
				if world.in_lake(x,z):
					wet_samples+=1
					if mask_at(Vector2(x,z),img)>.001:wet_leak+=1
			x+=2.0
		for site in profile.meadow_pond_sites:
			var c:Vector2=site.center;var r:Vector2=site.radii
			for i in range(-ceili(r.x*2.0),ceili(r.x*2.0)+1):
				for j in range(-ceili(r.y*2.0),ceili(r.y*2.0)+1):
					var p:=c+Vector2(float(i),float(j))*.5
					if world.in_lake(p.x,p.y):
						wet_samples+=1
						if mask_at(p,img)>.001:wet_leak+=1
	ck(wet_samples>1000 and wet_leak==0,"actual real brook/pond wet witness cells all source density zero")
	var max_error:=0.0;var rng:=RandomNumberGenerator.new();rng.seed=792838
	for i in 1000:
		var p:=Vector2(rng.randf_range(profile.minimum.x,profile.maximum.x),rng.randf_range(profile.minimum.y,profile.maximum.y))
		var actual:float=world.surface_fx_height(p.x,p.y)-adapter.ROOT_EMBED
		max_error=maxf(max_error,absf(float(adapter.grass.height_at(p.x,p.y))-actual))
	ck(max_error<=.002,"actual regional collision mesh exact ground seat over 1000 independent points")
	var snap:Dictionary=adapter.snapshot()
	ck(snap.submitted_blades==295212 and snap.submitted_triangles==1653636 and snap.fixed_density_near==240.0 and snap.fixed_radius_m==28.0,"actual fixed source geometry counts in ordinary game")
	ck(int(snap.actual_solver_support_frames)==0 and int(snap.actual_stamp_groups)==0,"READY stationary no fake stamp")
	var input:=InputEventKey.new();input.pressed=true;input.keycode=KEY_SPACE
	game._unhandled_input(input)
	ck(game.state=="RUNNING" and is_equal_approx(actor.linear_velocity.length(),speed),"actual stock Space launch")
	var sampled:=0;var supported:=0;var matches:=0;var false_support:=0;var unsupported:=0;var unsupported_stamp:=0;var pressure_count:=0;var max_pressure:=0.0;var prev_groups:=0
	var spec:Dictionary=game.effective_spec()
	for i in range(720):
		await physics_frame
		# Adapter only reads exactly this source manifold before the next
		# physics step. The ordinary game owns all movement/hits/scoring.
		var manifolds:Array[Dictionary]=actor.surface_manifolds.duplicate(true)
		adapter.step(1.0/float(Engine.physics_ticks_per_second),actor.global_position,clampf(actor.linear_velocity.length()/8.0,0.0,1.0))
		var row:Dictionary=adapter.snapshot();sampled+=1
		var groups:=int(row.actual_stamp_groups)
		if row.current_solver_support:
			var p:Array=row.contact_point
			var contact:=Vector3(float(p[0]),float(p[1]),float(p[2]))
			var valid:=match_actual(manifolds,contact,float(row.contact_impulse_ns))
			supported+=1
			if valid:matches+=1
			else:false_support+=1
			if not is_equal_approx(float(row.contact_width_m),maxf(.016,float(spec.width))):failures+=1
			if groups>prev_groups:
				var amount:=float(row.current_source_trail_pressure)
				max_pressure=maxf(max_pressure,amount)
				if amount>.01:pressure_count+=1
		else:
			unsupported+=1
			if groups>prev_groups:unsupported_stamp+=1
		prev_groups=groups
		if game.state!="RUNNING":break
	ck(supported>=20 and supported==matches and false_support==0,"every actual source visual contact matches existing direct solver ground manifold point/impulse")
	ck(unsupported>0 and unsupported_stamp==0,"no newly stamped source trail during any unsupported game sample")
	ck(pressure_count>=4 and max_pressure>.2 and adapter.real_stamp_groups>=pressure_count and adapter.real_stamp_discs>=adapter.real_stamp_groups,"actual source texture pressure at direct game solver-ground points")
	ck(game.career_hits.launches==1 and game.career.progress.available_tires()==["child_bike"],"exact one legal actual run without entitlement injection")
	var report={"setup_ms":setup_ms,"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"actual_wet_samples":wet_samples,"actual_wet_mask_leak":wet_leak,"actual_height_samples":1000,"max_actual_ground_error_m":max_error,"actual_world_body_count":before_bodies,"sampled_solver_frames":sampled,"supported":supported,"matched":matches,"false_support":false_support,"unsupported":unsupported,"unsupported_stamp":unsupported_stamp,"pressure_count":pressure_count,"max_pressure":max_pressure,"score":game.stage_score,"ledger":game.career_hits.hits,"snapshot":adapter.snapshot(),"checks":checks,"failures":failures,"full_game_raster_qualified":false,"actual_source_attach_prototype_only":true}
	print("IRISH_OPENGRASS_ACTUAL_GAME "+JSON.stringify(report))
	game.trace.close();Engine.time_scale=1.0;quit(1 if failures>0 else 0)
