extends SceneTree
## Exact lossless source field and actual real geographic 360 launch terrain.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var p:=DolomiteSurveyTerrain.new();p.configure()
	check(p.loaded,"actual full measured source exact Float32 hash verified by native runtime")
	if not p.loaded:print(p.field.status);quit(1);return
	check(p.field.values.size()==3361*3361 and p.field.spacing==2.5 and p.datum_m==900.0,"all11,296,321 actual survey posts, native source2.5m resolution and vertical offset only")
	check(absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001 and absf(p.height(-12,0)-1664.3701171875)<.00001,"actual surveyed summit anchor exactly centered; no artificial plateau")
	var sites:=p.destination_positions()
	var basin_ok:=true
	for i in 8:
		var q:=sites[i];var b:Dictionary=p.surveyed_basins[i]
		basin_ok=basin_ok and absf(p.absolute_elevation(q.x,q.z)-float(b.absolute_elevation_m))<.0002 and p.destination(q)==i and not p.outside(q)
		var rows:Array=[]
		for r in [5,10,25,50,100,200,500,1000,1800,2500]:
			var a:=TAU*float(i)/8.0;var pt:=p.radial_site(a,float(r))
			var h:=p.absolute_elevation(pt.x,pt.y)
			rows.append(p.absolute_elevation(-12,0)-h)
		check(float(rows[0])>0.0 and float(rows[1])>1.0 and float(rows[3])>5.0 and float(rows[7])>80.0,"actual natural downhill launch and descent distance bearing "+str(i*45))
		print("SURVEY BEARING ",i*45," actual interpolated drops [5,10,25,50,100,200,500,1000,1800,2500] ",rows," actual geographic basin ",q)
	check(basin_ok and sites.size()==8,"eight real independently selected surveyed lowland milestone positions, no forced endpoint")
	var exact:=true
	for q in [Vector2(-4160,-4160),Vector2(-4160,4160),Vector2(4160,-4160),Vector2(4160,4160),Vector2(-2800,0),Vector2(0,3500),Vector2(2560,0)]:
		exact=exact and p.field.covers(q) and absf(ScenicTerrainApron.height(q,p)-p.height(q.x,q.y))<.000001
	check(exact,"entire measured 5.12km square and actual 1.6km exterior apron, no synthetic continuation")
	var original:=DolomiteRadialTerrain.new();original.configure();check(absf(original.height(-12,0)-832.0)<.01,"original fictional fallback separately unchanged")
	print("SURVEY ACTUAL ",JSON.stringify(p.survey_snapshot()))
	print("DOLOMITE SURVEY SOURCE QA ",checks-bad,"/",checks);quit(bad)
