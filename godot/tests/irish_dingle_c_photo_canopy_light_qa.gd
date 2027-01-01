extends SceneTree
## Native-only isolated optical diagnostic: exact source textures/geometry and
## existing shader uniforms, fixed source-to-light incidence. No game world,
## no runtime light/color change, no solver/physics/GPU-performance claim.
var errs:Array[String]=[]
var checks:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:errs.append(label);push_error(label)
func digest(raw:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw);return h.finish().hex_encode()
func vec(p:Vector3)->Array:return [p.x,p.y,p.z]
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func source_slice(row:Dictionary,first:int,n:int,index_first:int,index_n:int)->Dictionary:
	var mesh:=row.mesh as ArrayMesh
	var src:Array=mesh.surface_get_arrays(0);var result:=[];result.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV]:
		result[k]=src[k].slice(first,first+n)
	if src[Mesh.ARRAY_COLOR]!=null:result[Mesh.ARRAY_COLOR]=src[Mesh.ARRAY_COLOR].slice(first,first+n)
	result[Mesh.ARRAY_TANGENT]=src[Mesh.ARRAY_TANGENT].slice(first*4,(first+n)*4)
	var ii:=PackedInt32Array();var actual_indices:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	for j in range(index_first,index_first+index_n):
		var k:=actual_indices[j]-first
		if k<0 or k>=n:return {}
		ii.append(k)
	result[Mesh.ARRAY_INDEX]=ii
	var out:=ArrayMesh.new();out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result)
	var center:=Vector3.ZERO;var normal:=Vector3.ZERO
	for p:Vector3 in result[Mesh.ARRAY_VERTEX]:center+=p
	for q:Vector3 in result[Mesh.ARRAY_NORMAL]:normal+=q
	center/=float(n);normal=normal.normalized()
	return {"mesh":out,"center":center,"normal":normal,"source_vertex_count":n,"source_index_count":index_n,"source_vertex_sha":digest(result[Mesh.ARRAY_VERTEX].to_byte_array()),"source_uv_sha":digest(result[Mesh.ARRAY_TEX_UV].to_byte_array()),"source_normal_sha":digest(result[Mesh.ARRAY_NORMAL].to_byte_array()),"source_tangent_sha":digest(result[Mesh.ARRAY_TANGENT].to_byte_array()),"source_index_sha":digest(ii.to_byte_array())}
func binding(m:ShaderMaterial)->Dictionary:
	var result:Dictionary={"shader":m.shader.resource_path}
	for k in ["leaf_color","leaf_normal","canopy_color","canopy_normal"]:
		var t:=m.get_shader_parameter(k) as Texture2D
		if t==null:continue
		var im:=t.get_image()
		if im==null or im.is_empty():continue
		if im.is_compressed() and im.decompress()!=OK:continue
		result[k]={"path":t.resource_path,"decoded_sha":digest(im.get_data()),"mips":im.get_mipmap_count()}
	for k in ["has_normal","source_tint","source_roughness","height_m","wind_clock","bend_response","lod_near","lod_far","begin_near","begin_far","supported"]:result[k]=str(m.get_shader_parameter(k))
	return result
func read_raster(im:Image)->Dictionary:
	var total:=0;var luma:Array[float]=[];var rgb:=Vector3.ZERO
	for z in im.get_height():
		for x in im.get_width():
			var c:=im.get_pixel(x,z)
			if c.a<.90:continue
			total+=1;rgb+=Vector3(c.r,c.g,c.b);luma.append(.2126*c.r+.7152*c.g+.0722*c.b)
	luma.sort()
	if total==0:return {"opaque":0}
	return {"opaque":total,"mean_rgb":vec(rgb/float(total)),"luma_p10_50_90":[luma[int((total-1)*.1)],luma[int((total-1)*.5)],luma[int((total-1)*.9)]],"readback_sha":digest(im.get_data())}
func depth_raster(im:Image,color:Image)->Dictionary:
	var values:Array[float]=[];var pixels:=PackedByteArray()
	for z in color.get_height():
		for x in color.get_width():
			if color.get_pixel(x,z).a<.90:continue
			var q:=im.get_pixel(x,z);values.append(q.r);pixels.append(int(roundf(q.r*255.)))
	values.sort()
	if values.is_empty():return {"masked_pixels":0}
	return {"masked_pixels":values.size(),"normalized_depth_proxy_p10_50_90":[values[int((values.size()-1)*.1)],values[int((values.size()-1)*.5)],values[int((values.size()-1)*.9)]],"masked_depth_proxy_sha":digest(pixels),"actual_depth_raster_sha":digest(im.get_data())}
func capture(vp:SubViewport)->Image:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	return vp.get_texture().get_image()
func run()->void:
	if DisplayServer.get_name()=="headless":ck(false,"actual native X11 driver required; cannot qualify dummy source") ;quit(1);return
	var raw:=arg("--raw-dir=")
	if raw.is_empty():ck(false,"native raw output directory required");quit(1);return
	DirAccess.make_dir_recursive_absolute(raw)
	var source:=IrishDingleCPhotoSward.new();root.add_child(source)
	ck(source._init_catalog() and source.hybrid_active,"exact actual original+hybrid imported source bindings")
	if not source.hybrid_active:quit(1);return
	var original:=IrishDingleCPhotoSward.new();root.add_child(original)
	# The exact original retained source arrays provide the original blade
	# geometry without a second ArrayMesh quantization in the product catalog.
	var base:=original._patch_mesh(0,0,80,.5)
	var selected:int=source.catalog[0].hybrid_original_blade_indices[0]
	var blade:=source_slice(base,selected*10,10,selected*24,24)
	var hybrid_blade:=source_slice(source.catalog[0],0,10,0,24)
	var c:Dictionary=source.catalog[0].hybrid_card_rows[0]
	var card:=source_slice(source.catalog[0],int(c.vertex_start),int(c.vertex_count),int(c.index_start),int(c.index_count))
	ck(not blade.is_empty() and not hybrid_blade.is_empty() and not card.is_empty() and blade.source_vertex_sha==hybrid_blade.source_vertex_sha and blade.source_normal_sha==hybrid_blade.source_normal_sha and blade.source_uv_sha==hybrid_blade.source_uv_sha,"actual exact original selected blade and derived metric photo card extracted")
	if blade.is_empty() or hybrid_blade.is_empty() or card.is_empty():quit(1);return
	# QA-only source slice repack is measured and labeled; runtime mesh and
	# actual product material are not altered. For blade use exact existing
	# source shader, copied common source parameter bindings only.
	var original_mat:=ShaderMaterial.new();original_mat.shader=preload("res://shaders/irish_dingle_c_photo_sward.gdshader")
	for key in ["leaf_color","leaf_normal","has_normal","source_tint","source_roughness","height_m","wind_clock","bend_response","lod_near","lod_far","begin_near","begin_far","tire_center","tread_axis","tread_half_width","tread_half_length","supported","tread_history","tread_directions","tread_bounds"]:
		var value:Variant=source.materials[0].get_shader_parameter(key)
		if value!=null:original_mat.set_shader_parameter(key,value)
	var vp:=SubViewport.new();vp.size=Vector2i(640,480);vp.own_world_3d=true;vp.transparent_bg=true;vp.use_taa=false;vp.msaa_3d=Viewport.MSAA_DISABLED;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
	var visual:=Node3D.new();vp.add_child(visual)
	var env_node:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(0,0,0,0);env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=.18;env.tonemap_mode=Environment.TONE_MAPPER_LINEAR;env_node.environment=env;visual.add_child(env_node)
	var sun:=DirectionalLight3D.new();sun.light_color=Color.WHITE;sun.light_energy=1.;sun.light_intensity_lux=76000.;sun.shadow_enabled=false;visual.add_child(sun)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=.18;cam.near=.01;cam.far=3.;visual.add_child(cam);cam.current=true
	var camera_attributes:=CameraAttributesPractical.new();camera_attributes.exposure_multiplier=1.;camera_attributes.exposure_sensitivity=100.;cam.attributes=camera_attributes
	var mesh:=MeshInstance3D.new();visual.add_child(mesh)
	# QA-only screen depth readback. This samples the actual native opaque
	# depth attachment in a separate pass, not CPU geometry/depth estimation.
	# Output is a normalized depth intensity (.40..60m), not metric precision.
	var depth_quad:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(2,2);depth_quad.mesh=quad;depth_quad.extra_cull_margin=10.;cam.add_child(depth_quad);depth_quad.position=Vector3(0,0,-.15);depth_quad.visible=false
	var depth_shader:=Shader.new();depth_shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D camera_depth : hint_depth_texture, filter_nearest, repeat_disable;
void vertex(){ POSITION=vec4(VERTEX.xy,0.0,1.0); }
void fragment(){ float d=texture(camera_depth,SCREEN_UV).r;vec4 v=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,d,1.0);v.xyz/=v.w;ALBEDO=vec3(clamp((-v.z-.40)/.20,0.0,1.0));ALPHA=1.0; }
"""
	var depth_material:=ShaderMaterial.new();depth_material.shader=depth_shader;depth_material.render_priority=127;depth_quad.material_override=depth_material
	var rows:Array[Dictionary]=[]
	for pair in [["individual_original",blade,original_mat],["metric_hybrid_card",card,source.materials[0]],["individual_in_hybrid_material",hybrid_blade,source.materials[0]]]:
		var label:String=pair[0];var piece:Dictionary=pair[1];var mat:ShaderMaterial=pair[2];mesh.mesh=piece.mesh;mesh.material_override=mat
		var center:Vector3=piece.center;var n:Vector3=piece.normal
		ck(n.length()>.99 and absf(n.dot(Vector3.UP))<.8,"actual source optical plane normal "+label)
		var tangent:=Vector3.UP.cross(n).normalized()
		for side in [-1.,1.]:
			var face:Vector3=n*float(side);cam.position=center+face*.5;cam.look_at(center,Vector3.UP)
			for relation in [-1.,1.]:
				for angle in [30.,60.,80.]:
					var light_direction:Vector3=(face*float(relation)*cos(deg_to_rad(float(angle)))+tangent*sin(deg_to_rad(float(angle)))).normalized()
					sun.position=center+light_direction;sun.look_at(center,Vector3.UP)
					var im:=await capture(vp);var stats:=read_raster(im)
					depth_quad.visible=true;var depth:=await capture(vp);depth_quad.visible=false;var depth_stats:=depth_raster(depth,im)
					var stem:="%s-side%d-light%d-inc%d"%[label,int(side),int(relation),int(angle)]
					ck(im.get_size()==Vector2i(640,480) and int(stats.get("opaque",0))>50 and int(stats.get("opaque",0))<640*480*.45,"actual isolated native opaque source raster "+stem)
					ck(im.save_png(raw.path_join(stem+".png"))==OK,"actual original raster stored "+stem)
					ck(depth.get_size()==im.get_size() and int(depth_stats.get("masked_pixels",0))==int(stats.get("opaque",-1)) and depth.save_png(raw.path_join(stem+".depth.png"))==OK,"actual native depth attachment sampled and stored "+stem)
					rows.append({"label":label,"side":side,"camera_relative_light_side":relation,"incidence_deg":angle,"actual_normal":vec(n),"actual_camera_pos":vec(cam.global_position),"actual_light_direction":vec(-sun.global_basis.z),"source_light_cos_incidence":face.dot(light_direction),"stats":stats,"actual_depth_attachment_proxy":depth_stats})
	var report:={"checks":checks,"errors":errs,"actual_native_display":DisplayServer.get_name(),"isolated_optical_taa":vp.use_taa,"isolated_optical_msaa":vp.msaa_3d,"physical_light_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false),"actual_light_lux":sun.light_intensity_lux,"actual_light_energy":sun.light_energy,"actual_ambient_energy":env.ambient_light_energy,"actual_camera_exposure":camera_attributes.exposure_multiplier,"actual_bindings":{"original":binding(original_mat),"hybrid":binding(source.materials[0])},"actual_source_blade":{"normal":vec(blade.normal),"vertex_count":blade.source_vertex_count,"uv_sha":blade.source_uv_sha,"normal_sha":blade.source_normal_sha,"tangent_sha":blade.source_tangent_sha},"actual_source_card":{"normal":vec(card.normal),"vertex_count":card.source_vertex_count,"uv_sha":card.source_uv_sha,"normal_sha":card.source_normal_sha,"tangent_sha":card.source_tangent_sha},"rows":rows,"depth_scope":"native screen depth attachment sampled by QA-only fullscreen shader; grayscale normalized intensity .40..60m, not a metric depth claim; exact mask/hash to compare invariant geometry across illumination", "scope":"isolated actual optical incidence diagnostic; QA-only extracted source transforms, existing material color and response, no game or solver, no hardware performance or photoreal claim"}
	var file:=FileAccess.open(raw.path_join("report.json"),FileAccess.WRITE);file.store_string(JSON.stringify(report,"  "));file.close();print(JSON.stringify(report));quit(0 if errs.is_empty() else 1)
