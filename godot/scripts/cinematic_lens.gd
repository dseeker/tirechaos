class_name CinematicLens
extends RefCounted
## Physical camera state in millimeters, f-stops and metres. CameraAttributes
## computes actual depth of field; the director synchronizes its practical
## Camera3D FOV to the engine's physical focal length (manual QA camera poses
## can still set an inspection FOV separately).
const COC_MM:=0.03 # Conventional full-frame circle of confusion for estimates.
var physical: CameraAttributesPhysical
var focal_mm:=24.0
var aperture:=8.0
var focus_m:=2.5
var target_mm:=24.0
var target_aperture:=8.0
var target_focus_m:=2.5
var subject_depth_m:=8.0
var deep:=true
var profile:="LAUNCH_WIDE"
var elapsed_real:=0.0
var base_aperture:=8.0
var base_shutter:=250.0
var base_iso:=100.0
var base_multiplier:=1.0

func bind(attributes: CameraAttributesPhysical) -> bool:
	if not is_instance_valid(attributes): return false
	if physical==attributes: return false
	physical=attributes
	# All six outdoor stages are calibrated in photometric units. Use
	# their fixed metered EV instead of adapting to bright-sky/ground
	# proportions on every cut (which causes visible exposure pumping).
	physical.auto_exposure_enabled=false
	# Preserve the calibrated lighting profile for this particular stage. Do
	# not rebase on a modified aperture when a player retries the same stage.
	base_aperture=physical.exposure_aperture
	base_shutter=physical.exposure_shutter_speed
	base_iso=physical.exposure_sensitivity
	base_multiplier=physical.exposure_multiplier
	return true

static func hyperfocal_m(mm: float,n: float) -> float:
	return (mm*mm/(maxf(n,0.5)*COC_MM)+mm)*0.001

static func dof_limits(mm: float,n: float,focus: float) -> Vector2:
	# Thin-lens estimates, not the renderer's exact pixel-kernel boundaries.
	var h:=hyperfocal_m(mm,n)
	var f:=mm*.001
	var optical_h:=h-f
	var near_limit:=optical_h*focus/maxf(.001,optical_h+focus-f)
	var far_denom:=optical_h-focus+f
	# Trace -1 means far limit at infinity, avoiding nonfinite JSON values.
	return Vector2(near_limit,optical_h*focus/far_denom if far_denom>.002 else -1.0)

static func fov_for_mm(mm: float) -> float:
	return rad_to_deg(2.0*atan(12.0/maxf(mm,1.0))) # Godot 24mm sensor height.

func step(real_dt: float,attributes: CameraAttributesPhysical,mm: float,n: float,depth: float,wide: bool,label:String,snap:bool=false) -> void:
	var new_stage:=bind(attributes)
	if not is_instance_valid(physical): return
	var dt:=clampf(real_dt,0.0,.12)
	elapsed_real+=dt
	profile=label
	deep=wide
	target_mm=clampf(mm,18.0 if "SKATE" in label or label=="IMPACT_TIRE_HANDOFF" else 24.0,80.0)
	var film_focus:=FilmLookPolicy.current_focus_strength()
	target_aperture=clampf(FilmLookPolicy.focus_aperture(n,mm,wide,label,film_focus>.001,film_focus),2.0,16.0)
	subject_depth_m=clampf(depth,.25,650.0)
	var desired_h:=hyperfocal_m(target_mm,target_aperture)
	# At wide angles, focus at hyperfocal distance for maximum landscape
	# sharpness. Terrain camera compression can move the tire unusually close:
	# pull the rack just enough to keep it inside the near focus envelope.
	target_focus_m=minf(desired_h,subject_depth_m*1.72) if wide else subject_depth_m
	target_focus_m=maxf(.25,target_focus_m)
	var lens_alpha:=1.0-exp(-dt*8.6)
	var focus_rate:=10.0 if not wide else 6.0
	if not wide and film_focus>.001:
		# Gentle racks between subjects, but a large real subject-depth error
		# must catch up quickly so the physical tire remains sharp.
		var diopter_error:=absf(1.0/maxf(.25,focus_m)-1.0/target_focus_m)
		focus_rate=lerpf(7.5,14.0,smoothstep(.065,.30,diopter_error))
	var focus_alpha:=1.0-exp(-dt*focus_rate)
	if snap or new_stage:
		focal_mm=target_mm
		aperture=target_aperture
		focus_m=target_focus_m
	else:
		# Ease focal length and f-stop logarithmically; rack focus in diopters,
		# because equal distance steps do not correspond to equal focus motion.
		focal_mm=exp(lerpf(log(focal_mm),log(target_mm),lens_alpha))
		aperture=exp(lerpf(log(aperture),log(target_aperture),lens_alpha))
		focus_m=1.0/lerpf(1.0/maxf(.25,focus_m),1.0/target_focus_m,focus_alpha)
	_apply()

# An explicit optical safety cap for a temporarily oversized real tire.
# Keep the authored target/aperture/EV intact, so normal easing resumes.
func fit_focal_cap(max_mm:float)->void:
	focal_mm=minf(focal_mm,clampf(max_mm,24.0,80.0))
	_apply()

func _apply() -> void:
	if not is_instance_valid(physical): return
	physical.frustum_focal_length=focal_mm
	physical.frustum_focus_distance=focus_m
	physical.exposure_aperture=aperture
	# Godot's inverse shutter property is 1/N seconds. N²*shutter/ISO
	# stays at the calibrated stage value, so opening the aperture adds
	# bokeh without introducing an exposure flash or changing ISO.
	physical.exposure_shutter_speed=base_shutter*pow(base_aperture/aperture,2.0)
	physical.exposure_sensitivity=base_iso
	physical.exposure_multiplier=base_multiplier

func fov_degrees() -> float:
	return physical.get_fov() if is_instance_valid(physical) else fov_for_mm(focal_mm)

func ev100_equivalent() -> float:
	var shutter:=physical.exposure_shutter_speed if is_instance_valid(physical) else base_shutter
	return log(aperture*aperture*shutter*100.0/maxf(base_iso,.01))/log(2.0)

func snapshot() -> Dictionary:
	var limits:=dof_limits(focal_mm,aperture,focus_m)
	return {
		"profile":profile,"deep":deep,"real_clock":elapsed_real,
		"focal_mm":focal_mm,"target_focal_mm":target_mm,"aperture_f":aperture,"target_aperture_f":target_aperture,
		"focus_m":focus_m,"target_focus_m":target_focus_m,"subject_depth_m":subject_depth_m,
		"hyperfocal_m":hyperfocal_m(focal_mm,aperture),"estimated_dof_near_m":limits.x,"estimated_dof_far_m":limits.y,
		"shutter_inverse_s":physical.exposure_shutter_speed if is_instance_valid(physical) else base_shutter,
		"iso":base_iso,"auto_exposure":physical.auto_exposure_enabled if is_instance_valid(physical) else false,"exposure_multiplier":base_multiplier,"stage_ev100":log(base_aperture*base_aperture*base_shutter*100.0/maxf(base_iso,.01))/log(2.0),
		"ev100":ev100_equivalent(),"fov":fov_degrees()
	}

func restore(data: Dictionary,attributes: CameraAttributesPhysical) -> void:
	bind(attributes)
	profile=str(data.profile)
	deep=bool(data.deep)
	elapsed_real=float(data.real_clock)
	focal_mm=float(data.focal_mm)
	target_mm=float(data.target_focal_mm)
	aperture=float(data.aperture_f)
	target_aperture=float(data.target_aperture_f)
	focus_m=float(data.focus_m)
	target_focus_m=float(data.target_focus_m)
	subject_depth_m=float(data.subject_depth_m)
	_apply()
