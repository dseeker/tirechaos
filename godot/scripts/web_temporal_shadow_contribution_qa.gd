extends RefCounted
## Additive real-raster diagnostic. Only existing projected shadow slot
## draw layers are moved to one unused visual layer; original game, full
## inspection and dust-free inspection cameras retain every slot. The extra
## offscreen camera excludes those existing visuals only. Never change
## meshes, material/strength, physics, camera animation or simulation time.
const SHADOW_LAYER:int=1<<18
const ACTUAL_SHADER_PATH:="res://shaders/web_projected_ground_shadow.gdshader"
var projector:Node3D
var slots:Array[MeshInstance3D]=[]
var original_layers:Array[int]=[]
var root_view:Viewport
var full_view:SubViewport
var dust_view:SubViewport
var root_camera:Camera3D
var full_camera:Camera3D
var dust_camera:Camera3D
var without_view:SubViewport
var without_camera:Camera3D
var active:=false

func _other_layer_users()->int:
	if not is_instance_valid(projector):return -1
	var count:=0
	for candidate:Node in projector.get_tree().root.find_children("*","VisualInstance3D",true,false):
		if candidate is MeshInstance3D and slots.has(candidate as MeshInstance3D):continue
		if candidate is VisualInstance3D and candidate.get_world_3d()==projector.get_world_3d() and (candidate.layers&SHADOW_LAYER)!=0:count+=1
	return count

func _slot_identity()->bool:
	if not is_instance_valid(projector) or projector.slots.size()!=slots.size():return false
	for i in slots.size():
		var visual:=slots[i]
		if not is_instance_valid(visual) or visual!=projector.slots[i].visual or visual.get_parent()!=projector or visual.get_world_3d()!=projector.get_world_3d():return false
		var mat:=visual.material_override as ShaderMaterial
		if not visual.mesh is ImmediateMesh or visual.mesh!=projector.slots[i].mesh or mat==null or mat!=projector.slots[i].mat:return false
		if mat.shader==null or mat.shader.resource_path!=ACTUAL_SHADER_PATH or visual.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return false
	return true

func begin(host:Node,actual_projector:Node3D,actual_game:Viewport,actual_full:SubViewport,actual_dust:SubViewport,game_cam:Camera3D,full_cam:Camera3D,dust_cam:Camera3D)->bool:
	if active or not is_instance_valid(actual_projector) or not is_instance_valid(game_cam) or not is_instance_valid(full_cam) or not is_instance_valid(dust_cam):return false
	projector=actual_projector
	root_view=actual_game;full_view=actual_full;dust_view=actual_dust
	root_camera=game_cam;full_camera=full_cam;dust_camera=dust_cam
	if not "slots" in projector or projector.slots.size()!=14:return false
	slots.clear();original_layers.clear()
	for slot:Dictionary in projector.slots:
		if not slot.get("visual") is MeshInstance3D or slot.visual in slots:return false
		var visual:MeshInstance3D=slot.visual
		if visual.layers!=1:return false
		slots.append(visual);original_layers.append(visual.layers)
	if not _slot_identity() or _other_layer_users()!=0:return false
	if root_view.get_camera_3d()!=root_camera or full_view.get_camera_3d()!=full_camera or dust_view.get_camera_3d()!=dust_camera:return false
	if root_view.find_world_3d()!=projector.get_world_3d() or full_view.find_world_3d()!=projector.get_world_3d() or dust_view.find_world_3d()!=projector.get_world_3d():return false
	for cam:Camera3D in [root_camera,full_camera,dust_camera]:
		if (cam.cull_mask&1)==0 or (cam.cull_mask&SHADOW_LAYER)==0:return false
	without_view=SubViewport.new()
	without_view.name="WebShadowContributionWithoutQAViewport"
	without_view.size=dust_view.size
	host.add_child(without_view)
	without_view.world_3d=projector.get_world_3d()
	without_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	without_camera=Camera3D.new()
	without_view.add_child(without_camera)
	without_camera.make_current()
	for visual in slots:visual.layers=SHADOW_LAYER
	active=true
	if not sync():finish();return false
	return true

func sync()->bool:
	if not active or not _slot_identity() or _other_layer_users()!=0:return false
	if not is_instance_valid(without_camera) or not is_instance_valid(root_camera) or not is_instance_valid(full_camera) or not is_instance_valid(dust_camera):return false
	for visual in slots:
		if visual.layers!=SHADOW_LAYER:return false
	for cam:Camera3D in [root_camera,full_camera,dust_camera]:
		if (cam.cull_mask&SHADOW_LAYER)==0:return false
	if without_view.size!=dust_view.size:without_view.size=dust_view.size
	if without_view.scaling_3d_mode!=dust_view.scaling_3d_mode:without_view.scaling_3d_mode=dust_view.scaling_3d_mode
	if without_view.scaling_3d_scale!=dust_view.scaling_3d_scale:without_view.scaling_3d_scale=dust_view.scaling_3d_scale
	if without_view.msaa_3d!=dust_view.msaa_3d:without_view.msaa_3d=dust_view.msaa_3d
	if without_view.use_taa!=dust_view.use_taa:without_view.use_taa=dust_view.use_taa
	if without_view.screen_space_aa!=dust_view.screen_space_aa:without_view.screen_space_aa=dust_view.screen_space_aa
	without_camera.global_transform=dust_camera.global_transform
	without_camera.projection=dust_camera.projection
	without_camera.keep_aspect=dust_camera.keep_aspect
	without_camera.h_offset=dust_camera.h_offset
	without_camera.v_offset=dust_camera.v_offset
	without_camera.frustum_offset=dust_camera.frustum_offset
	without_camera.size=dust_camera.size
	without_camera.fov=dust_camera.fov
	without_camera.near=dust_camera.near
	without_camera.far=dust_camera.far
	without_camera.cull_mask=dust_camera.cull_mask&~SHADOW_LAYER
	return matches()

func matches()->bool:
	if not active or not _slot_identity() or _other_layer_users()!=0 or not is_instance_valid(without_view) or not is_instance_valid(without_camera):return false
	for visual in slots:
		if visual.layers!=SHADOW_LAYER:return false
	return root_view.get_camera_3d()==root_camera and full_view.get_camera_3d()==full_camera and dust_view.get_camera_3d()==dust_camera and without_view.get_camera_3d()==without_camera and root_view.find_world_3d()==projector.get_world_3d() and full_view.find_world_3d()==projector.get_world_3d() and dust_view.find_world_3d()==projector.get_world_3d() and without_view.find_world_3d()==projector.get_world_3d() and without_camera.global_transform==dust_camera.global_transform and without_camera.projection==dust_camera.projection and without_camera.keep_aspect==dust_camera.keep_aspect and without_camera.h_offset==dust_camera.h_offset and without_camera.v_offset==dust_camera.v_offset and without_camera.frustum_offset==dust_camera.frustum_offset and without_camera.size==dust_camera.size and without_camera.fov==dust_camera.fov and without_camera.near==dust_camera.near and without_camera.far==dust_camera.far and (root_camera.cull_mask&SHADOW_LAYER)!=0 and (full_camera.cull_mask&SHADOW_LAYER)!=0 and (dust_camera.cull_mask&SHADOW_LAYER)!=0 and without_camera.cull_mask==(dust_camera.cull_mask&~SHADOW_LAYER) and without_view.size==dust_view.size and without_view.scaling_3d_scale==dust_view.scaling_3d_scale and without_view.scaling_3d_mode==dust_view.scaling_3d_mode and without_view.msaa_3d==dust_view.msaa_3d and without_view.screen_space_aa==dust_view.screen_space_aa and without_view.use_taa==dust_view.use_taa

func witness()->Dictionary:
	if not matches():return {}
	var per_slot:Array=[]
	for i in slots.size():
		var visual:=slots[i]
		var points:Array=[]
		if visual.visible and visual.mesh.get_surface_count()>0:
			var arrays:=visual.mesh.surface_get_arrays(0)
			if not arrays.is_empty() and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				for point:Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					var world_point:=visual.to_global(point)
					var pixel:=dust_camera.unproject_position(world_point)
					# Reject a partially behind-camera triangle rather than
					# invent a loose clipped screen ROI in the analyzer.
					points.append({"pixel":[pixel.x,pixel.y],"behind":dust_camera.is_position_behind(world_point)})
		# The real shader returns null until an inactive slot's uniform
		# is first set. Preserve null exactly rather than invent a
		# strength or attempt an invalid float(null). Visible slots must
		# have a real configured numeric uniform or fail closed.
		var strength:Variant=(visual.material_override as ShaderMaterial).get_shader_parameter("strength")
		if strength==null:
			if visual.visible:return {}
		elif not strength is float or not is_finite(strength) or strength<0.0 or strength>.65:return {}
		per_slot.append({"slot":i,"original_layer":original_layers[i],"actual_layer":visual.layers,"visible":visual.visible,"strength":strength,"viewport_vertices":points})
	return {"dedicated_layer":SHADOW_LAYER,"original_root_mask":root_camera.cull_mask,"original_full_mask":full_camera.cull_mask,"original_dust_free_mask":dust_camera.cull_mask,"without_mask":without_camera.cull_mask,"other_layer_users":_other_layer_users(),"same_world":true,"same_pose":true,"original_views_include_all_shadow_slots":true,"without_excludes_only_shadow_slots":true,"slots":per_slot}

func finish()->void:
	if active:
		for i in slots.size():
			# Restore exactly what we owned; never overwrite a later
			# unexpected actor's changed layer.
			if is_instance_valid(slots[i]) and slots[i].layers==SHADOW_LAYER:slots[i].layers=original_layers[i]
	if is_instance_valid(without_view):
		without_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		without_view.queue_free()
	active=false
