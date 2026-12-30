extends SceneTree
## Actual held Creator environment source QA with read-only camera/body observation.
## Legal portable layout Import, original power/heading Range, original
## tire selection and Launch button; no transform/velocity/score writes.
const Fit=preload("res://scripts/impact_framing.gd")
const SOURCE:="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
const TAG:="v0.4.6-preview"
const CANDIDATE:="ec8c697cc825eb5e40aadc8ea9bfcb1b02340274"
const CONTROL:Array[Vector3]=[Vector3(0,2,.3),Vector3(0,3.6,-.7),Vector3(1,5.5,-1.2),Vector3(0,9,-1.5),Vector3(3,19,-2.6),Vector3(0,26,-3.1)]
# Same first staggered cluster; steeper editable hill, clean run-up,
# barrel, then the original ramp and a second disjoint prop cluster.
const STEEP:Array[Vector3]=[Vector3(0,2,.3),Vector3(0,3.6,-.7),Vector3(1,7.8,-1.4),Vector3(3,13,-2.1),Vector3(0,20,-2.7),Vector3(1,23,-3.4),Vector3(0,29,-4.0)]
# v4 positions use only the observed no-contact v3 landing corridor:
# x9.56,z+.028 at14.10m/s and clearance .162; x13.895,z+.113 at14.01m/s.
# First offset crate induces a natural deflection; second is staggered,
# with downstream ramp/props authored before launch, not moved afterwards.
const LANDING:Array[Vector3]=[Vector3(0,9.6,.30),Vector3(0,11.3,-.6),Vector3(1,14.2,-.8),Vector3(3,18,-.3),Vector3(0,23,.4),Vector3(1,26,.6),Vector3(0,30,.7)]
# v5 retains v4 observed first landing contact (10.753m/s). The two new
# stations bracket the measured unobstructed v4 tire corridor at x14.938/z-.092
# and x29.957/z-.414. Geometry is authored before launch, never repositioned
# in flight. Second collision may alter later path; no assumed downstream hit.
const LANDING_V5:Array[Vector3]=[Vector3(0,9.6,.30),Vector3(0,14.9,-.10),Vector3(1,16.9,.05),Vector3(3,18,-.3),Vector3(0,23,.4),Vector3(1,26,.6),Vector3(0,31,-.47)]
var art_expected:=false
var art_data:Dictionary={}
var g:ChaosCreator
var actor:RigidBody3D
var out:=""
var recipe:="steep-landing-v5"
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
	frames.append({"index":frames.size(),"tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"actual_wall_usec":Time.get_ticks_usec(),"camera_choice":g.camera_choice,"actual_skate":g.skate.active,"actual_formation":g.formation.active,"camera_pose":pose(cam),"camera_fov":cam.fov,"clearance":cam.global_position.y-g.height_at(cam.global_position.x,cam.global_position.z),"body_pose":pose(actor),"body_speed":actor.linear_velocity.length(),"body_velocity":vec(actor.linear_velocity),"body_spin":vec(actor.angular_velocity),"body_full":fit.full,"body_height_ratio":fit.bounds.size.y,"body_clear":cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"body_height_above_ground":actor.global_position.y-g.height_at(actor.global_position.x,actor.global_position.z)-float(spec.radius),"time_scale":Engine.time_scale,"running":g.running,"props":ps,"hits":g.last_hits})
func face_hash(faces:PackedVector3Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(faces));return h.finish().hex_encode()
func visual_mesh_bounds(n:Node,tr:Transform3D,boxes:Array[AABB])->void:
	var local:=tr
	if n is Node3D:local=tr*(n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh!=null:boxes.append(local*(n as MeshInstance3D).mesh.get_aabb())
	for child in n.get_children():visual_mesh_bounds(child,local,boxes)
func inspect_art()->bool:
	var editable:=g.terrain.get_node_or_null("EditableHill") as StaticBody3D
	var ground:MeshInstance3D
	for child in g.terrain.get_children():
		if child is MeshInstance3D:ground=child;break
	if not need(is_instance_valid(editable) and is_instance_valid(ground),"actual original playable hill mesh and collider"):return false
	var collider:CollisionShape3D=editable.get_child(0) as CollisionShape3D
	var shape:ConcavePolygonShape3D=collider.shape as ConcavePolygonShape3D
	if not need(is_instance_valid(shape) and editable.collision_layer==1,"actual original playable ConcavePolygonShape3D"):return false
	var collision_faces:=shape.get_faces()
	var ground_faces:=ground.mesh.get_faces()
	art_data={"actual_enabled":g.creator_environment_review,"original_geometry_sha":face_hash(ground_faces),"original_collider_sha":face_hash(collision_faces),"original_ground_face_count":ground_faces.size()/3,"original_collider_face_count":collision_faces.size()/3,"scenic_count":0,"scenic_faces":0,"boundary_vertices":0,"scenic_collision_objects":0,"ramp_visual_count":0}
	var backdrop:=g.terrain.get_node_or_null("CreatorScenicBackdrop")
	var ramp:RigidBody3D=g.props.get_node_or_null("Prop_003") as RigidBody3D
	if not need(is_instance_valid(ramp) and int(ramp.get_meta("prop_kind"))==3 and ramp.freeze and absf(ramp.rotation.z-.28)<.001,"actual exact original static ramp body"):return false
	var ramp_collision:CollisionShape3D
	for child in ramp.get_children():
		if child is CollisionShape3D:ramp_collision=child;break
	var box:BoxShape3D=ramp_collision.shape as BoxShape3D
	if not need(is_instance_valid(box) and box.size.is_equal_approx(Vector3(3.,.23,1.8)),"actual exact original ramp box hull"):return false
	art_data["ramp_collider_size"]=vec(box.size);art_data["ramp_collider_pose"]=pose(ramp_collision)
	var ramp_visual:=ramp.get_node_or_null("CreatorTimberRamp")
	if not art_expected:
		return need(not is_instance_valid(backdrop) and not is_instance_valid(ramp_visual) and ground.material_override is StandardMaterial3D,"actual stock/negative original material and no added scenic/ramp art")
	var mat:=ground.material_override as ShaderMaterial
	if not need(is_instance_valid(mat) and mat.shader.resource_path=="res://shaders/creator_scenic_ground.gdshader" and is_instance_valid(backdrop) and is_instance_valid(ramp_visual),"actual positive distinct source scenery, ground material and ramp visuals"):return false
	var actual_textures:Dictionary={}
	for item in [["leaf_color","leafy_grass_albedo"],["leaf_normal","leafy_grass_normal"],["leaf_roughness","leafy_grass_roughness"],["short_color","short_grass_albedo"],["short_normal","short_grass_normal"],["short_roughness","short_grass_roughness"],["path_color","grass_path_2_albedo"],["path_normal","grass_path_2_normal"],["path_roughness","grass_path_2_roughness"]]:
		var tex:=mat.get_shader_parameter(String(item[0])) as Texture2D
		if not need(is_instance_valid(tex) and tex.resource_path=="res://assets/terrain/"+String(item[1])+".jpg","actual source PBR "+String(item[0])):return false
		actual_textures[String(item[0])]=tex.resource_path
	art_data["actual_ground_textures"]=actual_textures
	var hills:=backdrop.get_node_or_null("DistantHills") as MeshInstance3D
	if not need(is_instance_valid(hills) and hills.mesh!=null,"actual surrounding visual mesh"):return false
	var boundary:=0;var inside:=0
	var faces:=hills.mesh.get_faces()
	for p in faces:
		if p.x> -11.99 and p.x<53.99 and p.z> -24.99 and p.z<24.99:inside+=1
		if p.x>=-12.001 and p.x<=54.001 and p.z>=-25.001 and p.z<=25.001:
			boundary+=1
			if not need(absf(p.y-g.height_at(p.x,p.z))<.015,"actual visual-only edge joins original analytic hill"):return false
	var tree_count:=int(backdrop.get_meta("actual_scenic_tree_count",0))
	var no_collision:=backdrop.find_children("*","CollisionObject3D",true,false).size()
	var mesh_batches:=backdrop.find_children("*","MultiMeshInstance3D",true,false).size()
	if not need(inside==0 and boundary>100 and faces.size()/3>1000 and tree_count>=60 and mesh_batches>0 and no_collision==0,"actual scenic forest/hills exclusively outside playable interior, no collision objects"):return false
	art_data["scenic_faces"]=faces.size()/3;art_data["scenic_count"]=tree_count;art_data["boundary_vertices"]=boundary;art_data["scenic_collision_objects"]=no_collision;art_data["tree_mesh_batches"]=mesh_batches
	var boxes:Array[AABB]=[];visual_mesh_bounds(ramp_visual,Transform3D.IDENTITY,boxes)
	var within:=true
	for b in boxes:
		within=within and b.position.x>=-1.501 and b.end.x<=1.501 and b.position.y>=-.116 and b.end.y<=.116 and b.position.z>=-.901 and b.end.z<=.901
	if not need(boxes.size()>=20 and within and ramp_visual.find_children("*","CollisionObject3D",true,false).is_empty(),"actual timber/steel ramp pieces fit original unchanged hull and have no extra collision"):return false
	art_data["ramp_visual_count"]=boxes.size()
	return true
func finish(code:int)->void:
	if is_instance_valid(g):g.trace.close()
	var report:Dictionary={"source_commit":SOURCE,"release_tag":TAG,"candidate_commit":CANDIDATE,"candidate_only":true,"art_expected":art_expected,"actual_art":art_data,"recipe":recipe,"camera_choice":camera_choice,"headless_route_only":true,"native_raster_proven":false,"public_media_eligible":false,"editorial_accepted":false,"settings":root.get_node("PlayerSettings").values if root.has_node("PlayerSettings") else {},"launch":launch,"initial_props":initial,"direct_contacts":contacts,"frames":frames,"errors":bad}
	if not out.is_empty() and DirAccess.dir_exists_absolute(out):
		var f:=FileAccess.open(out.path_join("route-scout.json"),FileAccess.WRITE)
		if f!=null:f.store_string(JSON.stringify(report,"\t")+"\n")
	print("CREATOR ENERGY SCOUT ",recipe," camera=",camera_choice," frames=",frames.size()," contacts=",contacts.size()," errors=",bad)
	quit(code if bad.is_empty() else maxi(code,1))
func run()->void:
	var source:=""
	var tag:=""
	var candidate:=""
	var trace:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--capture-release-tag="):tag=a.trim_prefix("--capture-release-tag=")
		if a.begins_with("--capture-candidate-sha="):candidate=a.trim_prefix("--capture-candidate-sha=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--trace="):trace=a.trim_prefix("--trace=")
		if a.begins_with("--creator-energy-recipe="):recipe=a.trim_prefix("--creator-energy-recipe=")
		if a.begins_with("--creator-energy-camera="):camera_choice=int(a.trim_prefix("--creator-energy-camera="))
		if a=="--creator-environment-expect=on":art_expected=true
	if source!=SOURCE or candidate!=CANDIDATE or tag!=TAG or recipe!="steep-landing-v5" or "--creator-camera-handoff" not in OS.get_cmdline_user_args() or "--no-creator-camera-handoff" in OS.get_cmdline_user_args() or camera_choice not in [0,1,2] or out.is_empty() or trace!=out.path_join("runtime.jsonl") or DirAccess.dir_exists_absolute(out) or not OS.has_feature("editor") or DisplayServer.get_name()!="headless" or Engine.physics_ticks_per_second!=120 or "--dev-trial-tires" not in OS.get_cmdline_user_args():quit(2);return
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_environment("XDG_DATA_HOME").contains("creator-energy-qa"):quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	var career_hash:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var err:=change_scene_to_file("res://scenes/chaos_creator.tscn")
	if err!=OK:need(false,"actual public Creator scene");finish(3);return
	await scene_changed;await wait_physics(6)
	g=current_scene as ChaosCreator
	if not need(is_instance_valid(g) and not g.running and g.layout.is_empty(),"original ready Creator editor"):finish(3);return
	if not need(g.creator_environment_review==art_expected and (art_expected or "--creator-environment-expect=off" in OS.get_cmdline_user_args()),"actual optional environment profile and explicit expectation"):finish(3);return
	var selected:Array[Vector3]=LANDING_V5
	var authored:Array[Dictionary]=[]
	for p in selected:authored.append({"kind":int(p.x),"x":p.y,"z":p.z})
	var drop:=22.0 if recipe!="control-v2" else 10.0
	var roughness:=.4 if recipe!="control-v2" else 1.0
	# Original user portable layout import, no body placement setters.
	var code:=Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":drop,"roughness":roughness,"objects":authored}))
	var import_button:=button("IMPORT")
	if not need(is_instance_valid(import_button) and not import_button.disabled,"actual original Import control"):finish(4);return
	g.code_field.text=code;import_button.pressed.emit()
	await wait_physics(12)
	if not need(g.layout.size()==authored.size() and is_equal_approx(g.drop,drop) and is_equal_approx(g.roughness,roughness),"actual legal imported hill and props"):finish(4);return
	if not inspect_art():finish(4);return
	if not need(g.choose_tire("suv") and g.choice.recordless(),"actual original recordless tire choice"):finish(4);return
	var power:=label_slider("POWER / M/S")
	var heading:=label_slider("HEADING / DEG")
	if not need(is_instance_valid(power) and is_instance_valid(heading),"actual original aim/power controls"):finish(4);return
	var spec:=g.selected_spec()
	power.value=minf(14. if recipe!="control-v2" else 10.,float(spec.max_launch_speed))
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
	launch={"layout":g.layout.duplicate(true),"drop":g.drop,"roughness":g.roughness,"tire":"suv","mass":actor.mass,"pose":pose(actor),"velocity":vec(actor.linear_velocity),"spin":vec(actor.angular_velocity),"power":g.power,"heading":g.heading,"actual_launches":g.launches,"recordless":g.choice.recordless(),"no_body_or_camera_write":true}
	# Actual finite route window from real launch, no camera or body injection.
	for i in 240:
		await process_frame
		if not is_instance_valid(actor) or not g.running:break
		record()
	var after_hash:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	need(career_hash==after_hash,"ordinary career save bytes unchanged")
	need(not contacts.is_empty() and frames.size()>=90,"actual natural contact and sufficient ongoing observations")
	finish(0)
