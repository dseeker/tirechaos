extends SceneTree
## Actual natural source 100 Summit DUMP, manual public C only. No injected
## tire/target transforms, velocities, score or time changes. Independent
## verifier compares all real actor poses and events across three processes.
const Fit=preload("res://scripts/impact_framing.gd")
const GroupFormation=preload("res://scripts/storm_group_formation.gd")
var g:AvalancheGame
var checks:=0
var failures:=0
var out:=""
var source:=""
var trace_path:=""
var positive:=false
var capture:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(n:Node3D)->Array:return [vec(n.global_position),vec(n.global_basis.x),vec(n.global_basis.y),vec(n.global_basis.z)]
func physics_state()->Dictionary:
	var actors:Array=[]
	for body:RigidBody3D in g.active:
		actors.append({"id":str(body.name),"pose":pose(body),"velocity":vec(body.linear_velocity),"spin":vec(body.angular_velocity)})
	actors.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id)
	var targets:Array=[]
	for body:RigidBody3D in g.targets:
		targets.append({"id":int(g.target_meta[body].id),"pose":pose(body),"velocity":vec(body.linear_velocity),"spin":vec(body.angular_velocity)})
	targets.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id)
	var fragments:Array=[]
	for body:RigidBody3D in g.fragments:
		fragments.append({"id":str(body.name),"pose":pose(body),"velocity":vec(body.linear_velocity),"spin":vec(body.angular_velocity)})
	fragments.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.id<b.id)
	return {"tick":g.tick,"elapsed":g.elapsed,"released":g.released,"score":g.score_base,"hits":g.hits,"time_scale":Engine.time_scale,"actors":actors,"targets":targets,"fragments":fragments}
func observe()->Dictionary:
	var cam:Camera3D=g.camera;var visible:Array=[];var fragments:Array=[]
	var lens_group:Dictionary=g.group_formation.snapshot()
	var ids:Array=lens_group.latched_ids
	for body:RigidBody3D in g.active:
		if not body.visible or body.linear_velocity.length()<5. or (positive and str(body.name) not in ids):continue
		var idx:=int(str(body.name).get_slice("_",1))
		var shape:CylinderShape3D=g.tire_shapes[g._variant(idx)]
		var fit:=Fit.projected(cam,body.global_position,body.global_basis,shape.radius,shape.height)
		var ray:=PhysicsRayQueryParameters3D.create(cam.global_position,body.global_position,1,[body.get_rid()])
		var clear:=cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if fit.full and fit.bounds.size.y>=.018 and clear:
			visible.append({"id":str(body.name),"position":vec(body.global_position),"speed_mps":body.linear_velocity.length(),"height_ratio":fit.bounds.size.y})
	for body:RigidBody3D in g.fragments:
		if body.visible and body.linear_velocity.length()>=2. and not cam.is_position_behind(body.global_position) and cam.is_position_in_frustum(body.global_position):
			var parent:RigidBody3D=g.fragment_sources.get(body,null)
			var target_id:int=int(g.target_meta[parent].id) if is_instance_valid(parent) and g.target_meta.has(parent) else -1
			fragments.append({"id":str(body.name),"target_id":target_id,"position":vec(body.global_position),"speed_mps":body.linear_velocity.length()})
	return {"actual_camera":g.camera_mode,"manual_view":g.camera_view,"camera_pose":pose(cam),"camera_fov":cam.fov,"camera_clearance_m":cam.global_position.y-g.ground_height(cam.global_position.x,cam.global_position.z),"group":lens_group,"visible_group_tires":visible,"projected_moving_fragments":fragments}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--group-camera-report="):out=a.trim_prefix("--group-camera-report=")
		if a.begins_with("--source-sha="):source=a.trim_prefix("--source-sha=")
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	positive="--avalanche-group-formation-review" in OS.get_cmdline_user_args() and "--no-avalanche-group-formation-review" not in OS.get_cmdline_user_args()
	if out.is_empty() or source.is_empty() or trace_path.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("film_look",true,false);settings.set_value("reduce_motion",false,false)
	g=load("res://scenes/avalanche.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 3:await physics_frame
	check(g.group_formation_review==positive and ExperimentalFeatures.runtime_requested(&"avalanche_group_formation_review")==positive,"Actual typed startup-latched opt-in/negative")
	check(g.select_map(2) and g.summit_active() and g.targets.size()==75 and g.layout.size()==75 and g.budget_used==270 and g._storm_recordless(),"Actual released Summit map and no-record mixed profile")
	for i in 3:await physics_frame
	g.tire_count=100;g.pattern=1
	check(g.begin(),"Actual normal 100 source DUMP")
	var selected:=false;var before:Dictionary={};var initial_view:=g.camera_view
	for i in 4500:
		await process_frame
		if g.phase=="RESULTS":break
		if g.phase=="RELEASE" and g.tracked_front_x>=9. and i%6==0 and not selected:
			before=physics_state()
			for k in 6:
				var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true;g._unhandled_input(key)
			check(physics_state()==before,"Actual public C camera cycle does not write physical state")
			selected=true;break
	check(selected and initial_view==0,"Actual natural field entry with source initial camera")
	if not selected:quit(3);return
	check(g.camera_view==(6 if positive else 0),"Positive adds seventh manual group camera; six stock C presses restore Skate")
	for i in 150:
		await process_frame
		capture.append({"index":i,"physics_tick":Engine.get_physics_frames(),"physics":physics_state(),"camera":observe()})
	g.trace.close()
	var events:Array=[]
	for l in FileAccess.get_file_as_string(trace_path).split("\n",false):
		var x=JSON.parse_string(l)
		if x is Dictionary and x.event in ["target_hit","crate_fractured","barrel_burst","camera_manual"]:events.append(x)
	var hit:Dictionary={};var burst:Dictionary={}
	for h in events:
		if h.event!="target_hit" or not h.data.get("direct",false) or float(h.data.speed)<20.:continue
		for e in events:
			if e.event=="crate_fractured" and e.data.target==h.data.target and abs(int(h.physics_tick)-int(e.physics_tick))<=2 and h.physics_tick>=capture[0].physics_tick and h.physics_tick<=capture[-1].physics_tick:
				hit=h;burst=e;break
		if not hit.is_empty():break
	check(not hit.is_empty() and int(hit.data.target)==19 and absf(float(hit.data.speed)-24.439868927002)<.01,"Same previously observed natural first direct physical crate event")
	var multi:=0;var three:=0;var peak:=0.;var fragments_seen:=0;var stable:=0;var serials:={};var ids:Array=[];var nearest:Dictionary={};var nearest_tick:=999999
	for row in capture:
		var c:Dictionary=row.camera
		if c.visible_group_tires.size()>=2:multi+=1
		if c.visible_group_tires.size()>=3:three+=1
		for tire in c.visible_group_tires:peak=maxf(peak,tire.speed_mps)
		for fragment in c.projected_moving_fragments:
			if not hit.is_empty() and fragment.target_id==int(hit.data.target):fragments_seen+=1;break
		if c.actual_camera==GroupFormation.GROUP_LABEL and c.manual_view==6 and c.group.active and c.camera_clearance_m>.3:stable+=1
		if c.group.active:
			serials[c.group.selection_serial]=true
			if ids.is_empty():ids=c.group.latched_ids
		if not hit.is_empty() and abs(int(row.physics_tick)-int(hit.physics_tick))<nearest_tick:nearest=row;nearest_tick=abs(int(row.physics_tick)-int(hit.physics_tick))
	var distance:=-1.
	if positive and not nearest.is_empty():
		var a:Array=nearest.camera.group.centroid;var b:Array=hit.data.position
		distance=Vector3(a[0],a[1],a[2]).distance_to(Vector3(b[0],b[1],b[2]))
		check(serials.size()==1 and ids.size()>=3 and stable>=145,"Stable explicit actual group membership, no hit camera cut")
		check(multi>=60 and three>=30 and peak>=27.78,"Actual nearby group has multiple readable full projected moving bodies and high speed")
		check(distance<=10. and fragments_seen>=8,"Real same physical impact near actual latched group, moving projected fragments")
	else:
		check(serials.is_empty() and stable==0,"No group camera ever active on stock or explicit negative")
	var q:Dictionary={"source_candidate_commit":source,"availability":"next-version-source-candidate","headless":true,"editorial_accepted":false,"positive":positive,"checks":checks,"failures":failures,"camera_switch_physics":before,"actual_direct_hit":hit,"actual_crate_destruction":burst,"metrics":{"multi_tire_frames":multi,"three_tire_frames":three,"peak_visible_speed_mps":peak,"projected_moving_fragment_frames":fragments_seen,"formation_stable_frames":stable,"actual_hit_group_distance_m":distance,"latched_ids":ids,"serials_count":serials.size()},"rows":capture,"trace_sha256":FileAccess.get_sha256(trace_path)}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(q,"\t")+"\n")
	print("NATURAL SUMMIT GROUP CAMERA QA ",checks," checks, ",failures," failures metrics=",q.metrics)
	quit(failures)
