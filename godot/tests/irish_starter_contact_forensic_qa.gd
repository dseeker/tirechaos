extends SceneTree
## Read-only physical seam and first impact forensic witness. No contact or
## trajectory writes; one actual ordinary visible-control Space launch.
var checks:=0
var failures:=0
var game:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(vv:Vector3)->Array:return [vv.x,vv.y,vv.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func digest(bytes:PackedByteArray)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes);return ctx.finish().hex_encode()
func district(f:PackedVector3Array,t:Transform3D)->Dictionary:
	var local:=PackedVector3Array()
	var mn:=Vector3(INF,INF,INF)
	var mx:=Vector3(-INF,-INF,-INF)
	for i in range(0,f.size(),3):
		var a:=t*f[i];var b:=t*f[i+1];var c:=t*f[i+2]
		mn=mn.min(a).min(b).min(c);mx=mx.max(a).max(b).max(c)
		var lo:=a.min(b).min(c);var hi:=a.max(b).max(c)
		# Predeclared complete opening window, well before x34 (all 3 vertices).
		if lo.x>=-20. and hi.x<=32. and lo.z>=-16. and hi.z<=16.:
			local.append(a);local.append(b);local.append(c)
	return {"local":local,"world_bounds":[v(mn),v(mx)]}
func inspect_tiles()->Dictionary:
	var rows:Array[Dictionary]=[]
	var all_local:=PackedVector3Array()
	var index:=0
	for child in game.world.surface.get_children():
		var c:=child as CollisionShape3D
		if c==null:continue
		if not c.shape is ConcavePolygonShape3D:
			check(false,"exact current 2m terrain actual ConcavePolygonShape3D expected");continue
		var faces:PackedVector3Array=(c.shape as ConcavePolygonShape3D).get_faces()
		check(faces.size()>0 and faces.size()%3==0,"actual triangle resource nonempty")
		var d:=district(faces,c.global_transform)
		var local:PackedVector3Array=d.local
		all_local.append_array(local)
		rows.append({"shape_scene_index":index,"shape_resource_class":c.shape.get_class(),"transform":tf(c.global_transform),"disabled":c.disabled,"faces":faces.size()/3,
			"whole_shape_local_face_sha256":digest(var_to_bytes(faces)),"opening_face_count":local.size()/3,
			"opening_ordered_world_face_sha256":digest(var_to_bytes(local)),"world_bounds":d.world_bounds})
		index+=1
	check(not rows.is_empty() and all_local.size()>0,"nonempty actual physical opening triangles")
	return {"rows":rows,"all_opening_faces":all_local.size()/3,"all_opening_ordered_world_face_sha256":digest(var_to_bytes(all_local)),"surface_transform":tf(game.world.surface.global_transform),
		"surface_layer":game.world.surface.collision_layer,"surface_mask":game.world.surface.collision_mask,"surface_friction":game.world.surface.physics_material_override.friction,
		"surface_bounce":game.world.surface.physics_material_override.bounce,"server_shape_count":PhysicsServer3D.body_get_shape_count(game.world.surface.get_rid())}
func inspect_targets()->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	var order:=0
	for node in game.world.targets.get_children():
		var t:=node as DescentTarget
		if t==null:continue
		var p:=t.position
		# Scope is authored opening, not measured tire trajectory.
		if p.x>=-12. and p.x<=45. and absf(p.z)<=50. and is_instance_valid(t.light_body):
			var b:CareerLightCarton=t.light_body
			var shape:BoxShape3D=null
			var shape_transform:=Transform3D.IDENTITY
			for c in b.get_children():
				if c is CollisionShape3D and c.shape is BoxShape3D:shape=c.shape;shape_transform=c.global_transform;break
			check(shape!=null and b.freeze and b.collision_layer==2 and b.mass>0.,"actual physical READY carton "+t.target_id)
			if shape!=null:
				var allowed:=CareerLightCarton.starter_pack_allowed(t)
				var expected_size:=CareerLightCarton.STARTER_PACK_SIZE if allowed else CareerLightCarton.SIZE
				var expected_mass:=CareerLightCarton.STARTER_PACK_MASS if allowed else CareerLightCarton.MASS
				var expected_local_y:=-(CareerLightCarton.SIZE.y-expected_size.y)*.5
				check(shape.size.is_equal_approx(expected_size) and is_equal_approx(b.mass,expected_mass) and is_equal_approx(b.position.y,expected_local_y) and is_equal_approx(t.career_light_mass,expected_mass),"real recipe geometry and mass "+t.target_id)
				var bottom_world:Vector3=b.global_transform*Vector3(0,-shape.size.y*.5,0)
				var original_bottom_world:Vector3=t.global_transform*Vector3(0,-CareerLightCarton.SIZE.y*.5,0)
				var seat_error:=bottom_world.distance_to(original_bottom_world)
				check(seat_error<.0002,"actual lower shape retains original bottom seat "+t.target_id)
				rows.append({"id":t.target_id,"target_scene_order":order,"target_transform":tf(t.global_transform),"logical_mass":t.career_light_mass,"body_transform":tf(b.global_transform),
					"body_local_transform":tf(b.transform),"shape_world_transform":tf(shape_transform),"shape_size":v(shape.size),"body_mass":b.mass,"body_inertia":v(b.inertia),
					"friction":b.physics_material_override.friction,"bounce":b.physics_material_override.bounce,"recipe":b.physical_recipe,"bottom_seat_error_m":seat_error})
		order+=1
	check(rows.any(func(r):return r.id=="B0-STARTER-02"),"actual first starter physical carton identity present")
	return rows
func seam_grid()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for x in [-12.,-8.,-4.,0.,4.,8.,16.,24.,32.]:
		for z in [-8.,-2.,-.01,0.,.01,2.,8.]:
			var h:float=game.world.surface_fx_height(x,z)
			var q:=PhysicsRayQueryParameters3D.create(Vector3(x,h+2.,z),Vector3(x,h-2.,z),1,[game.tire.get_rid()])
			var ray:Dictionary=game.world.get_world_3d().direct_space_state.intersect_ray(q)
			var valid:bool=not ray.is_empty() and ray.collider==game.world.surface
			out.append({"x":x,"z":z,"profile_collision_y":h,"profile_normal":v(game.world.normal_at(x,z)),"actual_terrain_ray":valid,
				"actual_ray_y":ray.position.y if valid else null,"actual_ray_normal":v(ray.normal) if valid else null})
	return out
func sample(i:int)->Dictionary:
	var contacts:Array[Dictionary]=[]
	var state:=PhysicsServer3D.body_get_direct_state(game.tire.get_rid())
	if state!=null:
		for j in state.get_contact_count():
			var actor:=state.get_contact_collider_object(j) as Node
			var id:="unknown"
			if actor==game.world.surface:id="terrain"
			elif is_instance_valid(actor):
				var t:=actor.get_parent() as DescentTarget
				id=t.target_id if is_instance_valid(t) else str(actor.name)
			contacts.append({"role":id,"api_local_normal":v(state.get_contact_local_normal(j)),"api_local_position":v(state.get_contact_local_position(j)),
				"api_impulse":v(state.get_contact_impulse(j)),"collider_shape":state.get_contact_collider_shape(j),"local_shape":state.get_contact_local_shape(j)})
	return {"step":i,"p":v(game.tire.global_position),"v":v(game.tire.linear_velocity),"w":v(game.tire.angular_velocity),"actual_terrain_support":game.tire.get_colliding_bodies().has(game.world.surface),
		"direct_state_available":state!=null,"contacts":contacts,"state":game.state}
func run()->void:
	var arm:="stock"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--starter-forensic-arm="):arm=a.trim_prefix("--starter-forensic-arm=")
	check(arm in ["stock","rolling","flat","both","negative"] and OS.get_environment("IRISH_FORENSIC_QA_ISOLATED")=="1" and "irish-forensic-qa" in OS.get_environment("XDG_DATA_HOME"),"fresh explicit forensic arm identity")
	check(not FileAccess.file_exists("user://descent_career_v2.cfg") and not FileAccess.file_exists("user://descent_scores.cfg") and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"fresh career and settings")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):check(false,"real READY world");quit(2);return
	var expected_rolling:bool=arm in ["rolling","both"]
	var expected_flat:bool=arm in ["flat","both"]
	check(game.world.regional_profile is IrishRegionalTerrain and not game.world.regional_profile is IrishMappedTerrain and game.world.regional_profile.rolling_meadows_active==expected_rolling,"actual physical profile and rolling policy")
	check(ExperimentalFeatures.runtime_requested(&"irish_starter_flat_cartons")==expected_flat,"actual physical flat-carton feature policy")
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox and game.career.progress.available_tires()==["child_bike"],"clean real ordinary child career")
	check(game.career_hits.hits.is_empty() and game.stage_score==0 and game.tire.freeze and is_zero_approx(game.aim) and is_equal_approx(game.speed,12.) and game.launch_button.visible,"original untouched default READY controls")
	var tiles:=inspect_tiles()
	var targets:=inspect_targets()
	var rays:=seam_grid()
	var initial:=sample(0)
	var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_SPACE
	game._unhandled_input(key)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),12.),"actual default launch once")
	var samples:Array[Dictionary]=[sample(0)]
	# Exactly 144 nominal solver ticks (1.2s), enough for default first hit.
	for tick in range(1,145):
		await physics_frame
		samples.append(sample(tick))
		if game.state!="RUNNING":break
	check(samples.size()==145 and game.career_hits.launches==1 and game.state=="RUNNING","actual uninterrupted first 1.2s physical trajectory")
	var out:Dictionary={"arm":arm,"actual_rolling":expected_rolling,"actual_flat":expected_flat,"tiles":tiles,"targets":targets,"fixed_rays":rays,"initial_ready":initial,
		"actual_samples":samples,"ledger":game.career_hits.hits.duplicate(true),"score":game.stage_score,"checks":checks,"failures":failures}
	print("IRISH_STARTER_FORENSIC "+JSON.stringify(out))
	game.trace.close()
	Engine.time_scale=1.
	quit(1 if failures>0 else 0)
