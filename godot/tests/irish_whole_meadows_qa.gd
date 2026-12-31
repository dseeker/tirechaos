extends SceneTree
# Actual stage0 world, real streamed colliders, and matched native screenshots.
# Inspection camera is read-only QA, never a gameplay camera or launch.
var checks:=0
var failures:=0
var game:Variant
var world:MountainWorld
var output:=""
var rows:Array[Dictionary]=[]
var rays:Array[Dictionary]=[]
var images:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_frame(name:String,pose:Dictionary)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img!=null and not img.is_empty() and img.get_width()==1280 and img.get_height()==720,name+" original 1280x720")
	if img==null or img.is_empty():return
	check(img.save_png(output+"/"+name+".png")==OK,name+" PNG saved")
	images.append({"name":name,"pose":pose,"width":img.get_width(),"height":img.get_height()})
func audit_ray(p:Vector2)->void:
	var h:=world.surface_fx_height(p.x,p.y)
	world.sync_region(Vector3(p.x,h,p.y))
	await physics_frame
	await physics_frame
	var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+2.,p.y),Vector3(p.x,h-2.,p.y),1)
	var result:=world.get_world_3d().direct_space_state.intersect_ray(query)
	var real:bool=not result.is_empty() and result.collider==world.surface
	var actual:float=result.position.y if real else -999.
	check(real and absf(actual-h)<.025,"actual terrain collision at %.2f %.2f"%[p.x,p.y])
	rays.append({"xz":[p.x,p.y],"expected_y":h,"actual_y":actual,"terrain":real})
func run()->void:
	output=arg("--capture-dir")
	var mode:=arg("--meadow-arm")
	if output.is_empty() or mode not in ["stock","positive","negative"]:quit(2);return
	var expected:=mode=="positive"
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world
	check(is_instance_valid(world) and game.state=="READY" and game.next_gen_career and game.biome==0,"actual new career READY stage")
	if not is_instance_valid(world) or not world.regional_profile is IrishRegionalTerrain:check(false,"actual authored regional Ireland");quit(2);return
	var profile:=world.regional_profile as IrishRegionalTerrain
	check(profile.rolling_meadows_active==expected and world.has_irish_meadow_water()==expected,"actual feature state and negative precedence")
	check(profile.minimum==Vector2(-160,-480) and profile.maximum==Vector2(1280,480),"unchanged full regional bounds")
	var center_heights:Array=[]
	for x in range(-12,35,2):
		for z in [-24,-8,0,8,24]:
			center_heights.append([x,z,world.height(x,z)])
	var rises:=0
	for z in [-180,-90,-30,0,45,120,190]:
		var up:=0;var down:=0;var turns:=0;var previous:=false
		var m:=0.;var points:Array=[]
		for x in range(40,901,4):
			var h:=world.height(x,z)
			var dx:=(world.height(x+2.,z)-world.height(x-2.,z))/4.
			var dz:=(world.height(x,z+2.)-world.height(x,z-2.))/4.
			if dx>.025:up+=1
			if dx<-.05:down+=1
			if dx>.025 and not previous:turns+=1
			previous=dx>.025
			m=maxf(m,Vector2(dx,dz).length())
			points.append([x,h,dx,dz])
		if up>=10 and down>=60 and turns>=3:rises+=1
		rows.append({"z":z,"up":up,"down":down,"upslope_segments":turns,"max_grade":m,"points":points})
		check(m<1.10,"no unwalkable regional transect wall z=%s"%z)
	if expected:check(rises>=5,"at least five broad transects have repeated physically uphill/downhill segments")
	var cross:Array=[]
	for x in [60.,120.,240.,420.,660.,820.,1040.]:
		var section:Array=[]
		for z in range(-220,221,4):section.append(world.height(x,z))
		cross.append({"x":x,"samples":section})
	var shoulder_samples:Array=[]
	for i in IrishRegionalTerrain.MEADOWS.POND_PLANS.size():
		var plan:Dictionary=IrishRegionalTerrain.MEADOWS.POND_PLANS[i]
		var center:Vector2=plan.center;var radii:Vector2=plan.radii
		for ring in [1.0,1.3,1.6,1.9,2.2,2.5,2.8,3.1]:
			for angle in 12:
				var p:Vector2=center+Vector2.from_angle(TAU*float(angle)/12.)*radii*float(ring)
				var dx:float=(world.height(p.x+2.,p.y)-world.height(p.x-2.,p.y))/4.
				var dz:float=(world.height(p.x,p.y+2.)-world.height(p.x,p.y-2.))/4.
				shoulder_samples.append([i,ring,angle,p.x,p.y,dx,dz])
	var hydro:Array=[]
	if expected:
		check(profile.meadow_pond_sites.size()==3 and world.lake_materials.size()==4,"three real ponds and a separate continuous river water mesh")
		var wet_targets:Array=[]
		for target in world.targets.get_children():
			if target is Node3D and world.in_lake(target.position.x,target.position.z):wet_targets.append(str(target.name))
		check(wet_targets.is_empty(),"no existing target centre submerged by new physical basins: "+str(wet_targets))
		for i in profile.meadow_pond_sites.size():
			var site:Dictionary=profile.meadow_pond_sites[i]
			var p:Vector2=site.center;var level:=world.water_surface_at(p.x,p.y)
			var depth:=level-world.surface_fx_height(p.x,p.y)
			check(world.water_site_at(p.x,p.y)==i and world.surface_kind(p.x,p.y)=="WATER" and depth>.10 and depth<.38,"actual bounded shallow pond %d"%i)
			check(not world.in_lake(p.x+float(site.radii.x)*1.6,p.y),"dry pond approach %d"%i)
			hydro.append({"id":i,"center":[p.x,p.y],"depth":depth,"level":level})
		var model=IrishRegionalTerrain.MEADOWS
		var prev:=INF
		for x in range(120,793,8):
			var center:float=model.river_center(x)
			var level:=world.water_surface_at(x,center)
			var depth:=level-world.surface_fx_height(x,center)
			check(world.water_site_at(x,center)==3 and level<prev and depth>.04 and depth<.35 and not world.in_lake(x,center+8.),"continuous downhill fordable brook at %d"%x)
			hydro.append({"id":3,"center":[x,center],"depth":depth,"level":level});prev=level
	else:
		check(profile.meadow_pond_sites.is_empty() and world.lake_materials.is_empty() and world.water_site_at(130,-50)==-1,"stock Irish water unchanged")
	for p in [Vector2(47.25,-31.75),Vector2(130.25,-50.25),Vector2(130,-50),Vector2(130,-40),Vector2(117,-50),Vector2(175.25,9.25),Vector2(260.25,-70.25),Vector2(260,-70),Vector2(481.25,120.25),Vector2(642.25,164.75),Vector2(817.25,-130.75),Vector2(1055.25,210.25)]:
		await audit_ray(p)
	if DisplayServer.get_name()!="headless":
		world.sync_region(game.tire.global_position)
		await physics_frame
		await save_frame("ready",{"kind":"actual untouched career READY"})
		var cam:=Camera3D.new();world.add_child(cam);cam.fov=65.;cam.current=true
		var views:=[["opening_fields",Vector2(-12,-7),4.,Vector2(125,20)],["near_pond",Vector2(103,-28),9.,Vector2(130,-50)],["middle_pond",Vector2(236,-46),10.,Vector2(260,-70)],["river_valley",Vector2(255,87),11.,Vector2(337,55)],["far_pond",Vector2(610,141),12.,Vector2(642,165)],["long_rolling_meadows",Vector2(467,-55),20.,Vector2(735,20)]]
		for v in views:
			var p:Vector2=v[1];var aim:Vector2=v[3]
			cam.global_position=Vector3(p.x,world.height(p.x,p.y)+float(v[2]),p.y)
			cam.look_at(Vector3(aim.x,world.height(aim.x,aim.y)+1.,aim.y))
			world.sync_region(cam.global_position)
			await physics_frame
			await save_frame(str(v[0]),{"kind":"fixed terrain inspection, not gameplay camera","position":vec(cam.global_position),"aim":[aim.x,aim.y],"eye_agl":v[2],"fov":cam.fov})
	check(game.stage_score==0 and game.career_hits.hits.is_empty() and game.tire.freeze,"read-only geometry audit, no launch or scoring")
	var report={"arm":mode,"active":expected,"checks":checks,"failures":failures,"source_sha":arg("--source-sha"),"renderer":RenderingServer.get_current_rendering_method(),"opening":center_heights,"transects":rows,"cross":cross,"shoulder_samples":shoulder_samples,"hydro":hydro,"rays":rays,"images":images,"rising_transects":rises}
	var f:=FileAccess.open(output+"/terrain.json",FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(report));f.close()
	print("IRISH_WHOLE_MEADOWS_QA ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
