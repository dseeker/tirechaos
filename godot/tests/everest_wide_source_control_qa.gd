extends SceneTree
## Separate explicitly staged real source-control pose, not original target
## shot or natural player footage. Existing automatic VISTA camera owns eye
## and gaze; no camera/terrain/score/body manipulation after staged release.
const Progress=preload("res://scripts/career_progress.gd")
const MaterialReview=preload("res://scripts/everest/everest_dated_snow_material.gd")
const MatchedArt=preload("res://tests/everest_art_matched_native_witness.gd")
var g:Node3D
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	Engine.time_scale=1.
	quit(code)
func run()->void:
	if DisplayServer.get_name()!="headless":finish(2);return
	root.size=Vector2i(1280,720)
	var pack:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(MaterialReview.DIR):pack=arg.trim_prefix(MaterialReview.DIR)
	var path:=pack.path_join("everest-april2024-qualified-snow-class-prior.png")
	var mask:=Image.new()
	if FileAccess.get_sha256(path)!=MaterialReview.MASK_SHA or mask.load(path)!=OK:finish(2);return
	g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g);await ticks(3)
	var profile:=Progress.new();profile.clean_stars=[3,3,3,3,3,3];profile.clean_scores=[2000,3000,3500,4000,4500,5000];profile.mastery_stars=[3,3,3,3,3,3];profile.selected_tire="monster_truck"
	profile.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};profile.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	g.use_profile(profile,Progress.Mode.MASTERY,true);await ticks(5)
	if not (g.state=="READY" and g.career.read_only and g.world.is_true_scale_everest() and g.world.survey_relief_visual and g.world.get_meta("dated_snow_material_active",false) and g.world.visual_material.shader.resource_path==MaterialReview.CANDIDATE and root.size==Vector2i(1280,720) and g.launch(8.,180.) and g.stage_score==0 and g.hit_ids.is_empty()):finish(3);return
	# Existing actual qualified positive/negative source boundary near x-500,z-300.
	# Deliberate one-time airborne control release over measured terrain:
	# true gravity, no fake landscape, no target-hit or score claim.
	var h:float=g.world.height(-500.,-300.)
	var start:=Vector3(-500.,h+35.,-300.)
	var v:=Vector3(0.,-18.,18.)
	g.tire.freeze=true;g.tire.global_position=start;g.last_position=start
	g.world.request_chunks(start,v);g.targets.sync(start)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(start.x,h+80.,start.z),Vector3(start.x,h-80.,start.z),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider.is_in_group("everest_snow_surface") or absf(hit.position.y-h)>.05:finish(3);return
	g.director.start_measurement(g.tire);g.director.manual_view=0;g.director.formation_enabled=false;g.director.initialized=false
	g.tire.freeze=false;g.tire.linear_velocity=v;g.tire.angular_velocity=Vector3(6.,0.,0.)
	g.cinematic_clock_usec=Time.get_ticks_usec()
	var samples:Array[Dictionary]=[]
	var accepted:=false
	for i in 180:
		await physics_frame
		if g.state!="RUNNING":break
		if g.director.view!=EverestScaleDirector.View.VISTA or i%12!=0:continue
		var roi:=MatchedArt.new()._source_roi(g,g.director,mask)
		var row:Dictionary={"tick":i,"view":g.director.view,"manual":g.director.manual_view,"camera":LabTrace.vec(g.director.global_position),"camera_transform":str(g.director.global_transform),"fov":g.director.fov,"tire":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"score":g.stage_score,"actual_clearance_m":g.tire.global_position.y-g.world.height(g.tire.global_position.x,g.tire.global_position.z)-g.radius,"positive_count":roi.positive.size(),"negative_count":roi.negative.size(),"hard_source_roi":roi,"mask_sha256":MaterialReview.MASK_SHA,"headless_geometry_only":true}
		samples.append(row)
		print("ACTUAL_WIDE_SOURCE_COUNTS ",i," positive=",roi.positive.size()," negative=",roi.negative.size()," view=",g.director.view," camera=",g.director.global_position)
		if roi.positive.size()>=4 and roi.negative.size()>=4:
			accepted=true;break
	print("ACTUAL_WIDE_SOURCE_CONTROL ",JSON.stringify({"accepted":accepted,"start":LabTrace.vec(start),"velocity":LabTrace.vec(v),"actual_dem_ray":true,"staged_control":true,"not_raster":true,"samples":samples}))
	finish(0 if accepted else 1)
