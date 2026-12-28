extends SceneTree
# Controlled engineering fixture. Actual Jolt rigid-body releases from a
# 2.7km cliff and actual terrain contacts, NOT a DEM or an avalanche simulation.
const Director=preload("res://scripts/everest_scale_director.gd")
const Fit=preload("res://scripts/impact_framing.gd")
const HUD=preload("res://scripts/everest_telemetry_hud.gd")
class CliffFixture extends Node3D:
	signal cinematic_release(point:Vector3,downhill:Vector3,severity:float)
	func height(x:float,_z:float) -> float:
		return lerpf(3736.45,1000.0,clampf(x/4.0,0.0,1.0))
	func normal_at(x:float,z:float) -> Vector3:
		return Vector3(height(x-.2,z)-height(x+.2,z),.4,0).normalized()
	func altitude_m(y:float)->float:return y+5000.0
	func build() -> void:
		var faces:=PackedVector3Array()
		for interval in [Vector2(-800,0),Vector2(0,4),Vector2(4,2200)]:
			var a:=Vector3(interval.x,height(interval.x,0),-1000)
			var b:=Vector3(interval.y,height(interval.y,0),-1000)
			var c:=Vector3(interval.y,height(interval.y,0),1000)
			var d:=Vector3(interval.x,height(interval.x,0),1000)
			faces.append_array(PackedVector3Array([a,c,b,a,d,c]))
		var ground:=StaticBody3D.new()
		ground.collision_layer=1
		var collider:=CollisionShape3D.new()
		var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision=true
		collider.shape=shape
		ground.add_child(collider)
		add_child(ground)
var checks:=0
var failures:=0
var terrain:CliffFixture
var camera:Camera3D
var hud:CanvasLayer
var released:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func build_tire(mass:float,radius:float)->RigidBody3D:
	var tire:=RigidBody3D.new()
	tire.mass=mass
	tire.collision_layer=4
	tire.collision_mask=1
	tire.continuous_cd=true
	tire.contact_monitor=true
	tire.max_contacts_reported=8
	tire.can_sleep=false
	var solid:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=radius
	shape.height=radius*.65
	solid.shape=shape
	solid.rotation.x=PI*.5
	tire.add_child(solid)
	tire.position=Vector3(-8.0,3736.45+radius+.12,0.0)
	tire.freeze=true
	root.add_child(tire)
	return tire
func run()->void:
	var witness:Array=[];var physical_witness:Array=[]
	var optical_count:=0;var optical_safe:=0;var optical_full:=0;var max_mm:=0.0;var min_mm:=80.0;var min_f:=16.0;var max_f:=0.0
	# Near-collinear DEM headings formerly produced a Godot slerp axis
	# normalization error despite finite output. Assert the planar helper
	# remains unit length for tiny changes, reversals, and standstill.
	var heading:=Vector3.RIGHT
	var heading_ok:=true
	for i in 2000:
		var goal:=Vector3(cos(float(i)*.00001),0.0,sin(float(i)*.00001))
		if i==1000:goal=-heading
		elif i==1500:goal=Vector3.ZERO
		heading=Director.smooth_planar_heading(heading,goal,.031)
		heading_ok=heading_ok and heading.is_finite() and absf(heading.length()-1.0)<.00001 and absf(heading.y)<.000001
	check(heading_ok,"planar heading survives near-collinear changes, reversal and standstill")
	terrain=CliffFixture.new()
	root.add_child(terrain)
	terrain.build()
	camera=Director.new()
	root.add_child(camera)
	camera.current=true
	terrain.cinematic_release.connect(camera.snow_slab_release)
	hud=HUD.new()
	root.add_child(hud)
	await ticks(3)
	var variants:=[Vector2(.36,.18),Vector2(20.0,.4),Vector2(4700.0,2.0)]
	for spec in variants:
		var tire:=build_tire(spec.x,spec.y)
		await ticks(3)
		camera.configure(terrain,spec.y)
		check(camera.manual_view==0 and not camera.formation_enabled,"new independent tire begins with actual Auto selection")
		camera.track(terrain,tire,spec.y,1.0/120.0,false)
		check(camera.is_position_in_frustum(tire.global_position),"%.2fkg launch tire is framed"%spec.x)
		check(camera.attributes.frustum_far>=10000.0 and camera.attributes.frustum_near>=.079,"%.2fkg physical clip planes cover full mountain and avoid extreme near clip"%spec.x)
		camera.start_measurement(tire)
		released=false
		# This mock signal is causally tied to the real fixture floor contact
		# solely to test camera integration contract, not snow-slab mechanics.
		tire.body_entered.connect(func(_body:Node):
			if tire.global_position.y<1100.0 and not released:
				released=true
				terrain.cinematic_release.emit(tire.global_position-Vector3.UP*spec.y,Vector3.RIGHT,.8)
		)
		tire.freeze=false
		tire.linear_velocity=Vector3(26.0,0.0,1.0)
		tire.angular_velocity=Vector3(2.0,5.0,-26.0/spec.y)
		var total:=0
		var framed:=0
		var clear_camera:=0
		var finite_camera:=0
		var views:Dictionary={}
		var lowest_pixel_height:=10000.0
		var minimum_per_view:Dictionary={}
		var actual_guard_frames:=0
		var highest_speed:=0.0
		var max_ev_error:=0.0
		var after_release:=0
		var observed_slab:=false
		var formation_frames:=0
		var formation_framed:=0
		var formation_ahead:=-INF
		var formation_behind:=INF
		for i in 6000:
			# Actual C cycle is now Auto -> Formation -> Human-eye -> Skate
			# -> Auto. Do not assign enum/booleans directly. Hold formation
			# for exactly 15s, briefly exercise both manual airborne poses,
			# then return to automatic before the genuine floor signal.
			if i in [1000,2800,2812,2824]:camera.cycle_camera()
			await physics_frame
			camera.sample_physics(tire,1.0/120.0,true)
			camera.track(terrain,tire,spec.y,1.0/120.0,true)
			physical_witness.append([LabTrace.vec(tire.global_position),LabTrace.vec(tire.linear_velocity),LabTrace.vec(tire.angular_velocity),Engine.time_scale])
			witness.append([LabTrace.vec(camera.global_position),LabTrace.vec(camera.global_basis.x),LabTrace.vec(camera.global_basis.y),LabTrace.vec(camera.global_basis.z),camera.fov,camera.optic.focal_mm,camera.view])
			total+=1
			var p:=tire.global_position
			var d:Dictionary=camera.telemetry()
			highest_speed=maxf(highest_speed,float(d.speed_kmh))
			max_ev_error=maxf(max_ev_error,absf(float(d.lens.ev100)-float(d.lens.stage_ev100)))
			views[d.camera]=int(views.get(d.camera,0))+1
			if bool(d.visibility_guard_active):actual_guard_frames+=1
			if i==1000:check(camera.manual_view==1 and camera.formation_enabled and d.camera=="FORMATION DRONE","actual C enters Formation")
			if i==2800:check(camera.manual_view==2 and not camera.formation_enabled and d.camera=="DESCENT","actual C selects human-eye airborne safety")
			if i==2812:check(camera.manual_view==3 and not camera.formation_enabled and d.camera=="SKATE CAM","actual C selects manual Skate airborne safety")
			if i==2824:check(camera.manual_view==0 and not camera.formation_enabled and d.camera in ["AIRBORNE TUMBLE","CLIFF REVEAL","SKATE CAM"],"actual C returns to automatic cinematic director")
			if camera.formation_enabled:
				if d.lens.has("formation_optics"):
					optical_count+=1
					if d.lens.formation_optics.conservative_frame_safe:optical_safe+=1
					if Fit.projected(camera,p,tire.global_basis,spec.y,spec.y*.65).full:optical_full+=1
					max_mm=maxf(max_mm,float(d.lens.focal_mm));min_mm=minf(min_mm,float(d.lens.focal_mm));min_f=minf(min_f,float(d.lens.aperture_f));max_f=maxf(max_f,float(d.lens.aperture_f))
				formation_frames+=1
				if camera.is_position_in_frustum(p):formation_framed+=1
				formation_ahead=maxf(formation_ahead,float(d.formation.ahead_m))
				formation_behind=minf(formation_behind,float(d.formation.ahead_m))
			if camera.global_position.is_finite() and camera.global_transform.basis.is_finite():finite_camera+=1
			if camera.global_position.y>terrain.height(camera.global_position.x,camera.global_position.z)+.1:clear_camera+=1
			if camera.is_position_in_frustum(p):
				framed+=1
				var up:Vector3=camera.global_basis.y*spec.y
				var px:=camera.unproject_position(p+up).distance_to(camera.unproject_position(p-up))
				lowest_pixel_height=minf(lowest_pixel_height,px)
				minimum_per_view[d.camera]=minf(float(minimum_per_view.get(d.camera,10000.0)),px)
			if not released and d.slab_releases!=0:check(false,"phantom snow release")
			if released:
				after_release+=1
				observed_slab=observed_slab or d.camera=="SNOW SLAB RELEASE"
				if after_release>360:break
		var d:Dictionary=camera.telemetry()
		hud.refresh(d)
		print("ACTUAL Cliff physics mass=",spec.x," radius=",spec.y," frames=",total," framed=",framed," clear=",clear_camera," views=",JSON.stringify(views)," minimum projected diameter px=",lowest_pixel_height," per_view_min=",JSON.stringify(minimum_per_view)," actual_readability_guard_frames=",actual_guard_frames," max_speed_kmh=",highest_speed," telemetry=",JSON.stringify(d))
		check(total>1800 and d.max_drop_m>2500.0 and d.path_m>2500.0,"%.2fkg genuine 2.5km+ physical drop"%spec.x)
		check(framed>=total*.995 and finite_camera==total and clear_camera==total,"%.2fkg frustum, terrain clearance and finite camera throughout"%spec.x)
		check(lowest_pixel_height>2.0,"%.2fkg actual projected tire remains visible (no enlarged model)"%spec.x)
		check(actual_guard_frames>0 and d.visibility_guard_frames==actual_guard_frames,"%.2fkg actual extreme airborne readability exception used; ordinary choice unchanged"%spec.x)
		check(int(views.get("CLIFF REVEAL",0))>100 and int(views.get("AIRBORNE TUMBLE",0))>100,"%.2fkg alternates contextual and readable airborne angles"%spec.x)
		check(released and observed_slab and d.slab_releases==1 and d.camera!="SNOW SLAB RELEASE","%.2fkg causal fixture contact triggers then exits slab shot"%spec.x)
		print("EVEREST FORMATION mass=",spec.x," framed=",formation_framed,"/",formation_frames," ahead=",formation_ahead," behind=",formation_behind)
		check(formation_frames==1800 and formation_framed>=formation_frames*.98 and formation_ahead>0 and formation_behind<0,"%.2fkg manual formation real freefall, ahead/behind, framed"%spec.x)
		check(max_ev_error<.0002,"%.2fkg aperture transition retains stage EV"%spec.x)
		check(hud.numbers.text.contains(str(roundi(d.altitude_m))) and hud.motion.text.contains("km PATH"),"%.2fkg telemetry widget binds actual altitude and path"%spec.x)
		tire.queue_free()
		await ticks(3)
	var expected:=FormationOpticPolicy.FLAG in OS.get_cmdline_user_args() and not FormationOpticPolicy.OFF_FLAG in OS.get_cmdline_user_args()
	if expected:check(optical_count==5400 and optical_safe==5400 and optical_full>=5346 and min_mm<29.0 and max_mm>43.0 and min_f<5.5 and max_f>8.5,"actual Everest manual optical envelope/zoom/aperture across three real fixture carcasses")
	else:check(optical_count==0,"Everest negative/default has no optional optical state")
	print("EVEREST_OPTICS actual frames=",optical_count," safe=",optical_safe," full=",optical_full," mm=",min_mm,"..",max_mm," f=",min_f,"..",max_f)
	print("EVEREST_WITNESS physical=",JSON.stringify(physical_witness).sha256_text()," camera=",JSON.stringify(witness).sha256_text()," frames=",witness.size())
	print("EVEREST DIRECTOR QA ",checks," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
