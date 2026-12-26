extends SceneTree
# Actual Jolt shared rendered/physical source slice, not a simulated route.
const Slice=preload("res://scripts/swiss/swiss_last_light_survey_slice.gd")
var pass_count:=0
var fail_count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:pass_count+=1
	else:fail_count+=1
func run()->void:
	var requested:bool=Slice.requested()
	var world:=SwissTerrain.new();root.add_child(world);world.build()
	if not requested:
		check(world.last_light_surface==null,"default original stage has no fine surveyed slice")
		check(world.visual_material.shader.resource_path!="res://shaders/swiss_last_light_terrain.gdshader","default legacy art shader unchanged")
		print("SWISS LAST LIGHT SURFACE QA ",pass_count,"/",pass_count+fail_count)
		quit(fail_count);return
	var s:Variant=world.last_light_surface
	check(s!=null and s.ready,"native source hash verified and 321x321 field loaded")
	if "--swiss-survey-detail-full" in OS.get_cmdline_user_args():check(world.survey_detail!=null and world.survey_detail.full_coverage_enabled,"all 256 exact 2m national source chunks verified for broader active terrain")
	if s==null or not s.ready:quit(1);return
	var p:=Vector2(3140.,1020.)
	world.request_chunks(Vector3(p.x,world.survey_height_at(p.x,p.y),p.y))
	for k in 4:await physics_frame
	var patch:StaticBody3D=world.detail_patch_nodes.get(Slice.MICRO)
	check(patch!=null and world.fine.has(Slice.CHUNK),"actual physical patch resides in correct existing terrain chunk")
	if patch==null:quit(1);return
	var model:MeshInstance3D=null
	var face_count:=0
	for child in patch.get_children():
		if child is MeshInstance3D:model=child
		if child is StaticBody3D:
			for shape in child.get_children():
				if shape is CollisionShape3D and shape.shape is ConcavePolygonShape3D:face_count+=shape.shape.get_faces().size()/3
	check(model!=null and model.mesh==s.mesh and face_count==204800,"render source mesh and actual partitioned Jolt faces both exactly 204800 triangles")
	var seam_error:=0.0;var source_error:=0.0;var source_count:=0;var delta_max:=0.0
	for z in Slice.STRIDE:
		for x in Slice.STRIDE:
			var q:Vector2=Slice.ORIGIN+Vector2(x,z)*Slice.STEP
			var i:int=z*Slice.STRIDE+x
			var edge:=minf(minf(float(x),float(Slice.CELLS-x)),minf(float(z),float(Slice.CELLS-z)))*Slice.STEP
			if edge==0:seam_error=maxf(seam_error,absf(s.grid[i]-world._base_height(q.x,q.y)))
			if edge>=Slice.BORDER:
				source_error=maxf(source_error,absf(s.grid[i]-s.source[i]));source_count+=1
				delta_max=maxf(delta_max,absf(s.grid[i]-world._base_height(q.x,q.y)))
	check(seam_error<.00015 and source_error==0.0 and source_count>70000,"all 1280 seam posts exact existing surface and direct interior source posts unchanged")
	var ray_error:=0.0;var normal_dot:=1.0;var ray_count:=0
	for q in [Vector2(3140.13,1020.21),Vector2(3170.33,1040.07),Vector2(3150.1,1090.2),Vector2(3046.33,1016.14),Vector2(3199.9,1030.1),Vector2(3112.73,1118.62)]:
		var h:=world.height(q.x,q.y)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+3,q.y),Vector3(q.x,h-3,q.y),1)
		var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():continue
		ray_count+=1;ray_error=maxf(ray_error,absf(hit.position.y-h));normal_dot=minf(normal_dot,hit.normal.dot(world.normal_at(q.x,q.y)))
	check(ray_count==6 and ray_error<.003 and normal_dot>.999,"six actual Jolt rays align exact height and triangle normal, including seam")
	var q:=Vector2(3300.2,1160.4)
	var h_before:=world.height(q.x,q.y)
	var baseline:=world._base_height(q.x,q.y)
	world.last_light_surface=null
	var h_after:=world.height(q.x,q.y)
	world.last_light_surface=s
	check(not s.contains(q) and is_equal_approx(h_before,h_after),"outside bounded slice uses unchanged established physical terrain query")
	if "--swiss-last-light-slice" in OS.get_cmdline_user_args():
		check(world.visual_material.shader.resource_path=="res://shaders/swiss_last_light_terrain.gdshader","explicit native art uses independent geographic/PBR shader")
		check(world.visual_material.get_shader_parameter("crop_photo").get_width()==2560 and world.visual_material.get_shader_parameter("tile_photo").get_width()==2000,"actual native 10cm crop and 50cm tile resource resolution")
		print("LAST LIGHT ART SAMPLERS ",world.visual_material.shader.code.count("uniform sampler2D "))
	else:check(world.visual_material.shader.resource_path!="res://shaders/swiss_last_light_terrain.gdshader","same fine physical surface, original art baseline")
	print("LAST LIGHT SOURCE WITNESS ",JSON.stringify({"seam_error_m":seam_error,"exact_interior_vertices":source_count,"source_error_m":source_error,"maximum_actual_detail_vs_10m_m":delta_max,"rendered_triangles":204800,"solver_face_count":face_count,"ray_count":ray_count,"ray_error_m":ray_error,"ray_normal_dot":normal_dot}))
	# Survey real sun visibility at the requested art azimuth across original
	# actual stage DEM. No fabricated sunlight or geographic orientation.
	var a:=deg_to_rad(120.);var horiz:=-90.
	var eye:=world.height(p.x,p.y)+2.
	for d in range(20,5001,20):
		var spot:=p+Vector2(sin(a),-cos(a))*d
		if world.outside_map(Vector3(spot.x,0,spot.y)):break
		horiz=maxf(horiz,rad_to_deg(atan2(world.height(spot.x,spot.y)-eye,float(d))))
	print("LAST LIGHT STAGE HORIZON az=120 elevation=",horiz)
	print("SWISS LAST LIGHT SURFACE QA ",pass_count,"/",pass_count+fail_count)
	world.queue_free();await process_frame
	quit(fail_count)
