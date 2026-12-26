extends SceneTree
# Predeclared measured source tree positions and legal FreeExplore start points.
# No tire relocation after release, no applied impulses or injected contact.
const ROUTES=[
	{"id":"HIST-CANOPY-1819-1020","q":Vector2(-654.636,-185.0218)},
	{"id":"HIST-CANOPY-1792-1058","q":Vector2(-616.8516,-211.8896)},
	{"id":"HIST-CANOPY-1641-1279","q":Vector2(-394.8381,-363.9513)}]
var bad:=0
var checks:=0
var contacts:Array=[]
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v)
	print(("PASS " if v else "FAIL ")+msg)
func _contact(body:Node,g:Node)->void:
	if body.is_in_group("highland_source_tree"):
		contacts.append({"id":str(body.name),"time":g.time,"tire_position":str(g.tire.global_position),"incoming":str(g.pre_contact_dir*g.pre_contact_speed),"outgoing":str(g.tire.linear_velocity),"solver_delta_impulse_ns":g.tire.mass*(g.pre_contact_dir*g.pre_contact_speed-g.tire.linear_velocity).length()})
func save_frame(label:String,g:Node,cam:Camera3D)->void:
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var out:=OS.get_environment("HIGHLAND_TREE_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	check(im!=null and not im.is_empty() and im.save_png(out+"/"+label+".png")==OK,"actual native framebuffer "+label)
	print("HIGHLAND SOURCE TREE FRAME ",JSON.stringify({"label":label,"camera":str(cam.global_transform),"tire":str(g.tire.global_transform),"velocity":str(g.tire.linear_velocity),"score":g.stage_score,"time":g.time,"renderer":RenderingServer.get_current_rendering_method()}))
# Detached source-root visual inspection after genuine natural contact.
# Actual tire body stays paused at its previous legal contact, not teleported.
func root_visual_height(mesh:ArrayMesh,q:Vector2)->float:
	var ar:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
	var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	for i in range(0,ix.size(),3):
		var aa:=v[ix[i]]
		var bb:=v[ix[i+1]]
		var cc:=v[ix[i+2]]
		var a:=Vector2(aa.x,aa.z)
		var b:=Vector2(bb.x,bb.z)
		var c:=Vector2(cc.x,cc.z)
		var den:float=(b-a).cross(c-a)
		if absf(den)<.000001:continue
		var u:float=(q-a).cross(c-a)/den
		var t:float=(b-a).cross(q-a)/den
		if u>=-.00001 and t>=-.00001 and u+t<=1.00001:return aa.y+(bb.y-aa.y)*u+(cc.y-aa.y)*t
	return NAN

func inspect_root(g:Node,w:MountainWorld,forest:HighlandPlayableCanopy)->void:
	var id:="HIST-CANOPY-2036-0534"
	var site:Dictionary={}
	var si:=-1
	for i in forest.sites.size():
		if str(forest.sites[i].id)==id:
			site=forest.sites[i]
			si=i
	check(not site.is_empty(),"actual original source severe floating-root site exists")
	if site.is_empty():return
	var root_pos:Vector3=site.pose.origin
	var q:=Vector2(root_pos.x,root_pos.z)
	var k:=Vector2i((q-w.regional_profile.minimum)/160.)
	var stream:RegionalTerrainStream=w.regional_stream
	var node:=stream.coarse.get(k) as MeshInstance3D
	var candidate:bool="--highland-source-canopy-root-relief" in OS.get_cmdline_user_args()
	check(node!=null and node.visible and not stream.fine.has(k),"actual source coarse terrain visible, source inspector not a physical tire relocation")
	if node==null:return
	var visual_y:=root_visual_height(node.mesh as ArrayMesh,q-Vector2(node.position.x,node.position.z))
	var source_y:float=w.regional_profile.height(q.x,q.y)
	var gap:=root_pos.y-visual_y
	check(is_finite(visual_y) and (absf(gap)<.01 if candidate else gap>1.4),"actual original source mesh root vertical gap corrected only by candidate")
	check((stream.highland_root_relief!=null)==candidate,"only candidate localized original root relief binding")
	if candidate:
		var relief:=stream.highland_root_relief.snapshot()
		check(relief.actual_meshes==25 and relief.additional_triangles==26731 and stream.base_visual_triangles==1011531 and relief.max_perimeter_error_m<.0002,"actual full stage original source patch triangles and unchanged perimeter")
	else:check(stream.base_visual_triangles==984800,"actual original baseline adaptive visual triangle count")
	var eye_q:=Vector2(-1147.2838,37.28095)
	var eye:=Vector3(eye_q.x,w.regional_profile.height(eye_q.x,eye_q.y)+2.,eye_q.y)
	var look:=root_pos+Vector3.UP*1.6
	var cam:=Camera3D.new()
	cam.process_mode=Node.PROCESS_MODE_ALWAYS
	root.add_child(cam)
	var lens:=w.exposure.duplicate() as CameraAttributesPhysical
	lens.frustum_focal_length=35.
	lens.frustum_focus_distance=eye.distance_to(look)
	lens.frustum_near=.08
	lens.frustum_far=18000.
	cam.attributes=lens
	cam.global_position=eye
	cam.look_at(look)
	cam.current=true
	forest._rebuild(eye)
	var key:=forest._key(site,0)
	var binding:bool=forest.groups.has(key) and forest.groups[key].ids.has(si)
	if binding:
		var group:Dictionary=forest.groups[key]
		var at:int=group.ids.find(si)
		var mm:=group.nodes[0] as MultiMeshInstance3D
		var part:Dictionary=forest.models[site.model].lods[0].parts[0]
		binding=mm.multimesh.get_instance_transform(at).is_equal_approx(site.pose*part.pose)
	check(binding,"same actual source tree near original source mesh at detached camera")
	var clearance:=INF
	for i in 101:
		var p:=eye.lerp(look,float(i)/100.)
		clearance=minf(clearance,p.y-w.regional_profile.height(p.x,p.z))
	check(clearance>.5,"actual measured source camera line-of-sight")
	for i in 8:await RenderingServer.frame_post_draw
	print("HIGHLAND ROOT SCENE ALIGNMENT ",JSON.stringify({"id":id,"candidate":candidate,"source_model":site.model,"source_height":source_y,"actual_same_tree_root":str(root_pos),"actual_native_coarse_visual_y":visual_y,"source_root_visual_gap_m":gap,"source_tree_native_mesh_pose":binding,"actual_base_visual_triangles":stream.base_visual_triangles,"source_camera_clearance_m":clearance,"paused_legal_tire":str(g.tire.global_transform),"time":g.time,"velocity":str(g.tire.linear_velocity),"score":g.stage_score,"root_relief":stream.highland_root_relief.snapshot() if candidate else {}}))
	await save_frame("03-source-root-seat-inspection",g,cam)
	cam.queue_free()

func attempt(index:int,native:bool)->Dictionary:
	contacts.clear()
	set_meta(FreeExplorePlacement.STAGE_META,1)
	var g=load("res://scenes/descent_explore.tscn").instantiate()
	root.add_child(g)
	for i in 12:await physics_frame
	var w:MountainWorld=g.world
	var forest:HighlandPlayableCanopy=w.highland_playable_canopy
	var route:Dictionary=ROUTES[index]
	var id:=str(route.id)
	if forest==null:
		var why:="source tree not legally activated"
		g.queue_free()
		await process_frame
		return {"ok":false,"id":id,"reason":why}
	var site_index:=-1
	var site:Dictionary={}
	for i in forest.sites.size():
		if str(forest.sites[i].id)==id:
			site_index=i
			site=forest.sites[i]
	var q:Vector2=route.q
	if site.is_empty():
		g.queue_free()
		await process_frame
		return {"ok":false,"id":id,"reason":"source crown missing or unresolved"}
	FreeExplorePlacement.sync_site(g,w,q)
	for i in 3:await physics_frame
	if not forest.bodies.has(id):
		g.queue_free()
		await process_frame
		return {"ok":false,"id":id,"reason":"predictive source trunk not resident at legal approach"}
	var body:StaticBody3D=forest.bodies[id]
	var target:=Vector2(body.position.x,body.position.z)
	var heading:Vector2=(target-q).normalized()
	g.exploration_panel.close()
	g.aim_slider.value=fposmod(rad_to_deg(atan2(heading.y,heading.x))+90.,360.)
	g.power_slider.value=g.power_slider.max_value
	g.slow_enabled=false
	var checked:Dictionary=await g.explore_place(q,"suv")
	if not checked.get("ok",false):
		g.queue_free()
		await process_frame
		return {"ok":false,"id":id,"reason":checked.get("reason","legal placement rejected")}
	g.exploration_panel.close()
	g.aim_slider.value=fposmod(rad_to_deg(atan2(heading.y,heading.x))+90.,360.)
	g.power_slider.value=g.power_slider.max_value
	for i in 4:await physics_frame
	forest.sync(g.tire.global_position)
	forest._rebuild(g.tire.global_position)
	var key:=forest._key(site,0)
	var same_root:bool=forest.groups.has(key) and forest.groups[key].ids.has(site_index) and body.position.is_equal_approx(site.pose.origin)
	var world_alignment:bool=same_root
	if native and same_root:
		var group:Dictionary=forest.groups[key]
		var at:int=group.ids.find(site_index)
		var m:=group.nodes[0] as MultiMeshInstance3D
		var part:Dictionary=forest.models[site.model].lods[0].parts[0]
		world_alignment=world_alignment and m.multimesh.get_instance_transform(at).is_equal_approx(site.pose*part.pose)
	var center:Vector3=body.global_position+(Vector3(site.segments[1].a)+Vector3(site.segments[1].b))*.5
	var radius:float=site.segments[1].radius
	var ray:=PhysicsRayQueryParameters3D.create(center-Vector3.RIGHT*(radius+.25),center+Vector3.RIGHT*(radius+.25),1,[w.surface.get_rid()])
	var witness:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	var jolt_aligned:bool=not witness.is_empty() and witness.get("collider")==body and Vector3(witness.position).distance_to(center)<=radius*1.14+.012
	var resident_shape_alignment:=true
	for actual in forest.sites:
		if not forest.bodies.has(actual.id):continue
		var physical:StaticBody3D=forest.bodies[actual.id]
		resident_shape_alignment=resident_shape_alignment and physical.position.is_equal_approx(actual.pose.origin) and physical.get_child_count()==actual.segments.size()
		for k in physical.get_child_count():
			var shape:=physical.get_child(k) as CollisionShape3D
			var cylinder:=shape.shape as CylinderShape3D
			var seg:Dictionary=actual.segments[k]
			resident_shape_alignment=resident_shape_alignment and cylinder!=null and shape.position.is_equal_approx((seg.a+seg.b)*.5) and shape.basis.y.is_equal_approx((Vector3(seg.b)-Vector3(seg.a)).normalized()) and absf(cylinder.radius-float(seg.radius))<.0001 and absf(cylinder.height-Vector3(seg.a).distance_to(seg.b))<.0001
	var verified:bool=same_root and world_alignment and jolt_aligned and resident_shape_alignment
	print("HIGHLAND TREE ALIGNMENT ",JSON.stringify({"id":id,"source_model":site.model,"source_role":site.role,"physical_root":str(body.position),"visual_root":str(site.pose.origin),"native_near_original_source_lod":same_root,"actual_native_multimesh_transform":world_alignment,"jolt_actual_trunk_ray":jolt_aligned,"all_resident_shapes_match_source_pose":resident_shape_alignment,"ray_collider_position":str(witness.get("position",Vector3.ZERO)),"measured_collider_radius_m":radius,"source_height_m":site.source_height,"source_width_m":site.source_width,"source_seat_delta_m":absf(float(site.physical_seat)-float(site.source_seat))}))
	if not verified:
		g.queue_free()
		await process_frame
		return {"ok":false,"id":id,"reason":"actual trunk ray/visual alignment failed"}
	var cam:Camera3D
	if native:
		paused=true
		var side:=Vector2(-heading.y,heading.x)
		var eye_q:=q-heading*1.6+side*2.8
		var eye:=Vector3(eye_q.x,maxf(w.height(eye_q.x,eye_q.y)+1.55,body.position.y+2.25),eye_q.y)
		cam=Camera3D.new()
		cam.process_mode=Node.PROCESS_MODE_ALWAYS
		root.add_child(cam)
		var lens:=w.exposure.duplicate() as CameraAttributesPhysical
		lens.frustum_focal_length=35.
		lens.frustum_near=.08
		lens.frustum_far=18000.
		var look:Vector3=g.tire.global_position.lerp(body.position+Vector3.UP*.8,.58)
		lens.frustum_focus_distance=eye.distance_to(look)
		cam.attributes=lens
		cam.global_position=eye
		cam.look_at(look)
		cam.current=true
		forest._rebuild(eye)
		for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
		for i in 8:await RenderingServer.frame_post_draw
		await save_frame("01-legal-ready",g,cam)
		paused=false
	var initial:Vector3=g.tire.global_position
	g.tire.body_entered.connect(_contact.bind(g))
	g.launch()
	var frames:=0
	var key_hit:="rigid:"+id
	while g.state=="RUNNING" and frames<180:
		await physics_frame
		frames+=1
		if g.career_hits.hits.has(key_hit):break
	var hit:Dictionary=g.career_hits.hits.get(key_hit,{})
	var actual_contact:=false
	for c in contacts:
		if c.id==id and float(c.solver_delta_impulse_ns)>0.:actual_contact=true
	var passed:bool=actual_contact and float(hit.get("evidence_ns",0.))>0. and g.total_path>0. and g.tire.global_position.distance_to(initial)>.1 and g.stage_score>=45
	var result:Dictionary={"ok":passed,"route_index":index,"id":id,"start":str(q),"source_tree_root":str(body.position),"chosen_tire":g.career.selected_id,"actual_legal_placement":checked.ok,"stage":g.biome,"frames":frames,"path_m":g.total_path,"score":g.stage_score,"actual_contact":actual_contact,"solver_hit":hit,"actual_contact_signals":contacts.duplicate(true),"initial":str(initial),"tire_end":str(g.tire.global_position),"forest":forest.snapshot(),"reason":"" if passed else "no positive solver hit of selected real source tree"}
	print("HIGHLAND TREE NATURAL ATTEMPT ",JSON.stringify(result))
	if native and passed:
		paused=true
		for i in 3:await RenderingServer.frame_post_draw
		await save_frame("02-actual-source-trunk-impact",g,cam)
		await inspect_root(g,w,forest)
		paused=false
	if is_instance_valid(cam):cam.queue_free()
	g.queue_free()
	await process_frame
	await physics_frame
	return result
func run()->void:
	var native:=not OS.get_environment("HIGHLAND_TREE_OUT").is_empty()
	var wanted:=OS.get_environment("HIGHLAND_TREE_TARGET_INDEX").to_int() if native else -1
	var result:Dictionary={}
	if native:
		result=await attempt(wanted,true)
	else:
		for i in ROUTES.size():
			result=await attempt(i,false)
			if result.get("ok",false):break
	check(result.get("ok",false),"actual legal FreeExplore launch scores positive real source trunk solver impact, no injected contact")
	if result.get("ok",false):
		check(int(result.forest.peak_source_triangles)<=HighlandPlayableCanopy.MAX_TRIANGLES and int(result.forest.lod_counts[0])<=HighlandPlayableCanopy.MAX_FULL,"bounded native source mesh LOD across whole playable forest")
	print("HIGHLAND TREE NATURAL RESULT ",JSON.stringify(result))
	quit(bad)
