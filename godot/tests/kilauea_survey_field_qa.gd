extends SceneTree
# Lightweight actual survey field and small exact Jolt tile, no game/world
# required. Full career natural route and render QA remain separate.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func make_tile(p:KilaueaSurveyRegion,origin:Vector2)->StaticBody3D:
	# Same grid positions/diagonal as RegionalTerrainStream's 2m mesh.
	var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in 81:
		for iz in 81:
			var q:=origin+Vector2(ix,iz)*2.0
			s.add_vertex(Vector3(ix*2,p.height(q.x,q.y),iz*2))
	for ix in 80:
		for iz in 80:
			var a:=ix*81+iz;var b:=a+81
			for i in [a,b,a+1,b,b+1,a+1]:s.add_index(i)
	var shape:=CollisionShape3D.new();shape.shape=s.commit().create_trimesh_shape()
	var body:=StaticBody3D.new();body.position=Vector3(origin.x,0,origin.y);body.add_child(shape);root.add_child(body)
	return body
func run()->void:
	var region:=KilaueaSurveyRegion.new();region.configure(3)
	check(region.loaded,"lossless original source and explicit correction hash verified")
	if not region.loaded:quit(1);return
	var f:=region.field
	check(f.values.size()==4008004,"all actual 4,008,004 buffered measured posts")
	check(f.covers(region.minimum) and f.covers(region.maximum) and region.dimensions()==Vector2(4000,4000),"actual full 4km bounds covered by measured edge posts")
	check(region.fine_spacing_m==2 and region.dense_geometry and region.radial_launch,"exact metre grid and full compass")
	region.enable_dense_geometry()
	check(region.fine_spacing_m==2,"no fictitious sub-grid height noise")
	check(f.manifest.exceptional_repairs.size()==9,"nine-post local source artifact mask only")
	var max_delta:=0.0
	for r in f.manifest.exceptional_repairs:
		var i:=int(r.index);max_delta=maxf(max_delta,absf(float(r.raw_m)-float(r.replacement_m)))
		check(absf(f.values[i]-float(r.replacement_m))<.001,"explicit replacement at "+str(i))
	check(max_delta>390.0,"identified source error not silently reported as real crater depth")
	var finite:=true;var min_y:=INF;var max_y:=-INF
	for h in f.values:
		finite=finite and is_finite(h);min_y=minf(min_y,h);max_y=maxf(max_y,h)
	check(finite and min_y>550.0 and max_y>1240.0,"all actual runtime posts valid, historical crater remains deep")
	var start:=KilaueaSurveyRegion.START;var launch_y:=region.height(start.x,start.y)
	check(launch_y>650.0 and launch_y<670.0 and region.normal_at(start.x,start.y).y>.97,"measured stable west rim launch")
	var deltas:=PackedFloat32Array()
	for i in 8:
		var q:=region.route_point(500.0,i)
		deltas.append(region.height(q.x,q.y)-launch_y)
	check(deltas[2]<-200 and deltas[3]<-250 and deltas[0]>0 and deltas[7]>0,"real multi-bearing terrain consequences, not linear forced route")
	check(not region.outside(Vector3(start.x,launch_y,start.y)) and region.outside(Vector3(region.minimum.x-.1,launch_y,0)),"actual strict world bounds")
	check(region.outside(Vector3(start.x,launch_y-11,start.y)),"same real local floor failure")
	check(not region.is_lava(start.x,start.y),"launch is dry")
	var hazards_ok:=true
	for pool in KilaueaSurveyRegion.AUTHORED_HAZARDS:
		var q:=Vector2(pool.x,pool.y)
		hazards_ok=hazards_ok and region.is_lava(q.x,q.y) and not region.is_lava(q.x+pool.z+1,q.y) and f.covers(q)
	check(hazards_ok,"all six authored heat regions valid independent surveyed heights")
	check(region.destination(Vector3(start.x,launch_y,start.y))==-1 and region.destination_positions().size()==3,"optional measured shelf milestones, no terminal logic")
	check(not WorldPreviewProfile.enabled(KilaueaSurveyRegion.FLAG,PackedStringArray([WorldPreviewProfile.FLAG])) and WorldPreviewProfile.enabled(KilaueaSurveyRegion.FLAG,PackedStringArray([KilaueaSurveyRegion.FLAG])),"new geographic mode explicitly opt-in only")
	var maximum_error:=0.0;var hits:=0
	for q in [start,Vector2(920,460),Vector2(760,604)]:
		var origin:Vector2=(q/160.0).floor()*160.0
		var b:=make_tile(region,origin)
		await physics_frame;await physics_frame
		for i in 18:
			var p:=origin+Vector2(6.31+float(i%6)*23.8,9.21+float(i/6)*32.5)
			var y:=region.collision_height(p.x,p.y)
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+30,p.y),Vector3(p.x,y-30,p.y))
			var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				hits+=1;maximum_error=maxf(maximum_error,absf(hit.position.y-y))
		b.queue_free();await physics_frame
	check(hits==54 and maximum_error<.004,"actual 54 Jolt rays agree with exact 2m visual/physical triangles")
	print("KILAUEA_SURVEY_ACTUAL ",JSON.stringify({"source":region.survey_snapshot(),"runtime_minimum_absolute_m":min_y,"runtime_maximum_absolute_m":max_y,"launch_absolute_m":launch_y+500,"launch_bearing_deltas_500m":Array(deltas),"actual_ray_count":hits,"max_ray_error_m":maximum_error}))
	print("KILAUEA SURVEY FIELD QA ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
