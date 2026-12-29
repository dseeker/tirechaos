extends SceneTree
## Source-only optional Swiss crag+photo, against exact stock public route.
## Derived from fbee07f36eadff62a396fd20a179049dfca55522's site7615.
## No runtime, assets, scoring or physics edit. All three arms use the real 2m
## survey stage, actual existing hub/Atlas controls and manual launch handler.
const CASES={"7615":{"recipe":"stock_box","tire":"heavy_truck","speed":10.,"release":Vector2(2457.99438476562,4752.4052734375)}}
const SOURCE_XZ={"7615":Vector2(2460.71069335938,4752.4072265625)}
const CRAG="--swiss-survey-crags"
const PHOTO="--swiss-photo-macro"
var arm:=""
var physical:Array[Dictionary]=[]
func actual_flags(args:PackedStringArray)->bool:
	if arm=="stock":return CRAG not in args and PHOTO not in args and "--no-swiss-survey-crags" not in args and "--no-swiss-photo-macro" not in args
	if arm=="positive":return CRAG in args and PHOTO in args and "--no-swiss-survey-crags" not in args and "--no-swiss-photo-macro" not in args
	if arm=="negative":return CRAG in args and PHOTO in args and "--no-swiss-survey-crags" in args and "--no-swiss-photo-macro" in args
	return false
func transform_values(t:Transform3D)->Array:
	return [LabTrace.vec(t.origin),LabTrace.vec(t.basis.x),LabTrace.vec(t.basis.y),LabTrace.vec(t.basis.z)]
func shader_and_collision_shapes(world:SwissTerrain)->Dictionary:
	# Inspect actual physics resources once per stable route boundary, never
	# use coarse visual meshes as a proxy for the authoritative layer1 faces.
	var shapes:Array[Dictionary]=[]
	var agenda:Array[Node]=[]
	for value in world.fine.values():agenda.append(value)
	while not agenda.is_empty():
		var node:Node=agenda.pop_back()
		if node is CollisionShape3D:
			var shape:Shape3D=node.shape
			assert(shape is ConcavePolygonShape3D and node.get_parent() is StaticBody3D)
			var body:=node.get_parent() as StaticBody3D
			var faces:PackedVector3Array=(shape as ConcavePolygonShape3D).get_faces()
			assert(not faces.is_empty() and faces.size()%3==0)
			var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(faces))
			shapes.append({"path":str(world.get_path_to(node)),"faces":faces.size()/3,"shape_hash":h.finish().hex_encode(),"world_pose":transform_values(node.global_transform),"layer":body.collision_layer,"mask":body.collision_mask,"friction":body.physics_material_override.friction,"bounce":body.physics_material_override.bounce})
		for child in node.get_children():agenda.append(child)
	shapes.sort_custom(func(a,b):return a.path<b.path)
	assert(not shapes.is_empty())
	var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(var_to_bytes(shapes))
	return {"sha256":context.finish().hex_encode(),"shapes":shapes.size()}
func witness(g:Node,target:RigidBody3D,tick:int,support:Dictionary)->Dictionary:
	var fine:Array[String]=[];var precise:Array[String]=[]
	for k in g.world.fine:fine.append(str(k))
	for k in g.world.survey_detail.active:precise.append(str(k))
	fine.sort();precise.sort()
	return {"tick":tick,"tire_pose":transform_values(g.tire.global_transform),"tire_linear":LabTrace.vec(g.tire.linear_velocity),"tire_angular":LabTrace.vec(g.tire.angular_velocity),"tire_mass":g.tire.mass,"target_pose":transform_values(target.global_transform),"target_linear":LabTrace.vec(target.linear_velocity),"target_angular":LabTrace.vec(target.angular_velocity),"target_mass":target.mass,"score":g.stage_score,"state":g.state,"elapsed":g.elapsed,"path_m":g.path_length,"clock":Engine.time_scale,"fine":fine,"precise":precise,"ledger":g.ledger.hits.duplicate(true),"support":support}
var checks:=0;var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	# Programmatic existing public keyboard handler. Not actual mouse input.
	var e:=InputEventKey.new();e.keycode=key;e.pressed=true;g._unhandled_input(e)
func support_sample(world:SwissTerrain,body:RigidBody3D)->Dictionary:
	var min_delta:=INF;var v:=Vector3.INF;var points:=0
	for c in body.get_children():
		if not c is CollisionShape3D:continue
		var verts:=PackedVector3Array()
		if c.shape is BoxShape3D:
			var b:=AABB(-c.shape.size*.5,c.shape.size)
			for i in 8:verts.append(b.get_endpoint(i))
		elif c.shape is ConvexPolygonShape3D:verts=c.shape.points
		else:return {"ok":false,"reason":"unsupported target shape in this explicit gear-site gate"}
		for local in verts:
			var q:Vector3=c.global_transform*local;var d:=q.y-world.height(q.x,q.z);points+=1
			if d<min_delta:min_delta=d;v=q
	if points==0 or not v.is_finite() or not world.fine.has(world._chunk_key(body.global_position)) or not world.fine.has(world._chunk_key(v)):
		return {"ok":false,"reason":"body or lowest actual source point not resident","points":points}
	var h:=world.height(v.x,v.z)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(v.x,h+4.,v.z),Vector3(v.x,h-4.,v.z),1))
	if hit.is_empty():return {"ok":false,"reason":"actual terrain layer ray missing","point":LabTrace.vec(v)}
	var floor:Vector3=hit.position
	return {"ok":true,"algebraic_support_m":min_delta,"actual_support_m":v.y-floor.y,"ray_error_m":absf(floor.y-h),"point":LabTrace.vec(v),"normal":LabTrace.vec(hit.normal),"resident":true,"points":points}
func run()->void:
	var case_id:="7615"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--review-site="):case_id=a.trim_prefix("--review-site=")
		if a.begins_with("--crag-photo-arm="):arm=a.trim_prefix("--crag-photo-arm=")
	if not CASES.has(case_id) or DisplayServer.get_name()!="headless" or not actual_flags(OS.get_cmdline_user_args()) or "--swiss-survey-detail" not in OS.get_cmdline_user_args() or "--execute-swiss-crag-photo-public-route" not in OS.get_cmdline_user_args():printerr("Full public scene is an explicitly scheduled independent gate; nothing run");quit(2);return
	var rec:Dictionary=CASES[case_id];var source_id:="SWISS-TARGET-"+case_id
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await frames(2)
	var nav:=root.get_node("ModeNavigation");nav.open_modes();await process_frame
	check(nav.hub.cards.size()==12 and nav.hub.cards[11].visible,"actual public exploration mode card")
	set_meta(FreeExplorePlacement.STAGE_META,4);nav.hub.cards[11].pressed.emit()
	var g:Node3D
	for i in 500:
		await process_frame
		var maybe:=current_scene
		if is_instance_valid(maybe) and maybe.has_method("explore_stage_index") and int(maybe.call("explore_stage_index"))==4 and maybe.get("state")=="READY" and is_instance_valid(maybe.get("exploration_panel")):g=maybe;break
	if g==null:check(false,"actual Swiss exploration stage READY");quit(3);return
	await frames(3)
	check(g.career.exploring() and g.career.read_only,"actual public exploration read-only career")
	var spec:Dictionary={}
	for list in g.targets.placements.values():
		for s in list:
			if s.id==source_id:spec=s;break
	if spec.is_empty():check(false,"same actual registered source ID in complete stage");quit(4);return
	check(str(spec.get("full_resort_recipe","")).is_empty() and g.targets.source_count==8977,"actual same stock world registry and no catalog experiment")
	var positive:bool=arm=="positive"
	check(g.world.survey_detail!=null and g.world.crag_lod_enabled==positive and bool(g.world.visual_material.get_shader_parameter("swiss_photo_macro_enabled"))==positive,"actual selected visual switches and resident measured survey backend")
	var strides:Array[int]=[];var actual_coarse_faces:=0
	for z in SwissTerrain.CHUNKS:
		for x in SwissTerrain.CHUNKS:
			var k:=Vector2i(x,z);strides.append(g.world.visual_coarse_stride_for_chunk(k))
			var mesh:ArrayMesh=g.world.coarse[k].mesh
			var ar:=mesh.surface_get_arrays(0);actual_coarse_faces+=ar[Mesh.ARRAY_INDEX].size()/3
	check(strides.size()==256 and strides.count(2)==(48 if positive else 0) and strides.count(4)==(208 if positive else 256) and actual_coarse_faces==(455680 if positive else 311296),"actual 48 selected native coarse tiles and indexed faces, stock and negative match")
	var photo_tex:=g.world.visual_material.get_shader_parameter("swiss_photo_macro") as Texture2D
	if positive:check(photo_tex!=null and photo_tex.get_width()==2048 and photo_tex.get_height()==2048,"actual source photograph texture present")
	print("SWISS CRAG PHOTO VISUAL ",JSON.stringify({"arm":arm,"crags":g.world.crag_lod_enabled,"photo":bool(g.world.visual_material.get_shader_parameter("swiss_photo_macro_enabled")),"strides":strides,"coarse_triangles":actual_coarse_faces,"photo_size":[photo_tex.get_width(),photo_tex.get_height()] if photo_tex!=null else [0,0]}))
	if bad>0:quit(4);return
	var panel:FreeExplorePanel=g.exploration_panel;var release:Vector2=rec.release;var p:Vector2=spec.position
	check(p.distance_to(SOURCE_XZ[case_id])<.05,"same predeclared compact source world seat in full stage")
	if bad>0:quit(4);return
	var dir:Vector2=(p-release).normalized();var desired:=fposmod(roundf((rad_to_deg(atan2(dir.y,dir.x))+90.)/5.)*5.,360.)
	# Existing programmatic public keyboard actions adjust aim before Atlas
	# confirmation, so the real public release clearance uses exact aim.
	panel.close()
	for i in 73:
		var angle:=wrapf(desired-g.heading,-180.,180.)
		if absf(angle)<.01:break
		press(g,KEY_D if angle>0. else KEY_A)
	var heading:float=g.heading
	check(absf(wrapf(desired-heading,-180.,180.))<.01,"public keyboard aim matches predetermined 5-degree route")
	panel.open();panel.tire_picker.select(CareerProgress.TIRE_IDS.find(rec.tire));panel.map.selected=release;panel._picked(release)
	if panel.confirm_button.disabled:check(false,"predeclared recorded release safe: "+panel.status.text);quit(5);return
	panel.confirm_button.pressed.emit()
	for i in 90:
		await physics_frame
		if not panel.busy:break
	check(not panel.visible and g.career.selected_id==rec.tire and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(release)<.05,"public actual Atlas placement accepted, frozen correct tire and exact release")
	if bad>0:quit(5);return
	var target:RigidBody3D=g.targets.live.get(source_id)
	check(is_instance_valid(target) and not bool(target.get_meta("full_resort_gear",false)) and target.get_meta("target_id")==source_id,"same actual regional target in scene")
	if not is_instance_valid(target):quit(6);return
	var initial:Vector3=target.global_position;var launch_pos:Vector3=g.tire.global_position
	check(not target.contact_monitor and target.max_contacts_reported==0,"ordinary actual unmonitored target contact configuration retained")
	var first_support:=support_sample(g.world,target)
	physical.append(witness(g,target,-1,first_support))
	var collider_ready:=shader_and_collision_shapes(g.world)
	check(first_support.get("ok",false) and float(first_support.get("actual_support_m",-INF))>=-.035 and float(first_support.get("ray_error_m",INF))<=.015,"actual resident layer1 source terrain support before legal launch")
	if bad>0:quit(6);return
	for i in 80:
		if absf(float(rec.speed)-g.power)<=.25:break
		press(g,KEY_W if g.power<float(rec.speed) else KEY_S)
	check(absf(float(rec.speed)-g.power)<=.25,"actual public keyboard launch power within quarter m/s")
	press(g,KEY_SPACE)
	check(g.state=="RUNNING" and not g.tire.freeze,"existing public SPACE launch accepted, no injected pose/velocity")
	var hit:Dictionary={};var peak:=0.;var motion:=0.;var after_ticks:=0;var missing_support:=0;var below_ticks:=0;var ray_error:=0.;var min_support:=INF;var worst:Dictionary={}
	for i in 360:
		await physics_frame
		if is_instance_valid(target):
			peak=maxf(peak,target.linear_velocity.length());motion=maxf(motion,target.global_position.distance_to(initial))
			var support:=support_sample(g.world,target)
			physical.append(witness(g,target,i,support))
			if support.get("ok",false):
				var d:float=support.actual_support_m;ray_error=maxf(ray_error,float(support.ray_error_m));below_ticks+=int(d<-.035)
				if d<min_support:min_support=d;worst=support.duplicate(true);worst.tick=i
			else:missing_support+=1
		else:missing_support+=1
		if g.ledger.hits.has(source_id):hit=g.ledger.hits[source_id]
		if not hit.is_empty():after_ticks+=1
		if after_ticks>=90:break
		if g.state!="RUNNING":break
	var rows:Array=[]
	for event in g.score_events:
		if event.event=="physical_target_hit" and event.data.id==source_id:rows.append(event)
	check(not hit.is_empty() and float(hit.get("evidence_ns",0.))>0. and rows.size()==1 and int(rows[0].data.base_points)==440 and g.targets.struck.has(source_id),"actual same target solver credit once and unchanged base440")
	check(motion>.02 and peak>.05,"actual finite physical target displacement")
	check(after_ticks>=90 and missing_support==0 and below_ticks==0 and min_support>=-.035 and ray_error<=.015,"actual same body stays resident and supported by true terrain rays through90 post-contact ticks")
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save bytes unchanged")
	var collider_end:=shader_and_collision_shapes(g.world)
	print("SWISS CRAG PHOTO COLLIDERS ",JSON.stringify({"ready":collider_ready,"end":collider_end}))
	print("SWISS CRAG PHOTO PHYSICAL ROWS ",JSON.stringify(physical))
	print("SWISS CRAG PHOTO ROUTE ACTUAL ",JSON.stringify({"id":source_id,"recipe":rec.recipe,"release":[release.x,release.y],"actual_release":LabTrace.vec(launch_pos),"heading":heading,"power":g.power,"hit":hit,"rows":rows,"peak_target_speed_mps":peak,"max_displacement_m":motion,"state":g.state,"first_support":first_support,"worst_support":worst,"min_actual_support_m":min_support,"below_ticks":below_ticks,"missing_support_ticks":missing_support,"max_ray_error_m":ray_error,"post_contact_ticks":after_ticks,"survey_detail":g.world.survey_detail!=null,"registry_count":g.targets.source_count,"resident_peak":g.world.max_resident,"score":g.stage_score}))
	print("SWISS CRAG PHOTO PUBLIC ROUTE ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))

