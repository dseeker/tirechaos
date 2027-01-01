extends SceneTree
## Actual source-only fixture: exact C terrain profile data + imported low
## plant meshes, no full gameplay scene, no tire simulation, no GPU claim.
class SourceWorld extends Node3D:
	var regional_profile:IrishDingleCoherentTerrain
	func surface_kind(x:float,z:float)->String:return regional_profile.surface_kind(x,z)
	func in_lake(x:float,z:float)->bool:return regional_profile.water_site_at(x,z)>=0
	func surface_fx_height(x:float,z:float)->float:return regional_profile.collision_height(x,z)
	func normal_at(x:float,z:float)->Vector3:return regional_profile.normal_at(x,z)
var errors:Array[String]=[]
var checks:=0
func _initialize()->void:call_deferred("_run")
func check(v:bool,n:String)->void:
	checks+=1
	if not v:errors.append(n);push_error(n)
func _run()->void:
	var expected:=OS.get_cmdline_user_args().has("--expect-c-habitat")
	var low_expected:=OS.get_cmdline_user_args().has("--expect-c-low-flora")
	var profile:=IrishDingleCoherentTerrain.new();profile.configure(0)
	check(profile.actual_dingle_c_active,"exact source C terrain loaded")
	var source:=IrishDingleCSurfaceHabitat.new();var actual:=source.configure(profile)
	check(actual==expected,"source habitat flag positive/explicit-negative")
	if not expected:
		check(not source.source_ok and source.macro_atlas()==null and source.source_support(Vector2.ZERO).is_empty(),"disabled source does not expose new macro/id geometry")
		_finish({});return
	check(source.source_ok and source.source_failure.is_empty(),"exact verified source hashes")
	var class_safe:=0;var grass_safe:=0;var types:=Vector3.ZERO
	for i in 720:
		for j in 480:
			var p:=Vector2(-159.+float(i)*2.,-479.+float(j)*2.)
			var s:=source.source_support(p)
			if not s.is_empty():
				class_safe+=1
				if int(s.source_class) in IrishDingleCSurfaceHabitat.PHYSICAL_GRASS:grass_safe+=1
	check(class_safe==302112,"actual four-native-post same-polygon coverage")
	check(grass_safe==249082,"actual physical grass same-polygon coverage")
	var img:=source.macro_atlas();var valid:=0;var invalid:=0
	for z in 96:
		for x in 144:
			var p:=Vector2(-155.+float(x)*10.,-475.+float(z)*10.)
			var rgba:=img.get_pixel(x,z)
			var v:=source.sample_field_type(p)
			if rgba.a>.99:
				valid+=1
				if not source.is_physical_grass_source(p) or absf(v.x+v.y+v.z-1.)>.0001:invalid+=1
			elif roundi(rgba.r*255.)!=128 or roundi(rgba.g*255.)!=128 or roundi(rgba.b*255.)!=128:invalid+=1
			types+=v
	check(valid==9949 and invalid==0,"actual aligned grass-only native spectral macro and normalized field source")
	check(source.source_support(Vector2(-1000.,0.)).is_empty(),"out-of-map source not invented")
	var world:=SourceWorld.new();world.regional_profile=profile;root.add_child(world)
	var foliage:=IrishDingleCLowHabitat.new();world.add_child(foliage)
	var live:=foliage.configure(world,source)
	check(live==low_expected,"independent low flora flag")
	var rows:=0;var invalid_roots:=0;var repeated:=0;var source_classes:Dictionary={};var src_ids:Dictionary={}
	if live:
		# Independent geographic sample grid, not camera framing/trajectory.
		for x in [-12,0,20,40,65,90,120,145]:
			for z in [-42,-20,0,20,42]:
				var key:=Vector2i(x,z)
				var a:=foliage.plan(key);var b:=foliage.plan(key)
				if a!=b:repeated+=1
				for row in a:
					rows+=1
					var p:Vector2=row.p;var support:=source.source_support(p)
					if support.is_empty() or int(row.source_oid)!=int(support.get("source_oid",0)) or int(row.source_class)!=int(support.get("source_class",0)) or row.height>.180001 or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="GRASS" or absf(row.pose.origin.y-(row.seat_y-row.embed))>.0005:invalid_roots+=1
					source_classes[str(row.source_class)]=int(source_classes.get(str(row.source_class),0))+1;src_ids[int(row.source_oid)]=true
		check(rows>100 and invalid_roots==0 and repeated==0,"actual imported deterministic source low geometry seats and class IDs")
		check(foliage.live_triangles<=IrishDingleCLowHabitat.MAX_TRIANGLES and foliage.live_roots>0,"actual imported mesh budget and launch landscape")
		check(foliage.snapshot().actual_new_colliders==0 and foliage.snapshot().physics_or_score_writes==0,"visual-only low layer")
		check(not foliage.snapshot().actual_tread_observer_bound and foliage.snapshot().actual_solver_tread.is_empty(),"tiny source fixture intentionally has no bound gameplay solver; tread not claimed")
	_finish({"macro_valid":valid,"safe_cells":class_safe,"grass_safe_cells":grass_safe,"source_field_sum":[types.x,types.y,types.z],"source_low_geo_rows":rows,"invalid_roots":invalid_roots,"deterministic_repeats_failed":repeated,"root_class_counts":source_classes,"root_polygon_count":src_ids.size(),"actual_low_geometry":foliage.snapshot() if live else {},"source_cpu_only":true})
func _finish(result:Dictionary)->void:
	print(JSON.stringify({"checks":checks,"failures":errors,"actual":result}))
	quit(0 if errors.is_empty() else 1)
