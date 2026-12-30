extends SceneTree
## Actual ordinary child route, supplemental source/resource QA only. Render loop
## disabled throughout: no art acceptance, no image pixels, no fake raster.
var g:Node3D
var eco:RegionalGroundEcology
var arm:String=""
var output:String=""
var revision:String=""
var positive:bool=false
var pressure_witness_max:float=0.
var visible_pressure_max:float=0.
var previous_dense_hashes:Dictionary={}
var dense_common_changed:int=0
var checks:int=0
var failures:int=0
var rows:Array[Dictionary]=[]
var samples:Array[Dictionary]=[]
var previous_roots:Dictionary={}
var common_changed:int=0
var meaningful_overlap:int=0
var meaningful_far:int=0
var meaningful_zero:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func state()->Dictionary:
	var tire:RigidBody3D=g.tire
	return {"tick":g.tick,"solver_tick":g.tire.fitting_contact_tick,"position":vec(tire.global_position),"linear":vec(tire.linear_velocity),"angular":vec(tire.angular_velocity),"distance":g.distance,"time":g.time,"score":g.stage_score,"hits":g.career_hits.hits.size(),"state":g.state,"frozen":tire.freeze}
func record()->void:
	var r:=state()
	var ground:Array[Dictionary]=[]
	for manifold in g.tire.surface_manifolds:
		if not is_instance_valid(manifold.collider) or manifold.collider!=g.world.surface or float(manifold.impulse)<=.00001:continue
		var point:Vector3=manifold.point
		ground.append({"point":vec(point),"impulse":float(manifold.impulse),"slip":float(manifold.slip),"dt":float(manifold.dt)})
	r["manifolds"]=ground;rows.append(r)
	var s:IrishPlushSward=eco.plush_sward
	var snap:Dictionary=s.snapshot()
	var current:Dictionary=snap.root_hashes
	for k in previous_roots:
		if current.has(k) and current[k]!=previous_roots[k]:common_changed+=1
	previous_roots=current
	if snap.refused>0 or snap.roots>138240 or snap.resident_cells>240:check(false,"native sward exceeded original allocation/residency contract")
func source_site(p:Vector2)->bool:
	var profile:RegionalTerrainScale=eco.profile
	if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or g.world.in_lake(p.x,p.y) or not eco._is_clear(p):return false
	if profile is IrishMappedTerrain and not (profile as IrishMappedTerrain).class_at(p) in [1,2,3,4]:return false
	var y:float=g.world.surface_fx_height(p.x,p.y)
	var n:Vector3=profile.normal_at(p.x,p.y)
	if n.y<.83 or not is_finite(y):return false
	var weights:Color=g.world.regional_landcover_art.weights(p,y,n)
	return weights.r>=.65 and weights.a<.20 and weights.r>=maxf(weights.g,weights.b)
func native_rows(node:MultiMeshInstance3D)->Dictionary:
	# Official4.8 RD current MultiMesh layout: 12 transform floats,
	# then four custom values, no color. This is native actual resource
	# readback, not source record substitution. Verify direct getters
	# on three independent positions before using each batch.
	var mm:MultiMesh=node.multimesh
	var buffer:PackedFloat32Array=mm.buffer
	var valid:bool=mm.transform_format==MultiMesh.TRANSFORM_3D and mm.use_custom_data and not mm.use_colors and buffer.size()==mm.instance_count*16
	var positions:=PackedVector3Array()
	var customs:=PackedColorArray()
	if not valid:return {"valid":false,"positions":positions,"customs":customs}
	for i in mm.instance_count:
		var j:int=i*16
		var identity:bool=is_equal_approx(buffer[j],1.) and is_zero_approx(buffer[j+1]) and is_zero_approx(buffer[j+2]) and is_zero_approx(buffer[j+4]) and is_equal_approx(buffer[j+5],1.) and is_zero_approx(buffer[j+6]) and is_zero_approx(buffer[j+8]) and is_zero_approx(buffer[j+9]) and is_equal_approx(buffer[j+10],1.)
		var p:Vector3=Vector3(buffer[j+3],buffer[j+7],buffer[j+11])
		var color:=Color(buffer[j+12],buffer[j+13],buffer[j+14],buffer[j+15])
		if not identity or not p.is_finite():valid=false
		positions.append(node.global_transform*p);customs.append(color)
		if i==0 or i==int(mm.instance_count/2) or i==mm.instance_count-1:
			var direct:Transform3D=mm.get_instance_transform(i)
			if not direct.origin.is_equal_approx(p) or not direct.basis.is_equal_approx(Basis.IDENTITY) or mm.get_instance_custom_data(i)!=color:valid=false
	return {"valid":valid,"positions":positions,"customs":customs}
func independent_plan(key:Vector2i,parents:PackedVector3Array)->Array[Dictionary]:
	# Actual parent positions come only from the current native MultiMesh.
	# Independent deterministic source reconstruction, no candidate helper.
	var out:Array[Dictionary]=[]
	var corner:=Vector2(key)*2.
	var step:float=2./24.;var half:float=step*.5
	var occupied_slots:Dictionary={}
	for parent_point in parents:
		var parent_xz:=Vector2(parent_point.x,parent_point.z)
		var slot:=Vector2i(((parent_xz-corner)/step).floor())
		if slot.x<0 or slot.y<0 or slot.x>=24 or slot.y>=24 or occupied_slots.has(slot):continue
		occupied_slots[slot]=true
		var origin:Vector2=corner+Vector2(slot)*step
		var old:=Vector2i(((parent_xz-origin)/half).floor())
		if old.x<0 or old.y<0 or old.x>1 or old.y>1:continue
		var rng:=RandomNumberGenerator.new()
		rng.seed=581233+key.x*73856093+key.y*19349663+slot.x*83492791+slot.y*26544357
		for y in 2:
			for x in 2:
				var p:=origin+(Vector2(x,y)+Vector2(rng.randf_range(.18,.82),rng.randf_range(.18,.82)))*half
				var custom:=Color(rng.randf(),rng.randf(),rng.randf(),rng.randf())
				if Vector2i(x,y)==old or p.distance_squared_to(parent_xz)<.018*.018:continue
				if not source_site(p):continue
				var h:float=g.world.surface_fx_height(p.x,p.y)
				if not is_finite(h):continue
				out.append({"root":Vector3(p.x,h-.006,p.y),"custom":custom,"parent":parent_xz,"slot":slot,"quadrant":Vector2i(x,y)})
	return out
func shared_material(s:IrishPlushSward,layer:IrishSwardInterstitialLayer)->bool:
	if layer.mesh.surface_get_arrays(0)!=s.mesh.surface_get_arrays(0) or layer.mesh.get_faces().size()/3!=21:return false
	if layer.material.shader.resource_path!="res://shaders/irish_plush_lush_interstitial_sward.gdshader":return false
	for parameter in ["leaf_source","leaf_opacity","leaf_normal","leaf_roughness","leaf_scattering","page_index","page_index_min","tread_atlas","atlas_columns","tread_pages","trail_span","trail_recovery","trail_now","sward_clock","sward_eye"]:
		if layer.material.get_shader_parameter(parameter)!=s.material.get_shader_parameter(parameter):return false
	return true
func digest_bytes(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func dense_witness(s:IrishPlushSward)->Dictionary:
	var layer:IrishSwardInterstitialLayer=s.interstitial_layer
	var actual_eye:Vector3=s.material.get_shader_parameter("sward_eye")
	var total:int=0
	var root_errors:int=0
	var parent_errors:int=0
	var resource_errors:int=0
	var pressure_roots:int=0
	var visible_pressure_roots:int=0
	var max_pressure:float=0.
	var max_visible_pressure:float=0.
	var strongest:Dictionary={}
	var witnesses:Array[Dictionary]=[]
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256)
	var keys:Array=layer.cells.keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	for key_variant in keys:
		var key:Vector2i=key_variant
		var part:Dictionary=layer.cells[key]
		if not s.cells.has(key):parent_errors+=1;continue
		var base_part:Dictionary=s.cells[key]
		if part.parent_sha!=base_part.root_sha or part.parent_count!=base_part.count:parent_errors+=1
		var base_node:MultiMeshInstance3D=base_part.node
		var dense_node:MultiMeshInstance3D=part.node
		var bp:Dictionary=native_rows(base_node)
		var dp:Dictionary=native_rows(dense_node)
		if not bp.valid or not dp.valid:resource_errors+=1;continue
		var parents:PackedVector3Array=bp.positions
		var actual_roots:PackedVector3Array=dp.positions
		var actual_custom:PackedColorArray=dp.customs
		var retained:PackedVector3Array=base_part.get("interstitial_base_roots",PackedVector3Array())
		if parents.size()!=retained.size():parent_errors+=1;continue
		for i in parents.size():
			if parents[i].distance_to(retained[i])>.00015:parent_errors+=1
		var expected:=independent_plan(key,parents)
		total+=actual_roots.size()
		if expected.size()!=actual_roots.size() or int(part.count)!=actual_roots.size() or dense_node.multimesh.mesh!=layer.mesh:root_errors+=1;continue
		digest.update(var_to_bytes([key,actual_roots,actual_custom]))
		for i in actual_roots.size():
			var p:Vector3=actual_roots[i]
			if p.distance_to(expected[i].root)>.00025 or actual_custom[i]!=expected[i].custom:root_errors+=1
			var xz:=Vector2(p.x,p.z)
			var distance:float=xz.distance_to(Vector2(actual_eye.x,actual_eye.z))
			var amount:float=s.trail.uploaded_amount_at(xz)
			if distance<4.8 and amount>.05:
				max_pressure=maxf(max_pressure,amount);pressure_roots+=1
				var tip:Vector3=p+Vector3.UP*.025
				var uv:Vector2=g.camera.unproject_position(tip)/root.get_visible_rect().size
				var visible:bool=uv.is_finite() and Rect2(Vector2(.05,.05),Vector2(.90,.90)).has_point(uv) and not g.camera.is_position_behind(tip)
				var row:Dictionary={"point":vec(p),"parent":[expected[i].parent.x,expected[i].parent.y],"distance":distance,"actual_uploaded_pressure":amount,"visible_projection":visible,"uv":[uv.x,uv.y]}
				if visible:
					max_visible_pressure=maxf(max_visible_pressure,amount);visible_pressure_roots+=1
					if strongest.is_empty() or amount>float(strongest.actual_uploaded_pressure):strongest=row
				if witnesses.size()<12:witnesses.append(row)
		if (Vector2(key)+Vector2(.5,.5)).distance_to(Vector2(actual_eye.x,actual_eye.z)/2.)*2.>8.0:root_errors+=1
	var snap:Dictionary=layer.snapshot()
	var current:Dictionary=snap.root_hashes
	for k in previous_dense_hashes:
		if current.has(k) and current[k]!=previous_dense_hashes[k]:dense_common_changed+=1
	previous_dense_hashes=current
	pressure_witness_max=maxf(pressure_witness_max,max_pressure)
	visible_pressure_max=maxf(visible_pressure_max,max_visible_pressure)
	var actual_shared:bool=shared_material(s,layer) and layer.actual_shared_source()
	var valid:bool=root_errors==0 and parent_errors==0 and resource_errors==0 and total==layer.roots and total>0 and snap.refused==0 and snap.source_errors==0 and snap.resident_cells<=52 and snap.roots<=89856 and snap.triangles==snap.roots*21 and snap.triangles<=1886976 and actual_shared and dense_common_changed==0
	return {"valid":valid,"actual_roots":total,"root_errors":root_errors,"parent_errors":parent_errors,"resource_errors":resource_errors,"actual_buffer_hash":digest.finish().hex_encode(),"shared_source_and_pressure":actual_shared,"pressure_roots":pressure_roots,"visible_pressure_roots":visible_pressure_roots,"max_uploaded_pressure":max_pressure,"max_visible_uploaded_pressure":max_visible_pressure,"strongest_visible_witness":strongest,"witnesses":witnesses,"snapshot":snap}
func sample()->void:
	var s:IrishPlushSward=eco.plush_sward
	var mask:IrishSwardComplementaryCoverage=s.complementary_coverage
	var native_image:Image=mask.texture.get_image()
	var mask_valid:bool=native_image!=null and not native_image.is_empty() and native_image.get_format()==Image.FORMAT_R8 and native_image.get_size()==Vector2i(152,152) and mask.image.get_data()==native_image.get_data()
	check(mask_valid,"actual native original complementary R8 unchanged resource")
	var mask_sha:String=digest_bytes(mask.image.get_data())
	var witness:Dictionary=dense_witness(s) if positive else {}
	if positive:check(bool(witness.valid),"actual supplemental native buffer, parent exact, source height and shared physical pressure tick "+str(g.tick))
	else:check(s.interstitial_layer==null,"no supplemental allocation tick "+str(g.tick))
	var original:Dictionary=s.snapshot();original.erase("interstitial_density")
	samples.append({"tick":g.tick,"original_sward":original,"mask_sha256":mask_sha,"mask_native_exact":mask_valid,"dense":witness})
func write_result()->void:
	var file:=FileAccess.open(output.path_join("route.json"),FileAccess.WRITE)
	if file==null:failures+=1;return
	file.store_string(JSON.stringify({"revision":revision,"arm":arm,"checks":checks,"failures":failures,"rows":rows,"samples":samples,"stable_stream":eco.stable_stream if is_instance_valid(eco) else false,"common_changed":common_changed,"dense_common_changed":dense_common_changed,"max_actual_uploaded_dense_pressure":pressure_witness_max,"max_actual_visible_dense_pressure":visible_pressure_max,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"render_loop_disabled":not RenderingServer.render_loop_enabled,"native_raster_claim":false}));file.close()
func run()->void:
	output=arg("--capture-dir");revision=arg("--source-sha");arm=arg("--interstitial-arm");positive=arm=="interstitial"
	if output.is_empty() or revision.length()!=40 or arm not in ["complementary","interstitial","interstitial-negative"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual native Forward+ resource readback required; no dummy substitution")
	if failures>0:write_result();quit(1);return
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	g.career.read_only=true
	eco=g.world.regional_upland_landscape.ground_ecology
	check(is_instance_valid(eco) and eco.stable_stream and g.world.regional_profile is IrishMappedTerrain and g.state=="READY" and g.career.selected_id=="child_bike" and g.tire.freeze,"actual ordinary named mapped READY child")
	if failures>0:write_result();quit(1);return
	var s:IrishPlushSward=eco.plush_sward
	check(is_instance_valid(s) and s.lush_active and s.fine_active and s.complementary_coverage!=null and IrishLushSource.ground_bound(g.world.ground_material) and (s.interstitial_layer!=null)==positive,"actual identical complementary/lush source and supplemental arm")
	if failures>0:write_result();quit(1);return
	g.slow_enabled=false;g.camera.manual=DescentCamera.Shot.SKATE;g.power_slider.value=g.power_slider.max_value
	for i in 8:await physics_frame
	g.launch()
	for i in range(1,121):
		while g.tick<i:await physics_frame
		if g.tick!=i:check(false,"missed true physical tick");break
		record()
		if i in [40,80,120]:sample()
		if failures>0:break
	check(rows.size()==120 and g.distance>.1 and g.stage_score>=0,"actual continuation 120 solver rows")
	var q:Dictionary=s.snapshot()
	check(q.roots>1000 and q.refused==0 and common_changed==0,"actual stable original near field, no denied cells")
	check(q.contact.contacts>0 and q.contact.stamps>0 and q.contact.uploads>0 and q.contact.airborne_writes==0,"actual original ground manifold pressure stamps, no additional airborne writes")
	check(samples.size()==3,"all actual source sample times")
	if positive:check(pressure_witness_max>.05 and visible_pressure_max>.05 and dense_common_changed==0,"actual projected supplemental root within near fade samples previously uploaded real tire contact, stable world hash")
	check(not RenderingServer.render_loop_enabled,"render loop disabled throughout, no raster claim")
	write_result();quit(1 if failures>0 else 0)
