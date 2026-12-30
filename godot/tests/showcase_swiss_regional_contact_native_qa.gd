extends SceneTree
## Candidate-only native Swiss actual accepted contact. Original Atlas
## placement/heading/power/manual C/Space, no QA body/camera/solver writes.
## Stock/manual camera real fixed-step offline 90 actual draws; the real
## wall-clock impact orbit is deliberately NOT enabled in these arms.
const Clock=preload("res://tests/showcase_capture_clock.gd")
const LensObserver=preload("res://tests/showcase_lens_observer.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const SOURCE:="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
const CANDIDATE:="4b38bf62f9981965e11aa05260e7f427b8b7a026"
const SITE:="SWISS-TARGET-7615"
const RELEASE:=Vector2(2457.99438476562,4752.4052734375)
const TARGET:=Vector2(2460.71069335938,4752.4072265625)
const N:=90
var g:Node3D
var actor:TireDeformableBody
var target:RigidBody3D
var target_start:=Vector3.ZERO
var out:=""
var view_name:=""
var exposure_on:=false
var manual:=0
var original_render:=true
var settings_values:Dictionary={}
var initial:Dictionary={}
var rows:Array[Dictionary]=[]
var errors:Array[String]=[]
var clock:=Clock.new()
var original_save:=""
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	if not ok:errors.append(label);printerr("FAIL "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(key:Key)->void:
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func identity()->Dictionary:
	return {"actor_pose":pose(actor),"actor_velocity":vec(actor.linear_velocity),"actor_spin":vec(actor.angular_velocity),"target_pose":pose(target),"target_velocity":vec(target.linear_velocity),"target_spin":vec(target.angular_velocity),"score":g.stage_score,"hit_ids":g.hit_ids.keys(),"state":g.state,"elapsed":g.elapsed}
func event(name:String)->Dictionary:
	for row in g.events:
		if row.event==name and row.data.get("id","")==SITE:return row.duplicate(true)
	return {}
func exposure_snapshot()->Dictionary:
	var base:CameraAttributesPhysical=g.exposure
	var active:CameraAttributesPhysical=g.director.attributes as CameraAttributesPhysical
	return {"stage_shutter":base.exposure_shutter_speed if is_instance_valid(base) else 0.,"stage_aperture":base.exposure_aperture if is_instance_valid(base) else 0.,"stage_iso":base.exposure_sensitivity if is_instance_valid(base) else 0.,"camera_shutter":active.exposure_shutter_speed if is_instance_valid(active) else 0.,"camera_aperture":active.exposure_aperture if is_instance_valid(active) else 0.,"camera_iso":active.exposure_sensitivity if is_instance_valid(active) else 0.,"optic":g.director.optic.snapshot()}

func projected(cam:Camera3D,b:RigidBody3D)->Dictionary:
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var count:=0;var front:=true
	var size:=cam.get_viewport().get_visible_rect().size
	for child in b.get_children():
		if not child is CollisionShape3D or child.shape==null:continue
		var mesh:Mesh=child.shape.get_debug_mesh()
		if mesh==null:continue
		for i in 8:
			var p:Vector3=child.to_global(mesh.get_aabb().get_endpoint(i))
			if cam.is_position_behind(p):front=false;continue
			var uv:=cam.unproject_position(p)/size
			if not uv.is_finite():front=false;continue
			lo=lo.min(uv);hi=hi.max(uv);count+=1
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1,[actor.get_rid(),b.get_rid()])
	return {"whole":front and count>0 and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945,"height_ratio":hi.y-lo.y if front and count>0 else 0.,"terrain_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()}
func fx_snapshot()->Dictionary:
	var root_fx:Node3D=g.swiss_contact_fx_root
	var nodes:=0;var chips:=0;var active_emitters:=0
	var material_batches:Array[Dictionary]=[]
	if is_instance_valid(root_fx):
		for n in root_fx.get_children():
			if n is ImpactSpectacle and not n.is_queued_for_deletion():
				nodes+=1
				chips+=int(n.actual_chip_sprite.get("actual_particle_count",0))
				for c in n.get_children():
					if c is CPUParticles3D and c.emitting:active_emitters+=1
					if c is MaterialShardFX and not c.is_queued_for_deletion():material_batches.append(c.snapshot())
	return {"actual_live_spectacle_nodes":nodes,"actual_source_chip_count":chips,"actual_active_emitters":active_emitters,"actual_material_batches":material_batches}
func read_frame(i:int)->bool:
	var cam:Camera3D=g.director
	var fit:=Fit.projected(cam,actor.global_position,actor.global_basis,float(g.radius),float(g.spec.width))
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,actor.global_position,1,[actor.get_rid()])
	var row:Dictionary={"index":i,"physics_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"time_scale":Engine.time_scale,"camera_pose":pose(cam),"camera_fov":cam.fov,"manual_view":g.director.manual_view,"actual_source_camera":EverestScaleDirector.NAMES[g.director.view],"camera_ground_clearance_m":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"body_pose":pose(actor),"body_speed":actor.linear_velocity.length(),"body_velocity":vec(actor.linear_velocity),"body_spin":vec(actor.angular_velocity),"body_full":fit.full,"body_height_ratio":fit.bounds.size.y,"body_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"target_pose":pose(target),"target_velocity":vec(target.linear_velocity),"target_speed":target.linear_velocity.length(),"target_displacement":target.global_position.distance_to(target_start),"target_projection":projected(cam,target),"score":g.stage_score,"hit":event("physical_target_hit"),"source_contact_fx":event("swiss_contact_fx"),"fx":fx_snapshot(),"exposure":exposure_snapshot(),"lens_effects":LensObserver.read(cam,g.lens_fx,g.director.optic.snapshot()),"state":g.state}
	var im:=root.get_texture().get_image()
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME);var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if not need(im!=null and not im.is_empty() and im.get_size()==Vector2i(1280,720) and draws>0 and primitives>0,"actual native 720p source raster"):return false
	var fn:="frame_%04d.png"%i
	if not need(im.save_png(out.path_join(fn))==OK,"actual native PNG"):return false
	row.merge({"path":fn,"sha256":FileAccess.get_sha256(out.path_join(fn)),"actual_framebuffer":[1280,720],"draw_calls":draws,"primitives":primitives})
	rows.append(row);return true
func saved_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var ledger:Dictionary=g.ledger.hits.get(SITE,{}) if is_instance_valid(g) else {}
	var q:Dictionary={"source_commit":SOURCE,"base_public_tag":"v0.4.6-preview","candidate_commit":CANDIDATE,"availability":"unpublished_candidate","public_media_eligible":false,"editorial_accepted":false,"physical_gpu_qualified":false,"camera_type":view_name,"exposure_on":exposure_on,"settings":settings_values,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string,"render_scale":root.scaling_3d_scale,"physics_hz":Engine.physics_ticks_per_second,"actual_source_launch":initial,"actual_contact_ledger":ledger,"actual_source_hit":event("physical_target_hit") if is_instance_valid(g) else {},"actual_source_contact_fx":event("swiss_contact_fx") if is_instance_valid(g) else {},"frames":rows,"capture_clock":clock.snapshot(),"actual_lens_effects":LensObserver.aggregate(rows),"trace_sha256":FileAccess.get_sha256(out.path_join("runtime.jsonl")) if FileAccess.file_exists(out.path_join("runtime.jsonl")) else "","errors":errors,"actual_native_raw_complete":code==0 and errors.is_empty() and clock.complete(N)}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("candidate-capture.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(q,"\t")+"\n")
	clock.restore();paused=false;RenderingServer.render_loop_enabled=original_render
	if is_instance_valid(g):g.career.cancel()
	print("SWISS REGIONAL NATIVE ",view_name," exposure=",exposure_on," frames=",rows.size()," errors=",errors)
	quit(code if errors.is_empty() else maxi(code,1))
func run()->void:
	original_render=RenderingServer.render_loop_enabled
	var source:="";var candidate:="";var trace:=""
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--capture-candidate-sha="):candidate=a.trim_prefix("--capture-candidate-sha=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace=a.trim_prefix("--trace=")
		if a.begins_with("--regional-camera="):view_name=a.trim_prefix("--regional-camera=")
		if a=="--regional-exposure=on":exposure_on=true
	if source!=SOURCE or candidate!=CANDIDATE or view_name not in ["skate","formation-drone"] or out.is_empty() or trace!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or Engine.physics_ticks_per_second!=120 or "--swiss-survey-detail" not in args or "--swiss-contact-fx-review" not in args or "--no-swiss-impact-orbit-review" not in args or not OS.get_environment("XDG_DATA_HOME").contains("swiss-regional-native-qa"):quit(2);return
	if not exposure_on and "--regional-exposure=off" not in args:quit(2);return
	manual=1 if view_name=="formation-drone" else 0
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("contact_shadows",true,false);settings.set_value("lens_strength",1.0,false);settings.set_value("reduce_motion",false,false);settings.set_value("outdoor_atmosphere",0,false);settings_values=settings.values.duplicate(true)
	original_save=saved_hash()
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await ticks(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	if not need(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual original exploration destination"):finish(3);return
	set_meta(FreeExplorePlacement.STAGE_META,4);nav.hub.cards[11].pressed.emit()
	for i in 500:
		await process_frame
		var m:=current_scene
		if is_instance_valid(m) and m.has_method("explore_stage_index") and int(m.call("explore_stage_index"))==4 and m.get("state")=="READY" and is_instance_valid(m.get("exploration_panel")):g=m;break
	if not need(is_instance_valid(g),"actual Swiss READY"):finish(3);return
	await ticks(3)
	if not need(g.career.exploring() and g.career.read_only and g.world.survey_detail!=null and g.targets.source_count==8977 and g.swiss_contact_fx_enabled and not g.cinematic_review and ExperimentalFeatures.runtime_requested(&"swiss_one_stop_exposure")==exposure_on,"actual full Swiss source + independent native presentation settings"):finish(3);return
	var target_spec:Dictionary={}
	for list in g.targets.placements.values():
		for item in list:
			if item.id==SITE:target_spec=item;break
	if not need(not target_spec.is_empty() and target_spec.get("position",Vector2.INF).distance_to(TARGET)<.05,"actual same stock target location"):finish(3);return
	var panel:FreeExplorePanel=g.exploration_panel
	panel.close()
	for i in 73:
		var angle:=wrapf(90.-g.heading,-180.,180.)
		if absf(angle)<.01:break
		press(KEY_D if angle>0. else KEY_A)
	if not need(absf(wrapf(g.heading-90.,-180.,180.))<.01,"actual original aim90"):finish(4);return
	panel.open();panel.tire_picker.select(CareerProgress.TIRE_IDS.find("heavy_truck"));panel.map.selected=RELEASE;panel._picked(RELEASE)
	if not need(not panel.confirm_button.disabled,"actual Atlas-confirmed placement available"):finish(4);return
	panel.confirm_button.pressed.emit()
	for i in 90:
		await physics_frame
		if not panel.busy:break
	if not need(not panel.visible and g.career.selected_id=="heavy_truck" and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(RELEASE)<.05,"actual same legal Atlas release seat"):finish(4);return
	target=g.targets.live.get(SITE)
	if not need(is_instance_valid(target) and target.get_meta("target_id")==SITE and not target.get_meta("full_resort_gear",false),"actual original dynamic target"):finish(4);return
	actor=g.tire;target_start=target.global_position
	for i in 80:
		if absf(g.power-10.)<=.25:break
		press(KEY_W if g.power<10. else KEY_S)
	if not need(absf(g.power-10.)<=.25,"actual original launch power10"):finish(4);return
	if manual:press(KEY_C)
	if not need(g.director.manual_view==manual,"actual original camera choice"):finish(4);return
	var ex:=exposure_snapshot()
	if not need(absf(float(ex.stage_shutter)-(320. if exposure_on else 640.))<.1,"actual native base source shutter one-stop or stock"):finish(4);return
	var before:=identity()
	for layer in root.find_children("*","CanvasLayer",true,false):
		if not layer is CinematicLensFX:layer.visible=false
	paused=true;RenderingServer.render_loop_enabled=true
	if not need(clock.begin(),"actual native offline draw clock"):finish(4);return
	for i in Clock.WARM_LIMIT:
		await process_frame;var witness:=clock.sample_process(g);await RenderingServer.frame_post_draw;clock.complete_frame(witness,true)
		if clock.ready():break
	if not need(clock.ready() and identity()==before,"actual paused warmup keeps physical source state invariant"):finish(4);return
	paused=false;press(KEY_SPACE)
	if not need(g.state=="RUNNING" and not actor.freeze,"actual original one genuine source launch"):finish(4);return
	initial={"pose":pose(actor),"velocity":vec(actor.linear_velocity),"target_pose":pose(target),"target_initial":vec(target_start),"tire":"heavy_truck","heading":g.heading,"power":g.power,"mass":actor.mass,"source_target":SITE,"source_target_count":g.targets.source_count,"actual_legal_atlas":true,"no_direct_body_or_camera_mutation":true,"actual_stage_exposure_before":ex}
	for i in N:
		await process_frame
		if not is_instance_valid(actor) or not is_instance_valid(target) or g.state!="RUNNING":break
		var w:=clock.sample_process(g);await RenderingServer.frame_post_draw
		if not need(clock.complete_frame(w,false),"actual native process and draw clock"):break
		if not read_frame(i):break
	need(saved_hash()==original_save,"ordinary career save bytes unchanged")
	need(not event("physical_target_hit").is_empty() and not event("swiss_contact_fx").is_empty() and rows.size()==N and clock.complete(N),"actual source complete hit/FX and 90 draws")
	finish(0)
