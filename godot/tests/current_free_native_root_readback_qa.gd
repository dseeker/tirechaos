extends SceneTree
# Separate native source root readback diagnostic. Real public Free Exploration controls only;
# no direct target/physics/score/time/camera/state modification.
const FLAGS:=["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field","--regional-ground-ecology","--regional-woodland-groves","--dolomite-strata","--caldera-eroded","--caldera-lithofacies","--caldera-expedition-targets","--caldera-lava-art","--caldera-lava-art-refined","--true-scale-swiss","--swiss-survey-detail","--swiss-village-realist","--swiss-surveyed-skyline","--swiss-exterior-dtm","--true-scale-everest"]
var g:Node3D
var output:FileAccess
var checks:=0
var bad:=0
const REVISION="dd07b04f681842775796edee46d57fba90e19275"
const POINT:=Vector2(6.,0.)
var arm:=""
var out:=""
var headless:=false
var layout_arm:=""
const Fit=preload("res://scripts/impact_framing.gd")
var confirm_presses:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(p:Vector3)->Array:return v(p)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Dictionary:return {"origin":v(t.origin),"basis":[v(t.basis.x),v(t.basis.y),v(t.basis.z)]}
func record(kind:String,data:Dictionary,flush:=false)->void:
	if output==null:return
	output.store_line(JSON.stringify({"kind":kind,"data":data}))
	if flush:output.flush()
func body_clear(b:RigidBody3D)->bool:
	var cam:Camera3D=g.camera
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1|2|4|8)
	var hit:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.get("collider")==b
func saves()->Dictionary:
	var ret:Dictionary={}
	for p:String in ["user://descent_career_v2.cfg","user://descent_scores.cfg","user://tirechaos-settings.cfg"]:
		ret[p]=FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "absent"
	return ret
func stop(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	if output!=null:output.close();output=null
	print("FREE LEGAL ROOT LAYOUT SOURCE checks=",checks," errors=",bad)
	quit(code if bad==0 else 1)
func mouse_button(b:Button,down:bool)->InputEventMouseButton:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	e.position=b.get_global_rect().get_center();e.global_position=e.position
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	return e
func actual_map_receipt(panel:FreeExplorePanel)->Dictionary:
	var rect:=panel.confirm_button.get_global_rect()
	var visible_rect:=root.get_visible_rect()
	return {"panel_visible":panel.visible,"busy":panel.busy,"marker":[panel.map.selected.x,panel.map.selected.y],"spin":[panel.x_spin.value,panel.z_spin.value],"selected_tire":str(panel.tire_picker.get_item_metadata(panel.tire_picker.selected)),"actual_confirm_visible":panel.confirm_button.is_visible_in_tree(),"actual_confirm_disabled":panel.confirm_button.disabled,"confirm_rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"confirm_center":[rect.get_center().x,rect.get_center().y],"confirm_center_in_root":visible_rect.has_point(rect.get_center()),"actual_ui_status":panel.status.text}
func free_camera_view()->Dictionary:
	var spec:Dictionary=g.effective_spec()
	var f:=Fit.projected(g.camera,g.tire.global_position,g.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=f.bounds
	return {"camera_current":root.get_camera_3d()==g.camera,"camera":tf(g.camera.global_transform),"manual":g.camera.manual,"shot":g.camera.shot,"fov":g.camera.fov,"lens":g.camera.lens_snapshot(),"tire_bounds":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"tire_whole":f.full,"tire_line_clear":body_clear(g.tire)}
func root_layout()->Dictionary:
	var tex:Texture2D=root.get_texture()
	return {"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"window_size":[root.size.x,root.size.y],"logical_size":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"texture_size":[tex.get_width(),tex.get_height()],"content_scale_size":[root.content_scale_size.x,root.content_scale_size.y],"content_scale_mode":int(root.content_scale_mode),"content_scale_aspect":int(root.content_scale_aspect),"content_scale_factor":root.content_scale_factor,"actual_final_transform":str(root.get_final_transform()),"actual_screen_transform":str(root.get_screen_transform()),"taa":root.use_taa,"msaa":int(root.msaa_3d),"root_3d_scale":root.scaling_3d_scale,"screen_space_aa":int(root.screen_space_aa),"physical_lights":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")}
func capture_actual_layout(phase:String)->void:
	var q:=root_layout()
	var expected_window: Array=[1600,900] if layout_arm=="default" else [960,540]
	check(q.window_size==expected_window and q.logical_size==[1600,900] and q.content_scale_size==[1600,900] and q.content_scale_mode==int(Window.CONTENT_SCALE_MODE_CANVAS_ITEMS) and is_equal_approx(q.content_scale_factor,1.) and q.taa and q.msaa==1 and is_equal_approx(q.root_3d_scale,1.) and q.physical_lights,"actual authored root UI/quality unchanged "+phase)
	var im:Image=root.get_texture().get_image()
	var rs_tex:RID=RenderingServer.viewport_get_texture(root.get_viewport_rid())
	var rs_image:Image=RenderingServer.texture_2d_get(rs_tex) if rs_tex.is_valid() else null
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var name:="native-root-"+phase+".png"
	var ok:=im!=null and not im.is_empty() and draws>0 and tris>0
	if ok:ok=im.save_png(out.path_join(name))==OK
	check(ok,"actual unmodified root native frame_post_draw full image "+phase)
	record("native_layout",{"phase":phase,"quality":q,"actual_engine_drawn_frame":Engine.get_frames_drawn(),"actual_process_frame":Engine.get_process_frames(),"actual_engine_physics_frame":Engine.get_physics_frames(),"actual_draw_calls":draws,"actual_primitives":tris,"raw_png":name if ok else "","actual_image_size":[im.get_width(),im.get_height()] if im!=null else [],"actual_image_format":int(im.get_format()) if im!=null else -1,"actual_rs_texture_valid":rs_tex.is_valid(),"actual_rs_image_size":[rs_image.get_width(),rs_image.get_height()] if rs_image!=null else [],"actual_rs_image_format":int(rs_image.get_format()) if rs_image!=null else -1,"actual_rs_readback_equals_root":rs_image!=null and im!=null and rs_image.get_size()==im.get_size() and rs_image.get_format()==im.get_format() and rs_image.get_data()==im.get_data(),"actual_png_sha256":FileAccess.get_sha256(out.path_join(name)) if ok else "","actual_source_camera":free_camera_view(),"actual_player_ready":g.state=="READY","actual_tire":tf(g.tire.global_transform),"actual_tire_frozen":g.tire.freeze,"actual_ui_panel_visible":g.exploration_panel.visible},true)
func run()->void:
	var revision:="";var trace_path:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--review-layout="):layout_arm=a.trim_prefix("--review-layout=")
		if a.begins_with("--review-revision="):revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--review-arm="):arm=a.trim_prefix("--review-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	headless=DisplayServer.get_name()=="headless"
	var allowed:PackedStringArray=["--v04-world-preview","--review-native-root-layout"]
	var bare:PackedStringArray=[]
	for a in args:
		if not a.contains("="):bare.append(a)
	bare.sort();allowed.sort()
	if revision!=REVISION or arm!="stock" or layout_arm not in ["default","960"] or out.is_empty() or trace_path!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or headless or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or Engine.physics_ticks_per_second!=120 or bare!=allowed or args.size()!=allowed.size()+6 or "--trace-stride=1" not in args:quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	output=FileAccess.open(out.path_join("observations.jsonl"),FileAccess.WRITE)
	if output==null:quit(2);return
	var setup:Dictionary={"arm":arm,"runtime_revision":REVISION,"engine":Engine.get_version_info(),"headless":false,"layout_arm":layout_arm,"actual_root_initial":root_layout(),"dry_grit":DrySoilGrit.active(),"scope":ImpactContactAtlas.scoped_impact_only_active(),"dust":ExperimentalFeatures.runtime_requested(&"impact_textured_dust"),"shared_surface":SurfaceParticleAtlas.enabled(),"shared_shards":MaterialShardFX.enabled(),"shared_atlas":ImpactContactAtlas.enabled(),"save_before":saves()}
	record("setup",setup,true)
	check(not setup.dry_grit and not setup.scope and not setup.dust and not setup.shared_surface and not setup.shared_shards and not setup.shared_atlas,"actual independent dry grit source arms")
	if bad:stop(2);return
	g=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	var panel:FreeExplorePanel=g.exploration_panel
	check(g.state=="READY" and g.exploration_mode and g.career.exploring() and g.career.read_only and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"actual recordless public Free Exploration fresh child tire")
	check(g.world.regional_profile is IrishRegionalTerrain and not g.world.regional_profile is IrishMappedTerrain and Array(WorldPreviewProfile.selected())==FLAGS,"actual same authored Irish and official19 flags")
	check(g.trace.file!=null and g.trace.path==trace_path and is_instance_valid(panel) and panel.visible and not panel.busy,"actual open public Atlas UI and source trace")
	if bad:stop(4);return
	await RenderingServer.frame_post_draw
	capture_actual_layout("map")
	if bad:stop(4);return
	# Existing public UI SpinBoxes update actual marker and validate normal
	# source map status. Source button receives real GUI mouse press/release;
	# never call explore_place directly or emit its signal to force placement.
	panel.x_spin.value=POINT.x;panel.z_spin.value=POINT.y
	panel.shell_scroll.ensure_control_visible(panel.confirm_button)
	for i in 3:await process_frame
	var receipt:=actual_map_receipt(panel)
	receipt["initial_pose"]=tf(g.tire.global_transform)
	receipt["source_selected_surface"]=g.world.surface_kind(POINT.x,POINT.y)
	receipt["source_ground_height"]=FreeExplorePlacement.ground(g.world,POINT)
	record("map_ui_before",receipt,true)
	check(receipt.marker==[POINT.x,POINT.y] and receipt.spin==receipt.marker and receipt.selected_tire=="child_bike" and receipt.source_selected_surface=="DIRT" and receipt.actual_confirm_visible and not receipt.actual_confirm_disabled and receipt.confirm_center_in_root,"actual live map UI marker/coordinate/child choice/valid DIRT confirm")
	if bad:stop(4);return
	panel.confirm_button.pressed.connect(func():confirm_presses+=1)
	root.push_input(mouse_button(panel.confirm_button,true),true)
	root.push_input(mouse_button(panel.confirm_button,false),true)
	check(confirm_presses==1 and panel.busy,"actual one source GUI confirmation press and asynchronous ground validation")
	if bad:stop(4);return
	for i in 120:
		if not panel.busy:break
		await physics_frame
	check(not panel.visible and not panel.busy and g.state=="READY" and g.exploration_origin==POINT and g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36),"actual legal UI source confirmed physical seat and closed map")
	if bad:stop(4);return
	var physical_point:Vector3=g.tire.global_position
	check(Vector2(physical_point.x,physical_point.z)==POINT and g.tire.freeze and is_equal_approx(g.tire.linear_velocity.length(),0.) and g.world.surface_kind(physical_point.x,physical_point.z)=="DIRT","actual unlaunched legal placed tire readback on DIRT")
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(POINT.x,receipt.source_ground_height+80.,POINT.y),Vector3(POINT.x,receipt.source_ground_height-80.,POINT.y),1)
	var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.get("collider")==g.world.surface and hit.normal.y>=FreeExplorePlacement.MIN_NORMAL_Y,"actual resident source ground collider/normal at confirmed point")
	record("placement",{"public_ui_confirm_count":confirm_presses,"actual_pose":tf(g.tire.global_transform),"actual_source_seat":v(g.exploration_seat),"actual_ground":v(hit.position) if not hit.is_empty() else [],"actual_ground_normal":v(hit.normal) if not hit.is_empty() else [],"actual_source_same_terrain":not hit.is_empty() and hit.get("collider")==g.world.surface,"actual_source_recordless":g.career.read_only},true)
	if bad:stop(4);return
	await RenderingServer.frame_post_draw
	capture_actual_layout("placed")
	if bad:stop(4);return
	check(g.state=="READY" and g.tire.freeze and g.tire.linear_velocity.length()==0. and g.stage_score==0 and g.career_hits.hits.is_empty() and g.career.read_only and saves()==setup.save_before,"actual placed source READY no launch/score/save edits")
	record("result",{"checks":checks,"failures":bad,"save_after":saves(),"root_final":root_layout(),"actual_ui_changed_by_fixture":false,"art_accepted":false},true)
	stop(int(bad>0))
