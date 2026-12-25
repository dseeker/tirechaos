extends SceneTree
# Reads actual natural route JSONL samples and evaluates the same stage-wide
# material region formulas. Excludes explicitly staged off-map fixtures.
const DEM=preload("res://assets/elevation/everest/everest_dem_30m.tres")
var checks:=0
var failures:=0
func _initialize()->void:
	var paths:Array[String]=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route-trace="):paths.append(arg.trim_prefix("--route-trace="))
	if paths.is_empty():quit(2);return
	var launches:Dictionary={}
	var samples:Dictionary={}
	var completed:Dictionary={}
	for session in paths.size():
		var f:=FileAccess.open(paths[session],FileAccess.READ)
		if f==null:quit(2);return
		while not f.eof_reached():
			var line:=f.get_line().strip_edges()
			if line.is_empty():continue
			var row=JSON.parse_string(line)
			if not row is Dictionary or not row.has("data"):continue
			var trial:=session*10000+int(row.trial)
			if row.event=="launch":launches[trial]=row.data.heading
			if row.event=="sample":
				if not samples.has(trial):samples[trial]=[]
				samples[trial].append(row.data)
			if row.event=="run_complete" and row.data.reason=="RUN COMPLETE" and row.data.path_m>1000:completed[trial]=row.data
	var out:=FileAccess.open("/tmp/everest-material-route-samples.csv",FileAccess.WRITE)
	out.store_line("trial,heading,x,z,surface_altitude,path_m,rock,snow,ice,scree,drift,crust")
	for trial in completed:
		var min_h:=INF
		var max_h:=-INF
		var means:={"rock":0.0,"snow":0.0,"ice":0.0,"scree":0.0,"drift":0.0,"crust":0.0}
		var bands:Dictionary={}
		var count:=0
		for data in samples.get(trial,[]):
			var p:=Vector2(float(data.position[0]),float(data.position[2]))
			var h:float=DEM.height(p.x,p.y)+DEM.absolute_datum_m
			var shapes:=interpolated_shape(p)
			var n:=interpolated_normal(p)
			var w:=EverestMaterialCoverage.weights(p,h,n,shapes)
			min_h=minf(min_h,h);max_h=maxf(max_h,h)
			var b:=int(floorf(h/500.0))*500
			bands[b]=int(bands.get(b,0))+1
			for k in means:means[k]+=w[k]
			count+=1
			out.store_line("%d,%.2f,%.4f,%.4f,%.3f,%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f"%[trial,launches[trial],p.x,p.y,h,float(data.path_m),w.rock,w.snow,w.ice,w.scree,w.drift,w.crust])
		for k in means:means[k]/=maxi(1,count)
		check(count>=30 and max_h-min_h>1000.0 and bands.size()>=3,"actual complete route spans multiple material-altitude bands "+str(launches[trial]))
		print("EVEREST ACTUAL ROUTE MATERIAL ",JSON.stringify({"trial":trial,"heading":launches[trial],"samples":count,"path_m":completed[trial].path_m,"altitude_min":min_h,"altitude_max":max_h,"bands":bands,"weights":means}))
	out.close()
	check(completed.size()>=2,"at least two genuine full natural route traces, no OFF MAP fixture")
	print("EVEREST ROUTE MATERIAL QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
func interpolated_shape(p:Vector2)->Color:
	var c:Vector4=DEM.cell_at(p.x,p.y)
	var x:=int(c.x);var z:=int(c.y)
	var a:=EverestMaterialCoverage.shape_at(DEM,x,z)
	var b:=EverestMaterialCoverage.shape_at(DEM,x+1,z)
	var d:=EverestMaterialCoverage.shape_at(DEM,x,z+1)
	if c.z+c.w<=1.0:return a*(1.0-c.z-c.w)+b*c.z+d*c.w
	var e:=EverestMaterialCoverage.shape_at(DEM,x+1,z+1)
	return e*(c.z+c.w-1.0)+d*(1.0-c.z)+b*(1.0-c.w)
func interpolated_normal(p:Vector2)->Vector3:
	var c:Vector4=DEM.cell_at(p.x,p.y)
	var x:=int(c.x);var z:=int(c.y)
	var a:=EverestMaterialCoverage.source_normal(DEM,x,z)
	var b:=EverestMaterialCoverage.source_normal(DEM,x+1,z)
	var d:=EverestMaterialCoverage.source_normal(DEM,x,z+1)
	if c.z+c.w<=1.0:return (a*(1.0-c.z-c.w)+b*c.z+d*c.w).normalized()
	var e:=EverestMaterialCoverage.source_normal(DEM,x+1,z+1)
	return (e*(c.z+c.w-1.0)+d*(1.0-c.z)+b*(1.0-c.w)).normalized()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
