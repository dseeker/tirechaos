extends SceneTree
# Diagnostic camera-only refeed of actual recorded physical source rows.
# The frozen diagnostic body is explicitly posed from the original native
# trace; not a new game run, physical trajectory or score claim.
const Lane=preload("res://tests/trial_lane_visibility_fixture.gd")
var arena:Node3D
var lane:CollisionShape3D
var lips:Array[MeshInstance3D]=[]
var good:=0
var bad:=0
func ck(ok:bool,label:String)->void:
	if ok:good+=1
	else:bad+=1;printerr("FAIL ",label)
func _initialize()->void:call_deferred("run")
func vv(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func pose(a:Array)->Transform3D:return Transform3D(Basis(vv(a[1]),vv(a[2]),vv(a[3])),vv(a[0]))
func source_box(size:Vector3,pos:Vector3)->CollisionShape3D:
	var b:=StaticBody3D.new();arena.add_child(b);b.position=pos
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;shape.shape=box;b.add_child(shape)
	return shape
func ground(x:float,z:float)->float:return 0. if absf(z)<=3. and x>=-17. and x<=19. else -.37
func cylinder_framed(cam:Camera3D,body:RigidBody3D)->bool:
	var size:=cam.get_viewport().get_visible_rect().size
	for p in Lane.cylinder_points(body):
		if cam.is_position_behind(p) or not Rect2(.02,.02,.96,.96).has_point(cam.unproject_position(p)/size):return false
	return true
func stats()->Dictionary:return {"blocked_frames":0,"max_blocked_samples":0,"unframed":0,"unsafe_sphere":0,"emergency_cuts":0,"max_step_m":0.,"oversize_step":0,"supported_frames":0,"final_eye":0.}
func run()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/actual_trial_lane_early_trajectory.json"))
	root.size=Vector2i(1600,900)
	arena=Node3D.new();root.add_child(arena)
	lane=source_box(Vector3(36,.35,6),Vector3(1,-.175,0))
	source_box(Vector3(44,.3,16),Vector3(0,-.52,0))
	for side:float in [-1.,1.]:
		var part:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(38,.1,.085);part.mesh=box;arena.add_child(part);part.position=Vector3(1,.04,side*3.02);lips.append(part)
	for mode in ["bowling","curling"]:
		var source:Dictionary=data.modes[mode]
		var b:=RigidBody3D.new();b.freeze=true;arena.add_child(b)
		var shape:=CollisionShape3D.new();var cyl:=CylinderShape3D.new();cyl.radius=.4;cyl.height=.25;shape.shape=cyl;b.add_child(shape)
		if mode=="bowling":shape.rotation.x=PI/2.
		var old:=Camera3D.new();arena.add_child(old);old.global_transform=pose(source.ready_pose);old.fov=65.
		var next:=Camera3D.new();arena.add_child(next);next.global_transform=pose(source.ready_pose);next.fov=65.
		var stock:=SkateCameraRig.new();stock.resume(old)
		var candidate_active:=ExperimentalFeatures.runtime_requested(SkateCameraRig.HIGH_EYE_FEED_FLAG)
		var review:=SkateCameraRig.new();review.resume(next)
		var first:Dictionary=source.rows[0]
		review.begin_initial_high_eye_settle(next,ground,vv(first.body.pos),.4,false)
		ck((review.high_eye_settle_age>=0.)==candidate_active,"actual initial high eye scope "+mode)
		var exact_equal_rows:=0
		var feed_corrections:=0
		var actual_t20:Dictionary={}
		var results:Array[Dictionary]=[stats(),stats()]
		for row in source.rows:
			var w:Array=row.body.basis
			b.global_transform=Transform3D(Basis(vv(w[0]),vv(w[1]),vv(w[2])),vv(row.body.pos))
			# Wait for the real Jolt shape transform to reach the space.
			await physics_frame
			var heading:=vv(row.body.vel)
			for i in 2:
				var cam:Camera3D=old if i==0 else next
				var rig:SkateCameraRig=stock if i==0 else review
				var before:=cam.global_position
				cam.fov=SkateCameraRig.VERTICAL_FOV
				rig.step(cam,b.global_position,heading,1./120.,null,ground,bool(row.comfort),.4)
				var m:=Lane.measure(cam,cam.global_position,b,lips)
				var d:=before.distance_to(cam.global_position)
				var s:=results[i]
				s.blocked_frames+=int(not m.clear)
				s.max_blocked_samples=maxi(s.max_blocked_samples,m.lip_blocked+m.physical_blocked)
				s.unframed+=int(not cylinder_framed(cam,b))
				s.unsafe_sphere+=int(not bool(rig.last.get("camera_sphere_clear",false)))
				s.emergency_cuts=int(rig.last.get("emergency_cuts",0))
				s.max_step_m=maxf(s.max_step_m,d)
				s.oversize_step+=int(d>maxf(.14,(heading.length()+9.)/120.)+.16)
				s.supported_frames+=int(Lane.inside_lane(lane,cam.global_position,.22))
				s.final_eye=cam.global_position.y-ground(cam.global_position.x,cam.global_position.z)
				if i==1:
					var z:Dictionary=rig.last.get("high_eye_settle",{})
					if not z.is_empty() and z.original_feed_m>z.actual_feed_m:feed_corrections+=1
					if int(row.tick)==20:actual_t20={"step_m":d,"bound_m":maxf(.14,(heading.length()+9.)/120.)+.16,"receipt":rig.last}
			if old.global_transform==next.global_transform and old.fov==next.fov and stock.last==review.last:exact_equal_rows+=1
		print("ACTUAL_HIGH_EYE_REFEED ",mode," ",JSON.stringify({"candidate_active":candidate_active,"exact_stock_pose_rows":exact_equal_rows,"feed_corrections":feed_corrections,"stock":results[0],"candidate":results[1],"actual_t20":actual_t20}))
		ck(source.rows.size()==155,"actual recorded early source row count "+mode)
		if candidate_active:
			ck(results[1].unsafe_sphere==0 and results[1].emergency_cuts==0 and results[1].oversize_step==0,"actual replayed candidate camera collision/continuity "+mode)
			ck(results[1].unframed==0 and results[1].blocked_frames==0,"actual replayed full tire projected and external LOS "+mode)
			ck(absf(results[1].final_eye-SkateCameraRig.HANDHELD_EYE_M)<.08,"actual low ground-relative eye recovered "+mode)
			if mode=="bowling":ck(feed_corrections>0 and actual_t20.step_m<=actual_t20.bound_m and actual_t20.receipt.high_eye_settle.original_feed_m>actual_t20.receipt.high_eye_settle.actual_feed_m,"actual original Bowling inherited t20 excess cleared without bound change")
		else:
			ck(exact_equal_rows==155 and results[0]==results[1],"actual stock/negative exact camera replay parity "+mode)
		# Direct real camera helper scope controls; not normal gameplay.
		next.global_position=Vector3(-17.,2.8,4.)
		review.resume(next);review.begin_initial_high_eye_settle(next,ground,b.global_position,1.8,false)
		ck(review.high_eye_settle_age<0.,"giant not armed")
		review.begin_initial_high_eye_settle(next,ground,b.global_position,.4,true)
		ck(review.high_eye_settle_age<0.,"comfort not armed")
		next.global_position=Vector3(-15.,.68,0.)
		review.resume(next);review.begin_initial_high_eye_settle(next,ground,b.global_position,.4,false)
		ck(review.high_eye_settle_age<0.,"ordinary already grounded unchanged")
		old.free();next.free();b.free();await physics_frame
	ck(SkateCameraRig.high_eye_positive_feed(.3446324885,2.3484485,-.37,0.)==0.,"actual t20 high eye positive feed unnecessary")
	ck(SkateCameraRig.high_eye_positive_feed(.20,.68,0.,0.)==.20,"grounded full positive feed")
	ck(SkateCameraRig.high_eye_positive_feed(.20,2.35,0.,2.0)==.20,"new elevated physical ground full feed")
	ck(SkateCameraRig.high_eye_positive_feed(-.37,2.35,0.,-.37)==-.37,"descending feed unchanged")
	arena.free();print("SKATE_HIGH_EYE_RECORDED ",good,"/",good+bad)
	quit(1 if bad>0 else 0)
