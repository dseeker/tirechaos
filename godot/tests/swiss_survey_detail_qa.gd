extends SceneTree
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func ray_match(w:SwissTerrain,x:float,z:float)->bool:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,3000,z),Vector3(x,-200,z),1);var r:=w.get_world_3d().direct_space_state.intersect_ray(q)
	return not r.is_empty() and r.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(r.position.y-w.height(x,z))<.035
func run()->void:
	var w:=SwissTerrain.new();w.survey_detail_enabled=true;w.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(w)
	var t0:=Time.get_ticks_msec();w.build();await frames(3);print("INITIAL BUILD ms=",Time.get_ticks_msec()-t0," stats=",w.detail_snapshot())
	check(w.survey_detail.active.size()==9 and w.survey_detail.cache.size()<=4,"true2m detail ring bounded to9 160m microtiles near actual summit")
	var maxdelta:=0.0;var matches:=0;var mesh_count:=0;var max_seam:=0.0
	for micro in w.survey_detail.active:
		var o:=w.survey_detail.micro_origin(micro)
		for z in [13.3,36.1,69.9,104.7,144.5]:
			for x in [18.1,48.3,83.5,118.9,147.2]:
				var p:=o+Vector2(x,z);maxdelta=maxf(maxdelta,absf(w.height(p.x,p.y)-w._base_height(p.x,p.y)))
				matches+=int(ray_match(w,p.x,p.y))
		for i in range(0,161,2):
			for p in [o+Vector2(i,0),o+Vector2(i,160),o+Vector2(0,i),o+Vector2(160,i)]:max_seam=maxf(max_seam,absf(w.height(p.x,p.y)-w._base_height(p.x,p.y)))
		var patch:Node3D=w.detail_patch_nodes[micro]
		for child in patch.get_children():
			if child is MeshInstance3D:
				var a:Array=child.mesh.surface_get_arrays(0);mesh_count+=int(a[Mesh.ARRAY_VERTEX].size()==6561 and a[Mesh.ARRAY_INDEX].size()==38400)
	check(maxdelta>1.0,"actual source detail materially differs from 10m interpolation: maximum %.3fm"%maxdelta)
	check(matches==225,"225 actual Jolt rays align to exact adaptive 2m rendered triangle height %d/225"%matches)
	check(mesh_count==9,"nine actual rendered 80x80-cell microtiles use2m source detail (115,200 tris)")
	var one:Vector2i=w.survey_detail.active.keys()[0]
	var job:=w._detail_job(one)
	var synchronous:=SwissSurveyPatchBuilder.new().build(job)
	var thread:=Thread.new();var builder:=SwissSurveyPatchBuilder.new();thread.start(builder.build.bind(job));var asynchronous:Dictionary=thread.wait_to_finish()
	check(synchronous.valid and asynchronous.valid and synchronous.heights==asynchronous.heights and synchronous.vertices==asynchronous.vertices and synchronous.normals==asynchronous.normals and synchronous.indices==asynchronous.indices,"pure worker and synchronous fallback produce identical actual mesh/height arrays")
	check(max_seam<.002,"all 2m perimeter samples register exact coarse triangle surface, no height discontinuity")
	var old:=w.detail_snapshot();var fixed:=Vector2(73.43,54.76);var old_cache:=w.survey_detail.cache.size();var old_active:=w.survey_detail.active.size();var stable_height:=w.survey_height_at(fixed.x,fixed.y)
	check(w.survey_detail.cache.size()==old_cache and w.survey_detail.active.size()==old_active and w.survey_detail.probe_data.size()<=SwissSurveyDetail.PACKED_BYTES,"independent fixed structure height query does not expand actual physics residency")
	var q:=Vector3(70,w.height(70,50),50)
	w.request_chunks(q,Vector3(25,0,10));await frames(3)
	check(w.survey_detail.peak_active<=10 and w.survey_detail.peak_cache<=6 and w.detail_patch_nodes.size()<=224,"bounded adaptive streaming after kilometer-scale actual subject relocation")
	check(ray_match(w,73.43,54.76) and w.detail_patch_builds>int(old.patch_builds),"new actual terrain tile uses exact streamed Jolt collision")
	check(absf(w.height(fixed.x,fixed.y)-stable_height)<.002,"stable eventual survey foundation height equals actual later streamed physical terrain")
	var pond:Dictionary=w.ponds[0];var p:Vector2=pond.center;w.request_chunks(Vector3(p.x,pond.level,p.y));await frames(3)
	check(absf(float(pond.level)-w.height(p.x,p.y)-float(pond.depth))<.01 and ray_match(w,p.x,p.y),"author shallow tarn bed remains exact with true survey residual disabled locally")
	w.request_chunks(Vector3(-4100,1000,4100));await frames(3)
	check(w.survey_detail.active.is_empty() and w.survey_detail.cache.is_empty() and ray_match(w,-4101.2,4104.3),"explicit outside-pilot fallback to original actual10m surveyed detail")
	print("SWISS SURVEY DETAIL QA %d assertions, %d failures; maxdelta=%.3f seam=%.4f stats="%[tests,failed,maxdelta,max_seam],w.detail_snapshot());quit(failed)
