extends RefCounted
## QA-only independent native matched render. Real active physical scene;
## swaps only exact original vs reviewed visual resources while pose freezes.
const MaterialReview=preload("res://scripts/everest/everest_dated_snow_material.gd")
const PairFrame=preload("res://scripts/geographic_pair_framing.gd")
func _target_roi(camera:Camera3D,body:RigidBody3D)->Rect2:
	var points:=PairFrame.target_points(body)
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for p in points:
		if camera.is_position_behind(p):return Rect2()
		var v:=camera.unproject_position(p);lo=lo.min(v);hi=hi.max(v)
	if not lo.is_finite() or not hi.is_finite():return Rect2()
	return Rect2(lo,hi-lo)
func _rect(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
func _original_mesh(radius:float)->SphereMesh:
	var m:=SphereMesh.new();m.radius=radius;m.height=radius*2.;m.radial_segments=12;m.rings=6;return m
func _original_material(category:String)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=Color("#87919b") if category=="rock" else Color("#d1e8ed");m.roughness=.85;return m
func _set_arm(g:Node3D,terrain_nodes:Array[MeshInstance3D],review:ShaderMaterial,baseline:ShaderMaterial,targets:Array[Dictionary],snow_on:bool,art_on:bool)->void:
	var material:=review if snow_on else baseline
	g.world.visual_material=material
	for node:MeshInstance3D in terrain_nodes:node.material_override=material
	for entry in targets:
		var mi:MeshInstance3D=entry.node
		mi.mesh=entry.review_mesh if art_on else entry.base_mesh
		mi.material_override=entry.review_material if art_on else entry.base_material
		mi.scale=entry.review_scale if art_on else Vector3.ONE
# Same-pose actual terrain visibility witness, source hard nearest class.
# Require tile center and corners all hit the real physical terrain FIRST,
# and all immediate mask neighbours qualify; this avoids edge/occluder
# contamination and does not infer a raster mask from a decorative overlay.
func _terrain_sample(g:Node3D,camera:Camera3D,screen:Vector2,mask:Image)->Dictionary:
	var origin:=camera.project_ray_origin(screen)
	var direction:=camera.project_ray_normal(screen)
	var q:=PhysicsRayQueryParameters3D.create(origin,origin+direction*6000.,31)
	var hit:=camera.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider.is_in_group("everest_snow_surface"):return {}
	var p:Vector3=hit.position;var n:Vector3=hit.normal
	if absf(p.y-g.world.height(p.x,p.z))>.05 or n.y<.50:return {}
	var f:=Vector2((p.x+3840.)/10.,(p.z+1920.)/10.)
	var ij:=Vector2i(floori(f.x+.5),floori(f.y+.5))
	if ij.x<1 or ij.y<1 or ij.x>=768 or ij.y>=768:return {}
	var positive:=true;var negative:=true
	for y in range(-1,2):
		for x in range(-1,2):
			var c:=mask.get_pixel(ij.x+x,ij.y+y)
			positive=positive and c==Color(1.,1.,0.,1.)
			negative=negative and c==Color(0.,0.,0.,0.)
	if not positive and not negative:return {}
	return {"pixel":[screen.x,screen.y],"world":LabTrace.vec(p),"normal":LabTrace.vec(n),"mask_post":[ij.x,ij.y],"group":"everest_snow_surface","class":"hard_both_date" if positive else "hard_zero"}
func _source_roi(g:Node3D,camera:Camera3D,mask:Image)->Dictionary:
	var positive:Array[Dictionary]=[];var negative:Array[Dictionary]=[]
	var step:=32
	for y in range(32,688,step):
		for x in range(32,1248,step):
			var samples:Array[Dictionary]=[];var kind:=""
			for off:Vector2 in [Vector2(3,3),Vector2(28,3),Vector2(3,28),Vector2(28,28),Vector2(16,16)]:
				var s:=_terrain_sample(g,camera,Vector2(x,y)+off,mask)
				if s.is_empty() or (not kind.is_empty() and s["class"]!=kind):break
				kind=s["class"];samples.append(s)
			if samples.size()!=5:continue
			var tile:Dictionary={"rect":[x+3,y+3,25,25],"samples":samples}
			if kind=="hard_both_date":positive.append(tile)
			elif kind=="hard_zero":negative.append(tile)
	return {"positive":positive,"negative":negative}
func capture(tree:SceneTree,g:Node3D,target:RigidBody3D,folder:String,snapshot:Callable,mask_path:String)->Dictionary:
	var result:Dictionary={"accepted_source":false,"arms":[],"reason":"invalid preconditions"}
	if DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null or not snapshot.is_valid() or not is_instance_valid(target) or DirAccess.dir_exists_absolute(folder):return result
	var review:ShaderMaterial=g.world.visual_material
	if review.shader.resource_path!=MaterialReview.CANDIDATE or FileAccess.get_sha256(mask_path)!=MaterialReview.MASK_SHA:return result
	var source:=Image.new()
	if source.load(mask_path)!=OK or source.get_size()!=Vector2i(769,769) or source.get_format()!=Image.FORMAT_RGBA8:return result
	var base:=ShaderMaterial.new();base.shader=load(MaterialReview.BASE)
	# Exact original shader parameter set from active review adapter. Original
	# and candidate defaults are identical apart from newly added mask uniform.
	for name in MaterialReview.PARAMETERS:
		var value:Variant=review.get_shader_parameter(name)
		if value!=null:base.set_shader_parameter(name,value)
	var terrain_nodes:Array[MeshInstance3D]=[]
	for child in g.world.coarse.values():
		if child is MeshInstance3D:terrain_nodes.append(child)
	for body in g.world.fine.values():
		for child in body.get_children():
			if child is MeshInstance3D:terrain_nodes.append(child)
	if terrain_nodes.is_empty() or not terrain_nodes.all(func(n:MeshInstance3D):return n.material_override==review):return result
	var targets:Array[Dictionary]=[]
	var named:=false;var camera:Camera3D=g.director;var roi:=Rect2()
	for body:RigidBody3D in g.targets.live.values():
		if not is_instance_valid(body):continue
		var radius:=0.
		for child in body.get_children():
			if child is CollisionShape3D and child.shape is SphereShape3D:radius=child.shape.radius
		if radius<=0.:continue
		for child in body.get_children():
			if not child is MeshInstance3D or not child.has_meta("everest_radial_source"):continue
			if not child.mesh is ArrayMesh or not child.material_override is StandardMaterial3D:return result
			var category:=str(body.get_meta("target_category",""))
			if category not in ["rock","ice"]:return result
			targets.append({"node":child,"id":body.get_meta("target_id"),"review_mesh":child.mesh,"review_material":child.material_override,"review_scale":child.scale,"base_mesh":_original_mesh(radius),"base_material":_original_material(category)})
			var bounds:=_target_roi(camera,body).intersection(camera.get_viewport().get_visible_rect())
			if bounds.has_area():roi=roi.merge(bounds) if roi.has_area() else bounds
			if body==target:named=true
	if not named or not roi.has_area() or targets.is_empty():return result
	var named_roi:=_target_roi(camera,target)
	if not camera.get_viewport().get_visible_rect().encloses(named_roi) or named_roi.get_area()<1024.:return result
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return result
	var source_roi:=_source_roi(g,camera,source)
	result["hard_source_roi"]=source_roi
	result["control_scope"]="close positive and actual named target; separate actual wide zero-source control mandatory"
	result["mask_sha256"]=MaterialReview.MASK_SHA
	# Actual close pose has source-positive tiles but no hard-zero controls;
	# mandatory independent wide pose proves hard-zero stability, never fake.
	if source_roi.positive.size()<4:
		result["reason"]="no adequate actual hard-qualified close source ROI"
		var rejected:=FileAccess.open(folder.path_join("matched-art.json"),FileAccess.WRITE)
		if rejected:rejected.store_string(JSON.stringify(result,"\t")+"\n")
		return result
	var prior_pause:=tree.paused
	var speeds:Array[Dictionary]=[]
	for fx in g.find_children("*","GPUParticles3D",true,false)+g.find_children("*","CPUParticles3D",true,false):
		speeds.append({"node":fx,"speed":fx.speed_scale});fx.speed_scale=0.
	tree.paused=true
	var state= snapshot.call()
	result["before"]=state;result["target_roi"]=_rect(named_roi);result["all_target_roi"]=_rect(roi)
	result["target_ids"]=targets.map(func(e):return e.id)
	result["terrain_nodes"]=terrain_nodes.size()
	var ok:=true
	# Separate one-change arms, repeat controls and combined review. Equal
	# native draw settling in every arm; no injected image, fake camera or hit.
	var arms:=[["base_a",false,false],["snow_a",true,false],["target_a",false,true],["base_repeat",false,false],["combined_a",true,true],["snow_repeat",true,false],["target_repeat",false,true]]
	for arm:Array in arms:
		_set_arm(g,terrain_nodes,review,base,targets,arm[1],arm[2])
		for i in 12:
			await tree.process_frame
			await RenderingServer.frame_post_draw
		var post= snapshot.call()
		var image:=tree.root.get_texture().get_image();var p:=folder.path_join(str(arm[0])+".png")
		var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var target_arm_bound:bool=targets.all(func(e):return e.node.mesh==(e.review_mesh if arm[2] else e.base_mesh) and e.node.material_override==(e.review_material if arm[2] else e.base_material) and e.node.scale==(e.review_scale if arm[2] else Vector3.ONE))
		var terrain_arm_bound:bool=terrain_nodes.all(func(n):return n.material_override==(review if arm[1] else base))
		ok=post==state and target_arm_bound and terrain_arm_bound and draws>0 and image!=null and not image.is_empty() and image.get_size()==Vector2i(1280,720) and image.save_png(p)==OK
		result.arms.append({"name":arm[0],"snow":arm[1],"target_art":arm[2],"actual_shader":g.world.visual_material.shader.resource_path,"draw_calls":draws,"target_arm_bound":target_arm_bound,"terrain_arm_bound":terrain_arm_bound,"engine_process_frame":Engine.get_process_frames(),"state":post,"sha256":FileAccess.get_sha256(p) if ok else ""})
		if not ok:break
	_set_arm(g,terrain_nodes,review,base,targets,true,true)
	for e in speeds:
		if is_instance_valid(e.node):e.node.speed_scale=e.speed
	tree.paused=prior_pause
	result["restored"]=snapshot.call()==state and tree.paused==prior_pause and g.world.visual_material==review and terrain_nodes.all(func(n):return n.material_override==review) and targets.all(func(e):return e.node.mesh==e.review_mesh and e.node.material_override==e.review_material and e.node.scale==e.review_scale)
	result["accepted_source"]=ok and result.arms.size()==arms.size() and result.restored
	result["reason"]="independent actual raw pixel and human comparison required" if result.accepted_source else "state/draw/restore mismatch"
	var f:=FileAccess.open(folder.path_join("matched-art.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(result,"\t")+"\n")
	return result


## Independent actual wide scene control: baseline vs dated snow only.
## Called at exact real Auto VISTA source-control pose, no named hit claim.
func capture_terrain_control(tree:SceneTree,g:Node3D,folder:String,snapshot:Callable,mask_path:String,source_tick:int)->Dictionary:
	var result:Dictionary={"accepted_source":false,"arms":[],"reason":"invalid preconditions","source_tick":source_tick}
	if DisplayServer.get_name()=="headless" or RenderingServer.get_rendering_device()==null or not snapshot.is_valid() or DirAccess.dir_exists_absolute(folder) or source_tick!=168:return result
	var review:ShaderMaterial=g.world.visual_material
	if review.shader.resource_path!=MaterialReview.CANDIDATE or FileAccess.get_sha256(mask_path)!=MaterialReview.MASK_SHA:return result
	var source:=Image.new()
	if source.load(mask_path)!=OK or source.get_size()!=Vector2i(769,769) or source.get_format()!=Image.FORMAT_RGBA8:return result
	var base:=ShaderMaterial.new();base.shader=load(MaterialReview.BASE)
	for name in MaterialReview.PARAMETERS:
		var value:Variant=review.get_shader_parameter(name)
		if value!=null:base.set_shader_parameter(name,value)
	var terrain_nodes:Array[MeshInstance3D]=[]
	for child in g.world.coarse.values():
		if child is MeshInstance3D:terrain_nodes.append(child)
	for body in g.world.fine.values():
		for child in body.get_children():
			if child is MeshInstance3D:terrain_nodes.append(child)
	if terrain_nodes.is_empty() or not terrain_nodes.all(func(n:MeshInstance3D):return n.material_override==review):return result
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return result
	var source_roi:=_source_roi(g,g.director,source)
	result["hard_source_roi"]=source_roi;result["mask_sha256"]=MaterialReview.MASK_SHA;result["terrain_nodes"]=terrain_nodes.size()
	if source_roi.positive.size()<4 or source_roi.negative.size()<4:
		result["reason"]="actual wide source-control geometry lacks hard positive/negative tiles"
		var rejected:=FileAccess.open(folder.path_join("wide-terrain-control.json"),FileAccess.WRITE)
		if rejected:rejected.store_string(JSON.stringify(result,"\t")+"\n")
		return result
	var prior_pause:=tree.paused
	var speeds:Array[Dictionary]=[]
	for fx in g.find_children("*","GPUParticles3D",true,false)+g.find_children("*","CPUParticles3D",true,false):
		speeds.append({"node":fx,"speed":fx.speed_scale});fx.speed_scale=0.
	tree.paused=true
	var state=snapshot.call()
	result["before"]=state
	var ok:=true
	var arms:=[["base_a",false],["snow_a",true],["base_repeat",false],["snow_repeat",true]]
	for arm:Array in arms:
		var material:ShaderMaterial=review if arm[1] else base
		g.world.visual_material=material
		for node:MeshInstance3D in terrain_nodes:node.material_override=material
		for i in 12:
			await tree.process_frame
			await RenderingServer.frame_post_draw
		var post=snapshot.call()
		var image:=tree.root.get_texture().get_image();var p:=folder.path_join(str(arm[0])+".png")
		var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var terrain_bound:bool=terrain_nodes.all(func(n):return n.material_override==material)
		ok=post==state and terrain_bound and draws>0 and image!=null and not image.is_empty() and image.get_size()==Vector2i(1280,720) and image.save_png(p)==OK
		result.arms.append({"name":arm[0],"snow":arm[1],"actual_shader":g.world.visual_material.shader.resource_path,"draw_calls":draws,"terrain_arm_bound":terrain_bound,"engine_process_frame":Engine.get_process_frames(),"state":post,"sha256":FileAccess.get_sha256(p) if ok else ""})
		if not ok:break
	g.world.visual_material=review
	for node:MeshInstance3D in terrain_nodes:node.material_override=review
	for e in speeds:
		if is_instance_valid(e.node):e.node.speed_scale=e.speed
	tree.paused=prior_pause
	result["restored"]=snapshot.call()==state and tree.paused==prior_pause and g.world.visual_material==review and terrain_nodes.all(func(n):return n.material_override==review)
	result["accepted_source"]=ok and result.arms.size()==arms.size() and result.restored
	result["reason"]="independent actual wide source positive/zero raster and human review required" if result.accepted_source else "state/draw/restore mismatch"
	var f:=FileAccess.open(folder.path_join("wide-terrain-control.json"),FileAccess.WRITE)
	if f:f.store_string(JSON.stringify(result,"\t")+"\n")
	return result
