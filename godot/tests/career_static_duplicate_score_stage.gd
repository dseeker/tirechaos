extends "res://scripts/descent.gd"
## Loaded after project autoloads initialize; real base physics/score code.
var observed:Array[Dictionary]=[]
var target:DescentTarget
var rest_only:=false
class FlatWorld extends MountainWorld:
	func height(_x:float,_z:float)->float:return 0.0
func _ready()->void:
	next_gen_career=true
	quality=false
	career=CareerRuntimeProfile.new();career.setup(true)
	career.select(4) # DEV read-only actual mini car; no career save.
	career.begin(0)
	world=FlatWorld.new()
	add_child(world);world.add_child(world.targets);world.add_child(world.debris)
	world.trail=TireTrail.new();world.add_child(world.trail)
	var floor:=StaticBody3D.new();floor.collision_layer=1
	var floor_shape:=CollisionShape3D.new();var floor_box:=BoxShape3D.new()
	floor_box.size=Vector3(40,1,20);floor_shape.shape=floor_box
	floor.add_child(floor_shape);floor.position=Vector3(0,-.5,0);world.add_child(floor);world.surface=floor
	if not rest_only:
		target=DescentTarget.new();target.name="StaticCairn";target.target_id="STATIC-CAIRN-QA";target.kind=2
		target.position=Vector3(3,.5,0);world.targets.add_child(target)
	event_label=Label.new();add_child(event_label)
	foley=DescentAudio.new();add_child(foley);foley.muted=true
	var spec:=career.spec()
	tire=TireDeformableBody.new();tire.name="FixtureTire";tire.mass=float(spec.mass)
	tire.inertia=CareerRuntimeProfile.ring_inertia(spec);tire.deformation.configure(spec,0)
	tire.collision_layer=4;tire.collision_mask=1|2|8;tire.contact_monitor=true;tire.max_contacts_reported=24;tire.continuous_cd=true
	var mat:=PhysicsMaterial.new();mat.friction=.7;mat.bounce=.1;tire.physics_material_override=mat
	var c:=CollisionShape3D.new();var shape:=CylinderShape3D.new()
	shape.radius=float(spec.radius);shape.height=float(spec.width);c.shape=shape;c.rotation.x=PI*.5;tire.add_child(c)
	tire.freeze=true;add_child(tire);tire.body_entered.connect(_tire_contact)
	tire.position=Vector3(-3,float(spec.radius)+.015,0)
func event(kind:String,data:Dictionary={})->void:
	observed.append({"kind":kind,"data":data.duplicate(true)})
func _process(_delta:float)->void:pass
func _physics_process(delta:float)->void:
	if state=="RUNNING":
		time+=delta
		var v:=tire.linear_velocity
		pre_contact_speed=v.length()
		if v.length()>.1:pre_contact_dir=v.normalized()
		if rest_only:
			var p:=tire.position
			distance+=maxf(0.0,p.x-last_position.x)
			total_path+=p.distance_to(last_position)
			last_position=p;top_speed=maxf(top_speed,v.length())
			if run_rest.observe(tire,effective_spec().radius,delta):_finish("RUN COMPLETE")
func _highlight(_hit:Vector3,_impact_speed:float,_target:Node3D=null,_id_override:String="")->void:pass
func _update_hud()->void:pass
func _record_sample()->void:pass
func start_approach(mps:float)->void:
	tire.position=Vector3(target.position.x-.48-effective_spec().radius-.35,effective_spec().radius+.014,0)
	tire.rotation=Vector3.ZERO
	tire.freeze=false;tire.linear_velocity=Vector3.RIGHT*mps;tire.angular_velocity=Vector3(0,0,-mps/effective_spec().radius)
	pre_contact_speed=mps;pre_contact_dir=Vector3.RIGHT;state="RUNNING";time=0.
	career_hits.begin_launch()

func start_rest_run(mps:float)->void:
	# Bounded flat physical course with repeatable natural damping. No
	# manually forced result, position correction after release, or score.
	if career.attempt_serial<0:career.begin(0)
	state="READY";tire.freeze=true
	tire.position=Vector3(-10,effective_spec().radius+.014,0)
	tire.rotation=Vector3.ZERO
	tire.linear_velocity=Vector3.ZERO;tire.angular_velocity=Vector3.ZERO
	tire.linear_damp=1.2;tire.angular_damp=1.2
	distance=0.;total_path=0.;time=0.;top_speed=0.;last_position=tire.position;run_rest.reset()
	shots-=1;run_id+=1
	career_hits.begin_launch()
	tire.freeze=false;tire.linear_velocity=Vector3.RIGHT*mps;tire.angular_velocity=Vector3(0,0,-mps/effective_spec().radius)
	state="RUNNING"
