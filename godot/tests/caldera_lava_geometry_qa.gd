extends SceneTree
# Actual geometry through playable stage entrypoint. No test-generated terrain.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func ring_site(profile:CalderaErodedRegion,sector:int)->Vector2:
	for off in range(-20,21):
		var a:=TAU*sector/8.+deg_to_rad(float(off))
		for j in 3:
			var r:float=CalderaRadialRegion.FISSURE_R[j]+27.*sin(a*3.+j*1.2)+12.*sin(a*7.+j*.4)
			var p:=CalderaRadialRegion.CRATER+Vector2.from_angle(a)*r
			if profile.lava_signed_distance(p.x,p.y)<0.:return p
	return Vector2.INF
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual clean Caldera stage opens")
	await ticks(3);g._select_tire(5)
	var w:MountainWorld=g.world;var l:CalderaLavaGeometry=w.caldera_lava_geometry
	check(is_instance_valid(l) and l.profile==w.regional_profile and l.material.get_shader_parameter("caldera_lava_radiance"),"real optional stage visual geometry active")
	if not is_instance_valid(l):quit(2);return
	var p:CalderaErodedRegion=l.profile
	var sites:Array[Vector2]=[]
	for pool in CalderaRadialRegion.RADIAL_POOLS:sites.append(Vector2(pool.x,pool.y))
	for j in 3:
		var r:=510.;var a:float=CalderaRadialRegion.FEEDERS[j]+.13*sin(r*.006+j*1.7)
		sites.append(CalderaRadialRegion.CRATER+Vector2.from_angle(a)*r)
	for bearing in 8:sites.append(ring_site(p,bearing))
	var all_inside:=true;var height_ok:=true;var min_lift:=INF;var max_lift:=0.;var tris:=0;var nears:=0;var fars:=0;var mixed_error:=0.;var normal_ok:=true;var sample_count:=0;var min_relief:=INF;var max_relief:=0.
	for site in sites:
		var k:=l._key(site)
		var data:=l.build_tile(k,true);var far:=l.build_tile(k,false)
		# Edge cases where the cell is aligned to the narrow hazard may need
		# the adjacent actual tile if selected point lies on its boundary.
		if data.mesh==null or far.mesh==null:
			k=l._key(site+Vector2(.6,.6));data=l.build_tile(k,true);far=l.build_tile(k,false)
		check(data.mesh is ArrayMesh and far.mesh is ArrayMesh,"actual mapped hazard tile near/far: %s"%site)
		if data.mesh==null or far.mesh==null:continue
		nears+=1;fars+=1
		var arrays:Array=data.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
		tris+=ids.size()/3
		var used:Dictionary={}
		for i in ids:used[i]=true
		var used_ids:=used.keys()
		for i in used_ids:
			var pos:Vector3=vertices[i];sample_count+=1
			all_inside=all_inside and p.lava_signed_distance(pos.x,pos.z)<0.
			normal_ok=normal_ok and normals[i].is_finite() and normals[i].y>0.
			min_relief=minf(min_relief,uv[i].x);max_relief=maxf(max_relief,uv[i].x)
		for j in range(0,ids.size(),3):
			var a:Vector3=vertices[ids[j]];var b:Vector3=vertices[ids[j+1]];var c:Vector3=vertices[ids[j+2]]
			var center:Vector3=(a+b+c)/3.
			all_inside=all_inside and p.lava_signed_distance(center.x,center.z)<0.
		for j in range(0,used_ids.size(),maxi(1,used_ids.size()/8)):
			var pos:Vector3=vertices[used_ids[j]]
			var lift:=pos.y-p.collision_height(pos.x,pos.z)
			min_lift=minf(min_lift,lift);max_lift=maxf(max_lift,lift)
			height_ok=height_ok and lift>=.023 and lift<=.227
		# The same world-metre relief on both sides of all common tile edges.
		var o:=l._origin(k)
		for j in 12:
			var a:=o+Vector2(0,j);var b:=a+Vector2(0,1.);var q:=a+Vector2(0,.5)
			var e:=absf(CalderaLavaGeometry.edge_relief(q,Vector2(0,j+.5))-lerpf(CalderaLavaGeometry.relief(a),CalderaLavaGeometry.relief(b),.5))
			mixed_error=maxf(mixed_error,e)
	check(nears==sites.size() and fars==sites.size() and sample_count>1000 and all_inside,"actual geometry coverage all 5 pools, 3 feeders, 8 compass fissure sites and exact SDF")
	check(height_ok and max_lift-min_lift>.09 and max_relief-min_relief>.10,"true uneven shallow 3D geometry, bounded above authoritative actual ground")
	check(normal_ok and mixed_error<.00001,"physical-facing mesh normals and exact mixed LOD boundary relief")
	var center:=CalderaRadialRegion.CRATER
	var site3:=Vector3(center.x,p.collision_height(center.x,center.y),center.y)
	w.sync_region(site3)
	var queued:=l.pending.size()
	await ticks(4)
	check(queued>0 and (not l.build_job.is_empty() or l.pending.size()<queued),"normal actual streaming advances a bounded incremental construction job")
	l.drain_pending();await ticks(2)
	check(l.active_tiles.size()>0 and l.peak_triangles>0 and l.peak_active<=CalderaLavaGeometry.MAX_ACTIVE and l.cached.size()<=CalderaLavaGeometry.MAX_CACHED,"actual bounded native mesh tile streaming")
	check(l.find_children("*","CollisionObject3D",true,false).is_empty(),"visual mesh descendants contain no collision objects")
	var q:=PhysicsRayQueryParameters3D.create(site3+Vector3.UP*2.,site3-Vector3.UP*2.,1);q.exclude=[g.tire.get_rid()]
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
	check(not hit.is_empty() and hit.collider==w.surface and absf(hit.position.y-site3.y)<.035,"Jolt ray hits original exact terrain beneath visual lava")
	# Explicit largest tire safety envelope; same material uses actual per-tire sizes.
	l.set_subject(site3,2.0145,1.495);l.step(.1)
	check(l.exclusion>2.41 and l.material.get_shader_parameter("tire_world")==site3 and is_equal_approx(float(l.material.get_shader_parameter("tire_clearance")),l.exclusion),"actual 4.029m tire visual exclusion envelope")
	var caps_safe:=true;var peak_caps:=0;var peak_vapor:=0;var vapor_safe:=true
	for i in 90:
		l.step(.075);var mm:=l.bubble_node.multimesh
		peak_caps=maxi(peak_caps,mm.visible_instance_count)
		caps_safe=caps_safe and l.bubble_positions.size()==mm.visible_instance_count
		peak_vapor=maxi(peak_vapor,l.vapor_node.multimesh.visible_instance_count)
		vapor_safe=vapor_safe and l.vapor_sources.size()==l.vapor_node.multimesh.visible_instance_count
		for a in l.vapor_sources:vapor_safe=vapor_safe and p.lava_signed_distance(a.x,a.z)<0.
		for j in mm.visible_instance_count:
			var v:Vector3=l.bubble_positions[j]
			if DisplayServer.get_name()!="headless":caps_safe=caps_safe and mm.get_instance_transform(j).origin.distance_to(v)<.0001
			caps_safe=caps_safe and p.lava_signed_distance(v.x,v.z)<0. and Vector2(v.x-site3.x,v.z-site3.z).length()>l.exclusion
	check(peak_caps>0 and peak_caps<=CalderaLavaGeometry.BUBBLES and caps_safe,"real animated 3D bubble caps bounded and outside selected tire")
	check(peak_vapor>0 and peak_vapor<=CalderaLavaGeometry.VAPOR_CAP and vapor_safe,"bounded local gas wisps on actual exposed physical hazard anchors")
	print("LAVA_GEOMETRY_QA ",JSON.stringify({"sites":sites.size(),"near_families":nears,"far_families":fars,"triangles_survey":tris,"vertices_survey":sample_count,"min_lift":min_lift,"max_lift":max_lift,"min_relief":min_relief,"max_relief":max_relief,"mixed_edge_error":mixed_error,"peak_active":l.peak_active,"peak_triangles":l.peak_triangles,"max_build_ms":l.max_build_ms,"max_slice_ms":l.max_slice_ms,"peak_caps":peak_caps,"peak_local_vapor":peak_vapor,"cache":l.cached.size()}))
	print("CALDERA LAVA GEOMETRY QA ",tests," checks, ",failures," failures");quit(int(failures>0))
