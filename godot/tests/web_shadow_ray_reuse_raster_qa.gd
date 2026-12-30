extends Node3D
## Tiny, two independent genuine physics worlds, no game/production edits.
const Projector=preload("res://scripts/web_stable_ground_shadows.gd")
const PHASES:=[40,20,20,20,25]
var checks:=0
var bad:=0
var capture_id:=0

class RayWitness extends WebStableGroundShadows:
	var actual_rows:Array=[]
	var rid_paths:Dictionary={}
	var phase_start:=0
	var malformed:=0
	func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
	func _ray(space:PhysicsDirectSpaceState3D,p:Vector2,top:float,bottom:float,exclude:Array[RID])->Dictionary:
		var hit:=super._ray(space,p,top,bottom,exclude)
		var excluded:Array=[]
		for rid in exclude:
			if not rid_paths.has(rid):malformed+=1
			excluded.append({"path":rid_paths.get(rid,""),"rid":rid.get_id()})
		var canonical:Dictionary={}
		var raw_identity:Dictionary={}
		if not hit.is_empty():
			var keys:=hit.keys();keys.sort()
			if keys!=["collider","collider_id","face_index","normal","position","rid","shape"]:malformed+=1
			var body:Variant=hit.get("collider")
			if not body is CollisionObject3D or not is_instance_valid(body):
				malformed+=1
			else:
				var rid:RID=hit.rid
				var path:=str(body.get_path())
				if hit.collider_id!=body.get_instance_id() or rid!=body.get_rid() or rid_paths.get(rid,"")!=path:malformed+=1
				raw_identity={"collider_id":hit.collider_id,"rid":rid.get_id(),"actual_relation":true}
				canonical={"collider":path,"collider_id":path,"rid":path,"face_index":hit.face_index,"shape":hit.shape,"normal":_v(hit.normal),"position":_v(hit.position)}
		actual_rows.append({"relative_tick":Engine.get_physics_frames()-phase_start,"point":[p.x,p.y],"from_y":top,"to_y":bottom,"exclude":excluded,"result":canonical,"raw_hit_identity":raw_identity})
		return hit

func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func pose(t:Transform3D)->Array:return [v3(t.origin),v3(t.basis.x),v3(t.basis.y),v3(t.basis.z)]
func material(color:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=color;return m
func box(node:Node3D,extent:Vector3,tint:Color)->void:
	var sh:=BoxShape3D.new();sh.size=extent
	var c:=CollisionShape3D.new();c.shape=sh;node.add_child(c)
	var m:=BoxMesh.new();m.size=extent
	var vis:=MeshInstance3D.new();vis.mesh=m;vis.material_override=material(tint);node.add_child(vis)
func make_body(stage:Node3D,p:Vector3,label:String,layer:int=2)->RigidBody3D:
	var b:=RigidBody3D.new();b.name=label;b.freeze=true;b.collision_layer=layer;b.collision_mask=1;b.position=p
	box(b,Vector3(.8,1,1),Color(.15,.16,.18) if layer==4 else Color(.45,.32,.21))
	stage.add_child(b);return b
func make_world(witness:bool)->Dictionary:
	var stage:=Node3D.new();stage.name="FixtureWorld";add_child(stage)
	var camera:=Camera3D.new();camera.name="Camera";stage.add_child(camera);camera.position=Vector3(0,5,8);camera.look_at(Vector3.ZERO);camera.make_current()
	var sun:=DirectionalLight3D.new();sun.name="Sun";sun.rotation_degrees=Vector3(-52,25,0);sun.shadow_enabled=true;stage.add_child(sun)
	var floor_body:=StaticBody3D.new();floor_body.name="Receiver";floor_body.position.y=-.25;floor_body.rotation_degrees.z=7;floor_body.collision_layer=1
	box(floor_body,Vector3(28,.5,28),Color(.68,.65,.56));stage.add_child(floor_body)
	var tire:=make_body(stage,Vector3(0,.62,0),"ActualTire",4)
	for i in 28:
		# Distinct positions keep real ranking deterministic, without tie-ID substitution.
		make_body(stage,Vector3(float(i%7)-3.0+.003*float(i),.62,float(i/7)*1.25-2.0+.001*float(i*i)),"Prop_%02d"%i)
	var system:WebStableGroundShadows
	if witness:
		var recorder:=RayWitness.new();recorder.name="WebStableGroundShadows";recorder.sun=sun
		sun.shadow_enabled=false;sun.shadow_contact_shadows_allow=false;sun.add_child(recorder);system=recorder
		for child in stage.get_children():
			if child is CollisionObject3D:recorder.rid_paths[child.get_rid()]=str(child.get_path())
	else:
		Projector.install(sun);system=sun.get_node_or_null("WebStableGroundShadows") as WebStableGroundShadows
	if system!=null:system.set_physics_process(false)
	return {"stage":stage,"camera":camera,"sun":sun,"tire":tire,"system":system}
# Diagnostic-only calibration and raw authoritative render-server readback.
# The actual stock diagnostic established the unsupported getter is null.
# Retain its raw value, but require the documented uploaded RS primitive.
func primitive_readback(mesh:ImmediateMesh)->Dictionary:
	var raw_mesh:Variant=mesh.surface_get_primitive_type(0)
	var rs:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	return {"mesh_getter":raw_mesh,"mesh_getter_type":typeof(raw_mesh),"mesh_triangle_constant":int(Mesh.PRIMITIVE_TRIANGLES),"rs_primitive":rs.get("primitive"),"rs_triangle_constant":int(RenderingServer.PRIMITIVE_TRIANGLES),"rs_vertex_count":rs.get("vertex_count"),"rs_index_count":rs.get("index_count"),"rs_keys":rs.keys()}

func primitive_calibration()->Array:
	var rows:Array=[]
	for mode in [Mesh.PRIMITIVE_POINTS,Mesh.PRIMITIVE_LINES,Mesh.PRIMITIVE_TRIANGLES]:
		var m:=ImmediateMesh.new()
		m.surface_begin(mode)
		m.surface_add_vertex(Vector3.ZERO)
		if mode!=Mesh.PRIMITIVE_POINTS:m.surface_add_vertex(Vector3.RIGHT)
		if mode==Mesh.PRIMITIVE_TRIANGLES:m.surface_add_vertex(Vector3.UP)
		m.surface_end()
		var row:=primitive_readback(m)
		row["requested"]=int(mode)
		row["actual_array_vertices"]=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
		var expected_vertices:=1 if mode==Mesh.PRIMITIVE_POINTS else (2 if mode==Mesh.PRIMITIVE_LINES else 3)
		check(row.rs_primitive==int(mode) and row.rs_vertex_count==expected_vertices and row.actual_array_vertices==expected_vertices and (row.rs_index_count==null or row.rs_index_count==0),"actual known uploaded nonindexed primitive calibration")
		rows.append(row)
	return rows

func geometry(w:Dictionary)->Dictionary:
	var system:WebStableGroundShadows=w.system
	var camera:Camera3D=w.camera
	var slots:Array=[]
	var actors:Array=[]
	for child in w.stage.get_children():
		if child is CollisionObject3D:
			actors.append({"path":str(child.get_path()),"pose":pose(child.global_transform),"layer":child.collision_layer,"mask":child.collision_mask,"frozen":child.freeze if child is RigidBody3D else null,"mass":child.mass if child is RigidBody3D else null})
	for i in system.slots.size():
		var slot:Dictionary=system.slots[i];var visual:MeshInstance3D=slot.visual
		var mesh:ImmediateMesh=slot.mesh
		var mat:ShaderMaterial=slot.mat
		var vertices:Array=[];var uv:Array=[];var pixels:Array=[]
		var count:=mesh.get_surface_count()
		var primitive:Dictionary={}
		if count>0:
			primitive=primitive_readback(mesh)
			check(primitive.rs_primitive==primitive.rs_triangle_constant and primitive.rs_vertex_count==24 and (primitive.rs_index_count==null or primitive.rs_index_count==0),"actual uploaded rendering-server nonindexed triangle primitive and vertex count")
			var a:=mesh.surface_get_arrays(0)
			check(a.size()==Mesh.ARRAY_MAX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array and a[Mesh.ARRAY_TEX_UV] is PackedVector2Array,"actual immediate surface arrays")
			if a.size()==Mesh.ARRAY_MAX and a[Mesh.ARRAY_VERTEX] is PackedVector3Array and a[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
				for v in a[Mesh.ARRAY_VERTEX]:
					vertices.append(v3(v))
					var world_point:=visual.to_global(v);var p:=camera.unproject_position(world_point)
					pixels.append({"pixel":[p.x,p.y],"behind":camera.is_position_behind(world_point)})
				for u in a[Mesh.ARRAY_TEX_UV]:uv.append([u.x,u.y])
			check(vertices.size()==24 and uv.size()==24 and primitive.rs_primitive==primitive.rs_triangle_constant and primitive.rs_vertex_count==24,"actual ordered uploaded triangle geometry")
		var caster:Variant=system.registry.get(slot.id)
		var source:=str(caster.get_path()) if is_instance_valid(caster) else ""
		var strength:Variant=mat.get_shader_parameter("strength")
		check(not visual.visible or (count==1 and strength is float and strength>0 and strength<=.65),"actual visible shader has configured strength and mesh")
		slots.append({"slot":i,"caster":source,"visible":visual.visible,"strength":strength,"pose":pose(visual.global_transform),"vertices":vertices,"uv":uv,"viewport_vertices":pixels,"surface_count":count,"actual_primitive_readback":primitive,"aabb":[v3(mesh.get_aabb().position),v3(mesh.get_aabb().size)],"updated":slot.updated})
	var snap:=system.snapshot()
	return {"slots":slots,"actors":actors,"camera":{"pose":pose(camera.global_transform),"fov":camera.fov,"projection":camera.projection,"near":camera.near,"far":camera.far,"cull_mask":camera.cull_mask},"sun":pose(w.sun.global_transform),"snapshot":snap,"elapsed":system.elapsed,"select_clock":system.select_clock,"last_queries":system.queries}
func pixels()->String:
	for i in 2:await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image()
	check(im!=null and im.get_size()==Vector2i(960,540),"actual full resolution engine image")
	return Marshalls.raw_to_base64(im.save_png_to_buffer()) if im!=null else ""
func browser_hold(phase:int,kind:String,image:String)->void:
	capture_id+=1
	JavaScriptBridge.eval("window.__projectorRasterReady="+JSON.stringify({"id":capture_id,"phase":phase,"kind":kind,"engine_png":image}),true)
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		var ack:Variant=JavaScriptBridge.eval("window.__projectorRasterAck||0",true)
		if (ack is int or ack is float) and int(ack)==capture_id:return
		await get_tree().process_frame
	check(false,"bounded actual browser capture acknowledgement")
func run_world(witness:bool)->Dictionary:
	var w:=make_world(witness)
	var system:WebStableGroundShadows=w.system
	if system==null:check(false,"actual projector installation");return {}
	check(system.slots.size()==14 and not w.sun.shadow_enabled,"actual source slots and disabled shadow map")
	var expected:bool=WebStableGroundShadows.ray_reuse_requested_for(OS.has_feature("web"),WebProfile.ipad_full_quality_active(),OS.get_cmdline_user_args())
	check((system._ray_reuse!=null)==expected,"actual Web real product gate")
	var recorder:=system as RayWitness
	var rows:Array=[]
	for phase in PHASES.size():
		if phase==1:w.tire.position=Vector3(2.2,.95,0)
		elif phase==2:w.camera.position+=Vector3(.45,0,.2)
		elif phase==3:w.tire.position.y=20
		elif phase==4:w.tire.position=Vector3(20,.6,0);w.camera.position=Vector3(20,5,8)
		for i in 3:await get_tree().physics_frame
		var start:=Engine.get_physics_frames()
		if witness:
			recorder.actual_rows.clear();recorder.phase_start=start
		system.set_physics_process(true)
		for i in PHASES[phase]:await get_tree().physics_frame
		system.set_physics_process(false)
		check(Engine.get_physics_frames()-start==PHASES[phase],"actual fixed solver phase callback count")
		var geo:=geometry(w)
		var hero:bool=bool(geo.snapshot.hero_visible)
		check(hero==(phase<3),"actual expected grounded/airborne/off-receiver hero visibility")
		check(geo.snapshot.peak_queries_per_tick<=60 and geo.snapshot.active<=14,"actual original source limits")
		var row:Dictionary={"phase":phase,"relative_solver_ticks":PHASES[phase],"actual_solver_start":start,"actual_solver_end":Engine.get_physics_frames(),"geometry":geo}
		if witness:
			row["rays"]=recorder.actual_rows.duplicate(true)
			check(recorder.actual_rows.size()>0 and recorder.malformed==0,"actual complete ray dictionaries and collider relation")
		else:
			var with_png:=await pixels()
			await browser_hold(phase,"projected",with_png)
			var repeat_png:=await pixels()
			await browser_hold(phase,"repeat",repeat_png)
			system.visible=false
			check(system.slots.all(func(slot:Dictionary):return not slot.visual.is_visible_in_tree()),"actual only fixture projector visibility hidden")
			var without_png:=await pixels()
			await browser_hold(phase,"without",without_png)
			system.visible=true
			check(geometry(w)==geo,"actual scene geometry and physical source unchanged after raster hold")
			row["projected_png"]=with_png;row["repeat_png"]=repeat_png;row["without_png"]=without_png
		rows.append(row)
	var allocations:int=system._ray_reuse.allocations if system._ray_reuse!=null else 0
	check(allocations==int(expected),"actual one reuse allocation iff enabled")
	w.stage.queue_free();await get_tree().process_frame
	return {"rows":rows,"reuse_active":expected,"actual_reusable_allocations":allocations}
func _ready()->void:
	if not OS.has_feature("web"):check(false,"actual Web only");get_tree().quit(1);return
	var calibration:=primitive_calibration()
	var actual_a:=await run_world(false)
	var actual_b:=await run_world(true)
	var version:=Engine.get_version_info()
	var report:Dictionary={"checks":checks,"failures":bad,"engine":{"major":int(version.major),"minor":int(version.minor),"patch":int(version.patch),"status":str(version.status),"build":str(version.build),"hash":str(version.hash)},"renderer":RenderingServer.get_current_rendering_method(),"physics_engine":ProjectSettings.get_setting("physics/3d/physics_engine"),"physics_hz":Engine.physics_ticks_per_second,"quality_scale":get_viewport().scaling_3d_scale,"actual_full_quality":WebProfile.ipad_full_quality_active(),"actual_primitive_calibration":calibration,"production":actual_a,"ray_witness":actual_b}
	JavaScriptBridge.eval("window.__projectorRasterResult="+JSON.stringify(report),true)
