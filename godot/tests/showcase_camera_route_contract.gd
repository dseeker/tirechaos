class_name ShowcaseCameraRoute
extends RefCounted
## QA-only adapter for EXACT a03888 release camera paths.
## This does not install a runtime camera, set poses/FOV/lens uniforms, launch
## a body, mutate score, or synthesize optics. It invokes only the existing
## public C handler and observes actual runtime camera state after drawing.
## Integers below are explicit release enum values, not mutable guesses.
const DESCENT=["descent","descent_next_gen","descent_explore"]
const GEO=["swiss_nextgen_stage","everest_nextgen_stage"]
const TRIALS=["tire_bowling","tire_curling","dizzy_derby","ring_toss","tire_golf","avalanche_artist","speed_demon"]
const STORM_LABELS=["SKATE CAM","FORMATION DRONE","FIELD OVERVIEW","TOP DOWN","FIELD SIDE","STORM CHASE"]
const DESCENT_LABELS=["AUTO DIRECTOR","CHASE","GOPRO","DRONE","OVERHEAD","HERO","LAUNCH","FORMATION DRONE","SKATE CAM"]
const GEO_LABELS=["SUMMIT","DESCENT","AIRBORNE TUMBLE","CLIFF REVEAL","SNOW SLAB RELEASE","FORMATION DRONE","IMPACT ORBIT","SKATE CAM"]
const LAB_LABELS=["DIRECTOR","CHASE","OVERHEAD","FORMATION DRONE","SKATE CAM"]

static func scene_id(g:Node)->String:
	return g.scene_file_path.get_file().get_basename()

static func actual_camera(g:Node)->Camera3D:
	var id:=scene_id(g)
	if id in GEO:return g.get("director") as Camera3D
	if id in DESCENT or id in TRIALS or id in ["tire_lab","avalanche","chaos_creator"]:return g.get("camera") as Camera3D
	return null

static func live(g:Node)->bool:
	var id:=scene_id(g)
	if id in DESCENT or id in GEO:return str(g.get("state"))=="RUNNING"
	if id in TRIALS:return int(g.get("state"))==1
	if id=="avalanche":return str(g.get("phase")) in ["RELEASE","PREVIEW"] and not bool(g.get("replaying"))
	if id=="chaos_creator":return bool(g.get("running"))
	if id=="tire_lab":return bool(g.get("active"))
	return false

static func body(g:Node)->RigidBody3D:
	var id:=scene_id(g)
	if id=="avalanche":
		var chosen:RigidBody3D=g.get("formation_subject") as RigidBody3D
		# Field overview has no single tracked body; use actual representative
		# first currently active body for observed framing, not a fake target.
		var active:Array=g.get("active")
		if is_instance_valid(chosen) and chosen in active:return chosen
		return active[0] as RigidBody3D if not active.is_empty() else null
	if id in ["tire_bowling","tire_curling"]:return g.get("active_tire") as RigidBody3D
	if id in DESCENT or id in GEO or id in TRIALS or id in ["chaos_creator","tire_lab"]:return g.get("tire") as RigidBody3D
	return null

static func selector(g:Node)->int:
	var id:=scene_id(g)
	var cam:=actual_camera(g)
	if not is_instance_valid(cam):return -1
	if id in DESCENT:return int(cam.get("manual"))
	if id in GEO:return int(cam.get("manual_view"))
	if id=="avalanche":return int(g.get("camera_view"))
	if id=="tire_lab":return int(cam.get("view"))
	if id in TRIALS or id=="chaos_creator":return int(g.get("camera_choice"))
	return -1

static func desired(g:Node,kind:String)->Dictionary:
	## Return actual public C selector value, or auto requirement for
	## event-driven views. Unsupported means do NOT fake or force.
	var id:=scene_id(g)
	if id in DESCENT:
		var choices:Dictionary={"skate":8,"formation-drone":7,"impact-orbit":0,"wide":3,"close-follow":1}
		if choices.has(kind):return {"selection":choices[kind],"automatic":kind=="impact-orbit","reason":"public Descent C; actual ImpactCinematic required for orbit"}
	if id in GEO:
		if kind=="impact-orbit" and id=="swiss_nextgen_stage":
			return {"selection":-1,"automatic":false,"reason":"true-scale Swiss does not begin ImpactCinematic from hit"}
		var choices:Dictionary={"skate":3,"formation-drone":1,"impact-orbit":0,"wide":0,"close-follow":2}
		if choices.has(kind):return {"selection":choices[kind],"automatic":kind in ["impact-orbit","wide"],"reason":"public geo C; actual auto VISTA/slab or physical event, never forced"}
	if id=="avalanche":
		var choices:Dictionary={"skate":0,"formation-drone":1,"wide":2,"close-follow":5}
		if choices.has(kind):return {"selection":choices[kind],"automatic":false,"reason":"manual live storm selector; no automatic impact orbit"}
	if id=="tire_lab":
		var choices:Dictionary={"skate":4,"formation-drone":3,"wide":2,"close-follow":1}
		if choices.has(kind):return {"selection":choices[kind],"automatic":false,"reason":"physical tire lab existing C; lab contact shot is not cinematic orbit"}
	if id in TRIALS or id=="chaos_creator":
		var choices:Dictionary={"skate":0,"formation-drone":1,"close-follow":2}
		if choices.has(kind):return {"selection":choices[kind],"automatic":false,"reason":"standalone actual camera has original FOV; no orbit/explicit wide mode"}
	return {"selection":-1,"automatic":false,"reason":"requested view unsupported in this released scene"}

static func _body_state(b:RigidBody3D)->Array:
	return [b.get_instance_id(),b.global_transform,b.linear_velocity,b.angular_velocity,b.freeze,b.sleeping,b.mass]

static func physical_state(g:Node)->Dictionary:
	# Synchronous key dispatch must not move any physical tire or score.
	# In storm capture the camera subject may change; compare the entire real
	# active set so selecting another viewpoint cannot falsify this check.
	var states:Array=[]
	if scene_id(g)=="avalanche":
		for b in g.get("active"):
			if is_instance_valid(b) and b is RigidBody3D:states.append(_body_state(b))
	else:
		var b:=body(g)
		if is_instance_valid(b):states.append(_body_state(b))
	var r:Dictionary={"tire_states":states,"time_scale":Engine.time_scale,"physics_tick":Engine.get_physics_frames()}
	for k in ["state","phase","score","stage_score","score_base","score_final","physical_hits","hit_ids","hits","path_length","total_path","shot","roll_index","run_id","elapsed"]:
		if k not in g:continue
		var value:Variant=g.get(k)
		if value is Dictionary or value is Array:r[k]=value.duplicate(true)
		elif value is int or value is float or value is String or value is bool:r[k]=value
	return r

static func _press_c(g:Node)->bool:
	var e:=InputEventKey.new()
	e.keycode=KEY_C
	e.pressed=true
	e.echo=false
	var id:=scene_id(g)
	var handler:="_unhandled_input"
	if id=="everest_nextgen_stage":handler="_input"
	elif id in TRIALS or id=="tire_lab":handler="_unhandled_key_input"
	if not g.has_method(handler):return false
	g.call(handler,e)
	return true

static func request(g:Node,kind:String)->Dictionary:
	var choice:=desired(g,kind)
	var initial:=selector(g)
	var before:=physical_state(g)
	var presses:=0
	var expected:=int(choice.selection)
	var is_storm:=scene_id(g)=="avalanche"
	# C is deliberately disabled in storm planning. Do not edit the index.
	if expected<0 or initial<0 or g.get_tree().paused or (is_storm and not live(g)):
		return {"ok":false,"reason":choice.reason,"scene":scene_id(g),"requested":kind,"expected_selector":expected,"actual_selector":initial,"key_presses":0}
	var camera:=actual_camera(g)
	var impact_active:=false
	if scene_id(g) in GEO:impact_active=bool(camera.get("impact_cinematic").active)
	elif scene_id(g) in DESCENT:impact_active=bool(g.get("impact_cinematic").active) or bool(g.get("wildlife_orbit").active)
	if impact_active and initial!=expected:
		return {"ok":false,"reason":"active physical impact: do not switch until reviewed window ends","scene":scene_id(g),"requested":kind,"expected_selector":expected,"actual_selector":initial,"key_presses":0}
	while selector(g)!=expected and presses<9:
		var prior:=selector(g)
		if not _press_c(g):break
		presses+=1
		if selector(g)==prior:break
	var unchanged:=before==physical_state(g)
	return {"ok":selector(g)==expected and unchanged,"scene":scene_id(g),"requested":kind,
		"reason":choice.reason,"automatic_event_required":bool(choice.automatic),"actual_drawn_view_required":true,
		"expected_selector":expected,"actual_selector":selector(g),"previous_selector":initial,
		"key_presses":presses,"physical_state_unchanged":unchanged}

static func _vec(v:Vector3)->Array:return [v.x,v.y,v.z]
static func _pose(t:Transform3D)->Array:return [_vec(t.origin),_vec(t.basis.x),_vec(t.basis.y),_vec(t.basis.z)]

static func observe(g:Node)->Dictionary:
	var id:=scene_id(g)
	var cam:=actual_camera(g)
	var b:=body(g)
	if not is_instance_valid(cam) or not is_instance_valid(b) or not live(g):
		return {"actual_live":false,"camera_type":"","reason":"no live qualifying gameplay subject"}
	var name:=""
	var kind:=""
	var profile:=""
	if id in DESCENT:
		var shot:=int(cam.get("shot"))
		name=DESCENT_LABELS[shot]
		profile=str(cam.call("lens_snapshot").get("profile",""))
		var orbit:bool=bool(g.get("impact_cinematic").active)
		var wildlife:bool=bool(g.get("wildlife_orbit").active)
		if orbit and profile=="IMPACT_MOVING_ORBIT":kind="impact-orbit";name="ACTUAL MOVING IMPACT ORBIT"
		elif wildlife and "WILDLIFE" in profile:kind="impact-orbit";name="ACTUAL WILDLIFE IMPACT ORBIT"
		elif shot==8 and bool(cam.get("skate").active):kind="skate"
		elif shot==7 and bool(cam.get("formation").active):kind="formation-drone"
		elif shot in [3,4]:kind="wide";name+=" WIDE"
		elif shot==1:kind="close-follow"
		# A standalone manual HERO/WATER_DETAIL shot is tele, but is not
		# an automatic moving impact-orbit. Do not relabel it as one.
	elif id in GEO:
		var view:=int(cam.get("view"))
		name=GEO_LABELS[view]
		profile=str(cam.get("optic").profile)
		if view==6 and bool(cam.get("impact_cinematic").active):kind="impact-orbit"
		elif view==7 and bool(cam.get("skate").active):kind="skate"
		elif view==5 and bool(cam.get("formation").active):kind="formation-drone"
		elif view in [3,4]:kind="wide";name+=" WIDE"
		elif view in [1,2]:kind="close-follow"
	elif id=="avalanche":
		var mode:=int(g.get("camera_view"))
		name=STORM_LABELS[mode]
		if mode==0 and bool(g.get("skate").active):kind="skate"
		elif mode==1 and bool(g.get("formation").active):kind="formation-drone"
		elif mode in [2,3,4]:kind="wide";name+=" WIDE"
		elif mode==5:kind="close-follow"
	elif id=="tire_lab":
		var view:=int(cam.get("view"))
		name=LAB_LABELS[view]
		if view in [0,4] and bool(cam.get("skate").active):kind="skate";name="ACTUAL SKATE CAM"
		elif view==3 and bool(cam.get("formation").active):kind="formation-drone"
		elif view==2:kind="wide";name+=" WIDE"
		elif view==1:kind="close-follow"
		# Director contact cut is not an implemented moving impact orbit.
	elif id in TRIALS or id=="chaos_creator":
		var choice:=int(g.get("camera_choice"))
		if choice==0 and bool(g.get("skate").active):kind="skate";name="SKATE CAM"
		elif choice==1 and bool(g.get("formation").active):kind="formation-drone";name="FORMATION DRONE"
		elif choice==2:kind="close-follow";name="CHASE"
	var lens_fx:Variant=g.get("lens_fx") if "lens_fx" in g else null
	var fx_profile:=str(lens_fx.get("last_profile")) if is_instance_valid(lens_fx) else ""
	var uv:=Vector2(-1,-1)
	var logical:=cam.get_viewport().get_visible_rect().size
	if logical.x>0.0 and logical.y>0.0 and not cam.is_position_behind(b.global_position):
		uv=cam.unproject_position(b.global_position)/logical
	var actual_current:=cam.get_viewport().get_camera_3d()==cam
	return {"actual_live":true,"scene":id,"camera":name,"camera_type":kind,"actual_current":actual_current,
		"actual_selector":selector(g),"camera_pose":_pose(cam.global_transform),"camera_fov":cam.fov,
		"physical_lens_profile":profile,"fx_profile":fx_profile,"body_position":_vec(b.global_position),"velocity":_vec(b.linear_velocity),
		"spin":_vec(b.angular_velocity),"body_framed":cam.is_position_in_frustum(b.global_position),
		"body_logical_uv":[uv.x,uv.y],"logical_viewport":[logical.x,logical.y],
		"actual_cam_type_qualified":actual_current and not kind.is_empty()}
