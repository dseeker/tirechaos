extends SceneTree
# Diagnostic only: reads actual generated mesh and bound texture objects.
# The historical independent source prefixes are supported for comparison.
const Art=preload("res://scripts/career_tire_art.gd")
func texture_record(tex:Texture2D)->Dictionary:
	if tex==null:return {}
	var image:=tex.get_image()
	if image.is_compressed():image.decompress()
	return {"path":tex.resource_path,"hash":image.get_data().hex_encode().sha256_text()}
func _initialize()->void:
	var prefix:="pair"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pair-reference-group="):prefix=arg.trim_prefix("--pair-reference-group=")
	var rows:=Array()
	for spec in Art.references():
		var mesh:=Art.build(spec,128)
		var a:=mesh.surface_get_arrays(0)
		var material:=Art.material(spec)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var photo_enabled:=false
		var observed:Dictionary={}
		var observed_settings:=Vector3.ZERO
		if prefix!="farm":
			photo_enabled=bool(material.get_shader_parameter(prefix+"_observed_enabled"))
			if photo_enabled:
				var tex:Texture2D=material.get_shader_parameter(prefix+"_observed_rubber")
				observed=texture_record(tex)
				observed_settings=material.get_shader_parameter(prefix+"_observed_settings")
		var tread:Texture2D=material.get_shader_parameter("tread_atlas")
		var old_photo:Texture2D=material.get_shader_parameter("class_photo_residual")
		var row_value:=int(material.get_shader_parameter(prefix+"_tread_row"))
		var atlas_height:=512.
		if prefix=="pair":atlas_height=float(material.get_shader_parameter("pair_tread_atlas_height"))
		elif prefix=="giant" and row_value>=0:atlas_height=768.
		var gains:=Vector3.ZERO
		if photo_enabled:
			match prefix:
				"pair":gains=material.get_shader_parameter("pair_mold_gains")
				"bike":gains=Vector3(.19,1.04,.28)
				"industrial":gains=Vector3(.24,1.10,.30)
				"loader_suv":gains=Vector3(.23,1.08,.30)
				"giant":gains=Vector3(.28,1.18,.32)
		rows.append({"id":spec.id,"physical_spec":spec,"vertex":v.to_byte_array().hex_encode().sha256_text(),"normal":n.to_byte_array().hex_encode().sha256_text(),"tread":texture_record(tread),"retained_photo":texture_record(old_photo),"profile":str(material.get_shader_parameter("source_art_profile")),"tread_row":row_value,"atlas_height":atlas_height,"observed_enabled":photo_enabled,"observed":observed,"observed_settings":str(observed_settings),"gain":str(gains)})
	print("PAIRS EXACT ",JSON.stringify(rows))
	quit()

