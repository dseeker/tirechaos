extends SceneTree
# Original legal Highland career fixture, no moved tire, same selected wheelbarrow,
# public route/path/score controls, candidate only adds physical source crowns.
var bad:=0
var checks:=0
var tree_contacts:Array=[]
var contact_history:Array=[]
var trajectory:Array=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v)
	print(("PASS " if v else "FAIL ")+msg)
func _contact(body:Node,g:Node)->void:
	if contact_history.size()<2500:contact_history.append({"body":str(body.name),"time":g.time,"position":str(g.tire.global_position),"velocity":str(g.tire.linear_velocity)})
	if not body.is_in_group("highland_source_tree"):return
	tree_contacts.append({"body":str(body.name),"time":g.time,"tire_position":str(g.tire.global_position),"incoming":str(g.pre_contact_dir*g.pre_contact_speed),"outgoing":str(g.tire.linear_velocity),"delta_impulse_ns":g.tire.mass*(g.pre_contact_dir*g.pre_contact_speed-g.tire.linear_velocity).length()})
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2
	g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
	for i in 8:await physics_frame
	var w:MountainWorld=g.world
	var candidate:bool="--highland-playable-source-trees" in OS.get_cmdline_user_args()
	var forest:HighlandPlayableCanopy=w.highland_playable_canopy
	check(w.regional_profile is HighlandSurveyTerrain and w.highland_survey_art.observed and w.regional_profile.fine_spacing_m==1,"actual original 1m terrain and observed habitat")
	check(w.highland_survey_exterior!=null and (w.highland_survey_exterior as HighlandSurveyExterior).observed_forest==null,"exterior opt-in separate and not activated in this review")
	check((forest!=null)==candidate,"only candidate isolated historical playable physical trees")
	if candidate:
		if forest==null:quit(3);return
		var m:=forest.snapshot()
		check(m.active and m.actual_playable_physical_tree_proxies>=360 and m.source_physical_collider_recipes==m.actual_playable_physical_tree_proxies and m.source_trunk_collision_shape_recipes>=m.source_physical_collider_recipes and m.actual_live_collision_bodies==0 and m.unmatched_source_shape_ids.size()==10 and m.actual_playable_physical_tree_proxies+m.unmatched_source_shape_ids.size()+m.source_conflict_ids.size()==398,"actual complete source accounting; matched trees every physical; unresolved not visually faked")
		var aligned:=true
		for site in forest.sites:
			aligned=aligned and site.segments.size()>0 and absf(float(site.physical_seat)-float(site.source_seat))<=.025 and absf(site.pose.origin.y-float(site.physical_seat))<.001
			for seg in site.segments:
				aligned=aligned and float(seg.radius)>0. and Vector3(seg.a).distance_to(seg.b)>.001
		check(aligned and m.max_physical_source_seat_delta_m<=.025,"actual all source collider recipes and original visual pose aligned; no unrelated Jolt bodies before launch")
		print("HIGHLAND PLAYABLE ACTUAL ",JSON.stringify(m))
	g._select_tire(2)
	g.slow_enabled=false
	var target:=w.targets.get_node_or_null("B1-SITE-15") as DescentTarget
	if target==null or not is_instance_valid(target.light_body):quit(4);return
	var delta:Vector3=target.light_body.global_position-g.tire.global_position
	g.aim_slider.value=fposmod(rad_to_deg(atan2(delta.z,delta.x))+90.+3.75,360.)
	g.power_slider.value=g.power_slider.max_value
	for i in 3:await physics_frame
	var initial:Vector3=g.tire.global_position
	g.tire.body_entered.connect(_contact.bind(g))
	g.launch()
	var observed:=0
	while g.state=="RUNNING" and observed<36000:
		await physics_frame
		observed+=1
		if observed<=30 or observed%60==0:
			trajectory.append({"frame":observed,"position":str(g.tire.global_position),"velocity":str(g.tire.linear_velocity),"spin":str(g.tire.angular_velocity),"score":g.stage_score,"resident_source_bodies":forest.bodies.size() if forest!=null else 0})
		if observed%600==0:print("HIGHLAND CAREER PROGRESS ",observed," time=",g.time," path=",g.total_path," speed=",g.tire.linear_velocity.length())
	var hit_evidence:=true
	for hit in g.career_hits.hits.values():hit_evidence=hit_evidence and float(hit.get("evidence_ns",0.))>0.
	check(g.state=="RESULTS" and g.total_path>0. and g.tire.global_position.distance_to(initial)>.1 and hit_evidence,"actual original legal physical career terminal and actual positive solver contact evidence")
	print("HIGHLAND PLAYABLE CAREER ",JSON.stringify({"candidate":candidate,"physics_frames":observed,"state":g.state,"path_m":g.total_path,"drop_m":initial.y-g.tire.global_position.y,"score":g.stage_score,"hits":g.career_hits.hits,"target":target.target_id,"tire":g.career.selected_id,"aim":g.aim_slider.value,"power":g.power_slider.value,"actual_source_tree_contacts":tree_contacts}))
	print("HIGHLAND CAREER TRACE ",JSON.stringify({"trajectory":trajectory,"contact_history":contact_history,"final_forest":forest.snapshot() if forest!=null else {}}))
	print("HIGHLAND PLAYABLE CAREER QA ",checks-bad,"/",checks)
	quit(bad)
