extends SceneTree
# Actual profile collision points viewed through the exact production
# common shader include on a separate read-only diagnostic viewport.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
const S=preload("res://tests/irish_bank_eligibility_actual_mask.gdshader")
const W:=512
var points:Array[Vector3]=[]
var expected:Array[bool]=[]
var tiers:Array[String]=[]
var sites:=PackedInt32Array()
var profile:IrishRegionalTerrain
var world:MountainWorld
var game:Node3D
var representable:=PackedInt32Array()
func digest(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float,out:String)->bool:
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
	for j in 3:await process_frame;await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var ok:=img!=null and not img.is_empty() and img.save_png(out+"/"+name+".png")==OK
	RenderingServer.render_loop_enabled=false
	return ok
func _initialize()->void:
	call_deferred("_main")
func add_sample(x:float,z:float,label:String)->void:
	var h:=profile.collision_height(x,z)
	var site:=profile.meadow_water_site_at(x,z)
	var actual:=site>=0
	var p:=Vector3(x,h,z)
	points.append(p);expected.append(actual);tiers.append(label);sites.append(site)
	representable.append(profile.meadow_water_site_at(p.x,p.z))
func _main()->void:
	var out:="";var arm:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--bank-eligibility-arm="):arm=arg.trim_prefix("--bank-eligibility-arm=")
	if out.is_empty() or arm not in ["stock","positive","negative"] or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("actual raw evidence directory required");quit(2);return
	RenderingServer.render_loop_enabled=false
	var save_before:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;profile=world.regional_profile as IrishRegionalTerrain
	if game.state!="READY" or not game.tire.freeze or game.stage_score!=0 or not game.career_hits.hits.is_empty() or profile==null:
		push_error("actual ordinary Ireland READY and zero ledger required");quit(2);return
	var before:Vector3=game.tire.global_position
	var art:=world.regional_landcover_art as RegionalLandcoverArt
	var real_mat:=world.ground_material as ShaderMaterial
	if art==null or real_mat==null or art.opening_atlas==null:
		push_error("actual world material/source atlas required");quit(2);return
	var on:=arm=="positive"
	var bank_plan:=art.bank_eligibility
	var bank_latched:=bool(real_mat.get_shader_parameter("wetbank_eligibility_review"))
	if not art.wetbank_surface_active or bank_latched!=on or (bank_plan!=null)!=on or art.bank_eligibility_requested!=on:
		push_error("actual production bank mask flag and atlas binding mismatch");quit(2);return
	var atlas_size:=art.opening_atlas.get_size()
	var prefix_rows:=atlas_size.y-int(bank_plan.stats.runtime_atlas_added_rows) if on else atlas_size.y
	var prefix_sha:=digest(art.opening_atlas.get_region(Rect2i(Vector2i.ZERO,Vector2i(atlas_size.x,prefix_rows))).get_data())
	var bank_stats:Dictionary=bank_plan.stats if on else {}
	game.set_process(false);game.set_physics_process(false)
	var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	if not profile.rolling_meadows_active:
		push_error("actual rolling landscape required");quit(2);return
	var n:=profile.natural_banks_active;var m:=profile.pool_riffle_active
	var lower:=profile.lower_brook_active;var opw:=profile.opw_field_relief_active
	var tributary:=profile.tributary_active
	var legacy:=false
	var bank:=ExperimentalFeatures.runtime_requested(&"irish_meadow_bank_surface_review")
	if not n or not m or not lower or not opw or not tributary:
		push_error("actual natural/pool/lower/OPW and tributary source required");quit(2);return
	var expect_tributary:=ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary")
	if tributary!=expect_tributary:
		push_error("exact tributary physical profile flag/dependency mismatch");quit(2);return
	var recipe:=RegionalLandcoverArt.lower_wetbed_recipe(profile)
	var tributary_recipe:=RegionalLandcoverArt.tributary_wetbed_recipe(profile)
	if recipe.has("invalid") or recipe.size()!=9 or tributary_recipe.has("invalid") or (tributary and tributary_recipe.size()!=5) or (not tributary and not tributary_recipe.is_empty()):
		push_error("actual canonical lower or tributary source constant recipe missing or invalid");quit(2);return
	for site:Dictionary in profile.meadow_pond_sites:
		var c:Vector2=site.center;var r:Vector2=site.radii
		for i in range(-ceili(r.x*1.5*4.),ceili(r.x*1.5*4.)+1):
			for j in range(-ceili(r.y*1.5*4.),ceili(r.y*1.5*4.)+1):
				add_sample(c.x+float(i)*.25,c.y+float(j)*.25,"pond")
	for i in range(90,841):
		var x:=float(i);var center:=M.river_center(x,lower)
		for j in range(-48,49):
			add_sample(x,center+float(j)*.25,"active_brook")
		# Audit the other canonical centerline as well, so the former
		# lower creek cannot remain painted after the actual route moves.
		if x>500.:
			var other:=M.river_center(x,not lower)
			for j in range(-32,33):add_sample(x,other+float(j)*.25,"other_lower_course")
	# Dense independent sample of actual separate tributary curve and
	# confluence. Preserve every earlier lower/source sample unchanged.
	for q in range(int(T.START*2.)-4,int(T.END*2.)+5):
		var x:=float(q)*.5
		var center:=T.center(x)
		for j in range(-48,49):add_sample(x,center+float(j)*.25,"tributary_course")
		var main:=T.main_left_edge(x)
		for j in range(-12,13):add_sample(x,main+float(j)*.25,"tributary_confluence")
	# Include explicit dry map positions far from all water.
	for i in range(-160,1281,16):
		for j in range(-480,481,16):
			add_sample(float(i),float(j),"map")
	var h:=ceili(float(points.size())/float(W))
	var sample_image:=Image.create(W,h,false,Image.FORMAT_RGBAF)
	for i in points.size():
		var p:=points[i]
		sample_image.set_pixel(i%W,i/W,Color(p.x,p.y,p.z,1.))
	var mat:=ShaderMaterial.new();mat.shader=S
	mat.set_shader_parameter("wetbank_surface_review",bank)
	mat.set_shader_parameter("wetbank_eligibility_review",bank_latched)
	mat.set_shader_parameter("landcover_weights",real_mat.get_shader_parameter("landcover_weights"))
	mat.set_shader_parameter("irish_atlas_size",real_mat.get_shader_parameter("irish_atlas_size"))
	if on:
		mat.set_shader_parameter("wetbank_eligibility_origins",real_mat.get_shader_parameter("wetbank_eligibility_origins"))
		mat.set_shader_parameter("wetbank_eligibility_sizes",real_mat.get_shader_parameter("wetbank_eligibility_sizes"))
	mat.set_shader_parameter("samples",ImageTexture.create_from_image(sample_image))
	mat.set_shader_parameter("wetbed_natural_banks",n)
	mat.set_shader_parameter("wetbed_pool_riffle",m)
	mat.set_shader_parameter("wetbed_lower_active",lower)
	for key in recipe:mat.set_shader_parameter(key,recipe[key])
	if not legacy:
		mat.set_shader_parameter("wetbed_tributary_active",tributary)
		for key in tributary_recipe:mat.set_shader_parameter(key,tributary_recipe[key])
	var levels:=Vector3.ZERO
	for k in 3:
		var row:Dictionary=profile.meadow_pond_sites[k]
		var c:Vector2=row.center;var r:Vector2=row.radii
		mat.set_shader_parameter("wetbed_pond"+str(k),Vector4(c.x,c.y,r.x,r.y))
		levels[k]=float(row.level)
	mat.set_shader_parameter("wetbed_levels",levels)
	var viewport:=SubViewport.new();viewport.size=Vector2i(W,h)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	game.visible=false
	RenderingServer.render_loop_enabled=true
	var rect:=ColorRect.new();rect.size=Vector2(W,h);rect.material=mat;viewport.add_child(rect)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var actual_img:=viewport.get_texture().get_image()
	if actual_img==null or actual_img.get_size()!=Vector2i(W,h):
		push_error("actual shader image missing");quit(2);return
	var expected_image:=Image.create(W,h,false,Image.FORMAT_RGBA8)
	var wrong:Array=[];var wet:=0;var dry:=0;var misses:=0;var leaks:=0;var actual_bank:=0;var wet_bank_leaks:=0;var long_range_leaks:=0;var bank_groups:Dictionary={}
	var representable_wet_bank_leaks:=0
	var groups:Dictionary={}
	var site_groups:Dictionary={}
	var min_tributary_wet_lateral:=INF;var min_tributary_wet_depth_margin:=INF
	for i in points.size():
		var pixel:=actual_img.get_pixel(i%W,i/W)
		var actual:=pixel.r>.5
		if pixel.g>0.:
			actual_bank+=1;bank_groups[tiers[i]]=int(bank_groups.get(tiers[i],0))+1
			if expected[i]:wet_bank_leaks+=1
			if representable[i]>=0:representable_wet_bank_leaks+=1
		if pixel.b>0.:long_range_leaks+=1
		expected_image.set_pixel(i%W,i/W,Color(1. if expected[i] else 0.,0.,0.,1.))
		if not groups.has(tiers[i]):groups[tiers[i]]={"wet":0,"dry":0,"miss":0,"leak":0}
		var g:Dictionary=groups[tiers[i]]
		var site:=str(sites[i])
		if not site_groups.has(site):site_groups[site]={"count":0,"miss":0,"leak":0}
		site_groups[site].count+=1
		if sites[i]==4:
			var p:=points[i];var c:=T.center(p.x);var w:=T.half_width(p.x,signf(p.z-c))
			min_tributary_wet_lateral=minf(min_tributary_wet_lateral,minf(w-absf(p.z-c),T.main_left_edge(p.x)-p.z))
			min_tributary_wet_depth_margin=minf(min_tributary_wet_depth_margin,T.level(p.x)-.025-p.y)
		if expected[i]:wet+=1;g.wet+=1
		else:dry+=1;g.dry+=1
		if actual!=expected[i]:
			if expected[i]:misses+=1;g.miss+=1;site_groups[site].miss+=1
			else:leaks+=1;g.leak+=1;site_groups[site].leak+=1
			if wrong.size()<20:wrong.append([points[i],expected[i],actual,tiers[i]])
	RenderingServer.render_loop_enabled=false;viewport.queue_free();game.visible=true
	var native_views:Array=[]
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		for row in [["bank-pond",Vector2(122.,-57.),Vector2(137.,-49.),2.5],["bank-main",Vector2(430.,25.),Vector2(446.,43.),4.5],["bank-tributary",Vector2(614.,-31.),Vector2(629.,-21.),4.0]]:
			native_views.append({"name":row[0],"ok":await _view(cam,row[0],row[1],row[2],row[3],out)})
	var save_after:=FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
	var unchanged:bool=game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty() and save_before==save_after
	var result={"arm":arm,"bank_eligibility":on,"actual_atlas_prefix_sha":prefix_sha,"actual_atlas_prefix_size":[atlas_size.x,prefix_rows],"actual_atlas_size":[atlas_size.x,atlas_size.y],"bank_stats":bank_stats,"native_views":native_views,"unchanged":unchanged,"representable_wet_bank_leaks":representable_wet_bank_leaks,"bank_active":bank,"bank_count":actual_bank,"wet_bank_leaks":wet_bank_leaks,"long_range_leaks":long_range_leaks,"bank_groups":bank_groups,"lower_reference":legacy,"active_tributary":tributary,"active_natural":n,"active_pool":m,"active_lower":lower,"active_opw":opw,"recipe_keys":recipe.keys(),"tributary_recipe_keys":tributary_recipe.keys(),"source_sites":site_groups,"minimum_tributary_wet_lateral_margin":min_tributary_wet_lateral if tributary else -1.,"minimum_tributary_wet_depth_margin":min_tributary_wet_depth_margin if tributary else -1.,"renderer":RenderingServer.get_current_rendering_method(),"samples":points.size(),"wet":wet,"dry":dry,"miss":misses,"leak":leaks,"groups":groups,"first_mismatches":wrong}
	var files_ok:=actual_img.save_png(out+"/actual.png")==OK and expected_image.save_png(out+"/expected.png")==OK
	var data:=FileAccess.open(out+"/source-positions-rgbaf.bin",FileAccess.WRITE)
	if data!=null:data.store_buffer(sample_image.get_data());data.close()
	else:files_ok=false
	var site_file:=FileAccess.open(out+"/source-sites-i32.bin",FileAccess.WRITE)
	if site_file!=null:site_file.store_buffer(sites.to_byte_array());site_file.close()
	else:files_ok=false
	var physical_file:=FileAccess.open(out+"/representable-sites-i32.bin",FileAccess.WRITE)
	if physical_file!=null:physical_file.store_buffer(representable.to_byte_array());physical_file.close()
	else:files_ok=false
	var receipt:=FileAccess.open(out+"/receipt.json",FileAccess.WRITE)
	if receipt!=null:receipt.store_string(JSON.stringify(result,"  "));receipt.close()
	else:files_ok=false
	print("ACTUAL NATURAL BANK SOURCE MASK ",JSON.stringify(result))
	game.trace.close()
	# This gate qualifies the independent new dry-bank eligibility only.
	# Inherited wetbed red measurements remain explicit in every raw receipt;
	# the original strict wetbed gate is not altered or claimed green here.
	quit(0 if files_ok and unchanged and wet>1000 and dry>1000 and long_range_leaks==0 and actual_bank>100 and (not on or (wet_bank_leaks==0 and representable_wet_bank_leaks==0)) and native_views.all(func(r):return r.ok) else 1)
