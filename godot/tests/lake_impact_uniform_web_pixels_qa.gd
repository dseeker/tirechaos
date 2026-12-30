extends RefCounted
## QA-only actual Web viewport witness. Production SwissTarns.configure,
## exact surveyed source pond definitions/depth/sky and original lake shader.
## Contact record is a deterministic fixture input, never a gameplay claim.
const SIZE:=Vector2i(320,240)
func sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func image_at(owner:Node,vp:SubViewport,tarns:SwissTarns,label:String)->Dictionary:
	# Two actual frames at fixed camera and fixed authored lake clock.
	for i in 2:
		await owner.get_tree().process_frame
		await RenderingServer.frame_post_draw
	var actual:=vp.get_texture().get_image()
	assert(actual!=null and not actual.is_empty() and actual.get_size()==SIZE)
	if actual.get_format()!=Image.FORMAT_RGBA8:actual.convert(Image.FORMAT_RGBA8)
	var bytes:=actual.get_data()
	assert(bytes.size()==SIZE.x*SIZE.y*4)
	var colors:Dictionary={}
	for y in range(0,SIZE.y,8):
		for x in range(0,SIZE.x,8):
			var p:=actual.get_pixel(x,y)
			colors[p.to_html()]=true
	assert(colors.size()>8)
	var png:=actual.save_png_to_buffer()
	assert(not png.is_empty())
	var row:Dictionary={"label":label,"actual_rgba_sha":sha(bytes),"actual_png_sha":sha(png),"dimensions":[SIZE.x,SIZE.y],"distinct_sample_colors":colors.size(),"source_clock":tarns.clock,"source_impacts":tarns.impacts.size(),"actual_shader":tarns.materials[0].shader.resource_path,"fixture_not_gameplay":true}
	print("LAKE WEB PIXELS ",label," ",Marshalls.raw_to_base64(png))
	return row
func run(owner:Node)->Dictionary:
	assert(OS.has_feature("web") and WebProfile.ipad_full_quality_active() and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	var vp:=SubViewport.new();vp.size=SIZE;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	owner.add_child(vp)
	var scene:=Node3D.new();vp.add_child(scene)
	var terrain:=SwissTerrain.new();scene.add_child(terrain)
	# Exact pond definitions from SwissTerrain.build, without loading the
	# rest of the 10km terrain/collision/settlement. True DEM and depth.
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		terrain.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var tarns:=SwissTarns.new();scene.add_child(tarns);tarns.configure(terrain,true);tarns.set_process(false)
	assert(tarns.materials.size()==4 and tarns.get_child_count()==4)
	for mat in tarns.materials:
		assert(mat.shader.resource_path=="res://shaders/lake_web.gdshader")
		var depth:=mat.get_shader_parameter("bed_depth") as Texture2D
		assert(depth!=null and depth.get_size()==Vector2(48,48))
	var first:Dictionary=terrain.ponds[0];var center:Vector2=first.center;var level:float=first.level
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#20282d");scene.add_child(env)
	var cam:=Camera3D.new();scene.add_child(cam);cam.fov=52.0;cam.near=.1;cam.far=180.0
	cam.position=Vector3(center.x,level+28.0,center.y+22.0);cam.look_at(Vector3(center.x,level,center.y),Vector3.UP);cam.make_current()
	tarns._impact_uniforms.audit=true
	var snapshots:Array=[]
	tarns._process(.25);snapshots.append(await image_at(owner,vp,tarns,"dry"))
	# Real source owner input format; deliberately not an actual tire hit.
	tarns.impacts.append(Vector4(center.x+2.0,center.y-1.0,tarns.clock,.9))
	tarns._process(.35);snapshots.append(await image_at(owner,vp,tarns,"fixture_impact"))
	tarns._process(.20);snapshots.append(await image_at(owner,vp,tarns,"stable_wet"))
	tarns._process(4.01);assert(tarns.impacts.is_empty());snapshots.append(await image_at(owner,vp,tarns,"expired"))
	var seen:Dictionary={}
	for row in snapshots:seen[row.actual_rgba_sha]=true
	assert(seen.size()>=3 and snapshots[1].actual_rgba_sha!=snapshots[2].actual_rgba_sha)
	var audit:=tarns._impact_uniforms.audit_snapshot()
	assert(audit.clock_setters==16 and audit.packed_arrays==(3 if LakeImpactUniformsReview.enabled() else 16) and audit.impact_setters==(24 if LakeImpactUniformsReview.enabled() else 32))
	var result:Dictionary={"actual_web_pixel_rows":snapshots,"actual_pixel_audit":audit,"actual_production_water_materials":4,"actual_source_depth_px":[48,48],"camera_position":[cam.position.x,cam.position.y,cam.position.z],"pond_center":[center.x,center.y],"pond_level":level,"fixture_not_gameplay":true}
	vp.queue_free()
	return result
