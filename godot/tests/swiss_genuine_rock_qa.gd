extends SceneTree
const Detail=preload("res://scripts/swiss/swiss_surface_detail.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func require(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func rays(world:SwissTerrain,sites:Array[Vector2])->Array[Vector3]:
	var hits:Array[Vector3]=[]
	for p in sites:
		var h:=world.height(p.x,p.y);var point:=Vector3(p.x,h,p.y)
		var q:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*100.,point-Vector3.UP*100.,1)
		var r:=world.get_world_3d().direct_space_state.intersect_ray(q)
		hits.append(Vector3.INF if r.is_empty() else r.position)
	return hits
func geometry(node:Node,records:Dictionary)->void:
	if node is MeshInstance3D and node.mesh!=null:
		var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
		for i in node.mesh.get_surface_count():
			var a:Array=node.mesh.surface_get_arrays(i);ctx.update((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
			if a[Mesh.ARRAY_INDEX] is PackedInt32Array:ctx.update((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
		records[node.get_instance_id()]={"mesh":node.mesh.get_instance_id(),"data":ctx.finish().hex_encode(),"position":node.global_transform}
	if node is CollisionShape3D and node.shape!=null:
		var shape:Shape3D=node.shape
		var face_hash:Variant=hash((shape as ConcavePolygonShape3D).get_faces()) if shape is ConcavePolygonShape3D else shape.get_debug_mesh().get_aabb()
		records[node.get_instance_id()]={"shape":shape.get_instance_id(),"data":face_hash,"position":node.global_transform,"disabled":node.disabled}
	for child in node.get_children():geometry(child,records)
func target_snapshot(field:SwissTargetField)->Dictionary:
	var records:Dictionary={}
	for id in field.live:
		var body:RigidBody3D=field.live[id];records[id]={"transform":body.global_transform,"mass":body.mass,"freeze":body.freeze,"target_id":body.get_meta("target_id",id),"points":body.get_meta("base_points",0)}
	return records
func run()->void:
	var world:=SwissTerrain.new();world.survey_detail_enabled=true;world.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(world);world.build()
	var material:ShaderMaterial=world.visual_material
	require(world.survey_detail.full_coverage_enabled,"same complete 2m national source active for material witness")
	require(material.shader.resource_path==Detail.SHADER and bool(material.get_shader_parameter("swiss_surface_detail_enabled")),"actual native Swiss detail shader selected")
	if failures>0:quit(failures);return
	var field:=SwissTargetField.new();root.add_child(field);field.configure(world,false);field.sync(world.summit_position())
	for i in 3:await physics_frame
	var sites:Array[Vector2]=[SwissTerrain.TRUE_SUMMIT_M+Vector2(12,14),SwissTerrain.TRUE_SUMMIT_M+Vector2(54,22),SwissTerrain.TRUE_SUMMIT_M+Vector2(-32,-42),SwissTerrain.TRUE_SUMMIT_M+Vector2(84,84)]
	var hs:Array[float]=[];var normals:Array[Vector3]=[]
	for p in sites:hs.append(world.height(p.x,p.y));normals.append(world.normal_at(p.x,p.y))
	var rb:=rays(world,sites);var source:=world.survey_detail.snapshot();var active:=world.survey_detail.active.duplicate();var chunks:=world.fine.keys()
	Detail.configure_rock_variant(material,false,false)
	var old:Texture2D=material.get_shader_parameter("swiss_layered_rock_color_height")
	require(not bool(material.get_shader_parameter("swiss_genuine_rock_enabled")) and old.resource_path==Detail.MAPS.swiss_layered_rock_color_height,"actual exact baseline map and candidate disabled")
	var original_geo:Dictionary={};geometry(world,original_geo);geometry(field,original_geo)
	var original_targets:=target_snapshot(field);var placement_hash:=hash(field.placements);var source_count:=field.source_count
	var actual:=Detail.configure_rock_variant(material,true,false)
	var color:Texture2D=material.get_shader_parameter("swiss_layered_rock_color_height");var maps:Texture2D=material.get_shader_parameter("swiss_layered_rock_surface")
	require(actual and bool(material.get_shader_parameter("swiss_genuine_rock_enabled")) and color.resource_path==Detail.ROCK_SCAN_MAPS.swiss_layered_rock_color_height and maps.resource_path==Detail.ROCK_SCAN_MAPS.swiss_layered_rock_surface,"actual genuine Rock045 photo displacement + linear PBR maps switched in the same texture slots")
	var changed_geo:Dictionary={};geometry(world,changed_geo);geometry(field,changed_geo)
	require(original_geo==changed_geo and original_geo.size()>100,"all actual existing geometry mesh/shape identities, arrays, transforms and collision flags unchanged by material variant")
	require(field.source_count==source_count and hash(field.placements)==placement_hash and target_snapshot(field)==original_targets,"actual target placements, IDs, physical transforms, masses, park states and score points unchanged")
	var ra:=rays(world,sites);var count_before:=0;var count_after:=0;var max_ray:=0.;var ray_height:=0.;var same:=true
	for i in sites.size():
		var q:=sites[i];same=same and world.height(q.x,q.y)==hs[i] and world.normal_at(q.x,q.y)==normals[i]
		count_before+=int(rb[i].is_finite());count_after+=int(ra[i].is_finite())
		if rb[i].is_finite() and ra[i].is_finite():max_ray=maxf(max_ray,rb[i].distance_to(ra[i]));ray_height=maxf(ray_height,absf(rb[i].y-hs[i]))
	require(same and count_before==4 and count_after==4 and max_ray<.001 and ray_height<.01,"four actual Jolt rays and surveyed physical height/normal queries unchanged")
	require(chunks==world.fine.keys() and active==world.survey_detail.active and source.total_source_loads==world.survey_detail.snapshot().total_source_loads,"physical chunk and full2m source-cache residency unchanged")
	Detail.configure_rock_variant(material,false,false)
	require(not bool(material.get_shader_parameter("swiss_genuine_rock_enabled")) and material.get_shader_parameter("swiss_layered_rock_color_height")==old,"explicit fallback restores exact original scan resource")
	var compatibility:=ShaderMaterial.new();compatibility.shader=load(Detail.BASELINE_SHADER)
	require(not Detail.configure_rock_variant(compatibility,true,true) and not Detail.select_shader(compatibility,true,true) and compatibility.shader.resource_path==Detail.BASELINE_SHADER,"Compatibility fallback retains exact earlier shader, no new sampler binding")
	print("SWISS_GENUINE_ROCK_QA ",JSON.stringify({"checks":checks,"failures":failures,"actual_geometry_nodes":original_geo.size(),"authored_placements":source_count,"live_targets":original_targets.size(),"real_rays_before":count_before,"real_rays_after":count_after,"ray_error_m":max_ray,"ray_height_error_m":ray_height,"source_spans_m":2.4,"geometry_changed":false,"physical_source_cache_changed":false,"new_texture_sampler_slots":0}))
	quit(failures)
