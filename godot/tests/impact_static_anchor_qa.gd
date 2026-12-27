extends SceneTree
# Camera geometry-only unit fixture; actual gameplay proof is separate legal
# measured wall native take and existing real moving-crate tests.
class Flat extends Node3D:
	func height(_x:float,_z:float)->float:return 0.0
func _initialize()->void:call_deferred("run")
func run()->void:
	var terrain:=Flat.new();root.add_child(terrain)
	var cam:=Camera3D.new();root.add_child(cam);cam.position=Vector3(-3.0,2.0,3.0);cam.look_at(Vector3(0.0,.5,0.0))
	var wall:=StaticBody3D.new();root.add_child(wall);wall.position=Vector3(100.0,0.0,100.0)
	var contact:=Vector3(.1,.6,-.2)
	var seq:=ImpactCinematic.new()
	var good:=seq.begin(cam,Vector3(0,.5,0),contact,Vector3.RIGHT,wall,.55,"actual-solver-point-fixture")
	good=good and seq._live_target(Vector3.ZERO).distance_to(contact)<.00001
	seq.step_clock(1.5)
	var rebound:=Vector3(0,3.1,-1.7)
	var result:=seq.pose(.033,cam,terrain,rebound,.4,Vector3(-4,3,-2),rebound,28.0)
	good=good and seq.anchor_mode=="fixed_contact" and is_equal_approx(seq.fixed_anchor_release,1.0) and seq.last_focus.distance_to(rebound)<.001 and seq.last_target.distance_to(contact)<.001
	# Physical fragment nodes retain prior weighted-target response. This
	# deliberately tests camera math only, not a fabricated gameplay hit.
	var a:=RigidBody3D.new();a.freeze=true;root.add_child(a);a.position=Vector3(1,1,1)
	var b:=RigidBody3D.new();b.freeze=true;root.add_child(b);b.position=Vector3(3,1,3)
	seq.attach_fragments(contact,[a,b])
	var weight_a:=1.0/maxf(1.0,a.position.distance_to(rebound))
	var weight_b:=1.0/maxf(1.0,b.position.distance_to(rebound))
	var expected:Vector3=(a.position*weight_a+b.position*weight_b)/(weight_a+weight_b)
	good=good and seq._live_target(rebound).distance_to(expected)<.0001
	seq.pose(.033,cam,terrain,rebound,.4,Vector3(-4,3,-2),rebound,28.0)
	good=good and seq.anchor_mode=="moving_subject" and is_zero_approx(seq.fixed_anchor_release)
	print(("PASS " if good else "FAIL ")+"exact static contact anchor, smooth tire-only release and preserved moving-body weighted target")
	quit(0 if good else 1)
