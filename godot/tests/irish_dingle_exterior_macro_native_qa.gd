extends SceneTree
## Actual game native Forward+ production camera and exact real exterior macro source,
## actual four production apron meshes, and fixed same-pose geography views.
## READY is actual gameplay screen; later static inspections are not gameplay.
const A=preload("res://scripts/scenic_terrain_apron.gd")
const U=preload("res://scripts/irish_dingle_layered_uplands.gd")
const MACRO=preload("res://scripts/irish_dingle_satellite_macro.gd")
const VIEWS=[
	["01-launch-center",Vector2(-22.,0.),3.8,0.,-3.,72.],
	["02-launch-open-left",Vector2(-22.,0.),3.8,-55.,-3.,68.],
	["03-launch-right-ridge",Vector2(-22.,0.),3.8,35.,-1.,68.],
	["04-midfield-center",Vector2(450.,-78.),4.,0.,-3.,68.],
	["05-lower-center",Vector2(750.,270.),4.5,0.,0.,65.],
	["06-lower-left",Vector2(750.,270.),4.5,-45.,-2.,65.],
	["07-wide-layered-landscape",Vector2(450.,0.),45.,10.,-10.,75.],
	["08-near-ground-only",Vector2(10.,-9.),3.,-25.,-62.,45.]
]
var game:Variant
var world:MountainWorld
var cam:Camera3D
var profile:IrishRegionalTerrain
var out:String
var rows:Array=[]
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func sha(b:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func _initialize()->void:call_deferred("run")
func mesh_receipt()->Dictionary:
	var stream:RegionalTerrainStream=world.regional_stream;var b:=A.bounds(profile)
	var ax:=A.axis(profile.minimum.x,profile.maximum.x,float(profile.coarse_spacing_m),32.,b.position.x,b.end.x);var az:=A.axis(profile.minimum.y,profile.maximum.y,float(profile.coarse_spacing_m),32.,b.position.y,b.end.y)
	var areas:Array=[[ax.low,az.full],[ax.high,az.full],[ax.inside,az.low],[ax.inside,az.high]];var result:Array=[];var edges:=0;var exact_edges:=0;var total:=0;var total_distal:=0
	for i in 4:
		var node:=stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if node==null or node.mesh==null or not node.find_children("*","CollisionShape3D",true,false).is_empty():return {}
		var arr:Array=node.mesh.surface_get_arrays(0);var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
		var xs:PackedFloat32Array=areas[i][0];var zs:PackedFloat32Array=areas[i][1];var core:=xs.size()*zs.size();var max_y_error:=0.;var max_normal_error:=0.;var distal:=0;var source_error:=0.
		if v.size()<core or n.size()!=v.size() or idx.size()<(xs.size()-1)*(zs.size()-1)*6:return {}
		for j in core:
			var pt:Vector3=v[j];var q:=Vector2(pt.x,pt.z);max_y_error=maxf(max_y_error,absf(pt.y-A.height(q,profile)));max_normal_error=maxf(max_normal_error,n[j].distance_to(A.normal(q,profile)))
			var d:=q.distance_to(A.clamped_point(q,profile))
			if d<.00001:
				edges+=1
				if absf(pt.y-profile.height(q.x,q.y))<.00005:exact_edges+=1
			if profile.dingle_layered_apron_active and d>=U.TRANSITION_M:
				distal+=1;source_error=maxf(source_error,absf(pt.y-profile.dingle_layered_apron_field.height(q)))
		if max_y_error>.00005 or max_normal_error>.0002 or source_error>.00005:return {}
		total+=core;total_distal+=distal;result.append({"strip":i,"core_vertices":core,"actual_vertices":v.size(),"triangles":idx.size()/3,"height_error":max_y_error,"normal_error":max_normal_error,"source_distal":distal,"source_error":source_error,"vertex_sha256":sha(v.to_byte_array()),"normal_sha256":sha(n.to_byte_array()),"index_sha256":sha(idx.to_byte_array())})
	if edges!=304 or exact_edges!=edges or total!=(52456 if profile.dingle_layered_apron_active else 25704):return {}
	if profile.dingle_layered_apron_active and total_distal!=40528:return {}
	return {"bounds":[b.position.x,b.position.y,b.size.x,b.size.y],"actual_strips":result,"total_core_vertices":total,"exact_edge":exact_edges,"distal_actual_source":total_distal}
func physical_receipt()->Array:
	var result:Array=[]
	for child in world.surface.get_children():
		if not child is CollisionShape3D:continue
		if not child.shape is ConcavePolygonShape3D:return []
		var faces:PackedVector3Array=child.shape.get_faces()
		result.append({"position":vec(child.global_position),"identity_basis":child.global_basis==Basis.IDENTITY,"faces":faces.size(),"sha256":sha(faces.to_byte_array())})
	result.sort_custom(func(a,b):return str(a.position)<str(b.position))
	return result
func material_receipt()->Dictionary:
	var art:=world.regional_landcover_art
	if art==null or art.image==null:return {}
	var im:Image=art.image;var pos:Vector2=art.lower;var span:Vector2=art.span;var raw:=PackedByteArray();var count:=0
	for ix in 46:
		for iz in 31:
			var q:=Vector2(float(ix*32-160),float(iz*32-480));var uv:Vector2=(q-pos)/32.
			var pix:=Vector2i(roundi(uv.x),roundi(uv.y))
			if pix.x<0 or pix.y<0 or pix.x>=im.get_width() or pix.y>=im.get_height():return {}
			var c:=im.get_pixelv(pix);raw.append_array(PackedByteArray([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.),roundi(c.a*255.)]));count+=1
	return {"image_size":[im.get_width(),im.get_height()],"atlas_lower":[pos.x,pos.y],"atlas_span":[span.x,span.y],"physical_grid_posts":count,"physical_grid_sha256":sha(raw)}
func macro_receipt(on:bool)->Dictionary:
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	if art==null or mat==null or art.opening_atlas==null:return {}
	if art.dingle_macro_active!=on or bool(mat.get_shader_parameter("irish_dingle_macro_active"))!=on:return {}
	var img:=art.opening_atlas;var width:=img.get_width();var height:=img.get_height()
	var prefix_rows:=height-int(art.dingle_macro_stats.added_rows) if on else height
	var result:Dictionary={"atlas_width":width,"atlas_height":height,"prefix_rows":prefix_rows,"prefix_sha":sha(img.get_region(Rect2i(0,0,width,prefix_rows)).get_data()),"actual_macro_active":on}
	if not on:return result
	var stats:Dictionary=art.dingle_macro_stats
	if stats.actual_terrain_sha!=U.SOURCE_SHA or stats.raw_sha!=MACRO.RAW_SHA or stats.eligible_posts!=MACRO.EXPECTED_VALID or stats.extra_sampler_count!=0 or float(stats.transition_m)!=U.TRANSITION_M:return {}
	var source_image:=Image.create(MACRO.MASK_SIZE.x,MACRO.MASK_SIZE.y,false,Image.FORMAT_RGBA8)
	if art.dingle_macro_split:
		source_image.blit_rect(img,Rect2i(art.dingle_macro_origin0,Vector2i(117,227)),Vector2i.ZERO)
		source_image.blit_rect(img,Rect2i(art.dingle_macro_origin1+Vector2i(1,0),Vector2i(116,227)),Vector2i(117,0))
		for y in 227:
			if img.get_pixelv(art.dingle_macro_origin0+Vector2i(116,y))!=img.get_pixelv(art.dingle_macro_origin1+Vector2i(0,y)):return {}
	else:source_image.blit_rect(img,Rect2i(art.dingle_macro_origin0,MACRO.MASK_SIZE),Vector2i.ZERO)
	if sha(source_image.get_data())!=MACRO.RAW_SHA:return {}
	var real_ext:=0;var real_inner:=0;var invalid:=0
	var actual_field:IrishDingleLayeredUplands=profile.dingle_layered_apron_field
	for y in 227:
		for x in 233:
			var p:=U.WORLD_CENTER-Vector2((y-U.SOURCE_CENTER_UV.y)*U.NATIVE_X_M,(x-U.SOURCE_CENTER_UV.x)*U.NATIVE_Z_M)
			var uv:=actual_field.source_uv(p)
			if uv.distance_to(Vector2(x,y))>.0001:return {}
			var a:=source_image.get_pixel(x,y).a
			var d:=p.distance_to(A.clamped_point(p,profile))
			if a<=0.:invalid+=1
			elif d>=U.TRANSITION_M:real_ext+=1
			elif d<=.70*U.TRANSITION_M:real_inner+=1
	if invalid!=1252 or real_ext<1000 or real_inner<100:return {}
	result["source_valid_exterior_posts"]=real_ext;result["source_masked_posts"]=invalid;result["source_valid_but_inner_protected_posts"]=real_inner;result["source_raw_sha"]=sha(source_image.get_data());result["stats"]=stats;result["split"]=art.dingle_macro_split
	# All four actual exterior renderers must bind the same actual source.
	var actual_materials:=0
	for i in 4:
		var node:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if node==null:return {}
		var m:=node.material_override as ShaderMaterial
		if m==null:m=node.get_active_material(0) as ShaderMaterial
		if m==null or not bool(m.get_shader_parameter("irish_dingle_macro_active")) or m.get_shader_parameter("irish_dingle_macro_origin0")!=Vector2(art.dingle_macro_origin0):return {}
		actual_materials+=1
	result["actual_exterior_materials"]=actual_materials
	return result
func take(name:String,inspection:bool,target:Vector3,anchor:Vector3)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.get_size()!=Vector2i(1280,720) or root.get_camera_3d()!=cam:return false
	var path:=out.path_join(name+".png")
	if im.save_png(path)!=OK:return false
	var row={"name":name,"inspection_only":inspection,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":im.get_width(),"height":im.get_height(),"camera_position":vec(cam.global_position),"camera_basis":[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)],"target":vec(target),"anchor":vec(anchor),"fov":cam.fov,"far_m":cam.far,"ground_clearance":cam.global_position.y-world.height(cam.global_position.x,cam.global_position.z),"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state,"actual_tire":vec(game.tire.global_position)}
	rows.append(row);var f:=FileAccess.open(out.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(out.path_join("views.partial.jsonl")) else FileAccess.WRITE)
	if f==null:return false
	f.seek_end();f.store_line(JSON.stringify(row));f.close();RenderingServer.render_loop_enabled=false
	return true
func run()->void:
	var arm:=arg("--dingle-macro-arm");var source:=arg("--source-sha");out=arg("--capture-dir")
	if arm not in ["stock","positive","negative"] or source.length()!=40 or out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK or FileAccess.file_exists(out.path_join("views.partial.jsonl")):quit(2);return
	RenderingServer.render_loop_enabled=false;game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;cam=root.get_camera_3d();profile=world.regional_profile as IrishRegionalTerrain
	if profile==null or not is_instance_valid(cam) or not profile.dingle_layered_apron_active or not profile.dingle_apron_active or profile.near_landforms_active or game.state!="READY" or not game.tire.freeze or game.career.selected_id!="child_bike" or game.stage_score!=0:quit(3);return
	if ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and (not game._fixed_camera_presentation_enabled() or game.fixed_camera_presentation.proxy!=cam or not cam.current or game.camera.current):quit(3);return
	var expected_far:float=IrishRegionalHorizon.far_plane(profile)
	if absf(game.camera.far-expected_far)>.001 or absf(cam.far-expected_far)>.001:quit(4);return
	var mesh:=mesh_receipt();var physical:=physical_receipt();var material:=material_receipt();var macro:=macro_receipt(arm=="positive")
	if mesh.is_empty() or physical.size()<1 or material.is_empty() or macro.is_empty():quit(5);return
	var initial:Vector3=game.tire.global_position;var focus:=cam.global_position-cam.global_basis.z
	if not await take("00-actual-ready",false,focus,initial):quit(6);return
	game.set_process(false);game.set_physics_process(false);game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
	if is_instance_valid(nav):nav.visible=false
	for spec in VIEWS:
		var q:Vector2=spec[1];var ground:float=world.height(q.x,q.y);var anchor:=Vector3(q.x,ground,q.y);var eye:=anchor+Vector3.UP*float(spec[2]);var heading:=deg_to_rad(float(spec[3]));var pitch:=deg_to_rad(float(spec[4]));var target:=eye+Vector3(cos(heading)*cos(pitch),sin(pitch),sin(heading)*cos(pitch))*1000.
		world.sync_region(anchor)
		if is_instance_valid(world.regional_upland_landscape):
			world.regional_upland_landscape.sync(anchor,Vector3.ZERO,true)
			if is_instance_valid(world.regional_upland_landscape.ground_ecology):world.regional_upland_landscape.ground_ecology.sync(anchor,true)
		for i in 3:await physics_frame
		cam.global_position=eye;cam.look_at(target);cam.fov=float(spec[5])
		if not await take(String(spec[0]),true,target,anchor):quit(7);return
	var receipt:Dictionary={"source_sha":source,"arm":arm,"renderer":RenderingServer.get_current_rendering_method(),"display_driver":DisplayServer.get_name(),"layered_active":profile.dingle_layered_apron_active,"broad_active":profile.broad_landforms_active,"near_active":profile.near_landforms_active,"raw_source_sha256":profile.dingle_layered_apron_field.source_sha if profile.dingle_layered_apron_active else "","source_posts":profile.dingle_layered_apron_field.values.size(),"views":rows,"mesh":mesh,"physical_shapes":physical,"landcover_actual":material,"macro_actual":macro,"expected_camera_far_m":expected_far,"initial_tire":vec(initial),"final_tire":vec(game.tire.global_position),"score":game.stage_score,"hits":game.career_hits.hits.size(),"save_absent":not FileAccess.file_exists("user://descent_career_v2.cfg")}
	var f:=FileAccess.open(out.path_join("views.json"),FileAccess.WRITE)
	if f==null:quit(8);return
	f.store_string(JSON.stringify(receipt));f.close();print("IRISH_DINGLE_EXTERIOR_MACRO_NATIVE_VIEWS ",JSON.stringify(receipt));game.trace.close();quit(0)
