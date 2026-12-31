extends SceneTree
# Actual source/profile geometry, not a rendered or career-run acceptance.
const FAR=preload("res://scripts/irish_far_geomorphology.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _initialize()->void:
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_far_geomorphology")
	var p:=IrishRegionalTerrain.new();p.configure(0)
	check(p.rolling_meadows_active,"rolling parent enabled")
	check(p.far_geomorph_active==requested,"actual startup flag and negative wins")
	check((not p.far_geomorph_field.field.is_empty())==requested,"actual only-positive source-cache bake")
	var original:=p.far_geomorph_active
	if p.far_geomorph_field.field.is_empty():p.far_geomorph_field.prepare(p.minimum,p.maximum)
	check(p.far_geomorph_field.field.size()==21901,"actual bounded 8m source shape cache")
	var arms:Array=[]
	for active in [false,true]:
		p.far_geomorph_active=bool(active)
		var grid:Array=[]
		for x in range(-160,1281,8):
			var row:Array=[]
			for z in range(-480,481,8):
				row.append(p.height(float(x),float(z)))
			grid.append(row)
		var lines:Array=[]
		for z in [-420.,-350.,-280.,-180.,0.,180.,280.,350.,420.]:
			var row:Array=[]
			for x in range(-160,1281,2):row.append(p.collision_height(float(x),z))
			lines.append(row)
		var protected:Array=[]
		for x in range(-160,841,8):
			for z in range(-220,221,8):protected.append(p.height(float(x),float(z)))
		# Direct actual water query/physical bed and canonical geometry at all
		# known sites and longitudinal brook banks, no mocked distance values.
		var waters:Array=[]
		for i in p.meadow_pond_sites.size():
			var site:Dictionary=p.meadow_pond_sites[i]
			var c:Vector2=site.center;var r:Vector2=site.radii
			for dx in range(-ceili(r.x*3.2),ceili(r.x*3.2)+1,2):
				for dz in range(-ceili(r.y*3.2),ceili(r.y*3.2)+1,2):
					var q:=c+Vector2(dx,dz)
					waters.append([p.height(q.x,q.y),p.collision_height(q.x,q.y),p.meadow_water_site_at(q.x,q.y),p.meadow_pond_canonical_depth(q.x,q.y,site)])
		for x in range(74,841,2):
			var qx:=float(x)
			var c:=M.river_center(qx)
			for offset in [-25.,-9.,-4.,-2.,0.,2.,4.,9.,25.]:
				var z:=c+float(offset)
				waters.append([p.height(qx,z),p.collision_height(qx,z),p.meadow_water_site_at(qx,z),p.meadow_water_level(qx,z)])
		arms.append({"active":active,"grid":grid,"lines":lines,"protected":protected,"waters":waters})
	var a:Dictionary=arms[0];var b:Dictionary=arms[1]
	var protected_exact:bool=a.protected==b.protected
	var water_exact:bool=a.waters==b.waters
	check(protected_exact,"central descent and opening exact")
	check(water_exact,"all real pond and brook physical height/masks/levels exact")
	var dims:=Vector2i(a.grid.size(),a.grid[0].size())
	var changed:=0;var max_delta:=0.;var max_grade:=0.;var edge_exact:=true;var opening_exact:=true
	var sector_changed:={"west_flank":0,"east_flank":0,"far_meadow":0}
	for ix in dims.x:
		var x:float=-160.+float(ix)*8.
		for iz in dims.y:
			var z:float=-480.+float(iz)*8.
			var old_h:float=a.grid[ix][iz];var h:float=b.grid[ix][iz]
			var delta:=absf(h-old_h)
			max_delta=maxf(max_delta,delta)
			if delta>1.0:
				changed+=1
				if x>840.:sector_changed.far_meadow+=1
				elif z< -220.:sector_changed.west_flank+=1
				elif z>220.:sector_changed.east_flank+=1
			if ix==0 or iz==0 or ix==dims.x-1 or iz==dims.y-1:edge_exact=edge_exact and delta==0.
			if x<=34.:opening_exact=opening_exact and delta==0.
			if ix>0:max_grade=maxf(max_grade,absf(h-float(b.grid[ix-1][iz]))/8.)
			if iz>0:max_grade=maxf(max_grade,absf(h-float(b.grid[ix][iz-1]))/8.)
	check(edge_exact,"full physical border posts exact for apron continuity")
	check(opening_exact,"all opening posts exact")
	check(changed>3000 and max_delta>4. and max_delta<22.,"actual substantial bounded regional height changes")
	check(int(sector_changed.west_flank)>500 and int(sector_changed.east_flank)>500 and int(sector_changed.far_meadow)>900,"all distant/side sectors actually varied")
	check(max_grade<.85,"actual full terrain axis grades below .85")
	var line_max_grade:=0.;var line_baseline_max:=0.
	var line_stats:Array=[]
	for k in b.lines.size():
		var base_line:Array=a.lines[k];var line:Array=b.lines[k]
		var count:=0;var rise:=0;var last_grade:=0.;var switches:=0
		for i in range(1,line.size()):
			var old_grade:float=(float(base_line[i])-float(base_line[i-1]))/2.
			var grade:float=(float(line[i])-float(line[i-1]))/2.
			line_baseline_max=maxf(line_baseline_max,absf(old_grade))
			line_max_grade=maxf(line_max_grade,absf(grade))
			if absf(float(line[i])-float(base_line[i]))>.25:count+=1
			if grade>.04:rise+=1
			if grade*last_grade<0. and absf(grade)>.04 and absf(last_grade)>.04:switches+=1
			last_grade=grade
		line_stats.append({"changed":count,"rising":rise,"switches":switches})
	check(line_max_grade<.90,"actual 2m physical collision longitudinal grades bounded")
	p.far_geomorph_active=original
	print("FAR_GEOMORPH_PROFILE "+JSON.stringify({"source_active":original,"requested":requested,"checks":checks,"failures":failures,"protected_exact":protected_exact,"protected_posts":a.protected.size(),"water_exact":water_exact,"water_posts":a.waters.size(),"opening_exact":opening_exact,"edge_exact":edge_exact,"changed_gt_1m":changed,"max_delta_m":max_delta,"sector_changed":sector_changed,"axis_grade_max":max_grade,"collision_line_grade_max":line_max_grade,"collision_line_baseline_max":line_baseline_max,"line_stats":line_stats,"grid_baseline":a.grid,"grid_candidate":b.grid,"cache_posts":p.far_geomorph_field.field.size(),"cache_build_ms":p.far_geomorph_field.build_ms}))
	quit(0 if failures.is_empty() else 1)
