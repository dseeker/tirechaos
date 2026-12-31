extends SceneTree
## Actual ordinary READY, fixed quality source turf, natural animated fauna.
## No tire pose, simulated physics, scripted contact or score injection.
var failures:=0
var checks:=0
var game:Node3D
var meadow:IrishLivingMeadow
var world:MountainWorld
var native_capture:=false
var output_path:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _node_row(n:Node3D)->Dictionary:
	var wing:Node3D=n.wings[0] if not n.wings.is_empty() else null
	var p:=n.global_position
	return {"id":n.get_instance_id(),"position":[p.x,p.y,p.z],"wing":wing.rotation.z if wing!=null else 0.0}
func _actors()->Dictionary:
	var butterflies:Array=[]
	for n in meadow.find_children("*","Node3D",true,false):
		if n is IrishMeadowButterfly:butterflies.append(_node_row(n))
	var birds:Array=[]
	for n in meadow.birds:birds.append(_node_row(n))
	return {"butterflies":butterflies,"birds":birds}
func _motion(a:Array,b:Array)->Dictionary:
	var by_id:Dictionary={}
	for p in a:by_id[p.id]=p
	var count:=0;var movement:=0.0;var flap:=0.0
	for p in b:
		if not by_id.has(p.id):continue
		var old:Dictionary=by_id[p.id]
		var x:=Vector3(float(p.position[0]),float(p.position[1]),float(p.position[2]))
		var y:=Vector3(float(old.position[0]),float(old.position[1]),float(old.position[2]))
		movement=maxf(movement,x.distance_to(y));flap=maxf(flap,absf(float(p.wing)-float(old.wing)));count+=1
	return {"same_nodes":count,"max_movement_m":movement,"max_wing_delta":flap}
func _png(name:String)->void:
	if not native_capture:return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image!=null and not image.is_empty():ck(image.save_png(output_path+"/"+name+".png")==OK,"actual native "+name)
	else:ck(false,"actual native "+name)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	native_capture=DisplayServer.get_name()!="headless"
	for s in args:
		if s.begins_with("--capture-dir="):output_path=s.trim_prefix("--capture-dir=")
	if native_capture:ck(not output_path.is_empty() and DirAccess.make_dir_recursive_absolute(output_path)==OK,"isolated native capture directory")
	var load_start:=Time.get_ticks_msec()
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	var ready_ms:=Time.get_ticks_msec()-load_start
	world=game.world;meadow=world.regional_upland_landscape.living_meadow
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.career.selected_id=="child_bike" and game.stage_score==0,"actual ordinary child tire READY")
	ck(is_instance_valid(meadow),"actual Living Meadow exists")
	if failures>0:quit(1);return
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_renderer")
	var adapter:=meadow.grass_renderer
	var ecology:=world.regional_upland_landscape.ground_ecology
	ck(is_instance_valid(ecology),"actual old regional vegetation exists")
	ck(expected==is_instance_valid(adapter),"only effective explicit renderer owns replacement")
	var physical_units:bool=ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/use_physical_light_units")
	var renderer:=RenderingServer.get_current_rendering_method()
	ck(physical_units==(renderer=="forward_plus"),"actual matching renderer photometric project profile")
	var sunlight:=world.find_children("*","DirectionalLight3D",true,false)[0] as DirectionalLight3D
	var environment:=world.find_children("*","WorldEnvironment",true,false)[0] as WorldEnvironment
	var light_profile:={"physical_units":physical_units,"sun_light_energy":sunlight.light_energy,"sun_intensity_lux":sunlight.light_intensity_lux,"sun_color":str(sunlight.light_color),"background_intensity":environment.environment.background_intensity,"ambient_energy":environment.environment.ambient_light_energy,"exposure":environment.environment.tonemap_exposure,"camera_attributes":environment.camera_attributes!=null}
	if native_capture:ck((environment.camera_attributes!=null)==physical_units,"actual matching native renderer exposure profile")
	var before_tire:Vector3=game.tire.global_position
	var before_bodies:=world.find_children("*","CollisionObject3D",true,false).size()
	var eligible:=0;var other:=0
	for m in ecology.mats:
		if bool(m.get_shader_parameter("replacement_eligible")):eligible+=1
		else:other+=1
		var actual_active:Variant=m.get_shader_parameter("replacement_active")
		if actual_active==null:ck(not expected and m.shader.code.contains("uniform bool replacement_active=false;"),"unset exact shader-declared default OFF")
		else:ck(actual_active is bool and actual_active==expected,"old source material activation exact")
		if expected:ck(m.get_shader_parameter("replacement_mask")==adapter.grass.mask,"same actual nearest density texture")
	ck(eligible>0 and other>0,"old grass/turf classified separate from other actual source plants")
	if expected:
		var snap:=adapter.snapshot()
		ck(snap.source_ok and snap.fixed_density_near==240.0 and snap.fixed_radius_m==28.0 and snap.actual_height_sample_error_m<.002,"fixed actual source physical terrain profile")
		ck(adapter.find_children("*","CollisionObject3D",true,false).is_empty(),"renderer zero physical bodies")
		var overlap:=0;var retained:=0;var other_plants:=0
		for cell in meadow.live.values():
			for row in cell.records:
				if int(meadow.models[row.id].role)!=0:other_plants+=1
				elif adapter.covers(row.p):overlap+=1
				else:retained+=1
		ck(overlap==0 and other_plants>0,"only qualifying short source turf replaced; other plants retained")
		print("SOURCE_TURF_COUNTS "+JSON.stringify({"overlap":overlap,"retained":retained,"other_plants":other_plants}))
		ck(adapter.real_stamp_groups==0,"stationary READY no invented source tread")
	var a:=_actors()
	var frame_us:Array[int]=[]
	var drawn_objects:Array[int]=[]
	var drawn_primitives:Array[int]=[]
	var draw_calls:Array[int]=[]
	ck(a.butterflies.size()>0 and a.birds.size()>0 and world.wildlife.size()>0 and world.birds.size()>0,"actual animated fauna alongside original physical wildlife")
	if native_capture:await _png("ready")
	for i in 90:
		var ts:=Time.get_ticks_usec()
		await physics_frame
		frame_us.append(Time.get_ticks_usec()-ts)
		if native_capture:
			drawn_objects.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
			drawn_primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			draw_calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var b:=_actors()
	var butterfly:=_motion(a.butterflies,b.butterflies)
	var birds:=_motion(a.birds,b.birds)
	ck(butterfly.same_nodes>0 and butterfly.max_movement_m>.02 and butterfly.max_wing_delta>.05,"actual same butterfly naturally moved and flapped")
	ck(birds.same_nodes>0 and birds.max_movement_m>.1,"actual same source corvid naturally moved")
	ck(world.find_children("*","CollisionObject3D",true,false).size()==before_bodies and game.tire.global_position==before_tire and game.stage_score==0 and game.state=="READY","actual animation no score or tire state mutation")
	if native_capture:await _png("ready-after-natural-motion")
	var start_position:Vector3=game.tire.global_position
	var launch:=InputEventKey.new();launch.pressed=true;launch.keycode=KEY_SPACE
	game._unhandled_input(launch)
	ck(game.state=="RUNNING","actual ordinary Space launch")
	var motion_us:Array[int]=[];var motion_draws:Array[int]=[];var motion_primitives:Array[int]=[]
	for i in 240:
		var t:=Time.get_ticks_usec()
		await physics_frame
		motion_us.append(Time.get_ticks_usec()-t)
		if native_capture:
			motion_draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			motion_primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	ck(game.tire.global_position.distance_to(start_position)>1.0 and game.state=="RUNNING","actual moving tire without injected state")
	if expected:
		ck(adapter.real_support_frames>0 and adapter.real_stamp_groups>0,"actual source solver tread during ordinary moving run")
	if native_capture:await _png("actual-moving-tire")
	var snap:Dictionary=meadow.snapshot()
	print("IRISH_OPENGRASS_INTEGRATION "+JSON.stringify({"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"flag":expected,"light_profile":light_profile,"actual_ready_wall_ms":ready_ms,"physics_await_us":frame_us,"actual_render_objects":drawn_objects,"actual_render_primitives":drawn_primitives,"actual_draw_calls":draw_calls,"actual_moving_await_us":motion_us,"actual_moving_draw_calls":motion_draws,"actual_moving_primitives":motion_primitives,"actual_world_body_count":before_bodies,"actual_meadow":snap,"butterfly_motion":butterfly,"scenic_bird_motion":birds,"eligible_old_materials":eligible,"other_old_materials":other,"checks":checks,"failures":failures,"native_capture":native_capture}))
	game.trace.close();quit(1 if failures>0 else 0)

