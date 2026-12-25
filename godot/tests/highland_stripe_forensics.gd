extends SceneTree
## Actual render-only one-variable controls and CPU ray intersection of the
## same visible mesh triangles at systematic screen coordinates. No shape,
## physical terrain, target, score or career logic change.
var output:="/tmp/highland-stripe-forensics"
var g:Node3D
func _initialize()->void:call_deferred("run")
func snap(name:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var path:=output.path_join(name+".png")
	print("STRIPE FORENSIC CAPTURE ",path," result=",root.get_texture().get_image().save_png(path)," near=",g.camera.near," far=",g.camera.far," camera=",LabTrace.vec(g.camera.global_position)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled=false
func terrain_nodes(stream:RegionalTerrainStream)->Array[MeshInstance3D]:
	var nodes:Array[MeshInstance3D]=[]
	for child in stream.find_children("*","MeshInstance3D",true,false):
		var m:Material=child.material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader.resource_path.contains("regional_landcover"):nodes.append(child)
	return nodes
func visibility(stream:RegionalTerrainStream)->Dictionary:
	var coarse:=0;var fine:=0;var both:=0;var gaps:=0;var seams:=0
	for k in stream.coarse:
		var c:MeshInstance3D=stream.coarse[k];var cv:=is_instance_valid(c) and c.is_visible_in_tree()
		var fv:bool=stream.fine.has(k) and is_instance_valid(stream.fine[k].visual) and stream.fine[k].visual.is_visible_in_tree()
		coarse+=int(cv);fine+=int(fv);both+=int(cv and fv);gaps+=int(not cv and not fv)
	for k in stream.seam_nodes:
		var n:MeshInstance3D=stream.seam_nodes[k]
		if n.is_visible_in_tree():seams+=1
	return {"visible_coarse":coarse,"visible_fine":fine,"both_visible_same_tile":both,"neither_visible":gaps,"visible_seam_nodes":seams,"center_key":str(stream.center_key),"stream_snapshot":stream.snapshot()}
func node_kind(stream:RegionalTerrainStream,m:MeshInstance3D)->String:
	for k in stream.coarse:
		if stream.coarse[k]==m:return "coarse:"+str(k)
	for k in stream.fine:
		if stream.fine[k].visual==m:return "fine:"+str(k)
	for k in stream.seam_nodes:
		if stream.seam_nodes[k]==m:return "seam:"+str(k)
	return str(m.name)
func sample_rays(stream:RegionalTerrainStream,nodes:Array[MeshInstance3D])->void:
	# Actual current visible render meshes only, no invisible physics ray.
	# Cache their arrays/transforms once and cull against actual local AABB.
	var cache:Array=[]
	for m in nodes:
		if not m.is_visible_in_tree() or m.mesh==null:continue
		var a:Array=m.mesh.surface_get_arrays(0)
		if a[Mesh.ARRAY_VERTEX]==null or a[Mesh.ARRAY_INDEX]==null:continue
		cache.append({"node":m,"kind":node_kind(stream,m),"inv":m.global_transform.affine_inverse(),"transform":m.global_transform,"aabb":m.get_aabb().grow(.02),"verts":a[Mesh.ARRAY_VERTEX],"indices":a[Mesh.ARRAY_INDEX]})
	var dims:=root.get_visible_rect().size
	for k in stream.seam_nodes:
		var node:MeshInstance3D=stream.seam_nodes[k]
		if not node.is_visible_in_tree() or node.mesh==null:continue
		var verts:PackedVector3Array=node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var front:=0
		for v in verts:
			var wp:=node.global_transform*v
			if g.camera.is_position_behind(wp):continue
			var screen:Vector2=g.camera.unproject_position(wp)/dims*Vector2(640,360)
			lo=lo.min(screen);hi=hi.max(screen);front+=1
		if front>0:print("STRIPE PROJECTED SEAM ",JSON.stringify({"key":str(k),"screen_min":[lo.x,lo.y],"screen_max":[hi.x,hi.y],"points_in_front":front}))
	var near_overlap:=0;var two_hit:=0;var seam_first:=0;var nohit:=0;var tested:=0;var theoretical_depth_collision:=0
	for py in range(120,241,20):
		for px in range(80,561,80):
			var screen:=Vector2(float(px)/640.0*dims.x,float(py)/360.0*dims.y)
			var origin:Vector3=g.camera.project_ray_origin(screen);var dir:Vector3=g.camera.project_ray_normal(screen)
			var closest:Dictionary={}
			for d in cache:
				var local_origin:Vector3=d.inv*origin;var local_dir:Vector3=(d.inv.basis*dir).normalized()
				if d.aabb.intersects_ray(local_origin,local_dir)==null:continue
				var verts:PackedVector3Array=d.verts;var ids:PackedInt32Array=d.indices
				for i in range(0,ids.size(),3):
					var hit:Variant=Geometry3D.ray_intersects_triangle(local_origin,local_dir,verts[ids[i]],verts[ids[i+1]],verts[ids[i+2]])
					if hit==null:continue
					var wp:Vector3=d.transform*hit;var depth:=origin.distance_to(wp)
					if depth>g.camera.far:continue
					# One nearest triangle per node: double-facing connector
					# triangles are intentional, not independent LOD overlap.
					var prev:Dictionary=closest.get(d.kind,{})
					if prev.is_empty() or depth<float(prev.depth):closest[d.kind]={"node":d.kind,"depth":depth,"world":LabTrace.vec(wp)}
			var hits:Array=closest.values();hits.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
			tested+=1
			if hits.is_empty():nohit+=1;continue
			if str(hits[0].node).begins_with("seam:"):seam_first+=1
			# Godot's Compatibility target normally uses normalized 24-bit
			# depth. This is only a theoretical quantization bound; actual
			# measured near-plane render A/B establishes causality.
			var view_scale:float=dir.dot(-g.camera.global_basis.z)
			var view_z:float=float(hits[0].depth)*view_scale
			var zstep:float=view_z*view_z*(g.camera.far-g.camera.near)/(g.camera.far*g.camera.near*16777215.0)
			if hits.size()>1:
				two_hit+=1
				var delta:float=float(hits[1].depth)-float(hits[0].depth)
				if delta<.5:near_overlap+=1
				if delta*view_scale<zstep:theoretical_depth_collision+=1
			print("STRIPE RAY ",JSON.stringify({"pixel":LabTrace.vec(Vector3(px,py,0)),"nearest":hits.slice(0,mini(3,hits.size())),"theoretical_depth24_resolution_m":zstep}))
	print("STRIPE RAY SUMMARY ",JSON.stringify({"tested":tested,"nohit":nohit,"multiple_node_intersections":two_hit,"near_overlap_under_half_metre":near_overlap,"seam_first":seam_first,"theoretical_depth24_collisions":theoretical_depth_collision}))
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2 # prior eligibility for visual Highland inspection
	if not g._career_set_stage(1,CareerProgress.Mode.PRACTICE):quit(3);return
	for i in 3:await physics_frame
	g.set_process(false);g.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var stream:RegionalTerrainStream=g.world.regional_stream
	var p:RegionalTerrainScale=g.world.regional_profile
	var q:=Vector2(1016,-650);var eye:=Vector3(q.x,p.height(q.x,q.y)+14,q.y)
	g.world.sync_region(eye,Vector3.ZERO);g.camera.global_position=eye;g.camera.look_at(eye+Vector3(38,-10,-23));g.camera.fov=65.0
	var start_near:float=g.camera.near
	var nodes:=terrain_nodes(stream)
	print("STRIPE ACTUAL VISIBLE ",JSON.stringify(visibility(stream)))
	await snap("01-baseline")
	if "--stripe-field-only" in OS.get_cmdline_user_args():
		var field:RegionalLandcoverArt=g.world.regional_landcover_art
		print("STRIPE NORMAL FIELD ACTUAL BINDING ",field.light_normal_image.get_size() if field.light_normal_image else Vector2i.ZERO," bound=",g.world.ground_material.get_shader_parameter("use_highland_light_field"))
		q=Vector2(384,-834);eye=Vector3(q.x,p.height(q.x,q.y)+14,q.y)
		g.world.sync_region(eye,Vector3.ZERO);g.camera.global_position=eye;g.camera.look_at(eye+Vector3(38,-10,-23));g.camera.fov=65.0
		await snap("07-upper-site-normal-field")
		quit();return
	sample_rays(stream,nodes)
	for clip in [.15,.40,1.0]:
		g.camera.near=clip;await snap("02-near-%.2f"%clip)
	g.camera.near=start_near
	for k in stream.seam_nodes:stream.seam_nodes[k].hide()
	await snap("03-seams-hidden-only")
	for k in stream.seam_nodes:stream.seam_nodes[k].show()
	# Actual coarse LOD counterpart replaces visible fine LOD, no physical
	# shape removal. Only render representation changes in this control.
	for k in stream.fine:stream.fine[k].visual.hide();stream.coarse[k].show()
	for k in stream.seam_nodes:stream.seam_nodes[k].hide() # connector unnecessary with equal coarse LODs
	await snap("04-coarse-only-visual")
	for k in stream.fine:stream.fine[k].visual.show();stream.coarse[k].hide()
	for k in stream.seam_nodes:stream.seam_nodes[k].show()
	var mats:Dictionary={};var flat:=ShaderMaterial.new();var sh:=Shader.new();sh.code="shader_type spatial;render_mode unshaded;void fragment(){ALBEDO=vec3(.34,.32,.28);}";flat.shader=sh
	for m in nodes:mats[m]=m.material_override;m.material_override=flat
	await snap("05-flat-unshaded")
	for m in mats:m.material_override=mats[m]
	var fog:bool=g.world.env.fog_enabled;g.world.env.fog_enabled=false;await snap("06-fog-off-only");g.world.env.fog_enabled=fog
	print("STRIPE FORENSIC RESTORED ",JSON.stringify(visibility(stream)))
	quit()
