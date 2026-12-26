extends SceneTree
# Small source-only actual mesh/material test. No world terrain allocation.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func digest(mesh:Mesh)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for i in mesh.get_surface_count():h.update(var_to_bytes(mesh.surface_get_arrays(i)))
	return h.finish().hex_encode()
func run()->void:
	for species in 2:
		var model:=DolomiteDenseTreeAsset.make(species)
		check(not model.is_empty(),"actual CC0 mature source model "+str(species))
		if model.is_empty():continue
		var before:Array[String]=[]
		for key in ["near","mid","far","trunk"]:before.append(digest(model[key]))
		var exact_source:=true;var alpha:=true;var originals:=true
		var needle_pairs:=0;var far_pairs:=0
		for row in model.lighting_pairs:
			originals=originals and row.mesh.surface_get_material(row.surface)==row.original
			var mat:ShaderMaterial=row.refined
			if row.original is StandardMaterial3D:
				needle_pairs+=1;var old:StandardMaterial3D=row.original
				var tex:=mat.get_shader_parameter("needle_color") as Texture2D
				exact_source=exact_source and tex==old.albedo_texture and mat.get_shader_parameter("needle_normal")==old.normal_texture and old.resource_name!="SchlernExactTrunk"
				alpha=alpha and tex!=null and tex.get_image().has_mipmaps() and tex.get_image().detect_alpha()!=Image.ALPHA_NONE
			else:
				far_pairs+=1;var old:ShaderMaterial=row.original
				var tex:=mat.get_shader_parameter("source_atlas") as Texture2D
				exact_source=exact_source and tex==old.get_shader_parameter("source_atlas")
				alpha=alpha and tex!=null and tex.get_image().has_mipmaps() and tex.get_image().detect_alpha()!=Image.ALPHA_NONE
		check(originals and needle_pairs>=2 and far_pairs==1,"default remains exact original needle and far materials, both real tiers")
		check(exact_source and alpha,"actual original source needle/bark-independent atlas and normal maps reused, alpha and mips")
		DolomiteDenseTreeAsset.set_refined_light(model,true)
		var switched:=true
		for row in model.lighting_pairs:switched=switched and row.mesh.surface_get_material(row.surface)==row.refined
		var same:=true
		for i in before.size():same=same and digest(model[["near","mid","far","trunk"][i]])==before[i]
		check(switched and same,"all refined render materials applied, exact actual vertex/UV/normal/index/trunk arrays unchanged")
		DolomiteDenseTreeAsset.set_refined_light(model,false)
		var restored:=true
		for row in model.lighting_pairs:restored=restored and row.mesh.surface_get_material(row.surface)==row.original
		check(restored,"same retained actual mesh restores exact original material refs")
		var stats:={"species":species,"pairs":model.lighting_pairs.size(),"near_source_tris":model.near_tris,"mid_source_tris":model.mid_tris,"actual_trunk_tris":model.trunk_tris,"far_source_tris":model.far.get_faces().size()/3,"source_geometry_sha":before}
		print("SCHLERN NEEDLE LIGHT SOURCE ",JSON.stringify(stats))
	print("SCHLERN NEEDLE LIGHT CPU QA ",checks-bad,"/",checks)
	quit(bad)
