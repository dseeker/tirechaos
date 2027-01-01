class_name TireContactDeformer
extends RefCounted
## Contact-driven *render* deformation; this never changes Jolt mass, collider,
## transform, velocities, impulses or scores. Two independently damped patches
## follow actual world-space contact planes while loaded, and advect with the
## rolling rubber once unloaded. All parameters are bounded for a hollow shell.

const MAX_SQUASH:=0.34
const MAX_STRETCH:=0.065
const OMEGA:=28.0 # rad/s, deformation spring
const DAMPING:=0.43 # underdamped recovery
const MATCH_DOT:=0.57
const MERGE_DOT:=0.82
const TYPE_COMPLIANCE:=[1.0,1.08,0.78,1.14,1.12,0.82,1.0,1.02,1.16,0.90]
var radius:=0.4
var width:=0.25
var compliance:=1.0
var max_squash:=MAX_SQUASH
var max_stretch:=MAX_STRETCH
var bead_radius:=-1.0
var registration_profile:Array[Vector2]=[]
var patches: Array[Patch]=[Patch.new(),Patch.new()]
var contact_count:=0
var normal_impulse:=0.0
var max_delta_v:=0.0
var peak_squash:=0.0
var peak_stretch:=0.0
var last_trace_peak:=0.0
var last_trace_contacts:=false
var last_trace_time:=-99.0
var update_count:=0
var registration:=Vector3.ZERO
# Optional canonical visual input order only. Original Jolt/raw telemetry is
# never sorted or modified; no simulation or scoring state is written here.
var deterministic_manifold_order:=false

class Patch:
	var local_normal:=Vector3.DOWN # outward from center, points to contact plane
	var local_point:=Vector3(0,-0.4,0)
	var world_normal:=Vector3.DOWN
	var strain:=0.0
	var rate:=0.0
	var active:=false
	var impulse:=0.0
	var impact_dv:=0.0
	var anchor_weight:=0.0

func configure(spec:Dictionary,index:int) -> void:
	radius=float(spec.radius)
	width=float(spec.width)
	bead_radius=float(spec.get("bead_radius",-1.0))
	var section:=radius-maxf(0.0,bead_radius)
	registration_profile.clear()
	if bead_radius>=0:
		# Use the actual reference-section rather than a scaled car shell.
		var outline:Array[Vector2]=preload("res://scripts/career_tire_art.gd").meridian(spec.family)
		for p in outline:
			registration_profile.append(Vector2((bead_radius+section*p.x)/radius,p.y))
	else:
		registration_profile.assign([Vector2(1.0,0.0),Vector2(1.0,0.13),Vector2(0.995,0.26),Vector2(0.981,0.35),Vector2(0.948,0.43),Vector2(0.89,0.49),Vector2(0.81,0.51),Vector2(0.73,0.49)])
	max_squash=minf(MAX_SQUASH,.34*section/radius) if spec.has("bead_radius") else MAX_SQUASH
	max_stretch=minf(MAX_STRETCH,.12*section/radius) if spec.has("bead_radius") else MAX_STRETCH
	compliance=float(TYPE_COMPLIANCE[clampi(index,0,TYPE_COMPLIANCE.size()-1)])
	for patch in patches: patch.local_point=Vector3.DOWN*radius

static func impulse_squash(dv:float) -> float:
	# Solver normal impulse / actual kg = equivalent change in velocity. This
	# is more meaningful than the tire's total translational speed at a hit.
	if dv<0.65: return 0.0
	if dv<5.0: return lerpf(0.035,0.145,smoothstep(0.65,5.0,dv))
	if dv<10.0: return lerpf(0.145,0.285,smoothstep(5.0,10.0,dv))
	return lerpf(0.285,MAX_SQUASH,smoothstep(10.0,16.0,dv))

static func _visual_contact_before(a:Dictionary,b:Dictionary)->bool:
	# Full finite actual semantic key, no object IDs, quantization or
	# synthetic contacts. Equal full keys yield identical arithmetic.
	var aj:float=a.impulse;var bj:float=b.impulse
	if aj!=bj:return aj>bj
	var an:Vector3=a.normal;var bn:Vector3=b.normal
	if an.x!=bn.x:return an.x<bn.x
	if an.y!=bn.y:return an.y<bn.y
	if an.z!=bn.z:return an.z<bn.z
	var ap:Vector3=a.point;var bp:Vector3=b.point
	if ap.x!=bp.x:return ap.x<bp.x
	if ap.y!=bp.y:return ap.y<bp.y
	return ap.z<bp.z
static func visual_contact_order(contacts:Array[Dictionary])->Array[Dictionary]:
	var finite:Array[Dictionary]=[]
	# Exact inherited visual seam filter; leave invalid records untouched in
	# the original array and keep the original contact_count receipt.
	for item in contacts:
		var j:float=item.impulse;var n:Vector3=item.normal;var p:Vector3=item.point
		if is_finite(j) and n.is_finite() and p.is_finite() and j>0.00001 and n.length_squared()>=.5:finite.append(item)
	finite.sort_custom(_visual_contact_before)
	return finite

func advance(transform:Transform3D, contacts:Array[Dictionary], mass:float, gravity:float, dt:float) -> void:
	update_count+=1
	contact_count=contacts.size()
	normal_impulse=0.0
	max_delta_v=0.0
	var groups: Array[Dictionary]=[]
	var inv:=transform.basis.inverse()
	var visual_contacts:Array[Dictionary]=visual_contact_order(contacts) if deterministic_manifold_order else contacts
	for item in visual_contacts:
		var j:float=item.impulse
		var normal:Vector3=item.normal
		var point:Vector3=item.point
		if not (is_finite(j) and normal.is_finite() and point.is_finite()) or j<=0.00001 or normal.length_squared()<0.5: continue
		normal=normal.normalized()
		normal_impulse+=j
		var existing:=-1
		for i in groups.size():
			if normal.dot(groups[i].normal_sum.normalized())>MERGE_DOT:
				existing=i
				break
		if existing<0:
			groups.append({"normal_sum":normal*j,"point_sum":point*j,"j":j})
		else:
			groups[existing].normal_sum+=normal*j
			groups[existing].point_sum+=point*j
			groups[existing].j+=j
	groups.sort_custom(func(a,b):return a.j>b.j)
	if groups.size()>patches.size(): groups.resize(patches.size())
	var assigned: Array[bool]=[false,false]
	var assignment: Array[Dictionary]=[{},{}]
	# First match continuing world-space contact directions; rolling around the
	# axle does not cause the tire's load patch to orbit with the tread.
	for cluster in groups:
		var n:Vector3=cluster.normal_sum.normalized()
		var best:=-1
		var best_dot:=MATCH_DOT
		for i in patches.size():
			if assigned[i]: continue
			var patch:=patches[i]
			var orientation:Vector3=patch.world_normal if patch.active else (transform.basis*patch.local_normal).normalized()
			var alignment:=orientation.dot(n)
			if alignment>best_dot:
				best=i
				best_dot=alignment
		if best>=0:
			assignment[best]=cluster
			assigned[best]=true
		else:
			# Allocate the least deformed free patch for a new impact.
			var weakest:=-1
			var strength:=1e6
			for i in patches.size():
				if not assigned[i] and absf(patches[i].strain)<strength:
					weakest=i
					strength=absf(patches[i].strain)
			if weakest>=0:
				patches[weakest].strain=0.0
				patches[weakest].rate=0.0
				patches[weakest].impact_dv=0.0
				patches[weakest].anchor_weight=0.0
				assignment[weakest]=cluster
				assigned[weakest]=true
	var h:=clampf(dt,0.0001,1.0/45.0)
	for i in patches.size():
		var patch:=patches[i]
		var target:=0.0
		patch.impulse=0.0
		if assigned[i]:
			var cluster:=assignment[i]
			var j:float=cluster.j
			var normal:Vector3=cluster.normal_sum.normalized()
			var world_point:Vector3=cluster.point_sum/j
			patch.world_normal=normal
			patch.local_normal=(inv*normal).normalized()
			patch.local_point=inv*(world_point-transform.origin)
			# Preserve a plausible contact point if the backend reports an
			# overlapping manifold point outside the nominal collision shell.
			patch.local_point.x=clampf(patch.local_point.x,-radius,radius)
			patch.local_point.y=clampf(patch.local_point.y,-radius,radius)
			patch.local_point.z=clampf(patch.local_point.z,-width*0.54,width*0.54)
			patch.impulse=j
			var impact_dv:=j/maxf(mass,0.001)
			max_delta_v=maxf(max_delta_v,impact_dv)
			var load_ratio:=j/maxf(mass*maxf(gravity,9.81)*h,0.001)
			target=minf(0.085,0.037*compliance*sqrt(clampf(load_ratio,0.0,8.0)))
			var shock:=minf(max_squash,impulse_squash(impact_dv)*compliance)
			# Short impulses can last just one solver tick. Capture the shock
			# directly instead of averaging it until invisible.
			if shock>target and (not patch.active or impact_dv>patch.impact_dv*1.20 or shock>patch.strain):
				patch.strain=maxf(patch.strain,shock)
				patch.rate=maxf(0.0,patch.rate)
			patch.impact_dv=impact_dv
			patch.active=true
			patch.anchor_weight=1.0
		else:
			patch.active=false
			patch.anchor_weight*=exp(-h*22.0)
			patch.impact_dv=0.0
			patch.world_normal=(transform.basis*patch.local_normal).normalized()
		var a:=OMEGA*OMEGA*(target-patch.strain)-2.0*DAMPING*OMEGA*patch.rate
		patch.rate+=a*h
		patch.strain+=patch.rate*h
		if patch.strain>=max_squash:
			patch.strain=max_squash
			patch.rate=minf(0.0,patch.rate)
		elif patch.strain<=-max_stretch:
			patch.strain=-max_stretch
			patch.rate=maxf(0.0,patch.rate)
		if not patch.active and absf(patch.strain)<0.0004 and absf(patch.rate)<0.018:
			patch.strain=0.0
			patch.rate=0.0
		peak_squash=maxf(peak_squash,patch.strain)
		peak_stretch=maxf(peak_stretch,-patch.strain)
	registration=_compute_registration()

func snapshot() -> Dictionary:
	var a:=patches[0]
	var b:=patches[1]
	return {"a":Vector4(a.local_normal.x,a.local_normal.y,a.local_normal.z,a.strain),
		"b":Vector4(b.local_normal.x,b.local_normal.y,b.local_normal.z,b.strain),
		"point_a":a.local_point,"point_b":b.local_point,
		"impulse":normal_impulse,"contacts":contact_count,
		"delta_v":max_delta_v,"registration":registration}

func apply(material:ShaderMaterial, pose:Dictionary={}) -> void:
	if not is_instance_valid(material): return
	if pose.is_empty(): pose=snapshot()
	material.set_shader_parameter("contact_patch_a",pose.a)
	material.set_shader_parameter("contact_patch_b",pose.b)
	material.set_shader_parameter("contact_point_a",pose.point_a)
	material.set_shader_parameter("contact_point_b",pose.point_b)
	material.set_shader_parameter("contact_registration",pose.get("registration",Vector3.ZERO))

func trace_sample(now:float) -> Dictionary:
	var squash:=maxf(0.0,maxf(patches[0].strain,patches[1].strain))
	var loaded:=patches[0].active or patches[1].active
	var first_contact:=loaded and not last_trace_contacts
	var hard:=squash>=0.12 and (squash>last_trace_peak+0.035 or now-last_trace_time>0.5)
	var recovery:=not loaded and last_trace_contacts
	last_trace_contacts=loaded
	if not (first_contact or hard or recovery): return {}
	last_trace_peak=squash
	last_trace_time=now
	var out:=snapshot()
	return {"normal_impulse_ns":normal_impulse,"normal_delta_v_mps":max_delta_v,
		"contacts":contact_count,"loaded":loaded,"squash":squash,
		"stretch":maxf(0.0,maxf(-patches[0].strain,-patches[1].strain)),
		"patch_a":[out.a.x,out.a.y,out.a.z,out.a.w],
		"patch_b":[out.b.x,out.b.y,out.b.z,out.b.w],
		"point_a":LabTrace.vec(out.point_a),"point_b":LabTrace.vec(out.point_b),"registration":LabTrace.vec(registration)}

# The unchanged cylinder holds the physical center a full radius above a
# contact plane. Translate the *visual* carcass toward its contact plane by
# the sampled reduction in shell support, so flattening doesn't make it float.
# Sample the rounded envelope, not a fictional square cylinder corner. Two
# nonparallel constraints are solved together; incompatible/opposed loads
# choose the dominant plane and the bounded displacement.
func _compute_registration() -> Vector3:
	var d: Array[float]=[0.0,0.0]
	var pose:=snapshot()
	for i in patches.size():
		var p:=patches[i]
		if p.strain<=0.001 or p.anchor_weight<=0.001: continue
		var n:=p.local_normal
		# Ordinary rolling support is a near-radial, low-strain contact. The
		# analytic small-strain solution avoids heavy sampling during most
		# physics ticks; exact envelope sampling is reserved for impacts and
		# tilted sidewall contacts.
		if p.strain<0.085 and absf(n.z)<0.20:
			d[i]=(radius*Vector2(n.x,n.y).length()+width*0.51*absf(n.z))*p.strain*(1.0-0.40*absf(n.z))*p.anchor_weight
			continue
		var center_angle:=atan2(n.y,n.x) if Vector2(n.x,n.y).length_squared()>0.01 else atan2(p.local_point.y,p.local_point.x)
		var best_raw:=-1e6
		var best_deformed:=-1e6
		# Across the contact-facing outer crown and shoulder profiles (the
		# same dimensional envelope as TireMesh.build_carcass).
		for a in 13:
			var theta:=center_angle+(float(a)-6.0)*PI/6.0
			var radial:=Vector3(cos(theta),sin(theta),0)
			for cross_section in registration_profile:
				for side in [-1.0,1.0]:
					var v:Vector3=radial*cross_section.x*radius+Vector3.BACK*cross_section.y*side*width
					best_raw=maxf(best_raw,v.dot(n))
					best_deformed=maxf(best_deformed,deform_vertex(v,pose).dot(n))
		d[i]=maxf(0.0,best_raw-best_deformed)*p.anchor_weight
	var a:=patches[0].local_normal
	var b:=patches[1].local_normal
	var dot_ab:=a.dot(b)
	var shift:=Vector3.ZERO
	if d[0]<0.00001: shift=b*d[1]
	elif d[1]<0.00001: shift=a*d[0]
	elif absf(dot_ab)<0.85:
		var denom:=1.0-dot_ab*dot_ab
		shift=a*((d[0]-dot_ab*d[1])/denom)+b*((d[1]-dot_ab*d[0])/denom)
	else: shift=a*d[0] if d[0]>d[1] else b*d[1]
	return shift.limit_length(radius*0.38)

# CPU mirror of rubber.gdshader's local patch displacement; tests inspect the
# actual generated shell vertices instead of relying on shader uniforms only.
func deform_vertex(v:Vector3, pose:Dictionary={}) -> Vector3:
	if pose.is_empty(): pose=snapshot()
	return v+displacement(v,pose.a,pose.point_a,radius,width,bead_radius)+displacement(v,pose.b,pose.point_b,radius,width,bead_radius)

static func displacement(v:Vector3, patch:Vector4, point:Vector3,r:float,w:float,bead_radius:float=-1.0) -> Vector3:
	var squash:float=patch.w
	if absf(squash)<0.00001: return Vector3.ZERO
	var n:=Vector3(patch.x,patch.y,patch.z).normalized()
	var radial:=Vector2(v.x,v.y).length()
	var radial_point:=Vector2(point.x,point.y).length()
	var support:=r*Vector2(n.x,n.y).length()+w*0.51*absf(n.z)
	var along:=v.dot(n)
	var depth:=along/maxf(support,0.001)
	var spot:=smoothstep(0.30,0.93,depth)
	if radial_point>r*0.32 and radial>0.001:
		var alignment:=Vector2(v.x,v.y).normalized().dot(Vector2(point.x,point.y).normalized())
		spot*=smoothstep(-0.15,0.70,alignment)
	var bead:=smoothstep(bead_radius,bead_radius+(r-bead_radius)*0.45,radial) if bead_radius>=0 else smoothstep(r*0.60,r*0.84,radial)
	var axial_bias:=clampf(point.z/maxf(w*0.5,0.0001),-1.0,1.0)
	# Deform a radial column by its *outer envelope* projection, not its
	# own depth. Outer tread and inner liner share the flatten displacement,
	# preserving wall thickness instead of pinching both to the same plane.
	var envelope:=along
	if radial>0.001: envelope=(Vector2(v.x,v.y)/radial*r).dot(Vector2(n.x,n.y))+v.z*n.z
	var flatten:=maxf(0.0,envelope-support*(1.0-squash))*spot*bead*(1.0-0.40*absf(n.z)) if squash>0.0 else 0.0
	var result:Vector3=-n*flatten
	if squash<0.0: result+=n*(-squash*support*spot*bead)
	# Poisson-like bulging (not an incompressibility solve) biased to the
	# contact shoulder. Bead lips stay protected; liner follows exterior.
	var compression:=maxf(0.0,squash)
	var axial_gain:=compression*0.92*spot*bead*(1.0-absf(n.z))
	result.z+=v.z*axial_gain*(1.0+axial_bias*0.48*signf(v.z))
	var t:=Vector3(-n.y,n.x,0)
	if t.length_squared()>0.05:
		t=t.normalized()
		var shoulder:=smoothstep(0.12,0.52,absf(v.dot(t))/r)
		result+=t*v.dot(t)*compression*0.18*spot*bead*shoulder
	return result
