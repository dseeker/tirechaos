extends SceneTree
## Matched actual whole-map geographic and directional rock wall material
## views. No change to measured gameplay geometry or tire location.
var g:Node3D
var cam:Camera3D
var output:String
var initial_camera:Transform3D
var initial_fov:float
var selected_views:Array[String]=[]
var saved:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->void:
	if not selected_views.is_empty() and not name.substr(0,2) in selected_views:return
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	if h!=null and is_instance_valid(h.dense_forest):
		h.dense_forest.sync_view(eye,g.tire.global_position,true)
		print("SCHLERN MATCHED DENSE FOREST render site=",name," snapshot=",JSON.stringify(h.dense_forest.snapshot()))
	# Each pair is captured consecutively against one fixed camera/geometry
	# snapshot, so early matched pairs are durable even if capture stops.
	var modes: Array=["baseline","material"] if "--paired-in-one" in OS.get_cmdline_user_args() else ["material"]
	for mode in modes:
		var here:=output.path_join(mode);DirAccess.make_dir_recursive_absolute(here)
		set_optional_material(mode=="material")
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image();var status:=image.save_png(here.path_join(name+".png"))
		saved+=int(status==OK);failed+=int(status!=OK)
		print("SCHLERN MATERIAL NATIVE ",mode," ",name," save=",status," renderer=",RenderingServer.get_current_rendering_method()," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov)
		RenderingServer.render_loop_enabled=false
func inspect(p:DolomiteSurveyTerrain,q:Vector2,l:Vector2,height:float,name:String)->void:
	var eye:=Vector3(q.x,p.height(q.x,q.y)+height,q.y)
	var look:=Vector3(l.x,p.height(l.x,l.y)+.4,l.y)
	g.world.sync_region(eye,Vector3.ZERO)
	if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	await snap(name,eye,look,63.0)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-view="):selected_views.append(a.trim_prefix("--capture-view="))
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(5)
	var p:=g.world.regional_profile as DolomiteSurveyTerrain
	if p==null:quit(4);return
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	initial_camera=cam.global_transform;initial_fov=cam.fov
	await capture_set(p)
	var expected:=(8 if selected_views.is_empty() else selected_views.size())*(2 if "--paired-in-one" in OS.get_cmdline_user_args() else 1)
	print("SCHLERN MATCHED FRAME COUNTS saved=",saved," expected=",expected," errors=",failed)
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit(int(saved!=expected or failed>0))

func set_optional_material(enabled:bool)->void:
	var seen:Dictionary={}
	var all:Array[Material]=[g.world.ground_material]
	for mesh in g.world.find_children("*","MeshInstance3D",true,false):
		if mesh.material_override is ShaderMaterial and mesh.material_override.shader.resource_path.ends_with("dolomite_survey_directional_wall.gdshader"):all.append(mesh.material_override)
	for mat in all:
		if seen.has(mat):continue
		seen[mat]=true
		mat.set_shader_parameter("survey_whole_ortho",enabled);mat.set_shader_parameter("survey_directional_strata",enabled)
	print("SCHLERN MATCHED ACTUAL MATERIAL toggled whole-map/directional wall on=",enabled," unique actual terrain materials=",seen.size())
func capture_set(p:DolomiteSurveyTerrain)->void:
	# Return the same actual physical stream to crown before both camera
	# sequences; only camera inspection coordinates, not tire motion.
	cam.global_transform=initial_camera;cam.fov=initial_fov
	g.world.sync_region(g.tire.global_position,Vector3.ZERO)
	if is_instance_valid(g.world.regional_upland_landscape):g.world.regional_upland_landscape.sync(g.tire.global_position,Vector3.ZERO,true)
	for i in 16:await process_frame
	var eye:=Vector3(3039.0,p.height(3039,-3422)+5.0,-3422.0)
	await snap("01-seiser-alm-approx-external",eye,Vector3(-110,1340,-720),20.0)
	var tire:Vector3=g.tire.global_position;var nd:=maxf(2.4,float(g.effective_spec().radius)*3.1)
	eye=tire+Vector3(-nd*.72,nd*.42,nd*.75);eye.y=maxf(eye.y,p.height(eye.x,eye.z)+.68)
	await snap("02-petz-native-20cm-tire",eye,tire+Vector3(nd*.36,0,0),63.0)
	await inspect(p,Vector2(-25,22),Vector2(-11,11),2.6,"03-petz-native-ground-oblique")
	# Actual mapped northern tower crown. Camera only, no claim safe run.
	await inspect(p,Vector2(-327,-1480),Vector2(-312,-1460),4.3,"04-santner-native-crown")
	# Actual escarpment from independently selected eastern source area.
	eye=Vector3(1000,p.height(1000,-1900)+40,-1900)
	await snap("05-east-escarpment-no-patch",eye,Vector3(-327,1250,-1480),43.0)
	# Independent playable map sectors outside both native20cm source patches.
	await inspect(p,Vector2(700,400),Vector2(713,419),3.7,"06-southeast-no-patch")
	await inspect(p,Vector2(1300,-950),Vector2(1328,-924),4.5,"07-east-valley-no-patch")
	await inspect(p,Vector2(-1800,850),Vector2(-1776,865),5.0,"08-southwest-no-patch")
