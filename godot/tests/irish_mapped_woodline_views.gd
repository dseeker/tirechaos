extends SceneTree
# Real actual mapped full stage. Both modes select cameras from identical
# source-class visual plan, baseline never adds tree geometry or collider.
var g:Node3D
var out:=""
var mode:=""
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func _hash_records(a:Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	for item in a:h.update(JSON.stringify(item).to_utf8_buffer())
	return h.finish().hex_encode()
func _terrain_records(w:MountainWorld,p:IrishMappedTerrain)->Array:
	var records:Array=[]
	for i in 9:
		for j in 9:
			var q:Vector2=p.minimum+p.dimensions()*Vector2(float(i)/8.,float(j)/8.)
			records.append([q.x,q.y,w.height(q.x,q.y),v(w.normal_at(q.x,q.y)),p.class_at(q)])
	return records
func _target_records(w:MountainWorld)->Array:
	var records:Array=[]
	for t in w.targets.get_children():
		var d:=t as DescentTarget
		if d==null:continue
		records.append([d.target_id,d.kind,d.prop_catalog_id,v(d.graze_origin),d.career_light_mass])
	records.sort_custom(func(a,b):return str(a[0])<str(b[0]))
	return records
func _active_records(geo:IrishMappedHabitat)->Array:
	var out:Array=[]
	var keys:Array=geo.active.keys();keys.sort()
	for key in keys:
		var b:StaticBody3D=geo.active[key]
		var col:=b.get_child(0) as CollisionShape3D
		var shape:=col.shape as ConcavePolygonShape3D
		out.append([str(b.name),v(b.position),b.rotation.y,v(col.position),shape.get_faces().size(),b.collision_layer,b.collision_mask])
	return out
func _plant_hash(ground:RegionalGroundEcology)->Dictionary:
	if ground==null:return {"count":0,"sha256":""}
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	var count:=0
	for table in [ground.live,ground.close_live]:
		var keys:Array=table.keys()
		keys.sort_custom(func(a,b):return str(a)<str(b))
		for key in keys:
			var r:Dictionary=table[key]
			h.update(str(key).to_utf8_buffer())
			for node:MultiMeshInstance3D in r.nodes:
				if not is_instance_valid(node):continue
				var m:=node.multimesh
				count+=m.instance_count
				for i in m.instance_count:
					var t:=node.global_transform*m.get_instance_transform(i)
					h.update(PackedFloat32Array([t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]).to_byte_array())
	return {"count":count,"sha256":h.finish().hex_encode()}
func _pick(field:IrishMappedWoodlineArt,classes:Array,target:Vector2,used:Array[String])->Dictionary:
	var best:Dictionary={};var dist:=INF
	for d in field.records:
		if d.class_id not in classes or d.id in used:continue
		var dd:float=target.distance_squared_to(d.p)
		if dd<dist:dist=dd;best=d
	return best
func _eye(profile:IrishMappedTerrain,site:Dictionary,distance:float)->Vector2:
	var q:Vector2=site.p
	var axis:=Vector2.from_angle(site.yaw)
	var side:=axis.orthogonal()
	# Prefer a real open classified field perpendicular to the actual
	# mapped line orientation. Fall back only to a valid source envelope.
	for scale in [1.,.80,1.20]:
		for i in 16:
			var p:=q+side.rotated(TAU*float(i)/16.)*distance*float(scale)
			if profile.open_site(p):return p
	var fallback:=q+side*distance
	return fallback.clamp(profile.minimum+Vector2.ONE*15.,profile.maximum-Vector2.ONE*15.)
func _woodline_readback(field:IrishMappedWoodlineArt)->Dictionary:
	var stats:=field.snapshot()
	var count:=0;var tris:=0;var err:=0.0;var stable:=true
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
	var keys:Array=field.groups.keys()
	keys.sort_custom(func(a,b):return str(a)<str(b))
	for key in keys:
		var group:Dictionary=field.groups[key];var node:MultiMeshInstance3D=group.node
		var model:Dictionary=field.palette[group.species];var base:Vector3=model.base
		var mm:=node.multimesh
		count+=mm.instance_count;tris+=int(mm.mesh.get_faces().size()/3)*mm.instance_count
		stable=stable and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and node.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for i in mm.instance_count:
			var t:=node.global_transform*mm.get_instance_transform(i)
			var root_pos:=t*base;var d:Dictionary=group.records[i]
			err=maxf(err,root_pos.distance_to(d.root))
			h.update(str(d.id).to_utf8_buffer());h.update(PackedFloat32Array([root_pos.x,root_pos.y,root_pos.z]).to_byte_array())
	stats["readback_count"]=count;stats["readback_triangles"]=tris;stats["root_error"]=err;stats["shadow_stable"]=stable
	stats["root_sha256"]=h.finish().hex_encode();stats["collision_shapes"]=field.find_children("*","CollisionObject3D",true,false).size()
	return stats
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--woodline-review-mode="):mode=arg.trim_prefix("--woodline-review-mode=")
	if out.is_empty() or mode not in ["baseline","candidate"] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		printerr("WOODLINE REVIEW needs actual native Forward+ display");quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",0,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	var world:MountainWorld=g.world
	if not world.regional_profile is IrishMappedTerrain or not world.regional_upland_landscape is IrishMappedHabitat:
		printerr("WOODLINE REVIEW needs actual mapped Irish scene");quit(3);return
	var geo:IrishMappedHabitat=world.regional_upland_landscape
	var profile:IrishMappedTerrain=world.regional_profile
	var candidate:=mode=="candidate"
	if is_instance_valid(geo.woodline_art)!=candidate or IrishMappedWoodlineArt.allowed(WebProfile.compatibility())!=candidate:
		printerr("WOODLINE REVIEW unexpected actual candidate flag");quit(4);return
	if not geo.hedge_art is IrishMappedLeafHedgeArt or geo.ground_ecology==null:
		printerr("WOODLINE REVIEW existing mapped hedge/ground absent");quit(5);return
	var field:IrishMappedWoodlineArt=geo.woodline_art if candidate else IrishMappedWoodlineArt.new()
	if not candidate and not field.prepare(geo):
		printerr("WOODLINE REVIEW failed baseline source plan");quit(6);return
	g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false)
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var start:=IrishMappedTerrain.START
	var forward:=Vector2.from_angle(IrishMappedTerrain.LAUNCH_AIM)
	var used:Array[String]=[]
	var samples:=[["01-treeline-close",[7],start+forward*440.,26.,2.8,62.],["02-field-boundary",[7],start+forward*960.,70.,7.,60.],["03-mapped-woodland-edge",[8,10],start+forward*1360.,94.,12.,58.],["04-wide-field-mosaic",[7,8,10],IrishMappedTerrain.LOW_FIELDS[1],160.,48.,60.]]
	var ok:=true
	for sample in samples:
		var site:=_pick(field,sample[1],sample[2],used)
		if site.is_empty():quit(7);return
		used.append(site.id)
		var q:Vector2=site.p
		var ep:=_eye(profile,site,float(sample[3]))
		var eye:=Vector3(ep.x,world.surface_fx_height(ep.x,ep.y)+float(sample[4]),ep.y)
		var target:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+minf(float(site.height)*.40,5.),q.y)
		world.sync_region(eye);geo.sync(eye,Vector3.ZERO,true);geo.ground_ecology.sync(eye,true)
		await physics_frame
		g.camera.global_position=eye;g.camera.look_at(target);g.camera.fov=float(sample[5])
		(geo.hedge_art as IrishMappedLeafHedgeArt).force_focus(eye)
		if candidate:field.sync(Vector2(eye.x,eye.z),true)
		RenderingServer.render_loop_enabled=true
		for i in 3:await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		var saved:=im.save_png(out.path_join(str(sample[0])+".png"))
		var draw_count:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		RenderingServer.render_loop_enabled=false
		var plants:=_plant_hash(geo.ground_ecology)
		var stats:Dictionary=_woodline_readback(field) if candidate else {"count":0,"batches":0,"live_triangles":0}
		var hedge:Dictionary=geo.hedge_art.snapshot()
		var row:Dictionary={"label":sample[0],"site_id":site.id,"site_class":site.class_id,"site_position":[q.x,q.y],"eye":v(eye),"focus":v(target),"basis":[v(g.camera.global_basis.x),v(g.camera.global_basis.y),v(g.camera.global_basis.z)],"fov":g.camera.fov,"terrain_height":world.height(q.x,q.y),"plant_count":plants.count,"plant_poses_sha256":plants.sha256,"active_physics_sha256":_hash_records(_active_records(geo)),"active_physics_count":geo.active.size(),"active_physics_triangles":geo.physical_triangles,"hedge_sha256":hedge.site_transform_sha256,"hedge_sections":hedge.renderable_sections,"pixels":[im.get_width(),im.get_height()],"woodline":stats,"draw_calls":draw_count,"primitives":prims}
		rows.append(row);print("IRISH WOODLINE MATCH ",JSON.stringify(row)," saved=",saved)
		ok=ok and saved==OK and (not candidate or (stats.readback_count==stats.count and stats.root_error<.006 and stats.readback_triangles==stats.live_triangles and stats.shadow_stable and stats.collision_shapes==0))
	var suns:Array=[]
	for child in world.find_children("*","DirectionalLight3D",true,false):
		var sun:=child as DirectionalLight3D
		suns.append([v(sun.global_basis.x),v(sun.global_basis.y),v(sun.global_basis.z),sun.light_intensity_lux,sun.light_energy,[sun.light_color.r,sun.light_color.g,sun.light_color.b],sun.shadow_enabled])
	var env:Environment=world.env
	var manifest:Dictionary={"mode":mode,"source_sha":OS.get_environment("GITHUB_SHA"),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"woodline_active":candidate,"woodline_plan_count":field.records.size(),"woodline_plan_sha256":field.digest,"source_class_sha256":profile.manifest.files["classes.bin"].raw_sha256,"terrain_sha256":_hash_records(_terrain_records(world,profile)),"targets_sha256":_hash_records(_target_records(world)),"target_count":world.target_count,"hazard_count":world.hazard_count,"geo_count":geo.plans.size(),"geo_sha256":geo.layout_digest(),"environment":[env.tonemap_mode,env.tonemap_exposure,env.background_intensity,env.ambient_light_energy,ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units")],"suns":suns,"views":rows}
	var plan_rows:Array=[]
	for d in field.records:plan_rows.append({"id":d.id,"class_id":d.class_id,"pixel":[d.pixel.x,d.pixel.y],"world":[d.p.x,d.p.y],"height":d.height,"species":d.species,"support":d.support})
	var existing_rows:Array=[]
	for d in geo.plans:
		if geo.models[d.sku].tree:existing_rows.append({"id":d.id,"world":[d.p.x,d.p.y],"class_id":profile.class_at(d.p)})
	var plan_file:=FileAccess.open(out.path_join("woodline-plan.json"),FileAccess.WRITE)
	if plan_file==null:quit(8);return
	plan_file.store_string(JSON.stringify({"source_class_sha256":profile.manifest.files["classes.bin"].raw_sha256,"plan_sha256":field.digest,"representative_visual_roots":plan_rows,"existing_physical_tree_roots":existing_rows},"  "))
	var file:=FileAccess.open(out.path_join("manifest.json"),FileAccess.WRITE)
	if file==null:quit(8);return
	file.store_string(JSON.stringify(manifest,"  "))
	print("IRISH WOODLINE MANIFEST ",JSON.stringify(manifest))
	if not candidate:field.free()
	quit(0 if ok else 9)
