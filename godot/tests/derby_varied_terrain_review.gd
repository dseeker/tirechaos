extends SceneTree
## Actual first-course recordless review; never teleports, steers,
## seeds velocity, injects a score or alters any rigidbody after launch.
var game:AdvancedTireTrials
var checks:=0
var failures:=0
var results:Array=[]
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ray(x:float,z:float)->Variant:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,150,z),Vector3(x,-15,z),1)
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else hit.position.y
func inspect_course()->void:
	var body:StaticBody3D=game.world_node.get_node_or_null("PhysicalCourse")
	check(game._derby_varied() and game._course_revision()==4 and game.choice.recordless(),"stage 1 explicitly revision 4 and recordless")
	check(game.course_len==650.0 and game.course_width==34.0 and game.goal.x==650.0 and game.physical_course_tiles==5 and game.physical_course_triangles==45492,"real widened full first course; 1m collision tiles")
	check(game.world_node.find_children("*","CollisionObject3D",true,false).size()==1 and body.get_child_count()==5,"only original course collider; no wall/side props/hidden force rails")
	var faces:=0;var shapes_valid:=true
	for c in body.get_children():
		if not c is CollisionShape3D or not c.shape is ConcavePolygonShape3D:shapes_valid=false;continue
		faces+=c.shape.get_faces().size()/3
	check(shapes_valid and faces==game.physical_course_triangles,"actual concave Jolt triangles match real tiled source")
	var err:=0.0;var probes:=0;var missed:=0
	for x in [24.0,56.0,143.0,247.0,396.0,579.0]:
		for l in [-10.0,-5.0,0.0,5.0,10.0]:
			var z:float=game._course_center(x)+l;var h:Variant=ray(x,z)
			if h==null or not is_finite(h):missed+=1
			else:err=maxf(err,absf(float(h)-game._height(x,z)));probes+=1
		if ray(x,game._course_center(x)+18.5)!=null or ray(x,game._course_center(x)-18.5)!=null:missed+=1
	check(probes==30 and missed==0 and err<.21,"30 actual height rays, open outside edges, real uneven visible terrain geometry")
	check(DerbyVariedTerrain.relief(56,7.8,650.0)-DerbyVariedTerrain.relief(56,0,650.0)>.75,"real substantial lateral terrain contrast")
	check(game.angle_slider.min_value==-35.0 and game.angle_slider.max_value==35.0 and game.power_slider.min_value==2.0 and game.power==2.0 and game.aim==0.0,"ordinary launch controls unchanged and do not auto-solve")
	print("DERBY TERRAIN ACTUAL ",JSON.stringify({"triangles":faces,"tiles":game.physical_course_tiles,"width":game.course_width,"height_probes":probes,"max_ray_error_m":err,"outside_misses":missed}))
func shoot(setup:Vector3)->Dictionary:
	game._reset();await ticks(4)
	game.power_slider.value=setup.x;game.angle_slider.value=setup.y;game.offset_slider.value=setup.z
	check(absf(game.aim-setup.y)<.26 and absf(game.power-setup.x)<.26 and absf(game.offset-setup.z)<.06,"true chosen power/aim/offset accepted")
	root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;game._unhandled_key_input(e)
	check(game.state==AdvancedTireTrials.State.RUNNING,"public Space launches actual rigid tire")
	if game.state!=AdvancedTireTrials.State.RUNNING:return {}
	var points:Array=[];var next_x:=10.0;var max_lateral:=0.0;var max_rough:=0.0;var max_offset:=0.0;var finite:=true;var contact_frames:=0;var total_frames:=0;var air_streak:=0;var air_max:=0
	var physical:=game.world_node.get_node("PhysicalCourse")
	for i in ceili(game.course_limit*120)+1200:
		await physics_frame
		if not is_instance_valid(game.tire):break
		var p:=game.tire.position;var lateral:=p.z-game._course_center(p.x);max_lateral=maxf(max_lateral,absf(lateral));max_rough=maxf(max_rough,game.derby_rough_load)
		if not p.is_finite() or not game.tire.linear_velocity.is_finite():finite=false
		for body in game.passenger:
			if not body.position.is_finite():finite=false
			max_offset=maxf(max_offset,body.position.distance_to(p))
		if physical in game.tire.get_colliding_bodies():contact_frames+=1;air_streak=0
		else:air_streak+=1;air_max=maxi(air_max,air_streak)
		total_frames+=1
		if p.x>=next_x:points.append([p.x,p.y,p.z,lateral,game.dizzy,game.tire.linear_velocity.length(),game.elapsed]);next_x+=20.0
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	check(game.state==AdvancedTireTrials.State.RESULT and not game.last_result.is_empty(),"real natural terminal state")
	check(finite and max_offset<.65 and game.passenger.size()==7 and game.joints.size()==7,"actual articulated dummy remains finite and harnessed")
	# High-risk safety stop may happen while bouncing/airborne; require
	# witnessed real ground contact, but do not demand a sustained rolling
	# fraction from an intentionally failed ~2-second launch.
	check((contact_frames>0 if setup.x==14.0 else contact_frames>total_frames*.25 and contact_frames>30),"actual Jolt tire/course collider contact frames")
	var r:Dictionary={"setup":[setup.x,setup.y,setup.z],"result":game.last_result.duplicate(true),"max_lateral":max_lateral,"max_rough":max_rough,"dummy_max_offset":max_offset,"finite":finite,"contact_frames":contact_frames,"frames":total_frames,"longest_no_contact_s":float(air_max)/120.0,"path":points}
	print("DERBY REVIEW ACTUAL ",JSON.stringify(r));return r
func run()->void:
	check(not DerbyVariedTerrain.requested(PackedStringArray([])) and DerbyVariedTerrain.requested(PackedStringArray([DerbyVariedTerrain.FLAG])) and not DerbyVariedTerrain.requested(PackedStringArray([DerbyVariedTerrain.FLAG,DerbyVariedTerrain.NEGATIVE])) and DerbyVariedTerrain.requested(PackedStringArray([]),true,false) and not DerbyVariedTerrain.requested(PackedStringArray([]),true,true),"independent default/active/negative flag and Web source selection")
	var record_path:="user://tire_trials_records.cfg";var existed:=FileAccess.file_exists(record_path);var before:=FileAccess.get_file_as_bytes(record_path) if existed else PackedByteArray()
	game=load("res://scenes/dizzy_derby.tscn").instantiate();root.add_child(game);await ticks(4)
	if game.world_node.get_node_or_null("PhysicalCourse")==null:push_error("missing physical course");quit(2);return
	inspect_course()
	for setup in [Vector3(9,0,0),Vector3(9,5,1.3),Vector3(9,-5,-1.3),Vector3(10.75,4,.8),Vector3(14,0,0)]:
		var r:=await shoot(setup);if r.is_empty():quit(2);return
		results.append(r)
		if setup.x==9.0:
			var o:Dictionary=r.result
			check(o.success and not o.safety_stop and o.distance_m>=650 and o.duration_s>80 and o.reached_section==6 and o.peak_dizzy>10 and o.peak_dizzy<75 and o.spins>=75,"natural complete varied route with gradual nonzero measured dizziness")
		if setup.x==14.0:check(r.result.safety_stop and not r.result.success and r.result.dizzy>=75 and r.result.duration_s>1.3,"genuine over-speed safety failure (not instant injected stop)")
	var mid:Dictionary=results[3].result;var center:Dictionary=results[0].result
	check(mid.peak_dizzy>center.peak_dizzy+4.0,"chosen medium-risk power generates higher measured physical risk")
	check(results[1].max_lateral>results[0].max_lateral+3 and results[2].max_lateral>results[0].max_lateral+3,"opposite legal launch directions have substantively different actual lateral routes")
	check(results[1].path[0][3]>1.0 and results[2].path[0][3]<-1.0,"actual opposite initial routes, no scripted steering")
	check(FileAccess.file_exists(record_path)==existed and (not existed or FileAccess.get_file_as_bytes(record_path)==before),"all experimental runs leave prior normal record bytes untouched")
	print("DERBY VARIED TERRAIN REVIEW %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
