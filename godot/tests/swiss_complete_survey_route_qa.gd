extends SceneTree
# Actual public Explore mode entry, actual stage handoff, legal placement,
# ordinary launch. Each invocation is a fresh profile and one predeclared site.
# 600-tick physical prefix is bounded, not mandatory terminal or art proof.
const SITES:={"WN":[Vector2(-4455.3,-1465.4),212.15],"EN":[Vector2(3114.7,-3949.4),278.11],"WS":[Vector2(-3925.3,754.6),322.57],"ES":[Vector2(544.7,3632.6),175.34]}
const SWISS_SCENE:="res://scenes/swiss_nextgen_stage.tscn"
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func digest(s:String)->String:return s.sha256_text()
func state_hash(p:CareerProgress)->String:
	return digest(JSON.stringify([p.clean_stars,p.clean_scores,p.mastery_stars,p.mastery_scores,p.records,p.available_tires()]))
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func global_targets(g:Variant)->Dictionary:
	var rows:Array=[]
	for specs in g.targets.placements.values():
		for q in specs:
			rows.append([q.id,q.position.x,q.position.y,q.radius,q.category,q.mass,str(q.get("recipe","")),bool(q.get("whimsical",false))])
	rows.sort_custom(func(a,b):return String(a[0])<String(b[0]))
	var ids:Dictionary={}
	for q in rows:ids[q[0]]=true
	return {"count":rows.size(),"unique":ids.size(),"source_count":g.targets.source_count,"hash":digest(JSON.stringify(rows))}
func seats(g:Variant)->Array:
	var rows:Array=[];var ids:Array=g.targets.live.keys();ids.sort()
	for id in ids:
		var b:RigidBody3D=g.targets.live[id]
		if not is_instance_valid(b):continue
		var p:=b.global_position
		rows.append({"id":id,"category":b.get_meta("target_category",""),"mass":b.mass,"position":vec(p),"ground":g.world.height(p.x,p.z),"frozen":b.freeze,"layer":b.collision_layer})
	return rows
func run()->void:
	var args:=OS.get_cmdline_user_args();var site_name:=""
	for a in args:
		if a.begins_with("--swiss-complete-route="):site_name=a.trim_prefix("--swiss-complete-route=")
	check(SITES.has(site_name),"predeclared route name only")
	if failed!=0:quit(failed);return
	var arm:="positive" if SwissSurveyDetail.COMPLETE_FLAG in args and SwissSurveyDetail.COMPLETE_NEGATIVE not in args else ("negative" if SwissSurveyDetail.COMPLETE_NEGATIVE in args else "stock")
	var positive:=arm=="positive";var spec:Array=SITES[site_name];var point:Vector2=spec[0];var heading:float=spec[1]
	var saved_before:=save_hash()
	set_meta(FreeExplorePlacement.STAGE_META,4)
	check(change_scene_to_file(FreeExplorePlacement.SCENE)==OK,"actual Free Exploration entry")
	var g:Variant=null
	for i in 180:
		await physics_frame
		if is_instance_valid(current_scene) and current_scene.scene_file_path==SWISS_SCENE:
			g=current_scene;break
	check(is_instance_valid(g),"actual own Swiss geographic stage handoff")
	if failed!=0:quit(failed);return
	await frames(4)
	check(g.career.exploring() and g.career.read_only and g.state=="READY" and is_instance_valid(g.tire) and g.world.survey_detail!=null and g.world.survey_detail.complete_archive_active==positive,"actual Explore authority and native source arm")
	if failed!=0:quit(failed);return
	var before_entitlements:=state_hash(g.career.progress)
	var initial_targets:=global_targets(g)
	check(initial_targets.count==initial_targets.unique and initial_targets.count==initial_targets.source_count and initial_targets.count>1000,"actual authored target IDs unique and complete")
	var available:String=CareerProgress.TIRE_IDS[0]
	var place:Dictionary=await g.explore_place(point,available)
	print("SWISS_COMPLETE_PLACEMENT "+JSON.stringify({"arm":arm,"site":site_name,"point":[point.x,point.y],"heading":heading,"actual_result":place,"initial_targets":initial_targets}))
	check(place.get("ok",false),"actual public legal Explore placement")
	if failed!=0:quit(failed);return
	if is_instance_valid(g.exploration_panel) and g.exploration_panel.visible:g.exploration_panel.close()
	await frames(3)
	var before_pos:Vector3=g.tire.position;var support:float=g.world.height(point.x,point.y)
	check(before_pos.is_finite() and before_pos.y>=support+g.radius-.01 and absf(float(place.ground_y)-support)<.035 and float(place.normal_y)>=FreeExplorePlacement.MIN_NORMAL_Y,"actual tire seat and Jolt ground match")
	var occupied:=seats(g)
	for q in occupied:
		check(float(q.mass)>0 and int(q.layer)==2 and is_finite(float(q.position[1])) and float(q.position[1])>=float(q.ground)-.75,"finite physically responsive target seat "+str(q.id))
	print("SWISS_COMPLETE_TARGETS "+JSON.stringify({"arm":arm,"site":site_name,"targets":occupied,"global":global_targets(g)}))
	var power:=float(CareerLaunchProfile.speed_range(g.spec).y)
	check(g.launch(power,heading),"ordinary legal launch; no assigned body transform, velocity or target score")
	if failed!=0:quit(failed);return
	for tick in 600:
		await physics_frame
		var p:Vector3=g.tire.position;var v:Vector3=g.tire.linear_velocity;var av:Vector3=g.tire.angular_velocity
		check(p.is_finite() and v.is_finite() and av.is_finite(),"actual finite solver row "+str(tick))
		print("SWISS_COMPLETE_ROUTE "+JSON.stringify({"arm":arm,"site":site_name,"tick":tick,"state":g.state,"position":vec(p),"velocity":vec(v),"spin":vec(av),"path":g.path_length,"score":g.stage_score,"hits":g.hit_ids.size(),"active":g.world.survey_detail.active.size(),"cache":g.world.survey_detail.cache.size(),"target_count":g.targets.live.size()}))
		if g.state!="RUNNING":break
	var hit_points:=0;var hits:=0
	for e in g.score_events:
		if e.event=="physical_target_hit":hit_points+=int(e.data.base_points);hits+=1
		if e.event=="ledger_reward":hit_points+=int(e.data.points)
	check(float(g.path_length)>3.0 and hit_points==g.stage_score and hits==g.hit_ids.size(),"real movement and exact ledger conservation")
	check(g.world.survey_detail.peak_active<=10 and g.world.survey_detail.peak_cache<=6 and g.world.max_resident<=14 and g.targets.peak_live<=128,"unchanged source/physics/target residency bounds")
	check(save_hash()==saved_before and state_hash(g.career.progress)==before_entitlements and global_targets(g)==initial_targets,"no career save/award; authored target IDs fixed during route")
	print("SWISS_COMPLETE_ROUTE_RESULT "+JSON.stringify({"arm":arm,"site":site_name,"tests":tests,"failures":failed,"state":g.state,"path":g.path_length,"score":g.stage_score,"hits":g.hit_ids.size(),"global":initial_targets,"saved_before":saved_before,"saved_after":save_hash(),"recordless":state_hash(g.career.progress)==before_entitlements,"observed_state_only":true,"terminal_claim":false}))
	g.trace.close()
	quit(failed)
