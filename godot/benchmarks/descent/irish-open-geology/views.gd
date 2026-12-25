extends SceneTree
# Actual MountainWorld at fixed cameras. Diagnostic views, not gameplay or
# image synthesis. Same authored terrain, launch-grade field, props and sky.
var world:MountainWorld
var camera:Camera3D
var output:=""
var failures:=0
var close:Vector2=Vector2.INF
func _initialize()->void:call_deferred("run")
func face(p:Vector2,target:Vector2,height_m:float,fov:float)->void:
	camera.position=Vector3(p.x,world.height(p.x,p.y)+height_m,p.y)
	camera.fov=fov
	camera.look_at(Vector3(target.x,world.height(target.x,target.y)+.21,target.y))
func snap(name:String)->void:
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var err:=img.save_png(output+"/"+name+".png")
	print("CAPTURE ",name," error=",err," size=",img.get_size())
	if err!=OK:failures+=1
func run()->void:
	if DisplayServer.get_name()=="headless":quit(1);return
	var args:=OS.get_cmdline_user_args()
	output="/tmp/irish-open-geology-views"
	for arg in args:
		if arg.begins_with("--out="):output=arg.trim_prefix("--out=")
		if arg.begins_with("--close="):
			var parts:=arg.trim_prefix("--close=").split(",")
			if parts.size()==2:close=Vector2(parts[0].to_float(),parts[1].to_float())
	DirAccess.make_dir_recursive_absolute(output)
	world=MountainWorld.new()
	root.add_child(world)
	world.build(0,false)
	camera=Camera3D.new();root.add_child(camera);camera.current=true;camera.far=1500
	if not WebProfile.compatibility():camera.attributes=world.exposure
	# Frame the exact previous cross-wall route locations.
	face(Vector2(24,-22),Vector2(70,-17),2.35,62.0)
	await snap("01-former-first-wall-flank")
	face(Vector2(51,21),Vector2(99,16),2.4,62.0)
	await snap("02-former-second-wall-flank")
	# Low world-space camera at a real partly buried new rock. The baseline
	# can be captured with the identical --close=x,z supplied by candidate.
	var field:Variant=world.get("irish_rock_field") if world.get_property_list().any(func(d):return d.name=="irish_rock_field") else null
	if not close.is_finite() and is_instance_valid(field):
		for r in field.records:
			if r.kind=="buried" and r.protrusion>.06 and r.protrusion<.09:
				close=Vector2(r.peak.x,r.peak.z);break
	if close.is_finite():
		print("CLOSE_POSE ",close.x,",",close.y)
		# Authentic child carcass scale reference, no physical run claim.
		var spec:=CareerTireArt.lookup("child_bike")
		var ref:=MeshInstance3D.new()
		ref.mesh=CareerTireArt.build(spec,192)
		ref.material_override=CareerTireArt.material(spec)
		var q:=close+Vector2(1.0,.48)
		ref.position=Vector3(q.x,world._lake_ground_height(q.x,q.y)+float(spec.radius),q.y)
		ref.rotation.y=PI/2
		world.add_child(ref)
		face(close+Vector2(-1.9,-1.0),close+Vector2(.6,.15),.53,54.)
		await snap("03-buried-stone-child-tire-scale")
	print("IRISH GEOLOGY VIEWS failures=",failures)
	quit(failures)
