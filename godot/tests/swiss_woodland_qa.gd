extends SceneTree
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	var l:=SwissLandmarks.new();root.add_child(l);l.configure(w,false)
	var t:=SwissTargetField.new();root.add_child(t);t.configure(w,false)
	var records:=t.source_count;var original:=l.tree_count
	var tick:=Time.get_ticks_msec();l.configure_forest_fill(t)
	print("WOODLAND fill ",l.forest_fill_count," tiles ",l.forest_fill_sites.size()," build_ms ",Time.get_ticks_msec()-tick)
	check(l.forest_fill_count>2000 and l.forest_fill_count<30000 and l.forest_fill_sites.size()>30,"cohesive habitat fill covers multiple actual traversable terrain tiles with bounded count")
	check(l.tree_count==original and t.source_count==records,"no original physical tree or scoring target IDs replaced")
	var bad:=0;var overlap:=0;var candidate:Dictionary={}
	for k in l.forest_fill_sites:
		for site in l.forest_fill_sites[k]:
			var q:=Vector2(site.p.x,site.p.z);var grid:=Vector2i(floori(q.x/6.),floori(q.y/6.))
			if w.surface_kind(q.x,q.y)!="GRASS" or w.normal_at(q.x,q.y).y<.78:bad+=1
			for dx in [-1,0,1]:
				for dz in [-1,0,1]:
					for p:Vector2 in t.occupied.get(grid+Vector2i(dx,dz),[]):
						if p.distance_squared_to(q)<63.99:overlap+=1
			if candidate.is_empty():candidate=site
	check(bad==0 and overlap==0,"all newly generated tree sites habitat and global real scoring-target clearance")
	if not candidate.is_empty():
		var p:Vector3=candidate.p;w.request_chunks(p);l.sync(p);await physics_frame;await physics_frame
		check(l.active_trunks.has(candidate.id),"new substantial woodland tree activates actual local Jolt collision")
		if l.active_trunks.has(candidate.id):
			var b:StaticBody3D=l.active_trunks[candidate.id]
			var ray:=PhysicsRayQueryParameters3D.create(b.position+Vector3.LEFT*2.+Vector3.UP*2.,b.position+Vector3.RIGHT*2.+Vector3.UP*2.,1)
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			check(not hit.is_empty() and hit.collider==b,"actual lateral Jolt ray hits matching physical tree trunk")
	print("WOODLAND QA ",checks," checks, ",failed," failures");quit(failed)
