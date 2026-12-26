extends SceneTree
# Actual entrypoint, authoritative in-memory earned-history fixture (read-only),
# ordinary stage selection and launch/reset keys, true geographic scene handoff.
# No teleport, fabricated hit, score injection or artificial terminal event.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func key(scene:Node,code:Key)->void:
	var event:=InputEventKey.new();event.keycode=code;event.pressed=true
	scene._unhandled_input(event)
func flags()->void:
	var F:=WorldPreviewProfile.FLAG
	check(WorldPreviewProfile.selected(PackedStringArray()).is_empty(),"ordinary invocation adds no terrain flags")
	check(WorldPreviewProfile.selected(PackedStringArray(["--irish-scale"])).size()==1,"existing individual flag remains individual")
	check(WorldPreviewProfile.selected(PackedStringArray([F])).size()==WorldPreviewProfile.DEFAULTS.size(),"preview selects all vetted defaults")
	check(WorldPreviewProfile.active(PackedStringArray(),true) and WorldPreviewProfile.selected(PackedStringArray(),true).size()==WorldPreviewProfile.DEFAULTS.size(),"native export feature selects verified world tour without launch arguments")
	check(not WorldPreviewProfile.active(PackedStringArray([WorldPreviewProfile.BASELINE_FLAG]),true) and WorldPreviewProfile.selected(PackedStringArray([WorldPreviewProfile.BASELINE_FLAG]),true).is_empty(),"explicit baseline disables native-release defaults")
	check(WorldPreviewProfile.enabled("--irish-scale",PackedStringArray([WorldPreviewProfile.BASELINE_FLAG,"--irish-scale"]),true),"direct individual flag remains available in exported baseline")
	var voxel_smoke:=PackedStringArray([WorldPreviewProfile.BASELINE_FLAG,"--voxel-runtime-qa"])
	check(WorldPreviewProfile.compact_swiss_package_qa_requested(voxel_smoke,true,true),"explicit headless native package voxel smoke selects compact fixture")
	check(not WorldPreviewProfile.compact_swiss_package_qa_requested(voxel_smoke,false,true),"editor and Web cannot trigger packaged fixture")
	check(not WorldPreviewProfile.compact_swiss_package_qa_requested(voxel_smoke,true,false),"visible desktop cannot trigger packaged fixture")
	check(not WorldPreviewProfile.compact_swiss_package_qa_requested(PackedStringArray([WorldPreviewProfile.BASELINE_FLAG]),true,true) and not WorldPreviewProfile.compact_swiss_package_qa_requested(PackedStringArray(["--voxel-runtime-qa"]),true,true),"both explicit baseline and voxel QA flags required")
	check(WorldPreviewProfile.swiss_true_scale_route(false,false,true,PackedStringArray(),true,true) and WorldPreviewProfile.swiss_true_scale_route(false,false,true,PackedStringArray([WorldPreviewProfile.BASELINE_FLAG]),true,true),"ordinary eligible packaged Swiss remains true scale even explicit baseline")
	check(not WorldPreviewProfile.swiss_true_scale_route(false,false,true,voxel_smoke,true,true),"only eligible ordinary headless native package smoke takes compact Swiss path")
	check(WorldPreviewProfile.swiss_true_scale_route(true,false,true,voxel_smoke,true,true) and WorldPreviewProfile.swiss_true_scale_route(false,false,false,voxel_smoke,true,true),"exploration and non-career route remain geographically true scale")
	check(WorldPreviewProfile.swiss_true_scale_route(false,true,true,PackedStringArray([WorldPreviewProfile.FLAG]),true,true),"capture preview still opts into actual geographic Swiss")
	check(WorldPreviewProfile.swiss_true_scale_route(false,false,true,PackedStringArray([WorldPreviewProfile.BASELINE_FLAG,"--voxel-runtime-qa","--true-scale-swiss"]),true,true),"explicit geographic selection wins over package smoke request")
	check(not WorldPreviewProfile.enabled("--dolomite-strata",PackedStringArray([F,"--dolomite-radial"])),"explicit original radial selection wins")
	check(not WorldPreviewProfile.enabled("--caldera-eroded",PackedStringArray([F,"--caldera-radial"])),"explicit original Caldera radial selection wins")
	check(not WorldPreviewProfile.enabled("--caldera-eroded",PackedStringArray([F,"--regional-caldera"])),"explicit original Caldera regional selection wins")
	check(WorldPreviewProfile.enabled("--caldera-eroded",PackedStringArray(["--caldera-eroded","--caldera-radial"])),"historical explicit co-selection preserved")
	check(not WorldPreviewProfile.enabled("--irish-scale",PackedStringArray([F,"--no-irish-scale"])),"explicit opt-out per feature")
	check(not WorldPreviewProfile.enabled("--regional-landcover-art",PackedStringArray([F,"--regional-legacy-material"])),"legacy material baseline wins preset")
	check(not WorldPreviewProfile.enabled("--swiss-survey-detail",PackedStringArray([F,"--no-swiss-survey-detail"])),"Swiss source survey detail opt-out")
	check(WorldPreviewProfile.enabled("--swiss-surveyed-skyline",PackedStringArray([F])),"preview opts into independently vetted distant surveyed skyline")
	check(not WorldPreviewProfile.enabled("--swiss-surveyed-skyline",PackedStringArray([F,"--no-swiss-surveyed-skyline"])),"distant skyline opt-out without changing gameplay")
	check(WorldPreviewProfile.enabled("--swiss-exterior-dtm",PackedStringArray([F])),"preview opts into real exterior SwissALTI3D survey")
	check(not WorldPreviewProfile.enabled("--swiss-exterior-dtm",PackedStringArray([F,"--no-swiss-exterior-dtm"])),"explicit lower-resolution exterior fallback remains available")
	for f in ["--regional-dense-terrain","--swiss-terrain3d","--caldera-terrain3d","--outdoor-atmosphere-pilot","--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs","--dolomite-survey-fractures","--dolomite-survey-native-ortho","--dolomite-survey-forest-density","--caldera-lava-ropy","--caldera-lava-ropy-radiance","--caldera-lava-geometry","--capture-mode"]:
		check(not WorldPreviewProfile.enabled(f,PackedStringArray([F])),"no implicit "+f)
func ray_match(g:Node,p:Vector3,geo:bool)->bool:
	var w=g.world
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*30,p-Vector3.UP*60,1)
	var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return false
	var expected:float=w.height(p.x,p.z) if geo else w.regional_profile.collision_height(p.x,p.z)
	var delta:=absf(hit.position.y-expected)
	print("RAY stage=",g.scene_file_path," pos=",p," error_m=",delta)
	return delta<.04 and (hit.collider.is_in_group(EverestTerrain.COLLISION_GROUP) or hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP) if geo else hit.collider==w.surface)
func inspect_regional(g:Node,i:int)->void:
	var w:MountainWorld=g.world
	var p:RegionalTerrainScale=w.regional_profile
	check(p!=null,"stage %d live regional world"%i)
	if p==null:return
	check((p is IrishRegionalTerrain if i==0 else p.get_script().resource_path.ends_with("regional_terrain_scale.gd") if i==1 else p is DolomiteStrataTerrain if i==2 else p is CalderaErodedRegion),"stage %d selected real terrain variant"%i)
	check(g.camera.current and g.camera.far>1000.0,"stage %d real camera far %.1fm"%[i,g.camera.far])
	if i<2:
		check(w.ground_material.shader.resource_path.contains("regional_landcover") and w.regional_landcover_art.image!=null and w.regional_upland_landscape!=null,"stage %d real habitat and PBR landcover binding"%i)
		check(w.regional_upland_landscape.ground_ecology!=null and w.regional_upland_landscape.ground_ecology.models.size()==10,"stage %d actual botanical ground scene enabled"%i)
		var count:=0
		for plan in w.regional_upland_landscape.plans:
			if plan.kind=="grove woodland":count+=1
		check(count==(100 if i==0 else 156),"stage %d actual deterministic additional physical grove plans"%i)
		if i==1:check(w.regional_landcover_art.light_normal_image!=null,"Highland continuous normal image")
	elif i==2:
		check(w.regional_upland_landscape!=null and w.ground_material.shader.resource_path.contains("dolomite"),"Dolomite actual strata material and alpine field")
	else:
		check(CalderaLithofacies.active(p) and CalderaExpeditionTargets.enabled(w) and w.caldera_expedition_sites.size()>0,"eroded Caldera actual lithofacies and expedition layout")
		check(CalderaLavaArt.active(p) and CalderaLavaArt.refined(p) and w.ground_material.get_shader_parameter("caldera_lava_refined")==true and w.caldera_vfx.coherent_lava,"Caldera actual opted-in refined lava material and cosmetic VFX")
	check(p.radial_launch==(i>=2),"stage %d existing radial rules selected"%i)
	check(g.tire.freeze and g.state=="READY","stage %d frozen ready tire"%i)
	# Exact physical samples in already-resident launch tile.
	var point:Vector3=g.tire.position
	for d in [Vector3.ZERO,Vector3(2.31,0,1.37),Vector3(-1.77,0,-2.14)]:
		check(ray_match(g,point+d,false),"stage %d actual Jolt / triangle height"%i)
func launch_sample(g:Node,i:int,geo:bool)->void:
	var p:Vector3=g.tire.position
	if geo:
		check(g.launch(g.power,g.heading),"stage %d ordinary geographic launch handler accepts legal loadout"%i)
	else:
		key(g,KEY_SPACE)
		check(g.state=="RUNNING","stage %d ordinary SPACE launch"%i)
	check(not g.tire.freeze and g.tire.linear_velocity.length()>0.5,"stage %d actual solver tire released"%i)
	await frames(36)
	var d:float=g.tire.position.distance_to(p)
	check(d>.25 and g.tire.position.is_finite(),"stage %d real unsteered movement %.3fm"%[i,d])
	check(g.career.attempt_serial>=0,"stage %d actual career attempt recorded"%i)
	print("STAGE_SAMPLE stage=",i," position=",g.tire.position," velocity=",g.tire.linear_velocity," moved_m=",d)
func run()->void:
	flags()
	var runtime:=CareerRuntime.new()
	runtime.read_only=true
	# Prior-earned eligibility fixture only, NOT an assertion of fresh clear.
	for i in range(5):
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="child_bike";runtime.selected_id="child_bike"
	var prior:=runtime.progress.clean_stars.duplicate()
	set_meta("everest_return_runtime",runtime);set_meta("everest_return_stage",0)
	change_scene_to_file("res://scenes/descent_next_gen.tscn")
	await scene_changed;await frames(4)
	var g=current_scene
	check(g.next_gen_career and g.career==runtime and g.biome==0,"actual project entrypoint preserves read-only eligible history")
	for i in range(4):
		if i>0:
			check(g._career_set_stage(i,CareerProgress.Mode.CAREER),"legal existing garage selects stage %d"%i)
			await frames(4)
		g.career_panel.hide()
		await inspect_regional(g,i)
		await launch_sample(g,i,false)
		# Normal R reset abandons, does not manufacture a terminal score.
		key(g,KEY_R);await frames(4)
		check(g.state=="READY" and runtime.attempt_serial==-1 and runtime.progress.clean_stars==prior,"normal R reset abandons stage %d without award"%i)
	check(g._career_set_stage(4,CareerProgress.Mode.CAREER),"existing garage enters Swiss")
	await scene_changed;await frames(4);g=current_scene
	check(g.scene_file_path.ends_with("swiss_nextgen_stage.tscn") and g.career==runtime and g.world.is_true_scale_swiss() and g.world.survey_detail_enabled and g.terrain3d_visual==null,"actual Swiss surveyed scene, same career, no optional plugin")
	check(g.world.survey_detail.active.size()>0 and g.landmarks.architecture.realist and g.director.current and g.director.far>1000.0,"Swiss live survey microtiles and actual director")
	for d in [Vector3.ZERO,Vector3(2.31,0,1.37),Vector3(-1.77,0,-2.14)]:
		check(ray_match(g,g.tire.position+d,true),"Swiss real Jolt survey support")
	await launch_sample(g,4,true)
	g.return_to_career();await scene_changed;await frames(4);g=current_scene
	check(g.scene_file_path.ends_with("descent_next_gen.tscn") and g.career_panel.visible and g.career==runtime and runtime.attempt_serial==-1 and runtime.progress.clean_stars==prior,"normal Swiss G return to actual visible garage, no award")
	check(g._career_set_stage(5,CareerProgress.Mode.CAREER),"existing garage enters Everest")
	await scene_changed;await frames(4);g=current_scene
	check(g.scene_file_path.ends_with("everest_nextgen_stage.tscn") and g.career==runtime and g.world.is_true_scale_everest() and g.director.current and g.director.far>1000.0,"actual Everest DEM scene/director, same runtime")
	for d in [Vector3.ZERO,Vector3(2.31,0,1.37),Vector3(-1.77,0,-2.14)]:
		check(ray_match(g,g.tire.position+d,true),"Everest real Jolt survey support")
	await launch_sample(g,5,true)
	g.return_to_career();await scene_changed;await frames(4);g=current_scene
	check(g.scene_file_path.ends_with("descent_next_gen.tscn") and g.career_panel.visible and g.career==runtime and runtime.attempt_serial==-1 and runtime.progress.clean_stars==prior,"normal Everest G return to actual visible garage, no award")
	check(g._career_set_stage(0,CareerProgress.Mode.CAREER),"garage remains usable after Everest return")
	await frames(4)
	check(g.biome==0 and g.career==runtime and runtime.progress.clean_stars==prior,"normal stage choice returns to actual Ireland with no award")
	g.career_panel.hide()
	var nav:=root.get_node_or_null("ModeNavigation")
	check(nav!=null,"persistent Main Menu available after geographic garage return")
	if nav!=null:
		nav.open_modes()
		await process_frame
		check(nav.menu_open and paused and nav.hub.visible,"real mode hub opens and pauses after geographic return")
		nav.resume()
		await process_frame
		check(not nav.menu_open and not paused and current_scene==g and g.career==runtime,"real menu resume returns same Irish scene/runtime")
	print("WORLD PREVIEW QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
