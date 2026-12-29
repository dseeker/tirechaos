extends SceneTree
## Actual read-only Free Exploration placement and ordinary tire launch into
## a predeclared authored Everest ice target. No position/velocity/state
## injection, no fake hits/signals, no forced termination.
const ID:="EVEREST-TARGET-0427"
const START:=Vector2(-2458.21533203125,28.698766708374023)
const SITE:=Vector2(-2461.6962890625,34.18818664550781)
const HEADING:=212.378800805724
const REQUESTED_SPEED:=10.0
const MAX_TICKS:=24000
var failures:=0
var checks:=0
var arm:=""
var out:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(q:Vector3)->Array:return [q.x,q.y,q.z]
func actor(body:RigidBody3D)->Dictionary:
	if not is_instance_valid(body):return {}
	return {"position":v(body.position),"velocity":v(body.linear_velocity),"spin":v(body.angular_velocity),"mass":body.mass,"frozen":body.freeze}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--route-arm="):arm=a.trim_prefix("--route-arm=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
	if arm not in ["stock","positive","negative"] or out.is_empty() or DisplayServer.get_name()!="headless":quit(2);return
	var positive:=arm=="positive"
	check(ExperimentalFeatures.runtime_requested(&"everest_ice_proxy_review")==positive,"actual requested arm")
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var runtime:=CareerRuntime.new();runtime.setup_exploration()
	set_meta("everest_stage_runtime",runtime)
	var g:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g)
	for i in 6:await physics_frame
	check(g.state=="READY" and runtime.exploring() and runtime.read_only and g.tire.freeze,"real read-only Free Exploration READY")
	var spec:Dictionary={}
	for k in g.targets.placements:
		for item in g.targets.placements[k]:
			if item.id==ID:spec=item
	check(not spec.is_empty() and spec.get("category")=="ice" and spec.get("position")==SITE,"exact authored generated real source target")
	if spec.is_empty():quit(2);return
	var placement:Dictionary=await g.explore_place(START,"tractor")
	check(bool(placement.get("ok",false)),"actual public exact Jolt placement accepted")
	if not placement.get("ok",false):print("PLACEMENT REJECT ",placement);quit(2);return
	if is_instance_valid(g.exploration_panel):g.exploration_panel.close()
	var target:=g.targets.live.get(ID) as RigidBody3D
	check(is_instance_valid(target),"actual authored target resident without injection")
	if not is_instance_valid(target):quit(2);return
	var initial_target:=actor(target)
	var collision:=target.get_child(0) as CollisionShape3D
	check(collision!=null and (collision.shape is ConvexPolygonShape3D if positive else collision.shape is SphereShape3D),"actual production collision matches requested arm")
	var target_shape:Dictionary={"shape":collision.shape.get_class(),"source":target.get_meta("ice_proxy_asset",""),"target_id":ID,"radius":spec.radius,"body":initial_target}
	check(g.tire.freeze and g.tire.linear_velocity.length()<.001 and g.state=="READY" and g.stage_score==0 and g.hit_ids.is_empty(),"actual READY no preseeded score or movement")
	var ready_tire:=actor(g.tire)
	check(g.launch(REQUESTED_SPEED,HEADING) and g.state=="RUNNING","normal released legal power/heading")
	var released:=actor(g.tire);var actual_power:float=g.power
	var rows:Array[Dictionary]=[]
	var ice_hit:Dictionary={}
	var hit_tick:=-1
	var before_hit:Dictionary={}
	var prior_target:=actor(target)
	var max_target_travel:=0.;var max_after_speed:=0.;var after_distance:=0.;var after_ticks:=0
	var actual_end:=""
	for tick in MAX_TICKS:
		await physics_frame
		var active_target:=g.targets.live.get(ID) as RigidBody3D
		var obs:=actor(active_target)
		if hit_tick<0:
			for ev in g.score_events:
				if ev.event=="physical_target_hit" and ev.data.id==ID:
					ice_hit=ev.duplicate(true);hit_tick=tick;before_hit=prior_target.duplicate(true);after_distance=g.path_length
					print("ACTUAL ICE CONTACT ",JSON.stringify({"tick":tick,"event":ice_hit,"target_pre":before_hit,"target_post":obs,"tire":actor(g.tire),"path":g.path_length},"",true,true));break
		if hit_tick>=0 and after_ticks<480:
			after_ticks+=1
			if not obs.is_empty() and not before_hit.is_empty():
				var p:Vector3=Vector3(float(obs.position[0]),float(obs.position[1]),float(obs.position[2]))
				var b:Vector3=Vector3(float(before_hit.position[0]),float(before_hit.position[1]),float(before_hit.position[2]))
				max_target_travel=maxf(max_target_travel,p.distance_to(b))
			max_after_speed=maxf(max_after_speed,g.tire.linear_velocity.length())
		if tick%30==0 or tick==hit_tick:
			rows.append({"tick":tick,"state":g.state,"tire":actor(g.tire),"target":obs,"hits":g.hit_ids.size(),"path":g.path_length,"score":g.stage_score})
		if not obs.is_empty():prior_target=obs
		if g.state!="RUNNING":actual_end=g.state;break
	check(hit_tick>=0 and not ice_hit.is_empty() and ice_hit.data.category=="ice" and float(ice_hit.data.normal_impulse_ns)>0.0 and int(ice_hit.data.base_points)==400 and ice_hit.data.source=="tire","actual solver authored ice hit accepted as one physical score event")
	check(max_target_travel>.10 and max_after_speed>.18 and g.path_length-after_distance>1.0,"actual target displacement and tire continues after contact")
	var sum:=0;var hits:Dictionary={};var valid:=true
	for ev in g.score_events:
		if ev.event=="physical_target_hit":
			valid=valid and float(ev.data.normal_impulse_ns)>0.0 and not hits.has(ev.data.id)
			hits[ev.data.id]=true;sum+=int(ev.data.base_points)
		elif ev.event=="ledger_reward":sum+=int(ev.data.points)
	check(valid and sum==g.stage_score and hits.size()==g.physical_hits and hits.size()==g.hit_ids.size() and hits.has(ID),"actual unique accepted physical and ledger scores conserve totals")
	check(not actual_end.is_empty() and actual_end in ["RUN COMPLETE","OFF MAP"],"natural actual terminal within fixed finite cap (no forced stop)")
	var after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	check(before==after and runtime.exploring() and runtime.read_only,"real profile bytes unchanged")
	var report:Dictionary={"arm":arm,"source_target":target_shape,"site":[SITE.x,SITE.y],"start":[START.x,START.y],"heading":HEADING,"requested_speed":REQUESTED_SPEED,"actual_speed":actual_power,"ready":ready_tire,"released":released,"placement":placement,"hit":ice_hit,"hit_tick":hit_tick,"pre_hit":before_hit,"target_travel":max_target_travel,"after_ticks":after_ticks,"max_tire_speed_after":max_after_speed,"path_after_hit":g.path_length-after_distance,"terminal":actual_end,"rest":g.run_rest.snapshot(),"score":g.stage_score,"events":g.score_events,"rows":rows,"save_before":before,"save_after":after,"pass":checks-failures,"checks":checks,"actual_legal_exploration_only":true}
	DirAccess.make_dir_recursive_absolute(out)
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"",true,true)+"\n");f.close()
	print("EVEREST LEGAL ICE ROUTE ",checks-failures,"/",checks," target=",ID," hit_tick=",hit_tick," exact end=",actual_end," score=",g.stage_score," path=",g.path_length," target_travel=",max_target_travel)
	quit(0 if failures==0 else 1)
