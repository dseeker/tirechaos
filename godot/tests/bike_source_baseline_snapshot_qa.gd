extends SceneTree
# Actual headless source resources and meshes, never a renderer/photo gate.
func _initialize()->void:call_deferred("run")
func digest(value:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(value));return h.finish().hex_encode()
func run()->void:
	var rows:Array[Dictionary]=[]
	var cards:Array[Dictionary]=[]
	for id in CareerTireArt.LOOK_IDS:
		var spec:=CareerTireArt.lookup(id)
		var mesh:=CareerTireArt.build(spec,64)
		var mat:=CareerTireArt.material(spec,0)
		var old:Dictionary={}
		for key in ["source_art_profile","source_art_v1","source_art_v2","look_index","radius","bead_radius","width","compound_roughness","compound_albedo"]:
			old[key]=mat.get_shader_parameter(key)
		var textures:Dictionary={}
		for key in ["tread_atlas","side_atlas","photo_residual","class_photo_residual","scan_color","scan_normal","scan_arm"]:
			var tex:Texture2D=mat.get_shader_parameter(key)
			textures[key]=tex.resource_path if is_instance_valid(tex) else ""
		rows.append({"id":id,"mesh":digest(mesh.surface_get_arrays(0)),"spec":digest(spec),"old_material":digest(old),"textures":textures})
		for design in 3:
			var p:=TireLiveryCatalog.thumbnail_path(id,design)
			cards.append({"id":id,"design":design,"path":p,"sha256":FileAccess.get_sha256(p)})
	print("BIKE SOURCE SNAPSHOT ",JSON.stringify({"rows":rows,"cards":cards}))
	quit(0)
