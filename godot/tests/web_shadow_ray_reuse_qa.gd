extends SceneTree
## Actual paired Jolt ray results through the exact production _ray method.
## Test-only helper injection on detached projectors, no product Web spoof.
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func box(parent:Node3D,name:String,position:Vector3,extent:Vector3,layer:int,area:=false)->CollisionObject3D:
	var b:CollisionObject3D=Area3D.new() if area else StaticBody3D.new()
	b.name=name;b.position=position;b.collision_layer=layer;b.collision_mask=0
	var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=extent;c.shape=shape;b.add_child(c);parent.add_child(b)
	return b
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("shadow-ray-reuse-qa"):
		check(false,"named isolated QA profile");finish();return
	var yes:=PackedStringArray(["--web-shadow-ray-reuse-review"])
	var no:=PackedStringArray(["--web-shadow-ray-reuse-review","--no-web-shadow-ray-reuse-review"])
	check(not WebStableGroundShadows.ray_reuse_requested_for(true,true,PackedStringArray()),"default OFF")
	check(WebStableGroundShadows.ray_reuse_requested_for(true,true,yes),"explicit dedicated Web positive")
	check(not WebStableGroundShadows.ray_reuse_requested_for(true,true,no),"explicit negative wins")
	check(not WebStableGroundShadows.ray_reuse_requested_for(false,true,yes) and not WebStableGroundShadows.ray_reuse_requested_for(true,false,yes),"native/ordinary remain OFF")
	check(ProjectSettings.get_setting("physics/3d/physics_engine")=="Jolt Physics","actual project Jolt source")
	var world:=Node3D.new();root.add_child(world)
	var ground:=box(world,"Ground",Vector3(0,-.5,0),Vector3(8,1,8),1)
	var upper:=box(world,"Upper",Vector3(0,1.5,0),Vector3(2,2,2),1)
	var other:=box(world,"OtherLayer",Vector3(0,3.5,0),Vector3(2,1,2),2)
	var trigger:=box(world,"Area",Vector3(0,4.5,0),Vector3(2,1,2),1,true)
	await physics_frame;await physics_frame;await physics_frame
	var space:=world.get_world_3d().direct_space_state
	var stock:=WebStableGroundShadows.new()
	var positive:=WebStableGroundShadows.new()
	positive._ray_reuse=WebStableGroundShadows.ReusableRayParameters.new()
	var excluded_upper:Array[RID]=[upper.get_rid()]
	var excluded_both:Array[RID]=[upper.get_rid(),ground.get_rid()]
	var none:Array[RID]=[]
	# Alternate exclusions and coordinates so a stale parameter cannot pass.
	var samples:=[{"p":Vector2.ZERO,"top":6.0,"bottom":-6.0,"exclude":none,"expect":upper},
		{"p":Vector2.ZERO,"top":6.0,"bottom":-6.0,"exclude":excluded_upper,"expect":ground},
		{"p":Vector2.ZERO,"top":6.0,"bottom":-6.0,"exclude":excluded_both,"expect":null},
		{"p":Vector2(12,0),"top":6.0,"bottom":-6.0,"exclude":none,"expect":null},
		{"p":Vector2(2,0),"top":2.0,"bottom":-2.0,"exclude":none,"expect":ground},
		{"p":Vector2.ZERO,"top":1.5,"bottom":-6.0,"exclude":none,"expect":"paired_only"},
		{"p":Vector2(2,0),"top":-4.0,"bottom":4.0,"exclude":none,"expect":"paired_only"}]
	var identity:=0
	var matched:=0
	for i in 128:
		for sample in samples:
			var excludes:Array[RID]=sample.exclude
			var a:=stock._ray(space,sample.p,sample.top,sample.bottom,excludes)
			var b:=positive._ray(space,sample.p,sample.top,sample.bottom,excludes)
			var q:PhysicsRayQueryParameters3D=positive._ray_reuse.parameters
			if identity==0:identity=q.get_instance_id()
			var expected:Variant=sample.expect
			var expected_ok:bool=true
			if not expected is String:expected_ok=(a.is_empty() if expected==null else a.get("collider")==expected)
			var valid:=a==b and expected_ok and q.get_instance_id()==identity and q.from==Vector3(sample.p.x,sample.top,sample.p.y) and q.to==Vector3(sample.p.x,sample.bottom,sample.p.y) and q.collision_mask==1 and q.exclude==excludes and q.collide_with_bodies and not q.collide_with_areas and q.hit_back_faces and not q.hit_from_inside
			if valid:matched+=1
	check(matched==128*samples.size(),"all actual exact paired full hit dictionaries, misses, fields, exclusions, layer/area filtering and query identity")
	check(stock.queries==matched and positive.queries==matched and positive._ray_reuse.allocations==1 and stock._ray_reuse==null,"exact query count and one actual reusable parameter allocation")
	check(is_instance_valid(other) and is_instance_valid(trigger),"both ignored real collision objects remain in world")
	print("ACTUAL SHADOW RAY REUSE ",JSON.stringify({"matched":matched,"stock_queries":stock.queries,"positive_queries":positive.queries,"actual_reusable_allocations":positive._ray_reuse.allocations,"actual_reusable_instance_id":identity,"physics_hz":Engine.physics_ticks_per_second}))
	stock.free();positive.free();world.queue_free();finish()
func finish()->void:
	print("SHADOW RAY REUSE QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
