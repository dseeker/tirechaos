extends SceneTree
## Retain actual authoritative relief and lava protection under the opt-in
## field. The mesh/collider check uses real streamed geometry, not inference.
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var old:=CalderaRadialRegion.new();old.configure();old.enable_rugged_geology()
	var p:=CalderaErodedRegion.new();p.configure()
	var max_delta:=0.0;var worst:=Vector2.ZERO;var sum_delta:=0.0;var protected:=0;var max_protected:=0.0;var dry:=0
	var low:=INF;var high:=-INF;var old_low:=INF;var old_high:=-INF;var n:=0
	var sdf_error:=0.0
	for x in range(-2160,2161,32):
		for z in range(-2160,2161,32):
			var h:=p.height(x,z);var prev:=old.height(x,z);var delta:=absf(h-prev)
			var d:=p.lava_signed_distance(x,z);sdf_error=maxf(sdf_error,absf(d-old.lava_signed_distance(x,z)))
			low=minf(low,h);high=maxf(high,h);old_low=minf(old_low,prev);old_high=maxf(old_high,prev)
			if d<=12.0 or Vector2(x,z).distance_to(CalderaRadialRegion.START_RIM)<=26.0:
				protected+=1;max_protected=maxf(max_protected,delta)
			else:dry+=1
			if delta>max_delta:max_delta=delta;worst=Vector2(x,z)
			sum_delta+=delta;n+=1
	check(p.minimum==old.minimum and p.maximum==old.maximum and p.fine_spacing_m==old.fine_spacing_m and p.radial_launch,"original 4.48km real map and 1m physics")
	check(max_protected<.0001 and sdf_error==0.0 and protected>100,"unchanged tested dry/lava boundary, protected pool and crown surface")
	check(absf((high-low)-(old_high-old_low))<5.0 and max_delta<old.drop*.05 and sum_delta/n<6.0,"major geographic relief retained, not flattening, bounded local weathering")
	print("RELIEF ",JSON.stringify({"protected":protected,"sdf_error":sdf_error,"max_protected_delta":max_protected,"height_range":[low,high],"original_height_range":[old_low,old_high],"max_delta":max_delta,"max_delta_site":[worst.x,worst.y],"max_delta_fraction_of_original_drop":max_delta/old.drop,"mean_delta":sum_delta/n,"dry_samples":dry}))
	var start:=p.height(-12,0)
	for branch in 8:
		var q:=p.route_point(500.0,branch);var d:=p.destination_positions()[branch]
		check(p.height(q.x,q.y)<start-65.0 and p.destination(d)==branch and not p.outside(d),"actual downhill/outlet bearing %d"%branch)
	var land:=Node3D.new();root.add_child(land)
	var surface:=StaticBody3D.new();surface.collision_layer=1;land.add_child(surface)
	var stream:=RegionalTerrainStream.new();land.add_child(stream);stream.configure(land,p,surface,null)
	var positions:Array[Vector2]=[Vector2(-12.2,.3),Vector2(50.2,0.4),Vector2(1465.820,-295.769),Vector2(1451.617,-274.644)]
	for i in 8:positions.append(p.route_point(420.0+float(i)*180.0,i,65.3))
	var max_error:=0.0;var mesh_error:=0.0
	for q in positions:
		var h:=p.collision_height(q.x,q.y);var pos:=Vector3(q.x,h,q.y)
		stream.sync(pos)
		for i in 2:await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*30.0,pos-Vector3.UP*30.0,1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		var err:=absf(float(hit.get("position",Vector3.INF).y)-h);max_error=maxf(max_error,err)
		check(hit.get("collider")==surface and err<.025,"exact Jolt actual terrain ray "+str(q))
		var key:=stream._key(pos);var data:Dictionary=stream._prepare_dense_arrays(key)
		var vertices:PackedVector3Array=data.arrays[Mesh.ARRAY_VERTEX];var origin:=stream._origin(key)
		for i in range(0,vertices.size(),257):
			var v:=vertices[i]+origin;mesh_error=maxf(mesh_error,absf(v.y-p.height(v.x,v.z)))
	check(mesh_error<.025 and stream.peak_fine<=6 and stream.peak_collision_triangles<=307200,"actual emitted fine mesh posts and bounded collider residency")
	print("ERODED PHYSICAL ",JSON.stringify({"max_jolt_height_error_m":max_error,"max_emitted_mesh_post_error_m":mesh_error,"stream":stream.snapshot()}))
	print("ERODED GEOMETRY QA ",checks-failures,"/",checks);quit(failures)
