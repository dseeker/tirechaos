extends SceneTree
## Isolated actual 1m terrain-profile/Jolt mesh test. No gameplay claims.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func create_tile(world:Node3D,p:MontanaiaPilotTerrain,center:Vector2)->void:
	var origin:=Vector2(floorf(center.x)-16,floorf(center.y)-16);var body:=StaticBody3D.new();body.position=Vector3(origin.x,0,origin.y)
	var verts:=PackedVector3Array();var indices:=PackedInt32Array()
	for z in 33:
		for x in 33:verts.append(Vector3(x,p.height(origin.x+x,origin.y+z),z))
	for z in 32:
		for x in 32:
			var i:=z*33+x
			for k in [i,i+1,i+33,i+1,i+34,i+33]:indices.append(k)
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var c:=CollisionShape3D.new();c.shape=mesh.create_trimesh_shape();body.add_child(c);world.add_child(body)
func run()->void:
	var p:=MontanaiaPilotTerrain.new();p.configure(2)
	check(p.loaded,"actual full source checksum and decoded Float32: "+p.field.status)
	if not p.loaded:quit(1);return
	check(p.field.samples.size()==6765201,"all 2601² source-derived posts present")
	check(p.dimensions()==Vector2(2560,2560),"actual open square 16×16 full original terrain tiles")
	check(is_equal_approx(p.absolute_elevation(-12,0),2172.815185546875),"actual mapped Campanile near-crest launch elevation")
	check(p.normal_at(-12,0).y>.86,"legal original downhill support candidate, no flattening")
	check(is_equal_approx(p.absolute_elevation(p.refuge.x,p.refuge.y),1204.544677734375),"actual lower refuge source elevation")
	check(p.progress_distance(Vector3(p.refuge.x,p.height(p.refuge.x,p.refuge.y),p.refuge.y))>1790.0,"actual geographic transect >1.79km")
	check(p.destination(Vector3(p.refuge.x,p.height(p.refuge.x,p.refuge.y),p.refuge.y))==0,"optional source refuge milestone")
	var geometry_ok:=true;var bearings_ok:=true
	for i in 8:
		var a:=TAU*float(i)/8.0;var r:=p.radius_at(a);var q:=p.radial_site(a,r)
		bearings_ok=bearings_ok and r>400.0 and p.inside(q,12.0)
		geometry_ok=geometry_ok and not p.outside(Vector3(q.x,p.height(q.x,q.y),q.y))
	check(bearings_ok and geometry_ok,"open geographic bounds in all eight compass directions")
	var out:=p.target_layout();var targets_safe:=true;var unique:=true
	for i in out.size():
		var q:Vector2=out[i].site;targets_safe=targets_safe and p.safe_site(q)
		for j in i:unique=unique and q.distance_to(out[j].site)>=12.0
	check(out.size()>=30 and targets_safe and unique,"existing target kinds, physically safe immutable independent source placements")
	var world:=Node3D.new();root.add_child(world)
	var sites:Array[Vector2]=[Vector2(-12,0),p.refuge]
	for q in sites:create_tile(world,p,q)
	for i in 4:await physics_frame
	var rng:=RandomNumberGenerator.new();rng.seed=24820;var max_err:=0.0;var hits:=0
	for site in sites:
		for i in 20:
			var q:=site+Vector2(rng.randf_range(-8,8),rng.randf_range(-8,8));var y:=p.collision_height(q.x,q.y)
			var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,y+80,q.y),Vector3(q.x,y-80,q.y));var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():hits+=1;max_err=maxf(max_err,absf(float(hit.position.y)-y))
	check(hits==40 and max_err<.005,"40 actual Jolt terrain collision rays match original triangle height, <5mm")
	print("MONTANAIA SOURCE QA ",JSON.stringify({"checks":tests,"failures":failures,"actual_jolt_rays":hits,"max_error_m":max_err,"layout_sites":out.size(),"source":p.survey_snapshot()}));world.queue_free();quit(failures)
