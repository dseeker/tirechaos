extends SceneTree
# Diagnostic only. No career/target state mutation, and no render or GPU claim.
# Actual loaded source, resident vertex arrays and Jolt ground in eight fixed
# geographic sites. Public Explore placement and legal launch tested separately.
const SITES:=[["WN",Vector2(-4455.3,-1465.4),Vector2i(0,5),4.6745],["WN-secondary",Vector2(-3489.3,-2465.4),Vector2i(2,4),4.011],["EN",Vector2(3114.7,-3949.4),Vector2i(12,2),4.8835],["EN-secondary",Vector2(2476.7,-877.4),Vector2i(11,6),-4.3445],["WS",Vector2(-3925.3,754.6),Vector2i(1,9),5.546],["WS-secondary",Vector2(-445.3,2768.6),Vector2i(7,12),4.8665],["ES",Vector2(544.7,3632.6),Vector2i(8,13),-4.7375],["ES-secondary",Vector2(1644.7,3244.6),Vector2i(10,13),-4.622]]
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func digest(b:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func ground_ray(w:SwissTerrain,p:Vector2)->Dictionary:
	var y:=w.height(p.x,p.y);var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+80.0,p.y),Vector3(p.x,y-80.0,p.y),1)
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP):return {}
	return {"height":hit.position.y,"normal":[hit.normal.x,hit.normal.y,hit.normal.z]}
func bounded(w:SwissTerrain)->bool:
	return w.survey_detail.peak_active<=10 and w.survey_detail.peak_cache<=6 and w.detail_patch_nodes.size()<=224 and w.max_resident<=14
func meshes(w:SwissTerrain)->int:
	var count:=0
	for k in w.survey_detail.active:
		var patch:Node3D=w.detail_patch_nodes.get(k)
		if patch==null:continue
		for child in patch.get_children():
			if child is MeshInstance3D:
				var a:Array=child.mesh.surface_get_arrays(0)
				count+=int(a[Mesh.ARRAY_VERTEX].size()==6561 and a[Mesh.ARRAY_INDEX].size()==38400)
	return count
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var arm:="positive" if "--swiss-survey-complete-detail-review" in args and "--no-swiss-survey-complete-detail-review" not in args else ("negative" if "--no-swiss-survey-complete-detail-review" in args else "stock")
	var positive:=arm=="positive"
	var flag:=SwissSurveyDetail.COMPLETE_FLAG;var neg:=SwissSurveyDetail.COMPLETE_NEGATIVE
	check(not SwissSurveyDetail.complete_policy(PackedStringArray(),false,false) and SwissSurveyDetail.complete_policy(PackedStringArray([flag]),false,false) and not SwissSurveyDetail.complete_policy(PackedStringArray([flag,neg]),false,false) and not SwissSurveyDetail.complete_policy(PackedStringArray([flag]),true,false) and not SwissSurveyDetail.complete_policy(PackedStringArray([flag]),false,true),"explicit opt-in only, desktop and negative wins")
	var d:=SwissSurveyDetail.new()
	check(d.complete_archive_active==positive and d.complete_requested==positive and d.complete_chunks.size()==(256 if positive else 0),"actual archive manifest qualification matches process arm "+arm)
	var m:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SwissSurveyDetail.COMPLETE_MANIFEST))
	check(FileAccess.get_sha256(SwissSurveyDetail.COMPLETE_MANIFEST)==SwissSurveyDetail.COMPLETE_MANIFEST_SHA and m.chunks.size()==256,"actual exact complete source manifest present")
	var source_rows:=0;var original_rows:=0
	for q in m.chunks:
		var k:=Vector2i(q.key[0],q.key[1])
		var original:bool=q.location=="original_pilot"
		if not positive and not original:
			check(not d._has_source(k*4),"unchanged default no source outside pilot "+str(k));continue
		var b:=d._decoded_source(k)
		check(b.size()==SwissSurveyDetail.PACKED_BYTES and digest(b)==q.raw_sha256,"actual packed/raw source verified "+str(k))
		source_rows+=1;original_rows+=int(original)
	check(source_rows==(256 if positive else 42) and original_rows==42 and d.cache.is_empty() and d.probe_data.is_empty(),"source probe itself no resident cache expansion")
	var w:=SwissTerrain.new();w.survey_detail_enabled=true;w.release_m=SwissTerrain.TRUE_SUMMIT_M;root.add_child(w);w.build();await frames(3)
	check(w.survey_detail.active.size()==9 and meshes(w)==9 and bounded(w),"identical original pilot summit active microtile topology, real mesh arrays")
	var initial:=Vector2(w.release_m.x,w.release_m.y)
	var initial_ray:=ground_ray(w,initial)
	check(not initial_ray.is_empty() and absf(float(initial_ray.get("height",1e20))-w.height(initial.x,initial.y))<.035,"actual original pilot summit ray")
	print("SWISS_COMPLETE_INITIAL "+JSON.stringify({"arm":arm,"height":w.height(initial.x,initial.y),"normal":[w.normal_at(initial.x,initial.y).x,w.normal_at(initial.x,initial.y).y,w.normal_at(initial.x,initial.y).z],"ray":initial_ray,"active":w.survey_detail.active.size(),"mesh_count":meshes(w)}))
	for site in SITES:
		var label:String=site[0];var p:Vector2=site[1];var chunk:Vector2i=site[2];var expected:float=site[3]
		var cache_before:=w.survey_detail.cache.size();var active_before:=w.survey_detail.active.size()
		var stable:=w.survey_height_at(p.x,p.y)
		check(w.survey_detail.cache.size()==cache_before and w.survey_detail.active.size()==active_before and w.survey_detail.probe_data.size()<=SwissSurveyDetail.PACKED_BYTES,"independent foundation probe retains cache/active at "+label)
		w.request_chunks(Vector3(p.x,w._base_height(p.x,p.y),p.y));await frames(3)
		var h:=w.height(p.x,p.y);var base:=w._base_height(p.x,p.y);var r:=ground_ray(w,p)
		var n:=w.normal_at(p.x,p.y)
		check(w.survey_detail.chunk_at(w.survey_detail.micro_at(p))==chunk,"fixed source coordinate registration "+label)
		check(absf(h-base-(expected if positive else 0.0))<.025 and absf(stable-h)<.002,"actual source correction and stable foundation "+label)
		check(not r.is_empty() and absf(float(r.get("height",1e20))-h)<.035,"actual Jolt support agrees with streamed triangle "+label)
		var max_seam:=0.0
		for micro in w.survey_detail.active:
			var o:=w.survey_detail.micro_origin(micro)
			for i in range(0,161,10):
				for v in [o+Vector2(i,0),o+Vector2(i,160),o+Vector2(0,i),o+Vector2(160,i)]:
					max_seam=maxf(max_seam,absf(w.height(v.x,v.y)-w._base_height(v.x,v.y)))
		check(max_seam<.002 and bounded(w),"actual feathered ground continuity and exact prior residency budget "+label)
		var actual_at_site:bool=w.survey_detail.active.has(w.survey_detail.micro_at(p))
		check(actual_at_site==positive and meshes(w)==w.survey_detail.active.size(),"actual source microtile, real render arrays "+label)
		print("SWISS_COMPLETE_SITE "+JSON.stringify({"arm":arm,"label":label,"point":[p.x,p.y],"chunk":[chunk.x,chunk.y],"source_expected_m":expected,"actual_height":h,"base_height":base,"stable_height":stable,"normal":[n.x,n.y,n.z],"jolt":r,"active_at_site":actual_at_site,"active":w.survey_detail.active.size(),"mesh_count":meshes(w),"cache":w.survey_detail.cache.size(),"peak_active":w.survey_detail.peak_active,"peak_cache":w.survey_detail.peak_cache,"max_seam_m":max_seam,"surface_kind":w.surface_kind(p.x,p.y)}))
	var pond:Dictionary=w.ponds[0];var p:Vector2=pond.center;w.request_chunks(Vector3(p.x,pond.level,p.y));await frames(3)
	check(absf(float(pond.level)-w.height(p.x,p.y)-float(pond.depth))<.01 and not ground_ray(w,p).is_empty(),"original shallow pond bed and actual Jolt support preserved")
	check(w.survey_detail.complete_failed_chunks.is_empty(),"no corrupt source, no fallback on qualified samples")
	print("SWISS_COMPLETE_SUMMARY "+JSON.stringify({"arm":arm,"tests":tests,"failures":failed,"source_rows":source_rows,"pilot_rows":original_rows,"peak_active":w.survey_detail.peak_active,"peak_cache":w.survey_detail.peak_cache}))
	w.queue_free();await process_frame
	quit(failed)
