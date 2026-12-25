extends SceneTree
## Actual game fixed camera comparisons of mapped plateau visual layer.
## Original measured terrain + existing gameplay/forest identical in both
## frames; only mapped layer visibility toggled, no tire pose injection.
var g:Node3D
var cam:Camera3D
var s:DolomiteMappedPlateau
var output:=""
var count:=0
var errors:=0
var only_pair:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func pose(p:DolomiteSurveyTerrain,eye_xz:Vector2,look:Vector3,fov:float,name:String,offset:=1.75)->void:
	var eye:=Vector3(eye_xz.x,p.height(eye_xz.x,eye_xz.y)+offset,eye_xz.y)
	g.world.sync_region(eye,Vector3.ZERO);g.world.regional_upland_landscape.sync(eye,Vector3.ZERO,true)
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat
	if is_instance_valid(h.dense_forest):h.dense_forest.sync_view(eye,g.tire.global_position,true)
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	for mode in ["baseline","mapped"]:
		s.visible=mode=="mapped"
		if is_instance_valid(s.trails):
			var attr:=s.trails.get_node_or_null("MappedTrailsAttribution") as CanvasLayer
			if attr!=null:attr.visible=mode=="mapped"
		RenderingServer.render_loop_enabled=true
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		var here:=output.path_join(mode);DirAccess.make_dir_recursive_absolute(here)
		var status:=root.get_texture().get_image().save_png(here.path_join(name+".png"));count+=int(status==OK);errors+=int(status!=OK)
		print("SCHLERN MAPPED NATIVE ",mode," ",name," status=",status," eye=",LabTrace.vec(eye)," look=",LabTrace.vec(look)," fov=",fov," path_data_attribution=",mode=="mapped")
		RenderingServer.render_loop_enabled=false
	s.visible=true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-pair="):only_pair=int(a.trim_prefix("--capture-pair="))
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(5)
	var h:=g.world.regional_upland_landscape as DolomiteSurveyHabitat;var p:=g.world.regional_profile as DolomiteSurveyTerrain
	if p==null or h==null or h.mapped_plateau==null:quit(4);return
	s=h.mapped_plateau
	if not s.buildings.has(1015228):quit(5);return
	cam=g.camera;g.set_process(false);g.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current();hide_canvas(root)
	var main:StaticBody3D=s.buildings[1015228].body;var look:=main.position+Vector3(0,5,0)
	# Photo describes view from mount Petz; coordinates published refer to
	# depicted hut, NOT camera. Two actual independently mapped north
	# approach path points, plausible focal angle from 55mm APS-C source.
	if only_pair==0 or only_pair==1 or only_pair==5:await pose(p,Vector2(-106.8744,439.9714),look,18.0,"01-northwest-mapped-path-photo-approach")
	if only_pair==0 or only_pair==2:await pose(p,Vector2(122.1578,424.5685),look,19.5,"02-northeast-mapped-path-photo-approach")
	# Actual accessible separate path/plateau view for detailed stone and
	# window material, not stated exact historical camera location.
	if only_pair==0 or only_pair==3 or only_pair==5:await pose(p,Vector2(-51.5,488.0),look,53.0,"03-close-footprint-exterior")
	var tire:Vector3=g.tire.global_position
	if only_pair==0 or only_pair==4:await pose(p,Vector2(tire.x-2.5,tire.z+3.0),Vector3(tire.x,p.height(tire.x,tire.z)+.45,tire.z),63.0,"04-real-launch-ground")
	var expected:=4 if only_pair==5 else (2 if only_pair>=1 and only_pair<=4 else 8)
	print("SCHLERN MAPPED NATIVE FRAME COUNTS saved=",count," expected=",expected," errors=",errors," snapshot=",JSON.stringify(s.snapshot())," plateau_rock_plans=",h.plateau_rock_plans," cosmetic_gravel_clusters=",h.plateau_gravel_clusters)
	g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;await RenderingServer.frame_post_draw;quit(int(count!=expected or errors>0))
