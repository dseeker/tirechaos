extends SceneTree
# Real packed archive/subject-streaming and worker source-path checks, not a full stage.
const Detail=preload("res://scripts/swiss/swiss_survey_detail.gd")
const Worker=preload("res://scripts/swiss/swiss_survey_patch_builder.gd")
const DEM=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func _jolt_patch(payload:Dictionary,origin:Vector2)->void:
	# Same actual worker faces installed as the gameplay collision groups,
	# independently in a single bounded patch, no complete scene build.
	var bodies:Array[StaticBody3D]=[]
	for kind in payload.faces:
		var b:=StaticBody3D.new();b.position=Vector3(origin.x,0,origin.y);b.collision_layer=1;b.collision_mask=0
		b.set_meta("surface_kind",kind)
		var c:=CollisionShape3D.new();var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(payload.faces[kind]);c.shape=shape;b.add_child(c);root.add_child(b);bodies.append(b)
	for tick in 3:await physics_frame
	var max_error:=0.;var count:=0
	for xy in [Vector2i(1,1),Vector2i(19,31),Vector2i(40,40),Vector2i(79,79)]:
		var v:Vector3=payload.vertices[xy.y*81+xy.x]
		var p:=Vector3(origin.x+v.x,v.y,origin.y+v.z)
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*50.,p-Vector3.UP*50.,1)
		var hit:Dictionary=bodies[0].get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():continue
		count+=1;var q:Vector3=hit.position;max_error=maxf(max_error,absf(q.y-p.y))
	print("ACTUAL NEW FULL-SOURCE JOLT RAYS ",count,"/4 max_height_error_m=",max_error)
	_check(count==4,"actual isolated Jolt rays contact interior and feathered additional2m patch")
	_check(max_error<.01,"actual Jolt collision agrees with exact emitted2m mesh heights within1cm")
	for b in bodies:b.queue_free()
	for tick in 2:await physics_frame
func _run()->void:
	var baseline=Detail.new()
	_check(not baseline.configure_full_coverage(false),"default mode is original pilot")
	_check(baseline._has_source(Vector2i(16,24)) and not baseline._has_source(Vector2i(0,0)),"original existing pilot/outer source routing unchanged")
	var full=Detail.new()
	var enabled:bool=full.configure_full_coverage(true)
	var required:bool="--require-full-swiss-archive" in OS.get_cmdline_user_args()
	if not enabled:
		_check(not required,"missing or partial archive cannot claim full source coverage")
		_check(full._has_source(Vector2i(16,24)) and not full._has_source(Vector2i(0,0)),"incomplete fallback remains original pilot")
		print("SWISS FULL 2M ARCHIVE QA ",checks," assertions, ",failed," failures; archive not enabled")
		quit(failed);return
	var available:=0
	for z in 16:
		for x in 16:available+=int(full._has_source(Vector2i(x*4,z*4)))
	_check(available==256,"all256 full-region 2m source chunks available")
	_check(full._path(Vector2i(4,6))==baseline._path(Vector2i(4,6)) and full._path(Vector2i.ZERO).begins_with(Detail.FULL_FOLDER),"old42 pilot paths preserved; newly covered tiles route only to separate archive")
	_check(not full._has_source(Vector2i(-1,0)) and not full._has_source(Vector2i(0,64)),"actual map bounds remain unchanged")
	for p:Vector2 in [Vector2(-4800,-5120),Vector2(5000,-5100),Vector2(-4800,4700),Vector2(5050,4700),Vector2(0,0)]:
		full.update(Vector3(p.x,0,p.y),Vector3(10,0,10))
		_check(full.active.size()>0 and full.active.size()<=10 and full.cache.size()<=5,"actual bounded physical-ring/cache source streaming at "+str(p))
	_check(full.snapshot().full_coverage_enabled and full.peak_active<=10,"whole-map availability still bounded active physical detail")
	var key:=Vector2i(1,1)
	var path:String=full._path(full.chunk_at(key))
	var job:Dictionary={"key":key,"base":DEM.elevation_m,"ponds":[],"source_path":path,"residual":PackedByteArray()}
	var a:Dictionary=Worker.new().build(job)
	_check(bool(a.get("valid",false)),"actual worker loads an additional native2m source file via frozen path")
	if bool(a.get("valid",false)):
		var data:=FileAccess.get_file_as_bytes(path).decompress(Detail.PACKED_BYTES,FileAccess.COMPRESSION_DEFLATE)
		job.residual=data
		var b:Dictionary=Worker.new().build(job)
		_check(bool(b.get("valid",false)) and a.heights==b.heights and a.vertices==b.vertices and a.indices==b.indices and a.faces==b.faces,"prefetch source-path and cached residual yield byte-identical actual physical mesh and groups")
		var p:Vector2=full.micro_origin(key)+Vector2(80,80)
		var g:Vector2=(p-Detail.ORIGIN)/2.
		var ix:=roundi(g.x);var iz:=roundi(g.y)
		var expected:float=DEM.height(p.x,p.y)+float(data.decode_s16((iz*321+ix)*2))*.01
		var center:Vector3=a.vertices[40*81+40]
		_check(absf(center.y-expected)<.001 and a.indices.size()==80*80*6,"actual full-source interior vertex is exact quantized2m source, same mesh dimensions")
		var edge:Vector3=a.vertices[0]
		var o:Vector2=full.micro_origin(key)
		_check(absf(edge.y-DEM.height(o.x,o.y))<.001,"actual boundary feather still seats on existing physical triangle")
		await _jolt_patch(a,o)
	_check(full.configure_full_coverage(false) and full.full_coverage_enabled,"cannot switch live streamed source under active tire")
	print("SWISS FULL 2M ARCHIVE QA ",checks," assertions, ",failed," failures; source available")
	quit(failed)
