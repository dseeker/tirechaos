extends SceneTree
# Diagnostic visual comparison of different actual regional terrain profiles.
# No same-camera claim: geography and author routes have distinct elevations
# and radial destinations. Camera-only inspection; no tire pose, terrain,
# target or score injected.
var game:Node3D
var cam:Camera3D
var profile:DolomiteRadialTerrain
var output:=""
var surveyed:=false
var records:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame;await process_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func fail(reason:String)->void:
	printerr("DOLOMITE PROFILE CAPTURE FAILED ",reason);quit(1)
func snap(name:String,eye:Vector3,look:Vector3,fov:float)->bool:
	cam.global_position=eye;cam.look_at(look);cam.fov=fov
	if Rect2(profile.minimum,profile.dimensions()).has_point(Vector2(eye.x,eye.z)):
		game.world.sync_region(eye,Vector3.ZERO)
		var habitat:Variant=game.world.regional_upland_landscape
		if is_instance_valid(habitat):
			habitat.sync(eye,Vector3.ZERO,true)
			if habitat is DolomiteSurveyHabitat and is_instance_valid(habitat.dense_forest):
				habitat.dense_forest.sync_view(eye,game.tire.global_position,true)
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():return false
	var status:=image.save_png(output.path_join(name+".png"))
	RenderingServer.render_loop_enabled=false
	records.append({"name":name,"eye":LabTrace.vec(eye),"look":LabTrace.vec(look),"fov":fov,"pixels":[image.get_width(),image.get_height()],"actual_terrain_height_at_eye":profile.height(eye.x,eye.z),"save_status":status})
	print("DOLOMITE PROFILE FRAME ",JSON.stringify(records.back()))
	return status==OK
func inspect(name:String,e:Vector2,l:Vector2,h:float,look_height:float,fov:float)->bool:
	return await snap(name,Vector3(e.x,profile.height(e.x,e.y)+h,e.y),Vector3(l.x,profile.height(l.x,l.y)+look_height,l.y),fov)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a=="--dolomite-survey":surveyed=true
	if output.is_empty() or DisplayServer.get_name()=="headless":fail("requires native framebuffer");return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);await ticks(4)
	for i in 2:
		game.career.progress.clean_stars[i]=2
		game.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not game._career_set_stage(2,CareerProgress.Mode.CAREER):fail("actual career stage");return
	await ticks(5)
	profile=game.world.regional_profile as DolomiteRadialTerrain
	if profile==null or (surveyed and not profile is DolomiteSurveyTerrain) or (not surveyed and not profile is DolomiteStrataTerrain):fail("incorrect runtime profile");return
	var habitat:Variant=game.world.regional_upland_landscape
	var stream:RegionalTerrainStream=game.world.regional_stream
	var source:Dictionary={}
	if surveyed:
		source=(profile as DolomiteSurveyTerrain).survey_snapshot()
		var state:Dictionary=stream.snapshot()
		if not habitat is DolomiteSurveyHabitat or not is_instance_valid(habitat.mapped_plateau) or not is_instance_valid(habitat.dense_forest) or habitat.mapped_plateau.buildings.size()!=55 or int(state.survey_adaptive_tiles)!=1024 or int(state.geographic_horizon.get("mesh_count",0))!=32:
			fail("requested native geographical source layers not loaded "+JSON.stringify(state));return
	cam=game.camera
	var tire_pose:Transform3D=game.tire.global_transform
	var ready:Transform3D=cam.global_transform
	var ready_fov:=cam.fov
	game.set_process(false);game.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false)
	cam.attributes=null # diagnostic native compatibility only
	cam.make_current();hide_canvas(root)
	if not await snap("01-actual-ready",ready.origin,ready.origin-ready.basis.z*10.,ready_fov):fail("actual ready");return
	var tire:Vector3=tire_pose.origin
	var wide_e:=tire+Vector3(-26.4,24.,12.)
	wide_e.y=maxf(wide_e.y,profile.height(wide_e.x,wide_e.z)+15.36)
	var wide_l:=tire+Vector3(230.4,0.,0.)
	wide_l.y=profile.height(wide_l.x,wide_l.z)+6.24
	if not await snap("02-start-wide",wide_e,wide_l,65.):fail("start wide");return
	var nd:=maxf(2.4,float(game.effective_spec().radius)*3.1)
	var close_e:=tire+Vector3(-nd*.72,nd*.42,nd*.75)
	close_e.y=maxf(close_e.y,profile.height(close_e.x,close_e.z)+.68)
	if not await snap("03-start-ground",close_e,tire+Vector3(nd*.36,0.,0.),63.):fail("start ground");return
	# Same relative radial distance/bearing semantics, not same actual
	# locations or elevation. Independent cardinal flank views.
	for row in [[0,.38,"04-north-upper"],[2,.72,"05-east-lower"],[4,.38,"06-south-upper"],[6,.72,"07-west-lower"]]:
		var bearing:float=float(row[0])*TAU/8.
		var fraction:float=float(row[1])
		var q:=profile.radial_site(bearing,profile.radius_at(bearing)*fraction)
		var direction:=Vector2(sin(bearing),-cos(bearing))
		var sideways:=Vector2(-direction.y,direction.x)
		if not await inspect(str(row[2]),q-direction*16.+sideways*9.,q+direction*70.,8.,3.,64.):fail(str(row[2]));return
	if surveyed:
		# Independent actual surveyed sites outside the normalized route
		# views. These are inspection viewpoints, not alleged playing routes.
		if not await inspect("08-santner-crown",Vector2(-327,-1480),Vector2(-312,-1460),4.3,.4,63.):fail("Santner");return
		var e:=Vector3(1000.,profile.height(1000.,-1900.)+40.,-1900.)
		if not await snap("09-east-measured-escarpment",e,Vector3(-327.,1250.,-1480.),43.):fail("east escarpment");return
		if not await inspect("10-southwest-forest-valley",Vector2(-1800,850),Vector2(-1776,865),5.,.4,63.):fail("southwest valley");return
		var xz:=Vector2(3039,-3422)
		if not await snap("11-seiser-alm-approx-view",Vector3(xz.x,profile.height(xz.x,xz.y)+5.,xz.y),Vector3(-110,1340,-720),20.):fail("Seiser");return
	var report:Dictionary={"actual_profile":"surveyed Schlern/Petz" if surveyed else "authored native v0.4 strata","geographic_coordinates_identical":false,"same_camera_pixel_claim":false,"source":source,"capture_only":true,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"software_device":RenderingServer.get_video_adapter_name(),"webgl_proof":false,"forward_plus_proof":false,"actual_tire":LabTrace.vec(tire),"tire_unchanged":game.tire.global_transform.is_equal_approx(tire_pose),"actual_frames":records,"terrain_stream":stream.snapshot(),"habitat":habitat.snapshot() if is_instance_valid(habitat) else {}}
	var file:=FileAccess.open(output.path_join("profile-metadata.json"),FileAccess.WRITE)
	if file==null:fail("metadata");return
	file.store_string(JSON.stringify(report,"  ")+"\n");file.close()
	print("DOLOMITE PROFILE EVIDENCE ",JSON.stringify(report))
	game.free();await process_frame;RenderingServer.render_loop_enabled=true
	quit(0 if report.tire_unchanged and records.size()==(11 if surveyed else 7) else 1)
