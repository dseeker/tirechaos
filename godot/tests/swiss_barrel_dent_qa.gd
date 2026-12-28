extends SceneTree
# Compact Jolt fixture; production Swiss authenticated barrel and actual
# stage ledger, normal initial rigid launches without velocity edits after hit.
const Art=preload("res://scripts/swiss/swiss_authentic_barrel.gd")
const Dents=preload("res://scripts/swiss/swiss_barrel_dent_body.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
var checks:=0
var bad:=0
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
	check(not spec.is_empty(),"actual production terrain seat available")
	if spec.is_empty():quit(1);return
	var body:=field._spawn(spec);var source:=Art.source();var shell:MeshInstance3D=body.get_node("BarrelSourceMesh")
	var source_arrays:Array=source.mesh.surface_get_arrays(0)
	var sh:CollisionShape3D=body.get_node("BarrelSourceHull")
	var initial_shape:Shape3D=sh.shape
	var shape_points:PackedVector3Array=sh.shape.points
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	# Keep exact production body geometry and orientation, move fixture into
	# isolated test space and unfreeze. No later barrel transform/velocity edits.
	body.position=Vector3(0,20,0);body.freeze=false;body.gravity_scale=0.0
	for i in 12:await physics_frame
	var active:=Dents.allowed() and Art.allowed()
	check(body.has_method("capture_barrel_manifold")==active,"only explicitly enabled real source bodies observe dent manifolds")
	var first:=await shot(body,stage,Vector3.RIGHT)
	var first_mesh:=shell.mesh
	var first_data:Dictionary={}
	if active:
		check(body.dents.size()==1 and body.contacts.size()>=1 and first_mesh!=source.mesh,"real first solved side contact dents source once")
		if not body.contacts.is_empty():first_data=body.contacts[0].duplicate(true)
		inspect_mesh(first_mesh,source_arrays,source.center,source.mesh.surface_get_material(0),float(body.get_meta("barrel_source_scale")),"first")
	else:check(first_mesh==source.mesh,"exact unchanged source mesh after first solver contact")
	check(sh.shape==initial_shape and sh.shape.points==shape_points and body.mass==14.0 and body.center_of_mass==Vector3.ZERO,"first solved collision retains exact physical hull, mass and COM")
	var second:=await shot(body,stage,Vector3.BACK)
	if active:
		check(body.dents.size()>=2 and body.contacts.size()>=2 and shell.mesh!=first_mesh,"distinct second actual contact adds another persistent local patch")
		inspect_mesh(shell.mesh,source_arrays,source.center,source.mesh.surface_get_material(0),float(body.get_meta("barrel_source_scale")),"second")
		check(field.barrel_dent_records.has(spec.id) and field.barrel_dent_records[spec.id]==body.dents,"source ID retains current persistent visual patches independent of ledger")
		if body.contacts.size()>=2:
			var last:Dictionary=body.contacts.back()
			check(first_data.get("actor",0)!=last.actor and float(last.work)<=float(last.available) and last.closing_mps>=.9 and last.impulse_ns>=.2,"actual distinct tire actors and bounded normal contact work")
			print("BARREL_DENT_WITNESSES ",JSON.stringify({"first":witness(first_data),"second":witness(last),"patches":body.dents}))
	else:check(shell.mesh==source.mesh and field.barrel_dent_records.is_empty(),"explicit negative/default has no dent state")
	check(stage.physical_hits==1 and stage.stage_score==440 and stage.ledger.hits.size()==1 and field.struck.has(spec.id),"same source scored and retired once despite independent second actual contact")
	check(sh.shape==initial_shape and sh.shape.points==shape_points and body.mass==14.0 and body.center_of_mass==Vector3.ZERO,"second solved contact retains exact physical hull, mass and COM")
	check(source.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==source_arrays[Mesh.ARRAY_VERTEX],"shared licensed source mesh never mutated")
	print("BARREL_DENT_PHYSICS ",JSON.stringify({"first":first,"second":second,"score":stage.stage_score,"hits":stage.physical_hits,"body_position":str(body.position),"body_velocity":str(body.linear_velocity),"body_spin":str(body.angular_velocity),"body_basis":str(body.basis),"mass":body.mass,"shape_points":shape_points.size()}))
	# Test actual source construction restoration without simulating a
	# scored target respawn: field sync normally excludes struck IDs.
	var records:Array=field.barrel_dent_records.get(spec.id,[]).duplicate(true)
	body.queue_free();await process_frame
	var restore:=field._spawn(spec)
	if active:check(restore.dents==records and restore.get_node("BarrelSourceMesh").mesh!=source.mesh,"saved visual source patches restore on source constructor; normal struck guard unchanged")
	else:check(restore.get_node("BarrelSourceMesh").mesh==source.mesh,"negative/default source constructor unchanged")
	restore.queue_free();await process_frame
	# Independent lower-energy actual collision. Same body creation/retirement
	# sequence in all arms, separate ledger. Original source is absent.
	var weak_spec:=spec.duplicate();weak_spec.id="QA-AUTHENTIC-BARREL-WEAK"
	var weak:=field._spawn(weak_spec)
	weak.position=Vector3(0,20,0);weak.freeze=false;weak.gravity_scale=0.0
	stage.ledger.reset(4);stage.ledger.begin_launch();stage.hit_ids.clear();stage.pending_hits.clear();stage.stage_score=0;stage.physical_hits=0
	for i in 12:await physics_frame
	var weak_hit:=await shot(weak,stage,Vector3.RIGHT,4.0,125)
	if active:
		check(weak.dents.size()==1 and weak.contacts.size()==1 and float(weak.dents[0].depth)<float(first_data.get("depth_source_m",0.0)),"actual lower normal work produces smaller local dent")
		if not weak.contacts.is_empty():print("BARREL_DENT_WEAK ",JSON.stringify(witness(weak.contacts[0])))
		inspect_mesh(weak.get_node("BarrelSourceMesh").mesh,source_arrays,source.center,source.mesh.surface_get_material(0),float(weak.get_meta("barrel_source_scale")),"weak")
	else:check(weak.get_node("BarrelSourceMesh").mesh==source.mesh,"weak collision unchanged under explicit negative/default")
	print("BARREL_DENT_WEAK_PHYSICS ",JSON.stringify(weak_hit))
	stage.free()
	print("SWISS AUTHENTIC BARREL DENTS QA ",checks," assertions, ",bad," failures")
	quit(1 if bad>0 else 0)
func witness(h:Dictionary)->Dictionary:
	return {"impulse_ns":h.impulse_ns,"closing_mps":h.closing_mps,"work":h.work,"available":h.available,"local":str(h.local),"point":str(h.point),"normal":str(h.normal),"tire_before":str(h.tire_before),"tire_spin":str(h.tire_spin),"target_before":str(h.target_before),"target_spin":str(h.target_spin),"depth_source_m":h.depth_source_m}
func inspect_mesh(mesh:Mesh,src:Array,center:Vector3,material:Material,scale:float,label:String)->void:
	var dst:=mesh.surface_get_arrays(0)
	check(dst[Mesh.ARRAY_TEX_UV]==src[Mesh.ARRAY_TEX_UV] and dst[Mesh.ARRAY_INDEX]==src[Mesh.ARRAY_INDEX] and mesh.surface_get_material(0)==material,label+" source UVs/triangles/material retained exactly")
	var moved:=0;var largest:=0.;var valid:=true;var rims:=0
	for i in src[Mesh.ARRAY_VERTEX].size():
		var a:Vector3=src[Mesh.ARRAY_VERTEX][i]-center;var b:Vector3=dst[Mesh.ARRAY_VERTEX][i]-center
		var d:=a.distance_to(b);largest=maxf(largest,d)
		if d>.000001:moved+=1
		if absf(a.y)>=.43:rims+=1;valid=valid and d==0.
		var n:Vector3=dst[Mesh.ARRAY_NORMAL][i];var t:=Vector3(dst[Mesh.ARRAY_TANGENT][4*i],dst[Mesh.ARRAY_TANGENT][4*i+1],dst[Mesh.ARRAY_TANGENT][4*i+2])
		valid=valid and n.is_finite() and t.is_finite() and absf(n.dot(t))<.015 and dst[Mesh.ARRAY_TANGENT][4*i+3]==src[Mesh.ARRAY_TANGENT][4*i+3] and absf(a.y-b.y)<.000001 and Vector2(b.x,b.z).length()<=Vector2(a.x,a.z).length()+.000001
	check(valid and rims>20 and moved>4 and moved<src[Mesh.ARRAY_VERTEX].size() and largest<=Dents.RADIAL_CAP+.00001,label+" local inward source deformation, protected rims, finite normal/tangent, no enlarged envelope")
	print("BARREL_DENT_GEOMETRY ",JSON.stringify({"label":label,"moved_vertices":moved,"total":src[Mesh.ARRAY_VERTEX].size(),"protected_rim_vertices":rims,"max_source_indent_m":largest,"max_physical_visual_indent_m":largest*scale}))
func shot(body:RigidBody3D,stage:Node,local_dir:Vector3,speed:=10.0,frames:=65)->Dictionary:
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
	tire.global_transform=Transform3D(Basis(direction,up,direction.cross(up)),body.position-direction*2.7)
	tire.linear_velocity=direction*speed+body.linear_velocity
	var peak:=0.
	for i in frames:
		await physics_frame
		stage._apply_target_hits()
		peak=maxf(peak,body.linear_velocity.length())
	var strongest:Dictionary={}
	for hit in actual:
		if strongest.is_empty() or float(hit.impulse)>float(strongest.impulse):strongest=hit
	check(not actual.is_empty() and not strongest.is_empty() and peak>.1,"actual tire Jolt hit displaces finite barrel")
	var result:={"strongest":strongest,"manifolds":actual.size(),"peak":peak,"tire_position":str(tire.position),"tire_velocity":str(tire.linear_velocity),"barrel_position":str(body.position),"barrel_velocity":str(body.linear_velocity),"barrel_spin":str(body.angular_velocity)}
	tire.everest_target_contact_sink=Callable();tire.queue_free();await process_frame
	return result
