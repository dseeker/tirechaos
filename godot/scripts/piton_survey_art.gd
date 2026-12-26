class_name PitonSurveyArt
extends RefCounted
## Archive photo color retains actual source geography. Generic licensed
## natural Dark Rock only provides bounded close-range material detail.
const ART_ROOT:="res://assets/caldera_piton_art/"
const ART_MANIFEST:="3f99ba4eb974ef663f7e09d8b973ccc85c278f25d330c4664a09ac1e27ce6e91"
static func _mean(image:Image)->Vector3:
	if image==null or image.is_empty():return Vector3(.11,.11,.11)
	if image.is_compressed():image.decompress()
	var step:=maxi(1,image.get_width()/96)
	var total:=Vector3.ZERO;var n:=0
	for y in range(0,image.get_height(),step):
		for x in range(0,image.get_width(),step):
			var c:=image.get_pixel(x,y).srgb_to_linear();total+=Vector3(c.r,c.g,c.b);n+=1
	return total/maxf(1.,float(n))
static func _source_art(mat:ShaderMaterial)->bool:
	if FileAccess.get_sha256(ART_ROOT+"SOURCES.json")!=ART_MANIFEST:return false
	var doc:Variant=JSON.parse_string(FileAccess.get_file_as_string(ART_ROOT+"SOURCES.json"))
	if not doc is Dictionary:return false
	var raw_path:=ART_ROOT+"continuous_delit.png"
	if FileAccess.get_sha256(raw_path)!=str(doc.derived_delit_sha256):return false
	var de_lit:=load(raw_path) as Texture2D
	if de_lit==null:return false
	mat.set_shader_parameter("continuous_photo",de_lit)
	for role in ["dark_rock","dark_rock_02"]:
		var data:Dictionary=doc.source_rock_materials[role].files
		for channel in data:
			var item:Dictionary=data[channel]
			var path:String=ART_ROOT+str(role)+"/"+str(item.file)
			if FileAccess.get_sha256(path)!=str(item.sha256):return false
			var tex:=load(path) as Texture2D
			if tex==null:return false
			var param:="dark_rock_disp" if role=="dark_rock" else ("cliff2_"+str({"diff":"color","nor_gl":"normal","rough":"rough","ao":"ao","disp":"disp"}[channel]))
			mat.set_shader_parameter(param,tex)
			if role=="dark_rock_02" and channel=="diff":mat.set_shader_parameter("cliff2_mean",_mean(tex.get_image()))
	# Existing independently licensed original compact gravel scan 1.5m.
	var base:="res://assets/terrain/rock_ground_"
	for role in ["albedo","normal","roughness"]:
		var tex:=load(base+role+".jpg") as Texture2D
		if tex==null:return false
		mat.set_shader_parameter("ground_"+str({"albedo":"color","normal":"normal","roughness":"rough"}[role]),tex)
		if role=="albedo":mat.set_shader_parameter("ground_mean",_mean(tex.get_image()))
	return true
static func material(profile:PitonSurveyRegion)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/piton_source_art_ground.gdshader") if profile.source_art else preload("res://shaders/piton_survey_ground.gdshader")
	var photo_ids:=["overview_photo","rim_photo","cones_photo","flow_photo","continuous_photo"]
	var rect_ids:=["overview_rect","rim_rect","cones_rect","flow_rect","continuous_rect"]
	for i in profile.fields.size():
		var a:Dictionary=profile.fields[i];var r:Rect2=a.rect
		var path:=str(a.photo)
		var tex:=load(path) as Texture2D
		if tex==null:return null
		mat.set_shader_parameter(photo_ids[i],tex)
		mat.set_shader_parameter(rect_ids[i],Vector4(r.position.x,r.position.y,r.size.x,r.size.y))
	var folder:="res://assets/terrain/caldera_dark_rock_"
	var color:=load(folder+"albedo.jpg") as Texture2D
	var norm:=load(folder+"normal.jpg") as Texture2D
	var rough:=load(folder+"roughness.jpg") as Texture2D
	var ao:=load(folder+"ao.jpg") as Texture2D
	if color==null or norm==null or rough==null or ao==null:return null
	mat.set_shader_parameter("dark_rock_color",color);mat.set_shader_parameter("dark_rock_normal",norm)
	mat.set_shader_parameter("dark_rock_rough",rough);mat.set_shader_parameter("dark_rock_ao",ao)
	var image:=color.get_image()
	if image!=null and not image.is_empty():
		if image.is_compressed():image.decompress()
		var step:=maxi(1,image.get_width()/96)
		var total:=Vector3.ZERO;var n:=0
		for y in range(0,image.get_height(),step):
			for x in range(0,image.get_width(),step):
				var c:=image.get_pixel(x,y).srgb_to_linear();total+=Vector3(c.r,c.g,c.b);n+=1
		if n>0:mat.set_shader_parameter("dark_rock_mean",total/float(n))
	mat.set_shader_parameter("heat_zones",PackedVector4Array(profile.heat_zones))
	if profile.source_art:
		if not _source_art(mat):return null
		mat.set_shader_parameter("refined_art",profile.refined_art)
	mat.set_shader_parameter("continuous_source",profile.continuous)
	mat.set_shader_parameter("physical_lights",bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")))
	return mat
