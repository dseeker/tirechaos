extends SceneTree
# Isolated actual source prototype only: no game scene/world/physics, no native raster.
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures.append(msg);push_error(msg)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var requested:=ExperimentalFeatures.runtime_requested(IrishDingleCExteriorHedge.ID)
	var expect:=args.has("--expect-exterior-hedges")
	var corrupt:=args.has("--expect-invalid-exterior-source")
	var profile:=IrishDingleCoherentTerrain.new();profile.configure(0)
	check(profile.actual_dingle_c_active and profile.source_apron_sha==IrishDingleCoherentTerrain.APRON_SHA,"actual native C apron profile")
	check(not IrishDingleCExteriorHedge.allowed(profile,false),"integration policy rejects uninstalled wide geometry")
	check(IrishDingleCExteriorHedge.allowed(profile,true)==(expect or corrupt),"actual source registry/asset support; installed-wide Boolean policy only, not a native backend claim")
	check(not IrishDingleCExteriorHedge.eligible_root(Vector2.ZERO) and not IrishDingleCExteriorHedge.eligible_root(Vector2(1300,0)) and not IrishDingleCExteriorHedge.eligible_root(Vector2(-1360,-900)),"no physically reachable or outer seam root")
	check(IrishDingleCExteriorHedge.eligible_root(Vector2(-300,0)) and IrishDingleCExteriorHedge.eligible_root(Vector2(0,-700)),"source geographic external test roots")
	var node:=IrishDingleCExteriorHedge.new()
	var start:=Time.get_ticks_usec()
	var configured:=node.configure(profile,IrishDingleCExteriorHedge.allowed(profile,true))
	var setup_usec:=Time.get_ticks_usec()-start
	if corrupt:
		check(requested and not configured and not node.source_ok and node.receipts.is_empty() and node.get_child_count()==0 and not node.is_inside_tree(),"actual corrupt source fails before any renderer tree insertion")
		check(not node.failure.is_empty(),"actual hash rejection failure receipt")
		print(JSON.stringify({"checks":checks,"errors":failures,"actual_failure":node.failure,"actual_children":node.get_child_count(),"actual_source_ok":node.source_ok,"scope":"actual isolated corrupted packet with source requested, no scene insertion"}))
		node.free();quit(0 if failures.is_empty() else 1);return
	check(configured,"actual source setup before scene insertion")
	check(not node.is_inside_tree(),"actual geometry completed off-tree before render insertion")
	if node.source_ok:root.add_child(node)
	check(requested==expect and node.source_ok==expect,"actual requested/negative precedence")
	var actual:=node.receipts.duplicate(true)
	var vertices:=0;var triangles:=0;var invalid:=0;var body_count:=0;var min_physical:=INF;var min_apron:=INF
	for child in node.get_children():
		if child is PhysicsBody3D:body_count+=1
		if not child is MeshInstance3D:invalid+=1;continue
		var m:=child as MeshInstance3D
		if m.mesh==null or m.mesh.get_surface_count()!=1:invalid+=1;continue
		if m.visibility_range_begin!=0 or m.visibility_range_end!=0:invalid+=1
		var mat:=m.mesh.surface_get_material(0) as StandardMaterial3D
		if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or mat.albedo_texture==null or mat.cull_mode!=BaseMaterial3D.CULL_DISABLED:invalid+=1
		var arrays:=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT];var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		if tangents.size()!=vv.size()*4 or uvs.size()!=vv.size():invalid+=1
		var box:=m.mesh.get_aabb().grow(.0001)
		vertices+=vv.size();triangles+=int(index.size()/3)
		for v in vv:
			var p:=Vector2(v.x+m.position.x,v.z+m.position.z)
			if not v.is_finite() or not box.has_point(v):invalid+=1
			min_physical=minf(min_physical,IrishDingleCExteriorHedge.physical_margin(p))
			min_apron=minf(min_apron,IrishDingleCExteriorHedge.apron_margin(p))
	check(body_count==0 and invalid==0,"actual scene tree has no bodies and valid source masked indexed mesh/tangent/AABB data")
	if expect:
		check(int(actual.get("actual_segments",0))==27415 and int(actual.get("actual_source_oids",0))==163,"all exact source certified segments and official OID identities")
		check(triangles==438640 and triangles==int(actual.get("actual_triangles",0)) and vertices==int(actual.get("actual_vertices",0)),"actual ArrayMesh geometry exact triangle budget")
		check(node.get_child_count()==int(actual.get("actual_tiles",0)) and node.get_child_count()>100,"actual independent tile AABB mesh batches")
		check(min_physical>=64 and min_apron>=64 and float(actual.get("max_footprint",999))<=.651,"actual every real mesh vertex outside complete physical/seam exclusion")
		check(float(actual.get("max_source_seat_error",999))<.001,"actual exact source terrain seat")
		check(float(actual.get("source_alpha_fraction",0))>.20 and float(actual.get("source_alpha_fraction",0))<.31 and bool(actual.get("actual_source_leaf_normal",false)),"actual original source alpha leaf texture/normal, no opaque fill")
		check(not bool(actual.get("distance_cull",true)),"AABB/frustum batches, no distance removal or visible root reduction")
	else:
		check(node.get_child_count()==0 and actual.is_empty() and vertices==0 and triangles==0,"stock/explicit negative adds no scenery or source data")
	print(JSON.stringify({"checks":checks,"errors":failures,"actual":actual,"actual_vertices":vertices,"actual_triangles":triangles,"actual_body_count":body_count,"independent_invalid_vertices_or_tiles":invalid,"actual_min_physical_margin":min_physical if expect else 0.0,"actual_min_apron_margin":min_apron if expect else 0.0,"setup_usec":setup_usec,"scope":"actual isolated imported masked source material and source geographic mesh/AABB data plus source registry policy (wide backend Boolean input only), no native raster, real game, collider/tire/score or GPU performance claim"}))
	if node.is_inside_tree():node.queue_free()
	else:node.free()
	quit(0 if failures.is_empty() else 1)
