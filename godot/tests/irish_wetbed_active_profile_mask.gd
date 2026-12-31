extends SceneTree
# Actual profile collision points viewed through the exact production
# common shader include on a separate read-only diagnostic viewport.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const S=preload("res://tests/irish_wetbed_active_profile_mask.gdshader")
const LEGACY=preload("res://tests/irish_wetbed_legacy_mask.gdshader")
const W:=512
var points:Array[Vector3]=[]
var expected:Array[bool]=[]
var tiers:Array[String]=[]
var profile:IrishRegionalTerrain
func _initialize()->void:
	call_deferred("_main")
func add_sample(x:float,z:float,label:String)->void:
	var h:=profile.collision_height(x,z)
	var actual:=profile.meadow_water_site_at(x,z)>=0
	points.append(Vector3(x,h,z));expected.append(actual);tiers.append(label)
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
	var legacy:bool="--legacy-include-proof" in OS.get_cmdline_user_args()
	if legacy and (n or m):
		push_error("legacy reference only with actual legacy profile");quit(2);return
	if n!=ExperimentalFeatures.runtime_requested(&"irish_meadow_natural_banks") or m!=(n and ExperimentalFeatures.runtime_requested(&"irish_meadow_pool_riffle")):
		push_error("exact active profile flags mismatch");quit(2);return
	for site:Dictionary in profile.meadow_pond_sites:
		var c:Vector2=site.center;var r:Vector2=site.radii
		for i in range(-ceili(r.x*1.5*4.),ceili(r.x*1.5*4.)+1):
			for j in range(-ceili(r.y*1.5*4.),ceili(r.y*1.5*4.)+1):
				add_sample(c.x+float(i)*.25,c.y+float(j)*.25,"pond")
	for i in range(90,821):
		var x:=float(i);var center:=M.river_center(x)
		for j in range(-40,41):
			add_sample(x,center+float(j)*.25,"brook")
	# Include explicit dry map positions far from all water.
	for i in range(-160,1281,16):
		for j in range(-480,481,16):
			add_sample(float(i),float(j),"map")
	var h:=ceili(float(points.size())/float(W))
	var sample_image:=Image.create(W,h,false,Image.FORMAT_RGBAF)
	for i in points.size():
		var p:=points[i]
		sample_image.set_pixel(i%W,i/W,Color(p.x,p.y,p.z,1.))
	var mat:=ShaderMaterial.new();mat.shader=LEGACY if legacy else S
	mat.set_shader_parameter("samples",ImageTexture.create_from_image(sample_image))
	if not legacy:
		mat.set_shader_parameter("wetbed_natural_banks",n)
		mat.set_shader_parameter("wetbed_pool_riffle",m)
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
	var wrong:Array=[];var wet:=0;var dry:=0;var misses:=0;var leaks:=0
	var groups:Dictionary={}
	for i in points.size():
		var actual:=actual_img.get_pixel(i%W,i/W).r>.5
		expected_image.set_pixel(i%W,i/W,Color(1. if expected[i] else 0.,0.,0.,1.))
		if not groups.has(tiers[i]):groups[tiers[i]]={"wet":0,"dry":0,"miss":0,"leak":0}
		var g:Dictionary=groups[tiers[i]]
		if expected[i]:wet+=1;g.wet+=1
		else:dry+=1;g.dry+=1
		if actual!=expected[i]:
			if expected[i]:misses+=1;g.miss+=1
			else:leaks+=1;g.leak+=1
			if wrong.size()<20:wrong.append([points[i],expected[i],actual,tiers[i]])
	var result={"legacy_include":legacy,"active_natural":n,"active_pool":m,"renderer":RenderingServer.get_current_rendering_method(),"samples":points.size(),"wet":wet,"dry":dry,"miss":misses,"leak":leaks,"groups":groups,"first_mismatches":wrong}
	var files_ok:=actual_img.save_png(out+"/actual.png")==OK and expected_image.save_png(out+"/expected.png")==OK
	var data:=FileAccess.open(out+"/source-positions-rgbaf.bin",FileAccess.WRITE)
	if data!=null:data.store_buffer(sample_image.get_data());data.close()
	else:files_ok=false
	var receipt:=FileAccess.open(out+"/receipt.json",FileAccess.WRITE)
	if receipt!=null:receipt.store_string(JSON.stringify(result,"  "));receipt.close()
	else:files_ok=false
	print("ACTUAL WETBED SOURCE MASK ",JSON.stringify(result))
	quit(0 if files_ok and wet>1000 and dry>1000 and misses==0 and leaks==0 else 1)
