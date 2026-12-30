class_name RegionalLandcoverArt
extends RefCounted
## Continuous land-cover field for the full physically authored map and far apron.
## Cosmetic only: no terrain/collider/route mutation. GPU samples this exact image.
const GRID_M:=32.0
const TEVY_MEADOW_COLOR:="res://assets/tevy_meadow_ground_v1/color_srgb.png"
const TEVY_MEADOW_NORMAL:="res://assets/tevy_meadow_ground_v1/normal_gl.png"
const TEVY_MEADOW_ORM:="res://assets/tevy_meadow_ground_v1/orm.png"
var profile:RegionalTerrainScale
var lower:Vector2
var span:Vector2
var image:Image
var light_normal_image:Image
var weather:=FastNoiseLite.new()
var patch:=FastNoiseLite.new()
func configure(p:RegionalTerrainScale)->void:
	profile=p
	var footprint:=ScenicTerrainApron.bounds(p)
	lower=footprint.position;span=footprint.size
	weather.seed=101389+p.stage*101;weather.frequency=.0048;weather.fractal_octaves=3
	patch.seed=73411+p.stage*71;patch.frequency=.023;patch.fractal_octaves=2
	var size:=Vector2i(ceili(span.x/GRID_M)+1,ceili(span.y/GRID_M)+1)
	image=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var use_light_field:=p.stage==1 and WorldPreviewProfile.enabled("--highland-light-normal-field")
	var height_posts:=PackedFloat32Array()
	if use_light_field:height_posts.resize(size.x*size.y)
	for z in size.y:
		for x in size.x:
			var loc:=lower+span*Vector2(float(x)/(size.x-1),float(z)/(size.y-1))
			var q:=loc.clamp(p.minimum,p.maximum)
			var inside:=loc.is_equal_approx(q)
			var h:=p.height(loc.x,loc.y) if inside else ScenicTerrainApron.height(loc,p)
			var n:=p.normal_at(loc.x,loc.y) if inside else ScenicTerrainApron.normal(loc,p)
			image.set_pixel(x,z,weights(loc,h,n))
			if use_light_field:height_posts[z*size.x+x]=h
	if use_light_field:_build_light_normal_field(height_posts,size)
func _build_light_normal_field(posts:PackedFloat32Array,size:Vector2i)->void:
	# One continuous actual geometric altitude field for the whole region,
	# including the apron. The 32m grid and centered weighted footprint
	# give coherent diffuse normals independent of visible tile LOD.
	light_normal_image=Image.create(size.x,size.y,false,Image.FORMAT_RGB8)
	var step:=span/Vector2(size-Vector2i.ONE)
	for z in size.y:
		for x in size.x:
			var xm:=maxi(0,x-1);var xp:=mini(size.x-1,x+1)
			var zm:=maxi(0,z-1);var zp:=mini(size.y-1,z+1)
			var dx:=0.0;var dz:=0.0
			for k in [-1,0,1]:
				var weight:=.5 if k==0 else .25
				var row:=clampi(z+k,0,size.y-1);var col:=clampi(x+k,0,size.x-1)
				dx+=weight*(posts[row*size.x+xm]-posts[row*size.x+xp])/maxf(.01,float(xp-xm)*step.x)
				dz+=weight*(posts[zm*size.x+col]-posts[zp*size.x+col])/maxf(.01,float(zp-zm)*step.y)
			var normal:=Vector3(dx,1.0,dz).normalized()
			light_normal_image.set_pixel(x,z,Color(normal.x*.5+.5,normal.y*.5+.5,normal.z*.5+.5))
func weights(loc:Vector2,h:float,n:Vector3)->Color:
	var a:=clampf((h-profile.valley_y)/profile.drop,0.0,1.3)
	var slope:=acos(clampf(n.y,0.0,1.0))*180.0/PI
	var exposure:=clampf(Vector2(n.x,n.z).dot(Vector2(.78,-.63))*2.0+.5,0.0,1.0)
	var big:=weather.get_noise_2dv(loc)*.5+.5
	var small:=patch.get_noise_2dv(loc)*.5+.5
	var dry:=clampf(.42*a+.22*exposure+.64*big+.34*small-.18,0.0,1.0)
	var erosion:=smoothstep(8.0,34.0,slope)*(.64+.36*big)
	var w:Vector4
	if profile.stage==0:
		w=Vector4(.31+1.30*(1.0-absf(dry-.42)*2.0),.23+1.65*pow(1.0-dry,1.55),.10+.94*pow(dry,2.0),.015+.90*erosion+.24*smoothstep(.64,.89,dry))
	else:
		w=Vector4(.30+1.46*pow(1.0-dry,1.48),.17+1.05*pow(dry,.95),.12+.94*(1.0-absf(dry-.47)*2.0),.06+1.55*erosion+.78*smoothstep(.54,.91,a)*(.45+.55*big))
	w=Vector4(pow(maxf(.01,w.x),1.85),pow(maxf(.01,w.y),1.85),pow(maxf(.01,w.z),1.85),pow(maxf(.01,w.w),1.85))
	w/=w.x+w.y+w.z+w.w
	return Color(w.x,w.y,w.z,w.w)
func _shader(web:bool)->Shader:
	return preload("res://shaders/regional_landcover_web.gdshader") if web else preload("res://shaders/regional_landcover.gdshader")
# The optional source never participates in weights(), geometry or collision.
# Compatibility only needs its color; native refuses incomplete PBR sources.
func tevy_meadow_source_active(web:bool)->bool:
	if not is_instance_valid(profile) or profile.stage!=0 or not ExperimentalFeatures.runtime_requested(&"irish_tevy_meadow_floor"):return false
	if not ResourceLoader.exists(TEVY_MEADOW_COLOR):return false
	return web or (ResourceLoader.exists(TEVY_MEADOW_NORMAL) and ResourceLoader.exists(TEVY_MEADOW_ORM))
func _tevy_meadow_valid_texture(tex:Texture2D)->bool:
	return is_instance_valid(tex) and tex.get_width()==1024 and tex.get_height()==1024
# Native capability, actual loaded Tevy class and latched preference must
# all agree. Compatibility never binds the variation uniform. The explicit
# renderer argument also lets the source test exercise capability refusal
# without pretending its headless material is an active GPU backend.
func meadow_phase_eligible(web:bool,tevy_loaded:bool,renderer:String)->bool:
	return not web and not OS.has_feature("web") and renderer=="forward_plus" and is_instance_valid(profile) and profile.stage==0 and tevy_loaded and ExperimentalFeatures.runtime_requested(&"irish_meadow_phase_blend")
func material(web:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=_shader(web)
	mat.set_shader_parameter("landcover_weights",ImageTexture.create_from_image(image))
	mat.set_shader_parameter("landcover_min",lower)
	mat.set_shader_parameter("landcover_span",span)
	mat.set_shader_parameter("landcover_size",Vector2(image.get_size()))
	mat.set_shader_parameter("highland",profile.stage==1)
	mat.set_shader_parameter("use_highland_light_field",light_normal_image!=null)
	if light_normal_image:mat.set_shader_parameter("landcover_light_normals",ImageTexture.create_from_image(light_normal_image))
	var t:="res://assets/terrain/"
	var i:="res://assets/irish_surface/"
	var bases:Array=[t+"short_grass",t+"leafy_grass",i+"sparse_grass",i+"grass_path_3"] if profile.stage==0 else [t+"leafy_grass",t+"regional_withered",i+"sparse_grass",t+"rock_ground"]
	var orm:Array=[t+"short_grass_roughness.jpg",i+"leafy_grass_orm.jpg",i+"sparse_grass_orm.jpg",i+"grass_path_3_orm.jpg"] if profile.stage==0 else [i+"leafy_grass_orm.jpg",t+"regional_withered_orm.jpg",i+"sparse_grass_orm.jpg",t+"rock_ground_roughness.jpg"]
	var tevy_turf:=tevy_meadow_source_active(web)
	var tevy_color:Texture2D
	var tevy_normal:Texture2D
	var tevy_orm:Texture2D
	if tevy_turf:
		tevy_color=load(TEVY_MEADOW_COLOR) as Texture2D
		tevy_turf=_tevy_meadow_valid_texture(tevy_color)
		if tevy_turf and not web:
			tevy_normal=load(TEVY_MEADOW_NORMAL) as Texture2D
			tevy_orm=load(TEVY_MEADOW_ORM) as Texture2D
			tevy_turf=_tevy_meadow_valid_texture(tevy_normal) and _tevy_meadow_valid_texture(tevy_orm)
	var lush_turf:=IrishLushSource.ready(web,profile.stage)
	var metric:=Vector4(1.35,2.0,2.0,1.0) if profile.stage==0 else Vector4(2.0,2.0,2.0,1.5)
	if tevy_turf:metric.x=2.0
	if lush_turf:metric.x=IrishLushSource.METRIC_M
	mat.set_shader_parameter("metric_scale",metric)
	if not web:
		mat.set_shader_parameter("turf_source_orm",tevy_turf or lush_turf)
		mat.set_shader_parameter("use_lush_source_grade",lush_turf)
		mat.set_shader_parameter("use_meadow_phase_blend",meadow_phase_eligible(web,tevy_turf or lush_turf,str(RenderingServer.get_current_rendering_method())))
	for k in 4:
		mat.set_shader_parameter("color_"+str(k),load(bases[k]+"_albedo.jpg"))
		if not web:
			mat.set_shader_parameter("normal_"+str(k),load(bases[k]+"_normal.jpg"))
			mat.set_shader_parameter("orm_"+str(k),load(orm[k]))
	# Override class zero only; existing classified grass weights, wet/dry
	# transitions, other classes and macro texture sampling remain exact.
	if tevy_turf:
		mat.set_shader_parameter("color_0",tevy_color)
		if not web:
			mat.set_shader_parameter("normal_0",tevy_normal)
			mat.set_shader_parameter("orm_0",tevy_orm)
	if lush_turf:
		mat.set_shader_parameter("color_0",IrishLushSource.texture(IrishLushSource.GROUND_COLOR))
		mat.set_shader_parameter("normal_0",IrishLushSource.texture(IrishLushSource.GROUND_NORMAL))
		mat.set_shader_parameter("orm_0",IrishLushSource.texture(IrishLushSource.GROUND_ORM))
	mat.set_shader_parameter("macro_15",load(t+"regional_aerial_15m_albedo.jpg"))
	mat.set_shader_parameter("macro_90",load(t+"regional_aerial_90m_albedo.jpg"))
	return mat
