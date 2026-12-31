extends SceneTree
# Actual ordinary Ireland and exact same scene/camera controls.
# No source world, tire transform, collider or score writes.
var game:Node3D
var world:MountainWorld
var checks:=0
var failures:=0
var output:=""
var arm:=""
var native:=false
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func atlas_block(img:Image,origin:Vector2i,size:Vector2i)->String:
	return digest(img.get_region(Rect2i(origin-Vector2i.ONE,size+Vector2i(2,2))).get_data())
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float)->Dictionary:
	RenderingServer.render_loop_enabled=false
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+.4,q.y));cam.fov=65.
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var geo:=world.regional_upland_landscape
	geo.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(geo.ground_ecology):geo.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(geo.living_meadow):geo.living_meadow._sync(p,true)
	for j in 3:await process_frame
	RenderingServer.render_loop_enabled=true
	for j in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","eye":[cam.global_position.x,cam.global_position.y,cam.global_position.z]}
func band(art:RegionalLandcoverArt,source:RefCounted,pixel_origin:Vector2i,min_pos:Vector2,extent:Vector2,size:Vector2i)->Dictionary:
	var img:=art.opening_atlas
	var step:=extent/Vector2(size-Vector2i.ONE)
	var protected:=0;var submerged:=0;var dry_dirt:=0;var covered:=0;var no_field:=0;var errors:=0;var max_delta:=0.
	var winners:=Vector3i.ZERO
	var min_alpha:=1.;var max_alpha:=0.
	for j in size.y:
		for i in size.x:
			var p:=min_pos+Vector2(i,j)*step
			var rgba:=img.get_pixelv(pixel_origin+Vector2i(i,j))
			var actual:=Vector3(rgba.r,rgba.g,rgba.b)
			var wet:=world.in_lake(p.x,p.y)
			var dirt:bool=world.surface_kind(p.x,p.y)!="GRASS"
			if wet or dirt:
				protected+=1
				if wet:submerged+=1
				else:dry_dirt+=1
				if rgba!=Color(0,0,0,0):errors+=1
				continue
			var expected:Vector3=source.call("sample_field_type",p)
			var shared:Vector3=art.field_material_plan.call("sample_field_type",p)
			if expected!=shared:errors+=1
			var b:float=expected.x+expected.y+expected.z
			if b<.01:
				no_field+=1
				if rgba!=Color(0,0,0,0):errors+=1
				continue
			expected/=b
			var diff:=actual.distance_to(expected);max_delta=maxf(max_delta,diff)
			if diff>.007 or absf(actual.x+actual.y+actual.z-1.)>.009 or rgba.a<.0 or rgba.a>1.:errors+=1
			min_alpha=minf(min_alpha,rgba.a);max_alpha=maxf(max_alpha,rgba.a)
			var winner:=0 if expected.x>=expected.y and expected.x>=expected.z else (1 if expected.y>=expected.z else 2)
			winners[winner]+=1;covered+=1
	# Match all one-pixel padded borders to the actual edge source.
	for x in size.x:
		if img.get_pixelv(pixel_origin+Vector2i(x,-1))!=img.get_pixelv(pixel_origin+Vector2i(x,0)):errors+=1
		if img.get_pixelv(pixel_origin+Vector2i(x,size.y))!=img.get_pixelv(pixel_origin+Vector2i(x,size.y-1)):errors+=1
	for y in range(-1,size.y+1):
		if img.get_pixelv(pixel_origin+Vector2i(-1,y))!=img.get_pixelv(pixel_origin+Vector2i(0,y)):errors+=1
		if img.get_pixelv(pixel_origin+Vector2i(size.x,y))!=img.get_pixelv(pixel_origin+Vector2i(size.x-1,y)):errors+=1
	return {"size":[size.x,size.y],"protected":protected,"submerged":submerged,"dirt":dry_dirt,"covered":covered,"no_field":no_field,"types":[winners.x,winners.y,winners.z],"max_source_quantization_delta":max_delta,"moisture":[min_alpha,max_alpha],"errors":errors,"sha":atlas_block(img,pixel_origin,size)}
func run()->void:
	output=arg("--capture-dir");arm=arg("--field-distance-arm")
	if output.is_empty() or arm not in ["reference","stock","positive","negative"]:quit(2);return
	native=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(output)
	if native:RenderingServer.render_loop_enabled=false
	var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world
	ck(game.state=="READY" and game.next_gen_career and game.biome==0 and game.stage_score==0 and game.career_hits.hits.is_empty() and game.tire.freeze,"actual ordinary Ireland READY and zero ledger")
	var before:Vector3=game.tire.global_position
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	ck(art!=null and art.opening_atlas!=null and art.distance_damping_active and art.wetbed_active,"actual same existing habitat/distance/physical wetbed in every arm")
	if art==null or mat==null:quit(2);return
	var on:=arm!="reference"
	var mapped:=true
	var distance_on:=arm=="positive"
	ck(art.field_material_active==on and ExperimentalFeatures.runtime_requested(&"irish_field_material_review")==on,"actual field material default/explicit negative/valid independent OR")
	ck(art.field_distance_active==distance_on and ExperimentalFeatures.runtime_requested(&"irish_field_material_distance_review")==distance_on,"actual independent source field distance latch; reference and negative unchanged")
	ck(art.field_material_source==("mapped_wicklow_actual" if mapped else "authored_shared_patchwork") if on else art.field_material_source.is_empty(),"actual chosen source type")
	var shaderbase:="res://shaders/irish_field_wetbed" if on else "res://shaders/irish_meadow_wetbed"
	ck(mat.shader.resource_path==shaderbase+("_web" if WebProfile.compatibility() else "")+".gdshader","actual material shader resource")
	if on:ck(bool(mat.get_shader_parameter("irish_field_distance_review"))==distance_on,"actual material distance uniform")
	var img:=art.opening_atlas
	var base_size:=art.image.get_size()
	var shared_blocks:={"base":atlas_block(img,Vector2i.ONE,base_size),"broad":atlas_block(img,art.meadow_origin,art.meadow_size),"near":atlas_block(img,art.opening_origin,RegionalLandcoverArt.OPENING_SIZE),"mosaic_broad":atlas_block(img,art.mosaic_meadow_origin,art.meadow_size),"mosaic_near":atlas_block(img,art.mosaic_opening_origin,RegionalLandcoverArt.OPENING_SIZE)}
	var actual_source:RefCounted=world.regional_upland_landscape.living_meadow.mosaic.broad.field_patchwork
	var bands:Dictionary={}
	if on:
		ck(actual_source!=null and mat.get_shader_parameter("irish_field_meadow_origin")==Vector2(art.field_material_meadow_origin) and mat.get_shader_parameter("irish_field_opening_origin")==Vector2(art.field_material_opening_origin),"actual ecological source and actual atlas shader binding")
		if actual_source==null:quit(2);return
		bands["broad"]=band(art,actual_source,art.field_material_meadow_origin,art.meadow_min,art.meadow_span,art.meadow_size)
		bands["near"]=band(art,actual_source,art.field_material_opening_origin,RegionalLandcoverArt.OPENING_MIN,RegionalLandcoverArt.OPENING_SPAN,RegionalLandcoverArt.OPENING_SIZE)
		for key in bands:
			var b:Dictionary=bands[key]
			ck(b.errors==0 and b.covered>0 and b.protected>0 and b.submerged>0 and b.dirt>0 and b.moisture[1]>b.moisture[0],"every real "+str(key)+" atlas post: shared source, quantization, physical wet/dirt zero, border padding and moisture")
		ck(bands.broad.types[0]+bands.broad.types[1]+bands.broad.types[2]==bands.broad.covered and bands.broad.types.count(0)<2,"actual broad field source multiple distinct turf classes")
	var textures:Dictionary={}
	for k in ["color_0","color_1","wetbed_color","wetbed_normal","wetbed_orm"]:
		var tex:=mat.get_shader_parameter(k) as Texture2D
		ck(tex!=null,"same actual source texture "+k)
		if tex!=null:textures[k]=[tex.resource_path,tex.get_width(),tex.get_height()]
	var frames:Array=[]
	if native:
		RenderingServer.render_loop_enabled=true
		await process_frame;await RenderingServer.frame_post_draw
		var ready:=root.get_texture().get_image();ck(ready!=null and ready.save_png(output+"/00-actual-ready.png")==OK,"actual native READY")
		RenderingServer.render_loop_enabled=false;game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		for site in [["01-opening-near",Vector2(10.,-9.),Vector2(14.,-12.),1.8],["02-opening-field",Vector2(15.,35.),Vector2(270.,-20.),30.],["03-mid-field",Vector2(290.,-120.),Vector2(415.,-150.),14.],["04-far-horizon",Vector2(360.,190.),Vector2(850.,-130.),110.],["05-lower-pasture",Vector2(650.,120.),Vector2(800.,60.),22.],["06-pond-bank",Vector2(130.,-58.),Vector2(136.,-48.),2.2]]:
			frames.append(await _view(cam,site[0],site[1],site[2],site[3]))
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"inspection only actual tire/score/ledger unchanged")
	var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	ck(save_before==save_after,"actual career file unchanged")
	var report={"arm":arm,"field_material_active":art.field_material_active,"field_distance_active":art.field_distance_active,"field_material_source":art.field_material_source,"source_bands":bands,"actual_stats":art.field_material_stats,"existing_blocks":shared_blocks,"shader":mat.shader.resource_path,"textures":textures,"geometry":[world.regional_stream.irish_visual_spacings.size(),world.lake_materials.size()],"frames":frames,"checks":checks,"failures":failures}
	var out:=FileAccess.open(output+"/receipt.json",FileAccess.WRITE);out.store_string(JSON.stringify(report));out.close();print("IRISH FIELD DISTANCE QA "+JSON.stringify(report))
	game.trace.close();quit(1 if failures>0 else 0)
