extends RefCounted
## Explicit additive raster diagnostic only. The actual original gameplay
## and inspection cameras keep the original dust in view. An extra camera
## of the same actual world removes just the existing dust render layer.
## Never disable/emulate/reseed/retime the actual particle simulation.
const DUST_LAYER:int=1<<19
var emitter:CPUParticles3D
var original_layers:=0
var root_view:Viewport
var full_view:SubViewport
var root_camera:Camera3D
var full_camera:Camera3D
var isolated_view:SubViewport
var isolated_camera:Camera3D
var active:=false

func _other_layer_users()->int:
	if not is_instance_valid(emitter):return -1
	var count:=0
	for candidate:Node in emitter.get_tree().root.find_children("*","VisualInstance3D",true,false):
		if candidate==emitter:continue
		if candidate is VisualInstance3D and candidate.get_world_3d()==emitter.get_world_3d() and (candidate.layers&DUST_LAYER)!=0:count+=1
	return count

func begin(host:Node,dust:CPUParticles3D,actual_game:Viewport,actual_full:SubViewport,game_cam:Camera3D,full_cam:Camera3D)->bool:
	if active or not is_instance_valid(dust) or not is_instance_valid(game_cam) or not is_instance_valid(full_cam):return false
	emitter=dust
	root_view=actual_game
	full_view=actual_full
	root_camera=game_cam
	full_camera=full_cam
	original_layers=emitter.layers
	# Fail closed on any existing dedicated-layer use or changed camera mask.
	# Current stock dust has exactly the ordinary render layer; never remap
	# arbitrary visual nodes or any textured/solid particle adapter.
	if original_layers!=1 or _other_layer_users()!=0 or root_view.get_camera_3d()!=root_camera or full_view.get_camera_3d()!=full_camera:return false
	if root_view.find_world_3d()!=emitter.get_world_3d() or full_view.find_world_3d()!=emitter.get_world_3d():return false
	if (root_camera.cull_mask&original_layers)==0 or (root_camera.cull_mask&DUST_LAYER)==0 or full_camera.cull_mask!=root_camera.cull_mask:return false
	isolated_view=SubViewport.new()
	isolated_view.name="WebDustControlQAViewport"
	isolated_view.size=full_view.size
	host.add_child(isolated_view)
	isolated_view.world_3d=root_view.find_world_3d()
	isolated_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	isolated_camera=Camera3D.new()
	isolated_view.add_child(isolated_camera)
	isolated_camera.make_current()
	emitter.layers=DUST_LAYER
	active=true
	if not sync():finish();return false
	return true

func sync()->bool:
	if not active or not is_instance_valid(emitter) or not is_instance_valid(isolated_camera) or not is_instance_valid(root_camera) or not is_instance_valid(full_camera):return false
	if root_view.get_camera_3d()!=root_camera or full_view.get_camera_3d()!=full_camera or isolated_view.get_camera_3d()!=isolated_camera:return false
	if root_view.find_world_3d()!=emitter.get_world_3d() or full_view.find_world_3d()!=emitter.get_world_3d() or isolated_view.find_world_3d()!=emitter.get_world_3d():return false
	if emitter.layers!=DUST_LAYER or _other_layer_users()!=0 or (root_camera.cull_mask&DUST_LAYER)==0 or full_camera.cull_mask!=root_camera.cull_mask:return false
	if isolated_view.scaling_3d_mode!=full_view.scaling_3d_mode:isolated_view.scaling_3d_mode=full_view.scaling_3d_mode
	if isolated_view.scaling_3d_scale!=full_view.scaling_3d_scale:isolated_view.scaling_3d_scale=full_view.scaling_3d_scale
	if isolated_view.msaa_3d!=full_view.msaa_3d:isolated_view.msaa_3d=full_view.msaa_3d
	if isolated_view.use_taa!=full_view.use_taa:isolated_view.use_taa=full_view.use_taa
	if isolated_view.screen_space_aa!=full_view.screen_space_aa:isolated_view.screen_space_aa=full_view.screen_space_aa
	isolated_camera.global_transform=full_camera.global_transform
	isolated_camera.fov=full_camera.fov
	isolated_camera.near=full_camera.near
	isolated_camera.far=full_camera.far
	isolated_camera.cull_mask=full_camera.cull_mask&~DUST_LAYER
	return matches()

func matches()->bool:
	if not active or not is_instance_valid(emitter) or not is_instance_valid(isolated_view) or not is_instance_valid(isolated_camera):return false
	return emitter.layers==DUST_LAYER and root_view.get_camera_3d()==root_camera and full_view.get_camera_3d()==full_camera and isolated_view.get_camera_3d()==isolated_camera and isolated_view.find_world_3d()==root_view.find_world_3d() and isolated_camera.global_transform==full_camera.global_transform and isolated_camera.fov==full_camera.fov and isolated_camera.near==full_camera.near and isolated_camera.far==full_camera.far and (root_camera.cull_mask&emitter.layers)!=0 and (full_camera.cull_mask&emitter.layers)!=0 and isolated_camera.cull_mask==(full_camera.cull_mask&~DUST_LAYER) and isolated_view.size==full_view.size and isolated_view.scaling_3d_scale==full_view.scaling_3d_scale and isolated_view.scaling_3d_mode==full_view.scaling_3d_mode and isolated_view.msaa_3d==full_view.msaa_3d and isolated_view.screen_space_aa==full_view.screen_space_aa and isolated_view.use_taa==full_view.use_taa

static func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
func witness()->Dictionary:
	if not matches():return {}
	# capture_aabb() mutates the renderer custom AABB in this exact 4.8
	# engine; read the actual configured culling AABB instead, without
	# claiming it measures every active particle.
	var aabb:=emitter.visibility_aabb
	return {"root_mask":root_camera.cull_mask,"full_mask":full_camera.cull_mask,"isolated_mask":isolated_camera.cull_mask,
		"original_layers":original_layers,"actual_dust_layers":emitter.layers,"other_layer_users":_other_layer_users(),
		"gameplay_includes_dust":true,"full_inspection_includes_dust":true,"isolated_only_dust_excluded":true,
		"actual_seed":emitter.seed,"actual_use_fixed_seed":emitter.use_fixed_seed,"actual_fixed_fps":emitter.fixed_fps,
		"actual_fractional_delta":emitter.fract_delta,"actual_speed_scale":emitter.speed_scale,
		"actual_process_delta_seconds":emitter.get_process_delta_time(),"actual_emitting":emitter.emitting,
		"actual_process_internal":emitter.is_processing_internal(),"actual_visible_in_tree":emitter.is_visible_in_tree(),
		"actual_local_coordinates":emitter.local_coords,"actual_lifetime":emitter.lifetime,"actual_amount":emitter.amount,
		"actual_visibility_aabb":{"position":_v(aabb.position),"size":_v(aabb.size)},
		"actual_emitter_position":_v(emitter.global_position),"actual_physics_interpolation_mode":int(emitter.physics_interpolation_mode)}

func finish()->void:
	if active and is_instance_valid(emitter) and emitter.layers==DUST_LAYER:emitter.layers=original_layers
	if is_instance_valid(isolated_view):
		isolated_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		isolated_view.queue_free()
	active=false
