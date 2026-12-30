extends SceneTree
## Actual Creator camera review on exact held combined P1 runtime acadf (not release).
## Runtime flag owns camera only; observer never writes camera/body.
## Legal portable layout Import, original power/heading Range, original
## tire selection and Launch button; no transform/velocity/score writes.
const Fit=preload("res://scripts/impact_framing.gd")
const SOURCE:="acadf195ac1f6126d4f0eb135892d5b1d264a0f9"
const TAG:="held-p1-acadf"
const CONTROL:Array[Vector3]=[Vector3(0,2,.3),Vector3(0,3.6,-.7),Vector3(1,5.5,-1.2),Vector3(0,9,-1.5),Vector3(3,19,-2.6),Vector3(0,26,-3.1)]
# Same first staggered cluster; steeper editable hill, clean run-up,
# barrel, then the original ramp and a second disjoint prop cluster.
const STEEP:Array[Vector3]=[Vector3(0,2,.3),Vector3(0,3.6,-.7),Vector3(1,7.8,-1.4),Vector3(3,13,-2.1),Vector3(0,20,-2.7),Vector3(1,23,-3.4),Vector3(0,29,-4.0)]
var g:ChaosCreator
var actor:RigidBody3D
var out:=""
var recipe:="control-v2"
var expected_camera_review:=false
var lifecycle:Dictionary={}
var camera_choice:=0
var bad:Array[String]=[]
var contacts:Array[Dictionary]=[]
var initial:Dictionary={}
var frames:Array[Dictionary]=[]
var launch:Dictionary={}
func _initialize()->void:call_deferred("run")
func need(ok:bool,label:String)->bool:
	if not ok:bad.append(label);printerr("FAIL "+label)
	return ok
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func wait_physics(n:int)->void:
	for i in n:await physics_frame
func label_slider(title:String)->HSlider:
	for node in g.find_children("*","HSlider",true,false):
		var slider:=node as HSlider
		var ix:=slider.get_index()
		if ix>0 and slider.get_parent().get_child(ix-1) is Label and slider.get_parent().get_child(ix-1).text.begins_with(title):return slider
	return null
func button(label:String)->Button:
	for n in g.find_children("*","Button",true,false):
		if n.text==label:return n as Button
	return null
func contact(b:Node)->void:
	if b is RigidBody3D and b.get_parent()==g.props:
		contacts.append({"tick":Engine.get_physics_frames(),"prop":str(b.name),"actual_speed_mps":actor.linear_velocity.length(),"actual_source":"RigidBody3D.body_entered"})
func body_prop(b:RigidBody3D)->Dictionary:
	return {"pose":pose(b),"velocity":vec(b.linear_velocity),"spin":vec(b.angular_velocity),"mass":b.mass,"frozen":b.freeze,"kind":int(b.get_meta("prop_kind",-1))}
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
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,b.global_position,1,[actor.get_rid()])
	return {"whole":front and count>0 and lo.x>=.045 and lo.y>=.055 and hi.x<=.955 and hi.y<=.945,"height_ratio":hi.y-lo.y if front and count>0 else 0.,"terrain_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()}
func record()->void:
	var cam:Camera3D=g.camera
	var spec:=g.selected_spec()
	var fit:=Fit.projected(cam,actor.global_position,actor.global_basis,float(spec.radius),float(spec.width))
	var ps:Array[Dictionary]=[]
	for p in g.props.get_children():
		if not p is RigidBody3D:continue
		var b:=p as RigidBody3D
		var old:Array=initial[str(b.name)].pose[0]
		ps.append({"id":str(b.name),"actual":body_prop(b),"projection":projected(cam,b),"displacement":b.position.distance_to(Vector3(old[0],old[1],old[2])),"speed":b.linear_velocity.length()})
	var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,actor.global_position,1,[actor.get_rid()])
	frames.append({"index":frames.size(),"tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"actual_wall_usec":Time.get_ticks_usec(),"camera_choice":g.camera_choice,"actual_camera_acquisition":g.creator_camera_acquisition_snapshot(),"actual_skate":g.skate.active,"actual_formation":g.formation.active,"camera_pose":pose(cam),"camera_fov":cam.fov,"clearance":cam.global_position.y-g.height_at(cam.global_position.x,cam.global_position.z),"body_pose":pose(actor),"body_speed":actor.linear_velocity.length(),"body_velocity":vec(actor.linear_velocity),"body_spin":vec(actor.angular_velocity),"body_full":fit.full,"body_height_ratio":fit.bounds.size.y,"body_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"body_height_above_ground":actor.global_position.y-g.height_at(actor.global_position.x,actor.global_position.z)-float(spec.radius),"time_scale":Engine.time_scale,"running":g.running,"props":ps,"hits":g.last_hits})
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var report:Dictionary={"source_commit":SOURCE,"release_tag":TAG,"recipe":recipe,"camera_choice":camera_choice,"expected_camera_review":expected_camera_review,"camera_lifecycle":lifecycle,"headless_route_only":true,"native_raster_proven":false,"public_media_eligible":false,"editorial_accepted":false,"settings":root.get_node("PlayerSettings").values if root.has_node("PlayerSettings") else {},"launch":launch,"initial_props":initial,"direct_contacts":contacts,"frames":frames,"errors":bad}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-scout.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(report,"\t")+"\n")
	print("CREATOR ENERGY SCOUT ",recipe," camera=",camera_choice," frames=",frames.size()," contacts=",contacts.size()," errors=",bad)
	quit(code if bad.is_empty() else maxi(code,1))
func run()->void:
	var source:=""
	var tag:=""
	var trace:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace=a.trim_prefix("--trace=")
		if a.begins_with("--creator-energy-recipe="):recipe=a.trim_prefix("--creator-energy-recipe=")
		if a.begins_with("--creator-energy-camera="):camera_choice=int(a.trim_prefix("--creator-energy-camera="))
		if a=="--creator-camera-handoff-expect-on":expected_camera_review=true
	if source!=SOURCE or tag!=TAG or recipe!="control-v2" or camera_choice not in [0,1,2] or out.is_empty() or trace!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=120 or "--dev-trial-tires" not in OS.get_cmdline_user_args():quit(2);return
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_environment("XDG_DATA_HOME").contains("creator-camera-handoff-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	var career_hash:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var err:=change_scene_to_file("res://scenes/chaos_creator.tscn")
	if err!=OK:need(false,"actual public Creator scene");finish(3);return
	await scene_changed;await wait_physics(6)
	g=current_scene as ChaosCreator
	if not need(is_instance_valid(g) and not g.running and g.layout.is_empty(),"original ready Creator editor"):finish(3);return
	if not need(g.creator_camera_review==expected_camera_review and ExperimentalFeatures.runtime_requested(&"creator_camera_handoff")==expected_camera_review,"actual registered startup feature"):finish(3);return
	var selected:Array[Vector3]=STEEP if recipe=="steep-ramp-v3" else CONTROL
	var authored:Array[Dictionary]=[]
	for p in selected:authored.append({"kind":int(p.x),"x":p.y,"z":p.z})
	var drop:=22.0 if recipe=="steep-ramp-v3" else 10.0
	var roughness:=.4 if recipe=="steep-ramp-v3" else 1.0
	# Original user portable layout import, no body placement setters.
	var code:=Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":drop,"roughness":roughness,"objects":authored}))
	var import_button:=button("IMPORT")
	if not need(is_instance_valid(import_button) and not import_button.disabled,"actual original Import control"):finish(4);return
	g.code_field.text=code;import_button.pressed.emit()
	await wait_physics(12)
	if not need(g.layout.size()==authored.size() and is_equal_approx(g.drop,drop) and is_equal_approx(g.roughness,roughness),"actual legal imported hill and props"):finish(4);return
	if not need(g.choose_tire("suv") and g.choice.recordless(),"actual original recordless tire choice"):finish(4);return
	var power:=label_slider("POWER / M/S")
	var heading:=label_slider("HEADING / DEG")
	if not need(is_instance_valid(power) and is_instance_valid(heading),"actual original aim/power controls"):finish(4);return
	var spec:=g.selected_spec()
	power.value=minf(14. if recipe=="steep-ramp-v3" else 10.,float(spec.max_launch_speed))
	heading.value=0.
	if not need(is_equal_approx(g.power,power.value) and is_equal_approx(g.heading,heading.value) and g.launches==0,"actual authoritative public sliders; no auto release"):finish(4);return
	for p in g.props.get_children():
		if p is RigidBody3D:initial[str(p.name)]=body_prop(p)
	for i in camera_choice:
		var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_input(e);await process_frame
	if not need(g.camera_choice==camera_choice and not g.launch_button.disabled,"actual manual public camera and original launch"):finish(4);return
	g.launch_button.pressed.emit()
	if not need(g.running and is_instance_valid(g.tire) and g.launches==1,"actual one original Launch source"):finish(4);return
	actor=g.tire;actor.body_entered.connect(contact)
	lifecycle["at_launch"]=g.creator_camera_acquisition_snapshot()
	var expected_mount:=expected_camera_review and camera_choice!=0
	need(bool(lifecycle.at_launch.seeded)==expected_mount and int(lifecycle.at_launch.mount_count)==int(expected_mount),"actual source-only selected non-Skate single launch mount or stock no-op")
	launch={"layout":g.layout.duplicate(true),"drop":g.drop,"roughness":g.roughness,"tire":"suv","mass":actor.mass,"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"power":g.power,"heading":g.heading,"actual_launches":g.launches,"recordless":g.choice.recordless(),"no_body_or_camera_write":true}
	# Actual finite route window from real launch, no camera or body injection.
	for i in 240:
		await process_frame
		if not is_instance_valid(actor) or not g.running:break
		record()
	var before_manual:=g.creator_camera_mount_count
	var actual_manual:Array[int]=[]
	if g.running:
		for i in 3:
			var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_input(e);await process_frame
			actual_manual.append(g.camera_choice)
		need(g.camera_choice==camera_choice and g.creator_camera_mount_count==before_manual,"actual manual C cycles without any remount")
		lifecycle["manual_cycle"]=actual_manual
		g.launch_button.pressed.emit();await process_frame
		need(not g.running and not g.creator_camera_seeded and not g.creator_chase_tracking and g.creator_camera_mount_count==before_manual,"actual original Stop returns editor and clears tracking")
	else:need(false,"control route remains alive for actual manual lifecycle")
	lifecycle["at_editor"]=g.creator_camera_acquisition_snapshot()
	var after_hash:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	need(career_hash==after_hash,"ordinary career save bytes unchanged")
	need(not contacts.is_empty() and frames.size()>=90,"actual natural contact and sufficient ongoing observations")
	finish(0)
