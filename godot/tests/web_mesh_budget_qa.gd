extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func count(mesh:Mesh)->int:
	var n:=0
	for s in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(s)
		n+=(a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size()/3)
	return n
func run()->void:
	for pair in [["boulder",650],["windswept_tree",1800],["alpine_fir",1800],["dairy-cow",1500],["hooded-crow",650],["crate",650]]:
		var node:Node=load("res://assets/models/"+pair[0]+".glb").instantiate()
		var visual:MeshInstance3D=node.find_children("*","MeshInstance3D",true,false)[0]
		var original:Mesh=visual.mesh
		var before:=count(original)
		var lower:=WebProfile.reduced_mesh(original,pair[1])
		var after:=count(lower)
		print("LOD ",pair[0]," ",before," -> ",after)
		check(after<before and after>0,"actual imported LOD reduces "+pair[0])
		check(count(original)==before and original.get_aabb().is_equal_approx(lower.get_aabb()),"source collision geometry untouched and bounds retained "+pair[0])
		if pair[0] in ["dairy-cow","hooded-crow"]:
			check(lower.surface_get_arrays(0)[Mesh.ARRAY_BONES].size()>0,"actual skin bone data retained "+pair[0])
		node.free()
	var world:=MountainWorld.new()
	root.add_child(world)
	var farm:=IrishFarmProps.new()
	world.add_child(farm)
	farm.configure(world)
	# Feed the real authored stone mesh batch helper, not the physical bodies.
	# Per-section body shapes are verified by the independent farm release QA.
	farm.web_base_batches[Vector3i(0,1,-1)]=[Transform3D(Basis.IDENTITY,Vector3(19,0,-16)),Transform3D(Basis.from_scale(Vector3(.5,.4,.7)),Vector3(21,0,-14))]
	farm._flush_web_base_stones()
	var batch:MultiMeshInstance3D=farm.get_node("WebWallBase_0_1_-1")
	check(batch.multimesh.instance_count==2 and farm.web_base_render_count==1 and farm.web_base_batches.is_empty(),"two anchored source visuals packed into one spatial draw batch")
	check(batch.position.is_equal_approx(Vector3(18,0,-18)),"actual 18m spatial batch origin retained; dummy renderer has no instance-buffer readback")
	world.targets.free()
	world.debris.free()
	world.queue_free()
	await process_frame
	print("WEB MESH BUDGET QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
