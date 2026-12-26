extends SceneTree
# Bounded production terrain: actual RegionalTerrainStream mesh for one dense
# tile, actual Jolt ray intersections and actual rolling contact stamps.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func legacy_height(world:MountainWorld,x:float,z:float)->float:
	var gx:=floorf((x+58.0)/2.0)*2.0-58.0
	var gz:=floorf((z+120.0)/2.0)*2.0-120.0
	var u:=(x-gx)/2.0;var v:=(z-gz)/2.0
	var a:=world.height(gx,gz);var b:=world.height(gx+2.0,gz);var c:=world.height(gx,gz+2.0)
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	var d:=world.height(gx+2.0,gz+2.0)
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func run()->void:
	var path:="res://scripts/tire_trail.gd"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trail-script="):path=arg.trim_prefix("--trail-script=")
	var world:=MountainWorld.new()
	root.add_child(world);world.biome=2
	var profile:=RegionalTerrainScale.new();profile.configure(2);profile.enable_dense_geometry();world.regional_profile=profile
	var stream:=RegionalTerrainStream.new();stream.profile=profile
	# Use the actual published region tile mesh generator, no toy heightfield.
	var key:=Vector2i(12,9);var ori:=stream._origin(key)
	var mesh:=stream._mesh(key,profile.fine_spacing_m,false)
	stream.free()
	world.surface=StaticBody3D.new();world.surface.collision_layer=1;world.surface.collision_mask=4
	world.add_child(world.surface)
	var shape:=CollisionShape3D.new();shape.shape=mesh.create_trimesh_shape();shape.position=ori;world.surface.add_child(shape)
	var trail:Node3D=load(path).new();world.add_child(trail)
	await physics_frame;await physics_frame
	var space:=world.get_world_3d().direct_space_state
	var old_peak:=0.0;var new_peak:=0.0;var old_bad:=0;var samples:=0
	for ix in 24:
		for iz in 24:
			var x:=ori.x+12.37+ix*5.77;var z:=ori.z+11.23+iz*5.91
			var y:=world.height(x,z)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(x,y+3,z),Vector3(x,y-3,z),1)
			var h:=space.intersect_ray(ray)
			if h.is_empty() or h.collider!=world.surface:continue
			var dy:=absf(float(h.position.y)-trail.grid_height(world,x,z))
			var old:=absf(float(h.position.y)-legacy_height(world,x,z))
			old_peak=maxf(old_peak,old);new_peak=maxf(new_peak,dy);samples+=1
			if old>.018:old_bad+=1
	check(samples==576,"576 actual Jolt ray hits in production dense physical tile")
	check(old_peak>.018 and old_bad>0,"legacy 2m tread strip exceeded its 18mm seating offset on real dense terrain")
	check(new_peak<.001,"actual new trail height seated within 1mm of Jolt collision surface")
	print("TRAIL JOLT samples=",samples," old_peak_m=",old_peak," old_bad_18mm=",old_bad," new_peak_m=",new_peak)
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16
	tire.collision_layer=4;tire.collision_mask=1
	var cs:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=float(spec.radius);cyl.height=float(spec.width);cs.shape=cyl;cs.rotation.x=PI/2;tire.add_child(cs)
	world.add_child(tire)
	var x0:=ori.x+40.0;var z0:=ori.z+40.0
	tire.position=Vector3(x0,world.surface_fx_height(x0,z0)+float(spec.radius)+.09,z0)
	tire.linear_velocity=Vector3(5,0,0);tire.angular_velocity=Vector3(0,0,-5.0/float(spec.radius))
	var grounded_frames:=0
	for i in 180:
		await physics_frame
		var m=trail.step_contact(world,tire,spec)
		if tire.get_colliding_bodies().has(world.surface):grounded_frames+=1
	check(grounded_frames>30 and trail.run_count>3,"actual shared regional body rolling produces persistent visual trail stamps")
	var before:int=trail.run_count
	tire.position+=Vector3.UP*15;tire.linear_velocity=Vector3.ZERO
	for i in 10:
		await physics_frame;trail.step_contact(world,tire,spec)
	check(trail.run_count==before,"no airborne track stamps")
	print("TRAIL REAL contact_frames=",grounded_frames," stamps=",before)
	print("REGIONAL TRAIL HEIGHT QA ",checks," assertions, ",failures," failures")
	world.queue_free();await process_frame;await physics_frame
	quit(1 if failures>0 else 0)
