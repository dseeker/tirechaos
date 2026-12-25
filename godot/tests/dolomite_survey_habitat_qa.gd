extends SceneTree
## Actual game entry, full-map habitat placement, bounded physics activation.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world
	var p:=w.regional_profile as DolomiteSurveyTerrain
	var h:=w.regional_upland_landscape as DolomiteSurveyHabitat
	check(p!=null and p.loaded and h!=null,"actual game survey opt-in and genuine independent physical habitat")
	if h==null or p==null:quit(3);return
	check(w.ground_material.get_shader_parameter("survey_art")==true and w.env.fog_density<.0002 and absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001,"actual registered art, tighter haze and unchanged surveyed summit")
	var counts:=h.snapshot();print("SCHLERN HABITAT ",JSON.stringify(counts))
	check(h.source_canopy_plans>=200 and h.source_talus_plans>=200 and h.surveyed_targets>70,"substantial distinct site population across surveyed terrain")
	var ids:Dictionary={};var ok:=true;var lith:Dictionary={};var groups:Dictionary={}
	for d in h.plans:
		var q:Vector2=d.p;var c:=DolomiteSurveyArt.sample(q)
		ok=ok and not ids.has(d.id) and not p.outside(Vector3(q.x,0,q.y)) and not p.normal_at(q.x,q.y).is_zero_approx() and d.triangles>0
		ids[d.id]=true;lith[d.source_lithology]=true
		if d.kind=="subalpine conifer":ok=ok and c.r>.29 and float(d.altitude_m)<2270.0;groups[d.source_forest_group]=true
	check(ok and lith.size()>=2 and groups.size()>=3,"actual mapped distinct lithologies/forest groups, all unique physical plans, no out-of-map or non-canopy conifers")
	for s in 8:check(h.sector_counts[s]>10,"actual whole-map coverage in independent bearing "+str(s*45))
	for x in range(-2400,2401,240):
		for z in range(-2400,2401,240):
			h.sync(Vector3(x,p.height(x,z),z),Vector3(35,0,50),true)
			if (x+z)%480==0:await physics_frame
	check(h.peak_guard_misses==0 and h.peak_active<=32 and h.peak_triangles<=95000,"all441 independent map samples within actual near guard and collision budget")
	g.set_physics_process(false);g.set_process(false)
	var hit_count:=0;var original_sample:Dictionary={}
	# Actual DTM Jolt ground rays and representative exact-source wood/stone
	# face rays, not invented hits or a mathematical proxy for collision.
	for index in range(0,h.plans.size(),maxi(1,h.plans.size()/45)):
		var d:Dictionary=h.plans[index];var q:Vector2=d.p
		w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y));h.sync(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO,true);await physics_frame
		if not h.active.has(index):continue
		var body:StaticBody3D=h.active[index]
		var children:=body.find_children("*","CollisionShape3D",true,false)
		if children.is_empty():continue
		var exact:=children[0] as CollisionShape3D
		var faces:PackedVector3Array=(exact.shape as ConcavePolygonShape3D).get_faces()
		for k in range(0,faces.size()-2,maxi(3,(faces.size()/120)*3)):
			var aa:Vector3=exact.global_transform*faces[k];var bb:Vector3=exact.global_transform*faces[k+1];var cc:Vector3=exact.global_transform*faces[k+2]
			var point:Vector3=(aa+bb+cc)/3.0;var normal:Vector3=(bb-aa).cross(cc-aa).normalized()
			if normal.length()<.8 or absf(normal.y)>.75 or point.y<w.surface_fx_height(point.x,point.z)+.1:continue
			var query:=PhysicsRayQueryParameters3D.create(point+normal*.30,point-normal*.30,1);query.hit_back_faces=true
			var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
			if hit.get("collider")==body:
				hit_count+=1
				if original_sample.is_empty() and d.kind=="talus block" and absf(normal.y)<.45:
					var start:=point+normal*1.1
					if start.y>=w.surface_fx_height(start.x,start.z)+.4:original_sample={"id":d.id,"start":start,"normal":normal}
				break
	check(hit_count>=6,"actual scanned wood/stone Jolt collision rays across independent map locations: "+str(hit_count))
	print("SCHLERN HABITAT STREAM ",JSON.stringify(h.snapshot()));print("SCHLERN SURVEY HABITAT QA ",checks-bad,"/",checks);quit(bad)
