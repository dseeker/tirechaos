extends SceneTree
# Actual game terrain-stream visual apron mesh builder, invoked headless.
# No viewport raster proof; four actual MeshInstance resources and no
# physics body changes. A separate native matched screenshot is required.
const A=preload("res://scripts/scenic_terrain_apron.gd")
const D=preload("res://scripts/irish_dingle_apron.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var game:Variant=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(game);current_scene=game
	for i in range(18):await physics_frame
	var world:MountainWorld=game.world
	var p:=world.regional_profile as IrishRegionalTerrain
	var stream:RegionalTerrainStream=world.regional_stream
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_dingle_skyline")
	check(p!=null and p.dingle_apron_active==requested and p.dingle_apron_field.values.size()==(23707 if requested else 0),"actual loaded profile/source")
	check(game.exploration_mode and game.tire.freeze and game.state=="READY","actual Free Exploration READY")
	var pose:Vector3=game.tire.global_position
	var shapes:=world.surface.get_child_count()
	# Standard native configure skips this visual-only ring on headless; use
	# exactly that shared production method, not recreated fixture polygons.
	stream._build_far_landscape()
	var rows:Array=[]
	var spacing:=D.SPACING if requested else A.OUTER_STEP_M
	var bounds:=A.bounds(p)
	var ax:=A.axis(p.minimum.x,p.maximum.x,p.coarse_spacing_m,spacing,bounds.position.x,bounds.end.x)
	var az:=A.axis(p.minimum.y,p.maximum.y,p.coarse_spacing_m,spacing,bounds.position.y,bounds.end.y)
	var areas:=[ [ax.low,az.full],[ax.high,az.full],[ax.inside,az.low],[ax.inside,az.high] ]
	var seen_edge:=0;var exact_edge:=0
	for i in range(4):
		var node:=stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		check(node!=null and node.mesh!=null,"actual apron MeshInstance "+str(i))
		if node==null:continue
		var arr:Array=node.mesh.surface_get_arrays(0)
		var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var xs:PackedFloat32Array=areas[i][0];var zs:PackedFloat32Array=areas[i][1]
		var core:=xs.size()*zs.size();var max_y_error:=0.;var max_normal_error:=0.;var source_posts:=0;var actual_distal_error:=0.
		var complete:=v.size()>=core and n.size()==v.size() and idx.size()>=(xs.size()-1)*(zs.size()-1)*6
		if complete:
			for j in range(core):
				var pt:Vector3=v[j];var q:=Vector2(pt.x,pt.z)
				max_y_error=maxf(max_y_error,absf(pt.y-A.height(q,p)))
				max_normal_error=maxf(max_normal_error,n[j].distance_to(A.normal(q,p)))
				var d:=q.distance_to(A.clamped_point(q,p))
				if d<.00001:
					seen_edge+=1
					if absf(pt.y-p.height(q.x,q.y))<.00002:exact_edge+=1
				if requested and d>=D.TRANSITION:
					source_posts+=1
					actual_distal_error=maxf(actual_distal_error,absf(pt.y-p.dingle_apron_field.height(q)))
		check(complete and max_y_error<.00002 and max_normal_error<.0002,"actual core mesh sampled height and normals "+str(i))
		if requested:check(source_posts>500 and actual_distal_error<.00002,"actual distal real source geometry "+str(i))
		rows.append({"strip":i,"core_vertices":core,"actual_vertices":v.size(),"triangles":idx.size()/3,"source_posts":source_posts,"source_error":actual_distal_error,"height_error":max_y_error,"normal_error":max_normal_error})
	check(seen_edge>50 and seen_edge==exact_edge,"all actual core boundary vertices exact float32")
	check(world.surface.get_child_count()==shapes and game.tire.global_position==pose and game.tire.freeze and not FileAccess.file_exists("user://descent_career_v2.cfg"),"visual only: actual collider/tire/career unchanged")
	print("IRISH_DINGLE_APRON_ACTUAL_MESH ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":p.dingle_apron_active,"spacing":spacing,"edge_vertices":seen_edge,"edge_exact":exact_edge,"rows":rows,"native_raster_proven":false}))
	game.trace.close()
	quit(0 if failures==0 else 1)
