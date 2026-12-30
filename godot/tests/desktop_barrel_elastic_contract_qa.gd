extends SceneTree
## Source-derived closed elastic barrel, isolated true Godot/Jolt solver.
## No production scene, no runtime feature/default/score or save modification.
## No applied point forces, no pose writes after initialization, no faked contact.
const SOURCE_PATH:="res://assets/models/barrel.glb"
const SOURCE_SHA:="45932a0b1491afb76d6d5cbf760ae86c1ee230558cf219a1e6d7495fd61caa18"
const WELD_STEP:=0.00001
const BARREL_RADIUS:=.42
const BARREL_HEIGHT:=1.
const BARREL_MASS:=19.
const SETTLE_TICKS:=180
const IMPACT_TICKS:=360
const STIFFNESS:=.85
const DAMPING:=.03
const PRECISION:=8
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
var raw:FileAccess
class ProbeTire extends RigidBody3D:
	var observed:SoftBody3D
	var actual_rigid_contacts:Array[Dictionary]=[]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i)!=observed:continue
			var imp:=state.get_contact_impulse(i)
			var p:=state.get_contact_local_position(i)
			actual_rigid_contacts.append({"physics_frame":Engine.get_physics_frames(),"impulse":[imp.x,imp.y,imp.z],"point":[p.x,p.y,p.z],"local_shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i)})
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array[float]:return [x.x,x.y,x.z]
func edge_map(idx:PackedInt32Array)->Dictionary:
	var result:Dictionary={}
	for i in range(0,idx.size(),3):
		for j in 3:
			var a:=idx[i+j];var b:=idx[i+(j+1)%3]
			if a==b:return {}
			var k:=Vector2i(mini(a,b),maxi(a,b))
			var entries:Array=result.get(k,[])
			entries.append(Vector2i(a,b));result[k]=entries
	return result
func closed_geometry()->Dictionary:
	if FileAccess.get_sha256(SOURCE_PATH)!=SOURCE_SHA:return {}
	var b:=FileAccess.get_file_as_bytes(SOURCE_PATH)
	if b.size()!=573236 or b.decode_u32(0)!=0x46546c67 or b.decode_u32(4)!=2 or b.decode_u32(8)!=b.size() or b.decode_u32(12)!=1704 or b.decode_u32(16)!=0x4e4f534a:return {}
	var json_len:=int(b.decode_u32(12))
	var desc:Dictionary=JSON.parse_string(b.slice(20,20+json_len).get_string_from_utf8())
	var binary_start:=28+json_len
	if b.decode_u32(20+json_len)!=571504 or b.decode_u32(24+json_len)!=0x004e4942:return {}
	var ac:Array=desc.accessors;var view:Array=desc.bufferViews
	if int(ac[0].count)!=1126 or ac[0].type!="VEC3" or int(ac[0].componentType)!=5126 or int(ac[0].bufferView)!=0 or int(view[0].byteOffset)!=0:return {}
	if int(ac[3].count)!=4419 or ac[3].type!="SCALAR" or int(ac[3].componentType)!=5123 or int(ac[3].bufferView)!=3 or int(view[3].byteOffset)!=36032:return {}
	var points:=PackedVector3Array();var remap:=PackedInt32Array();var weld:Dictionary={}
	for i in 1126:
		var off:=binary_start+i*12
		var p:=Vector3(b.decode_float(off),b.decode_float(off+4),b.decode_float(off+8))
		if not p.is_finite():return {}
		var key:=Vector3i(roundi(p.x/WELD_STEP),roundi(p.y/WELD_STEP),roundi(p.z/WELD_STEP))
		if not weld.has(key):weld[key]=points.size();points.append(p)
		remap.append(int(weld[key]))
	if points.size()!=749:return {}
	var idx:=PackedInt32Array()
	# glTF CCW source -> Godot clockwise. Jolt 4.8 swaps back internally.
	for i in range(0,4419,3):
		var off:=binary_start+36032+i*2
		var a:=remap[b.decode_u16(off)];var c:=remap[b.decode_u16(off+2)];var d:=remap[b.decode_u16(off+4)]
		idx.append_array(PackedInt32Array([d,c,a]))
	var original_edges:=edge_map(idx)
	if original_edges.is_empty():return {}
	var boundary:Dictionary={};var inward:Dictionary={}
	var paired:=0
	for k in original_edges:
		var e:Array=original_edges[k]
		if e.size()==2:
			if e[0]!=Vector2i(e[1].y,e[1].x):return {}
			paired+=1
		elif e.size()==1:
			var a:int=e[0].x;var d:int=e[0].y
			if boundary.has(a) or inward.has(d):return {}
			boundary[a]=d;inward[d]=a
		else:return {}
	if paired!=2199 or boundary.size()!=21 or inward.size()!=21:return {}
	var loops:Array[int]=[]
	var cap_sources:Array=[]
	while not boundary.is_empty():
		var keys:Array=boundary.keys();keys.sort()
		var start:int=keys[0];var at:=start
		var loop:Array[int]=[]
		while true:
			if not boundary.has(at) or loop.size()>21:return {}
			loop.append(at)
			var nxt:int=boundary[at];boundary.erase(at);at=nxt
			if at==start:break
		if loop.size()<3:return {}
		var center:=Vector3.ZERO
		for i in loop:center+=points[i]
		center/=float(loop.size())
		# Only the two actual source top-fitting holes may be capped.
		if center.y<.89 or center.y>.92:return {}
		var cap:=points.size();points.append(center)
		for j in loop.size():idx.append_array(PackedInt32Array([loop[(j+1)%loop.size()],loop[j],cap]))
		loops.append(loop.size());cap_sources.append({"boundary":loop,"center_index":cap,"source_center":v(center)})
	loops.sort()
	if loops!=[5,16] or points.size()!=751 or idx.size()!=1494*3:return {}
	var edges:=edge_map(idx)
	if edges.size()!=2241:return {}
	var edge_list:Array=[]
	for k in edges:
		var e:Array=edges[k]
		if e.size()!=2 or e[0]!=Vector2i(e[1].y,e[1].x):return {}
		edge_list.append([k.x,k.y])
	var max_radius:=0.;var lo:=INF;var hi:=-INF
	for p in points:
		max_radius=maxf(max_radius,Vector2(p.x,p.z).length());lo=minf(lo,p.y);hi=maxf(hi,p.y)
	if max_radius<.318 or max_radius>.322 or hi-lo<.929 or hi-lo>.932:return {}
	var radial_scale:=BARREL_RADIUS/max_radius;var vertical_scale:=BARREL_HEIGHT/(hi-lo)
	for i in points.size():
		var p:=points[i]
		points[i]=Vector3(p.x*radial_scale,(p.y-lo)*vertical_scale+.035,p.z*radial_scale)
	var volume:=0.
	var normals:=PackedVector3Array();normals.resize(points.size())
	for i in range(0,idx.size(),3):
		var a:=idx[i];var d:=idx[i+1];var c:=idx[i+2]
		var normal:Vector3=(points[c]-points[a]).cross(points[d]-points[a])
		if normal.length_squared()<1e-14:return {}
		normals[a]+=normal;normals[d]+=normal;normals[c]+=normal
		volume+=points[a].dot(points[d].cross(points[c]))/6.
	if volume>=-.35 or volume<=-.56:return {}
	for i in normals.size():normals[i]=normals[i].normalized()
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return {"mesh":mesh,"positions":points,"indices":idx,"edges":edge_list,"caps":cap_sources,"radial_scale":radial_scale,"vertical_scale":vertical_scale,"source_vertex_count":1126,"welded_original_count":749,"source_original_triangles":1473,"closed_triangles":1494,"signed_godot_volume_m3":volume}
func snapshot(body:SoftBody3D,actor:ProbeTire,area:Area3D,phase:String,step:int)->Dictionary:
	var points:=PackedFloat32Array();points.resize(body.point_count*3)
	var center:=Vector3.ZERO;var minimum:=Vector3(INF,INF,INF);var maximum:=-minimum
	for i in body.point_count:
		var p:=PhysicsServer3D.soft_body_get_point_global_position(body.get_physics_rid(),i)
		if not p.is_finite():return {}
		points[3*i]=p.x;points[3*i+1]=p.y;points[3*i+2]=p.z
		center+=p;minimum=minimum.min(p);maximum=maximum.max(p)
	center/=float(body.point_count)
	var offset:=raw.get_position();raw.store_buffer(points.to_byte_array())
	var result:Dictionary={"phase":phase,"step":step,"physics_frame":Engine.get_physics_frames(),"raw_offset":offset,"point_count":body.point_count,"center":v(center),"bounds_min":v(minimum),"bounds_max":v(maximum),"server_total_mass":PhysicsServer3D.soft_body_get_total_mass(body.get_physics_rid()),"server_layer":PhysicsServer3D.soft_body_get_collision_layer(body.get_physics_rid()),"server_mask":PhysicsServer3D.soft_body_get_collision_mask(body.get_physics_rid())}
	if is_instance_valid(actor):
		result.actor_position=v(actor.global_position);result.actor_velocity=v(actor.linear_velocity);result.actor_spin=v(actor.angular_velocity)
		result.actor_overlap=area.get_overlapping_bodies().has(body)
		result.rigid_direct_manifold_count=actor.actual_rigid_contacts.size()
	rows.append(result)
	return result
func _run()->void:
	if OS.get_environment("BARREL_ELASTIC_CONTRACT_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("barrel-elastic-contract-qa"):
		printerr("isolated disposable user data required");quit(2);return
	var tire_id:="heavy_truck";var collides:=false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--barrel-test-tire="):tire_id=a.trim_prefix("--barrel-test-tire=")
		if a=="--barrel-elastic-contact":collides=true
	if "--no-barrel-elastic-contact" in OS.get_cmdline_user_args():collides=false
	if tire_id not in ["child_bike","heavy_truck"]:quit(2);return
	ck("actual project Jolt at unchanged 120 solver Hz",str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics" and Engine.physics_ticks_per_second==120)
	var source:=closed_geometry()
	ck("actual immutable GLB, source weld and two closed top fittings",not source.is_empty())
	if source.is_empty():quit(3);return
	raw=FileAccess.open("user://barrel-elastic-points.f32",FileAccess.WRITE)
	if raw==null:quit(3);return
	var root_3d:=Node3D.new();root_3d.name="IsolatedElasticBarrel";root.add_child(root_3d)
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1;floor_body.collision_mask=2
	var floor_c:=CollisionShape3D.new();var floor_box:=BoxShape3D.new();floor_box.size=Vector3(40,1,40);floor_c.shape=floor_box;floor_body.add_child(floor_c);floor_body.position.y=-.5;root_3d.add_child(floor_body)
	var barrel:=SoftBody3D.new();barrel.name="ActualElasticBarrel";barrel.mesh=source.mesh;barrel.total_mass=BARREL_MASS;barrel.collision_layer=2;barrel.collision_mask=1|4 if collides else 1
	barrel.linear_stiffness=STIFFNESS;barrel.damping_coefficient=DAMPING;barrel.simulation_precision=PRECISION;barrel.pressure_coefficient=0.;barrel.drag_coefficient=0.
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#9a9c9b");barrel.material_override=mat
	root_3d.add_child(barrel)
	await physics_frame
	ck("actual solver registers every closed source point and mass",barrel.point_count==751 and PhysicsServer3D.soft_body_get_space(barrel.get_physics_rid()).is_valid() and absf(PhysicsServer3D.soft_body_get_total_mass(barrel.get_physics_rid())-BARREL_MASS)<.0001)
	if barrel.point_count!=751:raw.close();quit(4);return
	var unpinned:=true
	for i in barrel.point_count:unpinned=unpinned and not PhysicsServer3D.soft_body_is_point_pinned(barrel.get_physics_rid(),i)
	ck("actual all source points free, no hidden rigid core",unpinned and barrel.get_child_count()==0 and barrel.get_parent()==root_3d and absf(PhysicsServer3D.soft_body_get_linear_stiffness(barrel.get_physics_rid())-STIFFNESS)<.00001 and absf(PhysicsServer3D.soft_body_get_pressure_coefficient(barrel.get_physics_rid()))<.00001)
	var settle:Dictionary={}
	for i in SETTLE_TICKS:
		await physics_frame
		settle=snapshot(barrel,null,null,"settle",i+1)
		if settle.is_empty():raw.close();quit(4);return
	var center:=Vector3(settle.center[0],settle.center[1],settle.center[2])
	var extent:=Vector3(settle.bounds_max[0]-settle.bounds_min[0],settle.bounds_max[1]-settle.bounds_min[1],settle.bounds_max[2]-settle.bounds_min[2])
	ck("actual gravity-settled barrel remains upright physical shell",extent.y>=.60 and extent.x>=.55 and extent.x<=1.30 and extent.z>=.55 and extent.z<=1.30 and Vector2(center.x,center.z).length()<.10 and settle.bounds_min[1]>-.08)
	var spec:Dictionary=CareerTireArt.lookup(tire_id)
	var speed:=13.0 if tire_id=="child_bike" else 10.0
	var actor:=ProbeTire.new();actor.name="ActualFiniteTireContract";actor.observed=barrel;actor.mass=spec.mass;actor.inertia=CareerRuntime.ring_inertia(spec);actor.gravity_scale=0.;actor.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;actor.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;actor.linear_damp=0.;actor.angular_damp=0.;actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=64;actor.freeze=true;actor.collision_layer=4;actor.collision_mask=2 if collides else 0
	var shape:=CylinderShape3D.new();shape.radius=spec.radius;shape.height=spec.width
	var actor_c:=CollisionShape3D.new();actor_c.shape=shape;actor_c.rotation.x=PI*.5;actor.add_child(actor_c)
	# Exact same actor shape in a sensor; no collision response from this Area3D.
	var area:=Area3D.new();area.name="ActualTireShapeSensor";area.collision_layer=0;area.collision_mask=2;area.monitoring=true;area.monitorable=false
	var area_c:=CollisionShape3D.new();area_c.shape=shape;area_c.rotation.x=PI*.5;area.add_child(area_c);actor.add_child(area)
	actor.position=Vector3(center.x-float(spec.radius)-1.2,center.y,center.z)
	var sensor_events:Array[Dictionary]=[]
	area.body_entered.connect(func(other:Node3D)->void:
		if other==barrel:sensor_events.append({"event":"enter","physics_frame":Engine.get_physics_frames(),"soft_id":other.get_instance_id()}))
	area.body_exited.connect(func(other:Node3D)->void:
		if other==barrel:sensor_events.append({"event":"exit","physics_frame":Engine.get_physics_frames(),"soft_id":other.get_instance_id()}))
	root_3d.add_child(actor)
	for k in 2:
		await physics_frame
		if snapshot(barrel,actor,area,"armed",k+1).is_empty():raw.close();quit(4);return
	ck("actual finite tire and contact-mask control, one source shell",actor.freeze and actor.mass==float(spec.mass) and actor.collision_mask==(2 if collides else 0) and PhysicsServer3D.soft_body_get_collision_mask(barrel.get_physics_rid())==(5 if collides else 1) and not area.get_overlapping_bodies().has(barrel) and actor_c.shape==area_c.shape and root_3d.get_child_count()==3)
	# Explicit staged isolated launch, one initial velocity/spin only.
	actor.freeze=false;actor.linear_velocity=Vector3(speed,0,0);actor.angular_velocity=Vector3(0,0,-speed/float(spec.radius))
	for i in IMPACT_TICKS:
		await physics_frame
		if snapshot(barrel,actor,area,"impact",i+1).is_empty():raw.close();quit(4);return
	ck("complete actual 542 point-cloud rows",rows.size()==SETTLE_TICKS+2+IMPACT_TICKS)
	var raw_bytes:=raw.get_position();raw.close()
	var world_vertices:Array=[]
	for p in source.positions:world_vertices.append(v(p))
	var geometry:Dictionary={"source_sha256":SOURCE_SHA,"source_vertex_count":source.source_vertex_count,"welded_original_count":source.welded_original_count,"original_triangles":source.source_original_triangles,"closed_triangles":source.closed_triangles,"positions":world_vertices,"indices":Array(source.indices),"edges":source.edges,"caps":source.caps,"signed_godot_volume_m3":source.signed_godot_volume_m3,"radial_scale":source.radial_scale,"vertical_scale":source.vertical_scale}
	var result:Dictionary={"isolated_not_gameplay":true,"elastic_not_plastic":true,"source_geometry":geometry,"actual_physics_engine":str(ProjectSettings.get_setting("physics/3d/physics_engine")),"actual_physics_hz":Engine.physics_ticks_per_second,"actual_soft_instance_id":barrel.get_instance_id(),"actual_mass_kg":BARREL_MASS,"stiffness":STIFFNESS,"damping":DAMPING,"precision":PRECISION,"pressure":0.0,"tire_id":tire_id,"tire_mass_kg":actor.mass,"tire_radius_m":spec.radius,"tire_width_m":spec.width,"launch_speed_mps":speed,"contact_enabled":collides,"actual_sensor_events":sensor_events,"actual_rigid_direct_manifolds":actor.actual_rigid_contacts,"rows":rows,"raw_bytes":raw_bytes,"raw_sha256":FileAccess.get_sha256("user://barrel-elastic-points.f32"),"checks":checks,"failures":failures}
	var f:=FileAccess.open("user://barrel-elastic-witness.json",FileAccess.WRITE)
	if f==null:quit(5);return
	f.store_string(JSON.stringify(result));f.close()
	print("BARREL_ELASTIC_CONTRACT %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
