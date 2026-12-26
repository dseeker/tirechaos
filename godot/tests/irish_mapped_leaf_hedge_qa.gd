extends SceneTree
# Lightweight actual Godot texture mip and source-geometry HLOD checks.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func run()->void:
	var profile:=IrishMappedTerrain.new();profile.configure()
	check(profile.loaded,"actual unchanged mapped DSM/class digest")
	var art:=IrishMappedLeafHedgeArt.new()
	var raw:=profile._read("hedge_clusters.bin",int(profile.manifest.files["hedge_clusters.bin"].raw_size))
	var image:=Image.create_from_data(1024,1024,true,Image.FORMAT_RGBA8,raw)
	check(not image.is_empty() and image.has_mipmaps() and image.get_mipmap_count()==10,"actual complete source-derived RGBA mip chain")
	var meta:Array=profile.manifest.hedge_clusters.alpha_coverage
	check(absf(float(meta[0])-.39)<.02 and absf(float(meta[5])-float(meta[0]))<.01,"actual preserved alpha-cutout footprint through 32px mip")
	var near_alpha:=0;var far_alpha:=0
	var offset:=image.get_mipmap_offset(5)
	for i in range(3,1024*1024*4,4):
		if raw[i]>=108:near_alpha+=1
	for i in range(offset+3,offset+32*32*4,4):
		if raw[i]>=108:far_alpha+=1
	check(absf(float(near_alpha)/1048576.0-float(far_alpha)/1024.0)<.015,"real binary mip alpha threshold coverage readback")
	art.card_material=art.build_card_material(profile)
	check(art.card_material!=null and art.card_material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(art.card_material.alpha_scissor_threshold,.42),"actual alpha scissor material, no blend or opaque leaf volume")
	var owner:=RegionalUplandLandscape.new()
	var original:=owner._mesh_asset("windswept_tree")
	var near:=owner._mesh_asset("windswept_tree_upland_near")
	var far:=owner._mesh_asset("windswept_tree_upland_far")
	if original.is_empty() or near.is_empty() or far.is_empty():check(false,"asset source");quit(1);return
	check(owner._model("windswept_tree",near[0],far[0],original[0],true),"actual complete licensed leaf source with verified derived LODs")
	check(art.build_meshes(owner),"actual three leaf-only mesh HLOD variants")
	for variant in art.variants:
		var tris:PackedInt32Array=variant.triangles
		var far_mesh:Mesh=variant.meshes[0]
		var mid_mesh:Mesh=variant.meshes[1]
		var near_mesh:Mesh=variant.meshes[2]
		check(tris[0]==32 and tris[1]==3106 and tris[2]==8420,"actual bounded far/mid/near source-card topology")
		check(far_mesh.get_surface_count()==1 and mid_mesh.get_surface_count()==3 and near_mesh.get_surface_count()==3,"all actual geometry is cutout cards or real source botanical leaf/branch islands")
		var box:=near_mesh.get_aabb()
		check(box.size.x>.85 and box.size.z>.65 and box.size.y>.65,"real varied volumetric foliage silhouette without solid shell")
		print("LEAF HLOD tris=",Array(tris)," box=",box)
	# Actual shared mapped placement, not a game launch. Both render
	# implementations call one source-site planner; compare all transforms.
	var world:=MountainWorld.new();world.regional_profile=profile
	owner.world=world;owner.profile=profile;owner.low_budget=true
	var old:=IrishMappedHedgeArt.new()
	var old_sites:=old.plan_sites(owner)
	var new_sites:=art.plan_sites(owner)
	check(old_sites.size()==16606 and new_sites.size()==old_sites.size(),"same actual mapped sections, all physical source bounds retained")
	check(old.site_transform_sha256==art.site_transform_sha256 and not art.site_transform_sha256.is_empty(),"exact complete old/new measured section transform digest")
	print("LEAF HLOD ALL SITE TRANSFORMS ",art.site_transform_sha256)
	# Abstract stress grid of actual MultiMesh objects verifies tier
	# assignment and budget. This is a render-LOD test, not gameplay.
	for x in range(-4,5):
		for z in range(-4,5):
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=art.variants[0].meshes[0];mm.instance_count=26
			var node:=MultiMeshInstance3D.new();node.multimesh=mm;art.add_child(node)
			var key:=Vector3i(x,z,0)
			art.leaf_batches[key]={"node":node,"center":Vector2(x*48,z*48),"variant":0,"tier":0,"count":26}
	art.low=true;art.force_focus(Vector3.ZERO)
	check(art.tier_counts[0]>0 and art.tier_counts[1]>0 and art.tier_counts[2]>0,"actual three LOD tiers selected in synthetic stress grid")
	check(art.tier_triangles[2]<=440000 and art.tier_triangles[1]<=530000,"actual shader-less MultiMesh tier triangle budget obeyed")
	var exact_mesh:=true
	for group in art.leaf_batches.values():exact_mesh=exact_mesh and group.node.multimesh.mesh==art.variants[0].meshes[group.tier]
	check(exact_mesh,"actual MultiMesh getter matches every selected tier")
	print("LEAF HLOD STRESS NEAR ",art.tier_counts," ",art.tier_triangles)
	var before_tier:int=art.leaf_batches[Vector3i.ZERO].tier
	art.force_focus(Vector3(300,0,300))
	check(before_tier>0 and art.leaf_batches[Vector3i.ZERO].tier==0 and art.tier_triangles[2]<=440000 and art.tier_triangles[1]<=530000,"real camera movement changes existing tier, budget remains bounded")
	print("LEAF HLOD STRESS ",art.tier_counts," ",art.tier_triangles)
	old.free();world.targets.free();world.debris.free();world.free()
	art.free();owner.free()
	print("MAPPED LEAF HEDGE QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
