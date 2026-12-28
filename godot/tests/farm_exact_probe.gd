extends SceneTree
const Art=preload("res://scripts/career_tire_art.gd")
func _initialize()->void:
	var rows:=Array()
	for spec in Art.references():
		var mesh:=Art.build(spec,128)
		var a:=mesh.surface_get_arrays(0)
		var material:=Art.material(spec)
		var tread:Texture2D=material.get_shader_parameter("tread_atlas")
		var photo:Texture2D=material.get_shader_parameter("class_photo_residual")
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		rows.append({"id":spec.id,"physical_spec":spec,"vertex":v.to_byte_array().hex_encode().sha256_text(),"normal":n.to_byte_array().hex_encode().sha256_text(),"tread":tread.resource_path,"tread_hash":tread.get_image().get_data().hex_encode().sha256_text(),"photo":photo.resource_path,"photo_hash":photo.get_image().get_data().hex_encode().sha256_text(),"profile":str(material.get_shader_parameter("source_art_profile")),"flag":material.get_shader_parameter("farm_tread_row")})
	print("FARM EXACT ",JSON.stringify(rows))
	quit()

