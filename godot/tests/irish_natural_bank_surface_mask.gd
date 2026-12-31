extends SceneTree
# Actual profile collision points viewed through the exact production
# common shader include on a separate read-only diagnostic viewport.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
const S=preload("res://tests/irish_natural_bank_surface_mask.gdshader")
const W:=512
var points:Array[Vector3]=[]
var expected:Array[bool]=[]
var tiers:Array[String]=[]
var sites:=PackedInt32Array()
var profile:IrishRegionalTerrain
func _initialize()->void:
	call_deferred("_main")
func add_sample(x:float,z:float,label:String)->void:
	var h:=profile.collision_height(x,z)
	var site:=profile.meadow_water_site_at(x,z)
	var actual:=site>=0
	points.append(Vector3(x,h,z));expected.append(actual);tiers.append(label);sites.append(site)
func _main()->void:
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("actual raw evidence directory required");quit(2);return
	profile=IrishRegionalTerrain.new();profile.configure(0)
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
	var groups:Dictionary={}
	var site_groups:Dictionary={}
	var min_tributary_wet_lateral:=INF;var min_tributary_wet_depth_margin:=INF
	for i in points.size():
		var pixel:=actual_img.get_pixel(i%W,i/W)
		var actual:=pixel.r>.5
		if pixel.g>0.:
			actual_bank+=1;bank_groups[tiers[i]]=int(bank_groups.get(tiers[i],0))+1
			if expected[i]:wet_bank_leaks+=1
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
	var result={"bank_active":bank,"bank_count":actual_bank,"wet_bank_leaks":wet_bank_leaks,"long_range_leaks":long_range_leaks,"bank_groups":bank_groups,"lower_reference":legacy,"active_tributary":tributary,"active_natural":n,"active_pool":m,"active_lower":lower,"active_opw":opw,"recipe_keys":recipe.keys(),"tributary_recipe_keys":tributary_recipe.keys(),"source_sites":site_groups,"minimum_tributary_wet_lateral_margin":min_tributary_wet_lateral if tributary else -1.,"minimum_tributary_wet_depth_margin":min_tributary_wet_depth_margin if tributary else -1.,"renderer":RenderingServer.get_current_rendering_method(),"samples":points.size(),"wet":wet,"dry":dry,"miss":misses,"leak":leaks,"groups":groups,"first_mismatches":wrong}
	var files_ok:=actual_img.save_png(out+"/actual.png")==OK and expected_image.save_png(out+"/expected.png")==OK
	var data:=FileAccess.open(out+"/source-positions-rgbaf.bin",FileAccess.WRITE)
	if data!=null:data.store_buffer(sample_image.get_data());data.close()
	else:files_ok=false
	var site_file:=FileAccess.open(out+"/source-sites-i32.bin",FileAccess.WRITE)
	if site_file!=null:site_file.store_buffer(sites.to_byte_array());site_file.close()
	else:files_ok=false
	var receipt:=FileAccess.open(out+"/receipt.json",FileAccess.WRITE)
	if receipt!=null:receipt.store_string(JSON.stringify(result,"  "));receipt.close()
	else:files_ok=false
	print("ACTUAL NATURAL BANK SOURCE MASK ",JSON.stringify(result))
	quit(0 if files_ok and wet>1000 and dry>1000 and misses==0 and leaks==0 and wet_bank_leaks==0 and long_range_leaks==0 and (actual_bank>100 if bank else actual_bank==0) else 1)
