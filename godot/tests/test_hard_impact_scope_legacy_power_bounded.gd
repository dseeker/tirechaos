extends SceneTree
# Bounded actual legacy TirePowers scene. The full previous stock fixture
# timed out while reloading multiple levels; each actual probe loads a
# single ordinary legacy world, no direct damage/score injection.
var g:Node3D
var checks:=0
var fails:=0
var mode:=""
var scope:=false
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func report(record:Dictionary)->void:
	record["checks"]=checks;record["fails"]=fails;record["actual_scope"]=scope;record["mode"]=mode;record["shared_impact_atlas"]=ImpactContactAtlas.enabled();record["scope_hard_atlas"]=ImpactContactAtlas.hard_impact_enabled()
	if is_instance_valid(g) and is_instance_valid(g.trace):g.trace.close()
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(record)+"\n");f.close()
	else:fails+=1
	print("ACTUAL BOUNDED LEGACY POWER ",JSON.stringify(record));quit(0 if fails==0 else 1)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--power-probe="):mode=a.trim_prefix("--power-probe=")
		if a.begins_with("--power-output="):output=a.trim_prefix("--power-output=")
		if a=="--expect-scope":scope=true
	if mode not in ["rocket","flaming"] or output.is_empty() or FileAccess.file_exists(output):quit(2);return
	check(ImpactContactAtlas.scoped_impact_only_active()==scope and not ImpactContactAtlas.enabled() and not MaterialShardFX.enabled() and not SurfaceParticleAtlas.enabled(),"actual legacy power shared adapters remain stock")
	g=load("res://scenes/descent.tscn").instantiate();root.add_child(g);await ticks(4)
	g.practice_mode=true;g.slow_enabled=false
	var selection:int=TireSpec.Type.ROCKET if mode=="rocket" else TireSpec.Type.FLAMING
	# Use existing initially loaded stage0; avoid reloading other terrain.
	check(g.biome==0 and g.state=="READY","actual initially loaded legacy practice-ready stage")
	g._select_tire(selection);g.power_slider.value=g.power_slider.max_value;g.aim_slider.value=25.;g.launch();await ticks(3)
	check(g.state=="RUNNING" and g.special_effect_type()==selection,"actual legacy selected tire and ordinary launch")
	if mode=="rocket":
		await ticks(60)
		var p:Vector3=g.tire.position;var clear:float=p.y-g.world.height(p.x,p.z)-g.effective_spec().radius
		check(clear<.72 and not g.powers.boost(g) and g.powers.boost_left,"actual low ground clearance rejects rocket and retains fuel")
		# Same documented legacy test staging into clear air, no score or
		# collision injection. Real rigid body + actual power impulse.
		var q:=Vector3(9,0,12);q.y=g.world.height(q.x,q.z)+4.0
		g.tire.position=q;g.tire.linear_velocity=Vector3(4,-1,0);await ticks(3)
		var before:Vector3=g.tire.linear_velocity
		check(g.powers.boost(g),"actual legacy airborne rocket accepts one charge")
		await ticks(2)
		var after:Vector3=g.tire.linear_velocity
		check(after.x>before.x+7.0 and not g.powers.boost_left and not g.powers.boost(g),"actual rigid body delta-v and one-use fuel")
		report({"actual_power_before":LabTrace.vec(before),"actual_power_after":LabTrace.vec(after),"actual_ground_clearance":clear,"actual_fuel_left":g.powers.boost_left,"staged_once_airborne_probe":true,"actual_score":g.stage_score})
	else:
		var target:DescentTarget
		for t in g.world.targets.get_children():
			if t.kind==0 and not t.broken:target=t;break
		check(is_instance_valid(target),"actual existing physical legacy crate")
		if not is_instance_valid(target):report({});return
		var point:Vector3=target.position
		# Source-identical documented legacy local approach; take actual
		# contact via solver, never call break/damage/ignite or set score.
		g.tire.position=Vector3(point.x-1.6,point.y,point.z);g.tire.linear_velocity=Vector3(10,0,0);g.tire.angular_velocity=Vector3(0,0,-18)
		for i in 200:
			await physics_frame
			if target.broken:break
		check(target.broken and g.powers.ignition_count>0 and not g.powers.burning.is_empty(),"actual crate solver break and legacy flaming ignition")
		report({"actual_target":target.target_id,"actual_target_broken":target.broken,"actual_ignition_count":g.powers.ignition_count,"actual_burning_count":g.powers.burning.size(),"actual_score":g.stage_score,"staged_once_local_contact_probe":true})
