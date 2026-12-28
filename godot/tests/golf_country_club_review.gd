extends SceneTree
## Actual real Golf scene, not synthetic golf targets. Recordless explicit
## fixture visits three chapter styles after a real success/penalty. The
## production all-18-hole normal record test is run separately for each arm.
const Golf=preload("res://scripts/golf_country_club.gd")
var game:AdvancedTireTrials
var checks:=0
var failures:=0
var expected:=false
var witness:=Dictionary()
func _initialize()->void:call_deferred("_run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func hash_bytes(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func quat(q:Quaternion)->Array:return [q.x,q.y,q.z,q.w]
func shape_rows()->Array:
	var rows:Array=[]
	for body in game.world_node.find_children("*","CollisionObject3D",true,false):
		var shapes:Array=[]
		for child in body.get_children():
			if not child is CollisionShape3D:continue
			var shape:Shape3D=child.shape
			var data:Variant=null
			if shape is BoxShape3D:data=v3(shape.size)
			if shape is ConcavePolygonShape3D:data=hash_bytes(var_to_bytes(shape.get_faces()))
			shapes.append({"type":shape.get_class(),"position":v3(child.position),"rotation":quat(child.quaternion),"data":data})
		rows.append({"type":body.get_class(),"layer":body.collision_layer,"mask":body.collision_mask,"position":v3(body.position),"rotation":quat(body.quaternion),"shapes":shapes})
	return rows
func ray(x:float,z:float)->Variant:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,50,z),Vector3(x,-15,z),1)
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else v3(hit.position)
func actual_height(p:Vector2,points:PackedVector3Array,indices:PackedInt32Array)->float:
	for i in range(0,indices.size(),3):
		var a:=points[indices[i]];var b:=points[indices[i+1]];var c:=points[indices[i+2]]
		if p.x<minf(a.x,minf(b.x,c.x)) or p.x>maxf(a.x,maxf(b.x,c.x)) or p.y<minf(a.z,minf(b.z,c.z)) or p.y>maxf(a.z,maxf(b.z,c.z)):continue
		var q:=Vector2(a.x,a.z);var ab:=Vector2(b.x,b.z)-q;var ac:=Vector2(c.x,c.z)-q;var det:=ab.cross(ac)
		if absf(det)<.000001:continue
		var u:float=(p-q).cross(ac)/det;var v:float=ab.cross(p-q)/det
		if u>=-.00001 and v>=-.00001 and u+v<=1.00001:return a.y+(b.y-a.y)*u+(c.y-a.y)*v
	return NAN
func inspect_stage()->void:
	var label:="hole%02d"%(game.stage+1)
	var rect:=Rect2(-7.0,-game.course_width,game.course_len+10.0,game.course_width*2.0)
	var nx:=ceili(rect.size.x);var nz:=ceili(rect.size.y)
	var ground:MeshInstance3D=game.world_node.get_child(0)
	var physical:StaticBody3D=game.world_node.get_node("PhysicalCourse")
	var target:MeshInstance3D=game.world_node.get_child(2)
	var target_bounds:=target.mesh.get_aabb()
	var rays:Array=[]
	for p in [Vector2(-4,0),Vector2(game.goal.x,game.goal.z),Vector2(rect.get_center().x,0),Vector2(rect.end.x+2,0),Vector2(rect.get_center().x,rect.end.y+2),Vector2(rect.position.x-2,0)]:rays.append(ray(p.x,p.y))
	check(rays[0]!=null and rays[1]!=null and rays[2]!=null and rays[3]==null and rays[4]==null and rays[5]==null,label+" actual course rays unchanged inside and empty outside")
	check(absf(target_bounds.size.x-2.0*game.goal_radius)<.0001 and absf(target_bounds.size.z-2.0*game.goal_radius)<.0001,label+" actual visual green disc still equals scoring radius")
	check(game.angle_slider.min_value==-180.0 and game.angle_slider.max_value==180.0 and game.power_slider.min_value==2.0 and game.power==2.0 and game.aim==0.0,label+" actual precision controls neutral and 360-degree aim preserved")
	var hazard_centers:Array=[]
	for h in game.hazards:hazard_centers.append(v3(h))
	witness[label+"_stage"]={"stage":game.stage,"shape_rows":shape_rows(),"render_faces":hash_bytes(var_to_bytes(ground.mesh.get_faces())),"green_faces":hash_bytes(var_to_bytes(target.mesh.get_faces())),"green_radius":game.goal_radius,"lie":v3(game.lie),"goal":v3(game.goal),"hazards":hazard_centers,"par":game.par,"course_len":game.course_len,"course_width":game.course_width,"rays":rays,"ground_friction":physical.physics_material_override.friction,"ground_bounce":physical.physics_material_override.bounce,"power_min":game.power_slider.min_value,"power_max":game.power_slider.max_value,"angle_min":game.angle_slider.min_value,"angle_max":game.angle_slider.max_value}
	var context:=game.world_node.get_node_or_null(Golf.NODE_NAME)
	check(is_instance_valid(context)==expected,label+" optional scenery present only when requested")
	if not expected:return
	check(context.find_children("*","CollisionObject3D",true,false).is_empty() and context.find_children("*","CollisionShape3D",true,false).is_empty() and context.find_children("*","Area3D",true,false).is_empty(),label+" no new physics/triggers in scenic rough")
	var rough:MeshInstance3D=context.get_node("CountryClubRough")
	var turf:ShaderMaterial=ground.material_override;var green:ShaderMaterial=target.material_override;var rough_mat:ShaderMaterial=rough.material_override
	check((turf.shader==Golf.TURF_SHADER or (GolfHazardArt.enabled() and turf.shader==GolfHazardArt.EDGE_TURF)) and green.shader==Golf.TURF_SHADER and rough_mat.shader==Golf.TURF_SHADER and turf.get_shader_parameter("scan_color").resource_path=="res://assets/terrain/short_grass_albedo.jpg" and green.get_shader_parameter("scan_color").resource_path=="res://assets/terrain/short_grass_albedo.jpg" and rough_mat.get_shader_parameter("scan_color").resource_path=="res://assets/terrain/"+Golf.ROUGH_SCAN[Golf.theme(game.stage)]+"_albedo.jpg",label+" actual source fairway, distinct green and chapter rough resources")
	check(turf.get_shader_parameter("mow_strength")>green.get_shader_parameter("mow_strength") and green.get_shader_parameter("mow_strength")>0 and rough_mat.get_shader_parameter("mow_strength")==0.0,label+" subtle distinct visual cut/green/rough, not physical grip")
	check(context.get_meta("chapter")==Golf.THEMES[Golf.theme(game.stage)],label+" actual chapter-specific visual palette selected")
	var arr:=rough.mesh.surface_get_arrays(0);var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var inner:=0;var seam:=0;var max_h:=0.0;var max_n:=0.0;var max_uv:=0.0
	for i in pts.size():
		var p:=pts[i];var q:=Vector2(p.x,p.z);var d:=q.distance_to(Golf.edge(q,rect))
		if d<.00005:
			if q.x>rect.position.x+.001 and q.x<rect.end.x-.001 and q.y>rect.position.y+.001 and q.y<rect.end.y-.001:inner+=1
			seam+=1;max_h=maxf(max_h,absf(game._height(p.x,p.z)-p.y))
			var n:=Vector3(game._height(p.x-.1,p.z)-game._height(p.x+.1,p.z),.2,game._height(p.x,p.z-.1)-game._height(p.x,p.z+.1)).normalized()
			max_n=maxf(max_n,n.distance_to(normals[i]));max_uv=maxf(max_uv,(q/3.2).distance_to(uv[i]))
	var inner_triangles:=0
	for i in range(0,idx.size(),3):
		var p:Vector3=(pts[idx[i]]+pts[idx[i+1]]+pts[idx[i+2]])/3.0
		if p.x>rect.position.x and p.x<rect.end.x and p.z>rect.position.y and p.z<rect.end.y:inner_triangles+=1
	check(inner==0 and inner_triangles==0 and seam>=2*(nx+nz),label+" exact shared ring; no extra floor over legitimate playfield")
	check(max_h<.00005 and max_n<.0002 and max_uv<.00002,label+" actual geometry shared edge height/normal/UV continuity")
	check(idx.size()/3<10000 and rough.mesh.get_aabb().size.x>990 and rough.mesh.get_aabb().size.z>970,label+" bounded roughly 1km visual context <10k triangles")
	check(rough.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and rough.gi_mode==GeometryInstance3D.GI_MODE_DISABLED,label+" no extra rough shadow/GI interference")
	var total:=0;var bad:=0;var seat_error:=0.0
	for child in context.get_children():
		if not child is MultiMeshInstance3D:continue
		var poses:Array=child.get_meta("authored_poses",[]);var aabb:AABB=child.multimesh.mesh.get_aabb()
		if child.multimesh.instance_count!=poses.size() or child.multimesh.mesh.get_surface_count()==0 or child.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:bad+=1
		for pose:Transform3D in poses:
			var p:=Vector2(pose.origin.x,pose.origin.z);var s:=pose.basis.get_scale().y;var crown:=maxf(aabb.size.x,aabb.size.z)*s*.75
			if p.distance_to(Golf.edge(p,rect))-crown<4.99:bad+=1
			var actual:=actual_height(p,pts,idx)
			if not is_finite(actual):bad+=1
			else:seat_error=maxf(seat_error,absf(pose.origin.y+aabb.position.y*s-actual+.045))
		total+=poses.size()
	check(total==[24,22,24][Golf.theme(game.stage)] and bad==0 and seat_error<.0001,label+" real LOD2 trees outside, roots on actual rendered triangles")
	print("GOLF_SCENE_VISUAL ",JSON.stringify({"hole":game.stage+1,"theme":context.get_meta("chapter"),"triangles":idx.size()/3,"vertices":pts.size(),"seam":seam,"height_error":max_h,"normal_error":max_n,"uv_error":max_uv,"trees":total,"root_error_m":seat_error,"bounds":v3(rough.mesh.get_aabb().size)}))
func sample()->Dictionary:
	return {"tick":game.ticks,"position":v3(game.tire.position),"rotation":quat(game.tire.quaternion),"linear":v3(game.tire.linear_velocity),"angular":v3(game.tire.angular_velocity),"stroke":game.hole_strokes,"score":game.score,"reached":game.reached,"state":game.state}
func event_key(keycode:int)->void:
	var e:=InputEventKey.new();e.keycode=keycode;e.pressed=true;game._unhandled_key_input(e)
func shoot(p:float,h:float,label:String)->void:
	game.power_slider.value=p;game.angle_slider.value=h
	check(absf(angle_difference(deg_to_rad(game.aim),deg_to_rad(h)))<deg_to_rad(.26),label+" actual requested precision aim accepted")
	root.gui_release_focus()
	event_key(KEY_SPACE)
	check(game.state==AdvancedTireTrials.State.RUNNING and is_instance_valid(game.tire),label+" real public Space input launches rigid tire")
	var launch:Dictionary={"mass":game.tire.mass,"start":v3(game.tire.position),"velocity":v3(game.tire.linear_velocity),"spin":v3(game.tire.angular_velocity),"aim":game.aim,"power":game.power}
	var rows:Array=[];var last:=-1
	for i in 3000:
		await physics_frame
		if game.ticks>0 and game.ticks!=last and game.ticks%60==0:rows.append(sample());last=game.ticks
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	check(game.state==AdvancedTireTrials.State.RESULT and not rows.is_empty(),label+" natural real physics terminal with samples")
	witness[label+"_run"]={"launch":launch,"rows":rows,"terminal":sample(),"result":game.last_result.duplicate(true),"lie":v3(game.lie)}
func _run()->void:
	expected="--qa-expect-country-club" in OS.get_cmdline_user_args()
	check(not Golf.requested(PackedStringArray([])) and Golf.requested(PackedStringArray([Golf.FLAG])) and not Golf.requested(PackedStringArray([Golf.FLAG,Golf.NEGATIVE])) and Golf.requested(PackedStringArray([]),true,false) and not Golf.requested(PackedStringArray([]),true,true),"independent default/optional/negative flag and Web selection")
	game=load("res://scenes/tire_golf.tscn").instantiate();root.add_child(game);await ticks(5)
	check(game.choice.recordless(),"explicit QA capture fixture cannot write normal records")
	inspect_stage()
	var initial:=game.aim;event_key(KEY_RIGHT);check(game.aim==initial+.5,"actual public keyboard heading step retained")
	var heading:=rad_to_deg(atan2(game.goal.z-game.lie.z,game.goal.x-game.lie.x))
	await shoot(9.0,heading,"hole01")
	check(game.last_result.reached and game.hole_strokes==1 and game.score==125,"actual first-hole natural success under par")
	game.advance();await ticks(4);inspect_stage();var prev:=game.lie
	await shoot(14.0,35.0,"hole02-penalty")
	check(not game.last_result.reached and game.hole_strokes==2 and game.lie.is_equal_approx(prev) and game.score==125,"actual legal penalty restores lie and awards no points")
	for stage in [7,17]:
		# Explicit recordless visual/physics fixture, not career progression.
		game.stage=stage;game._build_stage();await ticks(5);inspect_stage()
		var d:=game.goal-game.lie;var p:=clampf(sqrt(Vector2(d.x,d.z).length()*2.7),3.0,13.75)
		await shoot(p,rad_to_deg(atan2(d.z,d.x)),"hole%02d-fixture"%(stage+1))
	print("GOLF_COUNTRY_CLUB_PHYSICAL ",JSON.stringify(witness,"",true,true))
	print("GOLF COUNTRY CLUB REVIEW %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
