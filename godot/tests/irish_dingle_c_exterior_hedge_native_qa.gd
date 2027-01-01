extends SceneTree
# Current coherent Dingle C terrain visual-only matched native source inspection.
# Untouched ordinary CAREER READY, no tire launch, teleport, score mutation
# or fake gameplay. Geographic inspection changes ONLY actual camera pose
# and normal source/terrain streaming, explicitly labeled in all receipts.
const VIEWS:=[
	["north-field-edge-hedge",Vector2(800.,-440.),4.,Vector2(740.,-666.),12,2286966],
	["south-field-edge-hedge",Vector2(160.,440.),4.,Vector2(48.,640.),12,3010818],
	["south-valley-hedge-network",Vector2(650.,400.),4.,Vector2(968.,950.),12,1270339],
	["north-hill-patchwork",Vector2(950.,-200.),80.,Vector2(842.,-816.),12,1842194],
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
var lookouts:Dictionary={}
var source_hedge_rows:Array=[]
var hedge_actual:Dictionary={}
var source_apron_bytes:=PackedByteArray()
var source_macro_bytes:=PackedByteArray()
var source_water_bytes:=PackedByteArray()
var source_wide_height_bytes:=PackedByteArray()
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
			return {"found":true,"point":vec(hit.position),"height_error_m":absf(float(hit.position.y)-h),"collider":String(col.name),"actual_terrain_owner":true,"excluded_nonterrain":excluded.size()}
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
func actual_mesh_receipt(m:MeshInstance3D)->Dictionary:
	var ar:Array=m.mesh.surface_get_arrays(0)
	var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
	var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	var mat:=m.material_override as ShaderMaterial
	return {"name":String(m.name),"vertices":vv.size(),"vertex_sha":digest(vv.to_byte_array()),"normal_sha":digest(nn.to_byte_array()),"uv_sha":digest(uv.to_byte_array()),"index_sha":digest(ids.to_byte_array()),"faces":int((ids.size() if not ids.is_empty() else vv.size())/3),"shader":mat.shader.resource_path if mat!=null and mat.shader!=null else ""}
func visual_terrain_receipt()->Dictionary:
	var aprons:Array[Dictionary]=[];var rings:Array[Dictionary]=[]
	var ring_vertices:=0;var ring_triangles:=0;var exterior_colliders:=0
	var apron_mat:ShaderMaterial;var ring_mat:ShaderMaterial
	var all_aprons_same:=true;var all_rings_same:=true
	for child in world.regional_stream.get_children():
		var label:=str(child.name)
		if not label.begins_with("ScenicApron_") and not label.begins_with("ActualDingleVista_"):continue
		if child is CollisionObject3D:exterior_colliders+=1
		var m:=child as MeshInstance3D
		if not is_instance_valid(m) or not is_instance_valid(m.mesh):continue
		var mat:=m.material_override as ShaderMaterial
		if label.begins_with("ScenicApron_"):
			if apron_mat==null:apron_mat=mat
			all_aprons_same=all_aprons_same and apron_mat==mat and mat!=null
			aprons.append(actual_mesh_receipt(m))
		else:
			if ring_mat==null:ring_mat=mat
			all_rings_same=all_rings_same and ring_mat==mat and mat!=null
			var r:=actual_mesh_receipt(m);rings.append(r);ring_vertices+=int(r.vertices);ring_triangles+=int(r.faces)
	aprons.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.name)<str(b.name))
	rings.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.name)<str(b.name))
	var shared:=apron_mat!=null and apron_mat==ring_mat and all_aprons_same and all_rings_same
	var texture_receipt:Dictionary={}
	if apron_mat!=null and ring_mat!=null:
		var wb:=ring_mat.get_shader_parameter("c_apron_water_classes" if shared else "water_classes") as Texture2D
		if wb!=null:
			var wi:=wb.get_image()
			if wi!=null:texture_receipt["actual_wbm_bytes"]=wi.get_data().size();texture_receipt["actual_wbm_sha"]=digest(wi.get_data());texture_receipt["actual_wbm_size"]=[wi.get_width(),wi.get_height()]
		if shared:
			var source_texture:=apron_mat.get_shader_parameter("c_apron_source") as Texture2D
			if source_texture!=null:
				var im:=source_texture.get_image()
				if im!=null:texture_receipt["actual_atlas_bytes"]=im.get_data().size();texture_receipt["actual_atlas_sha"]=digest(im.get_data());texture_receipt["actual_atlas_size"]=[im.get_width(),im.get_height()];texture_receipt["actual_atlas_rgba8"]=im.get_format()==Image.FORMAT_RGBA8
			texture_receipt["actual_wbm_enabled"]=bool(apron_mat.get_shader_parameter("c_apron_wbm_active"))
	return {"aprons":aprons,"rings":rings,"normal_active":profile.visual_normal_active,"vista_active":IrishDingleWideVista.active(profile),"actual_ring_nodes":rings.size(),"actual_ring_vertices":ring_vertices,"actual_ring_triangles":ring_triangles,"actual_ring_collision_objects":exterior_colliders,"actual_ring_receipt":profile.get_meta("actual_dingle_wide_vista_metrics",{}),"all_aprons_same_material":all_aprons_same,"all_rings_same_material":all_rings_same,"all_exterior_shared_material":shared,"actual_texture_receipt":texture_receipt,"actual_art_receipt":world.regional_stream.dingle_c_apron_art_metrics.duplicate(true)}
## Independent native actual mesh line-intersection: no synthetic image,
## collider or source elevation proxy used to establish source visibility.
func terrain_visual_hit(from:Vector3,to:Vector3)->Dictionary:
	var best:=INF;var result:Dictionary={}
	for child in world.regional_stream.get_children():
		var m:=child as MeshInstance3D
		if not is_instance_valid(m) or not m.is_visible_in_tree() or not is_instance_valid(m.mesh) or m.mesh.get_surface_count()==0:continue
		var a:=m.to_local(from);var b:=m.to_local(to)
		var box_hit:Variant=m.mesh.get_aabb().intersects_segment(a,b)
		if box_hit==null:continue
		var ar:Array=m.mesh.surface_get_arrays(0)
		var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var count:=ids.size() if not ids.is_empty() else vv.size()
		for q in range(0,count,3):
			var ia:=ids[q] if not ids.is_empty() else q;var ib:=ids[q+1] if not ids.is_empty() else q+1;var ic:=ids[q+2] if not ids.is_empty() else q+2
			var hit:Variant=Geometry3D.segment_intersects_triangle(a,b,vv[ia],vv[ib],vv[ic])
			if hit is Vector3:
				var pos:=m.to_global(hit);var d:=from.distance_squared_to(pos)
				if d<best:
					best=d
					var wa:=m.to_global(vv[ia]);var wb:=m.to_global(vv[ib]);var wc:=m.to_global(vv[ic])
					var y_span:=maxf(wa.y,maxf(wb.y,wc.y))-minf(wa.y,minf(wb.y,wc.y))
					var up_normal:=absf((wb-wa).cross(wc-wa).normalized().y)
					result={"node":String(m.name),"point":vec(pos),"distance_m":sqrt(d),"actual_triangle_y_span_m":y_span,"actual_triangle_up_normal_y":up_normal}
	return result
func post_owner(p:Vector2)->Vector2i:
	var q:=Vector2i(((p-Vector2(-1376,-1552))*.5).floor())
	if q.x<0 or q.y<0 or q.x>=1492 or q.y>=1496:return Vector2i.ZERO
	var i:=(q.y*1493+q.x)*4;return Vector2i(source_apron_bytes[i],source_apron_bytes[i+1]+(source_apron_bytes[i+2]<<8)+(source_apron_bytes[i+3]<<16))
func source_land_measure(p:Vector2)->Dictionary:
	var owner:=post_owner(p)
	var m:=Vector2i(((p-Vector2(-1375,-1545))/10.+Vector2(.5,.5)).floor())
	var a:=0
	if m.x>=0 and m.y>=0 and m.x<299 and m.y<299:a=source_macro_bytes[(m.y*299+m.x)*4+3]
	return {"source_class":owner.x,"source_oid":owner.y,"source_macro_alpha":a}
func source_water_measure(p:Vector2)->int:
	var q:=Vector2i(((p+Vector2(8192,8192))/32.+Vector2(.5,.5)).floor())
	if q.x<0 or q.y<0 or q.x>=513 or q.y>=513:return -1
	return source_water_bytes[q.x*513+q.y]
func source_offshore_measure(p:Vector2)->Dictionary:
	var q:=Vector2i(((p+Vector2(8192,8192))/32.+Vector2(.5,.5)).floor())
	var ocean_count:=0;var min_h:=INF;var max_h:=-INF
	for dx in range(-2,3):
		for dz in range(-2,3):
			var k:=q+Vector2i(dx,dz)
			if k.x<0 or k.y<0 or k.x>=513 or k.y>=513:return {}
			var i:=k.x*513+k.y
			ocean_count+=int(source_water_bytes[i]==1)
			var h:=source_wide_height_bytes.decode_float(i*4)
			min_h=minf(min_h,h);max_h=maxf(max_h,h)
	return {"source_ocean_5x5_count":ocean_count,"source_raw_height_min":min_h,"source_raw_height_max":max_h}
func source_visibility(eye:Vector3,focus:Vector3,target:Vector2,coast:bool,offshore:bool=false)->Dictionary:
	var hit:=terrain_visual_hit(eye,focus+(focus-eye).normalized()*30.)
	if hit.is_empty():return {}
	var p:=Vector2(float(hit.point[0]),float(hit.point[2]))
	var r:=source_land_measure(p) if not coast else {"wbm_class":source_water_measure(p)}
	if offshore:r.merge(source_offshore_measure(p),true)
	r["first_actual_mesh"]=hit;r["intended_source_xz"]=[target.x,target.y];r["target_error_m"]=p.distance_to(target)
	return r
func lighting_receipt()->Dictionary:
	var env:=world.env;var sun:DirectionalLight3D
	for c in world.get_children():
		if c is DirectionalLight3D:sun=c;break
	if env==null or env.sky==null or sun==null or world.exposure==null:return {}
	var sky:=env.sky.sky_material as ShaderMaterial
	var tex:Texture2D=sky.get_shader_parameter("panorama") as Texture2D if sky!=null else null
	return {"source_sky":tex.resource_path if tex!=null else "","fog_only_active":world.irish_dingle_c_daylight_active,"source_clear_air_receipt":IrishDingleCDaylight.source_receipt(),"source_sky_rotation":vec(env.sky_rotation),"source_sky_sun_direction":vec(world.sky_sun_direction),"source_sun_color":str(sun.light_color),"source_light_energy":sun.light_energy,"source_sun_direction":vec(sun.global_basis.z),"source_lux":sun.light_intensity_lux,"source_temperature":sun.light_temperature,"source_angular_distance":sun.light_angular_distance,"shadow_enabled":sun.shadow_enabled,"shadow_max_distance":sun.directional_shadow_max_distance,"shadow_bias":sun.shadow_bias,"shadow_normal_bias":sun.shadow_normal_bias,"fog_density":env.fog_density,"fog_color":str(env.fog_light_color),"fog_light_energy":env.fog_light_energy,"fog_aerial_perspective":env.fog_aerial_perspective,"background_intensity":env.background_intensity,"ambient_energy":env.ambient_light_energy,"ambient_sky_contribution":env.ambient_light_sky_contribution,"fog_sky_affect":env.fog_sky_affect,"fog_sun_scatter":env.fog_sun_scatter,"volumetric_fog_enabled":env.volumetric_fog_enabled,"volumetric_fog_density":env.volumetric_fog_density,"volumetric_fog_length":env.volumetric_fog_length,"tonemap_agx_contrast":env.tonemap_agx_contrast,"tonemap_agx_white":env.tonemap_agx_white,"tonemap":env.tonemap_mode,"tonemap_exposure":env.tonemap_exposure,"exposure_f":world.exposure.exposure_aperture,"exposure_iso":world.exposure.exposure_sensitivity,"exposure_shutter":world.exposure.exposure_shutter_speed,"physical_units":bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))}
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
	return {"world_has_actual_c":world.has_actual_dingle_c(),"loaded":profile.loaded,"active":profile.actual_dingle_c_active,"source_height_sha":profile.source_height_sha,"source_class_sha":profile.source_class_sha,"source_apron_sha":profile.source_apron_sha,"native_height_posts":profile.heights.size(),"native_class_bytes":profile.classes.size(),"native_apron_posts":profile.apron.size(),"fine_spacing_m":profile.fine_spacing_m,"coarse_spacing_m":profile.coarse_spacing_m,"dense_geometry":profile.dense_geometry,"source_min":[profile.minimum.x,profile.minimum.y],"source_max":[profile.maximum.x,profile.maximum.y],"actual_apron_vertices":apron_vertices,"authored_pond_active":profile.authored_pond_active,"actual_physical_target_count":world.target_count,"actual_props":props,"actual_animals":animals,"actual_wildlife":world.wildlife.size(),"actual_habitat":habitat_receipt(),"actual_material":material_receipt(),"actual_lighting":lighting_receipt(),"actual_source_array_digests":[digest(profile.heights.to_byte_array()),digest(profile.classes),digest(profile.apron.to_byte_array())],"visual_terrain":visual_terrain_receipt(),"physical_faces":collision_receipt()}
func actual_hedge_receipt()->Dictionary:
	var h:IrishDingleCExteriorHedge=world.regional_stream.dingle_c_exterior_hedge
	var actual:Dictionary=world.regional_stream.dingle_c_exterior_hedge_metrics.duplicate(true)
	if not is_instance_valid(h):return {"active":false,"valid":actual.is_empty(),"mesh_count":0,"vertices":0,"triangles":0,"bodies":0}
	var verts:=0;var tris:=0;var invalid:=0;var body_count:=0;var min_margin:=INF;var min_apron:=INF
	var mesh_rows:Array[String]=[];var material_count:=0
	for child in h.get_children():
		if child is CollisionObject3D:body_count+=1
		var m:=child as MeshInstance3D
		if not is_instance_valid(m) or not is_instance_valid(m.mesh) or m.mesh.get_surface_count()!=1:invalid+=1;continue
		if m.visibility_range_begin!=0 or m.visibility_range_end!=0:invalid+=1
		var ar:=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
		var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV];var normal:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
		var mat:=m.mesh.surface_get_material(0) as StandardMaterial3D
		if mat!=null and mat==h.leaf_material and mat.albedo_texture!=null and mat.normal_texture!=null and mat.normal_enabled and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:material_count+=1
		else:invalid+=1
		verts+=vv.size();tris+=int(ids.size()/3)
		mesh_rows.append(JSON.stringify([String(m.name),vec(m.position),digest(vv.to_byte_array()),digest(ids.to_byte_array()),digest(uv.to_byte_array()),digest(normal.to_byte_array())]))
		var box:=m.mesh.get_aabb().grow(.0001)
		for v in vv:
			var p:=Vector2(v.x+m.position.x,v.z+m.position.z)
			if not v.is_finite() or not box.has_point(v):invalid+=1
			min_margin=minf(min_margin,IrishDingleCExteriorHedge.physical_margin(p))
			min_apron=minf(min_apron,IrishDingleCExteriorHedge.apron_margin(p))
	mesh_rows.sort()
	var valid:=h.source_ok and bool(actual.get("actual_wide_installed",false)) and int(actual.get("actual_segments",0))==27415 and int(actual.get("actual_source_oids",0))==163 and verts==877280 and tris==438640 and h.get_child_count()==537 and material_count==537 and body_count==0 and invalid==0 and min_margin>=64. and min_apron>=64. and bool(actual.get("actual_source_leaf_normal",false)) and float(actual.get("source_alpha_fraction",0))>.20 and float(actual.get("source_alpha_fraction",0))<.31 and h.is_visible_in_tree()
	return {"active":true,"valid":valid,"actual":actual,"mesh_count":h.get_child_count(),"vertices":verts,"triangles":tris,"bodies":body_count,"independent_invalid":invalid,"actual_source_material_meshes":material_count,"mesh_sha":digest("\n".join(mesh_rows).to_utf8_buffer()),"min_physical_margin":min_margin,"min_apron_margin":min_apron}
func actual_target_hedge(eye:Vector3,target:Vector2,oid:int)->Dictionary:
	var owner:=post_owner(target)
	var member:=false
	for r:Array in source_hedge_rows:
		if int(r[0])==11 and int(r[1])==oid and (Vector2(float(r[2]),float(r[3]))==target or Vector2(float(r[4]),float(r[5]))==target):member=true;break
	var hit:=terrain_visual_hit(Vector3(target.x,1400.,target.y),Vector3(target.x,-300.,target.y))
	var y:=profile.surveyed_apron_height(target)
	var canopy:=Vector3(target.x,y+1.35,target.y)
	var obstruction:=terrain_visual_hit(eye,canopy)
	return {"source_class":owner.x,"source_oid":owner.y,"source_plan_member":member,"actual_ground_triangle":hit,"actual_ground_height_m":y,"actual_ground_error_m":absf(float(hit.point[1])-y) if not hit.is_empty() else 999.,"terrain_obstruction_to_canopy_focus":obstruction,"canopy_focus":vec(canopy),"actual_full_geographic_clearance_m":IrishDingleCExteriorHedge.physical_margin(target)}
func source_projection_mask(cam:Camera3D,name:String,raster_px:Vector2i)->Dictionary:
	# Projection support only. Not a native depth/alpha/visibility oracle.
	# Every projected source row is from the exact licensed graph; geometric
	# LOS uses exact source triangle heights. Original image differences separate.
	var logical_rect:=cam.get_viewport().get_visible_rect()
	var raster_vec:=Vector2(raster_px)
	var screen_scale:=raster_vec/logical_rect.size
	var logical_center:=logical_rect.get_center()
	var actual_camera_transform:=cam.get_camera_transform()
	var projection_center:=cam.unproject_position(actual_camera_transform.origin-actual_camera_transform.basis.z*10.)
	var source_center_roundtrip:=cam.unproject_position(cam.project_position(logical_center,10.))
	var raster_center:Vector2=(projection_center-logical_rect.position)*screen_scale
	var center_error:=raster_center.distance_to(raster_vec*.5)
	var roundtrip_error:=source_center_roundtrip.distance_to(logical_center)
	var projection_ok:=logical_rect.position==Vector2.ZERO and logical_rect.size==Vector2(1600,900) and raster_px==Vector2i(1280,720) and center_error<.02 and roundtrip_error<.02
	var im:=Image.create(raster_px.x,raster_px.y,false,Image.FORMAT_L8);im.fill(Color.BLACK)
	var candidates:=0;var source_oids:Dictionary={}
	for r:Array in source_hedge_rows:
		var a:=Vector2(float(r[2]),float(r[3]));var b:=Vector2(float(r[4]),float(r[5]));var m:Vector2=(a+b)*.5
		var max_height:=2.05 if int(r[0])==11 else 3.16
		var mid:=world.to_global(Vector3(m.x,float(r[7])+max_height*.8,m.y))
		if cam.is_position_behind(mid) or not cam.is_position_in_frustum(mid):continue
		var target_local:=world.to_local(mid);var eye:=world.to_local(cam.global_position);var obstructed:=false
		for i in range(1,20):
			var q:Vector3=eye.lerp(target_local,float(i)/20.)
			if q.y<profile.surveyed_apron_height(Vector2(q.x,q.z))+.04:obstructed=true;break
		if obstructed:continue
		var n:=Vector2(-(b.y-a.y),b.x-a.x).normalized();var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var projected:=0
		for p:Vector2 in [a+n*.65,a-n*.65,b+n*.65,b-n*.65]:
			for offset:float in [0.,max_height]:
				var v:=world.to_global(Vector3(p.x,profile.surveyed_apron_height(p)+offset,p.y))
				if cam.is_position_behind(v):continue
				var screen:Vector2=(cam.unproject_position(v)-logical_rect.position)*screen_scale
				lo=lo.min(screen);hi=hi.max(screen);projected+=1
		if projected<4:continue
		var rect:=Rect2i(Vector2i(floori(lo.x)-5,floori(lo.y)-5),Vector2i(ceili(hi.x)-floori(lo.x)+11,ceili(hi.y)-floori(lo.y)+11)).intersection(Rect2i(Vector2i.ZERO,raster_px))
		if not rect.has_area():continue
		im.fill_rect(rect,Color.WHITE);candidates+=1;source_oids[int(r[1])]=true
	var count:=im.get_data().count(255)
	var path:=raw.path_join(name+".hedge-mask.png");var ok:=im.save_png(path)==OK
	return {"actual_source_projection_rows":candidates,"actual_source_projection_oids":source_oids.size(),"mask_white_pixels":count,"mask_path":path.get_file(),"mask_sha":FileAccess.get_sha256(path) if ok else "","source_projection_only":true,"actual_projection_logical_rect":[logical_rect.position.x,logical_rect.position.y,logical_rect.size.x,logical_rect.size.y],"actual_projection_raster_px":[raster_px.x,raster_px.y],"actual_projection_scale":[screen_scale.x,screen_scale.y],"actual_projection_optical_center_raster":[raster_center.x,raster_center.y],"actual_projection_center_error_px":center_error,"actual_projection_roundtrip_error_logical_px":roundtrip_error,"actual_projection_mapping_ok":projection_ok}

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
		var row:Dictionary={"name":name,"path":path.get_file(),"sha256":FileAccess.get_sha256(path),"width":img.get_width(),"height":img.get_height(),"inspection_only":inspection,"engine_tick":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"game_time":game.time,"state":game.state,"run_id":game.run_id,"score":game.stage_score,"hits":game.career_hits.hits.duplicate(true),"tire":vec(t.global_position),"tire_velocity":vec(t.linear_velocity),"tire_angular":vec(t.angular_velocity),"tire_freeze":t.freeze,"path_m":game.total_path,"view_eye":vec(actual_cam.global_position),"view_focus":vec(focus if inspection else actual_cam.global_position-actual_cam.global_basis.z),"view_basis":basis_vec(actual_cam.global_basis),"fov":actual_cam.fov,"current_name":String(actual_cam.name),"actual_camera_current":actual_cam.current,"camera_far":actual_cam.far,"physical_faces":collision_receipt(),"director":game.camera.director_snapshot() if not inspection else {},"lens":game.camera.lens_snapshot() if not inspection else {},"eye_clearance_m":actual_cam.global_position.y-profile.height(actual_cam.global_position.x,actual_cam.global_position.z),"terrain":terrain_receipt(anchor),"actual_habitat":habitat_receipt(),"actual_hedge_mask":source_projection_mask(actual_cam,name,Vector2i(img.get_width(),img.get_height())),"actual_renderer_stats":{"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)},"hud":game.hud_art.get_script().resource_path,"launch_controls_visible":game.launch_controls.visible if not inspection else false}
		ck(bool(row.actual_hedge_mask.get("actual_projection_mapping_ok",false)),"actual logical camera to original raster transform and center round-trip "+name)
		rows.append(row)
		var f:=FileAccess.open(raw.path_join("views.partial.jsonl"),FileAccess.READ_WRITE if FileAccess.file_exists(raw.path_join("views.partial.jsonl")) else FileAccess.WRITE)
		if f!=null:f.seek_end();f.store_line(JSON.stringify(row));f.close()
	RenderingServer.render_loop_enabled=false
func finish(initial_save:String,initial_tire:Vector3)->void:
	var report:Dictionary={"source":source,"arm":arm,"actual_flags":OS.get_cmdline_user_args(),"feature_state":ExperimentalFeatures.snapshot(root.get_node("PlayerSettings").experimental_values),"source_profile":world.regional_profile.get_script().resource_path,"actual_hedge_geometry":hedge_actual,"actual_source_receipt":source_receipt,"initial_inventory":initial_inventory,"inspection_inventory":inspection_inventory,"final_inventory":inventory(),"initial_tire":vec(initial_tire),"final_tire":vec(game.tire.global_position),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"save_unchanged":save_hash()==initial_save,"checks":checks,"failures":failures,"rows":rows,"actual_geographic_lookouts":lookouts,"landscape_inspection_only":true,"gameplay_cue_claim":false,"editorial_accepted":false,"whole_map_accepted":false,"physical_gpu_claim":false}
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
	source_apron_bytes=FileAccess.get_file_as_bytes("res://assets/elevation/irish_dingle_c_apron_art/apron_class_oid.bin").decompress(8940084,FileAccess.COMPRESSION_DEFLATE)
	source_macro_bytes=FileAccess.get_file_as_bytes("res://assets/elevation/irish_dingle_c_apron_art/apron_macro_rgba.bin").decompress(357604,FileAccess.COMPRESSION_DEFLATE)
	source_water_bytes=FileAccess.get_file_as_bytes("res://assets/elevation/irish_dingle_c_wide_vista/water-class.00.bin").decompress(263169,FileAccess.COMPRESSION_DEFLATE)
	var wide_packed:=PackedByteArray()
	for i in 7:wide_packed.append_array(FileAccess.get_file_as_bytes("res://assets/elevation/irish_dingle_c_wide_vista/height.%02d.bin"%i))
	source_wide_height_bytes=wide_packed.decompress(1052676,FileAccess.COMPRESSION_DEFLATE)
	ck(digest(source_apron_bytes)==IrishDingleCApronArt.CLASS_RAW and digest(source_macro_bytes)==IrishDingleCApronArt.MACRO_RAW and digest(source_water_bytes)==IrishDingleWideVista.W_SHA and digest(source_wide_height_bytes)==IrishDingleWideVista.H_SHA,"actual exact source lookup bytes and native wide height in independent visibility observer")
	ck(bool(source_receipt.visual_terrain.normal_active) and bool(source_receipt.visual_terrain.vista_active),"actual baseline source normal and wider vista ON every arm")
	ck(bool(source_receipt.visual_terrain.all_exterior_shared_material) and not source_receipt.visual_terrain.actual_art_receipt.is_empty(),"actual verified geographic exterior source material shared every arm")
	ck(not ExperimentalFeatures.runtime_requested(&"irish_actual_dingle_c_photo_sward_review") and not ExperimentalFeatures.runtime_requested(&"irish_dingle_c_impact_dust_gust_review") and is_instance_valid(world.dingle_c_low_habitat) and not is_instance_valid(world.dingle_c_low_habitat.photo_sward),"actual unrelated photo/gust OFF all arms")
	var graph:=IrishDingleCExteriorHedge.new();source_hedge_rows=graph._plan();graph.free()
	ck(source_hedge_rows.size()==27415,"actual exact QA source projection graph; no renderer insertion")
	hedge_actual=actual_hedge_receipt()
	ck(bool(hedge_actual.get("valid",false)) and bool(hedge_actual.get("active",false))==(arm=="positive"),"actual native source hedge geometry only positive; installed wide, source material, real bounds and zero bodies")
	ck(bool(source_receipt.actual_lighting.fog_only_active) and absf(float(source_receipt.actual_lighting.fog_density)-.00024)<1.e-8,"actual verified common fog-only scene density every arm")
	ck(not source_receipt.physical_faces.is_empty(),"actual physical collider has real concave source faces")
	ck(int(source_receipt.visual_terrain.actual_ring_nodes)==96 and int(source_receipt.visual_terrain.actual_ring_collision_objects)==0,"actual wider source ring all arms, no exterior collider")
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
		var focus:=Vector3(aim.x,profile.surveyed_apron_height(aim)+1.35,aim.y)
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
		var sight:=actual_target_hedge(eye,aim,int(v[5]))
		lookouts[String(v[0])]=sight
		ck(int(sight.source_class)==11 and int(sight.source_oid)==int(v[5]) and bool(sight.source_plan_member) and String(sight.actual_ground_triangle.get("node","")).begins_with("ScenicApron_") and float(sight.actual_ground_error_m)<.02 and sight.terrain_obstruction_to_canopy_focus.is_empty() and float(sight.actual_full_geographic_clearance_m)>=68.,"actual certified visible geographic hedge source and actual rendered apron triangle "+String(v[0]))
		await take("%02d-%s"%[i+1,String(v[0])],true,anchor,focus)
		var latest:Dictionary=rows.back() if not rows.is_empty() else {}
		ck(int(latest.get("actual_hedge_mask",{}).get("actual_source_projection_rows",0))>50 and int(latest.get("actual_hedge_mask",{}).get("mask_white_pixels",0))>500,"actual geographic source projection support "+String(v[0]))
	ck(game.tire.global_position.is_equal_approx(initial_tire) and game.stage_score==0 and game.career_hits.hits.is_empty() and game.state=="READY" and game.tire.freeze,"geographic inspection never changed actual tire or score")
	ck(save_hash()==initial_save,"actual ordinary C career save unchanged")
	finish(initial_save,initial_tire)
