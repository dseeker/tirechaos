class_name FormationOpticPolicy
extends RefCounted
## Optional cinema lens choreography for manual Formation only. Existing
## physical camera pose/solver/score stays authoritative; only focal length,
## f-stop, focus and a conservative framing cap affect the camera output.
## Source: Godot 4.8 CameraAttributesPhysical (24mm vertical sensor/FOV;
## actual DOF is Forward+/Mobile, not Compatibility).
## https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html
const FLAG:="--camera-formation-optics"
const OFF_FLAG:="--no-camera-formation-optics"
const WIDE_MM:=28.0
const DETAIL_MM:=50.0
const WIDE_F:=9.0
const DETAIL_F:=3.5
const SENSOR_HEIGHT_MM:=24.0
# Actual stock envelopes: largest ratio of radius-plus-half-width to
# nominal radius is monster truck ~1.267 (all 15 reference profiles).
# 1.35 conservatively covers orientation, shoulder, and small deformation.
const BOUND_SCALE:=1.35
const SAFE_HALF_VERTICAL:=.40
const SAFE_HALF_HORIZONTAL:=.42

static func requested(reduced:bool,strength:float)->bool:
	var args:=OS.get_cmdline_user_args()
	return not reduced and strength>.001 and FLAG in args and not OFF_FLAG in args

static func intent(elapsed:float,elevation_deg:float,strength:float,native_portrait:bool=false)->Dictionary:
	# Match the existing real 8.5s Formation close/far excursion, and widen
	# the high orbital reveal instead of always pointing telephoto at dirt.
	var near_cycle:=.5+.5*cos(elapsed*TAU/8.5)
	var close_phase:=smoothstep(.18,.88,near_cycle)
	var low_reveal:=lerpf(1.0,.15,smoothstep(24.0,55.0,elevation_deg))
	var detail:=clampf(close_phase*low_reveal*clampf(strength,0.0,1.0),0.0,1.0)
	# Extend only the deliberate close end to portrait optics. Godot's
	# physical bokeh kernel has a small radius at 50mm/5m; stronger
	# aperture/70–75mm at the existing safe eye gives real depth separation.
	# Preserve the exact old wide and intermediate reveal response.
	var portrait:=smoothstep(.60,.99,detail) if native_portrait else 0.0
	return {"detail":detail,"mm":lerpf(WIDE_MM,DETAIL_MM,detail)+25.0*portrait,"aperture":lerpf(WIDE_F,DETAIL_F,detail)-.7*portrait,"wide":detail<.22}

static func geometric_cap(camera:Camera3D,subject:Vector3,radius:float)->float:
	var vp:=camera.get_viewport().get_visible_rect().size
	if vp.x<=0.0 or vp.y<=0.0:return 24.0
	var q:=camera.to_local(subject)
	var extent:=maxf(.08,radius)*BOUND_SCALE
	var nearest:=-q.z-extent
	if nearest<=camera.near*1.03:return 0.0
	# Conservative true-sphere projection using nearest possible depth,
	# not a radius-normalized target size or hidden camera position change.
	var vertical:=SAFE_HALF_VERTICAL*SENSOR_HEIGHT_MM*nearest/(absf(q.y)+extent)
	var horizontal:=SAFE_HALF_HORIZONTAL*SENSOR_HEIGHT_MM*(vp.x/vp.y)*nearest/(absf(q.x)+extent)
	return minf(vertical,horizontal)

static func apply(camera:Camera3D,lens:CinematicLens,physical:CameraAttributesPhysical,subject:Vector3,radius:float,elapsed:float,elevation_deg:float,strength:float,dt:float,snap:bool=false,prefix:String="FORMATION",sync_clip:bool=true)->Dictionary:
	if not is_instance_valid(physical):return {}
	var native_portrait:=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("web")
	var plan:=intent(elapsed,elevation_deg,strength,native_portrait)
	var raw_cap:=geometric_cap(camera,subject,radius)
	var recentered:=false
	# Only if even the existing safe wide floor cannot contain the tire
	# do we pan toward the real center. No zoom-to-common-size behavior.
	if raw_cap<24.0:
		var direction:=subject-camera.global_position
		if direction.length()>.1:
			camera.look_at(subject,Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)
			raw_cap=geometric_cap(camera,subject,radius);recentered=true
	var cap:=clampf(raw_cap,24.0,80.0)
	var target_mm:=minf(float(plan.mm),cap)
	var profile:=prefix+"_OPTIC_WIDE" if bool(plan.wide) else prefix+"_OPTIC_DETAIL"
	lens.step(dt,physical,target_mm,float(plan.aperture),maxf(.25,-camera.to_local(subject).z),bool(plan.wide),profile,snap)
	if sync_clip:
		physical.frustum_near=camera.near;physical.frustum_far=camera.far
	# Eased focal length can temporarily exceed today's actual safe cap.
	# Trim only that optical value (existing EV-preserving lens path).
	if lens.focal_mm>cap:lens.fit_focal_cap(cap)
	camera.fov=lens.fov_degrees()
	return {"active":true,"detail":plan.detail,"requested_mm":plan.mm,"actual_mm":lens.focal_mm,"actual_aperture":lens.aperture,"geometric_cap_mm":raw_cap,"conservative_frame_safe":raw_cap>=lens.focal_mm-.001,"recentered":recentered,"dof_renderer_available":RenderingServer.get_current_rendering_method()!="gl_compatibility","wide":plan.wide}
