class_name FixedCameraPresentation
extends RefCounted
## Independent actual 120Hz rig owner and current render-only Camera3D.
## Never write owner camera state from process interpolation; the live
## world/gameplay still references the actual canonical DescentCamera.
## Actual per-render poses are durable separate evidence, not normalized.
var proxy:Camera3D
var rig:DescentCamera
var proxy_exposure:CameraAttributesPhysical
var exposure_source:CameraAttributesPhysical
var previous:Dictionary={}
var current:Dictionary={}
var tick_count:=0
var render_count:=0
var pose_epoch:=0
var trace_file:FileAccess
var trace_path:=""
var trace_session:=0
# Closing a scene-owned evidence session is terminal. Do not truncate
# the original raw sidecar if late deferred lifecycle callbacks arrive.
var terminal_closed:=false
var render_probe:=SphereShape3D.new()
const ImpactFrame=preload("res://scripts/impact_framing.gd")
func _v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _t(t:Transform3D)->Array:return [_v(t.basis.x),_v(t.basis.y),_v(t.basis.z),_v(t.origin)]
func _trace_open(path:String,session:int)->void:
	if terminal_closed or path.is_empty() or trace_file!=null:return
	trace_path=path.get_basename()+".camera-render-order.jsonl"
	trace_file=FileAccess.open(trace_path,FileAccess.WRITE)
	if trace_file==null:
		push_error("Cannot open actual camera render trace: "+trace_path);return
	trace_session=session
	trace_file.store_line(JSON.stringify({"schema":1,"event":"session_start","session_index":session,"scope":"actual render-only Camera3D poses, raw cadence and independent fixed rig snapshots"}))
	trace_file.flush()
func _pose(owner:DescentCamera,exposure:CameraAttributesPhysical)->Dictionary:
	return {"transform":owner.global_transform,"fov":owner.fov,"focal_mm":owner.lens.focal_mm,"focus_m":owner.lens.focus_m,
		"aperture":exposure.exposure_aperture if is_instance_valid(exposure) else 8.,"shutter":exposure.exposure_shutter_speed if is_instance_valid(exposure) else 250.,
		"iso":exposure.exposure_sensitivity if is_instance_valid(exposure) else 100.,"multiplier":exposure.exposure_multiplier if is_instance_valid(exposure) else 1.,
		"near":owner.near,"far":owner.far,"shot":owner.shot,"profile":owner.lens.profile,
		"close_pair_active":owner.close_pair_render_active,"close_pair_required":owner.close_pair_render_required,"close_pair_points":owner.close_pair_render_points.duplicate(),
		"close_pair_tire_center":owner.close_pair_render_tire_center,"close_pair_tire_basis":owner.close_pair_render_tire_basis,"close_pair_tire_radius":owner.close_pair_render_tire_radius,"close_pair_tire_width":owner.close_pair_render_tire_width}
func _bind(owner:DescentCamera,exposure:CameraAttributesPhysical)->void:
	rig=owner
	if not is_instance_valid(proxy):
		proxy=Camera3D.new();proxy.name="ActualFixedCameraRenderView"
		owner.get_parent().add_child(proxy)
		proxy.environment=owner.environment
		proxy.compositor=owner.compositor
		proxy.projection=owner.projection
		proxy.keep_aspect=owner.keep_aspect
		proxy.cull_mask=owner.cull_mask
		proxy.h_offset=owner.h_offset;proxy.v_offset=owner.v_offset
		proxy.frustum_offset=owner.frustum_offset;proxy.size=owner.size
		# Explicit interpolation below is the sole render interpolation owner.
		proxy.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		proxy.make_current()
	if exposure_source!=exposure:
		exposure_source=exposure
		proxy_exposure=exposure.duplicate() as CameraAttributesPhysical if is_instance_valid(exposure) else null
		proxy.attributes=proxy_exposure
		reset_pose()
func prime_ready(owner:DescentCamera,exposure:CameraAttributesPhysical,path:String,session:int)->void:
	if terminal_closed:return
	# Actual existing scene READY initialization already produced this pose.
	# Mirror it synchronously before any first render; never advance the rig
	# or fabricate another physics tick during retry/tire selection.
	_bind(owner,exposure);_trace_open(path,session)
	pose_epoch+=1
	current=_pose(owner,exposure);previous=current
	_apply(1.)
func capture_tick(owner:DescentCamera,exposure:CameraAttributesPhysical,path:String,session:int)->void:
	if terminal_closed:return
	_bind(owner,exposure);_trace_open(path,session)
	var next:=_pose(owner,exposure)
	previous=current if not current.is_empty() else next
	current=next
	tick_count+=1
	# During actual physics callbacks any viewport camera consumer sees the
	# exact current actual canonical rig, never stale frame interpolation.
	_apply(1.)
func _apply(fraction:float)->void:
	if not is_instance_valid(proxy) or current.is_empty():return
	var a:=clampf(fraction,0.,1.)
	var p:Transform3D=previous.transform;var c:Transform3D=current.transform
	# Transform3D.interpolate_with decomposes/recomposes Basis even at 0/1.
	proxy.global_transform=p if a<=0. else (c if a>=1. else p.interpolate_with(c,a))
	proxy.near=float(current.near);proxy.far=float(current.far)
	var focal:=lerpf(float(previous.focal_mm),float(current.focal_mm),a)
	if is_instance_valid(proxy_exposure):
		var aperture:=lerpf(float(previous.aperture),float(current.aperture),a)
		var prev_ev_product:=pow(float(previous.aperture),2.)*float(previous.shutter)
		var next_ev_product:=pow(float(current.aperture),2.)*float(current.shutter)
		proxy_exposure.frustum_focal_length=focal
		proxy_exposure.frustum_focus_distance=lerpf(float(previous.focus_m),float(current.focus_m),a)
		proxy_exposure.exposure_aperture=aperture
		proxy_exposure.exposure_shutter_speed=lerpf(prev_ev_product,next_ev_product,a)/maxf(.001,aperture*aperture)
		proxy_exposure.exposure_sensitivity=lerpf(float(previous.iso),float(current.iso),a)
		proxy_exposure.exposure_multiplier=lerpf(float(previous.multiplier),float(current.multiplier),a)
		proxy_exposure.frustum_near=proxy.near;proxy_exposure.frustum_far=proxy.far
		proxy.fov=proxy_exposure.get_fov()
	else:proxy.fov=lerpf(float(previous.fov),float(current.fov),a)
	proxy.set_meta("irish_fixed_render_focal_mm",focal)
func _render_clearance(world:MountainWorld,subject:Vector3)->Dictionary:
	var state:Dictionary=rig.skate.snapshot() if is_instance_valid(rig) else {}
	var ready_pose:bool=String(current.profile)=="SKATE_READY" and bool(state.get("ready_primed",false))
	var applicable:=is_instance_valid(rig) and (((int(current.shot)==DescentCamera.Shot.SKATE or ready_pose) and bool(state.get("handheld",false))) or bool(current.get("close_pair_active",false)))
	if not applicable:return {"applicable":false,"sphere_clear":true,"envelope_clear":true}
	var eye:=proxy.global_position
	var floor:=rig.skate.handheld_floor(proxy,world,world.height,eye,subject)
	render_probe.radius=SkateCameraRig.HANDHELD_SPHERE_M
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=render_probe;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=7
	q.collide_with_bodies=true;q.collide_with_areas=false
	var sphere_clear:=proxy.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
	return {"applicable":true,"sphere_clear":sphere_clear,"envelope_clear":eye.y>=floor-.001,"eye_ground_envelope_margin_m":eye.y-floor}
func _render_close_pair_projection()->Dictionary:
	if not bool(current.get("close_pair_active",false)):return {"applicable":false,"full":true}
	var required:bool=current.get("close_pair_required",false)
	var center:Vector3=current.close_pair_tire_center
	var b:Basis=current.close_pair_tire_basis
	var radius:float=current.close_pair_tire_radius
	var width:float=current.close_pair_tire_width
	var tire:=ImpactFrame.projected(proxy,center,b,radius,width)
	var pair:Dictionary={}
	if required:
		pair=ImpactFrame.projected_pair(proxy,center,b,radius,width,current.close_pair_points)
	var full:bool=tire.full and (not required or bool(pair.get("full",false)))
	return {"applicable":true,"pair_required":required,"whole_tire_clear":tire.full,"whole_target_clear":bool(pair.get("whole_target_clear",false)) if required else false,"whole_pair_clear":bool(pair.get("full",false)) if required else false,"actual_target_point_count":current.close_pair_points.size(),"full":full}
func render(fraction:float,world:MountainWorld,subject:Vector3)->void:
	if terminal_closed:return
	if not is_instance_valid(proxy) or current.is_empty():return
	var applied:=clampf(fraction,0.,1.)
	_apply(applied)
	# Exact handheld source clearance, visual-only fail-safe: if interpolation
	# cuts a corner through actual terrain, use the actual current rig pose.
	# Never adjust canonical rig/subject or manufacture a new camera location.
	var clearance:=_render_clearance(world,subject)
	var framing:=_render_close_pair_projection()
	var fallback:=bool(clearance.applicable) and (not bool(clearance.sphere_clear) or not bool(clearance.envelope_clear))
	fallback=fallback or (bool(framing.applicable) and not bool(framing.full))
	if fallback:
		applied=1.
		_apply(applied)
		clearance=_render_clearance(world,subject)
		framing=_render_close_pair_projection()
	render_count+=1
	if trace_file!=null:
		var record:Dictionary={"event":"actual_camera_render","render_ordinal":render_count,"actual_engine_physics_tick":Engine.get_physics_frames(),
			"actual_engine_process_frame":Engine.get_process_frames(),"actual_monotonic_usec":Time.get_ticks_usec(),"actual_rig_tick":tick_count,"actual_pose_epoch":pose_epoch,"actual_interpolation_fraction":clampf(fraction,0.,1.),"actual_applied_interpolation_fraction":applied,"actual_render_clearance":clearance,"actual_render_safety_fallback":fallback,
			"actual_render_transform":_t(proxy.global_transform),"actual_previous_rig_transform":_t(previous.transform),"actual_current_rig_transform":_t(current.transform),
			"actual_render_fov":proxy.fov,"actual_previous_focal_mm":previous.focal_mm,"actual_current_focal_mm":current.focal_mm,"actual_previous_focus_m":previous.focus_m,"actual_current_focus_m":current.focus_m,"actual_render_focal_mm":float(proxy.get_meta("irish_fixed_render_focal_mm",0.)),"actual_render_focus_m":proxy_exposure.frustum_focus_distance if is_instance_valid(proxy_exposure) else 0.,
			"actual_render_current":proxy.current,"actual_owner_current":rig.current if is_instance_valid(rig) else false,"actual_owner_shot":current.shot,"actual_owner_profile":current.profile}
		if bool(framing.applicable):record["actual_render_close_pair_projection"]=framing
		trace_file.store_line(JSON.stringify(record))
		trace_file.flush()
func reset_pose()->void:
	current={};previous={}
func release(owner:DescentCamera,detach:bool=true)->void:
	if is_instance_valid(proxy):
		if is_instance_valid(owner):owner.make_current()
		if detach and is_instance_valid(proxy.get_parent()):proxy.get_parent().remove_child(proxy)
		proxy.queue_free()
	proxy=null;proxy_exposure=null;exposure_source=null;rig=null
	reset_pose()
func close(owner:DescentCamera)->void:
	if terminal_closed:return
	terminal_closed=true
	release(owner,false)
	if trace_file!=null:
		trace_file.store_line(JSON.stringify({"event":"session_end","session_index":trace_session,"actual_render_count":render_count,"actual_rig_tick_count":tick_count}))
		trace_file.flush();trace_file.close();trace_file=null
