extends RefCounted
## QA-only read-only witness of actual showroom geometry, material and camera.
## No user profile, game input, transform, camera or resource mutation.
static func _add_mesh_hash(mesh:Mesh)->String:
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface)
		for index in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
			if arrays.size()<=index:continue
			var data:Variant=arrays[index]
			if data is PackedVector3Array or data is PackedVector2Array or data is PackedInt32Array:
				digest.update(data.to_byte_array())
	return digest.finish().hex_encode()

static func _transform_array(t:Transform3D)->Array:
	return [t.origin.x,t.origin.y,t.origin.z,t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z]

static func _point(cam:Camera3D,world:Vector3,area:Rect2,result:Dictionary)->void:
	result.points=int(result.points)+1
	if cam.is_position_behind(world):
		result.behind=int(result.behind)+1;return
	var screen:=cam.unproject_position(world)
	if not screen.is_finite():result.nonfinite=int(result.nonfinite)+1;return
	if not area.has_point(screen):result.outside=int(result.outside)+1
	result.minimum=Vector2(result.minimum).min(screen)
	result.maximum=Vector2(result.maximum).max(screen)

static func _fitting_points(node:Node3D,cam:Camera3D,area:Rect2,result:Dictionary,resources:Array)->void:
	if node is MultiMeshInstance3D and node.multimesh:
		var batch:MultiMesh=node.multimesh
		var metadata:Variant=node.get_meta("garage_visual_bounds") if node.has_meta("garage_visual_bounds") else null
		resources.append({"node":str(node.name),"resource":batch.get_instance_id(),"mesh":batch.mesh.get_instance_id() if batch.mesh else 0,"material":node.material_override.get_instance_id() if node.material_override else 0,"instances":batch.instance_count,"bounds_metadata":metadata is AABB})
		if metadata is AABB:
			var box:AABB=metadata
			for i in 8:_point(cam,node.global_transform*box.get_endpoint(i),area,result)
		else:result.missing_bounds=int(result.missing_bounds)+1
	elif node is MeshInstance3D and node.mesh:
		var box:AABB=node.mesh.get_aabb()
		resources.append({"node":str(node.name),"mesh":node.mesh.get_instance_id(),"material":node.material_override.get_instance_id() if node.material_override else 0,"bounds_metadata":true})
		for i in 8:_point(cam,node.global_transform*box.get_endpoint(i),area,result)
	for child in node.get_children():
		if child is Node3D:_fitting_points(child,cam,area,result,resources)

static func snapshot(studio:SubViewportContainer)->Dictionary:
	if not is_instance_valid(studio) or not is_instance_valid(studio.model) or not studio.model.mesh:return {}
	var view:SubViewport=studio.view
	var camera:Camera3D=studio.camera
	var model:MeshInstance3D=studio.model
	var mesh:Mesh=model.mesh
	var area:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(-1.)
	var result:Dictionary={"points":0,"behind":0,"outside":0,"nonfinite":0,"missing_bounds":0,"minimum":Vector2(INF,INF),"maximum":Vector2(-INF,-INF)}
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface)
		if arrays.size()<=Mesh.ARRAY_VERTEX:continue
		var vertices:Variant=arrays[Mesh.ARRAY_VERTEX]
		if not vertices is PackedVector3Array:continue
		for vertex in vertices:_point(camera,model.global_transform*vertex,area,result)
	var fittings:Array=[]
	if is_instance_valid(studio.fitting_visual):_fitting_points(studio.fitting_visual,camera,area,result,fittings)
	var low:Vector2=result.minimum;var high:Vector2=result.maximum
	return {"id":studio.item_id,"design":studio.design_id,"fitting":studio.fitting_level,"mesh_hash":_add_mesh_hash(mesh),"mesh_resource":mesh.get_instance_id(),"material_resource":model.material_override.get_instance_id() if model.material_override else 0,"model_transform":_transform_array(model.transform),"scale":[model.scale.x,model.scale.y,model.scale.z],"camera_transform":_transform_array(camera.transform),"camera_fov":camera.fov,"view":[view.size.x,view.size.y],"detail":studio.detail_mode,"detail_radius":studio.detail_radius,"detail_yaw":studio.detail_yaw_deg,"camera_distance":camera.position.distance_to(studio.detail_center) if studio.detail_mode else camera.position.distance_to(studio.target_center),"points":result.points,"behind":result.behind,"outside":result.outside,"nonfinite":result.nonfinite,"missing_bounds":result.missing_bounds,"projected_rect":[low.x,low.y,high.x-low.x,high.y-low.y] if low.is_finite() and high.is_finite() else [],"fittings":fittings}
