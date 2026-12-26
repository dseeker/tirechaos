class_name PitonSurveyArt
extends RefCounted
## Archive photo color retains actual source geography. Generic licensed
## natural Dark Rock only provides bounded close-range material detail.
static func material(profile:PitonSurveyRegion)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/piton_survey_ground.gdshader")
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
	mat.set_shader_parameter("continuous_source",profile.continuous)
	mat.set_shader_parameter("physical_lights",bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")))
	return mat
