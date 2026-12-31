extends SceneTree
# Real held ordinary Ireland READY scene and identical inspection poses. No
# tire pose/velocity, scoring, terrain, collision, player/save manipulation.
var count:=0
var failures:=0
var out:=""
var arm:="stock"
var source_sha:=""
var g:Node3D
var views:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	count+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func field_checks(art:RegionalLandcoverArt,world:MountainWorld,origin:Vector2,extent:Vector2,size:Vector2i,texture_origin:Vector2i)->Dictionary:
	var grass:=0;var dirt:=0;var invalid:=0;var bad_grass:=0;var sum_dirt:=0.0
	for j in size.y:
		for i in size.x:
			var p:=origin+extent*Vector2(float(i)/(size.x-1),float(j)/(size.y-1))
			var c:=art.opening_atlas.get_pixelv(texture_origin+Vector2i(i,j))
			if absf(c.r+c.g+c.b+c.a-1.0)>.009 or minf(c.r,c.g)<=0.0:invalid+=1
			var kind:=world.surface_kind(p.x,p.y)
			if kind=="GRASS" and not world.in_lake(p.x,p.y):
				grass+=1
				if c.b+c.a>.001:bad_grass+=1
			elif kind=="DIRT":
				dirt+=1;sum_dirt+=c.b+c.a
	check(invalid==0 and bad_grass==0 and grass>0 and dirt>0 and sum_dirt/float(dirt)>.01,"all actual encoded field posts normalized, real DIRT and pure GRASS "+str(size))
	return {"size":[size.x,size.y],"grass":grass,"dirt":dirt,"bad_grass":bad_grass,"invalid":invalid,"dirt_mean_earth":sum_dirt/maxi(1,dirt)}
func snap(label:String,cam:Camera3D)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var file:=label+".png"
	check(im.get_size()==Vector2i(1280,720) and im.save_png(out.path_join(file))==OK,"actual native "+label+" full-size PNG")
	views.append({"file":file,"eye":vec(cam.global_position),"forward":vec(-cam.global_basis.z),"fov":cam.fov,"size":[im.get_width(),im.get_height()]})
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--material-arm="):arm=a.trim_prefix("--material-arm=")
		if a.begins_with("--source-sha="):source_sha=a.trim_prefix("--source-sha=")
	if out.is_empty() or arm not in ["stock","positive","negative"]:quit(2);return
	var native:=DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(out)
	if native:RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 12:await physics_frame
	var world:=g.world as MountainWorld
	check(is_instance_valid(world) and g.state=="READY" and world.biome==0 and world.regional_profile is IrishRegionalTerrain and not world.regional_profile is IrishMappedTerrain,"actual untouched real Ireland career READY")
	if not is_instance_valid(world):quit(2);return
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var mat:=world.ground_material as ShaderMaterial
	check(art!=null and mat!=null and mat.shader.resource_path.contains("regional_landcover"),"actual bound regional source shader")
	if art==null or mat==null:quit(2);return
	var positive:=arm=="positive"
	check((art.opening_atlas!=null)==positive and ExperimentalFeatures.runtime_requested(&"irish_opening_habitat_review")==positive and ExperimentalFeatures.runtime_requested(&"irish_meadow_daylight_review")==positive,"actual opt-in and explicit negative precedence")
	var image:ImageTexture=mat.get_shader_parameter("landcover_weights")
	check(image!=null and image.get_image().get_data()==(art.opening_atlas.get_data() if positive else art.image.get_data()),"actual exact weight image bound")
	var fields:Array[Dictionary]=[]
	if positive:
		check(art.meadow_size==Vector2i(181,121) and art.opening_atlas.get_region(Rect2i(Vector2i.ONE,art.image.get_size())).get_data()==art.image.get_data(),"whole playable 8m field and original apron bytes")
		fields.append(field_checks(art,world,art.meadow_min,art.meadow_span,art.meadow_size,art.meadow_origin))
		fields.append(field_checks(art,world,art.OPENING_MIN,art.OPENING_SPAN,art.OPENING_SIZE,art.opening_origin))
	var source:Texture2D=mat.get_shader_parameter("color_1")
	check(source!=null and (source.resource_path.contains("irish_meadow_material")==positive),"actual material source resource identity")
	if positive:
		check(source.get_size()==Vector2(2048,2048) and source.get_image().has_mipmaps(),"actual source 2K with mips")
		for param in ["normal_1","orm_1"]:
			var tex:Texture2D=mat.get_shader_parameter(param)
			check(tex!=null and tex.get_size()==Vector2(2048,2048) and tex.get_image().has_mipmaps(),"actual native PBR 2K mips "+param)
	var geo:Array=[]
	for j in 17:
		for i in 25:
			var p:Vector2=art.profile.minimum+(art.profile.maximum-art.profile.minimum)*Vector2(float(i)/24,float(j)/16)
			geo.append([p.x,p.y,art.profile.height(p.x,p.y),art.profile.collision_height(p.x,p.y),world.surface_kind(p.x,p.y)])
	var ids:Array=[]
	for child in world.targets.get_children():
		if child is Node3D:ids.append([String(child.name),vec(child.global_position)])
	check(not geo.is_empty() and not ids.is_empty() and g.stage_score==0 and g.career_hits.hits.is_empty() and g.tire.freeze,"real geometry/target witness, no launch or scoring")
	var sun:DirectionalLight3D
	for child in world.get_children():
		if child is DirectionalLight3D:sun=child;break
	check(sun!=null and absf(world.env.fog_density-(.00027 if positive else .00062))<.00006,"actual source native fog profile")
	if native:
		var ready:=g.camera as Camera3D
		await snap("ready",ready)
		g.set_process(false);g.set_physics_process(false)
		for child in g.get_children():
			if child is CanvasLayer:child.hide()
		var cam:=Camera3D.new();g.add_child(cam);cam.current=true
		cam.fov=60;cam.near=.15;cam.far=8000.0
		var sites:Array[Vector2]=[Vector2(35,-25),Vector2(337,-87),Vector2(740,165)]
		for k in sites.size():
			var q:Vector2=sites[k];var p:=Vector3(q.x,art.profile.height(q.x,q.y),q.y)
			world.sync_region(p,Vector3.ZERO)
			var look:=q+Vector2(80,30 if k==1 else -18)
			cam.global_position=p+Vector3(-11,6 if k==0 else (18 if k==1 else 28),-7)
			cam.look_at(Vector3(look.x,art.profile.height(look.x,look.y)+3,look.y))
			await snap("site"+str(k),cam)
	var receipt:Dictionary={"source":source_sha,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"checks":count,"failures":failures,"apron_sha256":sha(art.image.get_data()),"atlas_sha256":sha(art.opening_atlas.get_data()) if positive else "absent","fields":fields,"geometry":geo,"targets":ids,"source_resource":source.resource_path if source!=null else "missing","fog_density":world.env.fog_density,"sun_basis":vec(sun.global_basis.z) if sun!=null else [],"sun_lux":sun.light_intensity_lux if sun!=null else 0.0,"sun_temperature":sun.light_temperature if sun!=null else 0.0,"views":views}
	var file:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE);file.store_string(JSON.stringify(receipt));file.close()
	print("IRISH MEADOW MATERIAL QA ",count-failures,"/",count," native=",native)
	quit(1 if failures>0 else 0)
