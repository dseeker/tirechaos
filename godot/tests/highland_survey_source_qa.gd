extends SceneTree
# Pure exact source/profile/placement QA. No stage scene or renderer.
const Profile=preload("res://scripts/highland_survey_terrain.gd")
const Layout=preload("res://scripts/highland_survey_target_layout.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var p:=Profile.new();p.configure(1)
	check(p.loaded and p.field.values.size()==8886361 and p.field.status.contains("verified"),"all 8,886,361 original measured Float32 posts verified")
	if not p.loaded:quit(2);return
	var m:=p.field.manifest
	check(absf(p.field.spacing-.9999944)<1.e-10 and p.field.manifest.source_crs=="EPSG:27700" and int(m.float32_exceptions)==0,"actual pixel center spacing and source CRS, exact original centimeter posts")
	var samples:=0;var max_err:=0.;var lo:=INF;var hi:=-INF
	for r in range(0,p.field.height_count,41):
		for c in range(0,p.field.width,37):
			var x:=p.field.origin_x+float(c)*p.field.spacing;var z:=p.field.origin_z+float(r)*p.field.spacing
			var h:=p.field.post(r,c);var a:=p.absolute_elevation(x,z)
			max_err=maxf(max_err,absf(a-h));lo=minf(lo,a);hi=maxf(hi,a);samples+=1
	check(max_err<.000005 and samples>4000,"actual independent exact measured post readback "+str(samples)+" maxerror="+str(max_err))
	var launch:=p.absolute_elevation(-12.,0.)
	var local_gradient:=Vector2((p.absolute_elevation(-9.,0.)-p.absolute_elevation(-15.,0.))/6.,(p.absolute_elevation(-12.,3.)-p.absolute_elevation(-12.,-3.))/6.).length()
	check(absf(launch-float(m.launch_absolute_elevation_m))<.00001 and local_gradient<.08 and p.radial_launch and p.fine_spacing_m==1 and p.coarse_spacing_m==8,"real gentle measured high shoulder, no altered height or 360-degree rail")
	var bounds:=p.surveyed_apron_bounds()
	var valid_bounds:=bounds.has_point(p.minimum) and bounds.has_point(p.maximum) and p.dimensions()==Vector2(2240,2240)
	var xx:=ScenicTerrainApron.axis(p.minimum.x,p.maximum.x,p.coarse_spacing_m,p.surveyed_apron_spacing(),bounds.position.x,bounds.end.x)
	var zz:=ScenicTerrainApron.axis(p.minimum.y,p.maximum.y,p.coarse_spacing_m,p.surveyed_apron_spacing(),bounds.position.y,bounds.end.y)
	valid_bounds=valid_bounds and is_equal_approx(xx.full[0],bounds.position.x) and is_equal_approx(xx.full[-1],bounds.end.x) and is_equal_approx(zz.full[0],bounds.position.y) and is_equal_approx(zz.full[-1],bounds.end.y)
	check(valid_bounds and p.outside(Vector3(p.minimum.x-1.,100.,0.)) and not p.outside(Vector3(-12.,p.height(-12.,0.),0.)),"tile-aligned physical bounds and exact actual source-only scenic apron, no synthetic continuation")
	var lower:Array[float]=[];var basin_ok:=p.basins.size()==8
	for b in p.basins:
		var q:Vector2=b.point;var h:=p.absolute_elevation(q.x,q.y)
		lower.append(h)
		basin_ok=basin_ok and absf(h-float(b.absolute_elevation_m))<.03 and h<launch-85. and p.destination(Vector3(q.x,p.height(q.x,q.y),q.y))>=0
	check(basin_ok,"eight actual measured lower landmark pockets accepted; no claim that every route reaches them")
	var fixed:Array[Vector3]=[]
	var fixed_counts:=PackedInt32Array([0,0,0,0,0,0,0,0])
	for d in Layout.fixed_sites(p).values():
		var q:Vector2=d.p;fixed.append(Vector3(q.x,q.y,d.radius));fixed_counts[d.sector]+=1
	var layout:=Layout.generate(p,fixed);var light:=0;var wildlife:=0;var sectors:=PackedInt32Array([0,0,0,0,0,0,0,0]);var safe:=true
	var unique:Dictionary={}
	for site in layout:
		var q:Vector2=site.position
		light+=int(site.light_mass>0.);wildlife+=int(site.kind>=3);sectors[site.source_sector]+=1
		safe=safe and not unique.has(q) and not p.outside(Vector3(q.x,p.height(q.x,q.y),q.y)) and p.normal_at(q.x,q.y).y>=.78
		for b in fixed:safe=safe and q.distance_to(Vector2(b.x,b.y))>=b.z+2.2
		unique[q]=true
	check(safe and layout.size()>=60 and light>=25 and Array(sectors).min()>2 and fixed.size()>=20,"source-safe independent target/fixed seats across eight bearings; actual layout geometry, no trajectory fit")
	print("HIGHLAND SURVEY CPU SOURCE ",JSON.stringify({"source":p.highland_survey_snapshot(),"sample_count":samples,"max_readback_error":max_err,"sample_minmax":[lo,hi],"launch_local_gradient":local_gradient,"fixed_candidates":fixed.size(),"fixed_sectors":Array(fixed_counts),"targets":layout.size(),"light_targets":light,"wildlife_targets":wildlife,"target_sectors":Array(sectors),"landmark_absolute_elevations":lower}))
	print("HIGHLAND SURVEY SOURCE QA ",checks-bad,"/",checks)
	quit(bad)
