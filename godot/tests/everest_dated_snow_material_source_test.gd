extends SceneTree
const M=preload("res://scripts/everest/everest_dated_snow_material.gd")
func sha(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func run()->void:
	var terrain:=EverestTerrain.new();root.add_child(terrain);terrain.build()
	var args:=OS.get_cmdline_user_args();var expect:=terrain.survey_relief_visual and M.FEATURE in args and M.NEGATIVE not in args and "--expect-invalid-dated-snow" not in args
	assert(terrain.get_meta("dated_snow_material_active",false)==expect)
	assert(terrain.visual_material.shader.resource_path==(M.CANDIDATE if expect else M.BASE))
	if expect:
		var mask:Texture2D=terrain.visual_material.get_shader_parameter("dated_snow_class_prior");assert(mask!=null and mask.get_size()==Vector2(769,769))
		assert(terrain.visual_material.get_shader_parameter("survey_relief_visual")==true)
	var geo:Array[String]=[];var collision:Array[String]=[];var all_verts:=0;var all_faces:=0
	for k in terrain.coarse:
		var mesh:MeshInstance3D=terrain.coarse[k];assert(mesh.material_override==terrain.visual_material)
		all_verts+=mesh.mesh.surface_get_array_len(0);all_faces+=mesh.mesh.surface_get_array_index_len(0)/3
		geo.append(sha([k,mesh.position,mesh.mesh.surface_get_arrays(0)]))
	for k in terrain.fine:
		var body:StaticBody3D=terrain.fine[k]
		var shapes:Array=[]
		for c in body.get_children():
			if c is CollisionShape3D:shapes.append([c.transform,c.disabled,c.shape.get_faces()])
			if c is MeshInstance3D:assert(c.material_override==terrain.visual_material)
		collision.append(sha([k,body.position,body.collision_layer,body.collision_mask,shapes]))
	geo.sort();collision.sort()
	var rep:Dictionary={"active":expect,"survey_relief":terrain.survey_relief_visual,"source_spacing_m":30,"source_dimensions":[257,257],"coarse_count":terrain.coarse.size(),"fine_count":terrain.fine.size(),"geometry_hash":sha(geo),"collision_hash":sha(collision),"vertices":all_verts,"triangles":all_faces,"headless_source_only":true,"native_shader_compilation_claim":false}
	print("EVEREST_DATED_SNOW_SOURCE ",JSON.stringify(rep));terrain.queue_free();await process_frame;quit(0)
