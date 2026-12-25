extends SceneTree
## Controlled shoreline setup only; realistic SUV launch and actual solver
## traverse of four separate authored shallow geographic basins. Not a full
## summit route; no injected entry/exit or direct velocity correction.
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.build()
	var water:=SwissTarns.new();root.add_child(water);water.configure(w,false)
	var career:=CareerRuntime.new();career.selected_id="suv";var spec:=career.spec();var r:=float(spec.radius);var width:=float(spec.width);var speed:=CareerLaunchProfile.speed_range(spec).y
	var crossed:=0
	for i in w.ponds.size():
		water.reset()
		var site:Dictionary=w.ponds[i];var center:Vector2=site.center;var radius:=float(site.radius)
		# Actual shallow bank, 4m outside authored influence. Choose downhill
		# bank direction based solely on measured outside elevations.
		var a:=0.0;var best:=-INF
		for j in 8:
			var angle:=TAU*float(j)/8.;var d:=Vector2(cos(angle),sin(angle))
			var start:=center-d*(radius+4);var end:=center+d*(radius+4)
			var slope:=w.height(start.x,start.y)-w.height(end.x,end.y)
			if slope>best:best=slope;a=angle
		var d:=Vector2(cos(a),sin(a));var start:=center-d*(radius+4);var dir:=Vector3(d.x,0,d.y)
		var tire:=TireDeformableBody.new();tire.mass=float(spec.mass);tire.inertia=CareerRuntime.ring_inertia(spec);tire.linear_damp=float(spec.linear_damp);tire.angular_damp=float(spec.angular_damp);tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=16;tire.collision_layer=4;tire.collision_mask=1;tire.deformation.configure(spec,0)
		var material:=PhysicsMaterial.new();material.friction=float(spec.friction);material.bounce=float(spec.bounce);tire.physics_material_override=material
		var c:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=r;cyl.height=width;c.shape=cyl;c.rotation.x=PI/2;tire.add_child(c)
		var h:=w.height(start.x,start.y)+r
		for j in 13:
			var t:=lerpf(-PI*.5,PI*.5,float(j)/12)
			for side in [-.5,0.,.5]:
				var q:Vector2=start+d*r*sin(t)+Vector2(-d.y,d.x)*width*float(side);h=maxf(h,w.height(q.x,q.y)+r*cos(t))
		tire.position=Vector3(start.x,h+.12,start.y);tire.rotation.y=atan2(-dir.z,dir.x);root.add_child(tire);w.request_chunks(tire.position);await frames(4)
		tire.freeze=false;tire.linear_velocity=dir*speed;tire.angular_velocity=Vector3.UP.cross(dir)*CareerLaunchProfile.launch_spin(speed,r)
		var farthest:=-INF;var top:=0.0;var exit_count:=[0];var actual_skips:=[0]
		var on_exit:=func(_site,skip,_wet):exit_count[0]+=1;actual_skips[0]+=int(skip)
		water.exited.connect(on_exit)
		for j in 30*120:
			await physics_frame
			water.observe(tire,r,1./120.);top=maxf(top,tire.linear_velocity.length());farthest=maxf(farthest,(Vector2(tire.position.x,tire.position.z)-center).dot(d))
			if farthest>radius+5 and water.active_site<0:break
			if j>5*120 and tire.linear_velocity.length()<.10:break
		water.exited.disconnect(on_exit)
		var traversed:=farthest>radius*.85
		crossed+=int(traversed)
		print("TARN NATURAL ",JSON.stringify({"pond":i,"heading_deg":rad_to_deg(a),"peak_mps":top,"entries":water.water_entries,"exits":exit_count[0],"actual_upward_skips":actual_skips[0],"past_center_m":farthest,"radius_m":radius,"traversed":traversed}))
		check(water.visited.has(i) and water.water_entries>0 and tire.position.is_finite(),"pond %d actual resistive water contact"%i)
		check(actual_skips[0]==water.water_skips,"pond %d actual upward exit accounting"%i)
		tire.freeze=true;tire.collision_layer=0;tire.queue_free();await physics_frame
	check(crossed==4,"all four real tire releases traverse authored pond beds")
	print("SWISS TARNS QA %d assertions, %d failures; traversed=%d"%[tests,failed,crossed]);quit(failed)
