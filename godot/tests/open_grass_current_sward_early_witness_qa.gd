extends "res://tests/open_grass_current_sward_gameplay_qa.gd"
## Pure witness recorder; inherited actual 120-row legal run and all checks.
## CPU atlas/real solver corroboration only, no native render claim.
var recent_solver:Dictionary={}
var recent_contact:Array=[]
func vec(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func remember_actual_contact(rows:Array)->void:
	if not candidate or not is_instance_valid(eco.open_grass):return
	var j:=0.;var p:=Vector3.ZERO;var slip:=0.;var dt:=0.;var owner_rows:Array=[]
	for m in rows:
		if int(m.class) not in [1,2,3,4]:continue
		var q:=vec(m.point)
		if not eco.open_grass.contact_habitat(Vector2(q.x,q.z)):continue
		var jj:=float(m.impulse);j+=jj;p+=q*jj;slip+=float(m.slip)*jj;dt=maxf(dt,float(m.dt));owner_rows.append(m)
	if j>0.00001:recent_solver[g.tire.fitting_contact_tick]={"solver_tick":g.tire.fitting_contact_tick,"point":LabTrace.vec(p/j),"impulse_ns":j,"slip_mps":slip/j,"dt":dt,"rows":owner_rows}
	while recent_solver.size()>30:recent_solver.erase(recent_solver.keys()[0])
	var last:Dictionary=eco.open_grass.trails.stats.last
	if last.is_empty() or int(last.pixels)<=0:return
	for k in recent_solver:
		var w:Dictionary=recent_solver[k]
		if absf(float(w.impulse_ns)-float(last.impulse_ns))>0.000005 or vec(w.point).distance_to(vec(last.point))>0.000005 or absf(float(w.slip_mps)-float(last.slip_mps))>0.000005:continue
		if not recent_contact.is_empty() and int(recent_contact.back().atlas.active_observation_tick)==int(last.active_observation_tick):break
		recent_contact.append({"solver":w.duplicate(true),"atlas":last.duplicate(true)})
		break
	if recent_contact.size()>30:recent_contact.pop_front()
func record()->void:
	super.record()
	if not candidate:return
	var actual:Array=[]
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
		var p:Vector3=m.point
		actual.append({"class":source.class_at(Vector2(p.x,p.z)),"point":LabTrace.vec(p),"impulse":float(m.impulse),"dt":float(m.dt),"slip":float(m.slip),"velocity":LabTrace.vec(m.velocity)})
	remember_actual_contact(actual)
	if g.tick!=44:return
	var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
	var choice:Dictionary={}
	for row in recent_contact:
		var p:=vec(row.atlas.point);var age:int=g.tire.fitting_contact_tick-int(row.solver.solver_tick)
		if age<10 or age>24 or p.distance_to(g.tire.global_position)>1.30:continue
		var amount:float=atlas.amount_at(Vector2(p.x,p.z))
		if amount>.05 and (choice.is_empty() or amount>float(choice.amount)):choice={"witness":row,"amount":amount}
	check(not choice.is_empty(),"actual predeclared early witness, same native age/distance/pressure selection")
	if choice.is_empty():return
	var w:Dictionary=choice.witness;var p:=vec(w.atlas.point);var normal:Vector3=g.world.normal_at(p.x,p.z)
	var dir:=Vector3(float(w.atlas.direction[0]),0.,float(w.atlas.direction[1])).slide(normal).normalized()
	check(dir.length_squared()>=.1,"actual early contact direction")
	if dir.length_squared()<.1:return
	var side:=normal.cross(dir).normalized();var eye:=p-dir*.68+side*.48+normal*.32;eye.y=maxf(eye.y,g.world.surface_fx_height(eye.x,eye.z)+.30)
	var target:=p.lerp(g.tire.global_position,.34)+normal*.12
	var ray:=PhysicsRayQueryParameters3D.create(target,eye);ray.exclude=[g.tire.get_rid()]
	var unoccluded:bool=g.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var occupancy:=roots_at(Vector2(eye.x,eye.z),8.0);occupancy.erase("roots")
	var uploaded_gpu_readback:=atlas.uploaded_amount_at(Vector2(p.x,p.z))
	var key:Vector2i=atlas._key(Vector2(p.x,p.z));var cpu_slot:int=int(atlas.pages.get(key,-1));var metadata_slot:=-1
	for slot in atlas.slots:
		var row:Vector4=atlas.uploaded_metadata[slot]
		if row.w>.5 and Vector2i(int(row.x),int(row.y))==key:metadata_slot=slot;break
	var cpu_index_slot:int=roundi(atlas.page_index.get_pixelv(key-atlas.page_index_min).r*255.0)-1
	check(unoccluded and int(occupancy.count)>=20000 and occupancy.all_allocated_counts_match and int(eco.snapshot().blocked_near)==0 and cpu_slot>=0 and cpu_slot==metadata_slot and cpu_slot==cpu_index_slot and int(atlas.stats.uploads)>0,"actual early unoccluded CPU pressure and existing uploaded metadata/index page with full root count; not GPU readback")
	print("EARLY_ACTUAL_WITNESS ",JSON.stringify({"tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"selected":choice,"headless_gpu_readback_not_a_native_witness":uploaded_gpu_readback,"cpu_page_slot":cpu_slot,"uploaded_metadata_slot":metadata_slot,"cpu_index_slot":cpu_index_slot,"uploads_observed":atlas.stats.uploads,"camera_eye":LabTrace.vec(eye),"camera_target":LabTrace.vec(target),"unoccluded":unoccluded,"occupancy":occupancy,"atlas_sha":sha(atlas.image.get_data()),"index_sha":sha(atlas.page_index.get_data()),"actual_shader":eco.open_grass.material.shader.resource_path,"rendered":false}))
