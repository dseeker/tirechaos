extends SceneTree
# Actual native first draw on synthetic diagnostic planes only (not gameplay,
# terrain art or renderer hardware qualification). The same real source mask
# and generic scan resources/material are used by the actual exterior pilot.
const Review=preload("res://scripts/dolomite_horizon_optical_cliff_review.gd")
const STOCK=preload("res://shaders/dolomite_geographic_horizon.gdshader")
const CASES:=[
	["01-bright-known-source",Vector2(4096.875,5471.875),Vector2i(655,875),[255,128,173,255]],
	["02-dark-known-unclassified",Vector2(4103.125,5503.125),Vector2i(656,880),[0,128,0,255]],
	["03-transparent-unknown",Vector2(6315.625,6315.625),Vector2i(1010,1010),[0,128,0,0]]]
var out:=""
var arm:=""
var gpu:=-1
var failed:=0
var requested_case:=-1
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func write_json(path:String,row:Dictionary)->bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(row,"  ")+"\n");f.close();return true
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--optical-preflight-out="):out=a.trim_prefix("--optical-preflight-out=")
		elif a.begins_with("--selected-cpu-index="):gpu=a.trim_prefix("--selected-cpu-index=").to_int()
		elif a.begins_with("--optical-preflight-case="):
			var value:=a.trim_prefix("--optical-preflight-case=")
			if value in ["0","1","2"]:requested_case=value.to_int()
	arm="positive" if Review.FLAG in args and Review.NEGATIVE not in args else ("negative" if Review.NEGATIVE in args else "stock")
	var positive:=arm=="positive"
	check(not out.is_empty() and DirAccess.dir_exists_absolute(out) and gpu>=0 and requested_case>=0 and requested_case<CASES.size(),"actual isolated native preflight context, one distinct case per process")
	check(DisplayServer.get_name()=="X11" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan" and RenderingServer.get_rendering_device()!=null and not OS.has_feature("web") and not OS.has_feature("mobile"),"actual native Forward+ rendering device")
	if failed!=0:quit(failed);return
	var mat:=ShaderMaterial.new();mat.shader=STOCK
	var configured:=Review.configure(mat)
	check(bool(configured.get("active",false))==positive and mat.shader.resource_path==(Review.SHADER_PATH if positive else STOCK.resource_path),"actual native default/positive/negative shader binding")
	var maps:=DolomiteGeographicLandcover.images()
	check(maps.size()==2,"actual original geographic landcover textures")
	if failed!=0:quit(failed);return
	mat.set_shader_parameter("landcover_a",maps[0]);mat.set_shader_parameter("landcover_b",maps[1]);mat.set_shader_parameter("has_landcover",true)
	var macro:=load("res://assets/elevation/dolomite_survey_art/schlern_macro.jpg") as Texture2D
	check(macro!=null,"actual existing macro resource")
	if macro!=null:mat.set_shader_parameter("regional_macro",macro);mat.set_shader_parameter("has_regional_macro",true)
	var source_image:=Review.source_image()
	check(source_image!=null,"actual source CPU decode")
	if failed!=0:quit(failed);return
	var texture_readback:=""
	var scan_witness:Dictionary={}
	if positive:
		var texture:Texture2D=mat.get_shader_parameter("optical_cliff_mask")
		check(texture!=null and texture.get_size()==Vector2(1024,1024),"actual bound linear source data texture dimensions")
		if texture==null:quit(failed);return
		var image:=texture.get_image()
		check(image!=null and image.get_format()==Image.FORMAT_RGBA8 and image.has_mipmaps() and image.get_size()==Vector2i(1024,1024),"actual bound texture readback RGBA8+mips")
		if image==null:quit(failed);return
		texture_readback=Review.digest(image.get_data().slice(0,Review.MASK_RAW_BYTES))
		check(texture_readback==Review.MASK_RAW_SHA,"actual native bound texture base-mip readback exact")
		for k in Review.SCAN:
			var t:Texture2D=mat.get_shader_parameter(k)
			check(t!=null and t.resource_path==Review.SCAN[k][0] and t.get_size()==Vector2(2048,2048),"actual licensed bound map "+k)
			if t!=null:scan_witness[k]={"path":t.resource_path,"size":[t.get_width(),t.get_height()]}
	if failed!=0:quit(failed);return
	var scene:=Node3D.new();scene.name="SyntheticFirstDrawOnly";root.add_child(scene)
	var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("#343940");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#b7c1ce");e.ambient_light_energy=.55;e.tonemap_mode=Environment.TONE_MAPPER_AGX
	var en:=WorldEnvironment.new();en.environment=e;scene.add_child(en)
	var s:=DirectionalLight3D.new();s.rotation_degrees=Vector3(-50,-30,0);s.light_intensity_lux=82500.0;s.light_energy=1.0;scene.add_child(s)
	var c:=Camera3D.new();scene.add_child(c);c.make_current();c.near=.1;c.far=100
	var optical:=CameraAttributesPhysical.new();optical.exposure_aperture=8.0;optical.exposure_shutter_speed=400;optical.exposure_sensitivity=100;optical.frustum_focal_length=35;optical.frustum_focus_distance=10;optical.frustum_near=.1;optical.frustum_far=100;c.attributes=optical
	var mesh:=PlaneMesh.new();mesh.size=Vector2(4,4)
	var m:=MeshInstance3D.new();m.mesh=mesh;m.material_override=mat;scene.add_child(m)
	var rows:Array=[]
	for q in [CASES[requested_case]]:
		var label:String=q[0];var p:Vector2=q[1];var pixel:Vector2i=q[2]
		var col:=source_image.get_pixel(pixel.x,pixel.y);var actual:Array=[roundi(col.r*255),roundi(col.g*255),roundi(col.b*255),roundi(col.a*255)]
		check(actual==q[3],"actual source class control "+label)
		var corner_rows:Array=[]
		for delta in [Vector2(-2,-2),Vector2(-2,2),Vector2(2,-2),Vector2(2,2)]:
			var corner:Vector2=p+delta
			var cor_pixel:=Vector2i(floori(corner.x/6.25),floori(corner.y/6.25))
			check(cor_pixel==pixel,"whole actual 4m plane corner within identical source pixel "+label)
			corner_rows.append([corner.x,corner.y,cor_pixel.x,cor_pixel.y])
		m.global_position=Vector3(p.x,0,p.y);c.global_position=m.global_position+Vector3(0,9,3);c.look_at(m.global_position,Vector3.UP)
		for i in 12:await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		check(shot!=null and shot.get_size()==Vector2i(320,180),"actual native scratch first draw "+label)
		if shot==null:break
		var path:=out.path_join(label+".png")
		check(shot.save_png(path)==OK,"actual native scratch PNG "+label)
		rows.append({"name":label,"source_pixel":[pixel.x,pixel.y],"source_rgba":actual,"actual_plane_corners":corner_rows,"world_xz":[p.x,p.y],"sha256":FileAccess.get_sha256(path),"framebuffer":[shot.get_width(),shot.get_height()]})
	check(rows.size()==1,"one actual fresh scratch shader draw in this process")
	var report={"arm":arm,"actual_native_scratch_only":true,"actual_adapter":RenderingServer.get_video_adapter_name(),"requested_cpu_index":gpu,"actual_renderer":RenderingServer.get_current_rendering_method(),"actual_driver":RenderingServer.get_current_rendering_driver_name(),"shader":mat.shader.resource_path,"actual_texture_base_mip_sha":texture_readback,"actual_scan_bindings":scan_witness,"rows":rows,"actual_fresh_single_case":requested_case,"failures":failed,"art_acceptance":false}
	check(write_json(out.path_join("report.json"),report),"preflight raw report")
	print("DOLOMITE_OPTICAL_CLIFF_NATIVE_FIRST_DRAW "+JSON.stringify({"arm":arm,"failures":failed,"actual_texture_base_mip_sha":texture_readback}))
	quit(failed)
