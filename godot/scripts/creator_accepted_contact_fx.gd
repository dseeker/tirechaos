extends RefCounted
## Presentation of a matched previously accepted original Creator hit only.
## Solver witness remains read-only; existing source ImpactSpectacle emits
## actual purely visual dust/chips and separately enabled material shards.
static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return ExperimentalFeatures.runtime_requested(&"creator_contact_fx_review") and ExperimentalFeatures.unavailable_reason(&"creator_contact_fx_review").is_empty() and ImpactContactAtlas.enabled() and "--legacy-impact-flecks" not in args and "--legacy-impact-rubber-flecks" not in args and "--legacy-impact-air-ring" not in args
static func plan(accepted:Dictionary,w:Dictionary,radius:float,low_cost:bool)->Dictionary:
	var kind:=int(accepted.get("kind",-1))
	if kind<0 or kind>2:return {}
	var point:Vector3=w.get("point",Vector3.INF)
	var incoming:Vector3=w.get("incoming",Vector3.INF)
	var normal:Vector3=w.get("normal",Vector3.INF)
	var impulse:Vector3=w.get("actual_solver_impulse",Vector3.INF)
	var j:=float(w.get("normal_impulse_ns",0.))
	var speed:=incoming.length()
	if not point.is_finite() or not incoming.is_finite() or not normal.is_finite() or not impulse.is_finite() or not is_finite(j) or j<=0. or not is_finite(speed) or speed<=.05 or not is_finite(radius) or radius<=0.:return {}
	if w.get("source","")!="PhysicsDirectBodyState3D.get_contact_impulse" or absi(int(w.frame)-int(accepted.frame))>2:return {}
	# This quantity sizes the visual spectacle only. It is not measured
	# contact transfer energy, and no solver or score uses it.
	var energy:=.5*j*speed
	if not is_finite(energy):return {}
	var p:=ImpactSpectacle.profile(energy,j,low_cost,radius,kind)
	p["prop"]=String(accepted.prop);p["material_kind"]=kind
	p["accepted_frame"]=int(accepted.frame);p["witness_frame"]=int(w.frame)
	p["source_manifold"]=String(w.source);p["actual_point"]=LabTrace.vec(point)
	p["actual_incoming"]=LabTrace.vec(incoming);p["actual_source_speed_mps"]=speed
	p["actual_solver_normal"]=LabTrace.vec(normal);p["actual_solver_impulse"]=LabTrace.vec(impulse)
	p["actual_normal_approach_mps"]=float(w.normal_approach_mps)
	p["impulse_ns"]=j;p["energy_j"]=energy;p["energy_is_visual_proxy_not_transfer"]=true
	return p
