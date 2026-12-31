extends SceneTree
## Actual pure source profile and collision interpolation. No live gameplay,
## renderer, tire positioning, scoring, or fake route success.
const OPW=preload("res://scripts/irish_opw_field_relief.gd")
const MEADOWS=preload("res://scripts/irish_rolling_meadows.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("OPW FAIL ",label)
func _initialize()->void:
	var p:=IrishRegionalTerrain.new()
	p.configure(0)
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_opw_field_relief")
	var active:=p.opw_field_relief_active
	check(p.rolling_meadows_active and p.natural_banks_active and p.pool_riffle_active,"actual parent terrain and canonical hydro active")
	check(active==requested,"default/explicit negative wins and actual source gate")
	var info:Dictionary=p.opw_field_relief.diagnostics()
	check(int(info.count)==(5 if active else 0) and int(info.posts)==(134000 if active else 0),"all five verified complete 2m crop payloads or no negative load")
	if active:
		for i in range(OPW.FIELD_SPECS.size()):
			var r:Dictionary=info.patches[i];var spec:Dictionary=OPW.FIELD_SPECS[i]
			check(r.id==spec.id and r.source_hash==spec.hash and int(r.posts)==int(spec.width)*int(spec.height),"expected immutable source crop "+String(spec.id))
	var w:=471;var h:=241
	var baseline:=PackedFloat64Array();baseline.resize(w*h)
	var candidate:=PackedFloat64Array();candidate.resize(w*h)
	p.opw_field_relief_active=false
	for j in range(h):
		for i in range(w):
			baseline[j*w+i]=p.height(-40.+i*2.,-240.+j*2.)
	p.opw_field_relief_active=active
	for j in range(h):
		for i in range(w):
			candidate[j*w+i]=p.height(-40.+i*2.,-240.+j*2.)
	var exact_protected:=0;var protected_leaks:=0;var changed:=0;var changed_half_m:=0
	var max_delta:=0.;var min_delta:=0.
	var bands:=[0,0,0,0];var flanks:=[0,0,0]
	var max_grade_before:=0.;var max_grade_after:=0.;var max_changed_grade:=0.
	var grade_location:=Vector3.ZERO
	for j in range(h):
		for i in range(w):
			var x:float=-40.+i*2.;var z:float=-240.+j*2.;var k:=j*w+i
			var d:float=candidate[k]-baseline[k]
			if OPW.protection(x,z)<=0.:
				exact_protected+=1
				if d!=0.:protected_leaks+=1
			if absf(d)>.0001:changed+=1
			if absf(d)>.5:
				changed_half_m+=1
				var band:=clampi(floori((x-116.)/181.),0,3)
				bands[band]+=1
				flanks[0 if z< -64. else (2 if z>64. else 1)]+=1
			max_delta=maxf(max_delta,d);min_delta=minf(min_delta,d)
			if i+1<w:
				var a:float=absf(baseline[k+1]-baseline[k])*.5
				var b:float=absf(candidate[k+1]-candidate[k])*.5
				max_grade_before=maxf(max_grade_before,a)
				if b>max_grade_after:max_grade_after=b;grade_location=Vector3(x,z,0.)
				if absf(d)>.0001 or absf(candidate[k+1]-baseline[k+1])>.0001:max_changed_grade=maxf(max_changed_grade,b)
			if j+1<h:
				var a:float=absf(baseline[k+w]-baseline[k])*.5
				var b:float=absf(candidate[k+w]-candidate[k])*.5
				max_grade_before=maxf(max_grade_before,a)
				if b>max_grade_after:max_grade_after=b;grade_location=Vector3(x,z,1.)
				if absf(d)>.0001 or absf(candidate[k+w]-baseline[k+w])>.0001:max_changed_grade=maxf(max_changed_grade,b)
	check(exact_protected>35000 and protected_leaks==0,"opening, outer map and canonical hydro shoulder protected lattice exact")
	check((changed_half_m>24000 and min_delta< -4. and max_delta>4.) if active else (changed==0 and max_delta==0. and min_delta==0.),"large real nonperiodic terrain difference or exact old profile")
	if active:
		for count in bands:check(count>1500,"each longitudinal quarter changes >0.5m from real source")
		for count in flanks:check(count>1200,"west/center/east terrain all have source relief")
	check(max_grade_after<=maxf(.75,max_grade_before+.015) and max_changed_grade<=.70,"actual adjacent physical terrain grade has no introduced steep wall")
	var transects:Array[Dictionary]=[]
	var genuine_rolling:=0
	for z in [-180.,-140.,-100.,-40.,0.,100.,140.,180.]:
		var j:=int((z+240.)*.5)
		var up:=0.;var down:=0.;var turns:=0;var last:=0
		for i in range(78,w-31):
			var g:float=(candidate[j*w+i+1]-candidate[j*w+i])*.5
			if g>.015:up+=2.
			elif g<-.015:down+=2.
			else:continue
			var s:=1 if g>0. else -1
			if last!=0 and s!=last:turns+=1
			last=s
		if up>=8. and down>=100. and turns>=2:genuine_rolling+=1
		transects.append({"z":z,"up_m":up,"down_m":down,"signed_grade_transitions":turns})
	check(genuine_rolling>=4,"actual multi-transect downhill/uphill rolling continuity")
	var sites:Array[Vector2]=[]
	for x in range(100,784,4):
		for side in range(-22,23,2):sites.append(Vector2(float(x),MEADOWS.river_center(float(x))+float(side)))
	for site in p.meadow_pond_sites:
		var c:Vector2=site.center;var r:Vector2=site.radii
		for z in range(-ceili(r.y*1.35),ceili(r.y*1.35)+1,2):
			for x in range(-ceili(r.x*1.35),ceili(r.x*1.35)+1,2):sites.append(c+Vector2(x,z))
	var water_before:Array[Array]=[]
	p.opw_field_relief_active=false
	for q in sites:
		var s:=p.meadow_water_site_at(q.x,q.y)
		water_before.append([p.height(q.x,q.y),p.collision_height(q.x,q.y),s,p.meadow_water_level(q.x,q.y)])
	p.opw_field_relief_active=active
	var hydro_exact:=0;var actually_wet:=0
	for i in range(sites.size()):
		var q:=sites[i]
		var s:=p.meadow_water_site_at(q.x,q.y)
		var sample:=[p.height(q.x,q.y),p.collision_height(q.x,q.y),s,p.meadow_water_level(q.x,q.y)]
		if sample==water_before[i]:hydro_exact+=1
		if s>=0:actually_wet+=1
	check(hydro_exact==sites.size() and actually_wet>300,"exact physical height, triangle interpolation, wet queries and levels at all actual source hydro samples")
	var pond_exact:=true
	for site in p.meadow_pond_sites:
		var c:Vector2=site.center
		p.opw_field_relief_active=false
		var b:=p._dry_height(c.x,c.y)-.12
		p.opw_field_relief_active=active
		pond_exact=pond_exact and float(site.level)==b
	check(pond_exact,"all original pond water levels unaffected at configure")
	print("IRISH_OPW_FIELD_REAL_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":active,"source":info,"changed_posts":changed,"changed_half_m":changed_half_m,"protected":exact_protected,"protected_leaks":protected_leaks,"max_delta_m":max_delta,"min_delta_m":min_delta,"longitudinal_bands":bands,"west_center_east":flanks,"max_grade_before":max_grade_before,"max_grade_after":max_grade_after,"max_changed_grade":max_changed_grade,"max_grade_location":[grade_location.x,grade_location.y,grade_location.z],"transects":transects,"genuine_rolling_transects":genuine_rolling,"hydro_exact":hydro_exact,"hydro_samples":sites.size(),"actual_wet_samples":actually_wet,"pond_levels_exact":pond_exact}))
	quit(0 if failures==0 else 1)
