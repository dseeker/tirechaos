extends SceneTree
## Genuine original source normals vs legacy smoothed 5m normal field.
## Pure source/resource proof; no artificial height, light or contact.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func measured(p:HighlandSurveyTerrain,q:Vector2)->Vector3:
	return Vector3(p.height(q.x-1.25,q.y)-p.height(q.x+1.25,q.y),2.5,p.height(q.x,q.y-1.25)-p.height(q.x,q.y+1.25)).normalized()
func deg(a:Vector3,b:Vector3)->float:return rad_to_deg(acos(clampf(a.dot(b),-1.,1.)))
func pct(a:Array[float],q:float)->float:
	a.sort();return a[mini(a.size()-1,roundi(float(a.size()-1)*q))]
func run()->void:
	var p:=HighlandSurveyTerrain.new();p.configure(1)
	var plan:=HighlandSurveyCliffDetail.plan(p);var art:=HighlandSurveyArt.new()
	check(p.loaded and not plan.is_empty() and art.configure(p) and art.observed,"actual exact measured source, source adaptive tile plan and verified observed art")
	if not p.loaded or plan.is_empty() or not art.observed:quit(2);return
	var legacy:=art.material(false);var candidate:=legacy.duplicate() as ShaderMaterial;candidate.set_shader_parameter("measured_cliff_normals",true)
	check(legacy.get_shader_parameter("measured_cliff_normals")==false and candidate.get_shader_parameter("measured_cliff_normals")==true,"real shader resource opt-in; legacy default unaffected")
	var stream:=RegionalTerrainStream.new();stream.profile=p;stream.survey_cliff_spacings=plan.spacings
	for spacing in [2,4]:
		var chosen:=Vector2i(-1,-1);var error:=-1.
		for k:Vector2i in plan.rows:
			if int(plan.spacings[k])!=spacing:continue
			var e:=float(plan.rows[k].p95_height_error_m["8"])
			if e>error:chosen=k;error=e
		var mesh:=stream._survey_visual_mesh(chosen,spacing);var data:=mesh.surface_get_arrays(0);var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL];var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var origin:=p.minimum+Vector2(chosen)*160.;var vertex_max:=0.;var old_errors:Array[float]=[];var new_errors:Array[float]=[]
		for i in vertices.size():
			var v:=vertices[i];vertex_max=maxf(vertex_max,deg(normals[i],measured(p,origin+Vector2(v.x,v.z))))
		# True triangle-center interpolated mesh normal vs original measured
		# source gradient and decoded actual old smoothed 5m normal raster.
		for i in range(0,indices.size(),3):
			var a:=indices[i];var b:=indices[i+1];var c:=indices[i+2];var v:Vector3=(vertices[a]+vertices[b]+vertices[c])/3.
			if minf(minf(v.x,160.-v.x),minf(v.z,160.-v.z))<4.:continue
			var q:=origin+Vector2(v.x,v.z);var ref:=measured(p,q)
			var old:=art.sample("survey_light_normals",q);var old_n:=Vector3(old.r*2.-1.,old.g*2.-1.,old.b*2.-1.).normalized()
			var actual:Vector3=(normals[a]+normals[b]+normals[c]).normalized()
			old_errors.append(deg(old_n,ref));new_errors.append(deg(actual,ref))
		var old95:=pct(old_errors,.95);var new95:=pct(new_errors,.95)
		check(vertex_max<.05 and new95<old95,"actual %dm mesh source normals improve true interior gradient error rather than inventing relief"%spacing)
		print("HIGHLAND MEASURED NORMAL SOURCE ",JSON.stringify({"tile":str(chosen),"spacing_m":spacing,"interior_triangles":new_errors.size(),"vertex_normal_max_error_deg":vertex_max,"legacy_p50_deg":pct(old_errors,.5),"actual_interpolated_p50_deg":pct(new_errors,.5),"legacy_p95_deg":old95,"actual_interpolated_p95_deg":new95}))
	var target:=Vector2(-684.,396.);var q:=Vector2(-755.,420.);var start:=Vector3(q.x,p.height(q.x,q.y)+20.,q.y);var focus:=Vector3(target.x,p.height(target.x,target.y)+8.,target.y)
	var solar_az:=deg_to_rad(216.);var solar_el:=deg_to_rad(43.1);var sun:=Vector3(sin(solar_az)*cos(solar_el),sin(solar_el),-cos(solar_az)*cos(solar_el));var hdir:=Vector2(sun.x,sun.z).normalized();var dot:=measured(p,target).dot(sun);var clear:=INF;var horizon:=-90.
	for i in 101:
		var pos:=start.lerp(focus,float(i)/100.);clear=minf(clear,pos.y-p.height(pos.x,pos.z))
	var ext:=HighlandSurveyExteriorField.new();check(ext.initialize(p.field.manifest.original_float32_le_sha256),"actual verified OS50 outer source for physical sun horizon")
	for distance in range(2,10001,10):
		var point:=target+hdir*distance;var altitude:=p.height(point.x,point.y) if p.surveyed_apron_bounds().has_point(point) else ext.absolute_height(point)-ext.datum
		horizon=maxf(horizon,rad_to_deg(atan2(altitude-p.height(target.x,target.y),float(distance))))
	check(art.class_at(target)==20 and dot>.92 and horizon<30. and clear>5.,"actual sun-facing original class20 cliff and unobstructed true HDR sun/inspection camera")
	print("HIGHLAND SUNLIT SOURCE ",JSON.stringify({"target":str(target),"eye":str(start),"focus":str(focus),"source_class":art.class_at(target),"actual_source_normal_dot_sun":dot,"source_horizon_deg":horizon,"source_solar_elevation_deg":43.1,"camera_clearance_m":clear,"camera_distance_m":start.distance_to(focus)}))
	stream.free();print("HIGHLAND MEASURED NORMAL QA ",checks-bad,"/",checks);quit(bad)
