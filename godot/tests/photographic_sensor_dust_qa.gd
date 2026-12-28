extends SceneTree
## Actual imported image, material flag and directional sun with Jolt blocker.
## This headless fixture tests eligibility, not displayed pixels.
var cases:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	cases+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	check(not CinematicLensFX.photographic_dust_requested(PackedStringArray()),"default flag off")
	check(CinematicLensFX.photographic_dust_requested(PackedStringArray(["--camera-photographic-dust"])),"explicit opt-in")
	check(not CinematicLensFX.photographic_dust_requested(PackedStringArray(["--camera-photographic-dust","--no-camera-photographic-dust"])),"explicit negative wins")
	var requested:=CinematicLensFX.photographic_dust_requested(OS.get_cmdline_user_args())
	var world:=Node3D.new();root.add_child(world)
	var camera:=Camera3D.new();world.add_child(camera)
	camera.position=Vector3(0,2,0);camera.current=true
	camera.look_at(camera.position+Vector3.FORWARD)
	var sun:=DirectionalLight3D.new();world.add_child(sun)
	sun.basis=Basis.looking_at(-Vector3.FORWARD,Vector3.UP)
	sun.light_intensity_lux=70000.0;sun.light_angular_distance=.53
	var fx:=CinematicLensFX.new();root.add_child(fx)
	check(is_instance_valid(fx.photographic_dust_mask)==requested,"load only explicitly requested native candidate")
	if requested and is_instance_valid(fx.photographic_dust_mask):
		var img:=fx.photographic_dust_mask.get_image()
		check(img!=null and img.get_size()==Vector2i(960,640),"actual imported 960x640 photographic texture")
		if img!=null:
			var present:=0
			var total:=0.0
			for y in img.get_height():
				for x in img.get_width():
					var v:=img.get_pixel(x,y).r
					if v>0:present+=1
					total+=v
			check(present>int(0.05*960*640) and present<int(0.06*960*640) and total/(960.0*640.0)<.007,"actual sparse measured mask and subtle mean intensity")
	await ticks(3)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.probe_sun()>=.99 and fx.sun_probe_count==3,"three clear actual sun rays")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.photographic_dust_active==requested and fx.material.get_shader_parameter("photographic_dust_active")==requested,"native material follows explicit choice")
	check((fx.photographic_dust_strength>.026 and fx.photographic_dust_strength<=.034) if requested else fx.photographic_dust_strength==0.0,"candidate illumination bounded; off is zero")
	check(fx.dirt>.035,"old procedural response retained independent of flag")
	var wall:=StaticBody3D.new();world.add_child(wall)
	var box:=BoxShape3D.new();box.size=Vector3(3,3,2)
	var collider:=CollisionShape3D.new();collider.shape=box;wall.add_child(collider)
	wall.position=Vector3(0,2,-6.0)
	await ticks(3)
	check(fx.probe_sun()==0.0,"actual Jolt wall blocks light")
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.photographic_dust_strength==0.0 and fx.flare>0.0,"photographic dust immediately extinguishes at measured occlusion while old flare eases")
	wall.queue_free();await ticks(3)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.probe_sun()>=.99,"sun clear after actual blocker removed")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,true)
	check(not fx.photographic_dust_active and fx.photographic_dust_strength==0.0 and fx.dirt==0.0,"Web/Compatibility is reduced, no dirt")
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,1,false)
	check(not fx.photographic_dust_active and fx.photographic_dust_strength==0.0 and fx.dirt==0.0,"balanced tier keeps prior no-dirt policy")
	fx.refresh(.12,"CHASE_WIDE",true,0.0,camera,world,3,false)
	check(not fx.rect.visible and fx.photographic_dust_strength==0.0,"zero lens strength removes pass")
	fx.refresh(.12,"CHASE_WIDE",false,1.0,camera,world,3,false)
	check(not fx.rect.visible and fx.photographic_dust_strength==0.0,"disabled/comfort removes pass")
	print("PHOTOGRAPHIC SENSOR DUST %d checks, %d failures"%[cases,failures]);quit(1 if failures else 0)
