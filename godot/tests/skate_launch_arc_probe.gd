extends SceneTree
## Lightweight actual camera rig replay of recorded legal giant Highland
## launch body trajectory. Real source terrain collision, no full world
## import. This is diagnostic only; not a new actual gameplay run.
const Fit=preload("res://scripts/impact_framing.gd")
var camera:Camera3D
var ground:=RegionalTerrainScale.new()
var raw:Dictionary={}
func _initialize()->void:call_deferred("run")
func parse_vec(s:String)->Vector3:
	var v:=s.trim_prefix("(").trim_suffix(")").split(",")
	return Vector3(v[0].to_float(),v[1].to_float(),v[2].to_float())
func height(x:float,z:float)->float:return ground.collision_height(x,z)
func run()->void:
	var file:=""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--giant-source="):file=a.trim_prefix("--giant-source=")
	if file.is_empty():quit(2);return
	raw=JSON.parse_string(FileAccess.get_file_as_string(file))
	if not bool(raw.actual_legal_launch) or raw.id!="ultra_mining_truck" or raw.rows.size()!=80:quit(3);return
	ground.configure(1)
	var stage:=Node3D.new();root.add_child(stage)
	var vertices:=PackedVector3Array()
	# Rebuild just the actual Highland source collision triangles under the
	# recorded route with the identical 2m diagonal used by its terrain.
	for x in range(-30,20,2):
		for z in range(-20,21,2):
			var a:=Vector3(x,height(x,z),z);var b:=Vector3(x+2,height(x+2,z),z);var c:=Vector3(x,height(x,z+2),z+2);var d:=Vector3(x+2,height(x+2,z+2),z+2)
			vertices.append_array([a,b,c,b,d,c])
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1
	var receiver_arrays:Array=[];receiver_arrays.resize(Mesh.ARRAY_MAX);receiver_arrays[Mesh.ARRAY_VERTEX]=vertices
	var receiver_mesh:=ArrayMesh.new();receiver_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,receiver_arrays)
	var collider:=CollisionShape3D.new();collider.shape=receiver_mesh.create_trimesh_shape();floor_body.add_child(collider);stage.add_child(floor_body)
	camera=Camera3D.new();camera.keep_aspect=Camera3D.KEEP_HEIGHT;camera.fov=CinematicLens.fov_for_mm(24.0);camera.near=.08;stage.add_child(camera);camera.make_current()
	var center:=parse_vec(raw.initial.position);camera.global_position=Vector3(-12.0,466.6962,-7.5);camera.look_at(center)
	var rig:=SkateCameraRig.new();rig.resume(camera,true)
	var radius:=2.0145;var width:=1.495;var frames:Array=[];var full:=0;var min_horizontal:=INF;var min_eye:=INF;var cuts:=0
	await physics_frame
	# Render clock fixed30fps in the actual recorded run; four physics
	# steps per camera frame; sample actual body rows at those boundaries.
	for i in range(0,80,4):
		var row:Dictionary=raw.rows[i];center=parse_vec(row.position);var velocity:=parse_vec(row.velocity)
		await physics_frame
		rig.step(camera,center,velocity,1.0/30.0,null,height,false,radius)
		camera.fov=CinematicLens.fov_for_mm(18.0)
		var fit:=Fit.projected(camera,center,Basis.IDENTITY,radius,width)
		var eye:=rig.snapshot();full+=int(fit.full);min_horizontal=minf(min_horizontal,float(eye.horizontal_m));min_eye=minf(min_eye,float(eye.ground_eye_m));cuts=int(eye.emergency_cuts)
		frames.append({"recorded_tick":i,"horizontal_m":eye.horizontal_m,"eye_m":eye.ground_eye_m,"full":fit.full,"bounds":str(fit.bounds),"strategy":eye.strategy,"sphere_clear":eye.camera_sphere_clear,"camera":LabTrace.vec(camera.global_position)})
	print("SKATE RAW REPLAY ",JSON.stringify({"source":"actual recorded legal 4700kg Highland body rows, diagnostic replay","frames":frames,"full":full,"min_horizontal_m":min_horizontal,"min_eye_m":min_eye,"emergency_cuts":cuts}))
	quit()
