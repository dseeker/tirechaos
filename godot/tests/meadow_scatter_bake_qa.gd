extends SceneTree
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var game:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	var w:MountainWorld=game.world
	var author:=IrishMeadowArt.new();w.add_child(author)
	var area:=Rect2(Vector2(-24,-24),Vector2(72,48))
	author.world=w;author._bake_catalog("web")
	var proton=preload("res://tools/proton_meadow_author.gd")
	var plan:MeadowScatterBake=await proton.bake(w,author,"web",area)
	check(plan.layout_backend.begins_with("protonscatter@"),"actual pinned upstream modifier stack produces layout")
	check(plan.count>100 and plan.cells.size()>10,"actual bounded multi-cell recipe")
	var repeat:MeadowScatterBake=await proton.bake(w,author,"web",area)
	check(plan.placement_digest()==repeat.placement_digest(),"same terrain/profile/seed exact deterministic transform digest")
	var subset:MeadowScatterBake=await proton.bake(w,author,"web",Rect2(Vector2(0,-12),Vector2(24,24)))
	var stable:=true
	for cell in subset.cells:stable=stable and plan.cells.has(cell) and subset.cells[cell]==plan.cells[cell]
	check(stable and subset.count>0,"independent cell bake identical within a larger authored region")
	var grid:=MeadowScatterBake.exclusion_grid(w)
	var grounded:=true;var clear:=true;var valid:=true
	var min_gap:=INF
	for cell in plan.cells:
		var records:PackedFloat32Array=plan.cells[cell]
		for i in range(0,records.size(),MeadowScatterBake.STRIDE):
			var p:=Vector2(records[i+1],records[i+3])
			grounded=grounded and absf(records[i+2]+.009-w._lake_ground_height(p.x,p.y))<.003
			clear=clear and MeadowScatterBake.clear_site(grid,p)
			valid=valid and int(records[i])>=0 and int(records[i])<author.baked_meshes.size() and records[i+5]>.7 and records[i+5]<1.4
	check(grounded and clear and valid,"actual production terrain triangles, collision/target clearance and source metre scale")
	var path:="user://meadow_bake_qa.res"
	check(ResourceSaver.save(plan,path,ResourceSaver.FLAG_COMPRESS)==OK,"editor-compatible compressed native resource saved")
	var reopened:=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as MeadowScatterBake
	check(reopened!=null and reopened.placement_digest()==plan.placement_digest(),"saved resource round trips exact cell transforms")
	var old_targets:=w.targets.get_child_count()
	var old_bodies:=w.scenery.fixed.size()+w.scenery.loose.size()
	var player:=IrishMeadowArt.new();w.add_child(player)
	check(player.build_baked(w,reopened,"web",Vector3(w.START,w.height(w.START,0),0)),"actual resource instantiates native MultiMesh per cell/variant")
	check(player.baked_live_instances>0 and player.baked_live_instances<=plan.count and player.baked_live_batches>0,"bounded live per-cell mesh/instance count")
	var first:=player.baked_live.keys()
	player.sync_baked(Vector3(45,w.height(45,0),0))
	check(player.baked_live.keys()!=first and player.baked_lod_switches>0,"live spatial cell residency and actual mesh HLOD changes")
	check(w.targets.get_child_count()==old_targets and w.scenery.fixed.size()+w.scenery.loose.size()==old_bodies,"foliage pilot preserves all actual scored targets and physical scenery")
	# The existing real scenery hull pipeline opts into collision only for
	# selected visible rock records, not vegetation. Test actual Jolt ray.
	var rock:=w._import_mesh("boulder")
	var p:=Vector2(38,34)
	var tr:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1.25),Vector3(p.x,w.height(p.x,p.y)-.10,p.y))
	var anchors:=w.scenery.rocks(rock,[tr] as Array[Transform3D])
	check(anchors.size()==1 and w.scenery.fixed.size()+w.scenery.loose.size()==old_bodies+1,"explicit real scanned rock opt-in creates extra physical hull only when requested")
	var body:StaticBody3D=w.scenery.fixed.back()
	var mesh_visual:=MeshInstance3D.new();mesh_visual.mesh=rock;mesh_visual.transform=tr;w.add_child(mesh_visual)
	await physics_frame
	var q:=PhysicsRayQueryParameters3D.create(body.global_position+Vector3.UP*5,body.global_position-Vector3.UP*3,1)
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
	check(not hit.is_empty() and hit.collider==body,"actual Jolt ray hits selected visible rock's matched collision hull")
	print("SCATTER QA ",checks," checks, ",bad," failures; digest=",plan.placement_digest()," placements=",plan.count," cells=",plan.cells.size()," active=",player.baked_live_instances," active triangles=",player.baked_live_triangles," batches=",player.baked_live_batches," switches=",player.baked_lod_switches)
	quit(1 if bad>0 else 0)
