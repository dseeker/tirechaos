extends RefCounted
## Shared source-lens ownership and conservative camera-space subject fit.
## Never moves camera pose, physical bodies, game state, score or time.
var requested:=false
var configured:=false
var active:=false
var physical:CameraAttributesPhysical
var original:CameraAttributes
var baseline:CameraAttributesPhysical
var baseline_meter:=Vector4.ZERO
var optic:=CinematicLens.new()
var profile:="STOCK"
var frame_cap_mm:=0.0
var fallback:="not requested"
var subject_count:=0
var last_plan:Dictionary={}
static func supported(renderer:String,web:bool,physical_units:bool,headless:bool=false)->bool:
	return not web and physical_units and (renderer=="forward_plus" or headless)
func configure(cam:Camera3D,calibration:CameraAttributesPhysical,wanted:bool)->void:
	requested=wanted
	if not wanted:return
	var units:=bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
	if not supported(RenderingServer.get_current_rendering_method(),OS.has_feature("web"),units,DisplayServer.get_name()=="headless"):
		fallback="renderer/photometric capability";return
	if not is_instance_valid(cam) or not is_instance_valid(calibration):
		fallback="missing authored physical exposure";return
	# Do not steal a camera attribute from a future external camera backend.
	if cam.attributes!=null:
		fallback="camera attribute already owned";return
	original=cam.attributes
	baseline=calibration
	baseline_meter=Vector4(calibration.exposure_aperture,calibration.exposure_shutter_speed,calibration.exposure_sensitivity,calibration.exposure_multiplier)
	physical=calibration.duplicate() as CameraAttributesPhysical
	physical.frustum_near=cam.near;physical.frustum_far=cam.far
	configured=true;fallback="ready/stock framing"
func restore(cam:Camera3D,stock_fov:float,reason:String)->void:
	if not configured:return
	# Another camera backend may have acquired attributes. Never overwrite it.
	if active and cam.attributes==physical:
		cam.attributes=original
		cam.fov=stock_fov
	active=false;profile="STOCK";fallback=reason;subject_count=0;frame_cap_mm=0.0;last_plan.clear()
func _lens_cap(cam:Camera3D,subjects:Array[Dictionary])->float:
	# Conservative actual perspective sphere bounds on the already-existing
	# camera pose. 24mm sensor height, leave 14% framing margin. A subject
	# behind camera or outside safe optics yields original wider composition.
	if cam.keep_aspect!=Camera3D.KEEP_HEIGHT:return 0.0
	var size:=cam.get_viewport().get_visible_rect().size
	if size.x<=0. or size.y<=0.:return 0.0
	var aspect:=size.x/size.y
	var need_tan:=.001
	for row in subjects:
		var p:Vector3=cam.to_local(row.point)
		var r:float=float(row.radius)
		var depth:float=-p.z-r
		if not p.is_finite() or not is_finite(r) or depth<=cam.near+.04:return 0.0
		need_tan=maxf(need_tan,maxf((absf(p.y)+r)/depth,(absf(p.x)+r)/(depth*aspect))/.86)
	return 12.0/need_tan
## Read-only generic decision uses actual caller-provided geometry and the
## existing physical camera pose. Pure planner can be exercised headless;
## actual binding is gated separately by the native scene's real overlay.
func plan_subjects(cam:Camera3D,view:int,subjects:Array[Dictionary],target:Vector3,strength:float,requested_mm:Array[float],labels:Array[String],allow_selective:bool)->Dictionary:
	if not is_instance_valid(cam) or subjects.is_empty() or not target.is_finite() or view not in [0,1,2] or requested_mm.size()!=3 or labels.size()!=4:
		return {"safe":false,"reason":"missing real subject or lens policy"}
	var cap:=_lens_cap(cam,subjects)
	var mm:=requested_mm[view]
	var floor_mm:=18.0 if view==0 else 24.0
	if not is_finite(cap) or cap<floor_mm:return {"safe":false,"reason":"original wide framing retained for actual subject fit","cap_mm":cap}
	var target_mm:=minf(mm,cap)
	var deep:=view!=2 or not allow_selective or target_mm<45.0
	var label:=labels[view] if view!=2 else labels[2 if deep else 3]
	var n:=9.0 if deep else lerpf(9.0,3.0,clampf(strength,0.0,1.0))
	var depth:=maxf(.25,-cam.to_local(target).z)
	return {"safe":true,"cap_mm":cap,"target_mm":target_mm,"deep":deep,"label":label,"aperture_f":n,"depth_m":depth,"subject_count":subjects.size()}
func eligible(cam:Camera3D,rolling:bool,enabled:bool,strength:float,stock_fov:float)->bool:
	if not configured:return false
	if not rolling or not enabled or strength<=.001:
		restore(cam,stock_fov,"ready/result, comfort, low tier or scene L");return false
	if cam.attributes!=original and cam.attributes!=physical:
		restore(cam,stock_fov,"another camera attribute owner");return false
	return true
func apply_candidate(cam:Camera3D,dt:float,view:int,stock_fov:float,candidate:Dictionary)->String:
	if not candidate.safe:
		restore(cam,stock_fov,str(candidate.reason));return ""
	var cap:float=candidate.cap_mm
	var target_mm:float=candidate.target_mm
	var deep:bool=candidate.deep
	var label:String=candidate.label
	var n:float=candidate.aperture_f
	var depth:float=candidate.depth_m
	var fresh:=not active
	if fresh:cam.attributes=physical
	# Returning to original action-wide restores exact focal geometry.
	# Other manual shots ease through actual lenses and diopter focus.
	optic.step(dt,physical,target_mm,n,depth,deep,label,fresh or view==0)
	if optic.focal_mm>cap:
		if cap>=24.0:optic.fit_focal_cap(cap)
		else:optic.step(0.0,physical,target_mm,n,depth,deep,label,true)
	cam.fov=optic.fov_degrees()
	active=true;profile=label;fallback="";frame_cap_mm=cap;subject_count=int(candidate.subject_count)
	last_plan=candidate.duplicate(true)
	return label
func snapshot(cam:Camera3D)->Dictionary:
	return {"requested":requested,"configured":configured,"active":active and cam.attributes==physical,"profile":profile,"fallback":fallback,"frame_cap_mm":frame_cap_mm,"subject_count":subject_count,"plan":last_plan.duplicate(true),"physical":optic.snapshot() if active else {},"actual_camera_fov":cam.fov,"authored_ev":log(baseline.exposure_aperture*baseline.exposure_aperture*baseline.exposure_shutter_speed*100.0/maxf(baseline.exposure_sensitivity,.01))/log(2.0) if is_instance_valid(baseline) else 0.0,"authored_resource_unchanged":not is_instance_valid(baseline) or (physical!=baseline and baseline_meter==Vector4(baseline.exposure_aperture,baseline.exposure_shutter_speed,baseline.exposure_sensitivity,baseline.exposure_multiplier))}
