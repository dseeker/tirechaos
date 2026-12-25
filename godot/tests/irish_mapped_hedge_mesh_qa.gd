extends SceneTree
# Lightweight actual Godot topology/real source UV validation; no game world.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func run()->void:
	var art:=IrishMappedHedgeArt.new()
	var owner:=RegionalUplandLandscape.new()
	for i in 3:
		var mesh:=art._shell(i)
		var box:=mesh.get_aabb()
		var data:=mesh.surface_get_arrays(0)
		var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
		check(mesh.get_faces().size()/3==160,"true bounded 3D shell topology variant "+str(i))
		check(box.size.x>.82 and box.size.z>.55 and box.size.y>.65 and box.position.y<.06,"actual grounded volumetric AABB "+str(i))
		var valid_normals:=true
		for n in normals:valid_normals=valid_normals and n.is_finite() and n.length()>.8
		check(valid_normals,"actual finite generated normals "+str(i))
		print("HEDGE SHELL ",i," ",box)
	var original:=owner._mesh_asset("windswept_tree")
	var reduced:=owner._mesh_asset("windswept_tree_upland_far")
	if original.is_empty() or reduced.is_empty():
		check(false,"actual licensed source imported");quit(1);return
	check(owner._bind(reduced[0],original[0]),"actual source leaf material bound")
	var leaves:=art._extract_canopy(owner,reduced[0])
	check(leaves!=null,"real normalized source leaf/branch proxy")
	if leaves:
		check(leaves.get_surface_count()==2 and leaves.get_faces().size()/3==1537,"actual full reduced leaf+branch topology, no source trunk")
		check(leaves.get_aabb().size.is_equal_approx(Vector3(1.07,1.08,1.12)),"true local normalized source bounds")
		var same_uv:=true
		for i in leaves.get_surface_count():
			var found:=false
			var mat:=leaves.surface_get_material(i)
			for j in reduced[0].get_surface_count():
				if mat==reduced[0].surface_get_material(j):
					found=true
					same_uv=same_uv and leaves.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==reduced[0].surface_get_arrays(j)[Mesh.ARRAY_TEX_UV]
			same_uv=same_uv and found
		check(same_uv,"actual source UVs and corrected materials preserved")
		print("HEDGE SOURCE ",leaves.get_aabb()," tris=",leaves.get_faces().size()/3)
	art.free();owner.free()
	print("MAPPED HEDGE MESH QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
