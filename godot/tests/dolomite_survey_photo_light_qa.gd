extends SceneTree
# Resource/configuration audit; independent of the heavyweight terrain scene.
const Pilot=preload("res://scripts/dolomite_survey_photo_light.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var env:=Environment.new();env.sky=Sky.new()
	var sun:=DirectionalLight3D.new();root.add_child(sun)
	if "--dolomite-survey-photo-light" not in OS.get_cmdline_user_args():
		check(not Pilot.allowed(),"omitted photo daylight flag leaves baseline unchanged")
		print("SCHLERN PHOTO LIGHT QA ",checks-bad,"/",checks)
		quit(bad);return
	check(Pilot.allowed(),"explicit native photo daylight flag enabled")
	var im:=Image.load_from_file(Pilot.SOURCE_PATH)
	check(not im.is_empty() and im.get_width()==2048 and im.get_height()==1024,"original actual 2K HDR data available")
	var tx:=load(Pilot.SOURCE_PATH) as Texture2D
	var imported:=tx.get_image()
	if imported.is_compressed():imported.decompress()
	check(imported.get_width()==2048 and imported.get_height()==1024,"runtime imported HDR dimensions preserved")
	var peak:=0.0;var pixel:=Vector2i.ZERO
	for y in range(im.get_height()/2):
		for x in im.get_width():
			var c:=im.get_pixel(x,y);var l:=c.r*.2126+c.g*.7152+c.b*.0722
			if l>peak:peak=l;pixel=Vector2i(x,y)
	var uv:=Pilot.photo_uv(Pilot.direction())
	check(absf(uv.x*im.get_width()-(pixel.x+.5))<.05 and absf(uv.y*im.get_height()-(pixel.y+.5))<.05 and peak>1000.0,"actual HDR brightest source pixel matches scene sun via longitude-only rotation: "+str(pixel)+" "+str(uv)+" peak "+str(peak))
	var imp:=imported.get_pixelv(pixel)
	check(maxf(imp.r,maxf(imp.g,imp.b))>100.0,"runtime imported HDR retains direct-sun radiance")
	for desktop in [false,true]:
		Pilot.apply(env,sun,desktop)
		var sky:=env.sky.sky_material as ShaderMaterial
		check(sky!=null and sky.shader==Pilot.SKY_SHADER and sky.get_shader_parameter("panorama")!=null,"real HDR shader linked, desktop="+str(desktop))
		check(sun.basis.z.dot(Pilot.direction())>.999999 and sun.light_intensity_lux==Pilot.SUN_LUX and sun.light_temperature==5850.0,"directional sun aligned, desktop="+str(desktop))
		check(env.fog_density>.00007 and env.fog_density<.00015 and env.ambient_light_energy>=.34 and env.ambient_light_energy<.7,"bounded valley haze and sky fill, desktop="+str(desktop))
		check(is_equal_approx(float(sky.get_shader_parameter("source_rotation")),Pilot.rotation()),"source rotation assigned, desktop="+str(desktop))
		check(is_equal_approx(float(sky.get_shader_parameter("visible_airlight_strength")),Pilot.VISIBLE_AIRLIGHT_STRENGTH) and Pilot.VISIBLE_AIRLIGHT_STRENGTH<.5,"bounded visible-only airlight, desktop="+str(desktop))
	sun.queue_free()
	print("SCHLERN PHOTO LIGHT QA ",checks-bad,"/",checks)
	quit(bad)
