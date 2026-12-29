extends SceneTree
## INACTIVE two-arm native photographed leaf 720p diagnostic derived from exact prior native gameplay fixture. No score,
## physical launch, scene, camera-ROI or tire injection. Headless allocations
## and actual native matched framebuffer require explicit runner source review.
var g:Node3D
var eco:RegionalGroundEcology
var source:IrishMappedTerrain
var candidate:=false
var checks:=0
var fails:=0
var physical:=0
var contacts:=0
var airborne:=0
var unexpected_stamps:=0
var prev_positive:=false
var prev_stamps:=0
var previous_roots:Dictionary={}
var previous_center:=Vector2.INF
var common_added:=0
var common_removed:=0
var source_revision:=""
var leaf_review_arm:=""
var capture_dir:=""
var native_captured:=false
var recent_solver:Dictionary={}
var recent_contact:Array[Dictionary]=[]
const REJECTED_EYE:=Vector2(-13.5512018203735,-2.35204696655273)
const REJECTED_HIT:=Vector2(-11.8441524505615,-1.27356135845184)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:fails+=1
func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func roots_at(center:Vector2,radius:float)->Dictionary:
	var roots:Dictionary={};var counts:Array[int]=[0,0,0];var support:=0.;var packets:=0;var mesh_nodes:=0;var cell_instances:=0;var allocated_instances:=0;var mesh_count_equal:=true;var blade_shaders:Dictionary={};var centroid_class:Dictionary={}
	for layer in 3:
		for k in eco.stable_layers[layer]:
			if eco._stable_cell_center(k,layer).distance_to(center)>radius+eco._stable_size(layer)*.707107:continue
			var part:Dictionary=eco.stable_layers[layer][k];packets+=1
			var nn:=0
			for node:MultiMeshInstance3D in part.nodes:
				var mm:MultiMesh=node.multimesh;mesh_nodes+=1;nn+=mm.instance_count
				var mat:=mm.mesh.surface_get_material(0)
				if mat is ShaderMaterial:blade_shaders[mat.shader.resource_path]=int(blade_shaders.get(mat.shader.resource_path,0))+mm.instance_count
			allocated_instances+=nn;cell_instances+=part.records.size();mesh_count_equal=mesh_count_equal and nn==part.records.size()
			for d in part.records:
				if Vector2(d.p).distance_to(center)>radius:continue
				if candidate and int(d.role)<10:continue
				var p:Vector3=d.pose.origin;var id:="%d:%d:%d:%d:%d"%[layer,int(d.role),roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.)]
				roots[id]=d.p;counts[layer]+=1;centroid_class[source.class_at(d.p)]=int(centroid_class.get(source.class_at(d.p),0))+1
				if candidate:support=maxf(support,absf(p.y+.008-g.world.surface_fx_height(p.x,p.z)))
	var ids:=roots.keys();ids.sort()
	return {"roots":roots,"count":roots.size(),"layer_counts":counts,"hash":sha(JSON.stringify(ids).to_utf8_buffer()),"support_error":support,"intersecting_packets":packets,"mesh_nodes":mesh_nodes,"intersecting_cell_allocated_instances":allocated_instances,"intersecting_cell_cpu_records":cell_instances,"all_allocated_counts_match":mesh_count_equal,"allocated_shader_counts":blade_shaders,"class_counts":centroid_class}
func measure(label:String,center:Vector2,radius:float,moving:=false)->void:
	var row:=roots_at(center,radius);var roots:Dictionary=row.roots;row.erase("roots")
	if moving and previous_center.is_finite():
		for id in roots:
			if Vector2(roots[id]).distance_to(previous_center)<radius-1.5 and not previous_roots.has(id):common_added+=1
		for id in previous_roots:
			if Vector2(previous_roots[id]).distance_to(center)<radius-1.5 and not roots.has(id):common_removed+=1
	if moving:previous_center=center;previous_roots=roots
	row["center"]=[center.x,center.y];row["radius"]=radius;row["tick"]=g.tick;row["common_added"]=common_added;row["common_removed"]=common_removed;row["ecology"]=eco.snapshot()
	print("CURRENT RESIDENCY ",label," ",JSON.stringify(row))
	check(row.all_allocated_counts_match and row.count>0,"actual committed MultiMesh allocated counts equal CPU packets at "+label)
	if candidate:
		check(row.support_error<.002 and row.count>1000 and row.ecology.blocked_near==0,"actual named source root coverage, support and no denied near cells at "+label)
func record()->void:
	var mrows:Array=[];var pos:Vector3=g.tire.global_position;var positive:=false
	for m in g.tire.surface_manifolds:
		if not is_instance_valid(m.collider) or m.collider!=g.world.surface or float(m.impulse)<=.00001:continue
		var p:Vector3=m.point;var cls:=source.class_at(Vector2(p.x,p.z));mrows.append({"class":cls,"point":LabTrace.vec(p),"impulse":float(m.impulse),"dt":float(m.dt),"slip":float(m.slip),"velocity":LabTrace.vec(m.velocity)})
		if cls in [1,2,3,4]:positive=true;contacts+=1
	if not positive and pos.y-g.world.surface_fx_height(pos.x,pos.z)-float(g.effective_spec().radius)>.025:airborne+=1
	if candidate:
		var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
		if atlas.stats.stamps>prev_stamps and not positive and not prev_positive:unexpected_stamps+=1
		prev_stamps=atlas.stats.stamps;prev_positive=positive
	remember_actual_contact(mrows)
	print("CURRENT PHYSICAL ", JSON.stringify({"game_tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"position":LabTrace.vec(pos),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"distance":g.distance,"time":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"legacy_count":g.world.trail.run_count,"state":g.state,"manifolds":mrows}));physical+=1
func run()->void:
	candidate=OS.get_cmdline_user_args().has("--expect-open-current")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--review-revision="):source_revision=a.trim_prefix("--review-revision=")
		if a.begins_with("--capture-dir="):capture_dir=a.trim_prefix("--capture-dir=")
		if a.begins_with("--leaf-review-arm="):leaf_review_arm=a.trim_prefix("--leaf-review-arm=")
	if not candidate or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or source_revision.length()!=40 or capture_dir.is_empty() or leaf_review_arm not in ["stock","pasture","tillers","tillers-floor","floor-only","negative"]:check(false,"actual native Forward+ and exact reviewed capture source required");quit(2);return
	if DirAccess.make_dir_recursive_absolute(capture_dir)!=OK:check(false,"native raw output directory");quit(2);return
	# Avoid rendering the dense full world during scene construction and legal READY/launch. Enable only for genuine paused native capture.
	RenderingServer.render_loop_enabled=false
	print("NATIVE SETUP RENDER_DISABLED ",Time.get_ticks_msec())
	var begin:=Time.get_ticks_msec();g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(8);g.career.read_only=true
	print("CURRENT READY STARTUP_MS ",Time.get_ticks_msec()-begin)
	source=g.world.regional_profile as IrishMappedTerrain
	if source==null or not source.loaded:check(false,"actual named source loaded");quit(2);return
	eco=g.world.regional_upland_landscape.ground_ecology
	if not is_instance_valid(eco):check(false,"actual regional ecology loaded");quit(3);return
	check(eco.stable_stream and eco.open_grass_enabled==candidate,"real formal Stable runtime and expected OpenGrass gate")
	check(g.career.selected_id=="child_bike" and is_equal_approx(g.tire.mass,.36) and g.state=="READY" and g.stage_score==0 and g.career_hits.hits.is_empty(),"actual ordinary legal child READY, no score or unlock injection")
	check(absf(g.aim-IrishMappedTerrain.LAUNCH_AIM)<.001 and g.aim_slider.max_value==360,"actual named source default compass heading")
	var expected_ground_shader:="res://shaders/irish_mapped_landcover_sward_floor.gdshader" if arm_floor() else "res://shaders/irish_mapped_landcover.gdshader"
	check(g.world.regional_upland_landscape is IrishMappedHabitat and g.world.regional_landcover_art is IrishMappedLandcoverArt and g.world.ground_material.shader.resource_path==expected_ground_shader,"actual original source terrain and separately expected floor material")
	if candidate:
		var snap:Dictionary=eco.open_grass.snapshot();check(snap.mapped_population_active and snap.corner_cache_active and not snap.ground_contact_active,"actual mapped budget/cache active; separate ground optics OFF")
		var appearance:=native_leaf_appearance()
		check(appearance.valid and appearance.arm==leaf_review_arm,"actual separate baseline/photo-form material, exact source and native generated geometry")
		if not appearance.valid:quit(3);return
	g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value;await ticks(8)
	var ready:=eco.snapshot();print("CURRENT READY SNAPSHOT ",JSON.stringify(ready))
	measure("ready_rejected_eye",REJECTED_EYE,8.0);measure("ready_rejected_hit",REJECTED_HIT,4.0);measure("ready_actual_eye",Vector2(g.camera.global_position.x,g.camera.global_position.z),8.0,true)
	g.launch();await ticks(2);check(g.state=="RUNNING","actual legal ordinary child launch")
	for i in 43:
		var target:=i+2
		while g.tick<target:await physics_frame
		if g.tick!=target:check(false,"missed exact active solver tick");quit(4);return
		record()
		if g.tick==44:
			native_captured=await native_matched_capture()
			check(native_captured,"actual 720p fixed contact native ON/OFF/restored sequence")
			if not native_captured:quit(5);return
		if i==35:measure("moving_"+str(i),Vector2(g.camera.global_position.x,g.camera.global_position.z),8.0,true)

	var final:=eco.snapshot();check(physical==43 and contacts>0,"complete exact 43-row native early prefix and genuine contact")
	check(native_captured,"actual native diagnostic capture completed")
	var cap:=eco._stable_global_limit();check(final.peak_total_instances<=cap.x and final.peak_total_triangles<=cap.y,"actual current cap preserved")
	if candidate:
		var atlas:OpenGrassTreadAtlas=eco.open_grass.trails
		check(atlas.stats.contacts>0 and atlas.stats.stamps>0 and atlas.stats.airborne_writes==0 and unexpected_stamps==0 and atlas.stats.page_denials==0,"actual real solver compression stats, no airborne/unsupported writes")
		check(common_added==0 and common_removed==0,"actual moving shared visible root cohorts do not appear/disappear")
		check(final.near_stream_added==ready.near_stream_added and final.near_stream_removed==ready.near_stream_removed,"actual after-READY no committed near additions/removals")
		print("CURRENT ATLAS ",JSON.stringify({"stats":atlas.snapshot(),"rgba_sha":sha(atlas.image.get_data()),"page_index_sha":sha(atlas.page_index.get_data())}))
	print("CURRENT EARLY NATIVE RESULT ",JSON.stringify({"candidate":candidate,"checks":checks,"fails":fails,"physical_rows":physical,"contacts":contacts,"airborne_observations":airborne,"unexpected_stamps":unexpected_stamps,"common_added":common_added,"common_removed":common_removed,"ready":ready,"final":final,"elapsed_ms":Time.get_ticks_msec()-begin,"scope":"actual native early tick44 720p diagnostic and exact 43-row prefix; full 120 headless proof separate; human visual review pending"}))
	g.queue_free();await process_frame;await process_frame;quit(1 if fails else 0)

# An actual stamp must match a genuine solver manifold aggregate already
# witnessed in this legal run. No fabricated or forced high-slip contact.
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
func physical_state()->Dictionary:
	return {"game_tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"tire_transform":str(g.tire.global_transform),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"time":g.time,"legacy_count":g.world.trail.run_count}
func renderer_counters()->Dictionary:
	return {"objects":int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),"primitives":int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),"draw_calls":int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),"video_memory_bytes":int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))}
func active_gpu_root_samples(center:Vector2)->Dictionary:
	var count:=0;var bad:=0;var parts:=0;var max_delta:=0.;var close_mesh_hashes:Dictionary={};var actual_allocated:=0;var expected_allocated:=0
	for k in eco.stable_layers[2]:
		if eco._stable_cell_center(k,2).distance_to(center)>4.0:continue
		var part:Dictionary=eco.stable_layers[2][k];var plan:Dictionary=eco._stable_plan(k,2)
		expected_allocated+=int(part.count);var seen:Dictionary={}
		for node:MultiMeshInstance3D in part.nodes:
			var mm:MultiMesh=node.multimesh;var mat:=mm.mesh.surface_get_material(0)
			if not mat is ShaderMaterial or mat.shader.resource_path!=expected_close_shader():continue
			var role:=int(str(node.name).get_slice("_",4));var expected:Array=plan.groups.get(role,[])
			if seen.has(role) or role not in [12,13] or expected.is_empty():bad+=1;continue
			seen[role]=true;parts+=1;actual_allocated+=mm.instance_count
			close_mesh_hashes[sha(var_to_bytes(mm.mesh.surface_get_arrays(0)))]=true
			if mm.instance_count!=expected.size():bad+=1;continue
			for i in [0,mm.instance_count/3,mm.instance_count/2,mm.instance_count-1]:
				if i<0 or i>=mm.instance_count:bad+=1;continue
				var q:Vector3=node.global_transform*mm.get_instance_transform(int(i)).origin
				var p:Vector3=expected[int(i)].pose.origin;var d:=q.distance_to(p);max_delta=maxf(max_delta,d);count+=1
				if d>.00005:bad+=1
		if seen.size()!=plan.groups.size():bad+=1
	var hashes:=close_mesh_hashes.keys();hashes.sort()
	return {"parts":parts,"samples":count,"mismatches":bad,"max_delta_m":max_delta,"actual_close_mesh_hashes":hashes,"actual_group_allocations":actual_allocated,"expected_group_allocations":expected_allocated}
func raw_native_frame(label:String,meta:Dictionary)->bool:
	var start:=Time.get_ticks_msec()
	# Two actual warm-up/draw frames per visual state; never save an image
	# before a genuine renderer frame_post_draw; no synthetic image.
	for i in 2:
		var draw_start:=Time.get_ticks_msec();await process_frame;await RenderingServer.frame_post_draw
		print("NATIVE DRAW ",label," ",i," ",Time.get_ticks_msec()-draw_start," ms ",JSON.stringify(renderer_counters()))
	var counters:=renderer_counters()
	if counters.objects<=0 or counters.primitives<=0 or counters.draw_calls<=0:return false
	var read_start:=Time.get_ticks_msec();var frame:=root.get_texture().get_image()
	if frame==null or frame.is_empty() or frame.get_size()!=Vector2i(1280,720):return false
	var path:=capture_dir.path_join(label+".png")
	if frame.save_png(path)!=OK:return false
	meta["png_sha256"]=sha(FileAccess.get_file_as_bytes(path));meta["image_size"]=[frame.get_width(),frame.get_height()];meta["renderer_counters"]=counters;meta["elapsed_ms"]=Time.get_ticks_msec()-start;meta["read_save_ms"]=Time.get_ticks_msec()-read_start
	var f:=FileAccess.open(capture_dir.path_join(label+".json"),FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify(meta));f.close();print("NATIVE RAW ",label," ",JSON.stringify(meta));return true
func arm_stock()->bool:return leaf_review_arm in ["stock","floor-only"]
func arm_tillers()->bool:return leaf_review_arm in ["tillers","tillers-floor"]
func arm_floor()->bool:return leaf_review_arm in ["floor-only","tillers-floor"]
func expected_close_shader()->String:
	if arm_stock():return "res://shaders/regional_open_grass.gdshader"
	return "res://shaders/regional_open_grass_sward_tillers.gdshader" if arm_tillers() else "res://shaders/regional_open_grass_pasture.gdshader"
func native_leaf_appearance()->Dictionary:
	var mat:ShaderMaterial=eco.open_grass.material;var stock:=arm_stock();var positive:=not stock;var tiller:=arm_tillers();var floor:=arm_floor()
	var has_leaf:bool=not stock and mat.get_shader_parameter("leaf_albedo_enabled")==true;var has_form:bool=not stock and mat.get_shader_parameter("natural_form_enabled")==true
	var close_mat:ShaderMaterial=eco.models[12].near.surface_get_material(0) as ShaderMaterial
	if not is_instance_valid(close_mat):return {"valid":false,"arm":leaf_review_arm}
	var actual_path:String=close_mat.shader.resource_path
	var expected_core:="res://shaders/regional_open_grass.gdshader" if stock else "res://shaders/regional_open_grass_leaf_form.gdshader"
	var valid:bool=has_leaf==positive and has_form==positive and mat.shader.resource_path==expected_core and actual_path==expected_close_shader() and eco.open_grass.pasture_active==positive and eco.open_grass.tillers_active==tiller
	valid=valid and ResourceLoader.has_cached("res://shaders/regional_open_grass_pasture.gdshader")==positive and ResourceLoader.has_cached("res://shaders/regional_open_grass_sward_tillers.gdshader")==tiller
	var floor_mat:ShaderMaterial=g.world.ground_material
	var floor_path:="res://shaders/irish_mapped_landcover_sward_floor.gdshader" if floor else "res://shaders/irish_mapped_landcover.gdshader"
	valid=valid and is_instance_valid(floor_mat) and floor_mat.shader.resource_path==floor_path
	var floor_tex_source:Dictionary={}
	if is_instance_valid(floor_mat):
		for name in ["color_1","normal_1","orm_1"]:
			var tex:Texture2D=floor_mat.get_shader_parameter(name)
			if is_instance_valid(tex):floor_tex_source[name]=tex.resource_path
	valid=valid and floor_tex_source=={"color_1":"res://assets/terrain/leafy_grass_albedo.jpg","normal_1":"res://assets/terrain/leafy_grass_normal.jpg","orm_1":"res://assets/irish_surface/leafy_grass_orm.jpg"}
	var texture_sha:="";var texture:Texture2D=null if stock else mat.get_shader_parameter("leaf_albedo_texture")
	if stock:valid=valid and not ResourceLoader.has_cached("res://shaders/regional_open_grass_leaf_form.gdshader")
	elif texture==null or texture.get_size()!=Vector2(32,256):valid=false
	else:
		var im:=texture.get_image()
		if im!=null and not im.is_empty():
			var base:=im.get_region(Rect2i(0,0,im.get_width(),im.get_height()));base.clear_mipmaps();base.convert(Image.FORMAT_RGB8);texture_sha=sha(base.get_data())
		valid=valid and texture_sha=="dcd7516a1855aa78880ff49835adff0d8b26a6d2dcce88877abdba0bb519e89e"
	var alpha_sha:="";var alpha_mips:=0;var palette_path:=""
	if positive:
		var alpha:Texture2D=close_mat.get_shader_parameter("pasture_alpha_source");var ground:Texture2D=close_mat.get_shader_parameter("pasture_ground_source")
		var expected_palette:="res://assets/terrain/leafy_grass_albedo.jpg" if tiller and floor else "res://assets/terrain/short_grass_albedo.jpg"
		if alpha==null or alpha.get_size()!=Vector2(64,256) or ground==null or ground.resource_path!=expected_palette:valid=false
		else:
			palette_path=ground.resource_path
			var ai:=alpha.get_image()
			if ai!=null and not ai.is_empty():
				alpha_mips=ai.get_mipmap_count()
				var base_alpha:=ai.get_region(Rect2i(0,0,ai.get_width(),ai.get_height()));base_alpha.clear_mipmaps();base_alpha.convert(Image.FORMAT_L8);alpha_sha=sha(base_alpha.get_data())
			valid=valid and alpha_mips==8 and alpha_sha=="5ee298e36ccf43cea91ccc15a7d3d370b6d0bb46807a0c5f24da0189a2d4afa4"
		valid=valid and close_mat.get_shader_parameter("tread_atlas")==mat.get_shader_parameter("tread_atlas") and close_mat.get_shader_parameter("page_index")==mat.get_shader_parameter("page_index")
	var models:Array=[]
	for i in (4 if tiller else 3):
		var mesh:Mesh=eco.models[10+i].near;var arr:=mesh.surface_get_arrays(0);var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV]
		var expected_tri:int=8 if tiller and i==3 else (6 if tiller and i==2 else (7 if positive and i==2 else [3,5,5][i]))
		valid=valid and mesh.get_faces().size()/3==expected_tri and eco.models[10+i].far==mesh
		if i<2:valid=valid and mesh.surface_get_material(0)==mat
		var leaf_ids:Array=[]
		if tiller and i>=2:
			var leaf_uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV2];var ids:Dictionary={}
			for x in leaf_uv:ids[x.x]=true
			leaf_ids=ids.keys();leaf_ids.sort();valid=valid and leaf_ids==[0.,1.] and mesh.surface_get_material(0)==close_mat
		models.append({"role":10+i,"triangles":mesh.get_faces().size()/3,"vertices":uv.size(),"leaf_ids":leaf_ids,"geometry_sha256":sha(var_to_bytes(arr))})
	return {"arm":leaf_review_arm,"valid":valid,"actual_core_shader_path":mat.shader.resource_path,"actual_close_shader_path":actual_path,"leaf_active":has_leaf,"form_active":has_form,"pasture_active":positive,"tillers_active":tiller,"floor_active":floor,"actual_floor_shader":floor_path,"actual_floor_source":floor_tex_source,"actual_palette_source":palette_path,"actual_texture_base_rgb_sha256":texture_sha,"actual_pasture_alpha_base_l8_sha256":alpha_sha,"actual_pasture_alpha_mips":alpha_mips,"models":models}
func set_pages(mat:ShaderMaterial,other:ShaderMaterial,pages:PackedVector4Array)->bool:
	mat.set_shader_parameter("tread_pages",pages)
	if is_instance_valid(other):other.set_shader_parameter("tread_pages",pages)
	return mat.get_shader_parameter("tread_pages")==pages and (not is_instance_valid(other) or other.get_shader_parameter("tread_pages")==pages)
func native_grass_coverage_triad(meta:Dictionary,mat:ShaderMaterial,other:ShaderMaterial,original:PackedVector4Array)->bool:
	# Actual grass-only transparent SubViewport, sharing the same live World3D
	# and source shaders/alpha. Diagnostic unoccluded silhouette occupancy
	# only, not a synthetic mask or exact visible-terrain occlusion claim.
	const GRASS_MASK:int=1<<19
	var nodes:Array[MultiMeshInstance3D]=[]
	for layer in eco.stable_layers:
		for part in layer.values():
			for node:MultiMeshInstance3D in part.nodes:
				if not is_instance_valid(node) or not is_instance_valid(node.multimesh):continue
				var m:=node.multimesh.mesh.surface_get_material(0) as ShaderMaterial
				if is_instance_valid(m) and m in [mat,other]:nodes.append(node)
	if nodes.is_empty():return false
	for node:VisualInstance3D in root.find_children("*","VisualInstance3D",true,false):
		if (node.layers&GRASS_MASK)!=0:return false
	var old_layers:Array[int]=[]
	for node in nodes:old_layers.append(node.layers);node.layers=GRASS_MASK
	var vp:=SubViewport.new();vp.size=Vector2i(1280,720);vp.transparent_bg=true;vp.world_3d=root.find_world_3d();vp.msaa_3d=root.msaa_3d;vp.use_taa=false;vp.scaling_3d_scale=root.scaling_3d_scale;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam:=Camera3D.new();vp.add_child(cam);cam.global_transform=g.camera.global_transform;cam.fov=g.camera.fov;cam.near=g.camera.near;cam.far=g.camera.far;cam.attributes=g.camera.attributes;cam.cull_mask=GRASS_MASK;cam.make_current()
	# Only the separate alpha-silhouette diagnostic disables TAA, as actual
	# tiny pinned renderer proof reproduced upstream opacity. Main root stays true.
	var main_taa:=root.use_taa;var alpha_env:Environment=g.world.env.duplicate() as Environment
	alpha_env.background_mode=Environment.BG_CLEAR_COLOR;alpha_env.background_color=Color(0,0,0,0);alpha_env.fog_enabled=false;alpha_env.volumetric_fog_enabled=false;cam.environment=alpha_env
	var disabled:=PackedVector4Array();disabled.resize(32);disabled.fill(Vector4.ZERO)
	var ok:bool=main_taa and not vp.use_taa and vp.find_world_3d()==root.find_world_3d() and root.get_camera_3d()==g.camera and vp.get_camera_3d()==cam and cam.global_transform==g.camera.global_transform and is_equal_approx(cam.fov,g.camera.fov) and is_equal_approx(cam.near,g.camera.near) and is_equal_approx(cam.far,g.camera.far)
	for label in ["on","off","restored"]:
		if not ok:break
		var pages:=disabled if label=="off" else original
		ok=set_pages(mat,other,pages)
		if not ok:break
		for i in 2:await process_frame;await RenderingServer.frame_post_draw
		var image:=vp.get_texture().get_image()
		if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720):ok=false;break
		image.convert(Image.FORMAT_RGBA8)
		var p:=capture_dir.path_join("grass-coverage-"+label+".png")
		if image.save_png(p)!=OK:ok=false;break
		var m:=meta.duplicate(true);m["coverage_scope"]="actual native grass-only shared-world unoccluded alpha silhouette";m["visual_state"]=label;m["shader_pages_sha"]=sha(pages.to_byte_array());m["png_sha256"]=sha(FileAccess.get_file_as_bytes(p));m["image_size"]=[1280,720];m["actual_grass_nodes"]=nodes.size();m["actual_inspection_taa"]=vp.use_taa;m["actual_root_taa_unchanged"]=root.use_taa==main_taa;m["actual_inspection_neutral_background"]=alpha_env.background_mode==Environment.BG_CLEAR_COLOR and not alpha_env.fog_enabled and not alpha_env.volumetric_fog_enabled;m["actual_inspection_camera"]=str(cam.global_transform);m["actual_inspection_fov"]=cam.fov;m["actual_inspection_near"]=cam.near;m["actual_inspection_far"]=cam.far;m["gameplay_camera_still_current"]=root.get_camera_3d()==g.camera;m["shared_world"]=vp.find_world_3d()==root.find_world_3d();m["renderer_counters"]={"objects":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),"primitives":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"draw_calls":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}
		var f:=FileAccess.open(capture_dir.path_join("grass-coverage-"+label+".json"),FileAccess.WRITE)
		if f==null:ok=false;break
		f.store_string(JSON.stringify(m));f.close()
	vp.render_target_update_mode=SubViewport.UPDATE_DISABLED;vp.queue_free()
	for i in nodes.size():nodes[i].layers=old_layers[i]
	ok=set_pages(mat,other,original) and ok
	for i in nodes.size():ok=ok and nodes[i].layers==old_layers[i]
	return ok and root.get_camera_3d()==g.camera and root.use_taa==main_taa
func native_matched_capture()->bool:
	var atlas:OpenGrassTreadAtlas=eco.open_grass.trails;var mat:ShaderMaterial=eco.open_grass.material;var other:ShaderMaterial=eco.open_grass.tiller_material if arm_tillers() else eco.open_grass.pasture_material;var choose:Dictionary={}
	for w in recent_contact:
		var p:=vec(w.atlas.point);var age:int=g.tire.fitting_contact_tick-int(w.solver.solver_tick)
		# Retain a true earlier pressure stamp at least one natural upload
		# interval old and close to the moving actual child. No upload forcing.
		if age<10 or age>24 or p.distance_to(g.tire.global_position)>1.30:continue
		var amount:float=atlas.amount_at(Vector2(p.x,p.z))
		if amount>.05 and (choose.is_empty() or amount>float(choose.amount)):choose={"witness":w,"amount":amount}
	if choose.is_empty():print("FAIL no actual recent matching uploaded-pressure contact candidate");return false
	if g.tick!=44 or int(choose.witness.solver.solver_tick)!=34 or not is_equal_approx(float(choose.amount),.584313750267029):print("FAIL actual early native source pressure witness differs from observed exact headless tick44");return false
	var w:Dictionary=choose.witness;var p:=vec(w.atlas.point);var normal:Vector3=g.world.normal_at(p.x,p.z)
	var dir:=Vector3(float(w.atlas.direction[0]),0.,float(w.atlas.direction[1])).slide(normal).normalized();if dir.length_squared()<.1:return false
	var side:=normal.cross(dir).normalized();var eye:=p-dir*.68+side*.48+normal*.32;eye.y=maxf(eye.y,g.world.surface_fx_height(eye.x,eye.z)+.30)
	var target:=p.lerp(g.tire.global_position,.34)+normal*.12
	var ray:=PhysicsRayQueryParameters3D.create(target,eye);ray.exclude=[g.tire.get_rid()]
	if not g.world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():print("FAIL real source diagnostic camera obstructed");return false
	var occupancy:=roots_at(Vector2(eye.x,eye.z),8.0);occupancy.erase("roots")
	if int(occupancy.count)!=24996 or occupancy.hash!="bddf18e1a44ac39fbe1bc95c80f741255fe536cfd35beb1200d485f56f648b5e" or (occupancy.allocated_shader_counts!={"res://shaders/regional_open_grass_leaf_form.gdshader":5590,expected_close_shader():41403} if not arm_stock() else occupancy.allocated_shader_counts!={expected_close_shader():46993}) or not occupancy.all_allocated_counts_match or int(eco.snapshot().blocked_near)!=0:return false
	var prior_transform:Transform3D=g.camera.global_transform;var prior_fov:float=g.camera.fov;var prior_stream:Vector3=mat.get_shader_parameter("stream_camera");var before:=physical_state();var before_atlas:=atlas.snapshot();var before_rgba:=sha(atlas.image.get_data());var before_index:=sha(atlas.page_index.get_data());var before_metadata:=atlas.uploaded_metadata.duplicate();var original_uniform:PackedVector4Array=mat.get_shader_parameter("tread_pages")
	if original_uniform!=before_metadata or (is_instance_valid(other) and other.get_shader_parameter("tread_pages")!=original_uniform):return false
	paused=true;g.camera.global_position=eye;g.camera.look_at(target);g.camera.fov=83.;eco.open_grass.set_camera(eye)
	var fixed_transform:=str(g.camera.global_transform);var logical_size:=root.get_visible_rect().size;var contact_screen:Vector2=g.camera.unproject_position(p);var contact_uv:Vector2=contact_screen/logical_size
	if not contact_uv.is_finite() or not Rect2(Vector2.ZERO,Vector2.ONE).has_point(contact_uv):
		g.camera.global_transform=prior_transform;g.camera.fov=prior_fov;eco.open_grass.set_camera(prior_stream);paused=false;return false
	var start:=Time.get_ticks_msec();RenderingServer.render_loop_enabled=true
	print("NATIVE CAPTURE_ENABLE ",start," actual occupancy ",JSON.stringify(occupancy))
	# Actually render two bounded warm-up frames before validating real
	# native buffers. Renderer timings are paused diagnostic cost only.
	for i in 2:
		var t:=Time.get_ticks_msec();await process_frame;await RenderingServer.frame_post_draw;print("NATIVE WARMUP ",i," ",Time.get_ticks_msec()-t," ms ",JSON.stringify(renderer_counters()))
	var gpu_roots:=active_gpu_root_samples(Vector2(eye.x,eye.z));var uploaded_amount:=atlas.uploaded_amount_at(Vector2(p.x,p.z));var counters:=renderer_counters()
	var gpu_rgba:=atlas.texture.get_image();var gpu_index:=atlas.page_index_texture.get_image()
	var gpu_rgba_sha:=sha(gpu_rgba.get_data()) if gpu_rgba!=null and not gpu_rgba.is_empty() else "";var gpu_index_sha:=sha(gpu_index.get_data()) if gpu_index!=null and not gpu_index.is_empty() else ""
	var gpu_ok:bool=int(gpu_roots.samples)>=4 and int(gpu_roots.mismatches)==0 and uploaded_amount>.05 and counters.objects>0 and counters.primitives>0 and counters.draw_calls>0 and gpu_rgba_sha.length()==64 and gpu_index_sha.length()==64
	var appearance:=native_leaf_appearance();var expected_meshes:Array=[appearance.models[2].geometry_sha256]
	if arm_tillers():expected_meshes.append(appearance.models[3].geometry_sha256)
	expected_meshes.sort();gpu_ok=gpu_ok and appearance.valid and gpu_roots.actual_close_mesh_hashes==expected_meshes and gpu_roots.actual_group_allocations==gpu_roots.expected_group_allocations
	var meta:Dictionary={"revision":source_revision,"leaf_appearance":appearance,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"gpu":RenderingServer.get_video_adapter_name(),"api":RenderingServer.get_video_adapter_api_version(),"physics":before,"camera_transform":fixed_transform,"camera_eye":LabTrace.vec(eye),"camera_target":LabTrace.vec(target),"camera_fov":g.camera.fov,"contact_screen_uv":[contact_uv.x,contact_uv.y],"logical_viewport":[logical_size.x,logical_size.y],"source_contact":w,"uploaded_amount":uploaded_amount,"atlas":before_atlas,"atlas_sha":before_rgba,"index_sha":before_index,"uploaded_gpu_atlas_sha":gpu_rgba_sha,"uploaded_gpu_index_sha":gpu_index_sha,"occupancy":occupancy,"native_gpu_backed_multimesh_samples":gpu_roots,"viewport_scale":root.scaling_3d_scale,"viewport_msaa":int(root.msaa_3d),"viewport_taa":root.use_taa,"window_size":Array([DisplayServer.window_get_size().x,DisplayServer.window_get_size().y]),"visual_scope":"actual named child fixed contact 720p, software/hardware adapter as recorded, not acceptance"}
	var ok:bool=gpu_ok
	if ok:
		var a:=meta.duplicate(true);a["visual_state"]="pressure_on";a["shader_pages_sha"]=sha(original_uniform.to_byte_array());ok=await raw_native_frame("grass-current-on",a)
	if ok:
		var disabled:=PackedVector4Array();disabled.resize(32);disabled.fill(Vector4.ZERO);ok=set_pages(mat,other,disabled)
		var b:=meta.duplicate(true);b["visual_state"]="same_state_uploaded_pages_masked_off";b["shader_pages_sha"]=sha(disabled.to_byte_array())
		ok=ok and mat.get_shader_parameter("tread_pages")==disabled
		if ok:ok=await raw_native_frame("grass-current-off",b)
	ok=set_pages(mat,other,original_uniform) and ok
	if ok:
		var c:=meta.duplicate(true);c["visual_state"]="pressure_restored";c["shader_pages_sha"]=sha(original_uniform.to_byte_array());ok=mat.get_shader_parameter("tread_pages")==original_uniform
		if ok:ok=await raw_native_frame("grass-current-restored",c)
	if ok:ok=await native_grass_coverage_triad(meta,mat,other,original_uniform)
	var after_gpu_rgba:=atlas.texture.get_image();var after_gpu_index:=atlas.page_index_texture.get_image()
	var uploaded_invariant:bool=after_gpu_rgba!=null and after_gpu_index!=null and not after_gpu_rgba.is_empty() and not after_gpu_index.is_empty() and sha(after_gpu_rgba.get_data())==gpu_rgba_sha and sha(after_gpu_index.get_data())==gpu_index_sha and active_gpu_root_samples(Vector2(eye.x,eye.z))==gpu_roots
	var invariant:bool=uploaded_invariant and physical_state()==before and atlas.snapshot()==before_atlas and sha(atlas.image.get_data())==before_rgba and sha(atlas.page_index.get_data())==before_index and atlas.uploaded_metadata==before_metadata and mat.get_shader_parameter("tread_pages")==original_uniform and (not is_instance_valid(other) or other.get_shader_parameter("tread_pages")==original_uniform) and str(g.camera.global_transform)==fixed_transform and native_leaf_appearance()==appearance
	g.camera.global_transform=prior_transform;g.camera.fov=prior_fov;eco.open_grass.set_camera(prior_stream);RenderingServer.render_loop_enabled=false;paused=false
	print("NATIVE MATCHED RESULT ",JSON.stringify({"ok":ok and invariant,"actual_gpu_proof":gpu_ok,"invariant":invariant,"total_capture_ms":Time.get_ticks_msec()-start,"physics":before,"gpu_roots":gpu_roots,"actual_uploaded_amount":uploaded_amount}))
	return ok and invariant
