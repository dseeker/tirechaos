extends SceneTree
# Actual normal public exploration placement and legal release, no
# mesh/collider/test-only trajectory writes. Normal per-tick stage streaming.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
var trace:Array[Dictionary]=[]
var max_photo_layers:=0
var photo_native_contact_ticks:=0
var photo_native_covered_ticks:=0
var out:=""
var captures:=0
var seam_seen:=false
var deployed_exposure:=false
# Test-only neutral 6/18/65% scene-linear Lambertian cards. No collision,
# no score, not present in the clean actual gameplay frames.
func _cards(game:Node3D)->Node3D:
	var rig:=Node3D.new();game.add_child(rig)
	var cam:Camera3D=game.director
	var f:=Vector2(-cam.global_basis.z.x,-cam.global_basis.z.z).normalized()
	var r:=Vector2(cam.global_basis.x.x,cam.global_basis.x.z).normalized()
	var cp:=Vector2(cam.global_position.x,cam.global_position.z)+f*2.35+r*.65
	for j in 3:
		var q:=cp+r*float(j-1)*.39
		var mesh:=PlaneMesh.new();mesh.size=Vector2(.34,.50)
		var mat:=ShaderMaterial.new();var sh:=Shader.new()
		sh.code="shader_type spatial;render_mode diffuse_lambert,specular_disabled,cull_disabled; uniform float rho; void fragment(){ALBEDO=vec3(rho);ROUGHNESS=1.;SPECULAR=0.;METALLIC=0.;}"
		mat.shader=sh;mat.set_shader_parameter("rho",[.06,.18,.65][j])
		var inst:=MeshInstance3D.new();inst.mesh=mesh;inst.material_override=mat
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.position=Vector3(q.x,game.world.height(q.x,q.y)+.27,q.y)
		inst.rotation.y=atan2(r.y,r.x)*-1.
		inst.set_meta("rho",[.06,.18,.65][j]);rig.add_child(inst)
	return rig
func _save_frame(game:Node3D,name:String,tick:int,card:Node3D=null)->void:
	var img:=root.get_texture().get_image()
	check(img.save_png(out.path_join(name+".png"))==OK,"actual native settled exposure capture "+name)
	var cam:Camera3D=game.director
	var cards:Array=[]
	if is_instance_valid(card) and card.visible:
		for c in card.get_children():
			var uv:=cam.unproject_position(c.global_position)
			var screen:=root.get_visible_rect().size
			var px:=uv/screen*Vector2(img.get_size())
			cards.append({"rho":c.get_meta("rho"),"pixel":[px.x,px.y],"world":str(c.global_position),"viewport":str(screen)})
			check(px.x>8 and px.y>8 and px.x<img.get_width()-8 and px.y<img.get_height()-8,"actual test neutral card visible "+str(c.get_meta("rho")))
	var a:CameraAttributesPhysical=game.director.attributes
	var viewport_rect:=root.get_visible_rect()
	var hudrect:Rect2=game.hud.panel.get_global_rect()
	var statusrect:Rect2=game.hud.status.get_global_rect()
	print("REGIONAL EXPOSURE FRAME ",JSON.stringify({"name":name,"tick":tick,"camera":str(cam.global_transform),"tire":str(game.tire.global_transform),"velocity":str(game.tire.linear_velocity),"score":game.stage_score,"hits":game.hit_ids.size(),"method":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"shutter":a.exposure_shutter_speed,"aperture":a.exposure_aperture,"iso":a.exposure_sensitivity,"EV100":log(a.exposure_aperture*a.exposure_aperture*a.exposure_shutter_speed*100./a.exposure_sensitivity)/log(2.),"image_px":[img.get_width(),img.get_height()],"viewport_rect":str(viewport_rect),"hud_panel":str(hudrect),"hud_status":str(statusrect),"hud_fits_viewport":viewport_rect.encloses(hudrect),"card_samples":cards}))
func capture_pair(game:Node3D,label:String,tick:int)->void:
	var old_tire:Transform3D=game.tire.global_transform
	var old_cam:Transform3D=game.director.global_transform
	var old_score:int=game.stage_score
	var old_hits:int=game.hit_ids.size()
	var old_vel:Vector3=game.tire.linear_velocity
	var camera:CameraAttributesPhysical=game.director.attributes
	var initial_shutter:=camera.exposure_shutter_speed
	paused=true
	RenderingServer.render_loop_enabled=true
	# Ensure the actual incremental source sky and temporal history have
	# enough render updates, rather than grading dark unset IBL frames.
	for i in 24:await RenderingServer.frame_post_draw
	var cards:Node3D=null
	if captures==0:
		cards=_cards(game)
		cards.visible=false
	for j in (1 if deployed_exposure else 4):
		var ratio:float=[1.,2.,3.2,4.][j]
		camera.exposure_shutter_speed=initial_shutter/ratio
		for i in 12:await RenderingServer.frame_post_draw
		await _save_frame(game,label+"-ev-"+str(j)+"-clean",tick)
		if is_instance_valid(cards):
			cards.visible=true
			for i in 12:await RenderingServer.frame_post_draw
			await _save_frame(game,label+"-ev-"+str(j)+"-chart",tick,cards)
			cards.visible=false
	if is_instance_valid(cards):cards.free()
	camera.exposure_shutter_speed=initial_shutter
	check(game.tire.global_transform==old_tire and game.director.global_transform==old_cam and game.stage_score==old_score and game.hit_ids.size()==old_hits and game.tire.linear_velocity==old_vel,"same actual tire, score, velocity and camera in every settled exposure arm")
	RenderingServer.render_loop_enabled=false
	paused=false
	captures+=1
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	Engine.max_fps=100
	deployed_exposure="--swiss-regional-neutral-exposure" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if not out.is_empty():
		if DisplayServer.get_name()=="headless":quit(2);return
		DirAccess.make_dir_recursive_absolute(out)
		RenderingServer.render_loop_enabled=false
	var runtime:CareerRuntime=Runtime.new();runtime.setup_exploration()
	set_meta("swiss_stage_runtime",runtime)
	var game:Node3D=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	for i in 12:await physics_frame
	var world:SwissTerrain=game.world
	if deployed_exposure:
		var physical:CameraAttributesPhysical=game.exposure
		check(is_instance_valid(physical) and physical.exposure_shutter_speed==200. and physical.exposure_aperture==8. and physical.exposure_sensitivity==100. and not physical.auto_exposure_enabled,"actual opt-in neutral physical world camera uses measured shutter only")
		var current:CameraAttributesPhysical=game.director.attributes
		check(is_instance_valid(current) and is_equal_approx(current.exposure_shutter_speed*current.exposure_aperture*current.exposure_aperture,12800.) and current.exposure_sensitivity==100.,"actual bound cinematic lens preserves calibrated physical EV100")
		var env:WorldEnvironment=null
		var sun:DirectionalLight3D=null
		for node in game.get_children():
			if node is WorldEnvironment:env=node
			if node is DirectionalLight3D:sun=node
		check(is_instance_valid(env) and env.environment.tonemap_mode==Environment.TONE_MAPPER_AGX and is_equal_approx(env.environment.background_intensity,13000.) and is_instance_valid(sun) and is_equal_approx(sun.light_intensity_lux,82500.),"actual source HDR intensity, AGX and physical sun lux unchanged")

	check(game.state=="READY" and world.regional_source and world.source_stream!=null,"real Swiss stage ready with verified contiguous region")
	if not world.regional_source or world.source_stream==null:quit(1);return
	check(world.regional_photo!=null,"real stage uses exact optional regional chroma material")
	if world.regional_photo==null:quit(1);return
	var initial:Dictionary=world.source_stream.snapshot()
	check(initial.source_region_key_count==49 and initial.eligible_source_count==47 and initial.live_source_microtiles==0,"49 source data tiles available; two authored tarn tiles protected; no expanded startup source collision")
	var q:=Vector2(4140,1080);var heading:=0.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-start="):
			var parts:=arg.trim_prefix("--source-start=").split(",")
			q=Vector2(parts[0].to_float(),parts[1].to_float())
		if arg.begins_with("--source-heading="):heading=arg.trim_prefix("--source-heading=").to_float()
	game.heading=heading
	var placed:Dictionary=await game.explore_place(q,"suv")
	print("REGIONAL SOURCE PLACEMENT ",JSON.stringify(placed))
	check(placed.get("ok",false),"actual public legal exploration placement")
	if not placed.get("ok",false):quit(1);return
	if is_instance_valid(game.exploration_panel):game.exploration_panel.close()
	for i in 5:await physics_frame
	check(not world.source_stream_owner,"real normal launch starts on original terrain")
	var reason:=FreeExplorePlacement.release_safe(game,world,q,game.spec,deg_to_rad(heading-90.0))
	print("REGIONAL SOURCE RELEASE CHECK ",JSON.stringify({"heading":heading,"reason":reason,"panel_visible":game.exploration_panel.visible if is_instance_valid(game.exploration_panel) else false,"state":game.state}))
	check(game.launch(CareerLaunchProfile.speed_range(game.spec).y,heading),"actual public legal capped SUV launch")
	if game.state!="RUNNING":quit(1);return
	var last:Vector3=game.tire.position;var crossed:Dictionary={}
	var contacts:=0;var rays:=0;var misses:=0;var error:=0.;var peak_speed:=0.
	var active_rays:=0;var max_bad:=0;var max_live:=0;var visited_owned:Dictionary={}
	var legacy_dup:=0;var native_queries:=0;var min_support:=INF;var max_handoff_jump:=0.;var native_crossings:=0
	for i in 18000:
		await physics_frame
		var p:Vector3=game.tire.position
		peak_speed=maxf(peak_speed,game.tire.linear_velocity.length())
		if game.tire.get_colliding_bodies().size()>0:contacts+=1
		var nkey:Vector2i=world.source_stream.key_at(Vector2(p.x,p.z))
		var prev_key:Vector2i=world.source_stream.key_at(Vector2(last.x,last.z))
		var native:bool=world.source_stream.owns(Vector2(p.x,p.z))
		var photo:Dictionary=world.regional_photo.snapshot()
		max_photo_layers=maxi(max_photo_layers,int(photo.active.size()))
		if native and game.tire.get_colliding_bodies().size()>0:
			photo_native_contact_ticks+=1
			if nkey in photo.active:photo_native_covered_ticks+=1
		if native:
			visited_owned[nkey]=true;native_queries+=1
			if world.detail_patch_nodes.has(nkey):legacy_dup+=1
		if prev_key!=nkey and native:
			crossed[str(prev_key)+"→"+str(nkey)]={"tick":i,"p":[p.x,p.y,p.z],"source_active":world.source_stream.current_keys(),"internal_native":world.source_stream.owns_key(prev_key)}
			if world.source_stream.owns_key(prev_key):native_crossings+=1;seam_seen=true
		if not out.is_empty() and native and nkey in photo.active and game.tire.get_colliding_bodies().size()>0:
			if captures==0:await capture_pair(game,"01-native-tire-contact",i)
			elif captures==1 and seam_seen:await capture_pair(game,"02-shared-seam-tire-contact",i)
		last=p
		if i%30==0:
			var height:=world.height(p.x,p.z);var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,height+2.,p.z),Vector3(p.x,height-2.,p.z),1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider.is_in_group("swiss_snow_surface"):
				rays+=1;error=maxf(error,absf(height-hit.position.y))
				if native:active_rays+=1
			else:misses+=1
			var snap:Dictionary=world.source_stream.snapshot()
			max_bad=maxi(max_bad,int(snap.bad_enabled_blocks));max_live=maxi(max_live,int(snap.live_source_microtiles))
			trace.append({"tick":i,"p":[p.x,p.y,p.z],"speed":game.tire.linear_velocity.length(),"score":game.stage_score,"hits":game.hit_ids.size(),"owned":native,"source_keys":world.source_stream.current_keys()})
		if game.state!="RUNNING":break
	var handoffs:Array=world.source_stream.commit_history;var cardinal_pairs:=true
	for h in handoffs:
		if float(h.safe_clearance_m)>=0.:min_support=minf(min_support,float(h.safe_clearance_m))
		max_handoff_jump=maxf(max_handoff_jump,float(h.probe_query_jump_m))
		var keys:Array=h.active_microtiles
		if keys.size()==2:
			var a:Vector2i=keys[0];var b:Vector2i=keys[1]
			if absi(a.x-b.x)+absi(a.y-b.y)!=1:cardinal_pairs=false
	check(contacts>0 and rays>0 and error<.002 and misses==0,"actual tire contacts and ground ray/query agreement without missed ground")
	check(active_rays>0 and visited_owned.size()>=2,"actual normal trajectory occupies multiple native source microtiles")
	check(handoffs.size()>=2 and min_support>=18. and max_handoff_jump<.00015,"actual multiple source ownership transfers occur only outside tire clearance, without local query jumps")
	check(cardinal_pairs,"every actual source ownership window is a cardinally contiguous pair or a single tile")
	check(native_crossings>=1,"actual tire crosses at least one internal seam with both neighboring native tiles active")
	check(max_bad==0 and legacy_dup==0 and max_live<=2,"bounded maximum two source microtiles and no duplicate active legacy/source owners")
	check(game.state=="RUN COMPLETE","actual stage reached supported natural rest")
	var result:Dictionary={"state":game.state,"path_m":game.path_length,"peak_speed_mps":peak_speed,"score":game.stage_score,"hits":game.hit_ids.size(),"contact_ticks":contacts,"ground_rays":rays,"native_ground_rays":active_rays,"native_query_ticks":native_queries,"native_internal_crossings":native_crossings,"max_handoff_query_jump_m":max_handoff_jump,"other_or_missed_rays":misses,"max_ground_error_m":error,"crossed":crossed,"visited_owned":visited_owned.keys(),"max_live_source_microtiles":max_live,"duplicate_legacy_owner_ticks":legacy_dup,"max_bad_blocks":max_bad,"stream":world.source_stream.snapshot(),"handoffs":handoffs,"ownership":world.source_ownership_events,"trace":trace,"failures":failures}
	var photo_final:Dictionary=world.regional_photo.snapshot()
	check(photo_final.rejected==0 and photo_final.verified_count>=4 and photo_final.gpu_bytes<=2185557 and max_photo_layers<=4 and photo_final.peak_pending<=1,"actual moving optional source material stayed bounded and verified")
	check(photo_native_contact_ticks>0 and photo_native_covered_ticks>=photo_native_contact_ticks*.95,"actual native tire contacts on verified photographic chroma-covered source")
	if not out.is_empty():check(captures==2,"two actual moving matched settled exposure brackets captured")
	print("REGIONAL PHOTO MOVING ",JSON.stringify({"contact_ticks":photo_native_contact_ticks,"covered":photo_native_covered_ticks,"photo":photo_final}))
	print("REGIONAL SOURCE WITNESS ",JSON.stringify(result))
	game.queue_free()
	for i in 3:await process_frame
	quit(0 if failures==0 else 1)
