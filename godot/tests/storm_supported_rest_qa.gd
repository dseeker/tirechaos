extends SceneTree
const Rest=preload("res://scripts/storm_supported_rest.gd")
const DT:=1./120.
var checks:=0
var bad:=0

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)

func trajectory(kind:String)->bool:
	var w:=Rest.new()
	var result:=false
	for i in 720:
		var t:=i*DT
		var p:=Vector3.ZERO
		var q:=Quaternion.IDENTITY
		var v:=Vector3.ZERO
		var a:=Vector3.ZERO
		var supported:=true
		match kind:
			"jitter":
				p.x=.01*sin(10.*t)
				v.x=.1*cos(10.*t)
				q=Quaternion(Vector3.FORWARD,.10*sin(13.5*t))
				a.z=-1.35*cos(13.5*t)
			"rolling":
				p.x=2.*t
				v.x=2.
				q=Quaternion(Vector3.FORWARD,2.*t)
				a.z=2.
			"creep":
				p.x=.006*t
				v.x=.006
			"slow spin":
				q=Quaternion(Vector3.UP,.035*t)
				a.y=.035
			"air":
				supported=false
			"interruption":
				supported=i%479!=0
			"large rim":
				a.x=1.
		result=w.step(p,q,v,a,2.0 if kind=="large rim" else .4,supported,DT)
		if result and i<599:
			check(false,"no early physical witness "+kind)
			break
	return result

func run()->void:
	check(Rest.enabled_for_args(PackedStringArray()),"supported physical rest is the normal default")
	check(Rest.enabled_for_args(PackedStringArray(["--storm-supported-rest"])),"previous explicit supported-rest flag remains compatible")
	check(not Rest.enabled_for_args(PackedStringArray(["--storm-legacy-rest"])),"explicit legacy matched-run fallback")
	check(not Rest.enabled_for_args(PackedStringArray(["--storm-supported-rest","--storm-legacy-rest"])),"legacy comparison flag wins when both supplied")
	check(trajectory("jitter"),"bounded support jitter at measured high-count angular/linear range settles")
	for kind in ["rolling","creep","slow spin","air","interruption","large rim"]:
		check(not trajectory(kind),"reject "+kind)
	# Isolated actual Jolt scene: slope with real collision, supported tire
	# oriented flat; elevated identical tire must not gain support from
	# the terrain below it, even at zero velocity.
	var ground:=StaticBody3D.new()
	var ground_shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(10.,1.,10.)
	ground_shape.shape=box
	ground.add_child(ground_shape)
	root.add_child(ground)
	ground.rotation.z=atan(.22)
	var body:=RigidBody3D.new()
	var cs:=CollisionShape3D.new()
	var cyl:=CylinderShape3D.new()
	cyl.radius=.4
	cyl.height=.26
	cs.shape=cyl
	body.add_child(cs)
	root.add_child(body)
	body.freeze=true
	body.rotation.z=ground.rotation.z
	body.global_position=ground.global_basis.y*.635
	for i in 4:await physics_frame
	check(Rest.has_collision_support(body,cs,1),"actual sloped Jolt contact plane supports real cylinder extent")
	body.global_position=ground.global_basis.y*.85
	for i in 2:await physics_frame
	check(not Rest.has_collision_support(body,cs,1),"same cylinder elevated above actual mesh rejects support")
	body.global_position=ground.global_basis.y*.635
	body.freeze=false
	body.can_sleep=false
	var witness:=Rest.new()
	var settled:=false
	for i in 960:
		await physics_frame
		settled=witness.observe(body,cs,1,DT)
		if settled:break
	check(settled and not body.freeze and not body.sleeping,"real awake dynamic Jolt cylinder supported over full witness, no forced sleep/freeze")
	body.apply_central_impulse(Vector3(4.,4.,0.))
	for i in 4:await physics_frame
	check(not witness.observe(body,cs,1,DT) and witness.duration==0.,"genuine impulse immediately invalidates accumulated rest")
	print("STORM SUPPORTED REST QA %d assertions, %d failures"%[checks,bad])
	quit(0 if bad==0 else 2)
