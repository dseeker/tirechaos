extends SceneTree
## Actual game CameraSubjectVisibility fixture; synthetic static geometry and
## existing MountainWorld height query, not a public game run.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func sphere_clear(camera:Camera3D,p:Vector3)->bool:
	var sphere:=SphereShape3D.new();sphere.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,p);q.collision_mask=1
	return camera.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func run()->void:
	var world:=MountainWorld.new();root.add_child(world);world.add_child(world.targets);world.add_child(world.debris)
	world.exposure=CameraAttributesPhysical.new()
	var camera:=DescentCamera.new();root.add_child(camera);camera.make_current()
	camera.subject_radius=.5
	var eye:=Vector3(0,world.surface_fx_height(0,0)+.45,0)
	var subject:=Vector3(-4,world.surface_fx_height(-4,0)+.5,0)
	camera.global_position=eye;camera.look_at(subject)
	# Actual subject LOS remains clear on z=0. A small protrusion near the
	# final height is outside the ray but within the real 16cm eye sphere.
	var post_height:=world.surface_fx_height(0,0)+.655
	var body:=StaticBody3D.new();body.position=Vector3(0,post_height,.13);body.collision_layer=1
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.05,.05,.05);shape.shape=box;body.add_child(shape);root.add_child(body)
	await ticks(4)
	var before:=sphere_clear(camera,camera.global_position)
	var plugin_requested:=CameramanFormationBackend.requested(camera)
	var formation:=FormationDrone.new();formation.last_subject=subject
	if plugin_requested:
		formation.cameraman.offset(camera,subject,Vector3.ZERO,0.,0.,3.0,8.0,1.0/120.0)
		var verified:=formation.cameraman.safe_travel(camera,eye,eye,world.height,.45)
		formation.backend_active=verified.is_finite() and sphere_clear(camera,verified)
	var corrected:=camera.ensure_subject_visible(world,subject,.5,formation)
	var after:=sphere_clear(camera,camera.global_position)
	print("FINAL_EYE actual before=",eye," after=",camera.global_position," corrected=",corrected," independent sphere before=",before," after=",after," guard=",camera.visibility_last)
	var fixture_valid:bool=before and corrected and bool(camera.visibility_last.get("clear",false))
	print(("PASS " if fixture_valid else "FAIL ")+"actual game LOS guard took real ground-margin correction")
	var safety_ok:=after if plugin_requested else not after
	print(("PASS " if safety_ok else "FAIL ")+("actual optional final eye remains independently sphere clear" if plugin_requested else "explicit-negative legacy retains original LOS-only correction"))
	print("FINAL_EYE_SAFETY actual plugin=",plugin_requested," snapshot=",formation.snapshot())
	var unresolved_ok:=true
	if plugin_requested:
		# An impossible bounded final eye must remain explicitly unresolved;
		# the legacy ray can report clear from inside Jolt geometry.
		body.queue_free();await ticks(3)
		var enclosure:=StaticBody3D.new();enclosure.position=Vector3(0,post_height,0);enclosure.collision_layer=1
		var es:=CollisionShape3D.new();var eb:=BoxShape3D.new();eb.size=Vector3(100,100,100);es.shape=eb;enclosure.add_child(es);root.add_child(enclosure)
		camera.global_position=eye;await ticks(3)
		formation.backend_active=false;formation.camera_safety_rejected=true
		camera.ensure_subject_visible(world,subject,.5,formation)
		unresolved_ok=formation.camera_safety_rejected and not bool(camera.visibility_last.clear) and camera.global_position==eye and not sphere_clear(camera,camera.global_position)
		print(("PASS " if unresolved_ok else "FAIL ")+"impossible final eye held finite and explicitly unresolved, never falsely clear")
		print("FINAL_EYE_UNRESOLVED actual=",camera.global_position," visibility=",camera.visibility_last," formation=",formation.snapshot())
	quit(0 if fixture_valid and safety_ok and unresolved_ok else 1)
