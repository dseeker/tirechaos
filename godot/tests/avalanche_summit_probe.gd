extends SceneTree
# Isolated actual 180m-wide excerpt from exact summit mesh, no scenery/props.
# Controlled unassisted rolling physics; full mode QA is separate.
const Summit=preload("res://scripts/storm_summit_terrain.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var world:=Node3D.new();root.add_child(world)
	var vertices:=PackedVector3Array()
	var ix:=PackedInt32Array()
	const Z0=-90.
	const NX=520
	const NZ=60
	for i in NX+1:
		for j in NZ+1:
			var x:float=Summit.X0+i*Summit.STEP
			var z:float=Z0+j*Summit.STEP
			vertices.append(Vector3(x,Summit.raw(x,z),z))
	for i in NX:
		for j in NZ:
			var a:=i*(NZ+1)+j;var b:=a+NZ+1
			ix.append_array(PackedInt32Array([a,b,a+1,b,b+1,a+1]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var ground:=StaticBody3D.new();ground.collision_layer=1;ground.collision_mask=0
	var mat:=PhysicsMaterial.new();mat.friction=.72;mat.bounce=.07;ground.physics_material_override=mat
	var c:=CollisionShape3D.new();c.shape=mesh.create_trimesh_shape();ground.add_child(c);world.add_child(ground)
	var tires:Array[RigidBody3D]=[]
	var air:Dictionary={};var tumble:Dictionary={};var arrived:Dictionary={}
	var peaks:=[0.,0.,0.]
	var max_clearance:=0.;var first_field:=-1.;var furthest:=Summit.LAUNCH_X
	var rng:=RandomNumberGenerator.new();rng.seed=71233
	for i in 12:
		var radius:float=[.32,.40,.48][i%3]
		var width:=radius*.65
		var b:=RigidBody3D.new();b.mass=20.*pow(radius/.4,2.)
		b.continuous_cd=true;b.contact_monitor=true;b.max_contacts_reported=6
		b.linear_damp=.035;b.angular_damp=.10;b.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;b.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;b.collision_layer=4;b.collision_mask=1|4
		var pm:=PhysicsMaterial.new();pm.friction=.72;pm.bounce=.32;b.physics_material_override=pm
		var shape:=CylinderShape3D.new();shape.radius=radius;shape.height=width
		var col:=CollisionShape3D.new();col.shape=shape;col.rotation.x=PI*.5;b.add_child(col)
		var x:float=Summit.LAUNCH_X
		var z:float=(float(i)-5.5)*4.2
		var angle:=atan2(Summit.height(x-1,z)-Summit.height(x+1,z),2.)
		b.transform=Transform3D(Basis(Vector3.UP,rng.randf_range(-.055,.055)),Vector3(x,Summit.height(x,z)+radius/cos(angle)+.19,z))
		world.add_child(b)
		var initial_speed:=rng.randf_range(3.,5.6)
		b.linear_velocity=Vector3(cos(angle),-sin(angle),rng.randf_range(-.08,.08)).normalized()*initial_speed
		b.angular_velocity=Vector3(0,0,-initial_speed/radius*rng.randf_range(.87,1.15))
		tires.append(b)
	await physics_frame
	var match_ok:=true
	for point in [Vector2(-850.37,-40.3),Vector2(-620.1,18.3),Vector2(-466.7,30.2),Vector2(-231.6,-40.4),Vector2(-70.2,15.3),Vector2(350.3,-24.4)]:
		var p:=Vector3(point.x,Summit.height(point.x,point.y),point.y)
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.,p-Vector3.UP*2.,1)
		var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
		match_ok=match_ok and not hit.is_empty() and absf(hit.position.y-p.y)<.03
	check(match_ok,"actual mesh Jolt ray heights match summit source")
	var wall_start:=Time.get_ticks_msec()
	for tick in 21600:
		await physics_frame
		if tick%6!=0:continue
		var elapsed:=float(tick)/120.
		for i in range(tires.size()):
			var b:=tires[i]
			if b.freeze:continue
			var p:=b.position
			if absf(p.z)>89. or p.x>599. or p.y<Summit.height(p.x,p.z)-18.:
				b.freeze=true;continue
			furthest=maxf(furthest,p.x)
			var section:=0 if p.x<-520. else (1 if p.x<0. else 2)
			peaks[section]=maxf(peaks[section],b.linear_velocity.length())
			if section==1:
				var radius:float=[.32,.40,.48][i%3]
				var axis:=absf(b.global_basis.z.normalized().y)
				var extent:=radius*sqrt(maxf(0.,1.-axis*axis))+radius*.325*axis
				var clearance:=p.y-Summit.height(p.x,p.z)-extent
				max_clearance=maxf(max_clearance,clearance)
				if axis>.65:tumble[i]=true
				if clearance>.8 and ground not in b.get_colliding_bodies():air[i]=true
			if p.x>=0.:
				arrived[i]=true
				if first_field<0.:first_field=elapsed
		if tick%2400==0:print("PROBE ",elapsed," furthest=",furthest," speeds=",peaks," airborne=",air.size()," tumble=",tumble.size()," arrived=",arrived.size())
		if tires.all(func(t):return t.freeze or t.sleeping):break
	print("SUMMIT PROBE "+JSON.stringify({"launch_y":Summit.height(Summit.LAUNCH_X,0),"field_y":Summit.height(0,0),"speed_peaks":peaks,"airborne":air.size(),"tumbled":tumble.size(),"arrivals":arrived.size(),"first_field_s":first_field,"furthest_x":furthest,"clearance_m":max_clearance,"wall_s":(Time.get_ticks_msec()-wall_start)/1000.}))
	check(peaks[0]>18.,"unassisted acceleration through first long slope")
	check(air.size()>0 and max_clearance>.8,"real airborne clearance on rough middle")
	check(tumble.size()>0,"actual steep tire axle tilt in rough geometry")
	check(arrived.size()>0 and first_field>20.,"physical unassisted traversal to lower field")
	print("SUMMIT PROBE QA %d assertions, %d failures"%[checks,bad])
	quit(1 if bad else 0)
