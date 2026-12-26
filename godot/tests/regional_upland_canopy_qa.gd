extends SceneTree
# Real career scene imports actual source geometry. Verify richer canopy
# doesn't change the exact approved spatial plan or source collision basis.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<1 else 0
	var legacy:bool="--legacy-upland-canopy-geometry" in OS.get_cmdline_user_args()
	for stage in [0,1]:
		if stage>0:
			check(g._career_set_stage(stage,CareerProgress.Mode.CAREER),"legal Highland stage")
			await physics_frame
		var geo:RegionalUplandLandscape=g.world.regional_upland_landscape
		if geo==null:quit(1);return
		for model in geo.models:
			if not model.tree or model.role in ["silver-birch","scots-pine"]:continue
			var reference:=geo._mesh_asset(model.role+"_upland_near")[0]
			check(geo._faces(model.near,true)==model.faces and geo._faces(reference,true)==model.faces,"exact unchanged physical wood vertices "+model.role)
			check(model.bounds==reference.get_aabb(),"exact unchanged root/layout mesh bounds "+model.role)
			var rich_ok:bool=model.near_triangles>=reference.get_faces().size()/3 if legacy else model.near_triangles>reference.get_faces().size()/3 and model.far_triangles>model.ultra_triangles
			check(rich_ok,"actual canopy source triangle levels "+model.role)
			print("UPLAND CANOPY MODEL ",model.role," near=",model.near_triangles," mid=",model.far_triangles," ultra=",model.ultra_triangles," solid=",model.faces.size()/3)
		var d:Dictionary
		for plan in geo.plans:
			if geo.models[plan.sku].tree:d=plan;break
		if d.is_empty():quit(1);return
		geo.sync(d.origin,Vector3.ZERO,true)
		var measured:=true
		var source_triangles:=0
		for group in geo.batches.values():
			var model:Dictionary=geo.models[group.sku]
			var expected:Mesh=model.near if group.tier==2 else (model.far if group.tier==1 else model.ultra_far)
			measured=measured and group.node.multimesh.mesh==expected
			source_triangles+=expected.get_faces().size()/3*group.count
		check(measured and geo.peak_visual_triangles>=source_triangles,"actual tier meshes and source triangle accounting")
		print("UPLAND CANOPY digest=",geo.base_layout_digest," stage=",stage," legacy=",legacy," snapshot=",JSON.stringify(geo.snapshot()))
	print("UPLAND CANOPY QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
