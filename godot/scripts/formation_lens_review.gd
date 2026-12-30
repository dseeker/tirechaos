class_name FormationLensReview
extends RefCounted
## Held optics-only adaptation. Never changes the Formation flight path,
## source tire/body state, world, settings or clocks.
const FEATURE=&"formation_lens_adaptation"
const SAFE_NDC=.82
const MIN_MM=24.0
const MAX_MM=72.0
static func enabled()->bool:
	return not OS.has_feature("web") and OS.get_name() in ["Windows","macOS","Linux"] and ExperimentalFeatures.runtime_requested(FEATURE) and ExperimentalFeatures.unavailable_reason(FEATURE).is_empty()

# Exact actual authored mesh AABBs (including existing visual deformation
# cull margins and mounted fitting visual children). Enclosing sphere is
# deliberately conservative across all tire orientations; no geometry writes.
static func subject_envelope(mesh_root:Node3D)->float:
	if not is_instance_valid(mesh_root):return 0.0
	var pending:Array[Dictionary]=[{"node":mesh_root,"local":mesh_root.transform}]
	var maximum:=0.0
	while not pending.is_empty():
		var entry:Dictionary=pending.pop_back()
		var node:Node3D=entry.node
		var local:Transform3D=entry.local
		if node is MeshInstance3D and node.mesh!=null:
			var box:AABB=node.get_aabb().grow(node.extra_cull_margin)
			for xi in [box.position.x,box.end.x]:
				for yi in [box.position.y,box.end.y]:
					for zi in [box.position.z,box.end.z]:
						maximum=maxf(maximum,(local*Vector3(xi,yi,zi)).length())
		for child in node.get_children():
			if child is Node3D:pending.append({"node":child,"local":local*child.transform})
	return maximum

static func plan(camera:Camera3D,subject:Vector3,physical_radius:float,envelope:float,distance:float,elevation:float,detail_active:bool)->Dictionary:
	if not is_instance_valid(camera) or not subject.is_finite() or not is_finite(envelope) or envelope<=0.0 or not is_finite(distance) or distance<=0.0:return {"valid":false,"reason":"invalid_source_envelope"}
	if camera.keep_aspect!=Camera3D.KEEP_HEIGHT or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:return {"valid":false,"reason":"unsupported_projection"}
	var size:=camera.get_viewport().get_visible_rect().size
	if size.x<=0.0 or size.y<=0.0:return {"valid":false,"reason":"invalid_viewport"}
	var aspect:=size.x/size.y
	var local:=camera.to_local(subject);var depth:=-local.z
	if not local.is_finite() or depth-envelope<=camera.near:return {"valid":false,"reason":"subject_crosses_near_plane","depth_m":depth,"envelope_m":envelope}
	# Full camera-aligned bounding cube inside 82% NDC. A conservative
	# sphere encloses the physical tire and actual authored visual bounds.
	# Vertical sensor half-height 12mm is identical to CinematicLens.
	var extent:=maxf(absf(local.y)+envelope,(absf(local.x)+envelope)/aspect)
	var cap:=12.0*SAFE_NDC*(depth-envelope)/maxf(.001,extent)
	if not is_finite(cap) or cap<MIN_MM:return {"valid":false,"reason":"source_pose_too_close_for_optical_adaptation","cap_mm":cap,"depth_m":depth,"envelope_m":envelope}
	# The real source orbit moves between these authored near/far distances.
	# Use its actual corrected distance and elevation, not scripted phase.
	var near_m:=maxf(2.4,physical_radius*7.0)
	var far_m:=maxf(7.5,physical_radius*17.0)
	var excursion:=clampf(inverse_lerp(near_m,far_m,distance),0.0,1.0)
	# Larger measured envelopes can make the original mid-orbit focal
	# window too brief for the existing optical easing. Let the same
	# detail lobe start its outward fade later only when the conservative
	# nominal mid-orbit fit is constrained. Actual pose cap/frustum,
	# elevation fade and full wide endpoints remain authoritative.
	var nominal_mid_cap:=12.0*SAFE_NDC*(lerpf(near_m,far_m,.55)-envelope)/envelope
	var constrained:=1.0-smoothstep(48.0,64.0,nominal_mid_cap)
	var fade_start:=lerpf(.64,.83,constrained)
	var fade_end:=lerpf(.90,.97,constrained)
	var detail:=smoothstep(.15,.43,excursion)*(1.0-smoothstep(fade_start,fade_end,excursion))*(1.0-smoothstep(29.0,48.0,elevation))
	var wide_mm:=lerpf(24.0,30.0,smoothstep(.65,1.0,excursion))
	var target_mm:=clampf(minf(lerpf(wide_mm,MAX_MM,detail),cap),MIN_MM,MAX_MM)
	# Hysteresis in actual measured optical fit. Lens itself eases focal
	# length/focus/aperture; never cut or move the camera to force a shot.
	var detail_next:=target_mm>=(46.0 if detail_active else 50.0) and detail>(.43 if detail_active else .52)
	var aperture:=lerpf(9.0,3.8,detail) if detail_next else 9.0
	return {"valid":true,"reason":"measured_optics","target_mm":target_mm,"aperture_f":aperture,"wide":not detail_next,"detail":detail_next,"detail_weight":detail,"nominal_mid_cap_mm":nominal_mid_cap,"constrained_weight":constrained,"detail_fade_start":fade_start,"detail_fade_end":fade_end,"excursion":excursion,"distance_m":distance,"elevation_deg":elevation,"cap_mm":cap,"depth_m":depth,"envelope_m":envelope,"aspect":aspect,"ndc_margin":SAFE_NDC}

static func actual_framing(camera:Camera3D,subject:Vector3,envelope:float)->Dictionary:
	var count:=0
	if not is_instance_valid(camera) or envelope<=0.0:return {"all_corners":false,"count":0}
	var basis:=camera.global_basis.orthonormalized()
	for x in [-1.0,1.0]:
		for y in [-1.0,1.0]:
			for z in [-1.0,1.0]:
				var corner:Vector3=subject+basis.x*envelope*float(x)+basis.y*envelope*float(y)+basis.z*envelope*float(z)
				if camera.is_position_in_frustum(corner):count+=1
	return {"all_corners":count==8,"count":count,"center":camera.is_position_in_frustum(subject)}
