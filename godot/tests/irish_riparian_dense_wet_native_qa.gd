extends SceneTree
## Actual native driver source shore proof and camera-only inspection.
var checks:=0
var failures:=0
var output:=""
var game:Node3D
var world:MountainWorld
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _k(p:Vector2)->Vector2i:return Vector2i(roundi(p.x*100.0),roundi(p.y*100.0))
func _frame(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else ""}
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float)->Dictionary:
	ck(not world.in_lake(p.x,p.y),"actual dry bank camera "+name)
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+.4,q.y));cam.fov=65.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var landscape:=world.regional_upland_landscape
	landscape.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(landscape.ground_ecology):landscape.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(landscape.living_meadow):landscape.living_meadow._sync(p,true)
	for i in 3:await process_frame
	var result:=await _frame(name);result["eye_xz"]=[p.x,p.y];result["height_m"]=height;return result
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dense-wet-dir="):output=arg.trim_prefix("--dense-wet-dir=")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ display readback")
	if failures>0:quit(1);return
	var probe:=MultiMesh.new();probe.transform_format=MultiMesh.TRANSFORM_3D;probe.mesh=BoxMesh.new();probe.instance_count=1;probe.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(2.5,7.25,-3.0)))
	ck(probe.get_instance_transform(0).origin==Vector3(2.5,7.25,-3.0) and not probe.buffer.is_empty(),"actual nonidentity renderer driver buffer")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var before:Vector3=game.tire.global_position;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var mosaic:Node3D=meadow.mosaic;var broad:Node3D=mosaic.broad
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_actual_riparian_margin_review")
	var near_expected:=ExperimentalFeatures.runtime_requested(&"irish_riparian_near_pond_review")
	var dense_expected:=ExperimentalFeatures.runtime_requested(&"irish_riparian_dense_margin_review")
	var margin:=mosaic.riparian as IrishActualRiparianMargin
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and expected and is_instance_valid(margin) and margin.near_pond_active==near_expected and margin.dense_active==dense_expected,"actual ordinary mapped READY and optional current dry shore root source")
	var lookup:Dictionary={};var original:=PackedStringArray();var roots:=0;var source_errors:=0;var driver_errors:=0;var wet_errors:=0;var max_seat:=0.0;var roles:Dictionary={};var water_sites:Dictionary={};var support_rows:Array=[];var dense_roots:=0;var actual_dense_keys:Dictionary={};var old_wet_keys:=PackedStringArray()
	for rows in broad.plans.values():
		for row in rows:
			var p:Vector2=row.p;lookup[_k(p)]=row
	for tile in broad.far_tiles.values():
		for child in tile.node.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null or node.multimesh==null:continue
			var mm:=node.multimesh
			for i in mm.instance_count:
				var pose:Transform3D=node.global_transform*mm.get_instance_transform(i);var p:=Vector2(pose.origin.x,pose.origin.z);var key:=_k(p);var row:Dictionary=lookup.get(key,{})
				if row.is_empty():
					for x in range(-1,2):
						for z in range(-1,2):
							if lookup.has(key+Vector2i(x,z)):row=lookup[key+Vector2i(x,z)]
				if row.is_empty() or p.distance_to(row.p)>.016:driver_errors+=1;continue
				if not bool(row.get("riparian_companion",false)):
					original.append(str(row.id)+"|"+str(pose));continue
				roots+=1;var dense:=bool(row.get("riparian_dense_companion",false));var q:Vector2=row.riparian_wet_point;var site:int=row.riparian_water_site;var role:int=row.riparian_role;var water:float=world.water_surface_at(q.x,q.y);var rise:=world.surface_fx_height(p.x,p.y)-water
				if world.in_lake(p.x,p.y):wet_errors+=1
				if world.water_site_at(q.x,q.y)!=site or not world.in_lake(q.x,q.y) or p.distance_to(q)>3.5 or rise<-.015 or rise>1.55 or absf(rise-float(row.riparian_ground_above_water_m))>.002 or p.x<48.0 or (p.x<160.0 and absf(p.y)<62.0 and (not near_expected or site!=0)):source_errors+=1
				max_seat=maxf(max_seat,absf(pose.origin.y-world.surface_fx_height(p.x,p.y)))
				roles[str(role)]=int(roles.get(str(role),0))+1;water_sites[str(site)]=int(water_sites.get(str(site),0))+1
				if dense:
					dense_roots+=1;actual_dense_keys[_k(p)]=true
				else:old_wet_keys.append(str(row.id)+"|"+str(pose))
				support_rows.append({"dense":dense,"p":[p.x,p.y],"actual_nearest_wet":[q.x,q.y],"site":site,"role":role,"rise_m":rise})
	original.sort();old_wet_keys.sort();var snap:Dictionary=margin.snapshot() if expected else {}
	ck(driver_errors==0 and source_errors==0 and wet_errors==0 and max_seat<=.055,"every actual new native shore driver root dry, real wet neighbor/level and protected launch")
	if expected:ck(roots>=150 and roots==snap.actual_selected_roots and water_sites==snap.actual_selected_water_sites and roles==snap.actual_selected_roles and water_sites.size()>=2 and int(roles.get("1",0))+int(roles.get("3",0))>int(roles.get("2",0))*4,"actual selected low sedge/grass dominant and distinct real water bank sources")
	else:ck(roots==0,"stock or explicit OFF no new riparian source roots")
	ck(int(water_sites.get("0",0))>=5 if near_expected else int(water_sites.get("0",0))==0,"actual positive near pond0 dry margin outside protected launch; old OFF exact")
	ck(dense_roots==snap.dense_selected and dense_roots<=IrishActualRiparianMargin.DENSE_EXTRA_CAP and dense_roots==actual_dense_keys.size() and (dense_roots>=150 if dense_expected else dense_roots==0),"actual separately allocated dense source driver roots within explicit cap")
	ck(mosaic.find_children("*","CollisionObject3D",true,false).is_empty(),"actual flexible shore source adds no physical bodies")
	var frames:Array=[];frames.append(await _frame("00-actual-ready"));game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	# Fixed actual dry legal bank sites supplied by terrain owner; no
	# candidate-dependent actor repositioning or artificial shore points.
	for site in [["01-pond-near",Vector2(125,-45),Vector2(130,-50)],["02-pond-middle",Vector2(269,-78),Vector2(260,-70)],["03-pond-lower",Vector2(655,160),Vector2(642,165)],["04-main-brook",Vector2(433,30),Vector2(440,37.14511)],["05-lower-brook",Vector2(614,11),Vector2(620,5)],["06-far-brook",Vector2(734,21),Vector2(740,27.06841)]]:
		frames.append(await _view(cam,site[0],site[1],site[2],1.4))
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual bank camera only preserves tire, score and ledger")
	# Verify actual near source roots never add an unallocated far dense root
	# (the original near/far policy is otherwise unchanged).
	var dense_near_errors:=0;var dense_near_rows:=0
	for cell in mosaic.live.values():
		var candidates:Dictionary={}
		for row in cell.records:
			if bool(row.get("riparian_dense_companion",false)):
				candidates[_k(row.p)]=true
				if not broad.dense_wet_selected(row.p):dense_near_errors+=1
		for child in cell.node.get_children():
			var node:=child as MultiMeshInstance3D
			if node==null or node.multimesh==null:continue
			for i in node.multimesh.instance_count:
				var p:Vector3=(node.global_transform*node.multimesh.get_instance_transform(i)).origin
				var k:=_k(Vector2(p.x,p.z))
				if candidates.has(k):dense_near_rows+=1
	ck(dense_near_errors==0 and (dense_near_rows>0 if dense_expected else dense_near_rows==0),"actual selected same source near dense roots, no unallocated plant pop-in")
	var names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):names.append(str(world.get_path_to(child)))
	names.sort()
	print("IRISH_RIPARIAN_DENSE_WET_NATIVE_QA "+JSON.stringify({"expected":dense_expected,"actual_dense_roots":dense_roots,"actual_dense_near_rows":dense_near_rows,"actual_dense_near_errors":dense_near_errors,"actual_old_wet_digest":JSON.stringify(Array(old_wet_keys)).sha256_text(),"actual_selected_roots":roots,"actual_source_errors":source_errors,"actual_driver_errors":driver_errors,"actual_wet_root_errors":wet_errors,"actual_max_seating_m":max_seat,"actual_water_sites":water_sites,"actual_roles":roles,"actual_original_rows_digest":JSON.stringify(Array(original)).sha256_text(),"actual_world_body_names_sha256":JSON.stringify(Array(names)).sha256_text(),"source":snap,"actual_support_rows":support_rows,"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
