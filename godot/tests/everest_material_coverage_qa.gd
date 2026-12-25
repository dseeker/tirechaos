extends SceneTree
# Exhaustive survey-post material-region audit, with actual near/far mesh
# attributes. CPU shader-weight mirror is diagnostic, not rendered pixel data.
const DEM=preload("res://assets/elevation/everest/everest_dem_30m.tres")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func empty_stats()->Dictionary:
	return {"n":0,"rock":0.0,"snow":0.0,"ice":0.0,"scree":0.0,"drift":0.0,"crust":0.0,"rock_min":1.0,"rock_max":0.0,"mixed":0,"ice_sites":0}
func accumulate(d:Dictionary,w:Dictionary)->void:
	d.n+=1
	for k in ["rock","snow","ice","scree","drift","crust"]:d[k]+=float(w[k])
	d.rock_min=minf(d.rock_min,w.rock);d.rock_max=maxf(d.rock_max,w.rock)
	if w.rock>.15 and w.rock<.80:d.mixed+=1
	if w.ice>.05:d.ice_sites+=1
func summary(d:Dictionary)->Dictionary:
	var out:Dictionary={"n":d.n,"rock_range":[snappedf(d.rock_min,.001),snappedf(d.rock_max,.001)]}
	for k in ["rock","snow","ice","scree","drift","crust"]:out[k+"_mean"]=snappedf(float(d[k])/maxi(1,d.n),.001)
	out["mixed_pct"]=snappedf(100.0*d.mixed/maxi(1,d.n),.1);out["ice_sites_pct"]=snappedf(100.0*d.ice_sites/maxi(1,d.n),.1)
	return out
func band(alt:float)->int:
	return 0 if alt<6000 else (1 if alt<6800 else (2 if alt<7600 else (3 if alt<8200 else 4)))
func slope_band(n:Vector3)->int:
	var deg:=rad_to_deg(acos(clampf(n.y,-1.0,1.0)))
	return 0 if deg<20.0 else (1 if deg<40.0 else 2)
func sector(v:Vector2)->int:
	return posmod(roundi(atan2(v.x,-v.y)/TAU*8.0),8)
func old_hash(p:Vector2)->float:return fposmod(sin(p.dot(Vector2(127.1,311.7)))*43758.5453,1.0)
func old_noise(p:Vector2)->float:
	var i:=p.floor();var f:=p-i;f=f*f*(Vector2.ONE*3.0-f*2.0)
	return lerpf(lerpf(old_hash(i),old_hash(i+Vector2.RIGHT),f.x),lerpf(old_hash(i+Vector2.DOWN),old_hash(i+Vector2.ONE),f.x),f.y)
func old_weights(xz:Vector2,altitude:float,n:Vector3)->Dictionary:
	var slope:=1.0-n.y
	var broad:=old_noise(xz/180.0)
	var weather:=old_noise(xz/43.0+Vector2(13.2,7.4))
	var regional:=.64*broad+.36*weather
	var steep:=smoothstep(.09,.43,slope)
	var wind:=smoothstep(.03,.59,Vector2(n.x,n.z).dot(Vector2(-.82,.57).normalized()))
	var low:=.36*(1.0-smoothstep(5550.0,6750.0,altitude))
	var exposed:=clampf(steep*(.78+.25*regional)+wind*steep*.17+low,0.0,.96)
	var glacial:=smoothstep(5550.0,6100.0,altitude)*(1.0-smoothstep(7300.0,8050.0,altitude))
	glacial*=1.0-smoothstep(.10,.28,slope)
	glacial*=smoothstep(.43,.74,broad)*(1.0-exposed)
	var phase:=xz.dot(Vector2(.73,.68).normalized())/22.0+1.25*old_noise(xz/45.0)
	var fracture:=1.0-smoothstep(.035,.13,absf(sin(phase*PI)))
	return {"rock":exposed,"snow":1.0-exposed,"ice":glacial*fracture,"drift":0.0,"crust":0.0,"scree":.18+.42*weather}
func run()->void:
	var bands:Array[Dictionary]=[];var old_bands:Array[Dictionary]=[]
	var slopes:Array[Dictionary]=[];var geo:Array[Dictionary]=[];var aspects:Array[Dictionary]=[]
	for i in 5:bands.append(empty_stats());old_bands.append(empty_stats())
	for i in 3:slopes.append(empty_stats())
	for i in 8:geo.append(empty_stats());aspects.append(empty_stats())
	var summit_xz:Vector2=DEM.origin_m+Vector2(DEM.summit_cell)*DEM.spacing_m
	var total:=empty_stats();var old_total:=empty_stats()
	var curve_min:=1.0;var curve_max:=0.0
	var out:=FileAccess.open("/tmp/everest-material-grid.csv",FileAccess.WRITE)
	out.store_line("x,z,altitude,slope_deg,aspect,geographic_sector,concavity,contrast,rock,snow,ice,scree,drift,crust")
	for iz in DEM.dimensions.y:
		for ix in DEM.dimensions.x:
			var p:Vector2=DEM.origin_m+Vector2(ix,iz)*DEM.spacing_m
			var h:float=DEM.sample_vertex(ix,iz)+DEM.absolute_datum_m
			var n:=EverestMaterialCoverage.source_normal(DEM,ix,iz)
			var shape:=EverestMaterialCoverage.shape_at(DEM,ix,iz)
			var w:=EverestMaterialCoverage.weights(p,h,n,shape)
			var old:=old_weights(p,h,n)
			var b:=band(h);var sl:=slope_band(n);var g:=sector(p-summit_xz);var asp:=sector(Vector2(n.x,n.z))
			accumulate(total,w);accumulate(old_total,old);accumulate(bands[b],w);accumulate(old_bands[b],old)
			accumulate(slopes[sl],w);accumulate(geo[g],w);accumulate(aspects[asp],w)
			curve_min=minf(curve_min,shape.r);curve_max=maxf(curve_max,shape.r)
			out.store_line("%d,%d,%.3f,%.2f,%d,%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f"%[p.x,p.y,h,rad_to_deg(acos(clampf(n.y,-1.0,1.0))),asp,g,shape.r,shape.g,w.rock,w.snow,w.ice,w.scree,w.drift,w.crust])
	out.close()
	check(total.n==66049,"all actual 257x257 surveyed posts included")
	check(curve_min<.08 and curve_max>.92,"actual concave and convex survey shape variation")
	for b in 5:
		check(bands[b].n>0 and bands[b].rock_max-bands[b].rock_min>.25,"material diversity within actual altitude band "+str(b))
	for i in 8:
		check(geo[i].n>100 and geo[i].rock_max-geo[i].rock_min>.4,"all geographic directions have distinct actual surface coverage "+str(i))
		check(aspects[i].n>100 and aspects[i].rock_max-aspects[i].rock_min>.4,"all actual slope aspects have distinct material coverage "+str(i))
	check(float(slopes[2].rock)/slopes[2].n>float(slopes[0].rock)/slopes[0].n+.35,"steep exposed rock versus gentle snow separation")
	check(total.ice_sites>old_total.ice_sites*1.35,"broader actual glacial/ice visual coverage than previous stripe-only blend")
	check(float(bands[0].scree)/bands[0].n>float(bands[4].scree)/bands[4].n+.15,"lower moraine versus upper alpine crust material distinction")
	print("EVEREST COVERAGE OLD ",JSON.stringify(summary(old_total)))
	print("EVEREST COVERAGE NEW ",JSON.stringify(summary(total)))
	for i in 5:print("EVEREST ALTITUDE BAND ",i," old=",JSON.stringify(summary(old_bands[i]))," new=",JSON.stringify(summary(bands[i])))
	for i in 3:print("EVEREST SLOPE BAND ",i," ",JSON.stringify(summary(slopes[i])))
	for i in 8:
		print("EVEREST GEOGRAPHIC ",i," ",JSON.stringify(summary(geo[i])))
		print("EVEREST ASPECT ",i," ",JSON.stringify(summary(aspects[i])))
	# Actual near and far Mesh COLOR attributes share source post values;
	# surveyed vertices and indices are unchanged.
	var world:=EverestTerrain.new();root.add_child(world);world.build()
	await physics_frame
	var key:=world._chunk_key(world.summit_position())
	var fine:=world._fine_mesh(key).surface_get_arrays(0)
	var coarse:=world._coarse_mesh(key).surface_get_arrays(0)
	check(fine[Mesh.ARRAY_VERTEX].size()==fine[Mesh.ARRAY_COLOR].size() and coarse[Mesh.ARRAY_VERTEX].size()==coarse[Mesh.ARRAY_COLOR].size(),"every actual near/far mesh vertex carries real source biome attributes")
	var map:Dictionary={}
	for i in fine[Mesh.ARRAY_VERTEX].size():
		var v:Vector3=fine[Mesh.ARRAY_VERTEX][i]
		map[Vector2(v.x,v.z)]=fine[Mesh.ARRAY_COLOR][i]
	var max_diff:=0.0
	for i in coarse[Mesh.ARRAY_VERTEX].size():
		var v:Vector3=coarse[Mesh.ARRAY_VERTEX][i]
		var a:Color=coarse[Mesh.ARRAY_COLOR][i]
		var b:Color=map[Vector2(v.x,v.z)]
		max_diff=maxf(max_diff,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
	check(max_diff<.004,"same actual curvature colour attributes at all coarse/fine shared vertices")
	check(world.geology_colors.size()==66049,"bounded immutable full-map visual shape data")
	print("EVEREST MATERIAL COVERAGE QA ",checks," checks, ",failures," failures.")
	quit(1 if failures>0 else 0)
