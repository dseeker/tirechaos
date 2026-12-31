extends SceneTree
## Actual live gameplay camera census and native capture; no actor/tire
## position, collision, scores, launch power or camera override during run.
var game:Node3D
var world:MountainWorld
var output:=""
var checks:=0
var failures:=0
var rows:Array=[]
var frames:Array=[]
var max_actor_pixels:Dictionary={}
var actual_tick:int=0
var capture_mode:="route"
var row_file:FileAccess
var frame_file:FileAccess
var current_meadow:IrishLivingMeadow
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vector(p:Vector3)->Array:return [p.x,p.y,p.z]
func actors(meadow:IrishLivingMeadow)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for animal:DescentTarget in world.wildlife:
		var dims:Vector3=DescentTarget.ANIMAL_SIZES[animal.kind-3]
		var center:Vector3=animal.to_global(animal.animal_proxy_center())
		result.append({"id":animal.target_id,"type":animal.display_name(),"group":"physical_ground","actor":animal,"center":center,"width":maxf(dims.x,dims.z),"height":dims.y,"skeleton":is_instance_valid(animal.animal_skeleton)})
	for bird:LivingBird in world.birds:
		result.append({"id":bird.bird_id,"type":"physical bird","group":"physical_bird","actor":bird,"center":bird.global_position,"width":bird.wing_span,"height":bird.wing_span*.5,"skeleton":is_instance_valid(bird.bird_skeleton)})
	for bird:LivingBird in meadow.birds:
		result.append({"id":bird.bird_id,"type":"scenic corvid","group":"scenic_bird","actor":bird,"center":bird.global_position,"width":bird.wing_span,"height":bird.wing_span*.5,"skeleton":is_instance_valid(bird.bird_skeleton)})
	for data in meadow.live.values():
		for bug:IrishMeadowButterfly in data.insects:
			result.append({"id":String(bug.name)+":"+str(bug.anchor),"type":"pollinator","group":"scenic_butterfly","actor":bug,"center":bug.global_position,"width":.054 if bug.species==0 else .047,"height":.031,"skeleton":false})
	return result
func project_actor(a:Dictionary,cam:Camera3D)->Dictionary:
	var actor:Node3D=a.actor;var c:Vector3=a.center
	if not actor.is_visible_in_tree() or not cam.is_position_in_frustum(c):return {}
	var screen:=cam.unproject_position(c);var viewport_size:=cam.get_viewport().get_visible_rect().size;var basis:=cam.global_basis;var w:float=a.width;var h:float=a.height
	var span_x:=cam.unproject_position(c+basis.x*w*.5).distance_to(cam.unproject_position(c-basis.x*w*.5))
	var span_y:=cam.unproject_position(c+basis.y*h*.5).distance_to(cam.unproject_position(c-basis.y*h*.5))
	var excluded:Array[RID]=[game.tire.get_rid()]
	if actor is CollisionObject3D:excluded.append(actor.get_rid())
	var q:=PhysicsRayQueryParameters3D.create(cam.global_position,c,1,excluded)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	var unobstructed:=hit.is_empty() or Vector3(hit.position).distance_to(c)<.05
	if not unobstructed:return {}
	# Screen-space proxy spans are deliberately labelled estimates of the
	# physical source dimensions, not segmentation or pixel-level detection.
	var row:Dictionary={"id":a.id,"type":a.type,"group":a.group,"world_position":vector(c),"screen_center":[screen.x,screen.y],"actual_viewport_size":[viewport_size.x,viewport_size.y],"projected_width_fraction":span_x/maxf(viewport_size.x,1.0),"projected_width_px":span_x,"projected_height_px":span_y,"distance_m":cam.global_position.distance_to(c),"skeleton":a.skeleton,"terrain_ray_clear":true}
	return row
func sample(meadow:IrishLivingMeadow)->Dictionary:
	var cam:=root.get_camera_3d();var visible:Array=[]
	if is_instance_valid(cam):
		for a in actors(meadow):
			var p:=project_actor(a,cam)
			if p.is_empty():continue
			visible.append(p)
			var prior:Dictionary=max_actor_pixels.get(p.id,{})
			if prior.is_empty() or float(p.projected_width_px)>float(prior.projected_width_px):max_actor_pixels[p.id]=p.duplicate();max_actor_pixels[p.id]["actual_tick"]=actual_tick
	return {"actual_tick":actual_tick,"wall_tick_s":float(actual_tick)/float(Engine.physics_ticks_per_second),"game_s":game.time,"state":game.state,"actual_tire":vector(game.tire.global_position),"velocity":vector(game.tire.linear_velocity),"score":game.stage_score,"camera":str(cam.get_path()) if is_instance_valid(cam) else "","camera_position":vector(cam.global_position) if is_instance_valid(cam) else [],"camera_fov":cam.fov if is_instance_valid(cam) else 0.,"visible_actor_source_proxies":visible}
func frame(name:String,row:Dictionary)->void:
	if capture_mode=="observer":return
	RenderingServer.render_loop_enabled=true
	await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output.path_join(name+".png")
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	var receipt:Dictionary={"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","native_render_tick":Engine.get_physics_frames(),"prior_sample":row,"after_render_actual_sample":sample(current_meadow)}
	frames.append(receipt);frame_file.store_line(JSON.stringify(receipt));frame_file.flush()
	RenderingServer.render_loop_enabled=false
func physical_ids(meadow:IrishLivingMeadow)->Dictionary:
	var g:=PackedStringArray();var b:=PackedStringArray()
	for animal:DescentTarget in world.wildlife:g.append(animal.target_id)
	for bird:LivingBird in world.birds:b.append(bird.bird_id)
	g.sort();b.sort()
	return {"ground":Array(g),"bird":Array(b),"scenic_corvids":meadow.birds.size()}
func run()->void:
	output=arg("--fauna-route-dir");capture_mode=arg("--fauna-mode")
	if capture_mode.is_empty():capture_mode="route"
	var observer:=capture_mode=="observer"
	ck(not output.is_empty() and ((DisplayServer.get_name()=="headless") if observer else (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus")),"actual headless observer or native Forward+ witness, explicitly separated")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	row_file=FileAccess.open(output.path_join("actual-route-incremental.jsonl"),FileAccess.WRITE);frame_file=FileAccess.open(output.path_join("actual-frame-incremental.jsonl"),FileAccess.WRITE)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;current_meadow=meadow
	var physical:=physical_ids(meadow)
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and meadow.richer_fauna,"actual ordinary V6 READY and genuine source fauna enabled")
	var start:Vector3=game.tire.global_position;var launch_speed:float=game.speed;var launch_aim:float=game.aim
	if capture_mode=="inspection":
		# Separate explicitly camera-only illustration from the actual route.
		# Existing actors are selected from actual source nearest to launch;
		# no actor transform is modified. Native source photos only.
		game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		var pool:=actors(meadow);pool.sort_custom(func(a,b):return Vector3(a.center).distance_squared_to(start)<Vector3(b.center).distance_squared_to(start))
		for group:String in ["physical_ground","physical_bird","scenic_bird","scenic_butterfly"]:
			var selected:Dictionary={}
			for a in pool:
				if a.group==group:selected=a;break
			if selected.is_empty():ck(false,"actual existing source "+group);continue
			var center:Vector3=selected.center;var direction:=Vector3(1,.16,.53).normalized()
			for scale:float in [1.0,2.4]:
				var distance:=maxf(.32,float(selected.width)*4.0*scale);cam.global_position=center+direction*distance;cam.near=.025;cam.fov=52.;cam.look_at(center)
				var p:=project_actor(selected,cam);ck(not p.is_empty(),"actual camera-only source "+group+" "+str(scale))
				await frame("inspection-"+group+"-"+str(scale),p)
		ck(game.tire.global_position==start and game.stage_score==0 and game.career_hits.hits.is_empty(),"separate source camera-only views did not change gameplay")
	else:
		await frame("00-natural-ready",sample(meadow))
		# Public normal action, no aim/power changes, no physical intervention.
		var press:=InputEventKey.new();press.keycode=KEY_SPACE;press.pressed=true;Input.parse_input_event(press)
		await process_frame
		var release:=InputEventKey.new();release.keycode=KEY_SPACE;release.pressed=false;Input.parse_input_event(release)
		for i in 8:
			if game.state=="RUNNING":break
			await physics_frame
		ck(game.state=="RUNNING" and not game.tire.freeze and game.aim==launch_aim and game.speed==launch_speed,"actual normal Space launch from untouched source aim/power")
		var began:=Engine.get_physics_frames();var last_sample:=-1;var next_capture:=0;var capture_ticks:=[0,180,360,600,960,1200];var witnessed:Dictionary={};var thresholds:Dictionary={"physical_ground":45.0,"physical_bird":24.0,"scenic_bird":24.0,"scenic_butterfly":10.0}
		while actual_tick<=1200:
			actual_tick=Engine.get_physics_frames()-began
			if actual_tick-last_sample>=12 or last_sample<0:
				var row:=sample(meadow);rows.append(row);last_sample=actual_tick;row_file.store_line(JSON.stringify(row));row_file.flush()
				for a:Dictionary in row.visible_actor_source_proxies:
					var group:String=a.group
					if not observer and not witnessed.has(group) and float(a.projected_width_px)>=float(thresholds[group]):
						witnessed[group]=a.id
						await frame("natural-source-"+group+"-"+str(actual_tick),row)
						break
			if not observer and next_capture<capture_ticks.size() and actual_tick>=capture_ticks[next_capture]:
				await frame("route-%02d-%04d"%[next_capture,actual_tick],sample(meadow));next_capture+=1
			if game.state!="RUNNING" or actual_tick>=1200:break
			await physics_frame
		ck(rows.size()>=2 and game.tire.global_position.distance_to(start)>1.0,"actual natural gameplay motion observed")
		ck(actual_tick>=1200,"actual complete 10 seconds at real 120Hz solver, no synthesized remainder")
	var result:Dictionary={"mode":capture_mode,"actual_display":DisplayServer.get_name(),"physics_hz":Engine.physics_ticks_per_second,"source_sha":arg("--source-sha"),"physical_source_before":physical,"physical_source_after":physical_ids(meadow),"source_route_start":vector(start),"launch_speed":launch_speed,"launch_aim":launch_aim,"actual_ticks":actual_tick,"rows":rows,"frames":frames,"max_actor_projected_source_px":max_actor_pixels,"checks":checks,"failures":failures,"projection_limitation":"source dimension proxy and physics ray visibility, not segmentation; actual native frames accompany"}
	var f:=FileAccess.open(output.path_join("actual-fauna-route.json"),FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
	print("IRISH_FAUNA_ROUTE ",checks-failures,"/",checks," actual projected source actor IDs ",max_actor_pixels.size())
	row_file.close();frame_file.close();game.trace.close();quit(1 if failures>0 else 0)
