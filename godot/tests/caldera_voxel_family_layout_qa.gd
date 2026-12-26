extends SceneTree
## Actual radial volcanic scene, independently authored arch placement and
## native-baked geometry parity; no tire/target trajectory data used.
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var world:MountainWorld=game.world
	var family:=world.voxel_outcrops
	var branches:Dictionary={};var variants:Dictionary={};var identities:Dictionary={};var bands:Dictionary={}
	var min_radius:=INF;var max_radius:=0.0;var total_triangles:=0
	var good:=true;var no_target_overlap:=true;var no_arch_overlap:=true;var seating:=true
	for b in family:
		var branch:int=b.get_meta("radial_catchment",-1);var band:int=b.get_meta("elevation_band",-1)
		var v:=b.basalt_variant;var center:=Vector2(b.global_position.x,b.global_position.z)
		var r:=center.distance_to(Vector2(50,0))
		min_radius=minf(r,min_radius);max_radius=maxf(r,max_radius)
		good=good and b.volcanic and b.is_in_group("terrain_obstacle") and str(b.name).begins_with("FixedBoulder_") and not identities.has(str(b.name)) and branch>=0 and not branches.has(branch)
		identities[str(b.name)]=true;branches[branch]=true;bands[band]=true;variants[v]=true
		var mesh_faces:=b.visual.mesh.get_faces()
		good=good and mesh_faces==b.collider.shape.get_faces() and VoxelOutcropMesher.geometry_hash(b.unit_mesh)==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(0,v))
		total_triangles+=mesh_faces.size()/3
		seating=seating and float(b.get_meta("lava_clearance_m",0))>=18.0 and float(b.get_meta("seat_normal_y",0))>=.80
		if branch!=6:seating=seating and float(b.get_meta("foot_gap_max_m",99))<=maxf(.40,b.radius_m*.18) and float(b.get_meta("foot_gap_min_m",-99))>=-maxf(.88,b.radius_m*.30)
		for t in world.targets.get_children():
			if t is Node3D and center.distance_to(Vector2(t.position.x,t.position.z))<b.radius_m+.6:no_target_overlap=false
		for other in family:
			if other!=b and center.distance_to(Vector2(other.global_position.x,other.global_position.z))<b.radius_m+other.radius_m:no_arch_overlap=false
		print("FAMILY SITE ",b.name," branch=",branch," band=",band," variant=",v," size=",b.radius_m*2," r=",r," position=",b.position," dry=",b.get_meta("lava_clearance_m")," slope=",b.get_meta("seat_normal_y")," feet=[",b.get_meta("foot_gap_min_m",0),",",b.get_meta("foot_gap_max_m",0),"] backend=",b.backend)
	check(game.biome==3 and world.regional_profile is CalderaRadialRegion and world.hazard_count==80,"actual radial environment and original fixed slot budget")
	check(family.size()>=6 and family.size()<=8 and branches.size()==family.size(),"independent family across at least six genuine catchments, no duplicates")
	check(variants.size()==3 and bands.size()>=4 and min_radius<800.0 and max_radius>1200.0,"three distinct forms distributed across at least four elevation bands")
	check(good and total_triangles<40000,"exact per-arch visible/physical geometry and bounded static triangle budget")
	check(seating,"actual dry seating, normal and two supported footings")
	check(no_target_overlap and no_arch_overlap,"no manufactured target overlap or arch overlap")
	var macro_overlaps:=0
	if is_instance_valid(world.caldera_rock_landscape):
		for a in family:
			for m in world.caldera_rock_landscape.placements:
				if Vector2(a.position.x,a.position.z).distance_to(m.p)<a.radius_m+float(m.radius):macro_overlaps+=1
	print("EXISTING_MACRO_OVERLAPS ",macro_overlaps)
	check(macro_overlaps==0,"existing macro geological outcrop footprints do not overlap family")
	var distributed_overlaps:=0
	var distributed_count:=0
	if is_instance_valid(world.caldera_rock_landscape) and is_instance_valid(world.caldera_rock_landscape.distributed):
		var plans:=world.caldera_rock_landscape.distributed.plans
		distributed_count=plans.size()
		for a in family:
			for m in plans:
				if Vector2(a.position.x,a.position.z).distance_to(m.p)<a.radius_m+float(m.radius):distributed_overlaps+=1
	print("DISTRIBUTED_MACRO_OVERLAPS ",distributed_overlaps," count=",distributed_count," family_setup_ms=",float(world.voxel_family_setup_usec)/1000.0)
	check(distributed_count>=64 and distributed_overlaps==0,"combined physical regional field has no family footprint overlap")
	check(is_instance_valid(world.voxel_outcrop) and world.voxel_outcrop.name=="FixedBoulder_22" and world.voxel_outcrop.basalt_variant==0,"unchanged original featured arch ID and form")
	var native:=VoxelOutcropMesher.native_available() and not "--voxel-fallback" in OS.get_cmdline_user_args()
	check(family.all(func(b):return b.backend==( "voxel_tools_native" if native else "baked_voxel_tools_fallback")),"expected common backend for entire family")
	if native:
		for variant in range(3):
			for state in range(5):
				var buffer:Object=VoxelBasaltMesher.create_buffer(variant)
				if state>0:VoxelBasaltMesher.carve(buffer,state,variant)
				var unit:=VoxelOutcropMesher.mesh_unit(buffer,VoxelOutcropMesher.solid_cells(buffer))
				check(VoxelOutcropMesher.geometry_hash(unit)==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(state,variant)),"exact native/baked variant %d state %d"%[variant,state])
	print("FAMILY LAYOUT ",checks-bad,"/",checks," arches=",family.size()," total_triangles=",total_triangles," branches=",branches.keys()," bands=",bands.keys()," radius_m=",min_radius,"..",max_radius)
	game.queue_free();await process_frame;quit(0 if bad==0 else 1)
