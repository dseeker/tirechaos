extends SceneTree
# Actual Jolt ray blocker; no rendered-pixel or complete gameplay claim.
var errors:=0
var checks:=0
var guard_expected:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;errors+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	guard_expected="--camera-flare-cut-guard" in OS.get_cmdline_user_args() and not "--no-camera-flare-cut-guard" in OS.get_cmdline_user_args()
	var compat:=WebProfile.compatibility() or "--fixture-compatibility" in OS.get_cmdline_user_args()
	var world:=Node3D.new();root.add_child(world)
	var camera:=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,2,0);camera.current=true;camera.look_at(camera.position+Vector3.FORWARD)
	var sun:=DirectionalLight3D.new();world.add_child(sun);sun.basis=Basis.looking_at(-Vector3.FORWARD,Vector3.UP);sun.light_intensity_lux=70000.;sun.light_angular_distance=.53
	var wall:=StaticBody3D.new();world.add_child(wall);var coll:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(3,3,2);coll.shape=box;wall.add_child(coll);wall.position=Vector3(12,2,-6)
	var fx:=CinematicLensFX.new();root.add_child(fx);await ticks(3)
	fx.refresh(.12,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(fx.probe_sun()>=.99 and fx.sun_probe_count==(1 if compat else 3),"actual clear rays at first eye")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.,camera,world,2,compat)
	var bright:=fx.flare;check(bright>(.3 if compat else .75),"actual clear solar binding")
	var normal:Array[Dictionary]=[]
	for i in 5:
		camera.position.x+=.10;fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat);normal.append(fx.snapshot())
	check(fx.flare>=bright*.99,"smooth motion retains clear lens response")
	print("FLARE_SMOOTH ",JSON.stringify(normal))
	# Deliberately no physics frame between the camera cut and overlay update.
	# Independent actual physics ray from new eye witnesses the blockage now.
	camera.position=Vector3(12,2,0)
	var direction:=sun.global_basis.z.normalized()
	var q:=PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position+direction*1800.,0xffffffff)
	var hit:=camera.get_world_3d().direct_space_state.intersect_ray(q)
	check(hit.get("collider")==wall,"independent actual Jolt blocker at new eye before next visibility sample")
	fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat)
	print("FLARE_CUT ",JSON.stringify(fx.snapshot()))
	check((fx.flare==0.0 and fx.target_flare==0.0 and fx.sun_clear_fraction==0.0 and fx.dirt==0.0) if guard_expected else (fx.flare>bright*.95 and fx.target_flare>0.0),"cut behavior matches explicit requested arm")
	check(fx.probe_sun()==0.0,"fresh actual blocked probe")
	fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(fx.flare==0.0 if guard_expected else fx.flare>0.0,"blocked view must not light until fresh clear sample in active arm")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(fx.flare<.001,"blocked view settles dark")
	camera.position=Vector3(0,2,0)
	fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(fx.flare==0.0 if guard_expected else fx.flare<.001,"return cut stays dark until fresh clear sample")
	if guard_expected:
		await ticks(2)
		check(fx.sun_clear_fraction>=.99 and fx.sun_probe_count==(1 if compat else 3),"next actual physics tick automatically samples newly clear eye")
	else:check(fx.probe_sun()>=.99,"actual fresh return sample clears")
	fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(fx.flare>0.0 and fx.flare<bright*.3,"fresh clear sample eases flare in rather than flashes")
	for i in 12:fx.refresh(.12,"CHASE_WIDE",true,1.,camera,world,2,compat)
	camera.rotate_y(deg_to_rad(25.0))
	fx.refresh(.016,"CHASE_WIDE",true,1.,camera,world,2,compat)
	check(CinematicLensFX.on_sensor(fx.sun_uv) and (fx.flare==0.0 if guard_expected else fx.flare>0.0),"rotation cut within sensor also invalidates old rays only in active arm")
	check(fx.probe_sun()>=.99,"actual rotated rays clear")
	fx.refresh(.016,"CHASE_WIDE",false,1.,camera,world,2,compat)
	check(fx.flare==0.0 and fx.dirt==0.0 and not fx.rect.visible,"comfort / scene L remains unconditional off")
	print("FLARE CUT QA ",checks," checks, ",errors," failures active=",guard_expected," compat=",compat)
	quit(int(errors>0))
