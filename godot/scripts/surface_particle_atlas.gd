class_name SurfaceParticleAtlas
extends RefCounted
## Pure visual representation for known real surface events, no colliders or
## source observer. CPU trajectories remain deterministic on native/Web.
const FLAG:="--surface-fx-textured"
const SOURCE:="res://assets/surface_fx/contact_atlas.png"
const DUST:=0
const GRASS_BLADE:=1
const DRY_SOIL:=2
const WET_MUD:=3
const SNOW_POWDER:=4
const SNOW_GRAIN:=5
const WATER_DROP:=6
const WATER_MIST:=7
const MOLTEN_DROP:=8
const DARK_SMOKE:=9
static func enabled()->bool:return ExperimentalFeatures.runtime_requested(&"surface_fx_textured")
# Distinct held appearance opt-in, never writes the saved feature profile.
static func rolling_fine_dust_hybrid_requested()->bool:
	var args:=OS.get_cmdline_user_args()
	return enabled() and args.has("--rolling-fine-dust-hybrid") and not args.has("--no-rolling-fine-dust-hybrid")
# Separate dry granular readability experiment; old hybrid and its negative remain exact.
static func rolling_granular_spray_requested()->bool:
	var args:=OS.get_cmdline_user_args()
	return rolling_fine_dust_hybrid_requested() and args.has("--rolling-granular-spray") and not args.has("--no-rolling-granular-spray")
static func quad(row:int,web:bool,opacity:float=1.,proximity:float=.10,granular_spray:=false)->QuadMesh:
	var q:=QuadMesh.new();q.size=Vector2.ONE
	var mat:=ShaderMaterial.new()
	var cloud:=row in [DUST,SNOW_POWDER,WATER_MIST,DARK_SMOKE]
	if cloud:mat.shader=preload("res://shaders/surface_contact_cloud_web.gdshader") if web else preload("res://shaders/surface_contact_cloud.gdshader")
	else:mat.shader=preload("res://shaders/surface_contact_particle_web.gdshader") if web else (preload("res://shaders/surface_contact_granular_particle.gdshader") if granular_spray and row in [GRASS_BLADE,DRY_SOIL] else preload("res://shaders/surface_contact_particle.gdshader"))
	mat.set_shader_parameter("particle_atlas",preload("res://assets/surface_fx/contact_atlas.png"))
	mat.set_shader_parameter("atlas_row",row);mat.set_shader_parameter("opacity_scale",opacity)
	if not web:mat.set_shader_parameter("proximity_m",proximity)
	q.material=mat;return q
static func configure_pool(mm:MultiMesh,capacity:int,mesh:Mesh)->void:
	mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true
	mm.mesh=mesh;mm.instance_count=capacity;mm.visible_instance_count=0
static func write(mm:MultiMesh,index:int,position:Vector3,velocity:Vector3,width:float,length:float,tint:Color,frame:int,granular_supplement:=false)->void:
	var axis:=velocity.normalized() if velocity.length_squared()>.0001 else Vector3.UP
	var custom:=Color(axis.x*.5+.5,axis.y*.5+.5,axis.z*.5+.5,(float(posmod(frame,4))+(.80 if granular_supplement else .5))/4.)
	mm.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3(maxf(.0001,width),maxf(.0001,length),1.)),position))
	mm.set_instance_color(index,tint);mm.set_instance_custom_data(index,custom)
static func within_camera(camera:Camera3D,p:Vector3,radius:float,max_distance:float)->bool:
	if not is_instance_valid(camera):return true
	var local:=camera.to_local(p)
	if local.z>radius or local.length_squared()>max_distance*max_distance:return false
	if projected_area(camera,p,radius*2.,radius*2.)<.16:return false
	# Slight radius margin for sprites whose center is just outside frustum.
	var vertical:=tan(deg_to_rad(camera.fov)*.5)*maxf(.05,-local.z)
	var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
	return absf(local.y)<=vertical+radius and absf(local.x)<=vertical*aspect+radius
# Transparent screen footprint proxy in pixels^2, not measured GPU time.
static func projected_area(camera:Camera3D,p:Vector3,width:float,length:float)->float:
	if not is_instance_valid(camera):return 0.
	var depth:=maxf(.1,-camera.to_local(p).z)
	var fy:=camera.get_viewport().get_visible_rect().size.y/(2.*tan(deg_to_rad(camera.fov)*.5))
	return minf(width*length*(fy/depth)*(fy/depth),camera.get_viewport().get_visible_rect().size.x*camera.get_viewport().get_visible_rect().size.y)
