extends RefCounted
## Visual-only orthophoto macro colors. Registration is identical to SwissTerrain's
## existing Swiss 10m DEM: +X east, +Z south (image V increases south).
## This helper never mutates terrain geometry, material classification or physics.
const MIN_XZ:=Vector2(-4960.0,-5280.0)
const SPAN_M:=10240.0
const DESKTOP:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const COMPATIBILITY:="res://assets/elevation/swiss/photo/swiss_photo_macro_1024.jpg"

static func uv_for_local(p:Vector2)->Vector2:
	return (p-MIN_XZ)/SPAN_M

static func configure(material:ShaderMaterial,enabled:bool,low_resolution:bool)->bool:
	material.set_shader_parameter("swiss_photo_macro_enabled",false)
	if not enabled:return false
	var path:=COMPATIBILITY if low_resolution else DESKTOP
	if not ResourceLoader.exists(path):return false
	var photo:Texture2D=load(path)
	if photo==null:return false
	var expected:=1024 if low_resolution else 2048
	if photo.get_width()!=expected or photo.get_height()!=expected:return false
	material.set_shader_parameter("swiss_photo_macro",photo)
	material.set_shader_parameter("swiss_photo_reference_luma",.425 if low_resolution else .154)
	material.set_shader_parameter("swiss_photo_bounds",Vector4(MIN_XZ.x,MIN_XZ.y,SPAN_M,SPAN_M))
	material.set_shader_parameter("swiss_photo_macro_enabled",true)
	return true
