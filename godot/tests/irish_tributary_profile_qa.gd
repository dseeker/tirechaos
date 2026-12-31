extends SceneTree
# Actual source-derived geometry, canonical physical water query, negative
# exact original profile, independently checked old wet lattice and fords.
const T=preload("res://scripts/irish_meadow_tributary.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const BASE_SHA:="21287ba16e1cbe0cc1387ba3d505a8bdb773e85834705e5309fdf221a82c66b5"
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _initialize()->void:
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_tributary")
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var active:=p.tributary_active
	check(p.lower_brook_active and p.far_geomorph_active and p.opw_field_relief_active,"actual parent lower creek")
	check(active==requested,"actual independent flag and explicit negative")
	var original:=PackedFloat64Array()
	var protected:=0;var protected_errors:=0
	for x in range(-160,1281,8):
		for z in range(-480,481,8):
			p.tributary_active=false;var h0:=p.height(float(x),float(z))
			p.tributary_active=true;var h1:=p.height(float(x),float(z))
			original.append(h0)
			if x<=T.START or x>=T.GROUND_END or absf(float(z)-T.center(float(x)))>=T.BANK_MAX:
				protected+=1
				if h0!=h1:protected_errors+=1
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(original.to_byte_array())
	var digest:=h.finish().hex_encode()
	check(digest==BASE_SHA,"actual whole grid baseline original without glacial")
	check(protected_errors==0,"all outside rill bounds exact")
	var old_wet:=0;var old_errors:=0;var new_wet:=0;var changed:=0;var max_delta:=0.;var min_delta:=0.;var max_grade:=0.;var actual_stock_max:=0.
	# Full existing four-site wet region lattice plus all actual candidate
	# corridor lattice positions. No synthetic masks.
	for x in range(90,841,2):
		for z in range(-240,241,2):
			p.tributary_active=false;var s0:=p.meadow_water_site_at(float(x),float(z));var y0:=p.height(float(x),float(z))
			p.tributary_active=true;var s1:=p.meadow_water_site_at(float(x),float(z));var y1:=p.height(float(x),float(z))
			if s0>=0:
				old_wet+=1
				if s0!=s1 or y0!=y1:old_errors+=1
			if s1==4:new_wet+=1
			var delta:=y1-y0
			if absf(delta)>.0001:
				changed+=1;max_delta=maxf(max_delta,delta);min_delta=minf(min_delta,delta)
				for e:Vector2 in [Vector2(2,0),Vector2(0,2)]:
					var q:=Vector2(x,z)+e
					p.tributary_active=false;var stock:=p.height(q.x,q.y)
					p.tributary_active=true;var after:=p.height(q.x,q.y)
					max_grade=maxf(max_grade,absf(after-y1)/2.);actual_stock_max=maxf(actual_stock_max,absf(stock-y0)/2.)
	var rows:Array=[]
	var wet_center:=0;var center_expected:=0;var max_center_depth:=0.;var min_center_depth:=INF;var max_water_depth:=0.;var max_water_rise:=0.;var min_width:=INF;var max_width:=0.;var max_cut:=0.
	var prev_level:=INF
	for x in range(562,659):
		var qx:=float(x);var c:=T.center(qx);var l:=T.level(qx)
		max_water_rise=maxf(max_water_rise,l-prev_level);prev_level=l
		p.tributary_active=false;var h0:=p.collision_height(qx,c)
		p.tributary_active=true;var h1:=p.collision_height(qx,c);var site:=p.meadow_water_site_at(qx,c)
		var d:=l-h1;max_cut=maxf(max_cut,absf(h1-h0))
		if x>=570:
			center_expected+=1
			if site in [3,4]:wet_center+=1
			if site==4:min_center_depth=minf(min_center_depth,d);max_center_depth=maxf(max_center_depth,d)
		var width:=0.
		for zz in range(-40,41):
			var z:=c+float(zz)*.25
			if p.meadow_water_site_at(qx,z)==4:
				width+=.25
				max_water_depth=maxf(max_water_depth,l-p.collision_height(qx,z))
		if x>=570 and x<=650:min_width=minf(min_width,width);max_width=maxf(max_width,width)
		rows.append({"x":qx,"z":c,"level":l,"stock_height":h0,"new_height":h1,"site":site,"center_depth":d,"wet_width":width})
	check(old_wet>1200 and old_errors==0,"all actual existing wet lattice exact")
	check(new_wet>30 and changed>100 and min_delta>=-2. and max_delta<=2.,"actual bounded additional fordable terrain")
	check(max_grade<.85 and max_water_rise<=.000001,"bounded actual grades and monotonic water surface")
	check(wet_center==center_expected and min_center_depth>.025 and max_center_depth<.35 and max_water_depth<.45,"continuous actual wet center and shallow fordable depth")
	check(min_width>=.5 and max_width>min_width+1.,"actual variable wet width")
	check(rows.back().site==3,"actual route joins old brook site, not dead-end")
	p.tributary_active=active
	print("IRISH_TRIBUTARY_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":active,"original_sha":digest,"protected":protected,"protected_errors":protected_errors,"old_wet":old_wet,"old_errors":old_errors,"new_wet":new_wet,"changed":changed,"min_delta":min_delta,"max_delta":max_delta,"max_grade":max_grade,"actual_stock_max_grade":actual_stock_max,"max_water_rise":max_water_rise,"wet_center":wet_center,"center_expected":center_expected,"min_center_depth":min_center_depth,"max_center_depth":max_center_depth,"max_water_depth":max_water_depth,"min_width":min_width,"max_width":max_width,"max_center_cut":max_cut,"rows":rows}))
	quit(0 if failures.is_empty() else 1)
