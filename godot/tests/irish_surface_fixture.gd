extends SceneTree
# Compact material fixture only. Production meshes, materials, actual source
# plants, lighting and terrain profile. No render mock, no claim of gameplay.
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failed+=1
func run()->void:
	var web:=OS.get_cmdline_user_args().has("--web-budget")
	var render:=DisplayServer.get_name()!="headless"
	var world:=MountainWorld.new()
	root.add_child(world)
	world.add_child(world.targets)
	world.add_child(world.debris)
	world.biome=0
	world.finish_x=110.0
	var art:=IrishMeadowArt.new()
	world.add_child(art)
	var bounds:=Rect2(Vector2(-4,-6),Vector2(14,12))
	art.build(world,true,web,bounds if render else Rect2())
	print("MEADOW budget_web=",web," instances=",art.instances," submission_triangles=",art.source_triangles," batches=",art.cells.size()," near_triangles=",art.near_triangles," near_batches=",art.near_batches," variants=",art.counts)
	check(art.counts.size()>=10,"multiple authentic short grass, taller grass, dandelion and herb variants")
	check(art.instances>100,"real geometry instancing")
	check(art.materials.size()==15,"all selected actual scan variant materials")
	var correct_lod:=true
	for mat in art.materials:
		correct_lod=correct_lod and is_equal_approx(float(mat.get_shader_parameter("lod_near")),12.0 if web else 20.0) and is_equal_approx(float(mat.get_shader_parameter("lod_far")),21.0 if web else 32.0)
	check(correct_lod,"all variants have profile-specific smooth geometry LOD")
	var safe_cells:=true
	for cell in art.cells:
		safe_cells=safe_cells and cell.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and cell.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED and cell.visibility_range_end>=art.distance_far+12.0
	check(safe_cells,"all batches permanent no-caster and no dither, conservative cutoff")
	if not render:
		if web:
			check(art.instances<18000 and art.source_triangles<2500000,"bounded web authored instance/triangle budget")
		else:
			check(art.instances<125000 and art.source_triangles<13000000,"bounded native authored instance/triangle budget")
		quit(failed)
		return
	world._lighting(true)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in 28:
		for iz in 24:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var p:Vector2=bounds.position+(Vector2(ix,iz)+corner)*.5
				st.set_uv(p/3.2)
				st.set_normal(world.normal_at(p.x,p.y))
				st.add_vertex(Vector3(p.x,world.height(p.x,p.y),p.y))
	st.generate_tangents()
	var ground:=MeshInstance3D.new()
	ground.mesh=st.commit()
	ground.material_override=IrishMeadowArt.turf_material()
	world.add_child(ground)
	var camera:=Camera3D.new()
	world.add_child(camera)
	camera.current=true
	camera.fov=52
	camera.position=Vector3(-1.5,world.height(-1.5,-2.5)+.78,-2.5)
	camera.look_at(Vector3(3.8,world.height(3.8,1.8)+.12,1.8),Vector3.UP)
	for i in 12:
		await process_frame
		await RenderingServer.frame_post_draw
	var out:="/tmp/irish-surface-fixture"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var img:=root.get_texture().get_image()
	check(img!=null and not img.is_empty(),"actual renderer frame")
	if img!=null:img.save_png(out+"/turf-close.png")
	camera.position=Vector3(-2.2,world.height(-2.2,-4.1)+3.0,-4.1)
	camera.look_at(Vector3(4.5,world.height(4.5,1.2),1.2),Vector3.UP)
	for i in 8:
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+"/turf-overview.png")
	quit(failed)
