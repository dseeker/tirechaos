extends SceneTree
## Actual ordinary mesh transforms and bounded lifecycle. No fake collisions,
## score or launches; this visual-only pool is independent of terrain physics.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var pool:=WebGroundFlecks.new();root.add_child(pool)
	pool.configure(LabArena.material(Color("#697842"),0,.91));pool.set_process(false)
	check(pool.meshes.size()==WebGroundFlecks.CAPACITY and pool.flecks.is_empty(),"bounded ordinary actual MeshInstance pool")
	var bounds_ok:=true;var casts_ok:=true;var actual_visible:=0;var highest:=0.0
	for tick in 240:
		var origin:=Vector3(float(tick)*.10,144.0,0.0)
		pool.emit_contact(origin,Vector3(-.8,.6,0).normalized(),2.7,.025,1.0/120.0)
		pool.advance(1.0/120.0)
		for m in pool.meshes:
			casts_ok=casts_ok and m.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not m.visible:continue
			actual_visible+=1
			var b:AABB=m.global_transform*m.get_aabb()
			bounds_ok=bounds_ok and b.position.is_finite() and b.size.is_finite() and b.size.length()<.40
			highest=maxf(highest,b.size.length())
		bounds_ok=bounds_ok and pool.flecks.size()<=WebGroundFlecks.CAPACITY
	check(actual_visible>0 and pool.peak_live>10,"actual visible grounded fleck mesh transforms are emitted")
	check(bounds_ok and highest<.40,"every actual transformed visual bound remains sub-metre, max diagonal %.4fm"%highest)
	check(casts_ok,"all ordinary visual flecks explicitly disable shadow casting")
	check(pool.find_children("*","CollisionObject3D",true,false).is_empty(),"visual-only pool has no collision object")
	for i in 120:pool.advance(1.0/120.0)
	check(pool.flecks.is_empty() and not pool.meshes.any(func(m:MeshInstance3D):return m.visible),"all expired actual meshes become hidden")
	pool.reset()
	for i in 20:pool.emit_contact(Vector3(0,144,0),Vector3(-.8,.6,0).normalized(),1.7,.025,1.0/120.0)
	var first:=pool.flecks.duplicate(true)
	pool.reset()
	for i in 20:pool.emit_contact(Vector3(0,144,0),Vector3(-.8,.6,0).normalized(),1.7,.025,1.0/120.0)
	check(first==pool.flecks,"visual reset restarts deterministic emission pool")
	print("WEB GROUND FLECK QA %d assertions, %d failures"%[checks,failures]);quit(failures)
