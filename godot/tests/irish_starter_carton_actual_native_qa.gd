extends SceneTree
## Actual continuous native capture only; no runtime source or game state injection.
## Every exported video frame is a unique actual completed viewport render.
const CHILD := "child_bike"
const PROGRESS := "user://descent_career_v2.cfg"
const WIDTH := 1280
const HEIGHT := 720
const FPS := 30
const COUNT := 120
const MAX_CAPTURE_WALL_USEC := 2100000000
var game:Node3D
var sphere:=SphereShape3D.new()
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"

func surface(p:Vector3)->float:
	return CameraSubjectVisibility.surface(game.world,p) if game.world is MountainWorld else FreeExplorePlacement.ground(game.world,Vector2(p.x,p.z))
func cam_node()->Camera3D:return game.get("camera") as Camera3D if "camera" in game else game.get("director") as Camera3D
func cam_rig(cam:Camera3D)->SkateCameraRig:return cam.get("skate") as SkateCameraRig
func is_skate(cam:Camera3D)->bool:
	return (cam is DescentCamera and int(cam.get("shot"))==DescentCamera.Shot.SKATE) or (cam is EverestScaleDirector and int(cam.get("view"))==EverestScaleDirector.View.SKATE)
func camera_snapshot(cam:Camera3D)->Dictionary:return cam.call("director_snapshot") if cam is DescentCamera else cam.call("telemetry")
func actual_radius(cam:Camera3D)->float:return float(cam.get("subject_radius")) if cam is DescentCamera else float(game.get("radius"))
func actual_manual(cam:Camera3D)->int:return int(cam.get("manual")) if cam is DescentCamera else int(cam.get("manual_view"))
func actual_shot(cam:Camera3D)->int:return int(cam.get("shot")) if cam is DescentCamera else int(cam.get("view"))
func hit_ledger()->Dictionary:return game.career_hits.hits if "career_hits" in game else game.hit_ids
func shot_count()->int:return int(game.career_hits.launches) if "career_hits" in game else int(game.launch_serial)
func actual_heading()->float:return rad_to_deg(float(game.get("aim"))) if "aim" in game else float(game.get("heading"))-90.0
func actual_power()->float:return float(game.get("speed")) if "speed" in game else float(game.get("power"))

func actual_sample(tick:int)->Dictionary:
	var owner:=cam_node()
	var cam:=root.get_camera_3d()
	var p:Vector3=game.tire.global_position
	var v:Vector3=game.tire.linear_velocity
	var eye:Vector3=cam.global_position
	var direction:Vector3=-cam.global_basis.z
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:=actual_radius(owner)
	var row:Dictionary={"tick":tick,"tire":vec(p),"velocity":vec(v),"speed_mps":v.length(),"score":game.stage_score,"hits":hit_ledger().size(),"state":game.state,"time_scale":Engine.time_scale,"shot":actual_shot(owner),"manual":actual_manual(owner),"camera":vec(eye),"radius_m":radius,"fov":cam.fov,"pitch":rad_to_deg(atan2(direction.y,Vector2(direction.x,direction.z).length())),"absolute_roll_deg":absf(rad_to_deg(asin(clampf(cam.global_basis.x.normalized().dot(Vector3.UP),-1.0,1.0)))),"active":is_skate(owner) and cam_rig(owner).active,"director":camera_snapshot(owner),"tire_clearance_m":p.y-surface(p)-radius,"ground_normal_y":float(game.world.call("normal_at",p.x,p.z).y),"visibility_override":bool(owner.get("visibility_guard_active")) if owner is EverestScaleDirector else false}
	var space:=cam.get_world_3d().direct_space_state
	sphere.radius=.22
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=7;q.collide_with_bodies=true;q.collide_with_areas=false
	var near_clearance:=INF
	for x:float in [.0,.5,1.0]:
		for y:float in [.0,.5,1.0]:
			var near_point:=cam.project_position(Vector2(size.x*x,size.y*y),cam.near+.015)
			near_clearance=minf(near_clearance,near_point.y-surface(near_point))
	var ground_hits:=0
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+cam.project_ray_normal(point)*80.0,1)
			ray.hit_back_faces=true
			var hit:=space.intersect_ray(ray)
			if not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38):ground_hits+=1
	var center:=cam.unproject_position(p)
	var min_uv:=Vector2(INF,INF);var max_uv:=Vector2(-INF,-INF)
	var whole:=true
	for offset:Vector3 in [Vector3.ZERO,Vector3.UP*radius,Vector3.DOWN*radius,Vector3.LEFT*radius,Vector3.RIGHT*radius,Vector3.FORWARD*radius,Vector3.BACK*radius]:
		var probe_point:=p+offset
		var point:=cam.unproject_position(probe_point)
		whole=whole and not cam.is_position_behind(probe_point) and cam.is_position_in_frustum(probe_point)
		min_uv=min_uv.min(point/size);max_uv=max_uv.max(point/size)
	var origin:=p
	origin.y=maxf(origin.y,surface(origin)+.22)
	var los:=PhysicsRayQueryParameters3D.create(origin,eye,1);los.hit_back_faces=true

	# Independent actual collision-cylinder silhouette, including real body
	# spin/wobble/orientation. The enclosing-sphere cardinal-point gate is
	# retained; this additional 64-boundary-point diagnostic is not a waiver.
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:
			cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=vec(cylinder_shape.global_basis.y.normalized())
		row["physical_cylinder_axis_to_eye_absdot"]=absf(cylinder_shape.global_basis.y.normalized().dot((eye-p).normalized()))
		var cmin:=Vector2(INF,INF);var cmax:=Vector2(-INF,-INF)
		cylinder_whole=true
		for side:float in [-.5,.5]:
			for i in 32:
				var theta:=TAU*float(i)/32.
				var local:=Vector3(cylinder.radius*cos(theta),cylinder.height*side,cylinder.radius*sin(theta))
				var actual_point:=cylinder_shape.global_transform*local
				var screen_point:=cam.unproject_position(actual_point)
				cmin=cmin.min(screen_point/size);cmax=cmax.max(screen_point/size)
				cylinder_whole=cylinder_whole and cam.is_position_in_frustum(actual_point) and not cam.is_position_behind(actual_point)
		cylinder_height=cmax.y-cmin.y
		row["physical_cylinder_bbox_uv"]=[cmin.x,cmin.y,cmax.x,cmax.y]
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["actual_eye_m"]=eye.y-surface(eye)
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["bbox_height_fraction"]=max_uv.y-min_uv.y
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_view_size"]=[size.x,size.y]
	row["camera_tire_offset"]=vec(eye-p)
	row["canonical_camera"]=vec(owner.global_position)
	row["canonical_basis"]=[vec(owner.global_basis.x),vec(owner.global_basis.y),vec(owner.global_basis.z)]
	row["actual_render_basis"]=[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)]
	row["actual_proxy_current"]=cam==game.fixed_camera_presentation.proxy and cam.current
	row["actual_owner_current"]=owner.current
	row["actual_pose_epoch"]=game.fixed_camera_presentation.pose_epoch
	return row


func next_render()->void:
	await process_frame
	await RenderingServer.frame_post_draw

# Actual immutable physical and separate visual receipts. No new bodies or
# target placements in the audit. Capture only selected real viewport renders.
var actual_physics_rows:Array[Dictionary]=[]
var observing:=false
var physics_origin:=0
func tf(t:Transform3D)->Array:return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func physics_sample()->void:
	if not observing or not is_instance_valid(game) or not is_instance_valid(game.tire):return
	var t:RigidBody3D=game.tire
	actual_physics_rows.append({"relative_tick":Engine.get_physics_frames()-physics_origin,"tire_transform":tf(t.global_transform),"velocity":vec(t.linear_velocity),"angular":vec(t.angular_velocity),"sleeping":t.sleeping,"state":game.state,"score":game.stage_score,"hits":hit_ledger().duplicate(true),"time":game.time,"time_scale":Engine.time_scale,"active_step":game.fixed_space_cinematic_gate.active_step,"skips":game.fixed_space_cinematic_gate.skipped_steps})
func body_physical(b:RigidBody3D)->Dictionary:
	var shapes:Array=[]
	for n in b.get_children():
		if n is CollisionShape3D:
			var c:=n as CollisionShape3D;var shape:=c.shape as BoxShape3D
			shapes.append({"actual_box":shape!=null,"size":vec(shape.size) if shape!=null else [],"transform":tf(c.transform),"disabled":c.disabled})
	var mat:=b.physics_material_override
	return {"mass":b.mass,"inertia":vec(b.inertia),"collision_layer":b.collision_layer,"collision_mask":b.collision_mask,"shape_server_count":PhysicsServer3D.body_get_shape_count(b.get_rid()),"actual_shapes":shapes,"friction":mat.friction if mat!=null else -1.,"bounce":mat.bounce if mat!=null else -1.,"linear_damp":b.linear_damp,"angular_damp":b.angular_damp,"actual_transform":tf(b.global_transform)}
func body_visual(b:RigidBody3D)->Dictionary:
	var rows:Array=[];var mesh_count:=0;var new_count:=0
	var union:=AABB();var first:=true
	for n in b.get_children():
		if not n is MeshInstance3D:continue
		var m:=n as MeshInstance3D
		if m.mesh==null:continue
		mesh_count+=1
		var material:=m.material_override
		var is_new:bool=material is ShaderMaterial and material.shader==IrishStarterCartonArt.SHADER
		if is_new:new_count+=1
		var aabb:=m.transform*m.mesh.get_aabb()
		union=aabb if first else union.merge(aabb);first=false
		var tris:=0;var vertices:=0;var outside_faces:=0;var edge_faces:=0;var inside_faces:=0
		for surface_index in m.mesh.get_surface_count():
			var a:Array=m.mesh.surface_get_arrays(surface_index)
			var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX];vertices+=points.size()
			if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty():tris+=a[Mesh.ARRAY_INDEX].size()/3
			else:tris+=points.size()/3
			if is_new:
				var cols:PackedColorArray=a[Mesh.ARRAY_COLOR]
				for i in range(0,cols.size(),3):
					if cols[i].g>.5:edge_faces+=1
					elif cols[i].r>.5:outside_faces+=1
					else:inside_faces+=1
		var visual_row:Dictionary={"mesh_type":m.mesh.get_class(),"triangles":tris,"vertices":vertices,"mesh_bounds":[vec(m.mesh.get_aabb().position),vec(m.mesh.get_aabb().size)],"visual_transform":tf(m.transform),"actual_new_cardboard_art":is_new,"outside_faces":outside_faces,"inside_faces":inside_faces,"edge_faces":edge_faces}
		if material is ShaderMaterial:
			visual_row["shader"]=material.shader.resource_path
			if is_new:
				visual_row["variant"]=material.get_shader_parameter("variant");visual_row["tape"]=material.get_shader_parameter("tape")
				visual_row["actual_photo_pbr"]=material.get_shader_parameter("paper_color")==IrishStarterCartonArt.COLOR_MAP and material.get_shader_parameter("paper_normal")==IrishStarterCartonArt.NORMAL_MAP and material.get_shader_parameter("paper_roughness")==IrishStarterCartonArt.ROUGH_MAP and material.get_shader_parameter("produce_ink")==IrishStarterCartonArt.INK_MAP
		elif material is StandardMaterial3D:
			visual_row["color"]=material.albedo_color.to_html();visual_row["roughness"]=material.roughness
		rows.append(visual_row)
	return {"mesh_count":mesh_count,"actual_new_count":new_count,"rows":rows,"actual_bounds":[vec(union.position),vec(union.size)]}
func ready_cartons(expected:bool)->Dictionary:
	var physical:Dictionary={};var visual:Dictionary={};var eligible:=0;var approved:=0;var fit:=true
	for n in game.world.targets.get_children():
		if not n is DescentTarget or not is_instance_valid(n.light_body):continue
		var b:CareerLightCarton=n.light_body;var id:String=n.target_id
		var row:=body_physical(b);row["physical_recipe"]=b.physical_recipe;row["physical_dimensions"]=vec(b.physical_dimensions);physical[id]=row
		var art:=body_visual(b);visual[id]=art
		var should:bool=(id.begins_with("B0-STARTER-") or id.begins_with("B0-SITE-"))
		if should:eligible+=1
		var on:bool=art.actual_new_count==7
		if on:approved+=1
		fit=fit and row.shape_server_count==1 and row.actual_shapes.size()==1 and row.actual_shapes[0].actual_box and row.actual_shapes[0].size==vec(b.physical_dimensions) and art.mesh_count==7 and on==(expected and should)
		if on:
			for m in art.rows:fit=fit and m.actual_photo_pbr and m.triangles==72 and m.vertices==216 and m.edge_faces==36 and (m.outside_faces==0 if m.tape else m.outside_faces==18)
		var bounds:Array=art.actual_bounds
		var lo:=Vector3(bounds[0][0],bounds[0][1],bounds[0][2]);var hi:=lo+Vector3(bounds[1][0],bounds[1][1],bounds[1][2])
		var half:=b.physical_dimensions*.5
		fit=fit and lo.x>=-half.x-.00001 and lo.y>=-half.y-.00001 and lo.z>=-half.z-.00001 and hi.x<=half.x+.00001 and hi.y<=half.y+.00101 and hi.z<=half.z+.00001
	return {"physical":physical,"visual":visual,"actual_eligible":eligible,"actual_approved":approved,"actual_fit":fit}
func first_fragments(expected:bool)->Dictionary:
	var physical:Dictionary={};var visual:Dictionary={};var fit:=true
	for n in game.world.debris.get_children():
		if not n is RigidBody3D or not str(n.name).begins_with("Fragment_"):continue
		var b:=n as RigidBody3D;var row:=body_physical(b);var art:=body_visual(b)
		physical[str(b.name)]=row;visual[str(b.name)]=art
		fit=fit and row.shape_server_count==1 and row.actual_shapes.size()==1 and row.actual_shapes[0].actual_box and art.mesh_count==1 and art.actual_new_count==(1 if expected else 0)
		if expected:fit=fit and art.rows[0].triangles==72 and art.rows[0].outside_faces==18 and art.rows[0].inside_faces==18 and art.rows[0].edge_faces==36 and art.rows[0].actual_photo_pbr
		var bounds:Array=art.actual_bounds;var size:Array=row.actual_shapes[0].size
		fit=fit and bounds[1][0]<=size[0]+.001001 and bounds[1][1]<=size[1]+.001001 and bounds[1][2]<=size[2]+.001001
	return {"physical":physical,"visual":visual,"actual_fit":fit,"actual_count":physical.size()}
func visible_fragments()->Array[Dictionary]:
	var cam:=root.get_camera_3d();var size:=cam.get_viewport().get_visible_rect().size
	var rows:Array[Dictionary]=[]
	for n in game.world.debris.get_children():
		if not n is RigidBody3D or not str(n.name).begins_with("Fragment_"):continue
		for child in n.get_children():
			if not child is MeshInstance3D:continue
			var mesh:=child as MeshInstance3D
			if mesh.mesh==null:continue
			var box:=mesh.mesh.get_aabb();var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF);var visible:=false;var pts:=0
			for i in 8:
				var p:Vector3=mesh.global_transform*box.get_endpoint(i)
				if cam.is_position_behind(p):continue
				var uv:=cam.unproject_position(p)/size;lo=lo.min(uv);hi=hi.max(uv);pts+=1
				visible=visible or cam.is_position_in_frustum(p)
			if pts>0:rows.append({"name":str(n.name),"actual_bbox_uv":[lo.x,lo.y,hi.x,hi.y],"actual_any_in_frustum":visible,"actual_projected_points":pts})
	return rows
func run()->void:
	var out:=arg("--capture-dir=");var source:=arg("--source-sha=");var variant:=arg("--carton-art-arm=")
	var expected:bool=variant=="positive"
	check(out!="" and source.length()==40 and variant in ["stock","positive","negative"],"immutable predeclared source and carton art arm")
	check(OS.get_environment("IRISH_CARTON_ART_NATIVE")=="1" and "irish-carton-art-qa" in OS.get_environment("XDG_DATA_HOME"),"fresh disposable profile")
	check(ExperimentalFeatures.runtime_requested(&"irish_starter_carton_art_review")==expected and ExperimentalFeatures.cli_decision(&"irish_starter_carton_art_review")==(null if variant=="stock" else expected),"actual new feature choice, explicit OFF wins")
	check(not ExperimentalFeatures.runtime_requested(&"real_carton_material"),"original stock pale material is isolated; existing separate real carton flag OFF")
	check(not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review") and ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and SkateCameraRig.ready_enabled() and ExperimentalFeatures.runtime_requested(&"first_career_close_pair_review"),"same actual fixed-space and camera source as example frame")
	check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ viewport")
	check(digest()=="absent" and not FileAccess.file_exists("user://descent_career_v2.cfg.previous") and not FileAccess.file_exists("user://descent_scores.cfg"),"fresh profile")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	for i in 8:await physics_frame
	check(is_instance_valid(game.world) and is_instance_valid(game.tire) and game.next_gen_career and game.biome==0 and game.state=="READY","actual ordinary Ireland career")
	check(game.career.mode==0 and game.career.selected_id==CHILD and game.career.progress.available_tires()==[CHILD] and not game.career.progress.developer_sandbox,"clean child with no sandbox")
	check(game.career_hits.hits.is_empty() and game.stage_score==0 and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"real untouched legal first shot power and aim")
	check(bool(game.call("_fixed_space_cinematic_gate_enabled")) and bool(game.call("_fixed_camera_presentation_enabled")) and game.camera.skate.ready_primed,"actual same fixed camera owner and READY rig")
	var ready_props:=ready_cartons(expected)
	check(ready_props.actual_fit and ready_props.actual_eligible>0 and ready_props.actual_approved==(ready_props.actual_eligible if expected else 0),"actual all READY carton shapes/meshes and exact physical envelope")
	if failures>0:quit(2);return
	var ready_start:Vector3=game.tire.global_position
	for i in 120:await physics_frame
	check(game.tire.freeze and game.tire.global_position==ready_start and game.stage_score==0,"actual READY frozen body")
	await next_render()
	var ready:=root.get_texture().get_image();check(ready.get_width()==WIDTH and ready.get_height()==HEIGHT,"actual viewport dimensions")
	if failures>0:quit(2);return
	var captures:Dictionary={"ready":ready}
	var capture_projections:Dictionary={}
	var receipt:=actual_sample(0)
	var event:=InputEventKey.new();event.pressed=true;event.keycode=KEY_SPACE;event.echo=false
	game.call("_unhandled_input",event)
	check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.12,"actual legal release via Space, no velocity injection")
	if failures>0:quit(2);return
	var start_tick:=Engine.get_physics_frames()
	physics_origin=start_tick;observing=true;physics_frame.connect(physics_sample);physics_sample()
	var rows:Array[Dictionary]=[];var first_fragment_receipt:Dictionary={};var first_impact_frames:=0;var impact_seen:=false;var after_impact_skate:=false;var first_skate:=false
	var last_process:=-1;var unique_process:=true
	for i in COUNT:
		await next_render()
		var process_id:=Engine.get_process_frames();unique_process=unique_process and process_id>last_process;last_process=process_id
		var frame:=actual_sample(Engine.get_physics_frames()-start_tick);frame["frame_index"]=i
		var impact:ImpactCinematic=game.impact_cinematic
		frame["actual_impact"]=impact.snapshot(root.get_camera_3d(),game.tire.global_position) if impact.active else {"active":false}
		rows.append(frame)
		if frame.active and not impact_seen:first_skate=true
		if impact.active and impact.first_career_contact:
			impact_seen=true;first_impact_frames+=1
			if first_fragment_receipt.is_empty() and game.last_career_prop_impact.has("carton_physical_recipe"):
				first_fragment_receipt=first_fragments(expected)
		elif frame.active and impact_seen:after_impact_skate=true
		if i in [0,20,33,45,65,90]:
			var img:=root.get_texture().get_image()
			if img.get_width()==WIDTH and img.get_height()==HEIGHT:
				captures["frame-%03d"%i]=img
				capture_projections["frame-%03d"%i]=visible_fragments()
	observing=false
	physics_frame.disconnect(physics_sample)
	check(rows.size()==COUNT and unique_process and captures.size()==7,"actual distinct completed render frames with same designated screenshot indices")
	check(first_skate and impact_seen and after_impact_skate and first_impact_frames>=45 and first_impact_frames<=54,"actual genuine first impact/return sequence")
	check(not first_fragment_receipt.is_empty() and first_fragment_receipt.actual_fit and first_fragment_receipt.actual_count==6,"actual original six released physical fragment shapes and new visual fit")
	check(actual_physics_rows.size()>350 and shot_count()==1 and digest()=="absent" and Engine.time_scale==1.0,"actual real route physics and score, fresh save unchanged")
	var summary:Dictionary={"source":source,"arm":variant,"actual_feature":expected,"actual_ready_physical":ready_props.physical,"actual_ready_visual":ready_props.visual,"actual_ready_count":ready_props.actual_eligible,"actual_ready_approved":ready_props.actual_approved,"actual_first_fragment_receipt":first_fragment_receipt,"actual_physics_rows":actual_physics_rows,"actual_frames":rows,"actual_ready_camera":receipt,"score":game.stage_score,"hit_ledger":hit_ledger(),"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"actual_screenshot_keys":captures.keys(),"actual_capture_fragment_projections":capture_projections,"editorial_accepted":false}
	game.set_process(false);game.set_physics_process(false);game.process_mode=Node.PROCESS_MODE_DISABLED
	if game.fixed_camera_presentation!=null:game.fixed_camera_presentation.close(game.camera)
	game.trace.close()
	for key in captures:
		var img:Image=captures[key];img.save_png(out.path_join(key+".png"))
	var f:=FileAccess.open(out.path_join("carton-art-capture.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(summary));f.close()
	print("IRISH_STARTER_CARTON_ACTUAL_NATIVE_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
