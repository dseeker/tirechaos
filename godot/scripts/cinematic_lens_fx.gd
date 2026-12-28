class_name CinematicLensFX
extends CanvasLayer
## Scene-only optical pass. The HUD is on layer 1 (settings on 100), so
## controls remain crisp and undistorted. No physics writes or time-scale
## changes. Sun visibility samples real collision geometry in physics ticks.
const PHOTO_DUST_MASK:="res://assets/camera_optics/photographic_sensor_dust_mask.png"
const SUN_SAMPLE_PERIOD:=.10
const SUN_QUERY_DISTANCE:=1800.0
const TERRAIN_PROBE_DISTANCES:=[24.0,64.0,128.0,256.0,512.0,1024.0,1800.0]
var rect: ColorRect
var material: ShaderMaterial
var allowed:=true
var amount:=0.0
var distortion:=0.0
var flare:=0.0
var dirt:=0.0
var photographic_dust_mask:Texture2D
var photographic_dust_active:=false
var photographic_dust_strength:=0.0
var quality_tier:=0
var sun_uv:=Vector2(-2.0,-2.0)
var sun_clear_fraction:=0.0
var sun_probe_count:=0
var sun_probe_clock:=0.0
var sun_camera: Camera3D
var sun_world: Node3D
var sun_terrain:Node3D
var sun_light: DirectionalLight3D
var sun_source_searched:=false
var reduced_backend:=false
var last_profile:=""
var sun_tint:=Color(1.0,.90,.76)
var target_distortion:=0.0
var target_fringe:=0.0
var target_flare:=0.0
var film_grade_strength:=0.0
var film_grade_override:float=-1.0
var film_motion:FilmVelocityBlur
var motion_camera:Camera3D
var original_compositor:Compositor
var assigned_compositor:Compositor
var motion_pose:=Transform3D.IDENTITY
var motion_profile:=""
var motion_fov:=0.0
var motion_warmup:=0
var motion_override:float=-1.0

func _ready() -> void:
	layer=0
	rect=ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.focus_mode=Control.FOCUS_NONE
	material=ShaderMaterial.new()
	material.shader=preload("res://shaders/lens_fringe.gdshader")
	# Default/reduced tiers keep the existing inexpensive procedural path.
	if photographic_dust_requested(OS.get_cmdline_user_args()) and not WebProfile.compatibility():
		if ResourceLoader.exists(PHOTO_DUST_MASK):
			photographic_dust_mask=load(PHOTO_DUST_MASK) as Texture2D
			if photographic_dust_mask!=null:material.set_shader_parameter("photographic_dust_mask",photographic_dust_mask)
	rect.material=material
	add_child(rect)
	# Anchoring after parenting also covers resized/letterboxed viewports.
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.hide()
	set_physics_process(false)

# Independent review flag; optical comfort and scene L still take precedence.
static func photographic_dust_requested(args:PackedStringArray)->bool:
	return "--camera-photographic-dust" in args and not "--no-camera-photographic-dust" in args

static func response(mm:float, intensity:float, tier:int, compatibility:bool, profile:String)->Vector2:
	if tier<=0 or intensity<=.001 or profile=="LAUNCH_WIDE":return Vector2.ZERO
	var focal:=clampf(mm,18.0,95.0)
	var contrast:=smoothstep(25.0,68.0,focal)
	# Inverse Brown radial mapping: wider glass barrel, telephoto mild
	# pincushion. Sign and upper bounds are intentionally lens-like.
	var warp:=lerpf(.016,-.007,contrast)
	var fringe:=lerpf(.0014,.0020,contrast)
	if "SKATE" in profile:warp=.023;fringe=.0015
	var budget:=.55 if compatibility or tier==1 else 1.0
	return Vector2(warp,fringe)*clampf(intensity,0.0,1.0)*budget

static func projected_sun(cam:Camera3D, direction:Vector3)->Vector2:
	if not is_instance_valid(cam) or direction.length_squared()<.001:return Vector2(-2.0,-2.0)
	var point:=cam.global_position+direction.normalized()*100.0
	if cam.is_position_behind(point):return Vector2(-2.0,-2.0)
	var viewport_size:=cam.get_viewport().get_visible_rect().size
	if viewport_size.x<=0.0 or viewport_size.y<=0.0:return Vector2(-2.0,-2.0)
	return cam.unproject_position(point)/viewport_size

static func on_sensor(uv:Vector2)->bool:
	return uv.x>=0.0 and uv.x<=1.0 and uv.y>=0.0 and uv.y<=1.0

func _set_source(cam:Camera3D, world:Node3D, terrain:Node3D=null)->void:
	var measured_terrain:=terrain if is_instance_valid(terrain) else world
	if cam!=sun_camera or world!=sun_world or measured_terrain!=sun_terrain:
		sun_camera=cam
		sun_world=world
		sun_terrain=measured_terrain
		sun_light=null
		sun_source_searched=false
		sun_clear_fraction=0.0
		sun_probe_clock=0.0
	if not sun_source_searched and is_instance_valid(world):
		sun_source_searched=true
		for child in world.get_children():
			if child is DirectionalLight3D:
				sun_light=child
				break
		# Standalone modes may hold the actual sun below a lighting root.
		if not is_instance_valid(sun_light):
			var lights:=world.find_children("*","DirectionalLight3D",true,false)
			if not lights.is_empty():sun_light=lights[0] as DirectionalLight3D

# Use actual source light orientation, not a screen-fixed flare or sky colour.
# Broad/overcast fixtures have no hard solar disk and consequently no ghosts.
func direct_sun_strength()->float:
	if not is_instance_valid(sun_light) or not sun_light.is_visible_in_tree() or sun_light.light_energy<=.0:return 0.0
	var disk:=1.0-smoothstep(1.0,3.8,sun_light.light_angular_distance)
	var physical_units:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
	var power:=clampf(sun_light.light_intensity_lux/70000.0,0.0,1.0) if physical_units else clampf(sun_light.light_energy/.9,0.0,1.0)
	return disk*power

func _terrain_clear(origin:Vector3, direction:Vector3)->bool:
	# Distant streamed terrain can extend beyond currently resident bodies.
	# Consider only the world’s real terrain envelope; no inferred terrain
	# outside its measured/authored physical domain.
	if not is_instance_valid(sun_terrain) or not sun_terrain.has_method("height"):return true
	var bounds:Array=sun_terrain.call("physical_bounds") if sun_terrain.has_method("physical_bounds") else []
	var has_outside:=sun_terrain.has_method("outside_map")
	if bounds.size()!=4 and not has_outside:return true
	var distances:Array=TERRAIN_PROBE_DISTANCES.duplicate()
	if is_instance_valid(sun_camera) and sun_camera.far>2500.0:distances.append_array([2800.0,4300.0])
	for dist:float in distances:
		var p:=origin+direction*dist
		if bounds.size()==4 and (p.x<float(bounds[0]) or p.x>float(bounds[1]) or p.z<float(bounds[2]) or p.z>float(bounds[3])):continue
		if has_outside and bool(sun_terrain.call("outside_map",p)):continue
		if float(sun_terrain.call("height",p.x,p.z))>p.y+1.5:return false
	return true

func probe_sun()->float:
	# Called during physics ticks; also used by the controlled QA fixture at
	# physics-frame boundaries with an actual static blocker.
	sun_probe_count=0
	if not allowed or quality_tier<=0 or not is_instance_valid(sun_camera) or direct_sun_strength()<=.001:
		sun_clear_fraction=0.0;return sun_clear_fraction
	var direction:=sun_light.global_basis.z.normalized()
	if not on_sensor(projected_sun(sun_camera,direction)):
		sun_clear_fraction=0.0;return sun_clear_fraction
	var space:=sun_camera.get_world_3d().direct_space_state
	if space==null:
		sun_clear_fraction=0.0;return sun_clear_fraction
	var radius:=tan(deg_to_rad(maxf(.1,sun_light.light_angular_distance)*.5))
	var right:=sun_camera.global_basis.x
	var dirs:Array[Vector3]=[direction]
	if quality_tier>=2 and not reduced_backend:
		dirs.append((direction+right*radius).normalized())
		dirs.append((direction-right*radius).normalized())
	var visible_count:=0
	for d:Vector3 in dirs:
		var origin:=sun_camera.global_position+d*maxf(.08,sun_camera.near)
		var query:=PhysicsRayQueryParameters3D.create(origin,origin+d*SUN_QUERY_DISTANCE,0xffffffff)
		query.collide_with_areas=false
		query.hit_from_inside=true
		sun_probe_count+=1
		if space.intersect_ray(query).is_empty() and _terrain_clear(origin,d):visible_count+=1
	sun_clear_fraction=float(visible_count)/float(dirs.size())
	return sun_clear_fraction

func _physics_process(delta:float)->void:
	sun_probe_clock-=delta/maxf(Engine.time_scale,.01)
	if sun_probe_clock<=0.0:
		sun_probe_clock=SUN_SAMPLE_PERIOD
		probe_sun()

func _detach_motion()->void:
	if is_instance_valid(film_motion):film_motion.configure(0.0,12.0)
	if is_instance_valid(motion_camera) and motion_camera.compositor==assigned_compositor:motion_camera.compositor=original_compositor
	motion_camera=null;film_motion=null;assigned_compositor=null;original_compositor=null
	motion_profile="";motion_warmup=0

func _exit_tree()->void:_detach_motion()

func _refresh_motion(dt:float,profile:String,cam:Camera3D,world:Node3D,intensity:float,compatibility:bool)->void:
	var requested:=FilmLookPolicy.request("motion") or motion_override>=0.0
	var eligible:=requested and is_instance_valid(cam) and not get_tree().paused and RenderingServer.get_current_rendering_method()=="forward_plus" and FilmLookPolicy.compatible_motion(compatibility,quality_tier,intensity,false,profile)
	if not eligible:_detach_motion();return
	if motion_camera!=cam or not is_instance_valid(film_motion):
		_detach_motion()
		motion_camera=cam;original_compositor=cam.compositor
		# Retain any existing camera or authored world compositor effects.
		var existing:=original_compositor
		if existing==null and is_instance_valid(world):
			for env in world.find_children("*","WorldEnvironment",true,false):
				if is_instance_valid(env.compositor):existing=env.compositor;break
		assigned_compositor=Compositor.new()
		var effects:Array[CompositorEffect]=[]
		if existing!=null:effects.assign(existing.compositor_effects)
		film_motion=FilmVelocityBlur.new();effects.append(film_motion)
		assigned_compositor.compositor_effects=effects
		cam.compositor=assigned_compositor
		motion_pose=cam.global_transform;motion_fov=cam.fov;motion_profile=profile;motion_warmup=2
	var cut:=motion_profile!=profile or motion_pose.origin.distance_to(cam.global_position)>5.0 or motion_pose.basis.get_rotation_quaternion().angle_to(cam.global_basis.get_rotation_quaternion())>deg_to_rad(20.0) or absf(motion_fov-cam.fov)>9.0
	motion_pose=cam.global_transform;motion_fov=cam.fov;motion_profile=profile
	if cut:motion_warmup=2
	# Fixed nominal 1/120s exposure, expressed as a fraction of actual
	# frame duration; bounded in low/high-FPS cases and across camera cuts.
	var span:=clampf((1.0/120.0)/maxf(dt,1.0/240.0),.08,.75)*clampf(intensity,0.0,1.0)
	if motion_override>=0.0:span*=motion_override
	if motion_warmup>0:motion_warmup-=1;span=0.0
	film_motion.configure(span,16.0 if quality_tier>=3 else 12.0)

func clear()->void:
	_detach_motion()
	amount=0.0
	distortion=0.0
	flare=0.0
	dirt=0.0
	photographic_dust_strength=0.0
	photographic_dust_active=false
	if is_instance_valid(material):
		material.set_shader_parameter("photographic_dust_active",false)
		material.set_shader_parameter("photographic_dust_strength",0.0)
	target_distortion=0.0
	target_fringe=0.0
	target_flare=0.0
	film_grade_strength=0.0
	sun_clear_fraction=0.0
	sun_probe_count=0
	sun_probe_clock=0.0
	set_physics_process(false)
	if is_instance_valid(rect):rect.hide()

func refresh(dt:float, profile:String, enabled:bool=true, intensity:float=1.0, cam:Camera3D=null, world:Node3D=null, tier:int=2, compatibility:bool=false, terrain:Node3D=null)->void:
	if not is_instance_valid(rect):return
	last_profile=profile
	quality_tier=clampi(tier,0,3)
	reduced_backend=compatibility or quality_tier==1
	if not allowed or not enabled or quality_tier==0 or intensity<=.001 or profile=="LAUNCH_WIDE":
		clear();return
	_set_source(cam,world,terrain)
	var mm:=24.0
	if cam is DescentCamera:mm=cam.lens.focal_mm
	elif is_instance_valid(cam):mm=12.0/tan(deg_to_rad(maxf(2.0,cam.fov)*.5))
	var optics:=response(mm,intensity,quality_tier,compatibility,profile)
	target_distortion=optics.x
	target_fringe=optics.y
	var alpha:=1.0-exp(-clampf(dt,0.0,.12)*8.0)
	distortion=lerpf(distortion,target_distortion,alpha)
	amount=lerpf(amount,target_fringe,alpha)
	target_flare=0.0
	sun_uv=Vector2(-2.0,-2.0)
	if is_instance_valid(sun_light) and is_instance_valid(cam):
		sun_uv=projected_sun(cam,sun_light.global_basis.z)
		if on_sensor(sun_uv):
			var edge:=minf(minf(sun_uv.x,1.0-sun_uv.x),minf(sun_uv.y,1.0-sun_uv.y))
			var sensor_fade:=smoothstep(0.0,.065,edge)
			target_flare=direct_sun_strength()*sun_clear_fraction*sensor_fade*clampf(intensity,0.0,1.0)*(.46 if reduced_backend else 1.0)
			# Actual stage colour-temperature, with restrained warm/cool tint.
			var daylight:=smoothstep(3500.0,6700.0,sun_light.light_temperature)
			sun_tint=Color(1.0,.75,.49).lerp(Color(.90,.96,1.0),daylight)
	# If source leaves the frame, suppress immediately rather than slide
	# the last flare across the picture. Occlusion transitions ease briefly.
	flare=lerpf(flare,target_flare,1.0-exp(-clampf(dt,0.0,.12)*12.0)) if on_sensor(sun_uv) else 0.0
	dirt=flare*.045 if not reduced_backend else 0.0
	photographic_dust_active=not reduced_backend and is_instance_valid(photographic_dust_mask) and RenderingServer.get_current_rendering_method()=="forward_plus"
	# Do not leave photo contamination glowing during eased flare occlusion.
	# The previous procedural expression remains unchanged when not opted in.
	photographic_dust_strength=minf(flare,target_flare)*.034 if photographic_dust_active else 0.0
	set_physics_process(is_instance_valid(sun_light) and on_sensor(sun_uv) and direct_sun_strength()>.001)
	if not on_sensor(sun_uv):
		sun_clear_fraction=0.0
		sun_probe_clock=0.0
	_refresh_motion(dt,profile,cam,world,intensity,compatibility)
	film_grade_strength=FilmLookPolicy.grade_strength(intensity,quality_tier,compatibility,FilmLookPolicy.request("grade") or film_grade_override>=0.0,true)
	if film_grade_override>=0.0:film_grade_strength*=film_grade_override
	material.set_shader_parameter("film_grade_strength",film_grade_strength)
	material.set_shader_parameter("strength",amount)
	material.set_shader_parameter("distortion",distortion)
	material.set_shader_parameter("sun_uv",sun_uv)
	material.set_shader_parameter("sun_strength",flare)
	material.set_shader_parameter("sun_tint",sun_tint)
	material.set_shader_parameter("dirt_strength",dirt)
	material.set_shader_parameter("photographic_dust_active",photographic_dust_active)
	material.set_shader_parameter("photographic_dust_strength",photographic_dust_strength)
	material.set_shader_parameter("reduced_backend",reduced_backend)
	rect.visible=absf(distortion)+amount+flare+film_grade_strength>.00008

func snapshot()->Dictionary:
	var result:Dictionary={"profile":last_profile,"visible":is_instance_valid(rect) and rect.visible,"distortion":distortion,"fringe":amount,"flare":flare,"dirt":dirt,"target_distortion":target_distortion,"target_fringe":target_fringe,"target_flare":target_flare,"sun_uv":[sun_uv.x,sun_uv.y],"sun_clear_fraction":sun_clear_fraction,"sun_probes":sun_probe_count,"tier":quality_tier,"reduced_backend":reduced_backend,"film_grade_strength":film_grade_strength,"film_motion":film_motion.snapshot() if is_instance_valid(film_motion) else {}}
	# Keep legacy/default and explicit-negative telemetry unchanged.
	if is_instance_valid(photographic_dust_mask):
		result["photographic_dust_active"]=photographic_dust_active
		result["photographic_dust_strength"]=photographic_dust_strength
	return result

# Shared installation/settings contract for visual-only standalone controllers.
# Explicit renderer defaults and command-line overrides remain deterministic.
static func default_enabled(compatibility:bool,args:PackedStringArray)->bool:
	if "--no-lens-effects" in args:return false
	if "--lens-effects" in args:return true
	return not compatibility

static func create_for_scene(owner:Node)->CinematicLensFX:
	if DisplayServer.get_name()=="headless":return null
	var fx:=CinematicLensFX.new()
	fx.allowed=default_enabled(WebProfile.compatibility(),OS.get_cmdline_user_args())
	owner.add_child(fx)
	return fx

func toggle_scene()->void:
	allowed=not allowed
	if not allowed:clear()

func refresh_scene(dt:float,profile:String,cam:Camera3D,light_root:Node3D=null,terrain:Node3D=null,quality_cap:int=3)->void:
	var settings:=get_node_or_null("/root/PlayerSettings")
	var values:Dictionary=settings.values if is_instance_valid(settings) else {}
	var tier:=mini(quality_cap,int(values.get("quality",2)))
	if "--low-quality" in OS.get_cmdline_user_args():tier=0
	var intensity:=clampf(float(values.get("lens_strength",1.0)),0.0,1.0)
	var enabled:=allowed and not bool(values.get("reduce_motion",false))
	refresh(dt,profile,enabled,intensity,cam,light_root,tier,WebProfile.compatibility(),terrain)

# Several standalone course palettes deliberately retain a legacy authored
# key direction that does not match their HDR sun. Do not invent a ghost
# there: only the verified source-aligned lighting candidate can emit solar
# flare. The rest of the lens response still applies to actual rolling views.
static func aligned_standalone_light(owner:Node3D)->Node3D:
	for child in owner.get_children():
		if child is WorldEnvironment and bool(child.get_meta(StandaloneModeLighting.SOURCE_ALIGNED_META,false)):return owner
	return null
