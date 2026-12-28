class_name CareerMovableProp
extends RigidBody3D
## Real finite Jolt body; steel shell dents are persistent VISUAL plastic
## deformation. Legacy preserves its cylinder; the optional plastic review
## installs conservative local rigid contact bands after a genuine impact.
signal solver_contact(data:Dictionary)
const FLAG="--career-moving-props"
const PLASTIC_FLAG="--career-plastic-barrel-review"
const PLASTIC_NEGATIVE="--no-career-plastic-barrel-review"
const PlasticProxy=preload("res://scripts/plastic_barrel_proxy.gd")
const BARREL_RADIUS=.42
const BARREL_HEIGHT=1.0
const BARREL_MASS=19.0
const CRATE_SIZE=Vector3(.96,1.0,.96)
const CRATE_MASS=12.0
const CRATE_PANEL=.045
var is_barrel:=false
var parked:=true
var retired:=false
var parked_v:=Vector3.ZERO
var parked_w:=Vector3.ZERO
var prev_v:=Vector3.ZERO
var prev_w:=Vector3.ZERO
var prior_source_velocity:=Vector3.ZERO
var source:RigidBody3D
var debris_root:Node3D
var last_actor_ticks:Dictionary={}
var shell:MeshInstance3D
var dents:Array[Dictionary]=[]
var pieces:Array[Dictionary]=[]
var original_material:Material
var physical_contact_count:=0
var plastic_review:=false
var plastic_revision:=0
var plastic_clipped_bands:=0
var plastic_state_preserved:=true
var plastic_shapes:Array[CollisionShape3D]=[]

static func enabled()->bool:return FLAG in OS.get_cmdline_user_args()

static func plastic_enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return PLASTIC_FLAG in args and PLASTIC_NEGATIVE not in args

static func use_for_kind(kind:int)->bool:
	return kind in [0,1] and (enabled() or (kind==1 and plastic_enabled()))

static func crate_panels()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var total:=0.0
	for axis in 3:
		var s:=CRATE_SIZE
		s[axis]=CRATE_PANEL
		for other in range(axis):s[other]-=2.*CRATE_PANEL
		for side in [-1.,1.]:
			var p:=Vector3.ZERO
			p[axis]=side*(CRATE_SIZE[axis]-CRATE_PANEL)*.5
			var volume:=s.x*s.y*s.z
			total+=volume
			out.append({"size":s,"offset":p,"mass":volume})
	for panel in out:panel.mass=float(panel.mass)*CRATE_MASS/total
	return out

static func box_inertia(m:float,s:Vector3)->Vector3:
	return m/12.0*Vector3(s.y*s.y+s.z*s.z,s.x*s.x+s.z*s.z,s.x*s.x+s.y*s.y)

static func crate_inertia()->Vector3:
	var result:=Vector3.ZERO
	for panel in crate_panels():
		var r:Vector3=panel.offset
		result+=box_inertia(panel.mass,panel.size)+float(panel.mass)*Vector3(r.y*r.y+r.z*r.z,r.x*r.x+r.z*r.z,r.x*r.x+r.y*r.y)
	return result

func setup(barrel:bool,material:Material)->void:
	is_barrel=barrel
	plastic_review=barrel and plastic_enabled()
	original_material=material
	mass=BARREL_MASS if barrel else CRATE_MASS
	inertia=Vector3(mass*(BARREL_RADIUS*BARREL_RADIUS*.5+BARREL_HEIGHT*BARREL_HEIGHT/12.),mass*BARREL_RADIUS*BARREL_RADIUS,mass*(BARREL_RADIUS*BARREL_RADIUS*.5+BARREL_HEIGHT*BARREL_HEIGHT/12.)) if barrel else crate_inertia()
	# The original cylinder's center is the origin. Keep that mass center
	# and the existing explicit inertia through the asymmetric plastic proxy;
	# this bounded model does not simulate material redistribution.
	if plastic_review:
		center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass=Vector3.ZERO
	freeze=true;continuous_cd=true;contact_monitor=true;max_contacts_reported=16
	collision_layer=2;collision_mask=1|2|4|8
	linear_damp=.06;angular_damp=.08
	var pm:=PhysicsMaterial.new()
	pm.friction=.68 if barrel else .76
	pm.bounce=.055 if barrel else .09
	physics_material_override=pm
	var c:=CollisionShape3D.new()
	if barrel:
		var cylinder:=CylinderShape3D.new();cylinder.radius=BARREL_RADIUS;cylinder.height=BARREL_HEIGHT;c.shape=cylinder
	else:
		var box:=BoxShape3D.new();box.size=CRATE_SIZE;c.shape=box
	add_child(c)
	if plastic_review:plastic_shapes.append(c)
	if barrel:
		shell=MeshInstance3D.new();shell.name="PlasticDentVisual";shell.material_override=material
		add_child(shell);rebuild_shell()
	else:
		for panel in crate_panels():
			var mesh:=BoxMesh.new();mesh.size=panel.size
			var v:=MeshInstance3D.new();v.mesh=mesh;v.position=panel.offset;v.material_override=material;add_child(v)

func bind_sources(tire:RigidBody3D,debris:Node3D)->void:
	if source!=tire and is_instance_valid(tire):prior_source_velocity=tire.linear_velocity
	source=tire;debris_root=debris

func park(enable:bool)->void:
	if retired or enable==parked:return
	parked=enable
	if enable:
		parked_v=linear_velocity;parked_w=angular_velocity;freeze=true
	else:
		freeze=false;linear_velocity=parked_v;angular_velocity=parked_w;prev_v=parked_v;prev_w=parked_w

func retire()->void:
	retired=true;freeze=true;collision_layer=0;collision_mask=0;hide()

func _is_actor(actor:RigidBody3D)->bool:
	return is_instance_valid(actor) and (actor==source or (is_instance_valid(debris_root) and actor.get_parent()==debris_root))

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if parked or retired:return
	var best:Dictionary={}
	for i in state.get_contact_count():
		var actor:=state.get_contact_collider_object(i) as RigidBody3D
		if not _is_actor(actor):continue
		var impulse_vector:=state.get_contact_impulse(i)
		var j:=impulse_vector.length()
		if j<.045 or j<=float(best.get("impulse_ns",0.0)):continue
		var now:=Engine.get_physics_frames()
		if now-int(last_actor_ticks.get(actor.get_instance_id(),-999))<12:continue
		var point:=state.get_contact_local_position(i)
		# Use the actual sampled *pre-contact* incoming velocity (main
		# tire's normal game physics sample or previous body tick).
		# This is relative translational energy available, not measured
		# plastic work. Do not inflate it with impulse squared/restitution.
		var before_actor:Vector3=actor.get_meta("career_pre_impact_v",prior_source_velocity if actor==source else actor.linear_velocity)
		var relative_v:=before_actor-prev_v
		var reduced:=mass*actor.mass/(mass+actor.mass)
		var energy:=.5*reduced*relative_v.length_squared()
		best={"actor":actor,"direct":actor==source,"impulse_ns":j,"relative_energy_j":energy,
			"relative_speed":relative_v.length(),"contact":point,"local_contact":state.transform.affine_inverse()*point,
			"body_before":prev_v,"body_after":state.linear_velocity,"body_spin":state.angular_velocity,
			"pose":state.transform,"evidence_type":"solver_manifold"}
		if plastic_review:
			# get_contact_local_position() is world-coordinate in Godot 4.8.
			# Only the measured impulse along the shell's radial side normal
			# and estimated closing energy contribute to inward plastic yield.
			# A cap hit or glancing/separating motion cannot dent the side.
			var local:Vector3=best.local_contact
			var radial:=Vector3(local.x,0.,local.z)
			var eligible:=absf(local.y)<.42 and radial.length()>=.24
			var outward:Vector3=state.transform.basis*radial.normalized() if eligible else Vector3.ZERO
			var normal_speed:=maxf(0.,-relative_v.dot(outward))
			best["plastic_normal_impulse_ns"]=absf(impulse_vector.dot(outward))
			best["plastic_normal_energy_estimate_j"]=.5*reduced*normal_speed*normal_speed
	prev_v=state.linear_velocity;prev_w=state.angular_velocity
	if is_instance_valid(source):prior_source_velocity=source.linear_velocity
	if not best.is_empty():
		last_actor_ticks[best.actor.get_instance_id()]=Engine.get_physics_frames()
		physical_contact_count+=1
		_deliver.call_deferred(best)

func _deliver(data:Dictionary)->void:
	if retired or parked:return
	if is_barrel:
		if plastic_review:
			# _deliver is deferred from _integrate_forces; collider replacement
			# is outside the solver callback. The first contact already happened
			# against the unchanged cylinder. No transform or velocity writes.
			data["dent_depth_m"]=_plastic_dent(data.local_contact,float(data.get("plastic_normal_impulse_ns",0.)),float(data.get("plastic_normal_energy_estimate_j",0.)))
			data["plastic_revision"]=plastic_revision
			data["plastic_clipped_bands"]=plastic_clipped_bands
			data["plastic_state_preserved"]=plastic_state_preserved
		else:data["dent_depth_m"]=dent(data.local_contact,data.impulse_ns,data.relative_energy_j)
	solver_contact.emit(data)

func _plastic_dent(local:Vector3,impulse:float,energy:float)->float:
	if not plastic_review or not local.is_finite() or not is_finite(impulse) or not is_finite(energy) or impulse<.08 or energy<.08:return 0.
	var angle:=atan2(local.z,local.x)
	var y:=clampf(local.y,-.40,.40)
	var depth:=clampf(sqrt(energy)*.009+impulse*.0012,.003,BARREL_RADIUS*.28)
	var width:=clampf(.23+sqrt(energy)*.013,.23,.90)
	# Merge repeat hits only at the actual nearby patch. If the bounded
	# eight-patch budget is spent, retain old damage rather than repaint it
	# at an unrelated new location or report a phantom deformation.
	var nearest:=-1
	var distance:=INF
	for i in dents.size():
		var patch:Dictionary=dents[i]
		var d:=pow(wrapf(angle-float(patch.angle),-PI,PI)/maxf(width,float(patch.width)),2.)+pow((y-float(patch.y))/(.14+maxf(width,float(patch.width))*.14),2.)
		if d<.5 and d<distance:nearest=i;distance=d
	if nearest>=0:
		var patch:Dictionary=dents[nearest]
		if depth<=float(patch.depth) and width<=float(patch.width):return 0.
		patch.depth=maxf(float(patch.depth),depth);patch.width=maxf(float(patch.width),width)
	elif dents.size()<8:dents.append({"angle":angle,"y":y,"depth":depth,"width":width})
	else:return 0.
	rebuild_shell()
	_rebuild_plastic_proxy()
	return depth

func _rebuild_plastic_proxy()->void:
	var bands:=PlasticProxy.make_bands(BARREL_RADIUS,BARREL_HEIGHT,dents)
	var clipped:=0
	for band in bands:
		if band.clipped:clipped+=1
	# Avoid replacing the exact cylinder for a sub-4mm contact approximation.
	if clipped==0:return
	var replacements:Array[CollisionShape3D]=[]
	for band in bands:
		var collider:=CollisionShape3D.new();collider.shape=band.shape;collider.position.y=band.y
		replacements.append(collider)
	var prior_pose:=global_transform
	var prior_linear:=linear_velocity
	var prior_angular:=angular_velocity
	var prior_mass:=mass
	var prior_inertia:=inertia
	for old in plastic_shapes:
		remove_child(old);old.queue_free()
	for replacement in replacements:add_child(replacement)
	plastic_shapes=replacements
	plastic_clipped_bands=clipped
	plastic_revision+=1
	plastic_state_preserved=plastic_state_preserved and global_transform==prior_pose and linear_velocity==prior_linear and angular_velocity==prior_angular and mass==prior_mass and inertia==prior_inertia

# Barrel dent is derived from actual solver impulse and local position; caps
# preserve ring silhouette and the original rigid collision envelope.
func dent(local:Vector3,impulse:float,energy:float)->float:
	if not is_barrel or impulse<.08 or energy<.08:return 0.
	var angle:=atan2(local.z,local.x)
	var y:=clampf(local.y,-.40,.40)
	var depth:=clampf(sqrt(energy)*.009+impulse*.0012,.003,BARREL_RADIUS*.28)
	var width:=clampf(.23+sqrt(energy)*.013,.23,.90)
	var patch:Dictionary={"angle":angle,"y":y,"depth":depth,"width":width}
	if dents.size()>=5:
		var nearest:=0
		var distance:=INF
		for i in dents.size():
			var d:=absf(wrapf(angle-float(dents[i].angle),-PI,PI))+absf(y-float(dents[i].y))
			if d<distance:nearest=i;distance=d
		dents[nearest].depth=maxf(dents[nearest].depth,depth)
	else:dents.append(patch)
	rebuild_shell()
	return depth

func shell_radius(theta:float,y:float)->float:
	var band:=0.0
	for h in [-.43,-.23,.23,.43]:band=maxf(band,.014*exp(-pow((y-h)/.022,2.0)))
	var indentation:=0.0
	for d in dents:
		var a:=wrapf(theta-float(d.angle),-PI,PI)
		var q:=pow(a/float(d.width),2.)+pow((y-float(d.y))/(.14+float(d.width)*.14),2.)
		# Soft inward crease plus a small rolled edge, never an explosion.
		indentation+=float(d.depth)*(exp(-q)-.075*exp(-pow(sqrt(q)-1.4,2.)*9.))
	var end_protect:=1.-smoothstep(.41,.5,absf(y))
	return BARREL_RADIUS-0.014+band-clampf(indentation,-.008,BARREL_RADIUS*.28)*end_protect

func rebuild_shell()->void:
	const RINGS=32
	const SIDES=64
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var tangent:=PackedFloat32Array()
	var ix:=PackedInt32Array()
	for row in RINGS+1:
		var y:=lerpf(-.5,.5,float(row)/RINGS)
		for j in SIDES+1:
			var a:=TAU*float(j)/SIDES
			var r:=shell_radius(a,y)
			vertices.append(Vector3(cos(a)*r,y,sin(a)*r))
			var dy:=(shell_radius(a,y+.002)-shell_radius(a,y-.002))/.004
			var da:=(shell_radius(a+.002,y)-shell_radius(a-.002,y))/.004
			normals.append((Vector3(cos(a),-dy,sin(a))-Vector3(-sin(a),0,cos(a))*da/r).normalized())
			uv.append(Vector2(float(j)/SIDES,float(row)/RINGS))
			var t:=Vector3(-sin(a),0,cos(a)).normalized()
			tangent.append_array(PackedFloat32Array([t.x,t.y,t.z,1.0]))
	for row in RINGS:
		for j in SIDES:
			var a:=row*(SIDES+1)+j
			var b:=a+SIDES+1
			ix.append_array(PackedInt32Array([a,a+1,b+1,a,b+1,b]))
	for side in [-1.,1.]:
		var center:=vertices.size();vertices.append(Vector3(0,side*.5,0));normals.append(Vector3(0,side,0));uv.append(Vector2(.5,.5));tangent.append_array(PackedFloat32Array([1.,0.,0.,1.]))
		for j in SIDES+1:
			var a:=TAU*float(j)/SIDES
			vertices.append(Vector3(cos(a)*(BARREL_RADIUS-.014),side*.5,sin(a)*(BARREL_RADIUS-.014)))
			normals.append(Vector3(0,side,0));uv.append(Vector2(.5+.5*cos(a),.5+.5*sin(a)));tangent.append_array(PackedFloat32Array([1.,0.,0.,1.]))
		for j in SIDES:
			if side>0:ix.append_array(PackedInt32Array([center,center+1+j,center+2+j]))
			else:ix.append_array(PackedInt32Array([center,center+2+j,center+1+j]))
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TANGENT]=tangent;arrays[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shell.mesh=mesh

# Physical fracture gate is independent of the scoring classification.
# Only this actual body's measured solver contact, direct tire, recent
# collider-matched radial tread witness and read-only/recordless fitting
# permission can lower the brittle wooden panel design threshold. Never
# modify data.relative_energy_j, measured impulse, or fragment body state.
func fracture_gate(data:Dictionary,runtime:RefCounted=null)->Dictionary:
	var energy:=float(data.get("relative_energy_j",0.));var impulse:=float(data.get("impulse_ns",0.))
	var threshold:=24.0;var stock_qualified:=not is_barrel and impulse>=9.0 and energy>=threshold
	var witness:Dictionary={};var measured_work:=0.0
	if not is_barrel and impulse>=9.0 and energy<threshold and runtime!=null and data.get("evidence_type","")=="solver_manifold" and bool(data.get("direct",false)) and is_instance_valid(source) and data.get("actor")==source and source is TireDeformableBody and runtime.has_method("fitting_yield") and runtime.has_method("fitting_recordless") and bool(runtime.call("fitting_recordless")):
		# The actual tire's own solver witness must refer to THIS prop collider,
		# not a nearby ground/animal contact or a caller-supplied boolean.
		if runtime.has_method("resolved_fitting_id") and runtime.call("resolved_fitting_id")=="ice_studs" and source.get_meta("mechanical_fitting_id","stock")=="ice_studs":
			var tire_actor:=source as TireDeformableBody
			witness=tire_actor.fitting_tread_evidence(self)
			if not witness.is_empty() and data.get("contact") is Vector3 and witness.point is Vector3 and witness.point.distance_to(data.contact)<=maxf(.15,tire_actor.deformation.width):
				measured_work=float(witness.normal_work_j)
				# This finite moving-prop fracture model has always used *relative
				# translational energy*, not normal work on one solver patch. The
				# positive work/impulse is a same-collider tread witness only;
				# never add it to the measured relative energy budget.
				if is_finite(energy) and is_finite(measured_work) and measured_work>0.0 and float(witness.impulse_ns)>0.0:
					var candidate:=threshold*float(runtime.call("fitting_yield","brittle_wood",true))
					if energy>=candidate:threshold=candidate
	var qualifies:=not is_barrel and impulse>=9.0 and energy>=threshold
	return {"fractured":qualifies,"stock_qualified":stock_qualified,"stud_assisted":qualifies and not stock_qualified,"threshold_j":threshold,"relative_energy_j":energy,"impulse_ns":impulse,"measured_tread_work_j":measured_work}
func should_fracture(data:Dictionary,runtime:RefCounted=null)->bool:
	return bool(fracture_gate(data,runtime).fractured)

func fracture(data:Dictionary,parent:Node3D,runtime:RefCounted=null)->Dictionary:
	if retired or not should_fracture(data,runtime):return {}
	var p:Transform3D=data.pose
	var v:Vector3=data.body_after
	var w:Vector3=data.body_spin
	var total:=Vector3.ZERO
	var energy:=0.0
	var sum_mass:=0.0
	var created:Array[RigidBody3D]=[]
	retire()
	for panel in crate_panels():
		var body:=RigidBody3D.new();body.name="CratePanel"
		body.mass=panel.mass;body.inertia=box_inertia(panel.mass,panel.size)
		body.collision_layer=8;body.collision_mask=1|2|4|8;body.continuous_cd=true
		body.contact_monitor=true;body.max_contacts_reported=8
		body.physics_material_override=physics_material_override
		var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=panel.size-Vector3.ONE*.002;c.shape=box;body.add_child(c)
		var visual:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=panel.size;visual.mesh=mesh;visual.material_override=original_material;body.add_child(visual)
		parent.add_child(body)
		var r:=p.basis*Vector3(panel.offset)
		body.global_transform=Transform3D(p.basis,p.origin+r)
		body.linear_velocity=v+w.cross(r);body.angular_velocity=w
		total+=body.mass*body.linear_velocity
		var local_spin:=p.basis.inverse()*w
		energy+=.5*body.mass*body.linear_velocity.length_squared()+.5*local_spin.dot(body.inertia*local_spin)
		sum_mass+=body.mass
		created.append(body)
	var local_spin:=p.basis.inverse()*w
	return {"fragments":created,"mass_kg":sum_mass,"momentum_error_ns":(total-mass*v).length(),"body_energy_j":.5*mass*v.length_squared()+.5*local_spin.dot(inertia*local_spin),"fragment_energy_j":energy}
