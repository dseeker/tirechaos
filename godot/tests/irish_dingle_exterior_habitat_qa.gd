extends SceneTree
## Actual source geographic habitat, native apron post/triangle and driver proof.
const H=preload("res://scripts/irish_dingle_exterior_habitat.gd")
var checks:=0
var failures:=0
var game:Node3D
var world:MountainWorld
var stream:RegionalTerrainStream
var output:=""
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _key(v:Vector3)->Vector2i:return Vector2i(roundi(v.x*100.0),roundi(v.z*100.0))
func _edge(p:Vector2)->float:return p.distance_to(p.clamp(world.regional_profile.minimum,world.regional_profile.maximum))
func _source_anchor(raw:PackedByteArray,want:Vector2,kind:int)->Vector2:
	var nearest:=Vector2.INF;var distance:=INF
	for i in H.ROOTS:
		var j:=i*14
		if int(raw[j+8])!=kind:continue
		var p:=Vector2(raw.decode_s16(j),raw.decode_s16(j+2));var d:=p.distance_squared_to(want)
		if d<distance:nearest=p;distance=d
	return nearest
func _native_posts()->Dictionary:
	var posts:Dictionary={}
	for k in 4:
		var m:=stream.get_node_or_null("ScenicApron_%d"%k) as MeshInstance3D
		if m==null:continue
		var v:PackedVector3Array=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point in v:
			var q:Vector3=m.transform*point;var key:=_key(q)
			if not posts.has(key) or q.y>float(posts[key]):posts[key]=q.y
	return posts
func _frame(cam:Camera3D,name:String,p:Vector2,q:Vector2,h:float,aim_height:float)->Dictionary:
	var profile:=world.regional_profile
	var ey:=ScenicTerrainApron.height(p,profile) if _edge(p)>0.0 else world.surface_fx_height(p.x,p.y)
	var ty:=ScenicTerrainApron.height(q,profile)
	cam.global_position=Vector3(p.x,ey+h,p.y);cam.look_at(Vector3(q.x,ty+aim_height,q.y));cam.fov=55.
	for i in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var filename:=output.path_join(name+".png");var ok:=im!=null and not im.is_empty() and im.save_png(filename)==OK
	ck(ok,"actual native "+name);RenderingServer.render_loop_enabled=false
	return {"name":name,"eye_xz":[p.x,p.y],"target_xz":[q.x,q.y],"eye_m":h,"hash":FileAccess.get_sha256(filename) if ok else ""}
func _actual_ready_frame()->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var filename:=output.path_join("00-actual-ready.png");var ok:=im!=null and not im.is_empty() and im.save_png(filename)==OK
	ck(ok,"untouched actual ordinary READY native frame");RenderingServer.render_loop_enabled=false
	var cam:=root.get_camera_3d()
	return {"name":"00-actual-ready","actual_gameplay_camera":true,"eye_xyz":LabTrace.vec(cam.global_position) if is_instance_valid(cam) else [],"hash":FileAccess.get_sha256(filename) if ok else ""}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dingle-habitat-dir="):output=a.trim_prefix("--dingle-habitat-dir=")
	var native:=DisplayServer.get_name()!="headless"
	ck(not output.is_empty() and (not native or RenderingServer.get_current_rendering_method()=="forward_plus"),"actual source mode, native display Forward+")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;stream=world.regional_stream
	var profile:=world.regional_profile;var start:Vector3=game.tire.global_position
	var expected:=ExperimentalFeatures.runtime_requested(H.ID)
	var actual:=stream.dingle_exterior_habitat
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and ScenicTerrainApron.dingle_layered_active(profile) and world.regional_landcover_art.dingle_macro_active,"actual same ordinary Irish READY, aligned source terrain/macro")
	ck(is_instance_valid(actual)==expected,"actual source feature and explicit OFF allocation")
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	var physical:=PackedStringArray()
	for x in range(-20,1101,10):
		for z in range(-450,451,10):
			var q:=Vector2(x,z)
			if _edge(q)>0.0:continue
			physical.append("%d|%d|%s|%s|%s"%[x,z,str(world.height(x,z)),str(world.normal_at(x,z)),str(world.in_lake(x,z))])
	var source:Dictionary={};var errors:=0;var corner_errors:=0;var actual_driver_errors:=0;var actual_driver_rows:=0;var actual_triangles:=0;var max_corner_error:=0.0
	if is_instance_valid(actual):
		source=actual.snapshot()
		ck(actual.source_ok and source.actual_source_invalid==0 and actual.source_rows.size()>=ceili(float(H.ROOTS)*.92) and actual.represented_triangles<=H.TRI_CAP,"actual classified source hashes and minimum qualified source root coverage")
		ck(actual.source_polygon_ids.size()>=220 and actual.class_counts.get("1",0)>=4000 and actual.class_counts.get("3",0)>=1100 and actual.actual_source_hazel_faces>0,"actual retained polygon provenance and multiple source classes")
		ck(actual.find_children("*","CollisionObject3D",true,false).is_empty(),"actual exterior-only visual habitat has no collision objects")
		var posts:=_native_posts() if native else {}
		if native:ck(posts.size()>10000,"actual visible apron mesh vertices from all four strips")
		for row in actual.source_rows:
			var p:Vector2=row.p;var code:int=row.source_class;var pose:Transform3D=row.pose;var m:Mesh=actual.models[row.model_key];var sample:=actual.rendered_surface(p)
			var anchor_y:float=pose.origin.y+m.get_aabb().position.y*pose.basis.y.length() if code in [2,4,5] else pose.origin.y
			if _edge(p)<H.SEAM or not actual.source_safe(p,code) or (code in [1,3] and not actual.source_footprint(p,code,row.source_yaw,row.length_m,row.width_m)) or sample.is_empty() or absf(anchor_y-(float(sample.height)-float(row.embed_m)))>.001 or float(row.embed_m)<.034 or float(row.embed_m)>.336 or int(row.source_oid)<=0:errors+=1
			if native:
				for corner:Vector3 in sample.corners:
					var key:=_key(corner);var e:=absf(float(posts.get(key,INF))-corner.y)
					max_corner_error=maxf(max_corner_error,e)
					if e>.001:corner_errors+=1
		ck(errors==0,"actual source dry clear footprint, polygon IDs, literal seam and rendered triangle seat")
		if native:
			ck(corner_errors==0,"all actual terrain interpolation posts agree with actual native apron geometry")
			var seen:Dictionary={}
			for g in actual.native_groups:
				var n:MultiMeshInstance3D=g.node;var mm:=n.multimesh
				if mm==null or mm.mesh!=actual.models[g.model] or mm.instance_count!=g.indices.size() or mm.buffer.is_empty():actual_driver_errors+=1;continue
				actual_triangles+=int(mm.mesh.get_faces().size()/3)*mm.instance_count
				for i in mm.instance_count:
					var row_id:int=g.indices[i];var want:Transform3D=actual.source_rows[row_id].pose;var observed:Transform3D=n.transform*mm.get_instance_transform(i)
					if seen.has(row_id) or not observed.is_equal_approx(want):actual_driver_errors+=1
					seen[row_id]=true;actual_driver_rows+=1
			ck(actual_driver_errors==0 and actual_driver_rows==actual.source_rows.size() and actual_triangles==actual.represented_triangles,"actual native buffers contain every exact source pose and source model face")
		else:ck(actual.native_groups.is_empty(),"headless source proof makes no native buffer claim")
	var frames:Array=[]
	if native:
		frames.append(await _actual_ready_frame())
		var raw:=FileAccess.get_file_as_bytes(H.ROOT_DATA).decompress(H.ROOTS*14,FileAccess.COMPRESSION_DEFLATE)
		ck(raw.size()==H.ROOTS*14 and IrishDingleSatelliteMacro.digest(raw)==H.ROOT_RAW,"same actual anchor source for every matched arm")
		game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		var q:=_source_anchor(raw,Vector2(700,-680),1);var q2:=_source_anchor(raw,Vector2(1500,200),3);var q3:=_source_anchor(raw,Vector2(-600,500),1);var q4:=_source_anchor(raw,Vector2(2400,-900),4)
		ck(q.is_finite() and q2.is_finite() and q3.is_finite() and q4.is_finite(),"fixed actual geographic source anchors")
		frames.append(await _frame(cam,"01-actual-first-meadow-horizon",Vector2(-10,0),q,6.0,2.0))
		frames.append(await _frame(cam,"02-actual-east-pasture-horizon",Vector2(580,-100),q,45.0,2.0))
		frames.append(await _frame(cam,"03-actual-source-scrub-margin",q2+Vector2(-25,20),q2,7.0,1.0))
		frames.append(await _frame(cam,"04-actual-west-field-contours",q3+Vector2(-120,95),q3,40.0,1.0))
		frames.append(await _frame(cam,"05-actual-distant-broadleaf-contour",q4+Vector2(-280,130),q4,95.0,4.0))
	ck(game.tire.global_position==start and game.stage_score==0 and game.career_hits.hits.is_empty(),"camera/source proof never moves actual physical tire or score")
	var result:Dictionary={"actual_source":source,"expected":expected,"native_display":native,"source_errors":errors,"actual_corner_errors":corner_errors,"actual_max_corner_error_m":max_corner_error,"actual_driver_errors":actual_driver_errors,"actual_driver_roots":actual_driver_rows,"actual_driver_triangles":actual_triangles,"body_names_sha256":JSON.stringify(Array(bodies)).sha256_text(),"physical_surface_sha256":JSON.stringify(Array(physical)).sha256_text(),"physical_surface_posts":physical.size(),"frames":frames,"checks":checks,"failures":failures}
	print("IRISH_DINGLE_EXTERIOR_HABITAT_QA "+JSON.stringify(result))
	var f:=FileAccess.open(output.path_join("actual-source.json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(result,"  "))
	game.trace.close();quit(1 if failures>0 else 0)
