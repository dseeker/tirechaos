extends RefCounted
## Source-only matched native capture helper for actual solver contact review.
## Never called by production. A headless invocation is an explicit failure.
## Caller owns real scene and real solver witness; no synthetic image/contact.
var tree:SceneTree
var output:String
var errors:Array[String]=[]
func configure(scene_tree:SceneTree,folder:String)->bool:
	tree=scene_tree;output=folder
	if DisplayServer.get_name()=="headless" or folder.is_empty():return false
	return DirAccess.make_dir_recursive_absolute(output)==OK
func actual_ground_witness(tire:TireDeformableBody,owner_filter:Callable,eligible:Callable)->Dictionary:
	if not is_instance_valid(tire) or not owner_filter.is_valid() or not eligible.is_valid():return {}
	var sum_j:=0.0;var p:=Vector3.ZERO;var v:=Vector3.ZERO;var slip:=0.0;var dt:=0.0;var rows:Array=[]
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or not owner_filter.call(m.collider) or float(m.impulse)<=.00001 or not m.point.is_finite() or not eligible.call(m.point):continue
		var j:float=m.impulse;sum_j+=j;p+=Vector3(m.point)*j;v+=Vector3(m.velocity)*j;slip+=float(m.slip)*j;dt=maxf(dt,float(m.dt))
		rows.append({"point":LabTrace.vec(m.point),"impulse_ns":j,"slip_mps":float(m.slip),"velocity":LabTrace.vec(m.velocity),"dt":float(m.dt)})
	if sum_j<=.00001:return {}
	return {"solver_tick":tire.fitting_contact_tick,"actual_owner_manifolds":rows,"point":LabTrace.vec(p/sum_j),"velocity":LabTrace.vec(v/sum_j),"impulse_ns":sum_j,"slip_mps":slip/sum_j,"dt":dt,"tire_mass_kg":tire.mass,"center":LabTrace.vec(tire.global_position)}
func _vec(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func state(tire:TireDeformableBody,score:Callable)->Dictionary:
	return {"solver_tick":tire.fitting_contact_tick,"position":LabTrace.vec(tire.global_position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":score.call()}
func camera_pose(contact:Dictionary,normal:Vector3,height:Callable,wide:bool)->Dictionary:
	var p:=_vec(contact.point);var f:=_vec(contact.velocity).slide(normal).normalized()
	if f.length_squared()<.1:return {}
	var cross:=normal.cross(f).normalized()
	var pos:=p-f*(1.85 if wide else 3.2)+cross*(.82 if wide else 2.45)+normal*(.50 if wide else 1.65)
	# Actual terrain-supported fixed diagnostic view, no artificial scene
	# geometry/particle placement. Caller verifies no intervening obstacle.
	pos.y=maxf(pos.y,float(height.call(pos.x,pos.z))+(.42 if wide else 1.10))
	return {"eye":LabTrace.vec(pos),"target":LabTrace.vec(p+f*.42+normal*.36),"fov":90.0 if wide else 58.0,"kind":"fixed_contact_skate" if wide else "fixed_contact_overview"}
func _frame(label:String,meta:Dictionary)->bool:
	for i in 3:
		await tree.process_frame
		await RenderingServer.frame_post_draw
	var image:=tree.root.get_texture().get_image()
	if image==null or image.is_empty():errors.append("empty framebuffer "+label);return false
	var file:=output.path_join(label+".png")
	if image.save_png(file)!=OK:errors.append("PNG save failed "+label);return false
	var bytes:=FileAccess.get_file_as_bytes(file);var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes)
	meta["png_sha256"]=h.finish().hex_encode();meta["image_size"]=[image.get_width(),image.get_height()]
	var out:=FileAccess.open(output.path_join(label+".json"),FileAccess.WRITE)
	if out==null:errors.append("metadata save failed "+label);return false
	out.store_string(JSON.stringify(meta));return true
func capture_pair(camera:Camera3D,tire:TireDeformableBody,score:Callable,contact:Dictionary,pose:Dictionary,label:String,off:Callable,on:Callable,context:Dictionary)->bool:
	if tree==null or DisplayServer.get_name()=="headless" or contact.is_empty() or not is_instance_valid(camera) or not is_instance_valid(tire) or not score.is_valid():return false
	if not off.is_valid() or not on.is_valid():return false
	var prior_pause:=tree.paused;var prior_render:=RenderingServer.render_loop_enabled
	var transform_before:=camera.global_transform;var fov_before:=camera.fov
	tree.paused=true;RenderingServer.render_loop_enabled=true
	if not pose.is_empty():
		camera.global_position=_vec(pose.eye);camera.look_at(_vec(pose.target));camera.fov=float(pose.fov)
	var s:=state(tire,score)
	var common:Dictionary=context.duplicate(true);common["trigger_actual_manifold"]=contact;common["capture_physical_state"]=s;common["pose"]=pose;common["camera_transform"]=str(camera.global_transform);common["camera_fov"]=camera.fov
	var a:=common.duplicate(true);a["visual_state"]="candidate_on"
	var b:=common.duplicate(true);b["visual_state"]="same_state_visual_isolation_off"
	var c:=common.duplicate(true);c["visual_state"]="candidate_restored"
	var ok_a:=await _frame(label+"-on",a)
	off.call()
	var ok_b:=await _frame(label+"-off",b)
	on.call()
	# Godot shader TIME can advance while game/solver is paused. Retain a
	# restored ON frame so visual reviewer can spot independent temporal drift.
	var ok_c:=await _frame(label+"-restored",c)
	var unchanged:=state(tire,score)==s
	camera.global_transform=transform_before;camera.fov=fov_before
	RenderingServer.render_loop_enabled=prior_render;tree.paused=prior_pause
	if not unchanged:errors.append("physical state changed during paired framebuffer "+label)
	return ok_a and ok_b and ok_c and unchanged
func capture_baseline(camera:Camera3D,tire:TireDeformableBody,score:Callable,contact:Dictionary,pose:Dictionary,label:String,context:Dictionary)->bool:
	# Baseline/explicit negative must be separate executable runs at the same
	# trigger and capture solver tick; never synthesize an 'old' screenshot.
	if tree==null or DisplayServer.get_name()=="headless" or contact.is_empty() or not is_instance_valid(camera) or not is_instance_valid(tire) or not score.is_valid():return false
	var prior_pause:=tree.paused;var prior_render:=RenderingServer.render_loop_enabled
	var transform_before:=camera.global_transform;var fov_before:=camera.fov
	tree.paused=true;RenderingServer.render_loop_enabled=true
	if not pose.is_empty():camera.global_position=_vec(pose.eye);camera.look_at(_vec(pose.target));camera.fov=float(pose.fov)
	var s:=state(tire,score);var meta:=context.duplicate(true);meta["trigger_actual_manifold"]=contact;meta["capture_physical_state"]=s;meta["pose"]=pose;meta["camera_transform"]=str(camera.global_transform);meta["camera_fov"]=camera.fov;meta["visual_state"]="separate_runtime_baseline"
	var ok:=await _frame(label,meta);var unchanged:=state(tire,score)==s
	camera.global_transform=transform_before;camera.fov=fov_before;RenderingServer.render_loop_enabled=prior_render;tree.paused=prior_pause
	return ok and unchanged
func capture_actual_game_context(camera:Camera3D,tire:TireDeformableBody,score:Callable,contact:Dictionary,label:String,context:Dictionary)->bool:
	if tree==null or DisplayServer.get_name()=="headless" or contact.is_empty() or not is_instance_valid(camera) or not is_instance_valid(tire):return false
	var prior_pause:=tree.paused;var prior_render:=RenderingServer.render_loop_enabled
	tree.paused=true;RenderingServer.render_loop_enabled=true
	var s:=state(tire,score);var meta:=context.duplicate(true);meta["trigger_actual_manifold"]=contact;meta["capture_physical_state"]=s;meta["camera_transform"]=str(camera.global_transform);meta["camera_fov"]=camera.fov;meta["visual_state"]="actual_game_camera_context"
	var ok:=await _frame(label,meta);var unchanged:=state(tire,score)==s
	RenderingServer.render_loop_enabled=prior_render;tree.paused=prior_pause
	return ok and unchanged
