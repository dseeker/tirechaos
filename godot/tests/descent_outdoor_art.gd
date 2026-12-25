extends SceneTree
# Verifies quality-path artifacts without assuming that headless implies GPU rendering.
var total:=0
var failed:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	total+=1
	if not ok: failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var world:=MountainWorld.new()
	root.add_child(world)
	world.build(0,true)
	await process_frame
	check(world.env.tonemap_mode==Environment.TONE_MAPPER_AGX,"AgX tone mapping")
	check(world.env.background_intensity>=8000.0 and world.env.background_intensity<20000.0,"calibrated sky luminance")
	check(world.env.sky.sky_material is ShaderMaterial,"sky luminance source and separate solar disk")
	check(world.env.ssao_enabled and world.env.ssil_enabled,"high-detail AO and indirect lighting")
	var suns:=world.find_children("*","DirectionalLight3D",false,false)
	check(suns.size()==1,"one directional sun")
	if not suns.is_empty():
		var sun:=suns[0] as DirectionalLight3D
		check(sun.light_intensity_lux>50000.0 and sun.light_intensity_lux<100000.0 and sun.shadow_enabled,"photometric sunlight and cast shadows")
		check(absf(sun.basis.z.y-sin(deg_to_rad(43.1)))<0.015,"shadow direction matches measured panorama elevation")
	var cover:=world.ground_material.get_shader_parameter("cover_albedo") as Texture2D
	check(cover!=null and cover.resource_path.ends_with("short_grass_albedo.jpg"),"new turf PBR material selected")
	var tree_count:=0
	var grass_count:=0
	var backdrop_count:=0
	var padded_leaf_found:=false
	for c in world.get_children():
		if c.name.begins_with("DistantLandscape"):
			backdrop_count+=1
			check(c is MeshInstance3D and c.get_child_count()==0,"backdrop render-only mesh")
		elif c.name.begins_with("TreeCopses"):
			tree_count+=c.multimesh.instance_count
			check(c.multimesh.mesh.get_surface_count()==3,"tree contains trunk, branches and canopy")
			for i in c.multimesh.mesh.get_surface_count():
				var m:=c.multimesh.mesh.surface_get_material(i) as StandardMaterial3D
				if m!=null and m.albedo_texture!=null and m.albedo_texture.resource_path.ends_with("windswept_leaf_padded_color.png"):
					padded_leaf_found=true
		elif c.name.begins_with("Meadow"):
			grass_count+=c.multimesh.instance_count
	print("OUTDOOR COUNTS trees=%d grass=%d backdrop=%d"%[tree_count,grass_count,backdrop_count])
	check(tree_count>20,"natural tree copses")
	check(padded_leaf_found,"leaf atlas padding bound to actual canopy material")
	check(grass_count>20000,"dense grass geometry layer")
	check(backdrop_count==4,"continuous horizon backdrop")
	check(world.target_count==51 and world.hazard_count==3,"target and hazard counts preserved")
	check(world.outside_map(Vector3(MountainWorld.MAP_MAX_X+2,0,0)),"backdrop does not change run boundary")
	world.step_life(0.1,Vector3(-12,world.height(-12,0),0),1.0)
	var near_count:=0
	for cell in world.meadow_cells:
		if cell.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON: near_count+=1
	check(near_count>0 and near_count<world.meadow_cells.size(),"shadow budget follows only nearby vegetation cells")
	print("OUTDOOR QA %d assertions, %d failures"%[total,failed])
	quit(failed)
