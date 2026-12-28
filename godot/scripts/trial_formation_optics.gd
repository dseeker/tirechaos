extends RefCounted
## Pure optional optics for existing manual Formation. No body, pose, score, or time changes.
const FLAG:="--trial-formation-optics"
const NEGATIVE:="--no-trial-formation-optics"
const WIDE_FOV:=65.0
const DETAIL_MM:=50.0
const BASE_WIDE_MM:=12.0/tan(deg_to_rad(WIDE_FOV*.5))
var active:=false
var camera:Camera3D
var saved_attributes:CameraAttributes
var physical:CameraAttributesPhysical
var focal_mm:=BASE_WIDE_MM
var aperture:=8.0
var focus_m:=2.5
var base_fov:=WIDE_FOV
var base_aperture:=8.0
var base_shutter:=250.0
var base_iso:=100.0
var last:Dictionary={}
static func requested(args:PackedStringArray)->bool:
	return FLAG in args and not NEGATIVE in args
static func eligible(enabled:bool,scene_l:bool,quality:int,strength:float,reduced:bool,rolling:bool,formation:bool)->bool:
	return enabled and scene_l and quality>=2 and strength>.001 and not reduced and rolling and formation
static func intent(elapsed:float,elevation:float,strength:float)->float:
	var near_cycle:=.5+.5*cos(elapsed*TAU/8.5)
	return smoothstep(.18,.88,near_cycle)*lerpf(1.,.15,smoothstep(24.,55.,elevation))*clampf(strength,0.,1.)
static func cap_mm(cam:Camera3D,center:Vector3,radius:float,width:float)->float:
	var size:=cam.get_viewport().get_visible_rect().size
	if size.x<=0. or size.y<=0.:return 0.
	var q:=cam.to_local(center);var extent:=maxf(.08,sqrt(radius*radius+width*width*.25)*1.08);var depth:=-q.z-extent
	if depth<cam.near*1.03:return 0.
	return minf(.40*24.*depth/(absf(q.y)+extent),.42*24.*(size.x/size.y)*depth/(absf(q.x)+extent))
func restore()->void:
	if active and is_instance_valid(camera):
		if is_instance_valid(physical) and camera.attributes==physical:camera.attributes=saved_attributes
		camera.fov=base_fov
	active=false;camera=null;physical=null;saved_attributes=null;last.clear()
func _bind(cam:Camera3D,source:CameraAttributesPhysical,native:bool)->bool:
	if active and cam==camera and native==is_instance_valid(physical):return true
	restore()
	if native and not is_instance_valid(source):return false
	camera=cam;saved_attributes=cam.attributes;base_fov=cam.fov;focal_mm=12./tan(deg_to_rad(base_fov*.5));base_aperture=8.;base_shutter=250.;base_iso=100.
	if native:
		physical=source.duplicate() as CameraAttributesPhysical;base_aperture=physical.exposure_aperture;base_shutter=physical.exposure_shutter_speed;base_iso=physical.exposure_sensitivity
		physical.frustum_near=cam.near;physical.frustum_far=cam.far;physical.auto_exposure_enabled=false
		physical.frustum_focal_length=focal_mm
		cam.attributes=physical
	aperture=base_aperture;focus_m=2.5;active=true
	return true
func step(cam:Camera3D,source:CameraAttributesPhysical,native:bool,subject:Vector3,radius:float,width:float,seconds:float,elevation:float,strength:float,dt:float)->void:
	var limit:=cap_mm(cam,subject,radius,width)
	# If actual pose is already a cropped or near-plane shot, don't narrow or
	# move it to hide the failure. Preserve the existing Formation baseline.
	if limit<BASE_WIDE_MM or not _bind(cam,source,native):
		restore();return
	var detail:=intent(seconds,elevation,strength)
	var goal:=minf(lerpf(BASE_WIDE_MM,DETAIL_MM,detail),limit)
	var ease:=1.-exp(-clampf(dt,0.,.1)*8.6)
	focal_mm=minf(limit,exp(lerpf(log(focal_mm),log(goal),ease)))
	var target_aperture:=lerpf(9.,3.5,detail)
	aperture=exp(lerpf(log(aperture),log(target_aperture),ease))
	var depth:=maxf(.25,-cam.to_local(subject).z)
	var wide:=detail<.22
	var focus:=minf(CinematicLens.hyperfocal_m(focal_mm,aperture),depth*1.72) if wide else depth
	focus_m=1./lerpf(1./maxf(.25,focus_m),1./maxf(.25,focus),1.-exp(-clampf(dt,0.,.1)*10.))
	if is_instance_valid(physical):
		physical.frustum_focal_length=focal_mm;physical.frustum_focus_distance=focus_m;physical.exposure_aperture=aperture
		physical.exposure_shutter_speed=base_shutter*pow(base_aperture/aperture,2.0)
		physical.exposure_sensitivity=base_iso
		cam.fov=physical.get_fov()
	else:cam.fov=CinematicLens.fov_for_mm(focal_mm)
	last={"active":true,"native_physical":is_instance_valid(physical),"focal_mm":focal_mm,"aperture_f":aperture if native else 0.,"focus_m":focus_m if native else 0.,"cap_mm":limit,"wide":wide,"fov":cam.fov,"physical_focus_available":native}
