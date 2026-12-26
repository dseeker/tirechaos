extends SceneTree
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.survey_detail_enabled=true;w.build()
	var l:=SwissLandmarks.new();root.add_child(l);l.configure(w,true)
	check(l.architecture.realist and l.architecture.facade_profiles.size()==4 and l.architecture.profile_counts.size()==4,"four distinct authored real-source residential facade profiles")
	check(l.buildings.size()==80 and l.architecture.base_triangles>3090 and l.architecture.detail_triangles>116184,"actual visible roof trim/façade detail on existing 80 physical structures")
	check(is_instance_valid(l.local_ground) and l.local_ground.networks.size()==6 and l.local_ground.total_aprons>80,"all six fictional settlement areas have physically rooted cobbled doorstep layouts")
	var total_vertices:=0;var total_plants:=0;var total_rays:=0
	for v in SwissTerrain.VALLEYS:
		var q:=w.local_from_lv95(v.lv95);var p:=Vector3(q.x,w.height(q.x,q.y),q.y)
		w.request_chunks(p);p.y=w.height(q.x,q.y);l.sync(p);l.finish_grass_for_audit();await physics_frame;await physics_frame
		var ground:=l.local_ground
		var ns:=ground.apron_samples.size();var plant_n:=ground.plant_samples.size()
		total_vertices+=ns;total_plants+=plant_n
		var bad:=0;var bad_plants:=0;var rays:=0
		for point in ground.apron_samples:
			if absf(point.y-w.height(point.x,point.z)-.028)>.003:bad+=1
		for point in ground.plant_samples:
			if absf(point.y-w.height(point.x,point.z)-.012)>.003 or w.surface_kind(point.x,point.z)!="GRASS":bad_plants+=1
		for i in mini(9,plant_n):
			var point:Vector3=ground.plant_samples[i]
			var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,point-Vector3.UP*.15,1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(hit.position.y-point.y+.012)<.03:rays+=1
		total_rays+=rays
		print("VILLAGE ",v.name," altitude ",w.altitude_m(p.y)," apron vertices ",ns," plants ",plant_n," Jolt rays ",rays)
		check(ground.active==v.name and ns>500 and bad==0,"actual %s apron vertices follow measured active contact terrain"%v.name)
		check(plant_n>10 and plant_n<=SwissVillageGround.PLANT_CAP and bad_plants==0 and rays==mini(9,plant_n),"actual %s low botanical roots and Jolt terrain agree"%v.name)
		check(ground.find_children("*","CollisionObject3D",true,false).is_empty(),"visual-only %s ground dressing has no added gameplay obstacles"%v.name)
	var q:=w.summit_position();w.request_chunks(q);l.sync(q);await physics_frame
	check(l.local_ground.active.is_empty() and l.local_ground.plants.multimesh.visible_instance_count==0,"relocation clears local ground dressing at surveyed summit")
	print("SWISS OPTIONAL REALIST QA ",checks," checks, ",failed," failures; total vertices ",total_vertices," roots ",total_plants," rays ",total_rays);quit(failed)
