class_name RegionalLandcoverArt
extends RefCounted
## Continuous land-cover field for the full physically authored map and far apron.
## Cosmetic only: no terrain/collider/route mutation. GPU samples this exact image.
const GRID_M:=32.0
var profile:RegionalTerrainScale
var lower:Vector2
var span:Vector2
var image:Image
var light_normal_image:Image
var weather:=FastNoiseLite.new()
var patch:=FastNoiseLite.new()
const OPENING_MIN:=Vector2(-20.0,-140.0)
const OPENING_SPAN:=Vector2(220.0,280.0)
const OPENING_STEP:=2.0
const OPENING_SIZE:=Vector2i(111,141)
var opening_atlas:Image
var opening_origin:=Vector2i.ZERO

# Use actual current authored geometry, slope and the world's physical
# surface classification. This is moisture/ground-cover art, not a lane,
# tire force, traction edit or a second elevation source.
func opening_weights(source:Node3D,pos:Vector2)->Color:
	var x:=pos.x
	var z:=pos.y
	var h:=profile.height(x,z)
	var n:=profile.normal_at(x,z)
	var around:float=(profile.height(x-4.0,z)+profile.height(x+4.0,z)+profile.height(x,z-4.0)+profile.height(x,z+4.0))*.25
	var trough:=smoothstep(.012,.19,around-h)
	var slope:=1.0-clampf(n.y,0.0,1.0)
	var moisture:=clampf(.27+.52*trough-.40*smoothstep(.008,.04,slope)+.16*weather.get_noise_2dv(pos),0.0,1.0)
	var dirt:bool=source.surface_kind(x,z)=="DIRT"
	var exposure:float=source.earth_exposure(x,z)
	var soil:=smoothstep(.57,.84,exposure) if dirt else 0.0
	# All true grass points use only actual grass source scans. At genuine
	# DIRT samples, sparse/compact soil weights grow softly, not as stripes.
	var gravel:=.42*soil*soil
	var sparse:=soil*.56*(1.0-.30*moisture)
	var leafy:=(1.0-gravel-sparse)*clampf(.24+.54*moisture,.12,.80)
	var short_grass:=1.0-gravel-sparse-leafy
	return Color(short_grass,leafy,sparse,gravel)

func _copy_padded(dest:Image,src:Image,origin:Vector2i)->void:
	var size:=src.get_size()
	dest.blit_rect(src,Rect2i(Vector2i.ZERO,size),origin)
	# Replicate the texel border explicitly; no linear bleed between fields.
	for x in range(-1,size.x+1):
		dest.set_pixelv(origin+Vector2i(x,-1),src.get_pixel(clampi(x,0,size.x-1),0))
		dest.set_pixelv(origin+Vector2i(x,size.y),src.get_pixel(clampi(x,0,size.x-1),size.y-1))
	for y in range(size.y):
		dest.set_pixelv(origin+Vector2i(-1,y),src.get_pixel(0,y))
		dest.set_pixelv(origin+Vector2i(size.x,y),src.get_pixel(size.x-1,y))

func configure_opening_fan(source:Node3D)->void:
	if not profile is IrishRegionalTerrain or not ExperimentalFeatures.runtime_requested(&"irish_opening_habitat_review"):return
	# One atlas, same linear non-mipped original weight sampler. Original
	# bytes at their own extent and duplicated borders are left intact.
	var near_field:=Image.create(OPENING_SIZE.x,OPENING_SIZE.y,false,Image.FORMAT_RGBA8)
	for j in OPENING_SIZE.y:
		for i in OPENING_SIZE.x:
			var p:=OPENING_MIN+Vector2(i,j)*OPENING_STEP
			near_field.set_pixel(i,j,opening_weights(source,p))
	var base:=image.get_size()
	opening_origin=Vector2i(1,base.y+3)
	opening_atlas=Image.create(maxi(base.x,OPENING_SIZE.x)+2,base.y+OPENING_SIZE.y+4,false,Image.FORMAT_RGBA8)
	_copy_padded(opening_atlas,image,Vector2i.ONE)
	_copy_padded(opening_atlas,near_field,opening_origin)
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
func material(web:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=_shader(web)
	mat.set_shader_parameter("landcover_weights",ImageTexture.create_from_image(opening_atlas if opening_atlas!=null else image))
	if opening_atlas!=null:
		mat.set_shader_parameter("irish_opening_atlas",true)
		mat.set_shader_parameter("irish_atlas_size",Vector2(opening_atlas.get_size()))
		mat.set_shader_parameter("irish_opening_origin",Vector2(opening_origin))
		mat.set_shader_parameter("irish_opening_size",Vector2(OPENING_SIZE))
		mat.set_shader_parameter("irish_opening_min",OPENING_MIN)
		mat.set_shader_parameter("irish_opening_span",OPENING_SPAN)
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
	mat.set_shader_parameter("metric_scale",Vector4(1.35,2.0,2.0,1.0) if profile.stage==0 else Vector4(2.0,2.0,2.0,1.5))
	for k in 4:
		mat.set_shader_parameter("color_"+str(k),load(bases[k]+"_albedo.jpg"))
		if not web:
			mat.set_shader_parameter("normal_"+str(k),load(bases[k]+"_normal.jpg"))
			mat.set_shader_parameter("orm_"+str(k),load(orm[k]))
	mat.set_shader_parameter("macro_15",load(t+"regional_aerial_15m_albedo.jpg"))
	mat.set_shader_parameter("macro_90",load(t+"regional_aerial_90m_albedo.jpg"))
	return mat
