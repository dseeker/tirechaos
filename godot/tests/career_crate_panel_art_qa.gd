extends SceneTree
const Prop=preload("res://scripts/career_movable_prop.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const PanelArt=preload("res://scripts/career_crate_panel_art.gd")
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(b:RigidBody3D)->Dictionary:return {"p":xyz(b.position),"basis":[xyz(b.basis.x),xyz(b.basis.y),xyz(b.basis.z)],"v":xyz(b.linear_velocity),"w":xyz(b.angular_velocity),"mass":b.mass,"inertia":xyz(b.inertia)}
class Probe extends RigidBody3D:
	var hits:Array[Dictionary]=[]
	var target:RigidBody3D
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i)!=target:continue
			var impulse:=state.get_contact_impulse(i).length()
			if impulse>0.001:hits.append({"j":impulse,"point":str(state.get_contact_local_position(i)),"v":str(state.linear_velocity)})
func tire_body(tire_id:String,pos:Vector3,velocity:Vector3,mask:int)->Probe:
	var spec:=Art.lookup(tire_id)
	var tire:=Probe.new();tire.mass=spec.mass;tire.inertia=Runtime.ring_inertia(spec)
	tire.gravity_scale=0;tire.linear_damp=0;tire.angular_damp=0;tire.continuous_cd=true
	tire.collision_layer=4;tire.collision_mask=mask;tire.contact_monitor=true;tire.max_contacts_reported=16
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;c.shape=cylinder;c.rotation.x=PI*.5;tire.add_child(c)
	tire.position=pos;tire.linear_velocity=velocity;tire.angular_velocity=Vector3(0,0,-velocity.x/float(spec.radius))
	return tire
func mesh_check(mesh:Mesh,size:Vector3)->bool:
	if not PanelArt.enabled():return mesh is BoxMesh and mesh.size==size
	if not mesh is ArrayMesh or mesh.get_surface_count()!=1:return false
	var arrays:=mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
	if positions.size()!=480 or normals.size()!=positions.size() or uv.size()!=positions.size() or tangents.size()!=4*positions.size():return false
	if mesh.get_aabb().size.distance_to(size)>.00001:return false
	var thin:=0
	var longest:=0
	for axis in 3:
		if size[axis]<size[thin]:thin=axis
		if size[axis]>size[longest]:longest=axis
	var wide:=3-thin-longest
	var pitch:=size[wide]/5.
	var valid:=true
	var min_dot:=1.
	for i in positions.size():
		var vertex:=positions[i]
		var board:=floori(float(i)/96.)
		var center:=-size[wide]*.5+(float(board)+.5)*pitch
		var radial:=vertex;radial[wide]-=center
		var dot:=normals[i].dot(radial)
		min_dot=minf(min_dot,dot)
		valid=valid and vertex.is_finite() and normals[i].is_finite() and uv[i].is_finite() and absf(normals[i].length()-1.)<.0001 and absf(vertex.x)<=size.x*.5+.00001 and absf(vertex.y)<=size.y*.5+.00001 and absf(vertex.z)<=size.z*.5+.00001 and dot>0.
		for j in 4:valid=valid and is_finite(tangents[i*4+j])
	# Every individual board is a closed manifold, a true geometric seam,
	# and the material grain extends 1.6m per texture V repeat.
	for i in range(0,positions.size(),96):
		var lo:=INF;var hi:=-INF
		var edges:Dictionary={}
		for j in range(i,i+96,3):
			for k in 3:
				var p:=positions[j+k];var q:=positions[j+(k+1)%3]
				lo=minf(lo,p[wide]);hi=maxf(hi,p[wide])
				var a:=str(p.snapped(Vector3.ONE*.000001));var b:=str(q.snapped(Vector3.ONE*.000001))
				var key:=a+"|"+b if a<b else b+"|"+a
				edges[key]=int(edges.get(key,0))+1
			if j<i+48:
				var longest_delta:=positions[j+1][longest]-positions[j][longest]
				if absf(longest_delta)>.01:valid=valid and absf((uv[j+1].y-uv[j].y)/longest_delta-1./1.6)<.00001
		for count in edges.values():valid=valid and count==2
		valid=valid and absf(hi-lo-(pitch-(.00075 if i==0 or i==384 else .0015)))<.00001
	print("MESH_ART "+str(size)+" vertices "+str(positions.size())+" outward_min "+str(min_dot))
	return valid
func run()->void:
	var world:=Node3D.new();root.add_child(world)
	var debris:=Node3D.new();world.add_child(debris)
	var prop:=Prop.new()
	var mat:=RegionalTargetCatalog.material("wood")
	prop.setup(false,mat);prop.gravity_scale=0;prop.linear_damp=0;prop.angular_damp=0;world.add_child(prop)
	check(str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics","actual project Jolt")
	var panels:=Prop.crate_panels()
	var art:Array[Mesh]=[]
	var shape_count:=0
	for child in prop.get_children():
		if child is CollisionShape3D:shape_count+=1
		if child is MeshInstance3D:art.append(child.mesh)
	check(shape_count==1 and art.size()==6 and prop.mass==12. and prop.inertia==Prop.crate_inertia(),"exact intact collider/mass and six visual panels")
	for i in art.size():check(mesh_check(art[i],panels[i].size),"panel "+str(i)+" actual geometry and UV")
	check(mat.albedo_texture!=null and mat.normal_texture!=null and mat.roughness_texture!=null,"existing licensed PBR resources")
	var spec:=Art.lookup("heavy_truck")
	var tire:=tire_body("heavy_truck",Vector3(-float(spec.radius)-1.2,.05,0),Vector3(10,0,0),2)
	tire.target=prop;world.add_child(tire)
	prop.bind_sources(tire,debris);prop.park(false)
	var contacts:Array[Dictionary]=[]
	var result:Array[Dictionary]=[]
	var initial_release:Array[Dictionary]=[]
	var ledger:=CareerHitLedger.new();ledger.begin_launch()
	prop.solver_contact.connect(func(data:Dictionary):
		contacts.append(data.duplicate())
		ledger.hit("fixture-real-prop","TIMBER CRATE",data.relative_speed,data.impulse_ns,1.)
		if prop.should_fracture(data):
			var fracture:=prop.fracture(data,debris)
			if not fracture.is_empty():
				result.append(fracture)
				for b in fracture.fragments:initial_release.append(pose(b))
	)
	for i in 150:
		await physics_frame
		if not result.is_empty():break
	check(contacts.size()>0 and result.size()==1 and prop.retired and debris.get_child_count()==6,"real first Jolt collision yields six finite panels")
	if result.is_empty():quit(1);return
	var f:=result[0]
	check(absf(f.mass_kg-12.)<.0001 and f.momentum_error_ns<.001 and absf(f.body_energy_j-f.fragment_energy_j)<.02,"existing inherited finite body mass/momentum/energy conserved")
	var matching:=true
	for i in 6:
		var b:RigidBody3D=f.fragments[i]
		var v:MeshInstance3D=b.get_child(1)
		var c:CollisionShape3D=b.get_child(0)
		matching=matching and v.material_override==mat and c.shape is BoxShape3D and c.shape.size==panels[i].size-Vector3.ONE*.002 and absf(b.mass-float(panels[i].mass))<.000001 and b.inertia==Prop.box_inertia(panels[i].mass,panels[i].size) and b.collision_layer==8 and b.collision_mask==15
		if PanelArt.enabled():matching=matching and v.mesh==art[i]
		else:matching=matching and v.mesh is BoxMesh and v.mesh.size==art[i].size
	check(matching,"same intact/released visual geometry and existing finite collision states")
	for i in 70:await physics_frame
	var first_post:Array[Dictionary]=[]
	var target:RigidBody3D=f.fragments[0]
	for b in f.fragments:
		first_post.append(pose(b))
		if b.position.x<target.position.x:target=b
	var target_idx:int=f.fragments.find(target)
	var old_pose:=pose(target)
	var probe:=tire_body("adult_bike",target.position-Vector3(1.75,0,0),target.linear_velocity+Vector3(12,0,0),8)
	probe.target=target;world.add_child(probe)
	var second_init:=pose(probe)
	for i in 120:
		await physics_frame
		if not probe.hits.is_empty():break
	check(not probe.hits.is_empty(),"actual second tire Jolt hit on same released live panel")
	var second_at:=pose(target)
	for i in 30:await physics_frame
	check(not ledger.hit("fixture-real-prop","TIMBER CRATE",12.,probe.hits[0].j if not probe.hits.is_empty() else 0.,2.) and ledger.hits.size()==1,"existing unique hit ledger does not rescore retired source")
	var d:=contacts[0]
	var record:Dictionary={"first":{"impulse":d.impulse_ns,"energy":d.relative_energy_j,"contact":xyz(d.contact),"body_after":xyz(d.body_after),"body_spin":xyz(d.body_spin)},"release":initial_release,"post_first":first_post,"mass":f.mass_kg,"momentum_error":f.momentum_error_ns,"body_energy":f.body_energy_j,"fragment_energy":f.fragment_energy_j,"target_index":target_idx,"before_second":old_pose,"second_init":second_init,"second_final":pose(probe),"second_hits":probe.hits,"target_at":second_at,"after_second":pose(target),"ledger":ledger.hits}
	print("CRATE_PANEL_PHYSICS "+JSON.stringify(record))
	print("CRATE_PANEL_ART_QA "+str(passed)+"/"+str(passed+failed)+" failures "+str(failed)+" active "+str(PanelArt.enabled()))
	world.queue_free();await process_frame
	quit(1 if failed>0 else 0)
