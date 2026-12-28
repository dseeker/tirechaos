extends RigidBody3D
## Visual-only persistent local plastic shell deformation on the genuine
## source model. Actual solved rigid collision, shape and body mass unchanged.
signal dent_changed(patches:Array)
const FLAG:="--swiss-authentic-barrel-dents-review"
const MAX_PATCHES:=5
const RADIAL_CAP:=.045
const COOLDOWN:=12
var mesh_source:Mesh
var shell:MeshInstance3D
var source_center:=Vector3.ZERO
var source_scale:=1.0
var dents:Array[Dictionary]=[]
var contacts:Array[Dictionary]=[]
var _motion:Dictionary={}
var _last_actor_ticks:Dictionary={}
var _pending:Dictionary={}
var _flush_queued:=false
static func allowed()->bool:
	var args:=OS.get_cmdline_user_args()
	return FLAG in args and "--no-swiss-authentic-barrel-dents-review" not in args
func configure_shell(source:Mesh,center:Vector3,factor:float,instance:MeshInstance3D)->void:
	mesh_source=source;source_center=center;source_scale=factor;shell=instance
func _remember(frame:int,pose:Transform3D,v:Vector3,w:Vector3)->void:
	_motion[frame]={"pose":pose,"v":v,"w":w}
	for old in _motion.keys():
		if frame-int(old)>2:_motion.erase(old)
func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	# Observational only. No custom integration, forces, shape or motion writes.
	if not freeze:_remember(Engine.get_physics_frames(),state.transform,state.linear_velocity,state.angular_velocity)
func _physics_process(_dt:float)->void:
	# A truly sleeping finite body may receive no integration callback.
	# Snapshot actual sleeping zero motion, never manufacture a stale moving one.
	if not freeze and sleeping and linear_velocity.length_squared()<.000001 and angular_velocity.length_squared()<.000001:
		var frame:=Engine.get_physics_frames()
		if not _motion.has(frame):_remember(frame,global_transform,linear_velocity,angular_velocity)
func capture_barrel_manifold(actor:RigidBody3D,tire_point:Vector3,target_point:Vector3,normal:Vector3,j:float,tire_v:Vector3,tire_w:Vector3,tire_origin:Vector3,frame:int)->void:
	# Called only by the actual tire's direct Jolt contact loop. The
	# frame-stamped target state must be the same previous solver tick.
	if freeze or not is_instance_valid(actor) or not actor is TireDeformableBody or not _motion.has(frame-1):return
	if not tire_point.is_finite() or not target_point.is_finite() or not normal.is_finite() or not is_finite(j) or j<.20:return
	var before:Dictionary=_motion[frame-1]
	var id:=actor.get_instance_id()
	for old in _last_actor_ticks.keys():
		if frame-int(_last_actor_ticks[old])>120:_last_actor_ticks.erase(old)
	if frame-int(_last_actor_ticks.get(id,-999))<COOLDOWN:return
	var pose:Transform3D=before.pose
	var tire_at:=tire_v+tire_w.cross(tire_point-tire_origin)
	var target_at:=Vector3(before.v)+Vector3(before.w).cross(target_point-pose.origin)
	var closing:float=(tire_at-target_at).dot(normal)
	if not is_finite(closing) or closing<.9:return
	var reduced:=mass*actor.mass/maxf(.001,mass+actor.mass)
	var available:=.5*reduced*closing*closing
	var work:=minf(available,.5*j*closing)
	if not is_finite(work) or work<.20:return
	var local:=pose.affine_inverse()*target_point/source_scale
	# Protect source rims/ends; only a sidewall contact yields a side dent.
	if not local.is_finite() or absf(local.y)>.38 or Vector2(local.x,local.z).length()<.19:return
	var previous:Dictionary=_pending.get(id,{})
	if not previous.is_empty() and float(previous.work)>=work:return
	_pending[id]={"actor":id,"frame":frame,"impulse_ns":j,"closing_mps":closing,"work":work,"available":available,"local":local,"point":target_point,"normal":normal,"tire_before":tire_v,"tire_spin":tire_w,"target_before":before.v,"target_spin":before.w}
	if not _flush_queued:
		_flush_queued=true;_deliver.call_deferred()
func _deliver()->void:
	_flush_queued=false
	var entries:=_pending.values();_pending.clear()
	if freeze or not is_inside_tree():return
	var changed:=false
	for hit:Dictionary in entries:
		if Engine.get_physics_frames()-int(hit.frame)>2:continue
		var id:int=hit.actor
		if int(hit.frame)-int(_last_actor_ticks.get(id,-999))<COOLDOWN:continue
		_last_actor_ticks[id]=hit.frame;changed=true
		var p:Vector3=hit.local
		var theta:=atan2(p.z,p.x)
		var strength:=clampf(.004+sqrt(float(hit.work))*.0032,.005,RADIAL_CAP)
		var width:=clampf(.29+sqrt(float(hit.work))*.029,.29,.80)
		var height:=clampf(.105+sqrt(float(hit.work))*.012,.105,.23)
		var near:=-1;var distance:=INF
		for i in dents.size():
			var d:=absf(wrapf(theta-float(dents[i].angle),-PI,PI))+.9*absf(p.y-float(dents[i].y))
			if d<distance:distance=d;near=i
		if near>=0 and (distance<.28 or dents.size()>=MAX_PATCHES):
			var old:Dictionary=dents[near]
			old.depth=minf(RADIAL_CAP,float(old.depth)+strength*.35)
			old.width=maxf(float(old.width),width);old.height=maxf(float(old.height),height)
		else:dents.append({"angle":theta,"y":p.y,"depth":strength,"width":width,"height":height})
		hit["depth_source_m"]=strength
		if contacts.size()>=16:contacts.pop_front()
		contacts.append(hit)
	if changed:
		_rebuild_mesh()
		dent_changed.emit(dents.duplicate(true))
func restore_dents(patches:Array)->void:
	dents.clear()
	for p in patches:
		if dents.size()>=MAX_PATCHES:break
		if p is Dictionary:dents.append(p.duplicate(true))
	_rebuild_mesh()
func deform(q:Vector3)->Vector3:
	var rad:=Vector2(q.x,q.z)
	var r:=rad.length()
	if r<.19 or absf(q.y)>=.43:return q
	var theta:=atan2(q.z,q.x)
	var displacement:=0.0
	for d in dents:
		var a:=wrapf(theta-float(d.angle),-PI,PI)/float(d.width)
		var y:=(q.y-float(d.y))/float(d.height)
		var dist:=a*a+y*y
		if dist>=4.0:continue
		# Compact smooth footprint, exact zero away from the contact and rims.
		var weight:=exp(-dist)*(1.0-smoothstep(2.8,4.0,dist))
		displacement+=float(d.depth)*weight
	var protection:=1.0-smoothstep(.32,.43,absf(q.y))
	var inset:=clampf(displacement*protection*smoothstep(.19,.25,r),0.,minf(RADIAL_CAP,r*.14))
	var moved:=rad*(1.0-inset/r)
	return Vector3(moved.x,q.y,moved.y)
func _rebuild_mesh()->void:
	if not is_instance_valid(shell) or mesh_source==null or dents.is_empty():return
	var arrays:=mesh_source.surface_get_arrays(0).duplicate(true)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
	const E:=.0002
	for i in vertices.size():
		var q:=vertices[i]-source_center
		var next:=deform(q)
		if next==q:continue
		vertices[i]=next+source_center
		# Transform original authored normal/tangent by deformation Jacobian;
		# keep PBR UVs, winding, indices, tangent handedness and seams.
		var dx:=(deform(q+Vector3.RIGHT*E)-deform(q-Vector3.RIGHT*E))/(2.0*E)
		var dy:=(deform(q+Vector3.UP*E)-deform(q-Vector3.UP*E))/(2.0*E)
		var dz:=(deform(q+Vector3.BACK*E)-deform(q-Vector3.BACK*E))/(2.0*E)
		var jac:=Basis(dx,dy,dz)
		if not is_finite(jac.determinant()) or absf(jac.determinant())<.2:continue
		var n:Vector3=(jac.inverse().transposed()*normals[i]).normalized()
		var t:=Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
		t=(jac*t).slide(n).normalized()
		if n.is_finite() and t.is_finite() and n.length_squared()>.9 and t.length_squared()>.9:
			normals[i]=n;tangents[4*i]=t.x;tangents[4*i+1]=t.y;tangents[4*i+2]=t.z
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mesh_source.surface_get_material(0));shell.mesh=mesh
