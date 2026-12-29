extends RefCounted
## Held optional browser review observer. Not instantiated by the product.
## The aligned actual browser QA observer may call this *after a real draw*;
## no game input, scene, camera, physics, effects or settings mutation.
const MAX_LIVE_NODES:=12
const SemanticChip=preload("res://scripts/material_contact_review_semantic_qa.gd")
static func vec(v:Vector3)->Array:return LabTrace.vec(v)
static func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
static func transform(t:Transform3D)->Dictionary:return {"origin":vec(t.origin),"basis":[vec(t.basis.x),vec(t.basis.y),vec(t.basis.z)]}
static func snapshot(scene:Node,inspection:Camera3D=null)->Dictionary:
	if not OS.has_feature("web") or not "--web-material-contact-review" in OS.get_cmdline_user_args() or "--no-web-material-contact-review" in OS.get_cmdline_user_args():return {}
	if not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') === '1'")):return {}
	if not is_instance_valid(scene) or not "career_hits" in scene or not "tire" in scene or not "camera" in scene:return {}
	if not is_instance_valid(scene.tire) or not is_instance_valid(scene.camera):return {}
	var ids:Array=scene.career_hits.hits.keys();ids.sort()
	var result:Dictionary={"actual_read_only":true,"game_tick":scene.tick,"run_id":scene.run_id,"game_time":scene.time,"state":scene.state,"score":scene.stage_score,"distance":scene.distance,"hit_ids":ids,"hit_ledger":scene.career_hits.hits.duplicate(true),"body":transform(scene.tire.global_transform),"velocity":vec(scene.tire.linear_velocity),"angular_velocity":vec(scene.tire.angular_velocity),"actual_game_camera":transform(scene.camera.global_transform),"fov":float(scene.camera.fov),"camera_near":float(scene.camera.near),"camera_far":float(scene.camera.far),"actual_adapters":{"surface_fx_textured":SurfaceParticleAtlas.enabled(),"impact_chip_atlas":ImpactContactAtlas.enabled(),"material_shard_tier":MaterialShardFX.enabled(),"impact_material_only":ImpactContactAtlas.scoped_impact_only_active(),"hard_impact_atlas":ImpactContactAtlas.hard_impact_enabled(),"hard_impact_shards":MaterialShardFX.hard_impact_enabled()},"bursts":[],"material_shards":[],"truncated":false}
	if is_instance_valid(inspection):
		var vp:=inspection.get_viewport();result["actual_inspection"]={"pose":transform(inspection.global_transform),"fov":inspection.fov,"size":[vp.get_visible_rect().size.x,vp.get_visible_rect().size.y],"shared_world":vp.find_world_3d()==scene.get_world_3d(),"separate_from_gameplay_camera":inspection!=scene.camera,"game_camera_still_actual":scene.get_viewport().get_camera_3d()==scene.camera,"inspection_current":vp.get_camera_3d()==inspection}
	var bursts:Array=[]
	for b in scene.get_tree().get_nodes_in_group(ImpactSpectacle.GROUP):
		if not scene.is_ancestor_of(b) or not b is ImpactSpectacle or b.is_queued_for_deletion():continue
		if bursts.size()>=MAX_LIVE_NODES:result.truncated=true;break
		bursts.append(SemanticChip.resolve(b))
	result.bursts=bursts
	var medium:Array=[]
	for shard in scene.get_tree().get_nodes_in_group(MaterialShardFX.GROUP):
		if not scene.is_ancestor_of(shard) or not shard is MaterialShardFX or shard.is_queued_for_deletion():continue
		if medium.size()>=MAX_LIVE_NODES:result.truncated=true;break
		var row:Dictionary=shard.snapshot();var bindings:Array=[]
		for node in shard.batches:
			var mm:MultiMesh=node.multimesh
			if not is_instance_valid(mm) or not is_instance_valid(mm.mesh):continue
			var mesh:Mesh=mm.mesh;var mat:=mesh.surface_get_material(0) as StandardMaterial3D;var arr:=mesh.surface_get_arrays(0);var examples:Array=[]
			for i in mini(mm.visible_instance_count,3):
				var tr:Transform3D=node.global_transform*mm.get_instance_transform(i)
				var example:=transform(tr)
				if is_instance_valid(inspection):
					var size:=inspection.get_viewport().get_visible_rect().size
					var uv:=inspection.unproject_position(tr.origin)/size
					example["actual_projected_uv"]=[uv.x,uv.y];example["actual_framed"]=inspection.is_position_in_frustum(tr.origin)
				examples.append(example)
			bindings.append({"mesh_type":mesh.get_class(),"geometry_sha256":sha(var_to_bytes(arr)),"mesh_aabb_m":vec(mesh.get_aabb().size),"vertices":arr[Mesh.ARRAY_VERTEX].size(),"normals":arr[Mesh.ARRAY_NORMAL].size(),"uv":arr[Mesh.ARRAY_TEX_UV].size(),"actual_texture":mat.albedo_texture.resource_path if is_instance_valid(mat) and is_instance_valid(mat.albedo_texture) else "","emission":mat.emission_enabled if is_instance_valid(mat) else true,"shadow":node.cast_shadow,"visible":mm.visible_instance_count,"allocated":mm.instance_count,"actual_transforms":examples})
		row["actual_mesh_bindings"]=bindings;medium.append(row)
	result.material_shards=medium
	if "terrain_fx" in scene and is_instance_valid(scene.terrain_fx):
		result["actual_rolling_textured"]=scene.terrain_fx.textured_snapshot()
		result["actual_rolling_dust"]=scene.terrain_fx.rolling_dust_snapshot()
	return result
