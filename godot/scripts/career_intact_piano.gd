class_name CareerIntactPiano
extends RigidBody3D
## Default-OFF desktop source-only pilot. One genuine finite body, no fracture.
signal solver_contact(data:Dictionary)
const FLAG="--career-intact-piano-review"
const NEGATIVE="--no-career-intact-piano-review"
const SLEEP_FLAG="--career-intact-piano-sleep-review"
const SLEEP_NEGATIVE="--no-career-intact-piano-sleep-review"
const RECIPE="abandoned_upright_piano"
const MASS=88.0
const CENTER=Vector3(-.000226233807344073,.254291608209926,.0626627391830335)
const PRINCIPAL=Vector3(13.73162102637509,16.71678084395942,23.6247980616803)
const FRAME=Basis(Vector3(.999998930016814,.00108499900960024,.000981194362473750),Vector3(-.00123759787185812,.985095566519855,.172003468495359),Vector3(-.000779946623401896,-.172004498778595,.985095855276627))
const TENSOR=Basis(Vector3(13.7316316,-.00231215,-.00823660),Vector3(-.00231215,16.9211548,-1.17050396),Vector3(-.00823660,-1.17050396,23.4204135))
var parked:=true
var released_once:=false
var parked_v:=Vector3.ZERO
var parked_w:=Vector3.ZERO
# False for first authored activation: initial freeze is not a settled body's sleep.
var parked_sleeping:=false
var previous_v:=Vector3.ZERO
var previous_w:=Vector3.ZERO
var previous_source_v:=Vector3.ZERO
var source:RigidBody3D
var debris_root:Node3D
var epoch:=0
var actor_ticks:Dictionary={}
var physical_contact_count:=0

static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return OS.get_name() in ["Windows","macOS","Linux"] and not OS.has_feature("web") and FLAG in args and NEGATIVE not in args

static func sleep_review_enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return enabled() and SLEEP_FLAG in args and SLEEP_NEGATIVE not in args

static func _add(a:Basis,b:Basis)->Basis:return Basis(a.x+b.x,a.y+b.y,a.z+b.z)
static func _scaled(a:Basis,k:float)->Basis:return Basis(a.x*k,a.y*k,a.z*k)
static func _diag(v:Vector3)->Basis:return Basis(Vector3(v.x,0,0),Vector3(0,v.y,0),Vector3(0,0,v.z))
static func _outer(v:Vector3)->Basis:return Basis(v*v.x,v*v.y,v*v.z)
static func _tensor_error(a:Basis,b:Basis)->float:return maxf(maxf((a.x-b.x).length(),(a.y-b.y).length()),(a.z-b.z).length())

static func authentic(parts:Array[Dictionary])->bool:
	if parts.size()!=30:return false
	var total:=0.0;var center:=Vector3.ZERO
	for p in parts:
		var b:=p.shape as BoxShape3D;var m:=p.mesh as BoxMesh;var tr:Transform3D=p.transform
		var kg:=float(p.mass)
		if b==null or m==null or not tr.basis.is_equal_approx(Basis.IDENTITY) or not b.size.is_equal_approx(m.get_aabb().size) or not is_finite(kg) or kg<=0.0:return false
		total+=kg;center+=tr.origin*kg
	if absf(total-MASS)>.0001:return false
	center/=total
	if center.distance_to(CENTER)>.00001:return false
	var tensor:=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
	for p in parts:
		var b:=p.shape as BoxShape3D;var tr:Transform3D=p.transform;var kg:=float(p.mass)
		var d:=b.size;var r:=tr.origin-center
		var local:=_diag(Vector3(d.y*d.y+d.z*d.z,d.x*d.x+d.z*d.z,d.x*d.x+d.y*d.y)*(kg/12.0))
		tensor=_add(tensor,_add(local,_scaled(_add(_diag(Vector3.ONE*r.length_squared()),_scaled(_outer(r),-1.0)),kg)))
	return _tensor_error(tensor,TENSOR)<.0001 and absf(FRAME.determinant()-1.0)<.00001 and _tensor_error(tensor,FRAME*_diag(PRINCIPAL)*FRAME.transposed())<.0001

func setup(parts:Array[Dictionary])->bool:
	if not authentic(parts):return false
	name="FiniteIntactPiano"
	mass=MASS;center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;center_of_mass=Vector3.ZERO;inertia=PRINCIPAL
	var principal:=Transform3D(FRAME,CENTER);transform=principal
	var authored_local:=principal.affine_inverse()
	freeze=true;continuous_cd=true;contact_monitor=true;max_contacts_reported=64
	gravity_scale=1.0;linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	linear_damp=0.0;angular_damp=0.0
	collision_layer=2;collision_mask=1|2|4|8
	# All original authored boxes in one body: overlap is intentional.
	# No partition, no hidden proxy, no visual pose/geometry substitution.
	for p in parts:
		var c:=CollisionShape3D.new();c.shape=p.shape;c.transform=authored_local*p.transform;add_child(c)
		var v:=MeshInstance3D.new();v.mesh=p.mesh;v.material_override=p.material;v.transform=c.transform;v.scale=p.scale;add_child(v)
	return true

func bind_sources(tire:RigidBody3D,debris:Node3D)->void:
	if source!=tire:
		epoch+=1;actor_ticks.clear();previous_source_v=tire.linear_velocity if is_instance_valid(tire) else Vector3.ZERO
	source=tire;debris_root=debris

func park(enable:bool)->void:
	if enable==parked:return
	epoch+=1;actor_ticks.clear();parked=enable
	if enable:
		parked_v=linear_velocity;parked_w=angular_velocity
		if sleep_review_enabled():parked_sleeping=sleeping
		freeze=true
	else:
		released_once=true
		freeze=false;linear_velocity=parked_v;angular_velocity=parked_w;previous_v=parked_v;previous_w=parked_w
		# Restore the pre-park actual state after velocity setters, which may wake a body.
		# A later real Jolt contact must wake it; never inject a force or new pose.
		if sleep_review_enabled():sleeping=parked_sleeping

func _is_actor(actor:RigidBody3D)->bool:
	return is_instance_valid(actor) and (actor==source or (is_instance_valid(debris_root) and actor.get_parent()==debris_root))

func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	if parked or state.sleeping:return
	var strongest:Dictionary={}
	for i in state.get_contact_count():
		var actor:=state.get_contact_collider_object(i) as RigidBody3D
		if not _is_actor(actor):continue
		var estimate:=state.get_contact_impulse(i)
		var j:=estimate.length()
		if not estimate.is_finite() or j<.045 or j<=float(strongest.get("estimated_impulse_ns",0.0)):continue
		var p1:=state.get_contact_local_position(i);var p2:=state.get_contact_collider_position(i);var normal:=state.get_contact_local_normal(i)
		if not p1.is_finite() or not p2.is_finite() or not normal.is_finite() or absf(normal.length()-1.0)>.001:continue
		var signed_gap:=normal.dot(p1-p2)
		# Do not score an inert speculative manifold with positive clearance.
		if signed_gap>.0005:continue
		var now:=Engine.get_physics_frames();var id:=actor.get_instance_id()
		if now-int(actor_ticks.get(id,-999))<12:continue
		var before_actor:Vector3=actor.get_meta("career_pre_impact_v",previous_source_v) if actor==source else actor.get_meta("incoming",state.get_contact_collider_velocity_at_position(i))
		if not before_actor.is_finite() or before_actor.length()<1.2:continue
		var relative:=before_actor-previous_v
		var reduced:=mass*actor.mass/(mass+actor.mass)
		strongest={"actor":actor,"direct":actor==source,"cluster":actor.is_in_group("campaign_cluster"),"actor_mass":actor.mass,"incoming":before_actor,"actor_after":actor.linear_velocity,"relative_speed":relative.length(),"relative_energy_estimate_j":.5*reduced*relative.length_squared(),"estimated_impulse_ns":j,"estimated_impulse":estimate,"contact":p1,"other_contact":p2,"normal":normal,"signed_gap_m":signed_gap,"local_shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i),"body_before":previous_v,"body_after":state.linear_velocity,"body_spin_before":previous_w,"body_spin_after":state.angular_velocity,"pose":state.transform,"physics_frame":now}
	previous_v=state.linear_velocity;previous_w=state.angular_velocity
	if is_instance_valid(source):previous_source_v=source.linear_velocity
	if not strongest.is_empty():
		actor_ticks[strongest.actor.get_instance_id()]=Engine.get_physics_frames()
		physical_contact_count+=1
		_deliver.call_deferred(strongest,epoch)

func _deliver(data:Dictionary,contact_epoch:int)->void:
	if parked or contact_epoch!=epoch or not is_inside_tree() or not _is_actor(data.actor):return
	solver_contact.emit(data)
