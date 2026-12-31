extends SceneTree
# Explicit source geometry witness. Diagnostic landscape.sync focus is
# not a player trajectory: no tire transform, launch, score or save writes.
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func save_hash()->String:
	return FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
func actual_shape(g:RegionalUplandLandscape,index:int)->Dictionary:
	var d:Dictionary=g.plans[index]
	var m:Dictionary=g.models[d.sku]
	g.sync(Vector3(d.p.x,game.world.surface_fx_height(d.p.x,d.p.y),d.p.y),Vector3.ZERO,true)
	for j in 3:await physics_frame
	if not g.active.has(index):return {"id":d.id,"active":false}
	var body:StaticBody3D=g.active[index]
	var col:=body.get_child(0) as CollisionShape3D
	if col==null or not col.shape is ConcavePolygonShape3D:return {"id":d.id,"active":true,"shape":false}
	var concave:=col.shape as ConcavePolygonShape3D
	var faces:PackedVector3Array=concave.get_faces()
	var source_faces:PackedVector3Array=m.faces
	var exact:=faces.size()==source_faces.size()
	if exact:
		for i in faces.size():
			if faces[i].distance_to(source_faces[i]*float(d.factor))>1e-5:exact=false;break
	var hit:=false
	var hit_point:=Vector3.ZERO
	var ray_attempts:=0
	# Ray through an actual nonembedded trunk/branch triangle normal.
	# This is a geometric physics-server proof, not a scored collision.
	for i in range(0,faces.size()-2,3*maxi(1,floori(float(faces.size())/900.0))):
		var a:Vector3=col.global_transform*faces[i]
		var b:Vector3=col.global_transform*faces[i+1]
		var c:Vector3=col.global_transform*faces[i+2]
		var p:Vector3=(a+b+c)/3.0
		if p.y<game.world.surface_fx_height(p.x,p.z)+.22:continue
		var n:Vector3=(b-a).cross(c-a).normalized()
		if n.length_squared()<.8:continue
		for side in [-1,1]:
			ray_attempts+=1
			var from:Vector3=p+n*.35*float(side);var to:Vector3=p-n*.35*float(side)
			var q:=PhysicsRayQueryParameters3D.create(from,to,1)
			var r:Dictionary=game.world.get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty() and r.collider==body:hit=true;hit_point=r.position;break
		if hit:break
	return {"id":d.id,"active":true,"shape":true,"faces":faces.size(),"source_match":exact,"body_root":vec(body.position),"plan_root":vec(d.origin),"verified_ray":hit,"ray_attempts":ray_attempts,"hit":vec(hit_point),"distance_from_ground":body.position.y-game.world.surface_fx_height(body.position.x,body.position.z),"layer":body.collision_layer}

func run()->void:
	var path:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flank-output="):path=a.trim_prefix("--flank-output=")
	if path.is_empty():quit(2);return
	var expected:bool=ExperimentalFeatures.runtime_requested(&"irish_near_flank_woodland")
	var original_save:=save_hash()
	ck(original_save=="absent","fresh isolated profile")
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.world.regional_upland_landscape):ck(false,"actual regional landscape missing");quit(1);return
	var landscape:RegionalUplandLandscape=game.world.regional_upland_landscape
	ck(game.state=="READY" and game.biome==0 and game.next_gen_career and game.career.selected_id=="child_bike","actual fresh career Ireland READY")
	var initial_pos:Vector3=game.tire.global_position
	var initial_birds:Array[String]=[]
	var initial_animals:Array[String]=[]
	for bird in game.world.birds:initial_birds.append(bird.bird_id)
	for animal in game.world.wildlife:initial_animals.append(animal.target_id)
	var trees:Array[Dictionary]=[]
	var old:Array[Dictionary]=[]
	var physical:Array[Dictionary]=[]
	var static_ok:=true
	for i in landscape.plans.size():
		var d:Dictionary=landscape.plans[i]
		if d.kind!=RegionalUplandLandscape.IRISH_FLANK_KIND:
			old.append({"id":d.id,"p":[d.p.x,d.p.y],"factor":d.factor,"yaw":d.yaw,"origin":vec(d.origin),"src":landscape.models[d.sku].role})
			continue
		var distance:float=d.p.distance_to(RegionalUplandLandscape.START)-float(d.radius)
		static_ok=static_ok and absf(d.p.y)-float(d.radius)>=RegionalUplandLandscape.IRISH_FLANK_MIN_CROWN_Z and distance>=RegionalUplandLandscape.IRISH_FLANK_MIN_CROWN_RADIUS and d.p.x-float(d.radius)>=42.0 and not game.world.in_lake(d.p.x,d.p.y)
		trees.append({"id":d.id,"p":[d.p.x,d.p.y],"crown":d.radius,"closest_launch":distance,"group":d.flank_group,"type":landscape.models[d.sku].role,"tris":d.triangles})
		physical.append(await actual_shape(landscape,i))
	ck((trees.size()>=8 and trees.size()<=RegionalUplandLandscape.IRISH_FLANK_CAP) if expected else trees.is_empty(),"actual requested bounded physical flank groups or exact stock absence")
	ck(static_ok,"all actual tree crowns geometrically clear opening disc and pre-authored central fan")
	if expected:
		var groups:Dictionary={}
		var left:=0;var right:=0
		for d in trees:
			groups[d.group]=true
			if float(d.p[1])<0.0:left+=1
			else:right+=1
		ck(groups.size()>=4 and left>=2 and right>=2,"actual irregular flank pockets across both sides")
		for item in physical:
			ck(item.get("active",false) and item.get("shape",false) and item.get("source_match",false) and item.get("verified_ray",false) and item.get("layer",0)==1 and absf(float(item.get("distance_from_ground",INF)))<.65,"actual seated exact source trunk shape and direct physics ray "+str(item.id))
	ck(landscape.peak_guard_misses==0 and landscape.peak_active<=RegionalUplandLandscape.MAX_ACTIVE and landscape.peak_triangles<=RegionalUplandLandscape.MAX_PHYSICAL_TRIANGLES,"actual source streamed physical capacity/guard budget")
	landscape.sync(initial_pos,Vector3.ZERO,true)
	for i in 3:await physics_frame
	ck(game.tire.global_position.distance_to(initial_pos)<.001 and game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and save_hash()==original_save,"diagnostic source streaming only; actual untouched tire score and save")
	var output:Dictionary={"requested":expected,"trees":trees,"physical":physical,"old_plans":old,"base_macro":landscape.base_macro_count,"base_digest":landscape.base_layout_digest,"bird_ids":initial_birds,"animal_ids":initial_animals,"peak_guard_misses":landscape.peak_guard_misses,"peak_active":landscape.peak_active,"peak_triangles":landscape.peak_triangles,"checks":checks,"failures":failures}
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:failures+=1
	else:f.store_string(JSON.stringify(output));f.close()
	print("IRISH_FLANK_WOODLAND_QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
