extends RefCounted
## Pure presentation adapter for a previously accepted real primary Swiss
## target manifold. Every quantity comes from that actual callback. No
## rigid-body nodes, impulses, score, collider, time or target destruction.
static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	# Respect explicit legacy/reversion switches, and never force existing
	# textured contact or material shard saved flags. Swiss stock had no
	# impact burst, so absent textures naturally retain stock behavior.
	return ExperimentalFeatures.runtime_requested(&"swiss_contact_fx") and ExperimentalFeatures.unavailable_reason(&"swiss_contact_fx").is_empty() and ImpactContactAtlas.enabled() and "--legacy-impact-flecks" not in args and "--legacy-impact-rubber-flecks" not in args and "--legacy-impact-air-ring" not in args

static func material(category:String)->int:
	match category:
		"chalet_crate","ski_crate":return 0
		"resort_barrel":return 1
		"rock":return 2
	return -1

static func plan(category:String,point:Vector3,incoming:Vector3,impulse:float,radius:float,low_cost:bool)->Dictionary:
	var kind:=material(category)
	if kind<0 or not point.is_finite() or not incoming.is_finite() or not is_finite(impulse) or impulse<=0. or not is_finite(radius) or radius<=0.:return {}
	var speed:=incoming.length()
	if not is_finite(speed) or speed<=0.:return {}
	# Bounded existing spectacle profile consumes a visual energy proxy:
	# half observed normal impulse × actual incoming speed. It is not
	# measured transfer energy; no physics uses this composition quantity.
	var proxy:=0.5*impulse*speed
	if not is_finite(proxy):return {}
	var result:=ImpactSpectacle.profile(proxy,impulse,low_cost,radius,kind)
	result["source_category"]=category
	result["position"]=LabTrace.vec(point)
	result["actual_incoming_velocity"]=LabTrace.vec(incoming)
	result["actual_incoming_speed_mps"]=speed
	result["material_kind"]=kind
	result["impulse_ns"]=impulse
	result["energy_j"]=proxy
	result["energy_is_visual_proxy_not_transfer"]=true
	return result
