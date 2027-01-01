extends SceneTree
const Focus=preload("res://scripts/trial_physical_focus.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1;printerr("FAIL ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
	var gate:=Focus.new()
	for i in range(6):
		var values:Dictionary={}
		var requested:=i!=1
		var native:=i!=2
		var lens:=i!=3
		var low:=i==4
		if i==5:values["reduce_motion"]=true
		check(Focus.allowed(requested,native,lens,values,low)==(i==0),"policy "+str(i))
	check(not Focus.allowed(true,true,true,{"lens_strength":0.},false),"master strength OFF")
	check(not Focus.allowed(true,true,true,{"quality":1},false),"quality tier OFF")
	var arena:=WorldEnvironment.new()
	var stage:=CameraAttributesPhysical.new()
	stage.exposure_aperture=5.6;stage.exposure_shutter_speed=200.;stage.exposure_sensitivity=200.
	arena.camera_attributes=stage
	root.add_child(arena)
	var cam:=Camera3D.new()
	root.add_child(cam);cam.current=true
	cam.fov=65.;cam.near=.05;cam.far=4000.
	var body:=Node3D.new()
	root.add_child(body)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=TireMesh.build_carcass(.4,.25,1.)
	body.add_child(mesh)
	var stage_ap:=stage.exposure_aperture
	var stage_sh:=stage.exposure_shutter_speed
	var base_ev:=pow(stage_ap,2.)*stage_sh/stage.exposure_sensitivity
	for i in range(4):
		cam.fov=[65.,SkateCameraRig.VERTICAL_FOV,65.,65.][i]
		body.rotation.x=PI/2 if i>=2 else 0.
		body.position=Vector3(0,0,-[3.,2.8,4.,5.][i])
		var fov:=cam.fov
		var pose:=cam.global_transform
		var before:=cam.unproject_position(Vector3(.4,.2,-4.))
		var depth:=Focus.subject_depth(cam,body)
		check(depth.x>0. and depth.y>depth.x,"actual tire geometry depths "+str(i))
		gate.step(cam,stage,body,1./60.,true,1.)
		check(cam.attributes==gate.physical and gate.physical!=stage,"actual physical ownership "+str(i))
		check(absf(cam.fov-fov)<.0001 and absf(gate.physical.get_fov()-fov)<.0001 and cam.unproject_position(Vector3(.4,.2,-4.)).distance_to(before)<.0001 and cam.global_transform==pose,"actual camera projection and pose "+str(i))
		check(absf(pow(gate.physical.exposure_aperture,2.)*gate.physical.exposure_shutter_speed/gate.physical.exposure_sensitivity-base_ev)<.00001,"constant EV "+str(i))
		var limits:=CinematicLens.dof_limits(gate.physical.frustum_focal_length,gate.physical.exposure_aperture,gate.physical.frustum_focus_distance)
		check(limits.x<=depth.x and (limits.y<0. or limits.y>=depth.y),"whole tire estimated near/far focus "+str(i))
		check(absf(gate.physical.frustum_near-cam.near)<.000001 and gate.physical.frustum_far==cam.far,"clips "+str(i))
		check(stage.exposure_aperture==stage_ap and stage.exposure_shutter_speed==stage_sh,"stage calibration untouched "+str(i))
	gate.step(cam,stage,body,1./60.,false,1.)
	check(cam.attributes==null and gate.physical==null,"explicit release")
	gate.step(cam,stage,body,1./60.,true,1.)
	body.position.x=100.
	gate.step(cam,stage,body,1./60.,true,1.)
	check(cam.attributes==null,"actual offscreen tire returns to original")
	body.position=Vector3(0,0,-4.)
	gate.step(cam,stage,body,1./60.,true,1.)
	gate.step(cam,stage,null,1./60.,true,1.)
	check(cam.attributes==null,"actual aim/result/no subject restores")
	var external:=CameraAttributesPractical.new()
	cam.attributes=external
	gate.step(cam,stage,body,1./60.,true,1.)
	check(cam.attributes==external,"unowned attributes preserved")
	arena.free();body.free();cam.free()
	print("TRIAL_PHYSICAL_FOCUS ",passed,"/",passed+failed)
	quit(0 if failed==0 else 1)
