extends SceneTree
# Actual READY scene and visual-stream inspection. No tire reposition, force,
# score, save or physics-source writes. Inspection requests the existing
# streamer at fixed legal geographic points, not a fictional gameplay run.
var checks:=0
var failures:=0
var arm:="stock"
var out:=""
var source_sha:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func key(p:IrishRegionalTerrain,q:Vector2)->Vector2i:return Vector2i(((q-p.minimum)/RegionalTerrainScale.TILE).floor())
func mesh_height(p:IrishRegionalTerrain,meshes:Dictionary,spacings:Dictionary,q:Vector2)->float:
	var k:=key(p,q);var spacing:int=spacings[k]
	var cells:=RegionalTerrainScale.TILE/spacing;var stride:=cells+1
	var origin:=p.minimum+Vector2(k)*RegionalTerrainScale.TILE
	var uv:=(q-origin)/spacing
	var ix:=clampi(floori(uv.x),0,cells-1);var iz:=clampi(floori(uv.y),0,cells-1)
	var u:=uv.x-ix;var v:=uv.y-iz
	var vs:PackedVector3Array=meshes[k]
	var a:float=vs[ix*stride+iz].y;var b:float=vs[(ix+1)*stride+iz].y;var c:float=vs[ix*stride+iz+1].y
	if u+v<=1.:return a+(b-a)*u+(c-a)*v
	var d:float=vs[(ix+1)*stride+iz+1].y
	return d+(c-d)*(1.-u)+(b-d)*(1.-v)
func wet_samples(p:IrishRegionalTerrain)->Array[Array]:
	var points:Array[Array]=[[],[],[],[]]
	for i in p.meadow_pond_sites.size():
		var pond:Dictionary=p.meadow_pond_sites[i]
		var center:Vector2=pond.center;var r:Vector2=pond.radii
		for x in range(floori(center.x-r.x-2),ceili(center.x+r.x+2)+1):
			for z in range(floori(center.y-r.y-2),ceili(center.y+r.y+2)+1):
				if p.meadow_water_site_at(x,z)==i:points[i].append(Vector2(x,z))
	for x in range(120,793,2):
		var center:=IrishRegionalTerrain.MEADOWS.river_center(x)
		for off in range(-9,10):
			var z:=center+off*.5
			if p.meadow_water_site_at(x,z)==3:points[3].append(Vector2(x,z))
	return points
func sample_wet(p:IrishRegionalTerrain,meshes:Dictionary,spacings:Dictionary)->Array:
	var points:=wet_samples(p);var rows:Array=[]
	for i in points.size():
		var visible:=0;var maxerr:=0.;var exact_count:=0
		for q:Vector2 in points[i]:
			var k:=key(p,q)
			if spacings[k]==2:exact_count+=1
			var h:=mesh_height(p,meshes,spacings,q)
			var c:=p.collision_height(q.x,q.y);var level:=p.meadow_water_level(q.x,q.y)
			if h<level-.005:visible+=1
			maxerr=maxf(maxerr,absf(h-c))
		rows.append({"site":i,"count":points[i].size(),"visible":visible,"exact_2m":exact_count,"max_height_error":maxerr})
		if arm=="positive":check(points[i].size()>0 and visible==points[i].size() and exact_count==points[i].size() and maxerr<.0001,"all actual wet sample positions render exact 2m triangulated bed "+str(i))
	return rows
func shape_receipt(stream:RegionalTerrainStream)->Array:
	var out:Array=[]
	for k:Vector2i in stream.fine:
		var s:CollisionShape3D=stream.fine[k].shape
		var b:=s.shape as ConcavePolygonShape3D
		check(b!=null and b.get_faces().size()==38400,"actual original 2m physical collision topology "+str(k))
		out.append({"key":[k.x,k.y],"position":vec(s.position),"faces":sha(b.get_faces().to_byte_array()) if b!=null else "missing"})
	out.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return str(a.key)<str(b.key))
	return out
func native_seams(stream:RegionalTerrainStream)->Dictionary:
	var candidates:Dictionary={}
	for k in stream.coarse:stream._add_edges(k,candidates)
	var wanted:Dictionary={}
	for edge:Vector3i in candidates:
		var k:=Vector2i(edge.x,edge.y);var axis:=Vector2i.RIGHT if edge.z==0 else Vector2i.DOWN
		var other:=k+axis
		if not stream.coarse.has(k) and not stream.coarse.has(other):continue
		var a:=stream._visual_spacing(k);var b:=stream._visual_spacing(other)
		if a!=b:wanted[edge]=Vector2i(a,b)
	# Stock reconciles all edges touching fine; in positive all static
	# coarse-to-coarse and boundary candidates are included as well.
	check(wanted==stream.seam_signatures,"actual canonical seam signatures for every unequal edge")
	var bad:=0;var total_triangles:=0;var max_gap:=0.
	for edge:Vector3i in wanted:
		var k:=Vector2i(edge.x,edge.y);var axis:=Vector2i.RIGHT if edge.z==0 else Vector2i.DOWN
		var origin:=stream.profile.minimum+Vector2(k+axis)*RegionalTerrainScale.TILE
		var along:=Vector2.DOWN if edge.z==0 else Vector2.RIGHT
		var pair:Vector2i=wanted[edge]
		var expected:=RegionalLodSeam.edge_geometry(stream.profile,origin,along,pair.x,pair.y)
		max_gap=maxf(max_gap,float(expected.max_gap_m))
		var node:MeshInstance3D=stream.seam_nodes.get(edge)
		if expected.vertices.is_empty():
			if node!=null:bad+=1
		elif node==null:bad+=1
		else:
			var ar:=node.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
			total_triangles+=ids.size()/3
			if verts!=expected.vertices or ids!=expected.indices:bad+=1
	check(bad==0,"actual seam strips exactly fill source edge differences")
	return {"edges":wanted.size(),"mesh_nodes":stream.seam_nodes.size(),"triangles":total_triangles,"max_gap_before_fill":max_gap,"bad":bad}
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--lod-arm="):arm=a.trim_prefix("--lod-arm=")
		if a.begins_with("--source-sha="):source_sha=a.trim_prefix("--source-sha=")
	if out.is_empty() or arm not in ["stock","positive","negative"]:quit(2);return
	var native:=DisplayServer.get_name()!="headless";var started:=Time.get_ticks_usec()
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g);current_scene=g
	for i in 12:await physics_frame
	var world:=g.world as MountainWorld;var stream:=world.regional_stream as RegionalTerrainStream
	var p:=world.regional_profile as IrishRegionalTerrain
	check(g.state=="READY" and world.biome==0 and p!=null and p.rolling_meadows_active and stream!=null,"real ready authored Irish rolling-water scene")
	if p==null or stream==null:quit(2);return
	var ready_ms:=float(Time.get_ticks_usec()-started)/1000.
	var positive:=arm=="positive"
	check((not stream.irish_visual_spacings.is_empty())==positive and ExperimentalFeatures.runtime_requested(&"irish_meadow_render_lod_review")==positive,"actual default/positive/negative visual backend")
	check(stream.coarse.size()==54 and p.fine_spacing_m==2 and p.coarse_spacing_m==16 and not p.dense_geometry,"actual original physical profile and all base tiles")
	var meshes:Dictionary={};var spacings:Dictionary={};var v_count:=0;var t_count:=0;var bad:=0
	if native:
		for k:Vector2i in stream.coarse:
			var node:MeshInstance3D=stream.coarse[k]
			var s:int=stream.irish_visual_spacings.get(k,p.coarse_spacing_m)
			var ar:=node.mesh.surface_get_arrays(0);var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
			var cells:=RegionalTerrainScale.TILE/s
			if vs.size()!=(cells+1)*(cells+1) or ids!=stream._indices(cells):bad+=1
			var o:=p.minimum+Vector2(k)*RegionalTerrainScale.TILE
			for v in vs:
				if absf(v.y-p.height(o.x+v.x,o.y+v.z))>.0001:bad+=1
			v_count+=vs.size();t_count+=ids.size()/3;meshes[k]=vs;spacings[k]=s
		check(bad==0 and v_count==(139574 if positive else 6534) and t_count==(268800 if positive else 10800),"actual full map mesh topology, all true source vertices")
	var wet:Array=sample_wet(p,meshes,spacings) if native else []
	var visits:Array=[]
	var seam_stats:Array=[]
	var base_plan:=stream.irish_visual_spacings.duplicate()
	# Exercise actual stream residency in source world with unchanged
	# camera/player/score; fixed legal geographic readback, not a run.
	for q in [Vector2(-12,0),Vector2(130,-50),Vector2(260,-70),Vector2(642,165),Vector2(800,65),Vector2(-12,0)]:
		var v:=Vector3(q.x,p.height(q.x,q.y),q.y)
		stream.sync(v,Vector3.ZERO)
		visits.append({"point":[q.x,q.y],"physical":shape_receipt(stream)})
		check(stream.irish_visual_spacings==base_plan,"static visual plan unchanged by physical stream residency")
		if native:
			var visibility:=true
			for k in stream.coarse:visibility=visibility and stream.coarse[k].visible!=stream.fine.has(k)
			check(visibility,"actual coarse visibility and fine replacement are exclusive")
			seam_stats.append(native_seams(stream))
	check(g.tire.freeze and g.stage_score==0 and g.career_hits.hits.is_empty(),"no launch or score mutation")
	var receipt:Dictionary={"source":source_sha,"arm":arm,"native":native,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"checks":checks,"failures":failures,"ready_ms":ready_ms,"vertices":v_count,"triangles":t_count,"wet":wet,"visits":visits,"seams":seam_stats,"stream":stream.snapshot()}
	DirAccess.make_dir_recursive_absolute(out)
	var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE);f.store_string(JSON.stringify(receipt));f.close()
	print("IRISH VISUAL LOD QA ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
