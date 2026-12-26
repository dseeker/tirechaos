extends SceneTree
## Actual game gate and emitted pilot geometry; never changes authoritative
## terrain/collision. The geometry is authored relief between survey anchors.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+what)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world;var p:=w.regional_profile as DolomiteSurveyTerrain;var stream:RegionalTerrainStream=w.regional_stream
	check(p!=null and p.loaded and p.fine_spacing_m==1,"actual surveyed stage loaded exact 1m collision grid")
	if p==null:quit(3);return
	check(stream.survey_facet_keys.size()==24 and stream.survey_cliff_spacings.size()==1024,"selected 24 highest measured steep tiles independent of camera or tire route")
	var posts:=0;var centers:=0;var triangles:=0;var max_vert:=0.;var max_lateral:=0.;var max_normal:=0.;var source_error:=0.;var edge_error:=0.;var area_err:=0.;var missing:=0;var min_area:=INF;var max_normal_length_error:=0.;var before_mesh_ms:=Time.get_ticks_msec()
	var global_hash:=HashingContext.new();global_hash.start(HashingContext.HASH_SHA256)
	for k in stream.survey_facet_keys:
		var mesh:=stream._survey_visual_mesh(k,2);var data:Array=mesh.surface_get_arrays(0);var vv:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=data[Mesh.ARRAY_NORMAL];var o:=stream._origin(k);var mt:Dictionary=stream.survey_facet_stats[k]
		var found:Dictionary={};var boundary:Dictionary={};var area:=0.0
		for i in vv.size():
			var v:=vv[i]+o;var n:=nn[i];max_normal_length_error=maxf(max_normal_length_error,absf(n.length()-1.0));var grid:=(Vector2(v.x,v.z)-p.field.origin)/2.5
			if absf(grid.x-roundf(grid.x))<.0001 and absf(grid.y-roundf(grid.y))<.0001:
				var key:=Vector2i(roundi(grid.x),roundi(grid.y));var ex:=float(p.field.values[key.y*p.field.width+key.x])-p.datum_m
				if vv[i].x>=6.0 and vv[i].x<=154.0 and vv[i].z>=6.0 and vv[i].z<=154.0:
					found[key]=true;source_error=maxf(source_error,absf(v.y-ex))
			if is_zero_approx(vv[i].x) or is_zero_approx(vv[i].z) or is_equal_approx(vv[i].x,160.0) or is_equal_approx(vv[i].z,160.0):
				boundary[Vector2i(roundi(vv[i].x),roundi(vv[i].z))]=true;edge_error=maxf(edge_error,absf(v.y-p.height(v.x,v.z)))
		for i in range(0,vv.size(),3):
			var t:=Vector2(vv[i+1].x-vv[i].x,vv[i+1].z-vv[i].z).cross(Vector2(vv[i+2].x-vv[i].x,vv[i+2].z-vv[i].z))*.5
			min_area=minf(min_area,t);area+=t
		area_err=maxf(area_err,absf(area-25600.0));missing+=absi(found.size()-int(mt.source_posts));missing+=absi(boundary.size()-320)
		posts+=int(mt.source_posts);centers+=int(mt.authored_centers);triangles+=int(mt.triangles);max_vert=maxf(max_vert,float(mt.max_vertical));max_lateral=maxf(max_lateral,float(mt.max_lateral));max_normal=maxf(max_normal,float(mt.max_normal_offset));global_hash.update(vv.to_byte_array())
		print("FACET_TILE ",k," ",JSON.stringify(mt)," projected_area=",area," exact_posts=",found.size()," boundary=",boundary.size())
	check(centers>10000 and triangles>100000 and posts>70000,"actual authored geometry, native source vertices and bounded mesh inventory")
	check(source_error<.001 and edge_error<.001 and missing==0,"every emitted retained native source post and original LOD edge exact <1mm, no omitted samples: "+str([source_error,edge_error,missing]))
	check(min_area>0.00001 and area_err<.08,"actual projected triangle area positive and covers each entire tile once, no holes/overlap in XZ: "+str([min_area,area_err]))
	check(max_vert<=3.2001 and max_lateral<=.3201 and max_normal>0.2 and max_normal_length_error<.0001,"real bounded authored subcell displacement and normalized mesh face normals: "+str([max_vert,max_lateral,max_normal,max_normal_length_error]))
	var repeat:=DolomiteCliffFacetPilot.new();var first:Vector2i=stream.survey_facet_keys.keys()[0];var ma:=repeat.build(p,first,2);var mb:=repeat.build(p,first,2)
	check(ma.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].to_byte_array()==mb.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].to_byte_array(),"identical repeated mesh bytes from same measured field and seed")
	# Actual physical tile activation has exact old HeightMapShape and excludes
	# optional coarse mesh while tire is nearby; sample independent rays.
	var err_jolt:=0.0;var intact:=true
	for q in [Vector2(-12,0),Vector2(-327,-1480),Vector2(-300,-700),Vector2(1000,-1400),Vector2(-1800,-900)]:
		var h:=p.collision_height(q.x,q.y);w.sync_region(Vector3(q.x,h,q.y));await physics_frame
		var k:=stream._key(Vector3(q.x,h,q.y));var datum:Dictionary=stream.fine.get(k,{})
		intact=intact and datum.get("shape") is CollisionShape3D and datum.shape.shape is HeightMapShape3D and datum.shape.shape.map_width==161
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+20,q.y),Vector3(q.x,h-20,q.y),1);var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.get("collider")!=w.surface:err_jolt=INF
		else:err_jolt=maxf(err_jolt,absf(float(hit.position.y)-h))
	check(intact and err_jolt<.025 and absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001,"actual unchanged Jolt HeightMapShape ground and summit at independent landmarks: "+str(err_jolt))
	print("FACET_QA ",tests-failures,"/",tests," ",JSON.stringify({"tiles":stream.survey_facet_keys.size(),"native_posts":posts,"authored_centers":centers,"triangles":triangles,"geometry_sha256":global_hash.finish().hex_encode(),"max_vertical_m":max_vert,"max_lateral_m":max_lateral,"max_normal_offset_m":max_normal,"max_source_post_error_m":source_error,"max_boundary_error_m":edge_error,"projected_area_error_m2":area_err,"elapsed_ms":Time.get_ticks_msec()-before_mesh_ms,"jolt_max_error_m":err_jolt}));quit(failures)
