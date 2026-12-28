extends SceneTree
# Compact actual Swiss source registration, one real physical terrain tile,
# actual finite field unpark, actual TireDeformableBody manifold and stage ledger.
# No full world build, public UI, rendered frame or audio audition.
const LogArt=preload("res://tests/swiss_fallen_log_feasibility.gd")
const Field=preload("res://tests/swiss_fallen_log_test_field.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
var good:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	good+=int(v);bad+=int(not v);print("PASS " if v else "FAIL ",s)
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func run()->void:
	var src:=LogArt.source()
	check(not src.is_empty() and src.hull.size()==180 and src.triangles.size()==1068 and src.mesh.get_faces().size()==10797,"exact actual imported CC0 3599-triangle trunk scan/180-point hull")
	if src.is_empty():quit(1);return
	var faces:PackedVector3Array=src.mesh.get_faces();var center:Vector3=src.center
	var support_error:=0.
	for i in 96:
		var y:=1.-2.*(float(i)+.5)/96.
		var dir:=Vector3(sqrt(1.-y*y)*cos(i*2.399963),y,sqrt(1.-y*y)*sin(i*2.399963))
		var source_max:=-INF;var hull_max:=-INF
		for q in faces:source_max=maxf(source_max,(q-center).dot(dir))
		for q:Vector3 in src.hull:hull_max=maxf(hull_max,q.dot(dir))
		support_error=maxf(support_error,absf(source_max-hull_max))
	check(support_error<=.00001,"96 genuine source/hull support directions agree")
	check(not LogArt.allowed(PackedStringArray([LogArt.FLAG]),true) and not LogArt.allowed(PackedStringArray([LogArt.FLAG,LogArt.NEGATIVE]),false),"platform/explicit negative gate fails closed (pure decision fixture, not Web export)")
	var w:=SwissTerrain.new();root.add_child(w)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		w.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var field:=Field.new();root.add_child(field)
	field.configure(w,true)
	var records:Array[String]=[];var marked:Array[String]=[];var unrelated:Dictionary={}
	for k in field.placements:
		for spec:Dictionary in field.placements[k]:
			records.append(JSON.stringify([spec.id,Vector2(spec.position).x,Vector2(spec.position).y,spec.category,spec.mass,spec.radius]))
			if spec.get("fallen_log_review",false):marked.append(spec.id)
			if unrelated.is_empty() and spec.category=="resort_barrel":unrelated=spec
	records.sort();marked.sort();var registry:="\n".join(records).sha256_text()
	check(records.size()==8976 and field.source_count==8976 and registry=="8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8","exact 8976 actual DEM-only source registration unchanged")
	var choices:=LogArt.choose(field.placements,w)
	var ids:Array[String]=[]
	for spec in choices:ids.append(spec.id)
	ids.sort()
	check(choices.size()>5 and choices.size()<=LogArt.MAX_SITES and (marked==ids if LogArt.allowed() else marked.is_empty()),"deterministic sparse registered lowland selection and explicit stock isolation")
	if choices.is_empty():quit(1);return
	var gap:=INF;var min_clear:=INF;var max_clear:=0.;var max_ratio:=0.;var min_density:=INF;var max_density:=0.;var rows:Array[String]=[]
	var all_ok:=true
	for i in choices.size():
		var spec:=choices[i]
		for j in i:gap=minf(gap,Vector2(spec.position).distance_to(choices[j].position))
		var at:=LogArt.plan(spec,w);var body:=field._spawn(spec)
		all_ok=all_ok and not at.is_empty() and body.get_meta("target_id")==spec.id and body.get_meta("target_category")==spec.category and body.get_meta("base_points")==440 and absf(body.mass-float(spec.mass))<.00001 and body.freeze and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd
		if LogArt.allowed():
			var sh:=body.get_node_or_null("FallenLogSourceHull") as CollisionShape3D
			var mi:=body.get_node_or_null("FallenLogSourceMesh") as MeshInstance3D
			if sh==null or mi==null:all_ok=false;body.free();continue
			all_ok=all_ok and body.get_meta("target_variant","")=="fallen_deadwood" and sh.shape is ConvexPolygonShape3D and sh.shape.points.size()==180 and mi.mesh==src.mesh and sh.get_meta("geographic_contact_material")=="wood" and body.center_of_mass_mode==(RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM if LogArt.custom_com() else RigidBody3D.CENTER_OF_MASS_MODE_AUTO)
			var bounds:=AABB(body.basis*sh.shape.points[0],Vector3.ZERO);var local_clear:=INF
			for q:Vector3 in sh.shape.points:
				var v:=body.transform*q;bounds=bounds.expand(body.basis*q);local_clear=minf(local_clear,v.y-w.height(v.x,v.z))
			for j in range(0,faces.size(),3):
				var aa:=faces[j];var bb:=faces[j+1];var cc:=faces[j+2]
				for q in [aa,bb,cc,(aa+bb+cc)/3.0,(aa+bb)/2.0,(bb+cc)/2.0,(cc+aa)/2.0]:
					var v:Vector3=body.transform*(mi.transform*q)
					local_clear=minf(local_clear,v.y-w.height(v.x,v.z))
			var x_ratio:float=(maxf(absf(bounds.position.x),absf(bounds.end.x))+LogArt.MARGIN)/(.8*float(spec.radius))
			var z_ratio:float=(maxf(absf(bounds.position.z),absf(bounds.end.z))+LogArt.MARGIN)/(.7*float(spec.radius))
			var y_ratio:float=(bounds.size.y+2.*LogArt.MARGIN)/(1.25*float(spec.radius))
			var ratio:=maxf(x_ratio,maxf(y_ratio,z_ratio));max_ratio=maxf(max_ratio,ratio)
			var sp:Vector3=body.position+Vector3(at.support)
			all_ok=all_ok and local_clear>=LogArt.clearance()-.0005 and local_clear<=LogArt.clearance()+.026 and absf(sp.y-w.height(sp.x,sp.z)-LogArt.clearance())<.001 and ratio<1.00001
			min_clear=minf(min_clear,local_clear);max_clear=maxf(max_clear,local_clear)
			min_density=minf(min_density,at.density);max_density=maxf(max_density,at.density)
		else:
			var shape:CollisionShape3D=body.get_child(0)
			all_ok=all_ok and not body.has_meta("target_variant") and shape.shape is BoxShape3D and shape.shape.size==Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4) and body.center_of_mass_mode==RigidBody3D.CENTER_OF_MASS_MODE_AUTO
		rows.append(JSON.stringify([spec.id,str(body.transform),str(body.get_child(0).shape.get_class()),body.mass,body.get_meta("base_points")]))
		body.free()
	check(all_ok,"all selected actual spawned source bodies preserve ID/mass/score/layer/freeze/CCD, seat clearance and old bounds or exact fallback")
	check(gap>=LogArt.SITE_GAP,"no selected site cluster inside 180m")
	var other:=field._spawn(unrelated);check(other.get_child(0).shape is BoxShape3D and not other.has_meta("target_variant"),"unrelated resort barrel original path");other.free()
	var missing:Dictionary=choices[0].duplicate();missing["fallen_log_review"]=true
	var old_source:Dictionary=LogArt._source
	LogArt._source={}
	var fall:=field._spawn(missing);LogArt._source=old_source
	check(fall.get_child(0).shape is BoxShape3D and not fall.has_meta("target_variant"),"modeled unavailable source cache preserves original fallback");fall.free()
	print("DEADWOOD_REGISTRY ",JSON.stringify({"active":LogArt.allowed(),"registry_sha":registry,"selected":ids,"marked":marked,"minimum_separation_m":gap,"support_error_m":support_error,"min_clearance_m":min_clear if LogArt.allowed() else 0.,"max_clearance_m":max_clear,"max_extent_ratio":max_ratio,"density_min":min_density if LogArt.allowed() else 0.,"density_max":max_density,"placement_sha":"\n".join(rows).sha256_text()}))
	# Test actual source selection with the broadest stable slope. The test
	# uses a fresh field seeded with this exact registered spec (no artificial
	# target pose/velocity) and the real stage scoring methods.
	choices.sort_custom(func(a,b):return w.normal_at(a.position.x,a.position.y).y>w.normal_at(b.position.x,b.position.y).y)
	var seat_index:=0;var launch_speed:=9.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fallen-log-seat-index="):seat_index=clampi(arg.get_slice("=",1).to_int(),0,choices.size()-1)
		if arg.begins_with("--fallen-log-speed="):launch_speed=clampf(arg.get_slice("=",1).to_float(),2.,45.)
	var selected:Dictionary=choices[seat_index]
	var p:Vector2=selected.position
	var pos:=Vector3(p.x,w.height(p.x,p.y),p.y)
	var tile:=w._chunk_key(pos)
	var coarse:=MeshInstance3D.new();w.add_child(coarse);w.coarse[tile]=coarse
	w._activate(tile)
	field.placements.clear();field.placements[tile]=[selected];field.source_count=1
	field.sync(pos)
	var body:RigidBody3D=field.live.get(selected.id)
	check(is_instance_valid(body) and w.fine.has(tile) and body.freeze,"actual production stream creates finite body in real resident 10m tile")
	if not is_instance_valid(body):quit(1);return
	# Actual terrain ray and source support (pure frame before any launch).
	await physics_frame
	var state:=w.get_world_3d().direct_space_state
	var at:=LogArt.plan(selected,w)
	var support:Vector3=at.transform.origin+Vector3(at.support)
	var ray:=PhysicsRayQueryParameters3D.create(support+Vector3.UP*.1,support-Vector3.UP*.1,1)
	var floor_hit:=state.intersect_ray(ray)
	check(not floor_hit.is_empty() and absf(support.y-float(floor_hit.position.y)-LogArt.clearance())<.001,"actual Jolt terrain ray matches calculated source support")
	var unobserved:bool="--fallen-log-monitor-diagnostic" not in OS.get_cmdline_user_args()
	if not unobserved:body.contact_monitor=true;body.max_contacts_reported=16
	for i in 4:field.sync(body.position)
	check(not body.freeze,"production stream unpark requires actual fine tile")
	var direct:=PhysicsServer3D.body_get_direct_state(body.get_rid())
	var inertia_record:Dictionary={"com_local":xyz(direct.center_of_mass_local),"mass":1./direct.inverse_mass,"inverse_inertia":xyz(direct.inverse_inertia),"inverse_tensor":[xyz(direct.inverse_inertia_tensor.x),xyz(direct.inverse_inertia_tensor.y),xyz(direct.inverse_inertia_tensor.z)]}
	print("DEADWOOD_INERTIA ",JSON.stringify(inertia_record))
	check(direct.center_of_mass_local.length()<.001 and absf(1./direct.inverse_mass-body.mass)<.00001 and direct.inverse_inertia.is_finite(),"actual solver auto COM within 1mm, exact source mass and finite inertia")
	var settled_min:=body.position.y-w.height(body.position.x,body.position.z);var settle_trace:Array[Array]=[]
	var settle_ticks:=0 if "--fallen-log-immediate-contact" in OS.get_cmdline_user_args() else 36
	for i in settle_ticks:
		await physics_frame
		var clearance:=body.position.y-w.height(body.position.x,body.position.z)
		settled_min=minf(settled_min,clearance)
		if i%6==0:settle_trace.append([i,clearance,body.linear_velocity.length()])
	check(settled_min>=-.015 and body.position.y-w.height(body.position.x,body.position.z)>0.,"real gravity settling before tire launch retains terrain support")
	print("DEADWOOD_SETTLE ",JSON.stringify({"unobserved":unobserved,"variant":body.get_meta("target_variant","stock"),"trace":settle_trace,"ticks":settle_ticks,"min_center":settled_min,"position":xyz(body.position),"v":xyz(body.linear_velocity),"monitor":body.contact_monitor,"report_limit":body.max_contacts_reported}))
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	await physics_frame
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16;tire.collision_layer=4;tire.collision_mask=1|2;tire.continuous_cd=true
	var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width)
	var cs:=CollisionShape3D.new();cs.shape=cylinder;cs.rotation.x=PI/2;tire.add_child(cs)
	var direction:Vector3=at.transform.basis.z
	var tangent:bool="--fallen-log-tangent-highspeed" in OS.get_cmdline_user_args()
	if not tangent:direction.y=0.
	direction=direction.normalized()
	var start:=body.position-direction*1.8
	start.y=w.height(start.x,start.z)+float(spec.radius)+.015
	var up:=w.normal_at(start.x,start.z) if tangent else Vector3.UP
	direction=direction.slide(up).normalized()
	var axle:=direction.cross(up).normalized()
	tire.basis=Basis(direction,up,axle)
	tire.position=start;root.add_child(tire);tire.linear_velocity=direction*launch_speed;tire.angular_velocity=axle*(-launch_speed/float(spec.radius))
	var witnesses:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		if hit_body==body:
			stage._solver_target_contact(hit_body,point,incoming,impulse)
			witnesses.append({"point":xyz(point),"incoming":xyz(incoming),"impulse":impulse})
	stage.tire=tire
	var before:=body.position;var peak:=0.;var accepted:Dictionary={}
	var min_bottom:=INF;var ground_ticks:=0;var contact_layers:Dictionary={}
	var closest_xz:=INF;var close_vertical:=0.;var body_guard:=0;var floor_passes:=0;var floor_failures:=0;var min_hull_clearance:=INF;var sampled_hull:=PackedVector3Array()
	var actual_shape:Shape3D=body.get_child(0).shape
	if actual_shape is ConvexPolygonShape3D:sampled_hull=actual_shape.points
	else:
		var bounds:=AABB(-actual_shape.size*.5,actual_shape.size)
		for j in 8:sampled_hull.append(bounds.get_endpoint(j))
	for i in 180:
		await physics_frame
		if not stage.pending_hits.is_empty() and accepted.is_empty():accepted=stage.pending_hits[selected.id].duplicate()
		stage._apply_target_hits()
		peak=maxf(peak,body.linear_velocity.length())
		var horizontal:=Vector2(tire.position.x-body.position.x,tire.position.z-body.position.z).length()
		if horizontal<closest_xz:closest_xz=horizontal;close_vertical=tire.position.y-body.position.y
		min_bottom=minf(min_bottom,body.position.y-w.height(body.position.x,body.position.z))
		for q in sampled_hull:
			var v:=body.transform*q
			min_hull_clearance=minf(min_hull_clearance,v.y-w.height(v.x,v.z))
		if i%10==0:
			var y:=w.height(body.position.x,body.position.z)
			var origin:=Vector3(body.position.x,y,body.position.z)
			var probe:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.3,origin-Vector3.UP*.3,1)
			probe.hit_back_faces=false
			var ground:=state.intersect_ray(probe)
			if not ground.is_empty() and absf(float(ground.position.y)-y)<.003 and ground.collider.collision_layer==1 and w.fine.has(tile):floor_passes+=1
			else:floor_failures+=1
		for contact_body in body.get_colliding_bodies() if not unobserved else []:
			contact_layers[str(contact_body.collision_layer)]=int(contact_layers.get(str(contact_body.collision_layer),0))+1
			if contact_body.collision_layer==1:ground_ticks+=1
		if body.position.y<w.height(body.position.x,body.position.z)-1.0:body_guard+=1
		if body.position.distance_to(before)>10.0 and stage.physical_hits>0:break
	check(not witnesses.is_empty() and not accepted.is_empty() and stage.physical_hits==1 and stage.ledger.hits.size()==1,"actual tire Jolt hit accepted exactly once through genuine stage ledger at selected terrain site")
	check(field.struck.has(selected.id) and stage.stage_score==440 and peak>.1 and body.position.distance_to(before)>.02,"actual finite displacement, original 440pt and retirement")
	check((unobserved or ground_ticks>0) and body_guard==0 and min_hull_clearance>=-.035 and floor_passes>0 and floor_failures==0,"actual finite body stays above heightfield and sees physical terrain contact")
	check(stage.geographic_foley.target_hits==1 and stage.geographic_foley.last_target_material=="wood","original actual wood cue follows retained chalet category")
	print("DEADWOOD_HIT ",JSON.stringify({"unobserved":unobserved,"id":selected.id,"requested_speed_mps":launch_speed,"tangent":tangent,"closest_xz_m":closest_xz,"closest_center_vertical_m":close_vertical,"direction":xyz(direction),"seat_index":seat_index,"category":body.get_meta("target_category"),"variant":body.get_meta("target_variant","stock"),"mass":body.mass,"altitude":w.absolute_elevation(p.x,p.y),"slope_y":w.normal_at(p.x,p.y).y,"start":xyz(start),"before":xyz(before),"after":xyz(body.position),"final_velocity":xyz(body.linear_velocity),"peak_mps":peak,"ground_ticks":ground_ticks,"min_hull_clearance_m":min_hull_clearance,"floor_ray_pass":floor_passes,"floor_ray_fail":floor_failures,"min_center_clearance_m":min_bottom,"below_ground_ticks":body_guard,"contact_layers":contact_layers,"distance_m":body.position.distance_to(before),"witnesses":witnesses,"score":stage.stage_score,"ledger":stage.ledger.hits,"cue":stage.geographic_foley.last_target_material}))
	tire.everest_target_contact_sink=Callable();tire.queue_free();stage.free()
	print("SWISS_FALLEN_LOG_QA ",good,"/",good+bad," failures ",bad)
	quit(1 if bad>0 else 0)
