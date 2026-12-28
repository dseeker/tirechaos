extends SceneTree
# Test-only physical feasibility. No production runtime imports proxy.
const Art=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
const Dents=preload("res://scripts/swiss/swiss_barrel_dent_body.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const Proxy=preload("res://tests/swiss_barrel_physical_proxy_feasibility.gd")
var checks:=0
var bad:=0
var swap_result:Dictionary={}
var _shot_end_frame:=0
const CONSERVATION_BOUND:=.0002
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w)
	var field:=SwissTargetField.new();field.world=w;field.visual=true;root.add_child(field)
	var spec:Dictionary={}
	for p in [Vector2.ZERO,Vector2(70,50),Vector2(-30,-90),Vector2(250,250)]:
		var candidate:={"id":"QA-AUTHENTIC-BARREL","category":"resort_barrel","radius":.65,"mass":14.0,"position":p}
		if not Art.plan(candidate,w).is_empty():spec=candidate;break
	var body:=field._spawn(spec);var source:=Art.source();var shell:MeshInstance3D=body.get_node("BarrelSourceMesh")
	var sh:CollisionShape3D=body.get_node("BarrelSourceHull")
	var initial_shape:Shape3D=sh.shape
	var shape_points:PackedVector3Array=sh.shape.points
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	body.position=Vector3(0,20,0);body.freeze=false;body.gravity_scale=0.0
	for i in 12:await physics_frame
	var first:=await shot(body,stage,Vector3.RIGHT)
	check(body.dents.size()==1 and stage.physical_hits==1 and stage.stage_score==440 and sh.shape==initial_shape and sh.shape.points==shape_points,"first real solved contact retains source hull and unique score")
	print("BARREL_PHYSICAL_FIRST ",JSON.stringify(first))
	var faces:=shell.mesh.get_faces();var visible:=PackedVector3Array();var center:Vector3=source.center
	for p in faces:visible.append(p-center)
	var scale:float=body.get_meta("barrel_source_scale")
	var start:=Time.get_ticks_usec();var proxy:=Proxy.build(source,visible,body.dents,scale);var elapsed:=Time.get_ticks_usec()-start
	check(not proxy.is_empty() and proxy.changed>0 and proxy.max_clip_m>=Proxy.MIN_CLIP_M,"actual dented source yields conservative inward convex slab clips")
	if proxy.is_empty():stage.free();quit(1);return
	var timings:=[elapsed]
	for i in 2:
		start=Time.get_ticks_usec();var again:=Proxy.build(source,visible,body.dents,scale);timings.append(Time.get_ticks_usec()-start)
		check(again==proxy,"exact deterministic resource geometry rerun")
	var all_points:=PackedVector3Array();var total:=0;var outside:=0.;var gap:=0.
	var old:=0.
	var source_planes:=Proxy.source_faces(source)
	for i in proxy.bands.size():
		var band:Dictionary=proxy.bands[i];var pts:PackedVector3Array=band.points;total+=pts.size();all_points.append_array(pts)
		if i>0:gap=maxf(gap,float(band.bottom)-old)
		old=band.top
		for p in pts:
			var q:=p/scale
			for face in source_planes:
				var n:Vector3=(face[1]-face[0]).cross(face[2]-face[0]).normalized()
				outside=maxf(outside,n.dot(q-face[0])*scale)
		for clip in band.clips:check(float(clip.support)>=float(clip.visual_support),"physical support remains outside actual visible triangle support")
	check(outside<.000003 and gap<=0. and proxy.bands.size()==8,"all actual convex points inside original source envelope, no axial support gaps")
	var support_proof:=verify_visible_support(source,visible,proxy,scale)
	check(support_proof.passed,"independent direct triangle clipping covers all actual visual points against exact original hull and every slab plane")
	print("BARREL_PHYSICAL_SUPPORT ",JSON.stringify(support_proof))
	print("BARREL_PHYSICAL_RESOURCE ",JSON.stringify({"changed":proxy.changed,"max_clip_m":proxy.max_clip_m,"overlap_m":proxy.overlap_m,"outside_m":outside,"gap_m":gap,"points":total,"timings_usec":timings,"bands":proxy.bands.size()}))
	var origin:=static_shape(Vector3(0,-10,0),16,[shape_points])
	var segmented_shapes:Array=[]
	for band in proxy.bands:segmented_shapes.append(band.points)
	var segmented:=static_shape(Vector3(5,-10,0),32,segmented_shapes)
	var united:=static_shape(Vector3(10,-10,0),64,[all_points])
	for i in 3:await physics_frame
	var d:Dictionary=body.dents[0];var angle:=float(d.angle);var y:=float(d.y)*scale
	var orig_hit:=ray_radius(origin,angle,y,16);var dent_hit:=ray_radius(segmented,angle,y,32);var global_hit:=ray_radius(united,angle,y,64)
	check(orig_hit>0. and dent_hit>0. and global_hit>0. and orig_hit-dent_hit>=.003 and global_hit-dent_hit>=.002,"actual Jolt rays see local concavity that global convex hull cannot represent")
	var seam_missing:=0;var expanded:=0.;var unaffected:=0.
	for i in range(1,8):
		var seam:float=(float(proxy.bands[i-1].top)+float(proxy.bands[i].bottom))*.5
		for offset in [-.002,0.,.002]:
			for a in 16:
				var theta:=TAU*float(a)/16.
				var h0:=ray_radius(origin,theta,seam+offset,16);var h1:=ray_radius(segmented,theta,seam+offset,32)
				if h0>0. and h1<0.:seam_missing+=1
				if h0>0. and h1>0.:expanded=maxf(expanded,h1-h0)
	for a in 16:
		var theta:=TAU*float(a)/16.
		for height in [float(proxy.bands[0].bottom)+.002,float(proxy.bands[-1].top)-.002]:
			var h0:=ray_radius(origin,theta,height,16);var h1:=ray_radius(segmented,theta,height,32)
			if h0>0. and h1>0.:unaffected=maxf(unaffected,absf(h1-h0))
			elif h0>0.:seam_missing+=1
	check(seam_missing==0 and expanded<.002 and unaffected<.002,"336 actual Jolt seam rays plus protected rim rays show no support holes or enlarged collision")
	print("BARREL_PHYSICAL_RAYS ",JSON.stringify({"original_m":orig_hit,"dent_m":dent_hit,"global_hull_m":global_hit,"physical_indent_m":orig_hit-dent_hit,"global_refills_m":global_hit-dent_hit,"seam_missing":seam_missing,"max_expanded_m":expanded,"protected_rim_max_difference_m":unaffected}))
	var visual_hit:=visual_radius(visible,scale,angle,y)
	check(visual_hit>0. and dent_hit>=visual_hit-.001,"actual concave collider remains outside local rendered source shell ray")
	print("BARREL_PHYSICAL_VISIBLE ",JSON.stringify({"visible_m":visual_hit,"collider_m":dent_hit,"safety_backing_m":dent_hit-visual_hit}))
	# Test-only deferred replacement on this moving real hit body. Never
	# imported by production. Control exercises same timing with old hull.
	var replace:bool="--feasibility-no-replace" not in OS.get_cmdline_user_args()
	var swap_frame:=_shot_end_frame+8
	while Engine.get_physics_frames()<swap_frame:await physics_frame
	check(Engine.get_physics_frames()==swap_frame,"control and active use fixed actual physics frame for deferred swap")
	install_proxy.call_deferred(body,proxy,replace)
	await process_frame
	check(not swap_result.is_empty(),"deferred main-thread shape transaction returned")
	check(swap_result.get("pose_unchanged",false) and swap_result.get("mass_unchanged",false) and swap_result.get("velocities_unchanged",false),"deferred replacement never writes or changes motion/pose/mass")
	if replace:check(swap_result.get("passed",false),"actual replacement local inertia and angular energy/momentum within strict 0.02% bound")
	var second_frame:=swap_frame+8
	while Engine.get_physics_frames()<second_frame:await physics_frame
	check(Engine.get_physics_frames()==second_frame,"control and active use fixed following physics frame")
	var state:=PhysicsServer3D.body_get_direct_state(body.get_rid());var current:=inertia_local(state)
	var original:Basis=swap_result.original_tensor
	var errors:=conservation(original,current,state.transform.basis.inverse()*state.angular_velocity)
	check(float(errors.tensor)<CONSERVATION_BOUND and float(errors.momentum)<CONSERVATION_BOUND and float(errors.energy)<CONSERVATION_BOUND,"actual following solver state remains below strict conservation bounds")
	print("BARREL_PHYSICAL_SWAP ",JSON.stringify({"replace":replace,"immediate":swap_result.errors,"following":errors,"actual_inertia":str(current),"original_inertia":str(original),"pose_unchanged":swap_result.pose_unchanged,"velocities_unchanged":swap_result.velocities_unchanged,"shape_count":body.get_shape_owners().size(),"inertia_param":str(body.inertia),"mass":body.mass,"install_usec":swap_result.install_usec,"swap_frame":swap_result.frame,"second_frame":Engine.get_physics_frames(),"before_second_position":str(body.position),"before_second_velocity":str(body.linear_velocity),"before_second_spin":str(body.angular_velocity)}))
	var radial:=Vector3(cos(angle),0,sin(angle))
	var second:=await shot(body,stage,-radial,1.05)
	check(not second.strongest.is_empty() and stage.physical_hits==1 and stage.stage_score==440 and body.contacts.size()>=2,"real repeated impact on same dented body, no duplicate score")
	var latest:Dictionary=body.contacts.back();var hit:Vector3=latest.local
	var angle_diff:=absf(wrapf(atan2(hit.z,hit.x)-angle,-PI,PI))
	check(angle_diff<.45 and absf(hit.y-float(d.y))<.20,"actual repeated contact near original dent region")
	print("BARREL_PHYSICAL_SECOND ",JSON.stringify({"replace":replace,"record":second,"local":str(hit),"radial_m":Vector2(hit.x,hit.z).length()*scale,"angle_delta":angle_diff,"score":stage.stage_score,"hits":stage.physical_hits,"shape_count":body.get_shape_owners().size()}))
	# Rebuild from the actual repeated-hit visual mesh, not a synthetic
	# indentation. Test a second source revision only while tire is gone.
	var later_visible:=PackedVector3Array()
	for q in shell.mesh.get_faces():later_visible.append(q-center)
	var update_time:=Time.get_ticks_usec()
	var revised:=Proxy.build(source,later_visible,body.dents,scale)
	update_time=Time.get_ticks_usec()-update_time
	check(not revised.is_empty() and revised.max_clip_m>=Proxy.MIN_CLIP_M,"actual repeated hit yields valid bounded second source revision")
	if not revised.is_empty():
		var later_proof:=verify_visible_support(source,later_visible,revised,scale)
		check(later_proof.passed,"actual second revision independently covers deformed source triangles without outer envelope violation")
		print("BARREL_PHYSICAL_SUPPORT2 ",JSON.stringify(later_proof))
		var second_swap_frame:=_shot_end_frame+8
		while Engine.get_physics_frames()<second_swap_frame:await physics_frame
		install_proxy.call_deferred(body,revised,replace,original)
		await process_frame
		if replace:check(swap_result.passed and swap_result.pose_unchanged and swap_result.velocities_unchanged and swap_result.mass_unchanged,"actual second deferred revision preserves motion and strict original inertia bound")
		while Engine.get_physics_frames()<second_swap_frame+8:await physics_frame
		var later_state:=PhysicsServer3D.body_get_direct_state(body.get_rid())
		var later_errors:=conservation(original,inertia_local(later_state),later_state.transform.basis.inverse()*later_state.angular_velocity)
		check(float(later_errors.tensor)<CONSERVATION_BOUND and float(later_errors.momentum)<CONSERVATION_BOUND and float(later_errors.energy)<CONSERVATION_BOUND,"actual second revision remains below original tensor/angular energy/momentum bound")
		print("BARREL_PHYSICAL_REVISION2 ",JSON.stringify({"replace":replace,"patches":body.dents.size(),"changed_bands":revised.changed,"max_clip_m":revised.max_clip_m,"build_usec":update_time,"install_usec":swap_result.install_usec,"following":later_errors}))
	# Compact real ground-support test after the repeated moving impacts;
	# change only fixture environment gravity, no body pose/velocity edits.
	var floor:=StaticBody3D.new();floor.collision_layer=4;floor.collision_mask=2
	var floor_y:=body.position.y-2.0;floor.position=Vector3(body.position.x,floor_y-.5,body.position.z)
	var floor_collision:=CollisionShape3D.new();var floor_box:=BoxShape3D.new();floor_box.size=Vector3(80,1,80);floor_collision.shape=floor_box;floor.add_child(floor_collision);root.add_child(floor)
	body.gravity_scale=1.0;body.contact_monitor=true;body.max_contacts_reported=16
	var support_points:=PackedVector3Array()
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is ConvexPolygonShape3D:support_points.append_array(child.shape.points)
	var ground_ticks:=0;var min_support:=INF;var finite:=true
	for i in 300:
		await physics_frame
		finite=finite and body.position.is_finite() and body.linear_velocity.is_finite() and body.angular_velocity.is_finite()
		if body.get_colliding_bodies().has(floor):ground_ticks+=1
		for q in support_points:min_support=minf(min_support,(body.global_transform*q).y-floor_y)
	check(finite and ground_ticks>=15 and min_support>=-.035,"actual finite moving segmented body lands on floor with sustained solver support and no tunnel")
	print("BARREL_PHYSICAL_FLOOR ",JSON.stringify({"replace":replace,"ground_contact_ticks":ground_ticks,"min_support_m":min_support,"final_center_above_floor_m":body.position.y-floor_y,"final_speed_mps":body.linear_velocity.length(),"final_spin_rad_s":body.angular_velocity.length(),"finite":finite}))	# Measured serialized geometry batch replay, same actual source/dents
	# (not 8/32 live dynamic barrels). No additional world objects.
	if replace:
		var batch_one:=geometry_batch(source,visible,[d],scale)
		var batch_two:=geometry_batch(source,later_visible,body.dents,scale)
		check(batch_one.valid==40 and batch_two.valid==40,"actual one/two patch geometry replays succeed for both 8 and 32 workloads")
		print("BARREL_PHYSICAL_BATCH ",JSON.stringify({"one_patch":batch_one,"two_patch":batch_two}))

	stage.free()
	print("SWISS BARREL PHYSICAL FEASIBILITY QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)
func geometry_batch(src:Dictionary,visible:PackedVector3Array,patches:Array,scale:float)->Dictionary:
	var out:Dictionary={"valid":0,"patch_count":patches.size()}
	for n in [8,32]:
		var start:=Time.get_ticks_usec();var valid:=0;var points:=0
		for i in n:
			var result:=Proxy.build(src,visible,patches,scale)
			if result.is_empty():continue
			valid+=1
			for b in result.bands:points+=b.points.size()
		out[str(n)]={"elapsed_usec":Time.get_ticks_usec()-start,"valid":valid,"total_shape_points":points}
		out.valid+=valid
	return out
func verify_visible_support(src:Dictionary,visible:PackedVector3Array,proxy:Dictionary,scale:float)->Dictionary:
	# Independent direct polygon checks rather than cached support witnesses.
	var planes:=Proxy.source_faces(src)
	var unique:Dictionary={};var outside:=0.;var cached_error:=0.;var backing:=INF;var overlap:=INF
	for p in visible:unique[p]=true
	for band in proxy.bands:
		for p:Vector3 in band.points:unique[p/scale]=true
	for face in planes:
		var n:Vector3=(face[1]-face[0]).cross(face[2]-face[0]).normalized()
		for q:Vector3 in unique:outside=maxf(outside,n.dot(q-face[0])*scale)
	var previous_top:=-INF
	for band in proxy.bands:
		var bottom:=float(band.bottom)/scale;var top:=float(band.top)/scale
		if is_finite(previous_top):overlap=minf(overlap,previous_top-bottom*scale)
		previous_top=band.top
		for clip in band.clips:
			var dir:Vector3=clip.normal;var direct_support:=-INF
			for i in range(0,visible.size(),3):
				var a:=visible[i];var b:=visible[i+1];var c:=visible[i+2]
				if maxf(a.y,maxf(b.y,c.y))<bottom or minf(a.y,minf(b.y,c.y))>top:continue
				var tri:=PackedVector3Array([a,b,c])
				var p0:PackedVector3Array=Proxy.clip_poly(tri,Vector3.DOWN,-bottom,PackedVector3Array()).poly
				var p1:PackedVector3Array=Proxy.clip_poly(p0,Vector3.UP,top,PackedVector3Array()).poly
				direct_support=maxf(direct_support,Proxy.support(p1,dir))
			cached_error=maxf(cached_error,absf(direct_support-float(clip.visual_support))*scale)
			backing=minf(backing,(float(clip.support)-direct_support)*scale)
	return {"passed":outside<=.000003 and cached_error<=.000003 and backing>=-.000001 and overlap>=.002,"outside_m":outside,"cached_support_error_m":cached_error,"min_visual_backing_m":backing,"minimum_axial_overlap_m":overlap}
func visual_radius(faces:PackedVector3Array,scale:float,angle:float,y:float)->float:
	var rad:=Vector3(cos(angle),0,sin(angle));var base:=Vector3.UP*y
	var result:=-INF
	for i in range(0,faces.size(),3):
		var hit:Variant=Geometry3D.ray_intersects_triangle(base+rad*2.,-rad,faces[i]*scale,faces[i+1]*scale,faces[i+2]*scale)
		if hit is Vector3:result=maxf(result,(Vector3(hit)-base).dot(rad))
	return result
func inertia_local(state:PhysicsDirectBodyState3D)->Basis:
	var b:=state.transform.basis.orthonormalized()
	return (b.inverse()*state.inverse_inertia_tensor*b).inverse()
func tensor_norm(b:Basis)->float:return sqrt(b.x.length_squared()+b.y.length_squared()+b.z.length_squared())
func conservation(before:Basis,after:Basis,w:Vector3)->Dictionary:
	var lb:=before*w;var la:=after*w
	var eb:=.5*w.dot(lb);var ea:=.5*w.dot(la)
	return {"tensor":tensor_norm(Basis(after.x-before.x,after.y-before.y,after.z-before.z))/maxf(tensor_norm(before),.000001),"momentum":(la-lb).length()/maxf(lb.length(),.000001),"energy":absf(ea-eb)/maxf(absf(eb),.000001),"energy_before_j":eb,"energy_after_j":ea}
func install_proxy(body:RigidBody3D,proxy:Dictionary,replace:bool,reference:=Basis.IDENTITY)->void:
	var started:=Time.get_ticks_usec();var frame:=Engine.get_physics_frames()
	var direct:=PhysicsServer3D.body_get_direct_state(body.get_rid())
	var actual_before:=inertia_local(direct)
	var original:=actual_before if reference==Basis.IDENTITY else reference
	var previous_param:=body.inertia
	var pose:=body.global_transform;var v:=body.linear_velocity;var spin:=body.angular_velocity;var kg:=body.mass
	var diagonal:=Vector3(original.x.x,original.y.y,original.z.z)
	var w:=direct.transform.basis.inverse()*direct.angular_velocity
	var prediction:=conservation(original,Basis.from_scale(diagonal),w)
	var qualify:=float(prediction.tensor)<CONSERVATION_BOUND and float(prediction.momentum)<CONSERVATION_BOUND and float(prediction.energy)<CONSERVATION_BOUND
	var old:Array[CollisionShape3D]=[]
	for c in body.get_children():
		if c is CollisionShape3D:old.append(c)
	var replacements:Array[CollisionShape3D]=[]
	if replace and qualify:
		for band in proxy.bands:
			var c:=CollisionShape3D.new();var sh:=ConvexPolygonShape3D.new();sh.points=band.points;sh.margin=Proxy.MARGIN;c.shape=sh;c.set_meta("geographic_contact_material","metal");replacements.append(c)
		# Approximate original full inertia by measured local diagonal.
		# Only shape resources and explicit inertia change; no transforms,
		# velocities, torque/impulse or artificial energy correction.
		body.inertia=diagonal
		for c in replacements:body.add_child(c)
		for c in old:body.remove_child(c)
	var actual:=inertia_local(PhysicsServer3D.body_get_direct_state(body.get_rid()))
	var errors:=conservation(original,actual,w)
	var passed:=qualify and float(errors.tensor)<CONSERVATION_BOUND and float(errors.momentum)<CONSERVATION_BOUND and float(errors.energy)<CONSERVATION_BOUND
	if replace and qualify:
		if passed:
			for c in old:c.queue_free()
		else:
			for c in replacements:body.remove_child(c);c.queue_free()
			for c in old:body.add_child(c)
			body.inertia=previous_param
	swap_result={"original_tensor":original,"errors":errors,"passed":passed,"pose_unchanged":body.global_transform==pose,"velocities_unchanged":body.linear_velocity==v and body.angular_velocity==spin,"mass_unchanged":body.mass==kg,"install_usec":Time.get_ticks_usec()-started,"frame":frame}
func static_shape(pos:Vector3,layer:int,sets:Array)->StaticBody3D:
	var b:=StaticBody3D.new();b.position=pos;b.collision_layer=layer;b.collision_mask=0
	for pts:PackedVector3Array in sets:
		var c:=CollisionShape3D.new();var sh:=ConvexPolygonShape3D.new();sh.points=pts;sh.margin=Proxy.MARGIN;c.shape=sh;b.add_child(c)
	root.add_child(b);return b
func ray_radius(body:StaticBody3D,angle:float,y:float,layer:int)->float:
	var rad:=Vector3(cos(angle),0,sin(angle))
	var base:=body.position+Vector3.UP*y
	var query:=PhysicsRayQueryParameters3D.create(base+rad*2.,base,layer)
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():return -1.
	return (Vector3(hit.position)-base).dot(rad)
func shot(body:RigidBody3D,stage:Node,local_dir:Vector3,start_distance:=2.7)->Dictionary:
	var direction:Vector3=(body.basis*local_dir).normalized()
	var up:Vector3=body.basis.y
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16;tire.gravity_scale=0.;tire.collision_layer=1;tire.collision_mask=2;tire.continuous_cd=true
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width);shape.shape=cylinder;shape.rotation.x=PI/2;tire.add_child(shape)
	var actual:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		stage._solver_target_contact(hit_body,point,incoming,impulse)
		actual.append({"point":str(point),"incoming":str(incoming),"impulse":impulse})
	root.add_child(tire);stage.tire=tire
	tire.global_transform=Transform3D(Basis(direction,up,direction.cross(up)),body.position-direction*start_distance)
	tire.linear_velocity=direction*10.0+body.linear_velocity
	var peak:=0.
	for i in 65:
		await physics_frame
		stage._apply_target_hits()
		peak=maxf(peak,body.linear_velocity.length())
	var strongest:Dictionary={}
	for hit in actual:
		if strongest.is_empty() or float(hit.impulse)>float(strongest.impulse):strongest=hit
	var result:={"strongest":strongest,"manifolds":actual.size(),"peak":peak,"tire_position":str(tire.position),"tire_velocity":str(tire.linear_velocity),"barrel_position":str(body.position),"barrel_velocity":str(body.linear_velocity),"barrel_spin":str(body.angular_velocity)}
	_shot_end_frame=Engine.get_physics_frames()
	tire.everest_target_contact_sink=Callable();tire.queue_free();await process_frame
	return result
