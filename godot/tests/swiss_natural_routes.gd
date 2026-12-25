extends SceneTree
## R&D natural solver routes. Select authentic career tire dimensions/materials,
## no unlock, score, or profile writes; only allowable normal launch impulses.
var world:SwissTerrain
var tire:TireDeformableBody
var career:=CareerRuntime.new()
func _initialize()->void:call_deferred("run")
func run()->void:
	world=SwissTerrain.new();world.survey_detail_enabled="--swiss-survey-detail" in OS.get_cmdline_user_args();root.add_child(world);world.build()
	var args:=OS.get_cmdline_user_args()
	var id:String=args[0] if args.size()>0 else "tractor"
	career.selected_id=id
	var spec:=career.spec()
	var speed:=CareerLaunchProfile.speed_range(spec).y
	var headings:Array[float]=[20.,90.,160.,270.]
	if args.size()>1:headings=[float(args[1])]
	if args.size()>3:world.release_m=Vector2(float(args[2]),float(args[3]))
	var probe_seconds:=int(args[4]) if args.size()>4 else 420
	var results:Array[Dictionary]=[]
	for heading in headings:
		var launch:=world.summit_position();world.request_chunks(launch);launch=world.summit_position()
		var r:=float(spec.radius);var width:=float(spec.width)
		var a:=deg_to_rad(heading);var dir:=Vector3(sin(a),0,-cos(a));var axis:=Vector3.UP.cross(dir)
		var height:=launch.y+r
		for i in 13:
			var t:=lerpf(-PI*.5,PI*.5,float(i)/12.)
			for side in [-.5,-.25,0.,.25,.5]:
				var p:=launch+dir*r*sin(t)+axis*width*float(side)
				height=maxf(height,world.height(p.x,p.z)+r*cos(t))
		tire=TireDeformableBody.new();tire.mass=float(spec.mass);tire.inertia=CareerRuntime.ring_inertia(spec);tire.linear_damp=float(spec.linear_damp);tire.angular_damp=float(spec.angular_damp)
		tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=16;tire.collision_layer=4;tire.collision_mask=1;tire.deformation.configure(spec,0)
		var pm:=PhysicsMaterial.new();pm.friction=float(spec.friction);pm.bounce=float(spec.bounce);tire.physics_material_override=pm
		var sh:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=r;cylinder.height=width;sh.shape=cylinder;sh.rotation.x=PI/2;tire.add_child(sh)
		var contacts:=[0];tire.body_entered.connect(func(body):
			if body.is_in_group(SwissTerrain.COLLISION_GROUP):contacts[0]+=1)
		tire.position=Vector3(launch.x,height+.12,launch.z);tire.rotation.y=atan2(-dir.z,dir.x);root.add_child(tire)
		for i in 4:await physics_frame
		tire.freeze=false;tire.linear_velocity=dir*speed;tire.angular_velocity=axis*CareerLaunchProfile.launch_spin(speed,r)
		var steps:=0;var still:=0;var path:=0.0;var peak:=0.0;var maxdrop:=0.0;var last:=tire.position;var result:="PROBE LIMIT";var trajectory:Array[Vector2]=[]
		for i in probe_seconds*120:
			await physics_frame
			steps=i+1
			var p:=tire.position;var v:=tire.linear_velocity
			world.request_chunks(p,v)
			path+=p.distance_to(last);last=p;peak=maxf(peak,v.length());maxdrop=maxf(maxdrop,launch.y-p.y)
			if i%120==0:trajectory.append(Vector2(p.x,p.z))
			if not p.is_finite() or not v.is_finite() or world.outside_map(p):result="OFF MAP";break
			still=still+1 if v.length()<.45 and tire.angular_velocity.length()<1.0 else 0
			if still>=5*120:result="RESTED";break
		var p:=tire.position
		var row={"tire":id,"heading":heading,"release":[launch.x,launch.z],"speed_mps":speed,"end":result,"seconds":steps/120.,"path_m":path,"drop_m":maxdrop,"peak_mps":peak,"contacts":contacts[0],"valley":world.valley_tag(p),"end_xyz":[p.x,p.y,p.z],"peak_tiles":world.max_resident,"detail":world.detail_snapshot()}
		results.append(row);print("NATURAL ROUTE ",JSON.stringify(row)); print("TRACK ",JSON.stringify(trajectory));tire.freeze=true;tire.collision_layer=0;tire.queue_free()
		await physics_frame
	print("RESULTS ",JSON.stringify(results));quit()
