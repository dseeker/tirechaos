extends Node
## Explicit headless native-packaged smoke witness. No scores, profile writes,
## downloads, or gameplay/world mutations. Real packed resource reads, real
## production worker faces, actual Jolt ray contact. Never invoked by Web.
const Detail=preload("res://scripts/swiss/swiss_survey_detail.gd")
const Worker=preload("res://scripts/swiss/swiss_survey_patch_builder.gd")
const DEM=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
var failures:=0
var checks:=0
func require(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var requested:=WorldPreviewProfile.enabled("--swiss-survey-detail-full")
	var data=Detail.new()
	var active:bool=data.configure_full_coverage(requested)
	require(not OS.has_feature("web"),"native runtime only")
	require(FileAccess.get_sha256(Detail.FULL_MANIFEST)==Detail.FULL_MANIFEST_SHA,"exact full 2m native manifest physically present in PCK")
	require(data._path(Vector2i(4,6)).begins_with(Detail.FOLDER),"original pilot paths remain unchanged")
	require(active==requested,"explicit opt-in controls actual full source activation; default remains pilot")
	if not requested:
		require(not data._has_source(Vector2i.ZERO) and not data.snapshot().full_coverage_enabled,"native bundled archive does not alter baseline physics")
	elif active:
		var available:=0
		for z in 16:
			for x in 16:available+=int(data._has_source(Vector2i(x*4,z*4)))
		require(available==256,"all 256 exact source chunks accessible from native package")
		for p:Vector2 in [Vector2(-4800,-5120),Vector2(5000,-5100),Vector2(-4800,4700),Vector2(5050,4700),Vector2(0,0)]:
			data.update(Vector3(p.x,0,p.y),Vector3(10,0,10))
			require(data.active.size()>0 and data.active.size()<=10 and data.cache.size()<=5,"bounded full-region physical source streaming "+str(p))
		var key:=Vector2i(1,1)
		var path:String=data._path(data.chunk_at(key))
		require(path.begins_with(Detail.FULL_FOLDER),"newly covered source tile read from packaged full archive, not original pilot")
		var job:Dictionary={"key":key,"base":DEM.elevation_m,"ponds":[],"source_path":path,"residual":PackedByteArray()}
		var payload:Dictionary=Worker.new().build(job)
		require(bool(payload.get("valid",false)),"actual runtime worker loads native full-source mesh")
		if bool(payload.get("valid",false)):
			var origin:Vector2=data.micro_origin(key)
			var bodies:Array[StaticBody3D]=[]
			for kind in payload.faces:
				var body:=StaticBody3D.new();body.position=Vector3(origin.x,0,origin.y);body.collision_layer=1;body.collision_mask=0
				var shape:=ConcavePolygonShape3D.new();shape.set_faces(payload.faces[kind])
				var collider:=CollisionShape3D.new();collider.shape=shape;body.add_child(collider);add_child(body);bodies.append(body)
			for tick in 3:await get_tree().physics_frame
			var hits:=0;var max_error:=0.
			for xy in [Vector2i(1,1),Vector2i(19,31),Vector2i(40,40),Vector2i(79,79)]:
				var vertex:Vector3=payload.vertices[xy.y*81+xy.x]
				var point:=Vector3(origin.x+vertex.x,vertex.y,origin.y+vertex.z)
				var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*50.,point-Vector3.UP*50.,1)
				var hit:Dictionary=bodies[0].get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():hits+=1;max_error=maxf(max_error,absf(hit.position.y-point.y))
			require(hits==4 and max_error<.01 and str(ProjectSettings.get_setting("physics/3d/physics_engine")).contains("Jolt"),"actual Jolt collision agrees with packaged 2m worker geometry")
			print("PACKAGED_SWISS_2M_JOLT_RAYS ",hits,"/4 max_height_error_m=",max_error)
	print("PACKAGED_SWISS_2M_WITNESS ",JSON.stringify({"requested":requested,"enabled":active,"native_export":OS.has_feature(WorldPreviewProfile.NATIVE_RELEASE_FEATURE),"source":data.snapshot(),"assertions":checks,"failures":failures}))
	get_tree().quit(failures)
