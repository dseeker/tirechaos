extends SceneTree
# Optical model, projected real light and actual Jolt blocker, no gameplay.
var count:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	count+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var wide:=CinematicLensFX.response(24.0,1.0,2,false,"CHASE_WIDE")
	var tele:=CinematicLensFX.response(72.0,1.0,2,false,"IMPACT_DETAIL")
	var reduced:=CinematicLensFX.response(24.0,1.0,2,true,"CHASE_WIDE")
	check(wide.x>.010 and wide.x<.025 and wide.y>0.0,"bounded wide barrel distortion and edge dispersion")
	check(tele.x<-.003 and tele.x>-.015 and tele.y>wide.y,"telephoto reverses mild distortion rather than a constant filter")
	check(CinematicLensFX.response(24,0,3,false,"CHASE_WIDE")==Vector2.ZERO and CinematicLensFX.response(24,1,0,false,"CHASE_WIDE")==Vector2.ZERO,"zero intensity and Performance tier disable all screen optics")
	check(CinematicLensFX.response(24,1,3,false,"LAUNCH_WIDE")==Vector2.ZERO,"launch and placement pointer geometry stays clean")
	check(reduced.x<wide.x and reduced.y<wide.y,"reduced backend intentionally limits warp and dispersion")
	var world:=Node3D.new();root.add_child(world)
	var camera:=Camera3D.new();world.add_child(camera)
	camera.position=Vector3(0,2,0);camera.current=true
	camera.look_at(camera.position+Vector3.FORWARD)
	var sun:=DirectionalLight3D.new();world.add_child(sun)
	sun.basis=Basis.looking_at(-Vector3.FORWARD,Vector3.UP)
	sun.light_intensity_lux=70000.0;sun.light_angular_distance=.53
	var fx:=CinematicLensFX.new();root.add_child(fx)
	await ticks(3)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.layer==0 and fx.rect.mouse_filter==Control.MOUSE_FILTER_IGNORE and fx.rect.focus_mode==Control.FOCUS_NONE,"post layer below HUD and no click or focus capture")
	var uv:=CinematicLensFX.projected_sun(camera,sun.global_basis.z)
	check(uv.distance_to(Vector2(.5,.5))<.002,"real directional sun projects to the optical center")
	check(fx.probe_sun()>=.99 and fx.sun_probe_count==3,"three clear actual high-tier Jolt rays")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.flare>.75 and fx.dirt>0.0 and fx.rect.visible,"clear actual sun drives bounded native ghost and illuminated lens dirt")
	var wall:=StaticBody3D.new();world.add_child(wall)
	var box:=BoxShape3D.new();box.size=Vector3(3,3,2)
	var collider:=CollisionShape3D.new();collider.shape=box;wall.add_child(collider)
	wall.position=Vector3(0,2,-6.0)
	await ticks(3)
	check(fx.probe_sun()==0.0 and fx.sun_probe_count==3,"actual static Jolt wall blocks all projected sun samples")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.flare<.001 and fx.dirt<.001,"occluded source extinguishes flare and dirty-glass light")
	wall.queue_free();await ticks(3)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,true)
	check(fx.probe_sun()>=.99 and fx.sun_probe_count==1,"reduced backend uses one clear actual ray")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,true)
	check(fx.flare>.30 and fx.flare<.50 and fx.dirt==0.0 and fx.reduced_backend,"compatibility fallback has smaller ghost and no dirt")
	camera.look_at(camera.position+Vector3.BACK)
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(not CinematicLensFX.on_sensor(fx.sun_uv) and fx.flare==0.0 and fx.probe_sun()==0.0,"source behind camera produces no flare")
	camera.look_at(camera.position+Vector3.FORWARD)
	sun.light_angular_distance=5.3
	fx.refresh(.12,"CHASE_WIDE",true,1.0,camera,world,2,false)
	check(fx.direct_sun_strength()==0.0 and fx.probe_sun()==0.0,"actual broad overcast light cannot invent a solar disk")
	fx.refresh(.12,"CHASE_WIDE",false,1.0,camera,world,2,false)
	check(not fx.rect.visible and fx.flare==0.0 and fx.amount==0.0 and fx.distortion==0.0,"disabled or comfort mode removes pass immediately")
	print("CINEMA OPTICS QA %d assertions, %d failures"%[count,failures])
	quit(1 if failures>0 else 0)
