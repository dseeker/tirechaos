extends SceneTree
## Actual ordinary child route, source/renderer-resource QA only. Render loop
## disabled throughout: no art acceptance, no image pixels, no fake raster.
var g:Node3D
var eco:RegionalGroundEcology
var arm:String=""
var output:String=""
var revision:String=""
var positive:bool=false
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
	# Independent reconstruction from actual original world source, not
	# candidate coverage helper and not camera proximity alone.
	var profile:RegionalTerrainScale=eco.profile
	if not Rect2(profile.minimum,profile.dimensions()).has_point(p) or g.world.in_lake(p.x,p.y) or not eco._is_clear(p):return false
	if profile is IrishMappedTerrain and not (profile as IrishMappedTerrain).class_at(p) in [1,2,3,4]:return false
	var y:float=g.world.surface_fx_height(p.x,p.y)
	var n:Vector3=profile.normal_at(p.x,p.y)
	if n.y<.83 or not is_finite(y):return false
	var weights:Color=g.world.regional_landcover_art.weights(p,y,n)
	return weights.r>=.65 and weights.a<.20 and weights.r>=maxf(weights.g,weights.b)
func reconstruct(s:IrishPlushSward)->Dictionary:
	var mask:IrishSwardComplementaryCoverage=s.complementary_coverage
	var expected:=PackedByteArray();expected.resize(152*152);expected.fill(0)
	var total_roots:int=0
	var dense:int=0
	var source_positive:int=0
	var source_excluded:int=0
	var sparse:int=0
	var cell_mismatch:int=0
	var root_errors:int=0
	var reconstructed:Dictionary={}
	var origin:Vector2i=Vector2i((s.last_focus/2.).floor())-Vector2i(9,9)
	if mask.origin!=origin:cell_mismatch+=1
	for key_variant in s.cells:
		var key:Vector2i=key_variant
		var node:MultiMeshInstance3D=s.cells[key].node
		var mm:MultiMesh=node.multimesh
		var counts:=PackedByteArray();counts.resize(64);counts.fill(0)
		total_roots+=mm.instance_count
		if mm.instance_count!=int(s.cells[key].count):root_errors+=1
		for i in mm.instance_count:
			var p:Vector3=node.global_transform*mm.get_instance_transform(i).origin
			var b:Vector2i=Vector2i(((Vector2(p.x,p.z)-Vector2(key)*2.)/.25).floor())
			if not p.is_finite() or b.x<0 or b.y<0 or b.x>=8 or b.y>=8:root_errors+=1;continue
			var index:int=b.y*8+b.x
			counts[index]=int(counts[index])+1
		for by in 8:
			for bx in 8:
				var index:int=by*8+bx
				if counts[index]>9:root_errors+=1
				if counts[index]<4:
					if counts[index]>0:sparse+=1
					counts[index]=0;continue
				var center:Vector2=Vector2(key)*2.+(Vector2(bx,by)+Vector2(.5,.5))*.25
				var qualified:bool=true
				for offset in [Vector2.ZERO,Vector2(-.11,-.11),Vector2(.11,-.11),Vector2(-.11,.11),Vector2(.11,.11)]:
					if not source_site(center+Vector2(offset)):qualified=false;break
				if not qualified:
					source_excluded+=1;counts[index]=0;continue
				source_positive+=1
				var pixel:Vector2i=(key-origin)*8+Vector2i(bx,by)
				if pixel.x<0 or pixel.y<0 or pixel.x>=152 or pixel.y>=152:continue
				expected[pixel.y*152+pixel.x]=counts[index]
				if counts[index]>=8:dense+=1
		reconstructed[key]=counts
		if not mask.cells.has(key) or mask.cells[key]!=counts:cell_mismatch+=1
	if mask.cells.size()!=s.cells.size():cell_mismatch+=1
	var pixel_exact:bool=mask.image!=null and mask.image.get_size()==Vector2i(152,152) and mask.image.get_format()==Image.FORMAT_R8 and mask.image.get_data()==expected
	var native:bool=DisplayServer.get_name()!="headless"
	var gpu_image:Image=mask.texture.get_image() if native and mask.texture!=null else null
	var gpu_readback:bool=gpu_image!=null and not gpu_image.is_empty() and gpu_image.get_size()==Vector2i(152,152) and gpu_image.get_format()==Image.FORMAT_R8 and gpu_image.get_data()==expected
	var valid:bool=cell_mismatch==0 and root_errors==0 and total_roots==s.roots and pixel_exact and (not native or gpu_readback) and dense==mask.covered_bins and dense>0
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(expected)
	return {"valid":valid,"actual_roots":total_roots,"dense_bins":dense,"source_qualified_bins":source_positive,"source_excluded_bins":source_excluded,"sparse_bins":sparse,"cell_mismatch":cell_mismatch,"root_errors":root_errors,"pixel_exact":pixel_exact,"native_texture_readback":gpu_readback,"headless":not native,"image_sha256":digest.finish().hex_encode(),"origin":origin,"expected":expected,"uploads":mask.uploads}
func texture_path(material:ShaderMaterial,key:String)->String:
	var texture:Texture2D=material.get_shader_parameter(key) as Texture2D
	return texture.resource_path if texture!=null else ""
func material_witness(s:IrishPlushSward)->Dictionary:
	var rows_out:Array[Dictionary]=[]
	var valid:bool=true
	var variant_count:int=0
	var untouched:int=0
	var mask:IrishSwardComplementaryCoverage=s.complementary_coverage
	var eye:Vector3=s.material.get_shader_parameter("sward_eye")
	for role in eco.models.size():
		var model:Dictionary=eco.models[role]
		var kind:String=String(model.kind)
		for lod in ["near","far"]:
			var mesh:Mesh=model[lod]
			for i in mesh.get_surface_count():
				var mat:ShaderMaterial=mesh.surface_get_material(i) as ShaderMaterial
				if mat==null:valid=false;continue
				var targeted:bool=positive and kind in ["grass","turf"]
				var old_shader:bool=mat.shader.resource_path=="res://shaders/regional_ground_ecology.gdshader"
				var new_shader:bool=mat.shader.resource_path=="res://shaders/regional_ground_ecology_complementary.gdshader"
				if targeted:
					var bound:bool=mask!=null and new_shader and bool(mat.get_shader_parameter("sward_lod_enabled")) and mat.get_shader_parameter("sward_lod_counts")==mask.texture and mat.get_shader_parameter("sward_lod_origin")==Vector2(mask.origin)*2. and mat.get_shader_parameter("sward_lod_eye")==eye
					if not bound:valid=false
					variant_count+=1
				else:
					if not old_shader:valid=false
					untouched+=1
				rows_out.append({"role":role,"kind":kind,"lod":lod,"surface":i,"shader":mat.shader.resource_path,"color":texture_path(mat,"plant_color"),"normal":texture_path(mat,"plant_normal"),"height":mat.get_shader_parameter("height_m"),"wind":mat.get_shader_parameter("wind_response"),"base_dark":mat.get_shader_parameter("base_dark"),"alpha_cutoff":mat.get_shader_parameter("alpha_cutoff"),"leaf_gain":mat.get_shader_parameter("leaf_gain"),"backlight":mat.get_shader_parameter("leaf_backlight"),"normal_enabled":mat.get_shader_parameter("use_normal"),"stable":mat.get_shader_parameter("stable_stream"),"core_fade":str(mat.get_shader_parameter("core_fade")),"detail_fade":str(mat.get_shader_parameter("detail_fade")),"close_fade":str(mat.get_shader_parameter("close_fade"))})
	return {"valid":valid and (variant_count>0)==positive and variant_count==eco.complementary_legacy_mats.size() and untouched>0,"variant_count":variant_count,"untouched":untouched,"rows":rows_out}
func legacy_witness(s:IrishPlushSward,mask_data:Dictionary)->Dictionary:
	var records_context:=HashingContext.new();records_context.start(HashingContext.HASH_SHA256)
	var transforms_context:=HashingContext.new();transforms_context.start(HashingContext.HASH_SHA256)
	var total:int=0
	var actual_total:int=0
	var root_errors:int=0
	var near_overlap:int=0
	var far_untouched:int=0
	var zero_untouched:int=0
	var untouched_botanical:int=0
	var witnesses:Array[Dictionary]=[]
	var eye:Vector3=s.material.get_shader_parameter("sward_eye")
	var expected:PackedByteArray=mask_data.get("expected",PackedByteArray())
	var origin:Vector2i=mask_data.get("origin",Vector2i.ZERO)
	for layer in 3:
		var keys:Array=eco.stable_layers[layer].keys();keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
		for key_variant in keys:
			var key:Vector2i=key_variant
			var part:Dictionary=eco.stable_layers[layer][key]
			records_context.update(var_to_bytes([layer,key,part.records]))
			total+=int(part.count)
			var grouped:Dictionary={}
			for record in part.records:
				var role:int=record.role
				if not grouped.has(role):grouped[role]=[]
				grouped[role].append(record)
			var nodes:Array=part.nodes.duplicate();nodes.sort_custom(func(a,b):return String(a.name)<String(b.name))
			for item in nodes:
				var node:MultiMeshInstance3D=item
				var role:int=int(String(node.name).get_slice("_",4))
				var mm:MultiMesh=node.multimesh
				var records:Array=grouped.get(role,[])
				if records.size()!=mm.instance_count:root_errors+=1;continue
				actual_total+=mm.instance_count
				transforms_context.update(var_to_bytes([layer,key,role,mm.instance_count]))
				var kind:String=String(eco.models[role].kind)
				var mat:ShaderMaterial=mm.mesh.surface_get_material(0) as ShaderMaterial
				for i in mm.instance_count:
					var pose:Transform3D=node.global_transform*mm.get_instance_transform(i)
					var custom:Color=mm.get_instance_custom_data(i)
					var original:Transform3D=records[i].pose
					if not pose.is_equal_approx(original):root_errors+=1
					transforms_context.update(var_to_bytes([pose,custom]))
					if kind not in ["grass","turf"]:
						untouched_botanical+=1;continue
					if not positive:continue
					var p:=Vector2(pose.origin.x,pose.origin.z)
					var b:=Vector2i(((p-Vector2(origin)*2.)/.25).floor())
					var count:int=int(expected[b.y*152+b.x]) if b.x>=0 and b.y>=0 and b.x<152 and b.y<152 else 0
					var distance:float=p.distance_to(Vector2(eye.x,eye.z))
					var limits:Vector2=mat.get_shader_parameter("core_fade") if custom.a<.25 else (mat.get_shader_parameter("detail_fade") if custom.a<.75 else mat.get_shader_parameter("close_fade"))
					var stream_eye:Vector3=mat.get_shader_parameter("stream_camera")
					var remain:float=1.-smoothstep(limits.x,limits.y,p.distance_to(Vector2(stream_eye.x,stream_eye.z)))
					var old_coverage:float=smoothstep(custom.b*.6,custom.b*.6+.4,remain)
					var attenuation:float=smoothstep(3.,8.,float(count))*(1.-smoothstep(3.4,12.5,distance))
					if distance>=12.5 and attenuation==0.:far_untouched+=1
					if count<4 and attenuation==0.:zero_untouched+=1
					if count>=8 and old_coverage>.75 and attenuation>.5:
						near_overlap+=1
						if witnesses.size()<12:witnesses.append({"layer":layer,"node":String(node.name),"role":role,"point":vec(pose.origin),"actual_count":count,"distance":distance,"old_coverage":old_coverage,"attenuation":attenuation})
	return {"valid":root_errors==0 and total==actual_total and total>0,"original_record_hash":records_context.finish().hex_encode(),"actual_transform_hash":transforms_context.finish().hex_encode(),"records":total,"actual_instances":actual_total,"root_errors":root_errors,"near_overlap":near_overlap,"far_untouched":far_untouched,"zero_untouched":zero_untouched,"other_botanical":untouched_botanical,"witnesses":witnesses}
func sample()->void:
	var s:IrishPlushSward=eco.plush_sward
	var mask_data:Dictionary=reconstruct(s) if positive else {}
	if positive:check(bool(mask_data.valid),"actual independent resident count/qualification and R8 exact tick "+str(g.tick))
	else:check(s.complementary_coverage==null and eco.complementary_legacy_mats.is_empty(),"no complementary atlas or material allocation tick "+str(g.tick))
	var mats:=material_witness(s)
	check(bool(mats.valid),"actual only targeted material shader and real uniform binding tick "+str(g.tick))
	var legacy:=legacy_witness(s,mask_data)
	check(bool(legacy.valid),"actual legacy records and geometry transform identity tick "+str(g.tick))
	meaningful_overlap+=int(legacy.near_overlap);meaningful_far+=int(legacy.far_untouched);meaningful_zero+=int(legacy.zero_untouched)
	mask_data.erase("expected")
	if mask_data.has("origin"):
		var origin:Vector2i=mask_data.origin;mask_data["origin"]=[origin.x,origin.y]
	var snap:=s.snapshot();snap.erase("complementary_coverage")
	var appearance:Dictionary={"leaf_shader":s.material.shader.resource_path,"leaf_source":texture_path(s.material,"leaf_source"),"leaf_normal":texture_path(s.material,"leaf_normal"),"ground_shader":g.world.ground_material.shader.resource_path,"ground_source":texture_path(g.world.ground_material,"color_0"),"ground_normal":texture_path(g.world.ground_material,"normal_0"),"ground_orm":texture_path(g.world.ground_material,"orm_0"),"leaf_tris":s.mesh.get_faces().size()/3}
	check(appearance.leaf_shader=="res://shaders/irish_plush_lush_sward.gdshader" and appearance.leaf_source==IrishLushSource.LEAF_COLOR and appearance.leaf_normal==IrishLushSource.LEAF_NORMAL and appearance.ground_source==IrishLushSource.GROUND_COLOR and appearance.ground_normal==IrishLushSource.GROUND_NORMAL and appearance.ground_orm==IrishLushSource.GROUND_ORM and appearance.leaf_tris==21,"actual original lush art sources and mesh unchanged")
	samples.append({"tick":g.tick,"mask":mask_data,"mats":mats,"legacy":legacy,"sward":snap,"appearance":appearance})
func write_result()->void:
	var file:=FileAccess.open(output.path_join("route.json"),FileAccess.WRITE)
	if file==null:failures+=1;return
	file.store_string(JSON.stringify({"revision":revision,"arm":arm,"checks":checks,"failures":failures,"rows":rows,"samples":samples,"stable_stream":eco.stable_stream if is_instance_valid(eco) else false,"common_changed":common_changed,"meaningful_overlap":meaningful_overlap,"meaningful_far":meaningful_far,"meaningful_zero":meaningful_zero,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"display":DisplayServer.get_name(),"render_loop_disabled":not RenderingServer.render_loop_enabled,"native_raster_claim":false}));file.close()
func run()->void:
	output=arg("--capture-dir");revision=arg("--source-sha");arm=arg("--complementary-arm");positive=arm=="complementary"
	if output.is_empty() or revision.length()!=40 or arm not in ["lush","complementary","complementary-negative"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 8:await physics_frame
	g.career.read_only=true
	eco=g.world.regional_upland_landscape.ground_ecology
	check(is_instance_valid(eco) and eco.stable_stream and g.world.regional_profile is IrishMappedTerrain and g.state=="READY" and g.career.selected_id=="child_bike" and g.tire.freeze,"actual ordinary named mapped READY child")
	if failures>0:write_result();quit(1);return
	var s:IrishPlushSward=eco.plush_sward
	check(is_instance_valid(s) and s.lush_active and s.fine_active and IrishLushSource.ground_bound(g.world.ground_material) and (s.complementary_coverage!=null)==positive,"actual identical lush source, complementary matches arm")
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
	check(q.roots>1000 and q.refused==0 and common_changed==0,"actual stable near field, no denied cells")
	check(q.contact.contacts>0 and q.contact.stamps>0 and q.contact.uploads>0 and q.contact.airborne_writes==0,"actual positive ground manifold contact stamps and no airborne writes")
	check(samples.size()==3,"all three actual source/geometry sample times")
	if positive:
		check(meaningful_overlap>=3,"at least three actual overlapping legacy root observations, source counts>=8 and real old coverage>.75/attenuation>.5")
		check(meaningful_far>0 and meaningful_zero>0,"actual far and absent/sparse legacy roots unattenuated")
	check(not RenderingServer.render_loop_enabled,"render loop disabled throughout, no raster claim")
	write_result();quit(1 if failures>0 else 0)
