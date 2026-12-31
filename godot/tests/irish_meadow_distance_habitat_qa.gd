extends SceneTree
# Real held READY scene + actual source atlas and fixed inspection camera
# comparison. No tire reposition/velocity, scoring, terrain or save edits.
var checks:=0
var failures:=0
var arm:="stock"
var out:=""
var source_sha:=""
var g:Node3D
var views:Array[Dictionary]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func field_sample(art:RegionalLandcoverArt,q:Vector2,o:Vector2,e:Vector2,size:Vector2i,texel:Vector2i)->Color:
	var uv:=((q-o)/e).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(size-Vector2i.ONE)
	var a:=Vector2i(uv.floor());var b:=(a+Vector2i.ONE).min(size-Vector2i.ONE);var t:=uv-Vector2(a)
	var x:=art.opening_atlas.get_pixelv(texel+a).lerp(art.opening_atlas.get_pixelv(texel+Vector2i(b.x,a.y)),t.x)
	var y:=art.opening_atlas.get_pixelv(texel+Vector2i(a.x,b.y)).lerp(art.opening_atlas.get_pixelv(texel+b),t.x)
	return x.lerp(y,t.y)
func sample_mosaic(art:RegionalLandcoverArt,q:Vector2)->Color:
	var broad:=field_sample(art,q,art.meadow_min,art.meadow_span,art.meadow_size,art.mosaic_meadow_origin)
	var near_mix:=smoothstep(-20.,-12.,q.x)*(1.-smoothstep(135.,200.,q.x))*(1.-smoothstep(95.,140.,absf(q.y)))
	if near_mix>0.:broad=broad.lerp(field_sample(art,q,art.OPENING_MIN,art.OPENING_SPAN,art.OPENING_SIZE,art.mosaic_opening_origin),near_mix)
	return broad
func wet_report(art:RegionalLandcoverArt,p:IrishRegionalTerrain)->Array:
	var points:Array[Array]=[[],[],[],[]]
	for i in p.meadow_pond_sites.size():
		var pond:Dictionary=p.meadow_pond_sites[i]
		var center:Vector2=pond.center;var r:Vector2=pond.radii
		for x in range(floori(center.x-r.x-2),ceili(center.x+r.x+2)+1):
			for z in range(floori(center.y-r.y-2),ceili(center.y+r.y+2)+1):
				if p.meadow_water_site_at(x,z)==i:points[i].append(Vector2(x,z))
	for x in range(120,793,2):
		var center:=IrishRegionalTerrain.MEADOWS.river_center(x)
		for off in range(-9,10):
			var z:=center+off*.5
			if p.meadow_water_site_at(x,z)==3:points[3].append(Vector2(x,z))
	var rows:Array=[]
	for i in points.size():
		var low:=1.;var whole:=0
		for q:Vector2 in points[i]:
			var m:=sample_mosaic(art,q)
			low=minf(low,m.b)
			if m.b>=.9999:whole+=1
		rows.append({"site":i,"count":points[i].size(),"fully_protected":whole,"minimum":low})
		check(points[i].size()>0 and whole==points[i].size(),"all actual source wet positions retained by auxiliary mask "+str(i))
	return rows
func policy(w:Color,m:Color,d:float)->Color:
	# Independent CPU check of the actual shader formula on actual atlas
	# texels; raster proof is a separate native comparison below.
	var blend:=smoothstep(18.,115.,d)*(1.-m.b)*(1.-lerpf(.16,.42,m.r))
	var removed:=(w.b+w.a)*blend;var gs:=w.r+w.g
	var mix:=Vector2(w.r,w.g)/gs if gs>.0001 else Vector2(.5,.5)
	return Color(w.r+mix.x*removed,w.g+mix.y*removed,w.b*(1.-blend),w.a*(1.-blend))
func source_policy(art:RegionalLandcoverArt)->Dictionary:
	var bad:=0;var dirt_count:=0;var dirt_before:=0.;var dirt_after:=0.;var wet_posts:=0
	var fields:Array=[ [art.meadow_size,art.meadow_origin,art.mosaic_meadow_origin],[art.OPENING_SIZE,art.opening_origin,art.mosaic_opening_origin] ]
	for field in fields:
		var sz:Vector2i=field[0];var weight_o:Vector2i=field[1];var mask_o:Vector2i=field[2]
		for j in sz.y:
			for i in sz.x:
				var c:=art.opening_atlas.get_pixelv(weight_o+Vector2i(i,j));var m:=art.opening_atlas.get_pixelv(mask_o+Vector2i(i,j))
				if m.g!=0.:bad+=1
				var w:=c/(c.r+c.g+c.b+c.a);var prior:=w.b+w.a
				for d in [0.,18.,30.,70.,115.,200.]:
					var result:=policy(w,m,d)
					if absf(result.r+result.g+result.b+result.a-1.)>.0001 or result.b+result.a>prior+.0001 or (d<=18. and result!=w) or (m.b>=.9999 and result!=w):bad+=1
					prior=result.b+result.a
				if m.b>=.9999:wet_posts+=1
				if m.b<.001 and w.b+w.a>.05:dirt_count+=1;dirt_before+=w.b+w.a;dirt_after+=prior
	check(bad==0 and dirt_count>0 and wet_posts>0 and dirt_after/dirt_before<.40,"actual source masks pure normalized near/wet preservation and monotonic far attenuation")
	return {"bad":bad,"dry_posts":dirt_count,"dry_earth_before":dirt_before/maxi(1,dirt_count),"dry_earth_after":dirt_after/maxi(1,dirt_count),"wet_posts":wet_posts}
func snap(label:String,cam:Camera3D)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var file:=label+".png"
	check(im.get_size()==Vector2i(1280,720) and im.save_png(out.path_join(file))==OK,"actual native "+label+" full-size PNG")
	views.append({"file":file,"eye":vec(cam.global_position),"forward":vec(-cam.global_basis.z),"fov":cam.fov,"size":[im.get_width(),im.get_height()]})
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--distance-arm="):arm=a.trim_prefix("--distance-arm=")
		if a.begins_with("--source-sha="):source_sha=a.trim_prefix("--source-sha=")
	if out.is_empty() or arm not in ["stock","positive","negative"]:quit(2);return
	var native:=DisplayServer.get_name()!="headless";DirAccess.make_dir_recursive_absolute(out)
	if native:RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 12:await physics_frame
	var world:=g.world as MountainWorld;var p:=world.regional_profile as IrishRegionalTerrain
	check(g.state=="READY" and world.biome==0 and p!=null and p.rolling_meadows_active,"actual real rolling Ireland READY")
	check(world._irish_water_art_active() and world.regional_stream.irish_visual_spacings.size()==54 and ExperimentalFeatures.runtime_requested(&"irish_meadow_render_lod_review"),"same actual water art and complete visual LOD active in every comparison")
	if native:check(world.regional_stream.irish_visual_uploaded_tiles==54,"actual native all54 source visual uploads")
	var art:=world.regional_landcover_art as RegionalLandcoverArt;var mat:=world.ground_material as ShaderMaterial
	check(art!=null and mat!=null and art.opening_atlas!=null,"actual whole-map source habitat active in all arms")
	if art==null or mat==null or art.opening_atlas==null:quit(2);return
	var positive:=arm=="positive"
	var active_uniform:Variant=mat.get_shader_parameter("irish_distance_earth_damping")
	# The deliberately untouched disabled material leaves the default-false
	# uniform unset; the engine returns null for an unbound default value.
	# Test exact explicit true in positive, false or null only in disabled.
	var uniform_ok:bool=active_uniform==true if positive else (active_uniform==false or active_uniform==null)
	check(art.distance_damping_active==positive and ExperimentalFeatures.runtime_requested(&"irish_meadow_distance_habitat_review")==positive and uniform_ok,"actual dependency-resolved flag and shader uniform")
	check(art.opening_atlas.get_size()==(Vector2i(183,665) if positive else Vector2i(183,399)),"actual atlas same sampler and auxiliary bounds")
	var texture:ImageTexture=mat.get_shader_parameter("landcover_weights")
	check(texture!=null and texture.get_image().get_data()==art.opening_atlas.get_data(),"actual exact bound atlas image")
	var blocks:Array=[]
	for rect in [Rect2i(Vector2i.ONE,art.image.get_size()),Rect2i(art.meadow_origin,art.meadow_size),Rect2i(art.opening_origin,art.OPENING_SIZE)]:
		blocks.append(sha(art.opening_atlas.get_region(rect).get_data()))
	var wet:Array=[];var math_receipt:Dictionary={}
	var shared_bad:=0
	if positive:
		check(art.mosaic_field!=null and bool(mat.get_shader_parameter("irish_mosaic_tire_anchor_valid")),"actual shared source field and real tire anchor")
		var anchor:Vector2=mat.get_shader_parameter("irish_mosaic_tire_anchor")
		check(anchor.is_equal_approx(Vector2(g.tire.position.x,g.tire.position.z)),"actual READY tire position bound")
		wet=wet_report(art,p);math_receipt=source_policy(art)
		for field in [[art.meadow_min,art.meadow_span,art.meadow_size,art.mosaic_meadow_origin],[art.OPENING_MIN,art.OPENING_SPAN,art.OPENING_SIZE,art.mosaic_opening_origin]]:
			var origin:Vector2=field[0];var extent:Vector2=field[1];var size:Vector2i=field[2];var texel:Vector2i=field[3]
			for j in range(0,size.y,11):
				for i in range(0,size.x,13):
					var q:=origin+extent*Vector2(float(i)/(size.x-1),float(j)/(size.y-1))
					var actual:=art.opening_atlas.get_pixelv(texel+Vector2i(i,j));var shared:=art.mosaic_field.sample(q,false)
					if absf(actual.r-shared.r)>.005 or absf(actual.a-shared.a)>.005 or actual.g!=0.0 or actual.b<shared.b-.005 or (world.in_lake(q.x,q.y) and actual.b!=1.0):shared_bad+=1
		check(shared_bad==0,"actual shared source R/A, no G corridor and conservative actual water protection")
	var geo:Array=[]
	for j in 17:
		for i in 25:
			var q:Vector2=p.minimum+p.dimensions()*Vector2(float(i)/24,float(j)/16)
			geo.append([q.x,q.y,p.height(q.x,q.y),p.collision_height(q.x,q.y),world.surface_kind(q.x,q.y)])
	var ids:Array=[]
	for child in world.targets.get_children():
		if child is Node3D:ids.append([String(child.name),vec(child.global_position)])
	var collision:Array=[]
	for k:Vector2i in world.regional_stream.fine:
		var shape:CollisionShape3D=world.regional_stream.fine[k].shape
		var concave:=shape.shape as ConcavePolygonShape3D
		collision.append({"key":[k.x,k.y],"position":vec(shape.position),"sha":sha(concave.get_faces().to_byte_array()) if concave!=null else "missing"})
	collision.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.key)<str(b.key))
	check(not collision.is_empty() and not geo.is_empty() and not ids.is_empty() and g.stage_score==0 and g.career_hits.hits.is_empty() and g.tire.freeze,"real physical geometry/target witness, no launch or scoring")
	if native:
		await snap("ready",g.camera as Camera3D)
		g.set_process(false);g.set_physics_process(false)
		for child in g.get_children():
			if child is CanvasLayer:child.hide()
		var cam:=Camera3D.new();g.add_child(cam);cam.current=true
		var tire_pos:Vector3=g.tire.global_position
		cam.fov=52;cam.near=.04;cam.far=8000.
		cam.global_position=tire_pos+Vector3(-1.4,1.25,1.4)
		cam.look_at(tire_pos+Vector3(.4,-.14,0))
		await snap("close",cam)
		cam.fov=60;cam.near=.15
		var sites:Array[Vector2]=[Vector2(337,-87),Vector2(740,165)]
		for k in sites.size():
			var q:Vector2=sites[k];var pos:=Vector3(q.x,p.height(q.x,q.y),q.y)
			world.sync_region(pos,Vector3.ZERO)
			var look:=q+Vector2(80,30 if k==0 else -18)
			cam.global_position=pos+Vector3(-11,18 if k==0 else 28,-7)
			cam.look_at(Vector3(look.x,p.height(look.x,look.y)+3,look.y))
			await snap("far"+str(k),cam)
	var receipt:Dictionary={"source":source_sha,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"checks":checks,"failures":failures,"original_weight_blocks":blocks,"atlas_size":[art.opening_atlas.get_width(),art.opening_atlas.get_height()],"wet":wet,"policy":math_receipt,"shared_bad":shared_bad,"geometry":geo,"targets":ids,"collision":collision,"views":views}
	var file:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE);file.store_string(JSON.stringify(receipt));file.close()
	print("IRISH DISTANCE HABITAT QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
