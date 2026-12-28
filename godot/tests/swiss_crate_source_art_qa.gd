extends SceneTree
# Compact actual Swiss registration, source geometry/PBR, bounded visual
# selection and one real terrain tile with original unmonitored Jolt body.
const Art=preload("res://scripts/swiss/swiss_crate_source_art.gd")
const Swiss=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
var good:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	good+=int(v);bad+=int(not v);print("PASS " if v else "FAIL ",s)
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis_array(b:Basis)->Array:return [xyz(b.x),xyz(b.y),xyz(b.z)]
func body_record(body:RigidBody3D)->Dictionary:
	return {"position":xyz(body.position),"basis":basis_array(body.basis),"velocity":xyz(body.linear_velocity),"spin":xyz(body.angular_velocity),"mass":body.mass,"com_mode":body.center_of_mass_mode,"com":xyz(body.center_of_mass),"layer":body.collision_layer,"mask":body.collision_mask,"ccd":body.continuous_cd,"monitor":body.contact_monitor,"report_limit":body.max_contacts_reported,"shape_size":xyz(body.get_child(0).shape.size)}
func check_stock_shape(body:RigidBody3D,spec:Dictionary)->bool:
	return body.get_child(0) is CollisionShape3D and body.get_child(0).shape is BoxShape3D and body.get_child(0).shape.size==Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4) and absf(body.mass-float(spec.mass))<.00001 and body.center_of_mass_mode==RigidBody3D.CENTER_OF_MASS_MODE_AUTO and body.collision_layer==2 and body.collision_mask==5 and body.continuous_cd and not body.contact_monitor and body.max_contacts_reported==0 and body.get_meta("target_id")==spec.id and body.get_meta("target_category")==spec.category and body.get_meta("base_points")==440 and absf(body.physics_material_override.friction-.92)<.00001 and absf(body.physics_material_override.bounce-.08)<.00001
func check_art(body:RigidBody3D,spec:Dictionary)->bool:
	var v:=body.get_node_or_null(Art.VISUAL_NAME) as Node3D
	if v==null:return false
	if v.get_child_count()!=2 or v.scale.distance_to(Vector3.ONE*float(spec.radius))>.00001:return false
	var cases:=v.get_node("PhotographicWoodenCases") as MeshInstance3D
	var straps:=v.get_node("BoundEquipmentWebbing") as MeshInstance3D
	if cases==null or straps==null or cases.mesh!=Art._cases_mesh or straps.mesh!=Art._straps:return false
	if cases.mesh.get_faces().size()/3!=5176 or straps.mesh.get_faces().size()/3!=96:return false
	if cases.mesh.surface_get_material(0)!=Art.source().material:return false
	var all:=PackedVector3Array()
	for p in Art._used_vertices(cases.mesh):all.append(v.transform*cases.transform*p)
	for p in Art._used_vertices(straps.mesh):all.append(v.transform*straps.transform*p)
	var bounds:=AABB(all[0],Vector3.ZERO)
	for q in all:bounds=bounds.expand(q)
	var result:=bounds.size.distance_to(Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4))<.0001 and bounds.get_center().length()<.0001 and body.find_children("*","CollisionShape3D",true,false).size()==1
	if not result:print("BUNDLE_DEBUG ",spec.id," bounds=",bounds," collision_count=",body.find_children("*","CollisionShape3D",true,false).size())
	return result
func run()->void:
	check(str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics","actual project Jolt")
	var source:=Art.source();var single:=Art.single();var bundle:=Art.bundle()
	check(not source.is_empty() and not single.is_empty() and not bundle.is_empty(),"actual imported source and used-face fits available")
	if source.is_empty() or single.is_empty() or bundle.is_empty():quit(1);return
	var mat:StandardMaterial3D=source.material
	check(source.mesh.get_faces().size()/3==5176 and source.lod.get_faces().size()/3==1294 and source.lod.surface_get_material(0)==mat and mat.normal_enabled and mat.normal_texture!=null and mat.albedo_texture!=null and mat.roughness_texture!=null and mat.metallic_texture!=null,"actual licensed PBR source and existing importer LOD keep all maps")
	check(single.anisotropy>1.8 and bundle.anisotropy<=1.05 and bundle.triangles==5176 and bundle.max_support_gap_unit_m<.13 and bundle.max_support_gap_unit_m<=single.max_support_gap_unit_m,"near-uniform bundle reduces source distortion and measured box support mismatch within source triangle budget")
	check(not Art.allowed(PackedStringArray([Art.FLAG]),true) and not Art.allowed(PackedStringArray([Art.FLAG,Art.NEGATIVE]),false),"Web and explicit negative fail closed (pure decision, not actual browser export)")
	print("CRATE_ART_RESOURCE ",JSON.stringify({"source_bounds":str(source.bounds),"lod_used_bounds":str(source.lod_bounds),"single_anisotropy":single.anisotropy,"bundle_anisotropy":bundle.anisotropy,"single_gap_unit_m":single.max_support_gap_unit_m,"bundle_gap_unit_m":bundle.max_support_gap_unit_m,"triangles":bundle.triangles,"pbr":true}))
	var baked:=Art._bake_cases(bundle)
	check(baked!=null and baked.get_faces().size()/3==5176 and baked.surface_get_material(0)==mat,"actual one shared baked resource material and all four source LOD triangle sets")
	if baked==null:quit(1);return
	var input:Array=source.lod.surface_get_arrays(0);var output:Array=baked.surface_get_arrays(0)
	var src_ix:PackedInt32Array=input[Mesh.ARRAY_INDEX];var out_ix:PackedInt32Array=output[Mesh.ARRAY_INDEX]
	var exact_vertices:=true;var max_delta:=0.;var tangent_error:=0.
	for i in out_ix.size():
		var tr:Transform3D=bundle.transforms[floori(float(i)/src_ix.size())]
		var si:=src_ix[i%src_ix.size()];var oi:=out_ix[i]
		var expected:Vector3=tr*input[Mesh.ARRAY_VERTEX][si]
		var actual:Vector3=output[Mesh.ARRAY_VERTEX][oi]
		max_delta=maxf(max_delta,expected.distance_to(actual))
		var n:Vector3=output[Mesh.ARRAY_NORMAL][oi]
		var t:=Vector3(output[Mesh.ARRAY_TANGENT][oi*4],output[Mesh.ARRAY_TANGENT][oi*4+1],output[Mesh.ARRAY_TANGENT][oi*4+2])
		var want_n:Vector3=(tr.basis.inverse().transposed()*Vector3(input[Mesh.ARRAY_NORMAL][si])).normalized()
		var want_t:Vector3=(tr.basis*Vector3(input[Mesh.ARRAY_TANGENT][si*4],input[Mesh.ARRAY_TANGENT][si*4+1],input[Mesh.ARRAY_TANGENT][si*4+2])).slide(want_n).normalized()
		tangent_error=maxf(tangent_error,absf(n.dot(t)))
		exact_vertices=exact_vertices and output[Mesh.ARRAY_TEX_UV][oi].distance_to(input[Mesh.ARRAY_TEX_UV][si])<.00001 and n.distance_to(want_n)<.0002 and t.distance_to(want_t)<.0002 and absf(output[Mesh.ARRAY_TANGENT][oi*4+3]-input[Mesh.ARRAY_TANGENT][si*4+3])<.001
	check(exact_vertices and max_delta<.00001 and tangent_error<.0002,"actual baked source positions/UVs and inverse-transpose normal/tangent frame match all source indices")
	print("CRATE_ART_BAKE ",JSON.stringify({"vertices":output[Mesh.ARRAY_VERTEX].size(),"indices":out_ix.size(),"max_position_error_m":max_delta,"max_tangent_normal_dot":tangent_error}))
	var w:=SwissTerrain.new();root.add_child(w)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		w.ponds.append({"center":p,"radius":22.0 if i==3 else 24.0,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var field:=SwissTargetField.new();root.add_child(field);field.configure(w,true)
	var records:Array[String]=[];var eligible:Array[Dictionary]=[];var other:Dictionary={};var noneligible:Dictionary={}
	for k in field.placements:
		for spec:Dictionary in field.placements[k]:
			records.append(JSON.stringify([spec.id,Vector2(spec.position).x,Vector2(spec.position).y,spec.category,spec.mass,spec.radius]))
			if Art.eligible(spec):eligible.append(spec)
			elif other.is_empty() and spec.category=="resort_barrel":other=spec
			elif noneligible.is_empty() and spec.category=="chalet_crate":noneligible=spec
	records.sort();var registry:="\n".join(records).sha256_text()
	check(records.size()==8976 and field.source_count==8976 and registry=="8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8","exact 8976 original DEM registration IDs/radii/masses/positions/categories")
	check(eligible.size()>100 and eligible.size()<records.size()*.25,"deterministic sparse category selection, independent of registration")
	# Actual physical resources and visual cap on real registered bodies,
	# all frozen; no full scene or rendered draw.
	var spawned:Array[RigidBody3D]=[]
	var accepted:=0;var exact:=true
	for i in Art.MAX_LIVE_BUNDLES+1:
		var spec:=eligible[i];var b:=field._spawn(spec);spawned.append(b)
		var expect:=Art.allowed() and i<Art.MAX_LIVE_BUNDLES
		var this_art:bool=check_art(b,spec) if expect else b.get_child(1) is MeshInstance3D and b.get_child(1).mesh is BoxMesh and b.get_child(1).mesh.size==Vector3(spec.radius*1.6,spec.radius*1.25,spec.radius*1.4)
		var this_stock:=check_stock_shape(b,spec) and b.freeze
		if not this_art or not this_stock:print("CAP_DEBUG ",spec.id," art=",this_art," stock=",this_stock)
		exact=exact and this_art and this_stock
		if b.has_node(Art.VISUAL_NAME):accepted+=1
	check(exact and accepted==(16 if Art.allowed() else 0) and Art.live_count(field)==accepted,"real source visuals bounded to 16 local bodies and exact stock collider/mass/freeze/COM/score")
	for b in spawned:b.free()
	var stock:=field._spawn(other)
	check(not stock.has_node(Art.VISUAL_NAME) and check_stock_shape(stock,other),"unrelated resort barrel original visual and collider")
	stock.free()
	stock=field._spawn(noneligible);check(not stock.has_node(Art.VISUAL_NAME) and check_stock_shape(stock,noneligible),"non-selected chalet crate remains old primitive");stock.free()
	# Modeled prep failure, before body construction (not actual missing
	# Web export): no partially installed visual children or physical edits.
	var old_mesh:Mesh=Art._cases_mesh;var old_straps:Mesh=Art._straps;var old_checked:=Art._prepare_checked
	Art._cases_mesh=null;Art._straps=null;Art._prepare_checked=true
	var fall:=field._spawn(eligible[0]);check(not fall.has_node(Art.VISUAL_NAME) and check_stock_shape(fall,eligible[0]) and fall.get_child(1) is MeshInstance3D and fall.get_child(1).mesh is BoxMesh,"modeled unavailable prepared source retains exact original box/art");fall.free()
	Art._cases_mesh=old_mesh;Art._straps=old_straps;Art._prepare_checked=old_checked
	field.visual=false;var invisible:=field._spawn(eligible[0]);check(invisible.get_child_count()==1 and check_stock_shape(invisible,eligible[0]),"existing nonvisual mode creates only original collider");invisible.free();field.visual=true
	print("CRATE_ART_REGISTRY ",JSON.stringify({"registry_sha":registry,"eligible":eligible.size(),"active":Art.allowed(),"installed":accepted,"cap":Art.MAX_LIVE_BUNDLES,"stock_untouched":true}))
	# Same real site picked in each arm, independent of visual flag. Ensure
	# both body and incoming tire remain within one real resident tile.
	var choices:Array[Dictionary]=[]
	for spec in eligible:
		var p:Vector2=spec.position;var pos:=Vector3(p.x,w.height(p.x,p.y),p.y);var tile:=w._chunk_key(pos);var o:=w._chunk_origin(tile)
		if p.x-o.x<25. or p.x-o.x>615. or p.y-o.z<25. or p.y-o.z>615.:continue
		if w.surface_kind(p.x,p.y)=="GRASS" and w.normal_at(p.x,p.y).y>.96:choices.append(spec)
	choices.sort_custom(func(a,b):return w.normal_at(a.position.x,a.position.y).y>w.normal_at(b.position.x,b.position.y).y)
	check(not choices.is_empty(),"real gentle registered Swiss grass site")
	if choices.is_empty():quit(1);return
	var selected:Dictionary=choices[0];var p:Vector2=selected.position
	var pos:=Vector3(p.x,w.height(p.x,p.y),p.y);var tile:=w._chunk_key(pos)
	var coarse:=MeshInstance3D.new();w.add_child(coarse);w.coarse[tile]=coarse;w._activate(tile)
	field.placements.clear();field.placements[tile]=[selected];field.source_count=1;field.sync(pos)
	var target:RigidBody3D=field.live.get(selected.id)
	check(is_instance_valid(target) and w.fine.has(tile) and target.freeze and check_stock_shape(target,selected) and target.has_node(Art.VISUAL_NAME)==Art.allowed(),"actual production streamed native body preserves original collider with selected source visual only")
	if not is_instance_valid(target):quit(1);return
	var initial:=body_record(target)
	for i in 4:field.sync(target.position)
	check(not target.freeze and not target.contact_monitor and target.max_contacts_reported==0,"actual production unpark and original unmonitored target contact settings")
	await physics_frame
	var direct:=PhysicsServer3D.body_get_direct_state(target.get_rid())
	var inertia:Dictionary={"com_local":xyz(direct.center_of_mass_local),"mass":1./direct.inverse_mass,"inverse_inertia":xyz(direct.inverse_inertia),"inverse_tensor":basis_array(direct.inverse_inertia_tensor)}
	for i in 36:await physics_frame
	var before:=body_record(target)
	var stage=Swiss.new();stage.targets=field;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.state="RUNNING";stage.elapsed=.5
	stage.geographic_foley=preload("res://scripts/geographic_foley.gd").new();root.add_child(stage.geographic_foley)
	var tire:=TireDeformableBody.new();var spec:=CareerTireArt.lookup("mini_car")
	tire.mass=float(spec.mass);tire.deformation.configure(spec,0);tire.contact_monitor=true;tire.max_contacts_reported=16;tire.collision_layer=4;tire.collision_mask=1|2;tire.continuous_cd=true
	var cylinder:=CylinderShape3D.new();cylinder.radius=float(spec.radius);cylinder.height=float(spec.width)
	var cs:=CollisionShape3D.new();cs.shape=cylinder;cs.rotation.x=PI/2;tire.add_child(cs)
	var direction:Vector3=Vector3.RIGHT.slide(w.normal_at(p.x,p.y)).normalized()
	var start:=target.position-direction*1.8;start.y=w.height(start.x,start.z)+float(spec.radius)+.015
	var up:=w.normal_at(start.x,start.z);direction=direction.slide(up).normalized()
	var axle:=direction.cross(up).normalized()
	tire.basis=Basis(direction,up,axle);tire.position=start;root.add_child(tire);tire.linear_velocity=direction*9.;tire.angular_velocity=axle*(-9./float(spec.radius))
	var witnesses:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		if hit_body==target:
			stage._solver_target_contact(hit_body,point,incoming,impulse)
			witnesses.append({"point":xyz(point),"incoming":xyz(incoming),"impulse":impulse})
	stage.tire=tire
	var peak:=0.;var min_hull:=INF;var rays:=0;var broken_rays:=0;var old_position:=target.position
	var state:=w.get_world_3d().direct_space_state
	var bounds:=AABB(-target.get_child(0).shape.size*.5,target.get_child(0).shape.size)
	for i in 180:
		await physics_frame
		stage._apply_target_hits();peak=maxf(peak,target.linear_velocity.length())
		for j in 8:
			var q:Vector3=target.transform*bounds.get_endpoint(j)
			min_hull=minf(min_hull,q.y-w.height(q.x,q.z))
		if i%10==0:
			var y:=w.height(target.position.x,target.position.z)
			var origin:=Vector3(target.position.x,y,target.position.z)
			var ray:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.3,origin-Vector3.UP*.3,1);ray.hit_back_faces=false
			var ground:=state.intersect_ray(ray)
			if not ground.is_empty() and absf(float(ground.position.y)-y)<.003 and ground.collider.collision_layer==1 and w.fine.has(tile):rays+=1
			else:broken_rays+=1
	check(not witnesses.is_empty() and stage.physical_hits==1 and stage.ledger.hits.size()==1 and field.struck.has(selected.id) and stage.stage_score==440 and peak>.1 and old_position.distance_to(target.position)>.02,"actual finite Jolt impact, one original distinct ledger credit and displaced body")
	check(min_hull>=-.035 and rays==18 and broken_rays==0,"actual unmonitored stock box terrain support and front-face physical ray evidence")
	check(stage.geographic_foley.target_hits==1 and stage.geographic_foley.last_target_material=="wood","original wood cue untouched")
	print("CRATE_ART_PHYSICS ",JSON.stringify({"id":selected.id,"category":selected.category,"initial":initial,"inertia":inertia,"before":before,"tire_start":xyz(start),"direction":xyz(direction),"witnesses":witnesses,"after":body_record(target),"peak":peak,"distance":old_position.distance_to(target.position),"min_hull":min_hull,"floor_rays":rays,"floor_fail":broken_rays,"score":stage.stage_score,"ledger":stage.ledger.hits,"cue":stage.geographic_foley.last_target_material}))
	tire.everest_target_contact_sink=Callable();tire.queue_free();stage.free()
	print("SWISS_CRATE_SOURCE_ART_QA ",good,"/",good+bad," failures ",bad)
	quit(1 if bad>0 else 0)
