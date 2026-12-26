extends SceneTree
# Actual source-material copy/tone witness, no world or renderer.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func run()->void:
	var p:=IrishMappedTerrain.new();p.configure()
	var art:=IrishMappedLeafHedgeArt.new()
	art.natural_color=false
	var prior:=art.build_card_material(p)
	art.natural_color=true
	var toned:=art.build_card_material(p)
	check(prior!=null and toned!=null and toned.albedo_color.g<prior.albedo_color.g and toned.backlight.g<prior.backlight.g,"actual foliage card material green/backlight gain reduced")
	check(toned.transparency==prior.transparency and toned.alpha_scissor_threshold==prior.alpha_scissor_threshold and toned.texture_filter==prior.texture_filter,"actual cutout/mipmap policy unchanged")
	var owner:=RegionalUplandLandscape.new()
	var original:=owner._mesh_asset("windswept_tree")
	var near:=owner._mesh_asset("windswept_tree_upland_near")
	var far:=owner._mesh_asset("windswept_tree_upland_far")
	if original.is_empty() or near.is_empty() or far.is_empty():check(false,"actual source assets");quit(1);return
	check(owner._model("windswept_tree",near[0],far[0],original[0],true),"actual licensed complete leaf source")
	var mesh:=art._extract_canopy(owner,owner.models[0].far)
	var surface:=-1
	for i in mesh.get_surface_count():
		if "island_tree_02_leaves" in mesh.surface_get_material(i).resource_name:surface=i;break
	check(surface>=0,"actual leaf surface, not branch or trunk")
	if surface>=0:
		var before:=mesh.surface_get_material(surface) as StandardMaterial3D
		var rgb:=before.albedo_color
		var back:=before.backlight
		var vertices:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
		art._tone_source_leaves(mesh)
		var after:=mesh.surface_get_material(surface) as StandardMaterial3D
		check(after!=before and before.albedo_color==rgb and before.backlight==back,"actual hedge material duplicated; shared woodland material unchanged")
		check(after.albedo_color.g<rgb.g and after.backlight.g<back.g and after.albedo_texture==before.albedo_texture,"actual leaf photo retained with reduced green/backlight")
		check(mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]==vertices and mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]==uv,"actual source geometry and UVs unchanged")
		print("HEDGE TONE source=",rgb," -> ",after.albedo_color," backlight=",back," -> ",after.backlight)
	art.free();owner.free()
	print("MAPPED LEAF COLOR QA ",checks," checks, ",bad," failures")
	quit(1 if bad>0 else 0)
