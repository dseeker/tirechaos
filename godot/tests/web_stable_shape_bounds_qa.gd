extends SceneTree
## Actual Godot collision shapes and existing projected footprint.
## Frozen test body rotates around its true axle; real terrain rays remain.
const Shadow=preload("res://scripts/web_stable_ground_shadows.gd")
var checks:=0;var bad:=0
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame;await process_frame
func _initialize()->void:call_deferred("run")
func run()->void:
	var stage:=Node3D.new();root.add_child(stage)
	var camera:=Camera3D.new();camera.position=Vector3(0,5,8);stage.add_child(camera);camera.look_at(Vector3.ZERO);camera.make_current()
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-52,25,0);sun.shadow_enabled=true;stage.add_child(sun);Shadow.install(sun)
	var system:=sun.get_node_or_null("WebStableGroundShadows") as WebStableGroundShadows
	if system==null:check(false,"existing projected shadow path requested");quit(2);return
	var floor_body:=StaticBody3D.new();floor_body.position.y=-.25;floor_body.collision_layer=1
	var fc:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(28,.5,28);fc.shape=floor_shape;floor_body.add_child(fc);stage.add_child(floor_body)
	var tire:=RigidBody3D.new();tire.name="ActualTire";tire.position=Vector3(0,.35,0);tire.freeze=true;tire.collision_layer=4;tire.collision_mask=1
	var c:=CollisionShape3D.new();var sh:=CylinderShape3D.new();sh.radius=.35;sh.height=.225;c.shape=sh;c.rotation.x=PI*.5;tire.add_child(c);stage.add_child(tire)
	await frames(40)
	var index:int=system.active.get(tire.get_instance_id(),-1)
	check(index>=0 and system.slots[index].visual.visible,"existing actual caster shadow is visible")
	if index<0:quit(3);return
	var slot:Dictionary=system.slots[index]
	var min_x:=INF;var max_x:=0.0;var min_y:=INF;var max_y:=0.0;var min_area:=INF;var max_area:=0.0
	var mesh_min:=INF;var mesh_max:=0.0;var rows:Array=[];var all_visible:=true
	for i in range(17):
		tire.rotation.z=float(i)*PI/16.0
		# The capture is after actual physics-ground rays and mesh rebuild.
		await frames(5)
		var bounds:=system._body_aabb(tire);var ext:=bounds.size
		var fp:=system.footprint(bounds.get_center(),ext,0.0,sun.global_basis.z.normalized())
		var r:Vector2=fp.radii;var area:=r.x*r.y*PI
		var mesh_bounds:AABB=slot.mesh.get_aabb();var mx:=mesh_bounds.size.x
		min_x=minf(min_x,ext.x);max_x=maxf(max_x,ext.x);min_y=minf(min_y,ext.y);max_y=maxf(max_y,ext.y);min_area=minf(min_area,area);max_area=maxf(max_area,area)
		mesh_min=minf(mesh_min,mx);mesh_max=maxf(mesh_max,mx);all_visible=all_visible and slot.visual.visible
		rows.append([i,ext.x,ext.y,ext.z,area,mx,slot.visual.visible])
	print("SHAPE_SPIN_TRACE ",JSON.stringify(rows));print("SHAPE_SPIN_METRIC extent_x_ratio=",max_x/min_x," extent_y_ratio=",max_y/min_y," area_ratio=",max_area/min_area," mesh_x_ratio=",mesh_max/mesh_min)
	check(all_visible and system.peak_queries<=Shadow.MAX_QUERIES_PER_TICK,"real ground projection remains visible within existing budgets")
	# Baseline expected to expose false pulsing. Candidate will be verified separately.
	var stable:bool="--web-stable-shape-bounds" in OS.get_cmdline_user_args() and not "--no-web-stable-shape-bounds" in OS.get_cmdline_user_args()
	if stable:check(max_x/min_x<1.002 and max_y/min_y<1.002 and max_area/min_area<1.002 and mesh_max/mesh_min<1.005,"circular rolling shape and actual projected shadow remain invariant")
	else:check(max_x/min_x>1.40 and max_y/min_y>1.40 and max_area/min_area>1.35 and mesh_max/mesh_min>1.35,"reproduced legacy false shadow breathing on real circular tire spin")
	var fixed:Vector3=slot.visual.global_position;camera.position+=Vector3(.4,.1,.3);camera.look_at(Vector3.ZERO);await frames(12)
	check(slot.visual.global_position.is_equal_approx(fixed) and slot.visual.visible,"actual same caster world projection remains seated during moving camera")
	check(tire.get_child(0).shape==sh and tire.collision_layer==4 and tire.collision_mask==1,"physics shape and masks unchanged")
	# Support is measured in world axes independent of camera bearing. Sample
	# real transformed surface points across tilted primitive orientations.
	check(Shadow.oriented_bounds_requested(PackedStringArray(["--web-stable-shape-bounds"]),true) and not Shadow.oriented_bounds_requested(PackedStringArray(["--web-stable-shape-bounds"]),false) and not Shadow.oriented_bounds_requested(PackedStringArray(["--web-stable-shape-bounds","--no-web-stable-shape-bounds"]),true),"Compatibility-only explicit opt-in and negative precedence")
	var capsule:=CapsuleShape3D.new();capsule.radius=.27;capsule.height=1.1
	var sphere:=SphereShape3D.new();sphere.radius=.42
	var containment:=true;var tilted:=true
	for primitive in [sh,capsule,sphere]:
		for k in range(13):
			var pose:=Transform3D(Basis.from_euler(Vector3(.19*k,.31*k,.47*k)),Vector3(1.0,2.0,-3.0))
			var exact:=system._oriented_primitive_aabb(primitive,pose)
			var found:=AABB();var first:=true
			for lat_index in range(19):
				var lat:=PI*float(lat_index)/18.0
				for az_index in range(36):
					var az:=TAU*float(az_index)/36.0
					var r:float=primitive.radius
					var local:=Vector3(r*sin(lat)*cos(az),r*cos(lat),r*sin(lat)*sin(az))
					if primitive is CylinderShape3D:local=Vector3(r*cos(az),lerpf(-primitive.height*.5,primitive.height*.5,float(lat_index)/18.0),r*sin(az))
					elif primitive is CapsuleShape3D:local.y+=signf(local.y)*maxf(0.0,primitive.height*.5-r)
					var transformed:=pose*local
					containment=containment and exact.grow(.00001).has_point(transformed)
					if first:found=AABB(transformed,Vector3.ZERO);first=false
					else:found=found.expand(transformed)
			tilted=tilted and (exact.size-found.size).abs().length()<.017
	check(containment and tilted,"actual rotated cylinder/capsule/sphere support encloses independently sampled surfaces without inflated box")
	print("WEB SHAPE BOUNDS QA ",checks-bad,"/",checks);stage.queue_free();await process_frame;quit(bad)
