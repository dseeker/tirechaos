extends SceneTree
# Exact actual fan mesh, source posts, cross-LOD seam and single physical
# Swiss tile Jolt ray regression. No full stage, render or altered geometry.
const Policy=preload("res://scripts/swiss/swiss_crag_lod_policy.gd")
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func _triangles(mesh:ArrayMesh)->int:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
func _edge(mesh:ArrayMesh,axis:int,value:float)->Dictionary:
	var result:Dictionary={}
	for p:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(p[axis]-value)>.001:continue
		var other:=p.z if axis==0 else p.x
		var key:=roundi(other/10.)
		if result.has(key) and absf(float(result[key])-p.y)>.0001:return {}
		result[key]=p.y
	return result
func _mesh_error(w:SwissTerrain,k:Vector2i,mesh:ArrayMesh)->Dictionary:
	var a:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var samples:Dictionary={}
	var source_error:=0.0
	for p in v:
		var gx:=k.x*64+roundi(p.x/10.);var gz:=k.y*64+roundi(p.z/10.)
		source_error=maxf(source_error,absf(p.y-w._sample_vertex(gx,gz)))
	for i in range(0,index.size(),3):
		var h0:=v[index[i]];var h1:=v[index[i+1]];var h2:=v[index[i+2]]
		var p0:=Vector2(h0.x,h0.z);var p1:=Vector2(h1.x,h1.z);var p2:=Vector2(h2.x,h2.z)
		var d1:=p1-p0;var d2:=p2-p0;var det:=d1.cross(d2)
		if absf(det)<.001:continue
		var xmin:=roundi(minf(h0.x,minf(h1.x,h2.x))/10.)
		var xmax:=roundi(maxf(h0.x,maxf(h1.x,h2.x))/10.)
		var zmin:=roundi(minf(h0.z,minf(h1.z,h2.z))/10.)
		var zmax:=roundi(maxf(h0.z,maxf(h1.z,h2.z))/10.)
		for z in range(zmin,zmax+1):
			for x in range(xmin,xmax+1):
				var d:=Vector2(x*10.,z*10.)-p0
				var u:=d.cross(d2)/det;var t:=d1.cross(d)/det
				if u<-.00001 or t<-.00001 or u+t>1.00001:continue
				samples[Vector2i(x,z)]=h0.y+(h1.y-h0.y)*u+(h2.y-h0.y)*t
	var square:=0.;var max_error:=0.
	for key:Vector2i in samples:
		var e:=absf(float(samples[key])-w._sample_vertex(k.x*64+key.x,k.y*64+key.y))
		square+=e*e;max_error=maxf(max_error,e)
	return {"posts":samples.size(),"rmse":sqrt(square/maxi(1,samples.size())),"max":max_error,"emitted_source_error":source_error}
func _one_physics_tile(k:Vector2i,enabled:bool,points:Array[Vector2])->Dictionary:
	var w:=SwissTerrain.new();w.crag_lod_enabled=enabled;root.add_child(w)
	var dummy:=MeshInstance3D.new();w.add_child(dummy);w.coarse[k]=dummy
	w._activate(k)
	for tick in 3:await physics_frame
	var rows:Array=[]
	var max_error:=0.
	for p in points:
		var h:=w.height(p.x,p.y)
		var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,h+80,p.y),Vector3(p.x,h-80,p.y),1)
		var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			rows.append({"hit":false,"h":h});continue
		var hit_position:Vector3=hit.position
		var e:=absf(hit_position.y-h);max_error=maxf(max_error,e)
		rows.append({"hit":true,"h":h,"ray_y":hit_position.y,"kind":str(hit.collider.get_meta("surface_kind"))})
	w.queue_free()
	for tick in 3:await physics_frame
	return {"rows":rows,"max_error":max_error}
func _run()->void:
	var native_count:=0;var native_tris:=0;var web_tris:=0;var web2:=0;var web4:=0
	for z in 16:
		for x in 16:
			var k:=Vector2i(x,z)
			var n:=Policy.stride(k,4,true);var b:=Policy.stride(k,8,true)
			native_count+=int(n==2);native_tris+=Policy.triangle_count(n)
			web2+=int(b==2);web4+=int(b==4);web_tris+=Policy.triangle_count(b)
	_check(native_count==48 and native_tris==455680,"whole-map native LOD allocation exactly48 tiles and455680 coarse triangles")
	_check(web2==16 and web4==48 and web_tris==218112,"whole-map Web LOD allocation exactly16+48 tiles and218112 coarse triangles")
	_check(Policy.stride(Vector2i(9,5),4,false)==4 and Policy.stride(Vector2i(9,5),8,false)==8,"baseline opt-out preserves original strides")
	var k:=Vector2i(9,5)
	_check(Policy.stride(k,4,true)==2,"actual highest native source-error saving tile selected")
	var w:=SwissTerrain.new()
	var old:=w._coarse_mesh_at_stride(k,4)
	var new:=w._coarse_mesh_at_stride(k,2)
	var coarse:=w._coarse_mesh_at_stride(k,8)
	_check(_triangles(old)==Policy.triangle_count(4) and _triangles(new)==Policy.triangle_count(2) and _triangles(coarse)==Policy.triangle_count(8),"actual emitted fan triangle counts match declared fixed budgets")
	var e0:=_mesh_error(w,k,old);var e1:=_mesh_error(w,k,new);var e2:=_mesh_error(w,k,coarse)
	print("ACTUAL SOURCE FAN ERROR key=",k," web80m=",e2," native40m=",e0," adaptive20m=",e1)
	_check(e0.posts==4225 and e1.posts==4225 and e2.posts==4225,"actual triangle reconstruction covers all65x65 genuine source posts")
	_check(e0.emitted_source_error<.0001 and e1.emitted_source_error<.0001 and e2.emitted_source_error<.0001,"all emitted mesh vertex elevations equal actual source posts")
	_check(e1.rmse<e0.rmse*.75 and e1.max<e0.max and e1.rmse<e2.rmse,"actual selected tile interpolation improves against both fixed mesh LODs")
	for step in [2,4,8]:
		var adjacent_x:=w._coarse_mesh_at_stride(k+Vector2i.RIGHT,step)
		var adjacent_z:=w._coarse_mesh_at_stride(k+Vector2i.DOWN,step)
		var east:=_edge(new,0,640.);var west:=_edge(adjacent_x,0,0.)
		var south:=_edge(new,2,640.);var north:=_edge(adjacent_z,2,0.)
		_check(east.size()==65 and east==west,"actual east seam shares all65 true heights against stride"+str(step))
		_check(south.size()==65 and south==north,"actual south seam shares all65 true heights against stride"+str(step))
	w.crag_lod_enabled=false;var f0:=w._fine_mesh(k)
	w.crag_lod_enabled=true;var f1:=w._fine_mesh(k)
	_check(f0.surface_get_arrays(0)==f1.surface_get_arrays(0),"actual near/contact mesh arrays byte-equivalent independent of render-only LOD")
	var origin:=w._chunk_origin(k)
	var points:Array[Vector2]=[]
	for p in [Vector2(45,55),Vector2(121.5,248.2),Vector2(307,362),Vector2(489.3,519.7),Vector2(602.2,45.8)]:points.append(Vector2(origin.x,origin.z)+p)
	w.free()
	var r0:=await _one_physics_tile(k,false,points)
	var r1:=await _one_physics_tile(k,true,points)
	print("ACTUAL JOLT BEFORE ",r0," AFTER ",r1)
	_check(r0.rows.size()==5 and r1.rows.size()==5 and r0.rows.all(func(row):return row.hit) and r1.rows.all(func(row):return row.hit),"actual Jolt rays hit all5 independently built physical tiles on both flag states")
	_check(r0.max_error<.01 and r1.max_error<.01 and r0.rows==r1.rows,"actual collision height and kind unchanged; all5 rays within1cm authoritative height")
	print("SWISS ADAPTIVE CRAG LOD QA ",checks," assertions, ",failed," failures")
	quit(failed)
