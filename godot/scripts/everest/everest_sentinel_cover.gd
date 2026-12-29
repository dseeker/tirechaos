extends RefCounted
## Optional native visual-only regional source cover. Actual modified
## Copernicus Sentinel data (2025), 17-Nov-2025, same game geographic
## domain. Not source albedo, elevation, collision or physical snow type.
const DATA:="res://assets/elevation/everest/sentinel_cover/cover_weight_rgb.res"
const SIZE:=769
const ORIGIN:=Vector2(-3840.,-1920.)
const EXTENT:=Vector2(7680.,7680.)
const PITCH:=10.0
const RAW_SHA:="71cf85021849c249ea7c242b2d63729ccbc419eb1bc777c643271883e1bdd86a"
const SOURCE_RESOURCE_SHA:="d965303beac5c67aae94f67d17e0e8de9e351f82750559503a210328b61d0549"
static func allowed(requested:bool,renderer:String,web:bool,physical:bool)->bool:
	return requested and renderer=="forward_plus" and not web and physical
static func runtime_allowed()->bool:
	var renderer:="forward_plus" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	return allowed(ExperimentalFeatures.runtime_requested(&"everest_sentinel_cover"),renderer,OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
static func validated_image()->Image:
	if not ResourceLoader.exists(DATA):return null
	var im:=load(DATA) as Image
	if im==null or im.is_empty() or im.get_size()!=Vector2i(SIZE,SIZE) or im.get_format()!=Image.FORMAT_RGB8 or im.has_mipmaps() or im.is_compressed():return null
	var raw:=im.get_data()
	if raw.size()!=SIZE*SIZE*3:return null
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	if h.finish().hex_encode()!=RAW_SHA:return null
	return im
static func install(material:ShaderMaterial)->bool:
	if material==null:return false
	material.set_shader_parameter("sentinel_cover_visual",false)
	# Explicit native-only capability check even under a CLI positive;
	# absent, corrupt or incompatible source resource retains exact stock.
	if not runtime_allowed():return false
	var im:=validated_image()
	if im==null:return false
	var texture:=ImageTexture.create_from_image(im)
	if texture==null or texture.get_width()!=SIZE or texture.get_height()!=SIZE:return false
	# Same lossless data image, two declared sampler filtering modes.
	# Class gate uses nearest: unknown and other remain wholly unchanged.
	material.set_shader_parameter("sentinel_cover_classes",texture)
	material.set_shader_parameter("sentinel_cover_weights",texture)
	material.set_shader_parameter("sentinel_cover_visual",true)
	return true
static func in_domain(xz:Vector2)->bool:
	var p:=xz-ORIGIN
	return p.x>=0.0 and p.y>=0.0 and p.x<=EXTENT.x and p.y<=EXTENT.y
static func source_sample(im:Image,xz:Vector2)->Dictionary:
	# CPU mirror for source review only. Runtime rendering uses the shader
	# in the same registered source post coordinates, never a physics read.
	if im==null or not in_domain(xz):return {"klass":Color.BLACK,"weight":Color.BLACK}
	var q:=(xz-ORIGIN)/PITCH
	var near:=Vector2i(clampi(floori(q.x+.5),0,SIZE-1),clampi(floori(q.y+.5),0,SIZE-1))
	var a:=Vector2i(clampi(floori(q.x),0,SIZE-1),clampi(floori(q.y),0,SIZE-1))
	var b:=Vector2i(mini(SIZE-1,a.x+1),mini(SIZE-1,a.y+1))
	var f:=q-Vector2(a)
	var weight:=im.get_pixel(a.x,a.y).lerp(im.get_pixel(b.x,a.y),f.x).lerp(im.get_pixel(a.x,b.y).lerp(im.get_pixel(b.x,b.y),f.x),f.y)
	return {"klass":im.get_pixelv(near),"weight":weight}
static func visual_exposed(exposed:float,slope:float,klass:Color,weight:Color)->float:
	# No source claim to sub-pixel lithology: snow/ice reduces visual rock
	# only on moderate/gentle slopes; true steep cliff faces stay stock.
	if klass.r>.10:
		var guard:=1.0-smoothstep(.15,.55,slope)
		return exposed*(1.0-.60*clampf(weight.r,0.,1.)*guard)
	# Confirmed nonvegetated bare-ground proxy is not measured rock type,
	# so only influence the existing region's authored exposed-rock mixture.
	if klass.g>.10:return lerpf(exposed,maxf(exposed,.78),.55*clampf(weight.g,0.,1.))
	return exposed
