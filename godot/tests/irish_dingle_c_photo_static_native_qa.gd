extends SceneTree
# Photo-specific C native static matched soil/leaf source inspection, exact source geometry & terrain unchanged.
# Untouched ordinary CAREER READY, no tire launch, teleport, score mutation
# or fake gameplay. Geographic inspection changes ONLY actual camera pose
# and normal source/terrain streaming, explicitly labeled in all receipts.
const VIEWS:=[
	["close-photo-leaf-ground",Vector2(32.,56.),.28,Vector2(34.,56.),12,.05],
	["near-improved-grass",Vector2(32.,56.),.65,Vector2(46.,58.),12],
	["midfield-valley",Vector2(430.,130.),4.,Vector2(590.,80.),12],
	["mapped-wet-grassland",Vector2(792.,336.),1.4,Vector2(814.,284.),22],
	["far-flank-crest",Vector2(950.,-200.),10.,Vector2(840.,170.),12],
]
var source:String
var arm:String
var raw:String
var game:Node3D
var world:MountainWorld
var profile:IrishDingleCoherentTerrain
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var source_receipt:Dictionary={}
var initial_inventory:Array[Dictionary]=[]
var inspection_inventory:Array[Dictionary]=[]
var photo_material_source:Dictionary={}
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func save_hash()->String:return FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "absent"
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis_vec(v:Basis)->Array:return [vec(v.x),vec(v.y),vec(v.z)]
func frames(n:int)->void:
	for i in n:
		await physics_frame
		await process_frame
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes)
	return h.finish().hex_encode()
func inventory()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for child in world.targets.get_children():
		var target:=child as DescentTarget
		if not is_instance_valid(target):continue
		var b:RigidBody3D=target.light_body if is_instance_valid(target.light_body) else target.moving_body
		result.append({"id":target.target_id,"source_placement":bool(target.get_meta("dingle_actual_placement",false)),"source_class":int(target.get_meta("dingle_source_class",-1)),"source_polygon":int(target.get_meta("dingle_source_polygon",0)),"recipe":str(target.get_meta("dingle_actual_recipe","")),"kind":target.kind,"position":vec(target.global_position),"body_position":vec(b.global_position) if is_instance_valid(b) else [],"body_basis":basis_vec(b.global_basis) if is_instance_valid(b) else [],"mass":b.mass if is_instance_valid(b) else target.physical_animal_mass(),"body_freeze":b.freeze if is_instance_valid(b) else false,"skeletal":is_instance_valid(target.animal_skeleton),"broken":target.broken})
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.id)<str(b.id))
	return result
func actual_ground_ray(p:Vector2)->Dictionary:
	var h:=profile.height(p.x,p.y)
	var origin:=Vector3(p.x,h+80.,p.y);var end:=Vector3(p.x,h-50.,p.y)
	var query:=PhysicsRayQueryParameters3D.create(origin,end)
	query.collide_with_areas=false
	var excluded:Array[RID]=[]
	for i in 12:
		query.exclude=excluded
		var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():break
		var col:=hit.get("collider") as CollisionObject3D
		if col==null:break
		if is_instance_valid(world.regional_stream) and col==world.regional_stream.collider:
			return {"found":true,"point":vec(hit.position),"height_error_m":absf(float(hit.position.y)-h),"collider":String(col.name),"collider_class":col.get_class(),"actual_source_owner_same":col==world.regional_stream.collider,"collision_layer":col.collision_layer,"shape_index":int(hit.get("shape",-1)),"actual_normal":vec(hit.normal),"excluded_nonterrain":excluded.size()}
		excluded.append(col.get_rid())
	return {"found":false,"excluded_nonterrain":excluded.size()}
func terrain_receipt(p:Vector2)->Dictionary:
	return {"p":[p.x,p.y],"source_height_m":profile.height(p.x,p.y),"source_collision_height_m":profile.collision_height(p.x,p.y),"world_height_m":world.height(p.x,p.y),"actual_source_class":profile.class_at(p),"actual_source_class_name":profile.class_name_at(p),"actual_physical_surface":world.surface_kind(p.x,p.y),"actual_water_site":profile.water_site_at(p.x,p.y),"actual_source_wet_grass":profile.wet_grassland_at(p),"actual_normal":vec(profile.normal_at(p.x,p.y)),"ray":actual_ground_ray(p)}
func habitat_receipt()->Dictionary:
	var d:Dictionary=world.call("actual_dingle_c_habitat_snapshot")
	return d
func material_receipt()->Dictionary:
	var mat:=world.ground_material as ShaderMaterial
	var result:Dictionary={"actual_shader":mat.shader.resource_path if is_instance_valid(mat) and mat.shader!=null else "","bound":false}
	var material=world.get("dingle_c_surface_material")
	var habitat=world.get("dingle_c_surface_habitat")
	if material!=null and is_instance_valid(material):
		result["bound"]=true;result["source_ok"]=bool(material.source_ok);result["same_habitat_owner"]=material.habitat==habitat;result["receipt"]=material.receipt
		var atlas:=mat.get_shader_parameter("c_source_atlas") as Texture2D
		if is_instance_valid(atlas):
			var im:=atlas.get_image()
			if im!=null:
				var bytes:=im.get_data()
				result["actual_atlas_size"]=[im.get_width(),im.get_height()]
				result["actual_atlas_format"]=int(im.get_format());result["actual_atlas_rgba_float"]=im.get_format()==Image.FORMAT_RGBAF;result["actual_atlas_bytes"]=bytes.size();result["actual_atlas_sha"]=digest(bytes)
		var maps:Array=[]
		for i in 6:
			var row:Array=[]
			for field in ["c_color_","c_normal_","c_orm_"]:
				var tex:=mat.get_shader_parameter(field+str(i)) as Texture2D
				row.append(tex.resource_path if is_instance_valid(tex) else "")
			maps.append(row)
		result["actual_pbr_maps"]=maps
	return result
func photo_tex_image(tex:Texture2D)->Image:
	if not is_instance_valid(tex):return null
	var image:=tex.get_image()
	if image==null or image.is_empty():return null
	if image.is_compressed() and image.decompress()!=OK:return null
	image.convert(Image.FORMAT_RGBA8)
	return image
func photo_texture_receipt(photo:IrishDingleCPhotoSward)->Dictionary:
	var result:Dictionary={"active":true,"valid":false,"actual_source_shader":"","tiers":[],"alpha_levels":[]}
	if not is_instance_valid(photo) or not photo.source_ok or photo.materials.size()!=2:return result
	var first:ShaderMaterial=photo.materials[0]
	var color:=first.get_shader_parameter("leaf_color") as Texture2D;var normal:=first.get_shader_parameter("leaf_normal") as Texture2D
	var c:=photo_tex_image(color);var n:=photo_tex_image(normal)
	if c==null or n==null:return result
	result["actual_source_shader"]=first.shader.resource_path
	result["actual_color_source_sha"]=FileAccess.get_sha256(color.resource_path);result["actual_normal_source_sha"]=FileAccess.get_sha256(normal.resource_path)
	result["actual_color_source_path"]=color.resource_path;result["actual_normal_source_path"]=normal.resource_path
	result["actual_color_size"]=[c.get_width(),c.get_height()];result["actual_normal_size"]=[n.get_width(),n.get_height()]
	result["actual_color_mips"]=c.get_mipmap_count();result["actual_normal_mips"]=n.get_mipmap_count()
	var ratios:Array=[];var base_coverage:=0.;var levels:Array=[];var bytes:=c.get_data()
	for level in range(0,7):
		var w:=maxi(1,c.get_width()>>level);var h:=maxi(1,c.get_height()>>level);var offset:=c.get_mipmap_offset(level);var count:=0
		for i in range(offset+3,offset+w*h*4,4):count+=int(bytes[i]>=128)
		var coverage:=float(count)/float(w*h)
		if level==0:base_coverage=coverage
		var ratio:=coverage/maxf(.000001,base_coverage);ratios.append(ratio);levels.append({"level":level,"dimensions":[w,h],"alpha_centers":count,"coverage":coverage,"ratio":ratio})
	result["alpha_levels"]=levels
	var tiers:Array=[];var tier_ok:=true
	for i in photo.materials.size():
		var m:ShaderMaterial=photo.materials[i]
		var q:Dictionary={"tier":i,"shader":m.shader.resource_path,"same_color":m.get_shader_parameter("leaf_color")==color,"same_normal":m.get_shader_parameter("leaf_normal")==normal,"near":m.get_shader_parameter("lod_near"),"far":m.get_shader_parameter("lod_far"),"begin_near":m.get_shader_parameter("begin_near"),"begin_far":m.get_shader_parameter("begin_far")}
		tier_ok=tier_ok and bool(q.same_color) and bool(q.same_normal) and q.shader=="res://shaders/irish_dingle_c_photo_sward.gdshader" and float(q.near)==(8. if i==0 else 24.) and float(q.far)==(14. if i==0 else 34.)
		tiers.append(q)
	result["tiers"]=tiers
	result["valid"]=tier_ok and result.actual_color_source_sha=="7f5c92523876f7c406dc4f7055598ca97bbe725c38816b1ae5f555f77fb7b623" and result.actual_normal_source_sha=="e385c7ee7629dc265c58e1c5dc49b925f35c9d2998b4783a18b43a140ccc5f74" and result.actual_color_size==[1024,1024] and result.actual_normal_size==[512,512] and result.actual_color_mips==10 and result.actual_normal_mips==9 and levels[5].alpha_centers==167 and levels[6].alpha_centers==51
	return result
func source_pose(t:Transform3D)->Array:return [basis_vec(t.basis),vec(t.origin)]
func root_text(row:Dictionary,pose:Transform3D)->String:
	return JSON.stringify([row.get("root_id",""),vec(Vector3(row.p.x,0,row.p.y)),row.source_oid,row.source_class,row.role,source_pose(pose)])
func photo_view_receipt(cam:Camera3D)->Dictionary:
	var low:IrishDingleCLowHabitat=world.dingle_c_low_habitat
	if not is_instance_valid(low) or not low.source_ok:return {"valid":false,"active":false,"reason":"actual low flora unavailable"}
	var active:=is_instance_valid(low.photo_sward)
	var expected_original:Array[String]=[];var retained:Array[String]=[];var original_roles:Dictionary={};var actual_roles:Dictionary={};var driver_errors:=0;var source_errors:=0;var max_seat_error:=0.
	# Independent deterministic source ledger of every original wanted tile at the actual camera, even if positive geometry replaced roles0/1.
	var cp:=world.to_local(cam.global_position);var key:=low._key(Vector2(cp.x,cp.z));var origin:=low._center(key)
	for x in range(-4,5):
		for z in range(-4,5):
			var k:=key+Vector2i(x,z)
			if low._center(k).distance_to(origin)>low.LOAD_RADIUS:continue
			if not Rect2(Vector2(k)*low.CELL,Vector2.ONE*low.CELL).intersects(Rect2(IrishDingleCSurfaceHabitat.MINIMUM,IrishDingleCSurfaceHabitat.MAXIMUM-IrishDingleCSurfaceHabitat.MINIMUM)):continue
			for r in low.plan(k):
				var id:=str(r.role);original_roles[id]=int(original_roles.get(id,0))+1;expected_original.append(root_text(r,r.pose))
	for k in low.live.keys():
		var tile:Dictionary=low.live[k];var groups:Dictionary={}
		for r in tile.rows:
			var role:int=r.role
			if not groups.has(role):groups[role]=[]
			groups[role].append(r)
		for role in groups:
			var node:=tile.node.get_node_or_null("SourceRole_%d"%role) as MultiMeshInstance3D
			if not is_instance_valid(node) or node.multimesh==null or node.multimesh.instance_count!=groups[role].size():driver_errors+=1;continue
			for i in groups[role].size():
				var r:Dictionary=groups[role][i];var tr:=node.multimesh.get_instance_transform(i);var expect:Transform3D=r.pose
				if not tr.is_equal_approx(expect):driver_errors+=1
				var id:=str(role);actual_roles[id]=int(actual_roles.get(id,0))+1
				if role in [2,3]:retained.append(root_text(r,tr))
	expected_original.sort();retained.sort()
	var check_original:=true
	for role in [0,1,2,3]:
		var expected:=0 if active and role in [0,1] else int(original_roles.get(str(role),0))
		check_original=check_original and int(actual_roles.get(str(role),0))==expected
	var photo_ledger:Array[String]=[];var near_frustum:=0;var mid_frustum:=0;var actual_photo_driver_roots:=0;var photo_snapshot:Dictionary={}
	if active:
		var photo:=low.photo_sward
		photo_snapshot=photo.snapshot()
		for id in photo.live.keys():
			var tile:Dictionary=photo.live[id];var groups:Dictionary={}
			for r in tile.roots:
				var role:int=r.role
				if not groups.has(role):groups[role]=[]
				groups[role].append(r)
			for role in groups:
				var node:=tile.node.get_node_or_null("PhotoSource_%d"%role) as MultiMeshInstance3D
				if not is_instance_valid(node) or node.multimesh==null or node.multimesh.instance_count!=groups[role].size():driver_errors+=1;continue
				for i in groups[role].size():
					var r:Dictionary=groups[role][i];var tr:=node.multimesh.get_instance_transform(i);var expect:Transform3D=r.pose
					if not tr.is_equal_approx(expect):driver_errors+=1
					var source0:=low.authority.source_support(r.p)
					if source0.is_empty() or int(source0.source_oid)!=int(r.source_oid) or int(source0.source_class)!=int(r.source_class) or world.surface_kind(r.p.x,r.p.y)!="GRASS" or world.in_lake(r.p.x,r.p.y):source_errors+=1
					max_seat_error=maxf(max_seat_error,absf(tr.origin.y+float(r.embed)-float(r.seat_y)))
					photo_ledger.append(root_text(r,tr));actual_photo_driver_roots+=1
					var dist:=Vector2(cp.x,cp.z).distance_to(r.p)
					var global0:=world.to_global(tr.origin+Vector3.UP*.04)
					if cam.is_position_in_frustum(global0) and not cam.is_position_behind(global0):
						if int(r.tier)==0 and dist<14.:near_frustum+=1
						elif int(r.tier)==1 and dist>8. and dist<34.:mid_frustum+=1
	photo_ledger.sort()
	var actual_photo_ok:bool=not active or (bool(photo_snapshot.get("source_ok",false)) and actual_photo_driver_roots==int(photo_snapshot.get("actual_source_geometry_roots",-1)) and int(photo_snapshot.get("actual_triangles",0))>0 and int(photo_snapshot.get("actual_triangles",0))<=int(photo_snapshot.get("fixed_triangle_cap",0)) and actual_photo_driver_roots>0 and float(photo_snapshot.get("actual_loaded_fade_safety_m",-1.))>=0. and int(photo_snapshot.get("actual_new_colliders",-1))==0 and int(photo_snapshot.get("physics_or_score_writes",-1))==0)
	return {"active":active,"valid":check_original and low.previous_key==key and driver_errors==0 and source_errors==0 and max_seat_error<=.00005 and actual_photo_ok and low.tread_step.is_valid() and low.tread_snapshot.is_valid(),"actual_source_camera_key":[key.x,key.y],"actual_low_last_key":[low.previous_key.x,low.previous_key.y],"original_source_plan_rows":expected_original.size(),"original_source_plan_sha":digest("\n".join(expected_original).to_utf8_buffer()),"original_role_counts":original_roles,"actual_original_role_counts":actual_roles,"actual_retained_source_roles_2_3_rows":retained.size(),"actual_retained_source_roles_2_3_sha":digest("\n".join(retained).to_utf8_buffer()),"actual_photo_driver_roots":actual_photo_driver_roots,"actual_photo_driver_root_sha":digest("\n".join(photo_ledger).to_utf8_buffer()),"actual_photo_root_source_errors":source_errors,"actual_driver_transform_errors":driver_errors,"actual_photo_max_seat_error_m":max_seat_error,"actual_photo_near_frustum_candidates":near_frustum,"actual_photo_mid_frustum_candidates":mid_frustum,"actual_photo":photo_snapshot,"tread_observer_bound":low.tread_step.is_valid() and low.tread_snapshot.is_valid(),"actual_new_colliders":0,"physics_or_score_writes":0}
func collision_receipt()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for child in world.regional_stream.collider.get_children():
		var c:=child as CollisionShape3D
		if not is_instance_valid(c):continue
		var shape:=c.shape as ConcavePolygonShape3D
		if not is_instance_valid(shape):continue
		var faces:=shape.get_faces()
		result.append({"position":vec(c.position),"face_vertices":faces.size(),"face_sha":digest(faces.to_byte_array())})
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.position)<str(b.position))
	return result
func visual_terrain_receipt()->Dictionary:
	var meshes:Array[Dictionary]=[]
	var ring_count:=0;var ring_vertices:=0;var ring_triangles:=0;var ring_collision_objects:=0
	var ring_shader:=""
	for child in world.regional_stream.get_children():
		if str(child.name).begins_with("ScenicApron_"):
			var m:=child as MeshInstance3D
			if not is_instance_valid(m) or not is_instance_valid(m.mesh):continue
			var ar:Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
			meshes.append({"name":str(m.name),"vertices":vv.size(),"vertex_sha":digest(vv.to_byte_array()),"normal_sha":digest(nn.to_byte_array())})
		elif str(child.name).begins_with("ActualDingleVista_"):
			if child is CollisionObject3D:ring_collision_objects+=1
			var m:=child as MeshInstance3D
			if not is_instance_valid(m) or not is_instance_valid(m.mesh):continue
			var ar:Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			ring_count+=1;ring_vertices+=vv.size();ring_triangles+=int((ids.size() if not ids.is_empty() else vv.size())/3)
			var mat:=m.material_override as ShaderMaterial
			if mat!=null and mat.shader!=null:ring_shader=mat.shader.resource_path
	meshes.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.name)<str(b.name))
	return {"aprons":meshes,"normal_active":profile.visual_normal_active,"vista_active":IrishDingleWideVista.active(profile),"actual_ring_nodes":ring_count,"actual_ring_vertices":ring_vertices,"actual_ring_triangles":ring_triangles,"actual_ring_collision_objects":ring_collision_objects,"actual_ring_shader":ring_shader,"actual_ring_receipt":profile.get_meta("actual_dingle_wide_vista_metrics",{})}
func lighting_receipt()->Dictionary:
	var env:=world.get_world_3d().environment
	var sun:DirectionalLight3D
	for c in world.get_children():
		if c is DirectionalLight3D:sun=c;break
	if not is_instance_valid(env) or not is_instance_valid(sun):return {"valid":false}
	var ex:CameraAttributesPhysical=world.exposure
	return {"valid":is_instance_valid(ex),"fog_density":env.fog_density,"fog_enabled":env.fog_enabled,"tonemap_exposure":env.tonemap_exposure,"ambient_energy":env.ambient_light_energy,"sun_transform":[basis_vec(sun.global_basis),vec(sun.global_position)],"sun_energy":sun.light_energy,"sun_angular_distance":sun.light_angular_distance,"sun_color":str(sun.light_color),"exposure_aperture":ex.exposure_aperture if is_instance_valid(ex) else -1.,"exposure_shutter":ex.exposure_shutter_speed if is_instance_valid(ex) else -1.,"exposure_iso":ex.exposure_sensitivity if is_instance_valid(ex) else -1.,"daylight_active":world.irish_dingle_c_daylight_active}
func source_summary()->Dictionary:
	var apron_vertices:Array=[]
	for i in 4:
		var mesh:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if is_instance_valid(mesh) and is_instance_valid(mesh.mesh):
			var arr:Array=mesh.mesh.surface_get_arrays(0);apron_vertices.append(arr[Mesh.ARRAY_VERTEX].size())
	var props:=0;var animals:=0
	for r in initial_inventory:
		props+=int(str(r.id).begins_with("B0-DINGLE-PROP-"))
		animals+=int(str(r.id).begins_with("B0-DINGLE-FAUNA-"))
	return {"world_has_actual_c":world.has_actual_dingle_c(),"loaded":profile.loaded,"active":profile.actual_dingle_c_active,"source_height_sha":profile.source_height_sha,"source_class_sha":profile.source_class_sha,"source_apron_sha":profile.source_apron_sha,"native_height_posts":profile.heights.size(),"native_class_bytes":profile.classes.size(),"native_apron_posts":profile.apron.size(),"fine_spacing_m":profile.fine_spacing_m,"coarse_spacing_m":profile.coarse_spacing_m,"dense_geometry":profile.dense_geometry,"source_min":[profile.minimum.x,profile.minimum.y],"source_max":[profile.maximum.x,profile.maximum.y],"actual_apron_vertices":apron_vertices,"authored_pond_active":profile.authored_pond_active,"actual_physical_target_count":world.target_count,"actual_props":props,"actual_animals":animals,"actual_wildlife":world.wildlife.size(),"actual_habitat":habitat_receipt(),"actual_material":material_receipt(),"visual_terrain":visual_terrain_receipt(),"physical_faces":collision_receipt(),"lighting":lighting_receipt()}
func take(name:String,inspection:bool,anchor:Vector2,focus:Vector3=Vector3.ZERO)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var actual_cam:=root.get_camera_3d()
	var img:=root.get_texture().get_image();var t:RigidBody3D=game.tire
	var path:=raw.path_join(name+".png")
	var good:=is_instance_valid(actual_cam) and img!=null and img.get_width()==1280 and img.get_height()==720 and img.save_png(path)==OK
	ck(good,"original actual 1280x720 native "+name)
	if good:
		var row:Dictionary={"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"inspection_only":inspection,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"game_time":game.time,"state":game.state,"run_id":game.run_id,"score":game.stage_score,"hits":game.career_hits.hits.duplicate(true),"tire":vec(t.global_position),"tire_velocity":vec(t.linear_velocity),"tire_angular":vec(t.angular_velocity),"tire_freeze":t.freeze,"path_m":game.total_path,"view_eye":vec(actual_cam.global_position),"view_focus":vec(focus if inspection else actual_cam.global_position-actual_cam.global_basis.z),"view_basis":basis_vec(actual_cam.global_basis),"fov":actual_cam.fov,"current_name":String(actual_cam.name),"actual_camera_current":actual_cam.current,"camera_far":actual_cam.far,"physical_faces":collision_receipt(),"director":game.camera.director_snapshot() if not inspection else {},"lens":game.camera.lens_snapshot() if not inspection else {},"eye_clearance_m":actual_cam.global_position.y-profile.height(actual_cam.global_position.x,actual_cam.global_position.z),"terrain":terrain_receipt(anchor),"actual_habitat":habitat_receipt(),"actual_photo":photo_view_receipt(actual_cam),"actual_renderer_stats":{"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)},"hud":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible if not inspection else false}
		ck(bool(row.actual_photo.get("valid",false)) and bool(row.actual_photo.get("active",false))==(arm=="positive"),"actual per-view photo/source root and driver parity "+name)
		if arm=="positive" and name in ["00-actual-c-ready","01-close-photo-leaf-ground","02-near-improved-grass"]:
			ck(int(row.actual_photo.get("actual_photo_near_frustum_candidates",0))>0,"actual close camera has source near-tier frustum eligible roots "+name)
		rows.append(row)
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	RenderingServer.render_loop_enabled=false
func finish(initial_save:String,initial_tire:Vector3)->void:
	var report:Dictionary={"source":source,"arm":arm,"actual_flags":OS.get_cmdline_user_args(),"feature_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"source_profile":world.regional_profile.get_script().resource_path,"actual_photo_material_source":photo_material_source,"actual_source_receipt":source_receipt,"initial_inventory":initial_inventory,"inspection_inventory":inspection_inventory,"final_inventory":inventory(),"initial_tire":vec(initial_tire),"final_tire":vec(game.tire.global_position),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"save_unchanged":save_hash()==initial_save,"checks":checks,"failures":failures,"rows":rows,"landscape_inspection_only":true,"gameplay_cue_claim":false,"editorial_accepted":false,"whole_map_accepted":false,"physical_gpu_claim":false}
	game.trace.close()
	var f:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify(report,"  "));f.close();quit(int(failures!=0))
func run()->void:
	source=arg("--source-sha=");arm=arg("--landscape-arm=");raw=arg("--capture-dir=")
	if source.length()!=40 or arm not in ["stock","positive","negative"] or raw.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_DINGLE_C_LANDSCAPE_ISOLATED")!="1" or OS.get_cmdline_user_args().has("--capture-mode"):quit(2);return
	var initial_save:=save_hash()
	DirAccess.make_dir_recursive_absolute(raw)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(12)
	world=game.world;profile=world.regional_profile as IrishDingleCoherentTerrain
	var cam:=root.get_camera_3d()
	if not is_instance_valid(world) or not is_instance_valid(profile) or not is_instance_valid(cam):quit(3);return
	ck(game.state=="READY" and game.tire.freeze and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.career.selected_id=="child_bike" and initial_save=="absent","actual ordinary C career READY, no injected progress or capture mode")
	ck(world.has_actual_dingle_c() and profile.loaded and profile.actual_dingle_c_active and not profile.authored_pond_active,"actual coherent C terrain, authored pond OFF")
	ck(game.dingle_crest_active and game.aim_slider.value==0. and game.power_slider.value==12. and is_equal_approx(rad_to_deg(float(game.aim)),-15.0) and game.launch_button.is_visible_in_tree(),"actual untouched real source crest relative aim0, world yaw−15, power12; no launch")
	ck(Vector2(game.tire.global_position.x,game.tire.global_position.z).distance_to(Vector2(-10.,-210.))<.001,"actual ordinary crest seat XZ")
	initial_inventory=inventory()
	source_receipt=source_summary()
	ck(not bool(source_receipt.visual_terrain.normal_active) and not bool(source_receipt.visual_terrain.vista_active) and not world.irish_dingle_c_daylight_active and not ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_c_apron_art_review") and not ExperimentalFeatures.runtime_requested(&"irish_dingle_c_impact_dust_gust_review"),"all unrelated terrain/exterior/fog/gust feature owners actual OFF")
	var wanted_photo:=arm=="positive"
	ck(ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_c_photo_sward_review")==wanted_photo and is_instance_valid(world.dingle_c_low_habitat.photo_sward)==wanted_photo,"actual native photo feature selected only in positive arm")
	if wanted_photo:
		photo_material_source=photo_texture_receipt(world.dingle_c_low_habitat.photo_sward)
		ck(bool(photo_material_source.get("valid",false)),"actual bound photographic original source texture mip/opacity and shader tier parameters")
	else:photo_material_source={"active":false}
	ck(not source_receipt.physical_faces.is_empty(),"actual physical collider has real concave source faces")
	ck(bool(source_receipt.lighting.get("valid",false)) and not bool(source_receipt.lighting.get("daylight_active",true)) and absf(float(source_receipt.lighting.get("fog_density",0.))-.00062)<.000001,"actual unchanged source lighting/fog profile")
	ck(int(source_receipt.visual_terrain.actual_ring_nodes)==0 and int(source_receipt.visual_terrain.actual_ring_collision_objects)==0,"actual exterior ring and collider remain OFF")
	ck(int(source_receipt.actual_props)==113 and int(source_receipt.actual_animals)==56 and int(source_receipt.actual_physical_target_count)==169 and int(source_receipt.actual_wildlife)==56,"actual current crest C target inventory; no old source transplanted")
	var initial_tire:Vector3=game.tire.global_position
	await take("00-actual-c-ready",false,Vector2(initial_tire.x,initial_tire.z))
	game.set_process(false);game.set_physics_process(false)
	game.camera.set_process(false);game.camera.set_physics_process(false);cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	inspection_inventory=inventory()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var nav:=root.get_node_or_null("ModeNavigation") as CanvasLayer
	if is_instance_valid(nav):nav.visible=false
	for i in VIEWS.size():
		var v:Array=VIEWS[i];var anchor:Vector2=v[1];var aim:Vector2=v[3]
		var h:=profile.height(anchor.x,anchor.y);var eye:=Vector3(anchor.x,h+float(v[2]),anchor.y)
		var focus:=Vector3(aim.x,profile.height(aim.x,aim.y)+(float(v[5]) if v.size()>5 else .7),aim.y)
		ck(profile.class_at(anchor)==int(v[4]) and profile.water_site_at(anchor.x,anchor.y)<0 and world.surface_kind(anchor.x,anchor.y)=="GRASS","actual source dry physical grass "+String(v[0]))
		cam.global_position=eye;cam.look_at(focus)
		if cam.attributes is CameraAttributesPhysical:
			var attr:=cam.attributes as CameraAttributesPhysical;attr.frustum_focal_length=12./tan(deg_to_rad(65.)*.5)
		cam.fov=65.
		world.sync_region(Vector3(anchor.x,h,anchor.y))
		var low=world.get("dingle_c_low_habitat")
		if is_instance_valid(low):low.call("_sync",anchor)
		await frames(4)
		var ray:=actual_ground_ray(anchor)
		ck(bool(ray.get("found",false)) and float(ray.get("height_error_m",999.))<=.025,"actual physical C source triangle height "+String(v[0]))
		await take("%02d-%s"%[i+1,String(v[0])],true,anchor,focus)
	if arm=="positive":
		ck(rows.any(func(r):return String(r.name) in ["03-midfield-valley","04-mapped-wet-grassland","05-far-flank-crest"] and int(r.actual_photo.get("actual_photo_mid_frustum_candidates",0))>0),"actual mid/far inspection union has source mid-tier frustum eligible roots")
	ck(game.tire.global_position.is_equal_approx(initial_tire) and game.stage_score==0 and game.career_hits.hits.is_empty() and game.state=="READY" and game.tire.freeze,"geographic inspection never changed actual tire or score")
	ck(save_hash()==initial_save,"actual ordinary C career save unchanged")
	finish(initial_save,initial_tire)
