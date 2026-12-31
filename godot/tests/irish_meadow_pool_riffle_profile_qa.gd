extends SceneTree
# Actual profile/collision and wet visual tile selection only.
const M=preload("res://scripts/irish_rolling_meadows.gd")
const LOD=preload("res://scripts/irish_meadow_render_lod.gd")
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _initialize()->void:
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_meadow_pool_riffle")
	var p:=IrishRegionalTerrain.new();p.configure(0)
	check(p.rolling_meadows_active and p.natural_banks_active,"actual parent landscape and canonical banks")
	check(p.pool_riffle_active==requested,"actual startup pool-riffle flag and negative wins")
	var original:=p.pool_riffle_active
	var arms:Array=[]
	for morph in [false,true]:
		p.pool_riffle_active=bool(morph)
		var plan:=LOD.spacings(p)
		var pond_core:Array=[]
		for i in p.meadow_pond_sites.size():
			var site:Dictionary=p.meadow_pond_sites[i]
			var c:Vector2=site.center;var r:Vector2=site.radii
			for dx in range(-ceili(r.x*1.36),ceili(r.x*1.36)+1):
				for dz in range(-ceili(r.y*1.36),ceili(r.y*1.36)+1):
					var q:=c+Vector2(dx,dz)
					pond_core.append([p.height(q.x,q.y),p.collision_height(q.x,q.y),p.meadow_water_site_at(q.x,q.y),p.meadow_pond_canonical_depth(q.x,q.y,site)])
		var opening:Array=[]
		for x in range(-160,75,2):
			for z in range(-480,481,16):
				opening.append(p.height(float(x),float(z)))
		var rows:Array=[]
		var center_wet:=0;var wet_posts:=0;var wet_tiles:=0
		var max_grade:=0.;var min_width:=INF;var max_width:=0.;var actual_min:=INF;var actual_max:=0.;var max_asym:=0.;var actual_max_asym:=0.;var max_width_change:=0.
		var last_left:=-1.;var last_right:=-1.;var min_depth:=INF;var max_depth:=0.;var last_level:=INF
		var bend_count:=0;var wider_outer:=0
		for x in range(116,793,2):
			var xf:=float(x);var center:=M.river_center(xf);var level:=M.river_level(xf)
			var curvature:=M.river_curvature(xf)
			var left:=M.river_water_width(xf,-1.,true,bool(morph));var right:=M.river_water_width(xf,1.,true,bool(morph))
			var width:=left+right
			min_width=minf(min_width,width);max_width=maxf(max_width,width)
			max_asym=maxf(max_asym,absf(left-right))
			if last_left>0.:max_width_change=maxf(max_width_change,maxf(absf(left-last_left),absf(right-last_right))/2.)
			last_left=left;last_right=right
			if absf(curvature)>.005:
				bend_count+=1
				if (curvature>0. and left>right) or (curvature<0. and right>left):wider_outer+=1
			if p.meadow_water_site_at(xf,center)==3:center_wet+=1
			var depth:=level-p.collision_height(xf,center)
			min_depth=minf(min_depth,depth);max_depth=maxf(max_depth,depth)
			check(level<last_level,"actual strictly descending brook longitudinal water level")
			last_level=level
			var actual_left:=0.;var actual_right:=0.
			var last_h:=p.collision_height(xf,center-25.)
			for j in range(1,101):
				var z:=center-25.+float(j)*.5
				var h:=p.collision_height(xf,z)
				max_grade=maxf(max_grade,absf(h-last_h)/.5)
				last_h=h
				if p.meadow_water_site_at(xf,z)==3:
					wet_posts+=1
					if int(plan.get(Vector2i((Vector2(xf,z)-p.minimum)/float(LOD.TILE)),0))==LOD.WATER_SPACING:wet_tiles+=1
					if z<center:actual_left=maxf(actual_left,center-z)
					else:actual_right=maxf(actual_right,z-center)
			actual_min=minf(actual_min,actual_left+actual_right);actual_max=maxf(actual_max,actual_left+actual_right)
			actual_max_asym=maxf(actual_max_asym,absf(actual_left-actual_right))
			rows.append([xf,center,level,curvature,left,right,actual_left,actual_right,depth,p.height(xf,center)])
		check(center_wet==rows.size(),"actual brook continuously wet at all center posts")
		check(wet_posts==wet_tiles,"all actual wet terrain covered by exact 2m visual tile")
		check(max_grade<.85,"actual physical cross-bank slope bounded")
		check(min_depth>.10 and max_depth<.30,"actual center collision shallow traversable water")
		check(max_width_change<.13,"smooth physical side width change")
		arms.append({"active":morph,"pond_core":pond_core,"opening":opening,"rows":rows,"wet_posts":wet_posts,"wet_tiles":wet_tiles,"center_wet":center_wet,"min_depth":min_depth,"max_depth":max_depth,"side_width_min_max":[min_width,max_width],"actual_wet_width_min_max":[actual_min,actual_max],"max_side_asym":max_asym,"actual_max_side_asym":actual_max_asym,"max_cross_grade":max_grade,"max_width_change_per_m":max_width_change,"bend_count":bend_count,"wider_outer_count":wider_outer,"lod":LOD.workload(plan,16)})
	var a:Dictionary=arms[0];var b:Dictionary=arms[1]
	var opening_exact:bool=a.opening==b.opening
	var ponds_exact:bool=a.pond_core==b.pond_core
	var center_height_exact:=true;var levels_exact:=true
	for i in a.rows.size():
		center_height_exact=center_height_exact and a.rows[i][9]==b.rows[i][9]
		levels_exact=levels_exact and a.rows[i][2]==b.rows[i][2]
	check(opening_exact,"opening/first hill/source geometry exactly unchanged")
	check(ponds_exact,"all three actual pond core water/depth masks exactly unchanged")
	check(center_height_exact and levels_exact,"analytic stream center height and water level exactly unchanged")
	check(float(b.side_width_min_max[0])<5. and float(b.side_width_min_max[1])>10. and float(b.max_side_asym)>2.,"genuine variable total and side widths from source bend and grade")
	check(float(b.actual_wet_width_min_max[1])-float(b.actual_wet_width_min_max[0])>float(a.actual_wet_width_min_max[1])-float(a.actual_wet_width_min_max[0]) and float(b.actual_max_side_asym)>=2.,"actual collision wet footprint variation increased")
	check(int(b.wider_outer_count)>=int(float(b.bend_count)*.85),"most actual major bends have a wider outside bank")
	var protected:Dictionary={"opening_exact":opening_exact,"opening_posts":a.opening.size(),"pond_core_exact":ponds_exact,"pond_posts":a.pond_core.size(),"center_height_exact":center_height_exact,"water_levels_exact":levels_exact}
	for arm in arms:
		arm.erase("opening");arm.erase("pond_core")
	p.pool_riffle_active=original
	print("IRISH_POOL_RIFFLE_PROFILE "+JSON.stringify({"source_active":original,"requested":requested,"checks":checks,"failures":failures,"protected":protected,"arms":arms}))
	quit(0 if failures.is_empty() else 1)
