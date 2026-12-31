extends SceneTree
## Actual full READY grouped source wood shapes and legal Free Exploration
## launches into distinct trees in the same actual grove. No injected pose,
## velocity, fake collision, score or career entitlement. User-facing
## exploration placement and ordinary Space launch are the only controls.
var checks:=0
var failures:=0
var game:Node3D
var world:MountainWorld
var woods:IrishPhysicalWoodlandCorridors
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _scene(path:String)->void:
	game=load(path).instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;woods=world.get_node_or_null("IrishPhysicalWoodlandCorridors") as IrishPhysicalWoodlandCorridors
func _end_scene()->void:
	if is_instance_valid(game):
		game.trace.close()
		root.remove_child(game);game.queue_free();current_scene=null
		for i in 3:await process_frame
func _initial_group_proof()->Dictionary:
	var stock_names:=PackedStringArray()
	var body_count:=0;var new_bodies:=0;var actual_shape_count:=0
	for child in world.find_children("*","CollisionObject3D",true,false):
		body_count+=1
		if is_instance_valid(woods) and woods.is_ancestor_of(child):new_bodies+=1
		else:stock_names.append(str(world.get_path_to(child)))
	stock_names.sort()
	var result={"body_count":body_count,"new_bodies":new_bodies,"original_body_names_sha256":JSON.stringify(Array(stock_names)).sha256_text(),"original_layout_digest":world.regional_upland_landscape.layout_digest(),"source_shapes":0,"actual_ray_owners":0,"actual_transform_exact":0,"grouped":false,"roots":[]}
	if not is_instance_valid(woods):return result
	result.grouped=woods.grouped_bodies
	var space:=world.get_world_3d().direct_space_state
	for row in woods.roots:
		var actor:=row.body as StaticBody3D;var shape_node:=row.shape_ref as CollisionShape3D
		var shape:=shape_node.shape as ConcavePolygonShape3D
		var points:=shape.get_faces()
		var exact:=points.size()==woods.faces.size()
		var world_transform_exact:=exact
		var basis:=Basis(Vector3.UP,float(row.yaw));var max_error:=0.0
		if exact:
			for j in points.size():
				var source:=woods.faces[j]*float(row.factor)
				if points[j].distance_to(source)>.00001:exact=false
				var expected:Vector3=row.origin+basis*(source+row.move)
				var actual:=shape_node.global_transform*points[j]
				max_error=maxf(max_error,actual.distance_to(expected))
			world_transform_exact=max_error<.0002
		if exact:actual_shape_count+=1
		if world_transform_exact:result.actual_transform_exact+=1
		var target_id:String=row.id;var hit:=false;var engine_shape:=-1
		var p:Vector2=row.p;var h:=world.surface_fx_height(p.x,p.y)
		for triangle in points.size()/3:
			var k:=triangle*3
			var a:Vector3=shape_node.global_transform*points[k]
			var b:Vector3=shape_node.global_transform*points[k+1]
			var c:Vector3=shape_node.global_transform*points[k+2]
			var mid:Vector3=(a+b+c)/3.0
			if mid.y-h<.3 or mid.y-h>3.0:continue
			var normal:Vector3=(b-a).cross(c-a).normalized()
			if normal.length_squared()<.8:continue
			var query:=PhysicsRayQueryParameters3D.create(mid+normal*.055,mid-normal*.055,1)
			query.hit_back_faces=true
			var ray:=space.intersect_ray(query)
			if ray.get("collider")!=actor:continue
			engine_shape=int(ray.shape)
			if woods.grouped_bodies:
				var owner:=IrishPhysicalWoodlandCorridors.actual_tree_owner(actor,engine_shape)
				if owner.get("id","")!=target_id or owner.get("node")!=shape_node:continue
			hit=true;result.actual_ray_owners+=1;break
		result.roots.append({"id":target_id,"group":str(actor.name),"actual_engine_shape_index":engine_shape,"direct_ray_resolves_same_tree":hit,"actual_source_shape_exact":exact,"actual_source_transform_max_error_m":max_error})
	result.source_shapes=actual_shape_count
	return result
func _legal_launch_to(row:Dictionary)->bool:
	var p:Vector2=row.p;var actor:=row.body as StaticBody3D
	var spec:=CareerTireArt.lookup("suv")
	var world_space:=world.get_world_3d().direct_space_state
	# Choose a valid real UI launch site from source dry ground and actual
	# trunk ray, not a predetermined tire trajectory or scripted hit.
	for h in [0.0,45.0,-45.0,90.0,-90.0,135.0,-135.0,180.0]:
		var aim:=deg_to_rad(float(h))
		var direction:=Vector2.from_angle(aim)
		for distance in [3.2,4.0,5.0]:
			var site:=p-direction*float(distance)
			if world.in_lake(site.x,site.y) or world.normal_at(site.x,site.y).y<.83:continue
			var start_y:=world.surface_fx_height(site.x,site.y)+float(spec.radius)
			var end_y:=world.surface_fx_height(p.x,p.y)+float(spec.radius)
			var query:=PhysicsRayQueryParameters3D.create(Vector3(site.x,start_y,site.y),Vector3(p.x,end_y,p.y),1)
			query.hit_back_faces=true
			var ray:=world_space.intersect_ray(query)
			if ray.get("collider")!=actor:continue
			var owner:=IrishPhysicalWoodlandCorridors.actual_tree_owner(actor,int(ray.shape))
			if owner.get("id","")!=row.id:continue
			game.aim_slider.value=float(h)
			var checked:Dictionary=await game.explore_place(site,"suv")
			if not checked.get("ok",false):continue
			for i in 3:await physics_frame
			game.power_slider.value=clampf(10.0,game.power_slider.min_value,game.power_slider.max_value)
			if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
			var launch:=InputEventKey.new();launch.pressed=true;launch.keycode=KEY_SPACE
			game._unhandled_input(launch)
			return game.state=="RUNNING"
	return false
func _explore_attempt(grove_site:int,target_id:String,attempt:int)->Dictionary:
	await _scene("res://scenes/descent_explore.tscn")
	if not is_instance_valid(woods) or not woods.grouped_bodies:return {}
	var target:Dictionary={}
	for row in woods.roots:
		if int(row.site)==grove_site and row.id==target_id:target=row;break
	if target.is_empty():return {}
	ck(game.exploration_mode and game.career.exploring() and game.state=="READY","actual legal Free Exploration READY")
	var launched:=await _legal_launch_to(target)
	ck(launched,"actual valid public exploration placement and Space launch "+target_id)
	if not launched:return {}
	var observed:Dictionary={}
	for i in 360:
		await physics_frame
		for key:String in game.career_hits.hits:
			if not key.begins_with("rigid:IrishWoodland_"):continue
			var id:=key.trim_prefix("rigid:")
			for row in woods.roots:
				if row.id==id and int(row.site)==grove_site:observed[id]=game.career_hits.hits[key]
		if observed.size()>=2 or (not observed.is_empty() and i>=180) or game.state!="RUNNING":break
	game.trace.close()
	var events:Array=[]
	var path:String=game.trace.path
	if FileAccess.file_exists(path):
		for line in FileAccess.get_file_as_string(path).split("\n",false):
			var e:Variant=JSON.parse_string(line)
			if e is Dictionary and e.get("event") in ["woodland_tree_direct_contact","career_hit"]:events.append(e)
		if not output.is_empty():DirAccess.copy_absolute(path,output.path_join("exploration-attempt-%d.jsonl"%attempt))
	var direct:Dictionary={}
	for e in events:
		if e.event!="woodland_tree_direct_contact" or not e.data.qualified or not e.data.solver_evidence:continue
		var id:String=e.data.tree
		if not observed.has(id):continue
		if is_equal_approx(float(observed[id].evidence_ns),float(e.data.impulse_ns)) and int(e.data.shape_index)>=0:
			direct[id]={"actual_tree":id,"actual_grove":e.data.grove,"actual_shape_index":e.data.shape_index,"actual_point":e.data.contact,"actual_impulse_ns":e.data.impulse_ns,"actual_ledger":observed[id]}
	var result={"actual":direct,"ledger":observed,"target":target_id,"group":str(target.body.name),"score":game.stage_score,"career_recordless":game.career.read_only}
	await _end_scene()
	return result
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--woodland-group-dir="):output=arg.trim_prefix("--woodland-group-dir=")
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_physical_woodland_corridors")
	var grouped:=ExperimentalFeatures.runtime_requested(&"irish_woodland_grove_bodies")
	await _scene("res://scenes/descent_next_gen.tscn")
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0,"actual ordinary child tire READY")
	ck(expected==is_instance_valid(woods),"actual independent wood availability")
	var proof:=_initial_group_proof()
	if expected:
		ck(proof.source_shapes==48 and proof.actual_transform_exact==48 and proof.actual_ray_owners==48,"all48 exact source wood shapes/world transforms and actual engine direct rays")
		ck(proof.grouped==grouped and proof.new_bodies==(woods.groves.size() if grouped else 48),"actual 8 grouped or48 legacy full READY registered bodies")
	else:ck(proof.new_bodies==0 and proof.source_shapes==0,"stock actual no new woodland shapes")
	var attempt_rows:Array=[]
	if grouped and failures==0:
		var site:=int(woods.groves[0].site)
		var targets:Array[String]=[]
		for index in woods.groves[0].indices:targets.append(woods.roots[index].id)
		await _end_scene()
		var first:=await _explore_attempt(site,targets[0],0);attempt_rows.append(first)
		var all_actual:Dictionary=first.get("actual",{}).duplicate(true)
		if all_actual.size()<2:
			var second_target:=""
			for id in targets:
				if not all_actual.has(id):second_target=id;break
			if not second_target.is_empty():
				var second:=await _explore_attempt(site,second_target,1);attempt_rows.append(second)
				all_actual.merge(second.get("actual",{}),true)
		var group_names:Dictionary={};var shapes:Dictionary={}
		for row in all_actual.values():group_names[row.actual_grove]=true;shapes[row.actual_shape_index]=true
		ck(all_actual.size()>=2 and group_names.size()==1 and shapes.size()>=2,"two distinct genuine direct source tree score IDs in one actual grouped grove")
		ck(not FileAccess.file_exists("user://descent_career_v2.cfg"),"recordless exploration leaves real career save absent")
	else:await _end_scene()
	print("IRISH_GROUPED_WOODLAND_QA "+JSON.stringify({"expected":expected,"grouped":grouped,"body_proof":proof,"actual_legal_exploration_attempts":attempt_rows,"same_run_double_hit":not attempt_rows.is_empty() and attempt_rows[0].get("actual",{}).size()>=2,"checks":checks,"failures":failures}))
	quit(1 if failures>0 else 0)

