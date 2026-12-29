extends SceneTree
## Separate read-only row diagnostic. Run once against exact public a038
## and exact current optional composition default-off, using the same actual
## public Space route and unchanged previous strict 1020-tick assertions.
const Shadow=preload("res://scripts/web_stable_ground_shadows.gd")
var checks:=0
var bad:=0
var out:=""
var source_sha:=""
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:bad+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func _initialize()->void:call_deferred("run")
func press(g:Node,key:Key)->void:
	var input:=InputEventKey.new()
	input.pressed=true
	input.keycode=key
	g._unhandled_input(input)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis(b:Basis)->Array:return [vec(b.x),vec(b.y),vec(b.z)]
func tf(t:Transform3D)->Dictionary:return {"origin":vec(t.origin),"basis":basis(t.basis)}
func body(b:RigidBody3D)->Dictionary:
	return {"name":str(b.name),"transform":tf(b.global_transform),"velocity":vec(b.linear_velocity),"angular_velocity":vec(b.angular_velocity),"mass":b.mass,"frozen":b.freeze,"sleeping":b.sleeping}
func contacts(g:Node)->Array:
	var rows:Array=[]
	for b in g.tire.get_colliding_bodies():
		var entry:Dictionary={"name":str(b.name),"class":b.get_class()}
		if b is Node3D:entry["transform"]=tf(b.global_transform)
		if b is RigidBody3D:entry["velocity"]=vec(b.linear_velocity);entry["mass"]=b.mass
		rows.append(entry)
	rows.sort_custom(func(a,b):return str(a.name)<str(b.name))
	return rows
func targets(g:Node)->Dictionary:
	var rows:Array=[]
	for b in g.world.targets.get_children():
		if b is RigidBody3D:rows.append(body(b))
	rows.sort_custom(func(a,b):return str(a.name)<str(b.name))
	return {"count":rows.size(),"sha256":JSON.stringify(rows).sha256_text(),"rows":rows}
func pose(g:Node)->Dictionary:
	return {"state":str(g.state),"tick":int(g.tick),"run_id":int(g.run_id),"shots":int(g.shots),
		"scene_time":float(g.time),"time_scale":Engine.time_scale,"physics_frame":Engine.get_physics_frames(),
		"process_frame":Engine.get_process_frames(),"world_life_clock":float(g.world.life_clock),
		"distance":float(g.distance),"total_path":float(g.total_path),"score":int(g.stage_score),
		"impact_count":int(g.impact_count),"tire":body(g.tire),"camera":{"transform":tf(g.camera.global_transform),"fov":g.camera.fov,"shot":int(g.camera.shot)},
		"contacts":contacts(g)}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--row-output="):out=a.trim_prefix("--row-output=")
		if a.begins_with("--review-source-sha="):source_sha=a.trim_prefix("--review-source-sha=")
	if out.is_empty() or source_sha.length()!=40 or "--capture-mode" not in args or "--web-stable-shadows" not in args or "--web-stable-shape-bounds" in args or "--no-web-stable-shape-bounds" in args or "--web-native-sampling-review" in args or "--no-web-native-sampling-review" in args:
		printerr("Explicit exact source trace, default-off route and row output required")
		quit(2);return
	var g:Node=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);await ticks(10);g.career.read_only=true
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if sun==null:check(false,"actual game sun found");quit(2);return
	Shadow.install(sun)
	var system:=sun.get_node_or_null("WebStableGroundShadows") as WebStableGroundShadows
	if system==null:check(false,"actual existing Web projector installed");quit(3);return
	var has_optional:=("oriented_shape_bounds" in system)
	check(not has_optional or not bool(system.get("oriented_shape_bounds")),"baseline or explicit current default-off geometry")
	await ticks(30)
	var settings:Node=root.get_node("PlayerSettings")
	var save_before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else ""
	var setup:Dictionary={"ready":pose(g),"targets":targets(g),"actual_settings":settings.values.duplicate(true),
		"biome":int(g.biome),"tire_id":str(g.career.selected_id),"actual_spec":g.effective_spec(),
		"actual_world_bounds":g.world.physical_bounds(),"career_save_before":save_before,"has_optional_shape_property":has_optional}
	press(g,KEY_SPACE)
	var launch:=pose(g)
	var physical:Array=[];var shadow:Array=[];var rows:Array=[];var initial:Vector3=g.tire.global_position;var max_queries:=0;var visible:=0
	for i in 1020:
		await physics_frame
		if g.state!="RUNNING":break
		# Preserve exact original SHA row format as well as detailed read-only
		# observations. No per-tick disk I/O, no source physics or camera writes.
		physical.append([LabTrace.vec(g.tire.global_position),LabTrace.vec(g.tire.linear_velocity),LabTrace.vec(g.tire.angular_velocity),g.stage_score,g.impact_count,g.state,Engine.time_scale,LabTrace.vec(g.camera.global_position),LabTrace.vec(g.camera.global_basis.x),LabTrace.vec(g.camera.global_basis.y),LabTrace.vec(g.camera.global_basis.z),g.camera.fov])
		var state:=system.snapshot();visible+=int(state.hero_visible);max_queries=maxi(max_queries,int(state.peak_queries_per_tick))
		var id:int=g.tire.get_instance_id();var index:int=system.active.get(id,-1)
		var shadow_row:Array=[]
		if index>=0 and system.slots[index].visual.visible:
			var extent:AABB=system.slots[index].mesh.get_aabb()
			shadow_row=[LabTrace.vec(extent.size),state.hero_shadow_center,state.hero_body_position]
			shadow.append(shadow_row)
		var row:=pose(g)
		row["index"]=i
		row["legacy_physical"]=physical[-1]
		row["legacy_shadow"]=shadow_row
		rows.append(row)
	check(physical.size()==1020 and g.tire.global_position.distance_to(initial)>20.0,"actual full legal rolling route with default camera")
	check(g.impact_count>0 and g.stage_score>0,"actual score and target events occurred")
	check(visible>=800 and max_queries<=Shadow.MAX_QUERIES_PER_TICK and not sun.shadow_enabled,"same existing bounded projected backend with visible real rolling caster")
	var save_after:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else ""
	var report:Dictionary={"source_sha":source_sha,"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),"setup":setup,"launch":launch,"rows":rows,
		"legacy_physical_sha256":JSON.stringify(physical).sha256_text(),"legacy_shadow_sha256":JSON.stringify(shadow).sha256_text(),
		"visible":visible,"frames":physical.size(),"distance":g.distance,"actual_displacement_m":g.tire.global_position.distance_to(initial),
		"score":g.stage_score,"hits":g.impact_count,"checks":checks,"failures":bad,"career_save_after":save_after}
	var f:=FileAccess.open(out,FileAccess.WRITE)
	if f==null:printerr("cannot write actual row evidence");quit(4);return
	f.store_string(JSON.stringify(report)+"\n")
	f.close()
	print("WEB CURRENT ROLLING TRACE ",report.legacy_physical_sha256," shadow=",report.legacy_shadow_sha256," distance=",g.distance," checks=",checks-bad,"/",checks)
	g.trace.close();g.queue_free();await ticks(3);quit(bad)
