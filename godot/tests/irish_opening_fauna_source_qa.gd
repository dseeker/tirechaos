extends SceneTree
## Actual ordinary READY source plan and complete real 120Hz route witness.
## No camera/tire/aim/force/score intervention; headless is source projection
## proxy only. Native actual frames captured only at genuine visible samples.
var world:MountainWorld
var game:Node3D
var meadow:IrishLivingMeadow
var window:IrishOpeningFaunaHabitat
var checks:=0
var failures:=0
var actual_tick:=0
var target_ticks:=1200
var capture_native:=false
var output:=""
var rows:Array=[]
var frames:Array=[]
var peak:Dictionary={}
var snapshots:Array=[]
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func identity()->Dictionary:
	var ground:=PackedStringArray();var physical_birds:=PackedStringArray();var body_names:=PackedStringArray()
	for animal:DescentTarget in world.wildlife:ground.append(animal.target_id)
	for bird:LivingBird in world.birds:physical_birds.append(bird.bird_id)
	for child in world.find_children("*","CollisionObject3D",true,false):body_names.append(str(world.get_path_to(child)))
	ground.sort();physical_birds.sort();body_names.sort()
	return {"ground":Array(ground),"physical_birds":Array(physical_birds),"body_names_sha256":JSON.stringify(Array(body_names)).sha256_text(),"old_scenic_birds":meadow.birds.size()}
func _source_census(expected:bool)->Dictionary:
	if not expected:
		ck(not is_instance_valid(window),"disabled/no dependent source no opening visual nodes")
		return {}
	ck(is_instance_valid(window) and window.source_ok,"actual source active")
	if not is_instance_valid(window):return {}
	var s:=window.snapshot();var errors:=0;var actual_flower_tris:=0;var anchors:Dictionary={};var flower_patches:Dictionary={}
	for row:Dictionary in window.floral_rows:
		var p:Vector2=row.p;var node:MeshInstance3D=row.node;var model:Dictionary=meadow.models[int(row.model_id)]
		var pose:Transform3D=node.global_transform
		if not is_instance_valid(node) or node.mesh!=model.mesh or row.source!=model.source or int(model.role)!=2 or not meadow._safe(p) or world.in_lake(p.x,p.y) or absf(pose.origin.y-world.surface_fx_height(p.x,p.y)+.004)>.0002 or Vector2(pose.origin.x,pose.origin.z).distance_to(p)>.0002:errors+=1
		actual_flower_tris+=int(node.mesh.get_faces().size()/3)
		flower_patches[int(row.patch)]=int(flower_patches.get(int(row.patch),0))+1;anchors[p]=true
	for b:IrishMeadowButterfly in window.butterflies:
		if not anchors.has(b.anchor) or not window._safe_flight(b.anchor) or b.find_children("*","CollisionObject3D",true,false).size()!=0:errors+=1
	for b:LivingBird in window.birds:
		var anchor:=Vector2(b.anchor.x,b.anchor.z);var rel:=anchor-IrishOpeningFaunaHabitat.ORIGIN
		if rel.x<=0.0 or rel.length()<47.99 or rel.length()>78.01 or absf(rel.angle())>.821 or b.altitude<4.49 or b.altitude>5.51 or world.in_lake(anchor.x,anchor.y) or world.surface_kind(anchor.x,anchor.y)!="GRASS":errors+=1
		for i in 12:
			var q:=anchor+Vector2(cos(float(i)*TAU/12.0)*b.orbit.x,sin(float(i)*TAU/12.0)*b.orbit.y)
			for old:LivingBird in world.birds:
				if q.distance_to(Vector2(old.anchor.x,old.anchor.z))<22.0:errors+=1
			for old:LivingBird in meadow.birds:
				if q.distance_to(Vector2(old.anchor.x,old.anchor.z))<22.0:errors+=1
		if world.birds.has(b) or meadow.birds.has(b) or not is_instance_valid(b.bird_skeleton) or not is_instance_valid(b.bird_animation) or not b.bird_animation.has_animation("fly"):errors+=1
		for old:LivingBird in world.birds:
			if Vector2(b.anchor.x,b.anchor.z).distance_to(Vector2(old.anchor.x,old.anchor.z))<38.0:errors+=1
		for old:LivingBird in meadow.birds:
			if Vector2(b.anchor.x,b.anchor.z).distance_to(Vector2(old.anchor.x,old.anchor.z))<38.0:errors+=1
	for n in flower_patches.values():
		if int(n)!=3:errors+=1
	ck(errors==0 and actual_flower_tris==int(s.actual_flower_triangles),"actual exact flower geometry and dry seated source, unique anchor and independent scenic rig")
	ck(window.butterflies.size()>=3 and window.butterflies.size()<=IrishOpeningFaunaHabitat.MAX_PATCHES and window.floral_rows.size()==window.butterflies.size()*3 and window.floral_rows.size()<=IrishOpeningFaunaHabitat.MAX_FLOWERS and window.birds.size()==IrishOpeningFaunaHabitat.MAX_CORVIDS,"actual first meadow source windows and rigged flock within fixed budget")
	ck(window.find_children("*","CollisionObject3D",true,false).is_empty(),"fixed visual windows add no physical actor/collider")
	s["actual_source_errors"]=errors
	return s
func _project(actor:Node3D,width:float,height:float,group:String,id:String)->Dictionary:
	var cam:=root.get_camera_3d();var c:=actor.global_position
	if not is_instance_valid(cam) or not actor.is_visible_in_tree() or not cam.is_position_in_frustum(c):return {}
	var size:=cam.get_viewport().get_visible_rect().size;var center:=cam.unproject_position(c);var basis:=cam.global_basis
	var px:=cam.unproject_position(c+basis.x*width*.5).distance_to(cam.unproject_position(c-basis.x*width*.5))
	var py:=cam.unproject_position(c+basis.y*height*.5).distance_to(cam.unproject_position(c-basis.y*height*.5))
	if center.x-px*.5<0 or center.x+px*.5>size.x or center.y-py*.5<0 or center.y+py*.5>size.y:return {}
	var excluded:Array[RID]=[game.tire.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position,c,1,excluded))
	if not hit.is_empty() and Vector3(hit.position).distance_to(c)>.05:return {}
	return {"id":id,"group":group,"tick":actual_tick,"world_position":v(c),"screen_center":[center.x,center.y],"source_projected_width_px":px,"source_projected_width_at_1280":px*1280.0/maxf(size.x,1.0),"source_projected_height_px":py,"actual_viewport_size":[size.x,size.y],"distance_m":cam.global_position.distance_to(c),"actual_terrain_ray_clear":true,"entire_source_proxy_in_frame":true}
func _actors()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	if not is_instance_valid(window):return out
	for b in window.butterflies:
		var a:=_project(b,.054 if b.species==0 else .04698,.031,"opening_pollinator",str(b.name))
		if not a.is_empty():out.append(a)
	for b in window.birds:
		var a:=_project(b,b.wing_span,b.wing_span*.5,"opening_scenic_corvid",b.bird_id)
		if not a.is_empty():out.append(a)
	return out
func _capture(name:String,sample:Dictionary)->void:
	var old_pause:=paused;var pose:Transform3D=game.tire.global_transform;var score:int=game.stage_score
	paused=true;RenderingServer.render_loop_enabled=true
	await process_frame;await RenderingServer.frame_post_draw
	var actual_after:=_actors();var image:=root.get_texture().get_image();var filename:=output.path_join(name+".png")
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok and game.tire.global_transform==pose and game.stage_score==score,"actual native ordinary camera "+name+" without game mutation")
	RenderingServer.render_loop_enabled=false;paused=old_pause
	frames.append({"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","requested_actual_sample":sample,"after_actual_source_projection":actual_after})
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--opening-fauna-dir="):output=arg.trim_prefix("--opening-fauna-dir=")
		if arg=="--opening-fauna-native":capture_native=true
	ck(not output.is_empty() and (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" if capture_native else DisplayServer.get_name()=="headless"),"actual native Forward+ witness or independent headless complete solver")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;meadow=world.regional_upland_landscape.living_meadow;window=meadow.opening_fauna
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opening_fauna_habitat_review")
	var before:=identity()
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and meadow.richer_fauna and Engine.physics_ticks_per_second==120,"ordinary actual READY and untouched first career mode")
	var census:=_source_census(expected)
	if expected and not is_instance_valid(window):quit(1);return
	var start:Vector3=game.tire.global_position;var speed:float=game.speed;var aim:float=game.aim
	var initial_bugs:Dictionary={};var initial_birds:Dictionary={}
	if is_instance_valid(window):
		for b in window.butterflies:initial_bugs[str(b.name)]=b.global_position
		for b in window.birds:initial_birds[b.bird_id]=b.global_position
	if capture_native:target_ticks=480
	var press:=InputEventKey.new();press.keycode=KEY_SPACE;press.pressed=true;Input.parse_input_event(press);await process_frame
	var release:=InputEventKey.new();release.keycode=KEY_SPACE;release.pressed=false;Input.parse_input_event(release)
	for i in 8:
		if game.state=="RUNNING":break
		await physics_frame
	ck(game.state=="RUNNING" and game.speed==speed and game.aim==aim,"ordinary normal launch no hand position or force")
	var observed:Dictionary={}
	var witness:=FileAccess.open(output.path_join("opening-fauna-incremental.jsonl"),FileAccess.WRITE)
	for tick in range(target_ticks+1):
		actual_tick=tick
		var projections:=_actors()
		for a in projections:
			if not peak.has(a.id) or float(a.source_projected_width_at_1280)>float(peak[a.id].source_projected_width_at_1280):peak[a.id]=a.duplicate(true)
		if tick%12==0 or tick==target_ticks:
			var row:Dictionary={"tick":tick,"game_s":game.time,"state":game.state,"tire":v(game.tire.global_position),"velocity":v(game.tire.linear_velocity),"score":game.stage_score,"actors":projections,"camera":str(root.get_camera_3d().get_path())}
			rows.append(row);witness.store_line(JSON.stringify(row));witness.flush()
		if capture_native and (tick==0 or tick==240):
			await _capture("natural-route-%04d"%tick,{"tick":tick,"actors":projections})
		if capture_native:
			for a in projections:
				var minimum:=8.0 if a.group=="opening_pollinator" else 24.0
				if float(a.source_projected_width_at_1280)>=minimum and not observed.has(a.group):
					observed[a.group]=true;await _capture("natural-"+str(a.group)+"-%04d"%tick,a)
		if tick<target_ticks:await physics_frame
	var moved_bugs:=0;var moved_birds:=0;var stable:=true
	if is_instance_valid(window):
		for b in window.butterflies:
			if not initial_bugs.has(str(b.name)):stable=false;continue
			if b.global_position.distance_to(initial_bugs[str(b.name)])>.05:moved_bugs+=1
		for b in window.birds:
			if not initial_birds.has(b.bird_id):stable=false;continue
			if b.global_position.distance_to(initial_birds[b.bird_id])>.5:moved_birds+=1
	var after:=identity()
	ck(before.ground==after.ground and before.physical_birds==after.physical_birds and stable and (not expected or (moved_bugs>=2 and moved_birds==window.birds.size())),"actual physical source and fixed habitat IDs stable, genuine source animations move")
	ck(game.tire.global_position.distance_to(start)>5.0 and actual_tick==target_ticks,"actual ordinary route completed requested physical ticks, no synthetic continuation")
	var best_bug:=0.0;var best_bird:=0.0
	for a in peak.values():
		if a.group=="opening_pollinator":best_bug=maxf(best_bug,float(a.source_projected_width_at_1280))
		else:best_bird=maxf(best_bird,float(a.source_projected_width_at_1280))
	ck((best_bug>=8.0 and best_bird>=24.0) if expected else peak.is_empty(),"actual ordinary camera source proxy fully inside frame and terrain clear for new fauna, native raster distinct")
	if capture_native:ck((observed.has("opening_pollinator") and observed.has("opening_scenic_corvid")) if expected else observed.is_empty(),"actual native natural fauna source event frames")
	var report={"expected":expected,"actual_source":census,"before_identity":before,"after_identity":after,"actual_ticks":actual_tick,"native_capture":capture_native,"target_ticks":target_ticks,"launch_aim":aim,"launch_speed":speed,"moved_butterflies":moved_bugs,"moved_scenic_corvids":moved_birds,"maximum_source_proxy":peak,"best_pollinator_at_1280px":best_bug,"best_scenic_corvid_at_1280px":best_bird,"rows":rows,"frames":frames,"checks":checks,"failures":failures,"projection_limit":"actual source geometry projection proxy and terrain ray, not segmentation"}
	var f:=FileAccess.open(output.path_join("opening-fauna-source-route.json"),FileAccess.WRITE);f.store_string(JSON.stringify(report))
	print("IRISH_OPENING_FAUNA_SOURCE_QA "+JSON.stringify(report));game.trace.close();quit(1 if failures>0 else 0)
