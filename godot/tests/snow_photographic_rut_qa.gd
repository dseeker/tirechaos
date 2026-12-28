extends SceneTree
# Natural Swiss launch, then isolated local release conditions on the exact
# same authored stage collision. No contact flags or synthetic impulses.
const NativeGate=preload("res://tests/native_contact_gate_driver.gd")
var g:Node3D
var checks:=0
var failures:=0
var path:=""
class AggregateProbe extends Node:
	var callback:Callable
	func _physics_process(_dt:float)->void:callback.call()
var pre_probe:Node
var post_probe:Node
var probed_fx:SnowContactFX
var aggregate_pending:Dictionary={}
var aggregate_matches:=0
var aggregate_mismatches:=0
var aggregate_stamps:=0
var aggregate_last:Dictionary={}
var aggregate_ring:Dictionary={}
func attach_aggregate_probe(fx:SnowContactFX)->void:
	if probed_fx==fx:return
	if is_instance_valid(pre_probe):pre_probe.queue_free()
	if is_instance_valid(post_probe):post_probe.queue_free()
	probed_fx=fx
	pre_probe=AggregateProbe.new();pre_probe.callback=_before_snow_resolve
	post_probe=AggregateProbe.new();post_probe.callback=_after_snow_resolve
	pre_probe.process_physics_priority=fx.process_physics_priority
	post_probe.process_physics_priority=fx.process_physics_priority
	var owner:=fx.get_parent();owner.add_child(pre_probe);owner.move_child(pre_probe,fx.get_index())
	owner.add_child(post_probe);owner.move_child(post_probe,fx.get_index()+1)
func _before_snow_resolve()->void:
	if not is_instance_valid(probed_fx) or not is_instance_valid(g.tire):return
	var fx:=probed_fx;var tire:TireDeformableBody=g.tire
	aggregate_pending={}
	if fx.pending.is_empty():return
	var src:Dictionary=fx.pending.duplicate(true);var kind:String=src.kind
	var point_sum:=Vector3.ZERO;var impulse:=0.0;var slip:=0.0;var role:="";var rows:Array=[]
	# Re-run only the documented aggregate arithmetic from actual authoritative
	# solver rows at this callback boundary; never call observe or _resolve.
	for m in tire.surface_manifolds:
		if m.collider!=g.world.surface or float(m.impulse)<=0.0 or not m.point.is_finite() or not m.velocity.is_finite():continue
		var k:String=fx.kind_at(m.point)
		if k not in ["POWDER","ICE"]:continue
		var j:float=m.impulse
		if role!="" and role!=k:
			if j<=impulse:continue
			point_sum=Vector3.ZERO;impulse=0.0;slip=0.0;rows.clear()
		role=k;point_sum+=Vector3(m.point)*j;impulse+=j;slip=maxf(slip,float(m.slip))
		rows.append({"point":LabTrace.vec(m.point),"impulse_ns":j,"slip_mps":float(m.slip),"velocity":LabTrace.vec(m.velocity),"dt":float(m.dt)})
	var match_ok:=role==kind and absf(impulse-float(src.impulse))<.000001 and point_sum.distance_to(src.point_sum)<.002 and absf(slip-float(src.slip))<.000001 and not rows.is_empty()
	if not match_ok:aggregate_mismatches+=1
	else:aggregate_matches+=1
	aggregate_pending={"solver_tick":tire.fitting_contact_tick,"actual_owner_manifolds":rows,"kind":kind,"point":LabTrace.vec(Vector3(src.point_sum)/float(src.impulse)),"velocity":LabTrace.vec(src.velocity),"impulse_ns":float(src.impulse),"slip_mps":float(src.slip),"dt":float(src.dt),"tire_mass_kg":float(src.mass),"center":LabTrace.vec(tire.global_position),"matched":match_ok,"trace_before":fx.trace_count,"rut_before":fx.rut_count}
func _after_snow_resolve()->void:
	if aggregate_pending.is_empty() or not is_instance_valid(probed_fx):return
	var fx:=probed_fx;var row:=aggregate_pending.duplicate(true);aggregate_pending={}
	var p:=Vector3(row.point[0],row.point[1],row.point[2]);var expected:=1 if fx.kind_at(p)==row.kind else 0
	row["trace_after"]=fx.trace_count;row["rut_after"]=fx.rut_count
	row["resolve_matched"]=fx.trace_count-int(row.trace_before)==expected
	if not row.resolve_matched:aggregate_mismatches+=1
	if fx.rut_count>int(row.rut_before):
		aggregate_stamps+=1;aggregate_last=row.duplicate(true);aggregate_ring[int(row.solver_tick)]=row.duplicate(true)
	print("SNOW AGGREGATE ",JSON.stringify(row))
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String)->void:
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im.save_png(path.path_join(name+".png"))==OK,"actual native "+name)
	RenderingServer.render_loop_enabled=false
func local_release(x:float,z:float,height:float,vel:Vector3,spin:float)->SnowContactFX:
	if g.state=="RUNNING":g._finish("QA RESET")
	g.prepare()
	await ticks(3)
	g.launch()
	await ticks(1)
	var fx:SnowContactFX=g.world.trail.snow_fx
	fx.reset_contact()
	attach_aggregate_probe(fx)
	g.tire.position=Vector3(x,g.world._lake_ground_height(x,z)+height,z)
	g.tire.rotation=Vector3.ZERO
	g.tire.linear_velocity=vel
	g.tire.angular_velocity=Vector3(0,0,spin)
	g.camera.initialized=false
	return fx
func report_contact(name:String,fx:SnowContactFX)->void:
	print("MATCHED CONTACT ",name," ",JSON.stringify({"snapshot":fx.snapshot(),"position":LabTrace.vec(g.tire.position),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score}))
	print("PHOTO CONTACT ",name," ",JSON.stringify(fx.photographic_snapshot()))
func run()->void:
	var maximum:=0.0
	var profile:=[]
	for j in 13:
		var u:=float(j)/12.0
		var h:=SnowContactFX.photographic_profile(u,.20,.8).x
		profile.append(h)
		maximum=maxf(maximum,h)
	check(profile[0]==0.0 and profile[6]==0.0 and profile[12]==0.0 and maximum>.16,"optical groove-floor and symmetric raised profile; no depression of collider")
	for j in 13:check(is_equal_approx(profile[j],profile[12-j]),"symmetric berm source %d"%j)
	print("PROFILE ",JSON.stringify(profile))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if not path.is_empty():DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent.tscn").instantiate()
	root.add_child(g)
	g.practice_mode=true
	await ticks(4)
	check(g.biome==4,"actual Swiss authored stage")
	if g.biome!=4:quit(1);return
	g.slow_enabled=false
	var enabled:=WorldPreviewProfile.enabled("--snow-photographic-rut")
	var native_gate:=NativeGate.new();var assets:Array=[]
	for id in ["snow_02","snow_03"]:
		for channel in ["albedo","normal","roughness"]:assets.append("res://assets/terrain/%s_%s.jpg"%[id,channel])
	var native_ok:=native_gate.setup(self,g,"snow",enabled,assets);check(native_ok,"native recorder configuration or headless QA")
	if not native_ok:quit(1);return
	g._select_tire(1)
	g.power_slider.value=14
	g.aim_slider.value=16
	g.launch()
	await ticks(5)
	var fx:SnowContactFX=g.world.trail.snow_fx
	check(is_instance_valid(fx),"shared snow effect automatically wired")
	if not is_instance_valid(fx):quit(1);return
	attach_aggregate_probe(fx)
	for i in 600:
		await physics_frame
		if g.state!="RUNNING":break
		if fx.rut_count>=12 and fx.emitted_powder>=35:break
	report_contact("natural",fx)
	var natural:=fx.snapshot()
	print("SNOW NATURAL SWISS ",JSON.stringify(natural))
	check(fx.powder_samples>5 and fx.emitted_powder>20 and fx.rut_count>4,"natural skier-style rolling contact emits sustained powder and trail")
	check(fx.peak_pressure>0.0 and fx.peak_slip>=0.0,"actual solver pressure and slip observed")
	var before:=fx.snapshot()
	fx=await local_release(12,9,3.8,Vector3(22,-12,4),2)
	await ticks(15)
	report_contact("air",fx)
	var air:=fx.snapshot()
	check(air.powder_contacts==before.powder_contacts or air.powder_contacts<=before.powder_contacts+2,"initial airborne interval adds no continuous powder")
	for i in 160:
		await physics_frame
		if fx.burst_count>int(before.landing_bursts) and fx.emitted_powder>int(before.powder_emitted)+15:break
	report_contact("landing",fx)
	var impact:=fx.snapshot()
	print("SNOW LOCAL LANDING ",JSON.stringify(impact))
	check(impact.landing_bursts>before.landing_bursts,"actual high-speed touchdown triggers additional burst")
	check(impact.max_visual_depth_m>=before.max_visual_depth_m or fx.peak_depth>=before.max_visual_depth_m,"landing compaction reaches rolling depth")
	check(impact.peak_slip_mps>2.0,"actual skid tangential contact velocity")
	check(impact.rut_count>=before.rut_count and impact.powder_emitted>before.powder_emitted,"persistent track accumulates after second launch")
	if native_gate.requested:
		var trigger:Dictionary=aggregate_last if native_gate.target_trigger_tick<0 else aggregate_ring.get(native_gate.target_trigger_tick,{})
		var actual_ready:bool=fx.visuals and not fx.marks.is_empty() and not trigger.is_empty() and trigger.kind=="POWDER" and bool(trigger.matched) and bool(trigger.resolve_matched)
		if native_gate.ready(trigger,actual_ready):
			var off:=func():
				for mark in fx.marks:mark.visible=false
			var on:=func():
				for mark in fx.marks:mark.visible=true
			check(await native_gate.capture(trigger,off,on,{"actual_source_class":"POWDER","snow":fx.snapshot(),"photographic":fx.photographic_snapshot(),"textured":fx.textured_snapshot(),"actual_rut_geometry":NativeGate.mesh_summary(fx.marks)}),"actual native matched powder rut only capture")
		check(native_gate.captured,"actual native powder aggregate/stamp capture completed")
	fx=await local_release(9,0,1.1,Vector3(10,-1,0),-8)
	var ice_before:=fx.snapshot()
	for i in 60:
		await physics_frame
		if fx.ice_samples>=int(ice_before.ice_contacts)+6:break
	report_contact("ice",fx)
	var ice:=fx.snapshot()
	print("SNOW LOCAL ICE ",JSON.stringify(ice))
	check(ice.ice_contacts>ice_before.ice_contacts,"real hard-ice contact independently classified")
	check(ice.powder_emitted==ice_before.powder_emitted,"hard ice does not emit loose powder")
	fx=await local_release(120,12,1.0,Vector3(8,-1,0),-8)
	var grass:=fx.snapshot()
	await ticks(60)
	report_contact("grass",fx)
	check(fx.powder_samples==grass.powder_contacts and fx.ice_samples==grass.ice_contacts,"actual grass contact emits no snow")
	check(fx.kind_at(Vector3(39,g.world.height(39,0),0))=="WATER","water remains distinct, never snow")
	check(fx.kind_at(Vector3(120,g.world.height(120,12),12))=="GRASS","snowline obeys original surface classification")
	check(fx.rut_count>=before.rut_count,"persistent run-local visual stamps retained")
	if fx.visuals:
		check(fx.powder_instances.multimesh.instance_count<=320 and fx.flake_instances.multimesh.instance_count<=72,"strict two instanced particle pool budgets")
		check(fx.marks.size()<=32,"strict bounded local ribbon batches")
		check(fx.peak_particles<=392,"particles remain bounded")
	check(aggregate_matches>5 and aggregate_stamps>0 and aggregate_mismatches==0,"actual snow pending aggregate and resolve/stamp match exact authoritative solver rows")
	print("SNOW AGGREGATE SUMMARY ",JSON.stringify({"matches":aggregate_matches,"mismatches":aggregate_mismatches,"stamps":aggregate_stamps}))
	print("SNOW CONTACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
