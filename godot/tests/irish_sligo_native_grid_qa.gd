extends SceneTree
# Isolated actual native source/mesh/Jolt ray qualification, never a game run.
var checks:=0
var failures:=0
var rays:Array[Dictionary]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1;printerr("FAIL "+label)
	else:print("PASS "+label)
func _initialize()->void:
	call_deferred("_main")
func _main()->void:
	if OS.get_environment("SLIGO_NATIVE_QA_ISOLATED")!="1" or not "sligo-native-qa" in OS.get_environment("XDG_DATA_HOME"):
		printerr("isolated disposable native QA only");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var pack:=OS.get_environment("SLIGO_NATIVE_QA_PACK")
	if pack.is_empty():pack=IrishSligoNativeGrid.ROOT
	var source:=IrishSligoNativeGrid.new()
	if "--no-irish-sligo-native-free-review" in args or not "--irish-sligo-native-free-review" in args:
		check(not IrishSligoNativeGrid.requested(),"stock/negative explicit native review unavailable")
		check(not source.configure(true,pack) and not source.loaded and source.verified_tiles==0,"stock/negative never reads source tiles")
		_finish(source,{})
		return
	check(Engine.physics_ticks_per_second==120,"ordinary project physics rate unchanged")
	check(not source.configure(false,pack) and source.verified_tiles==0,"non-recordless request never reads data")
	var ok:=source.configure(true,pack)
	check(ok,"exact source manifest and launch tile verified")
	if not ok:
		printerr(source.fault);_finish(source,{});return
	var launch:=source.position_at_post(740,2940)
	check(launch==Vector3(-12.0,209.63999938964844,0.0) and source.class_post(740,2940)==13,"original launch native post and real landcover")
	var bounds:=source.bounds()
	check(absf(bounds.position.x+751.9919412622995)<.0002 and absf(bounds.position.y+2940.033559404808)<.0003 and absf(bounds.end.x-1487.9836647208774)<.0003 and absf(bounds.end.y-1700.0194050980183)<.0003,"source affine extent, no metre-grid resample")
	check(is_nan(source.height_at(bounds.position.x-1.0,0.0)) and source.class_at(bounds.position.x-1.0,0.0)==0,"outside source not fabricated")
	var k:=Vector2i(4,18)
	var builder:=IrishSligoNativeMesh.new()
	var a:=source.tile(k);var b:=source.tile(k+Vector2i(1,0));var c:=source.tile(k+Vector2i(0,1))
	var seams_exact:=true
	for row in 161:
		var right:=row*161+160;var left:=row*161
		seams_exact=seams_exact and a.height[right]==b.height[left] and a["class"][right]==b["class"][left]
	for col in 161:
		seams_exact=seams_exact and a.height[160*161+col]==c.height[col] and a["class"][160*161+col]==c["class"][col]
	check(seams_exact,"322 original shared endpoint heights and classes exact")
	var ma:=builder.build(source,k);var mb:=builder.build(source,k+Vector2i(1,0));var mc:=builder.build(source,k+Vector2i(0,1));var coarse:=builder.build(source,k,16)
	check(ma!=null and mb!=null and mc!=null and coarse!=null,"actual native fine and coarse ArrayMesh resources")
	if ma==null or mb==null or mc==null or coarse==null:
		_finish(source,{});return
	var aa:=ma.surface_get_arrays(0);var bb:=mb.surface_get_arrays(0);var cc:=mc.surface_get_arrays(0);var dd:=coarse.surface_get_arrays(0)
	check(aa[Mesh.ARRAY_VERTEX].size()==25921 and aa[Mesh.ARRAY_INDEX].size()==153600,"actual fine 25921 measured vertices and 51200 triangles")
	var mesh_seams:=true
	for row in 161:
		var i:=row*161+160;var j:=row*161
		mesh_seams=mesh_seams and aa[Mesh.ARRAY_VERTEX][i]==bb[Mesh.ARRAY_VERTEX][j] and aa[Mesh.ARRAY_NORMAL][i]==bb[Mesh.ARRAY_NORMAL][j] and aa[Mesh.ARRAY_TEX_UV2][i]==bb[Mesh.ARRAY_TEX_UV2][j]
	for col in 161:
		mesh_seams=mesh_seams and aa[Mesh.ARRAY_VERTEX][160*161+col]==cc[Mesh.ARRAY_VERTEX][col] and aa[Mesh.ARRAY_NORMAL][160*161+col]==cc[Mesh.ARRAY_NORMAL][col]
	check(mesh_seams,"actual adjacent fine mesh coordinates/normals exact")
	var coarse_vertices:Dictionary={}
	for p in dd[Mesh.ARRAY_VERTEX]:coarse_vertices[p]=true
	var full_border:=true
	for n in 161:
		for i in [n,160*161+n,n*161,n*161+160]:full_border=full_border and coarse_vertices.has(aa[Mesh.ARRAY_VERTEX][i])
	check(full_border and dd[Mesh.ARRAY_INDEX].size()<aa[Mesh.ARRAY_INDEX].size(),"actual coarse mesh preserves all measured fine border vertices")
	ma=null;mb=null;mc=null;coarse=null;builder=null
	aa.clear();bb.clear();cc.clear();dd.clear();coarse_vertices.clear()
	var world:=Node3D.new();root.add_child(world)
	var stream:=IrishSligoNativeStream.new();world.add_child(stream)
	check(stream.configure(source,null,false) and stream.fine.size()==9,"actual identity native collision window nine tiles")
	if not stream.stream_ready:
		printerr(stream.fault);world.free();_finish(source,{});return
	await physics_frame
	await physics_frame
	var max_error:=0.0;var all_hits:=true
	for j in range(2890,3001,11):
		for i in [700,715,739,740,750,799,800,801]:
			var p:=source.position_at_post(i,j)
			var q:=Vector2(p.x+.27,p.z+.36)
			var expected:=source.height_at(q.x,q.y)
			var query:=PhysicsRayQueryParameters3D.create(Vector3(q.x,expected+40.0,q.y),Vector3(q.x,expected-40.0,q.y),1)
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty():
				all_hits=false;rays.append({"source":[q.x,q.y,expected],"hit":false});continue
			var error:=absf(float(hit.position.y)-expected)
			max_error=maxf(max_error,error)
			var collider:Node=hit.collider
			all_hits=all_hits and collider!=null and collider.name=="NativeTerrainCollision" and collider.get_parent().get_parent()==stream and error<=.002
			rays.append({"source":[q.x,q.y,expected],"actual_y":hit.position.y,"absolute_error_m":error,"collider":String(collider.get_parent().name)})
	check(all_hits and rays.size()==88,"88 actual Jolt source rays across measured fine tile boundary, <=2mm")
	var next:=source.position_at_post(940,3200)
	check(stream.sync_subject(next,Vector3(14.0,0.0,18.0)) and stream.fine.size()<=12 and stream.fine_builds>9,"actual bounded native collision window repositions")
	await physics_frame
	await physics_frame
	var query:=PhysicsRayQueryParameters3D.create(next+Vector3.UP*40.0,next-Vector3.UP*40.0,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and absf(float(hit.position.y)-next.y)<=.002,"actual new native collision tile supports original measured post")
	check(not stream.sync_subject(Vector3(bounds.end.x+10.0,200.0,0.0),Vector3.ZERO),"outside measured boundary fails closed")
	check(source.loaded and source.peak_tiles<=25 and source.peak_shards<=4 and stream.peak_fine<=12,"bounded source caches and fine tile window")
	var receipt:=stream.receipt();receipt["max_ray_error_m"]=max_error
	world.free()
	_finish(source,receipt)
func _finish(source:IrishSligoNativeGrid,stream:Dictionary)->void:
	var report:Dictionary={"checks":checks,"failures":failures,"source":source.receipt(),"stream":stream,"actual_ray_rows":rays,"gameplay_qualified":false,"actual_raster_qualified":false}
	var file:=FileAccess.open("user://sligo-native-grid-witness.json",FileAccess.WRITE)
	if file==null:
		printerr("missing witness write");quit(2);return
	file.store_string(JSON.stringify(report));file.close()
	print("SLIGO_NATIVE_GRID_RESULT ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
