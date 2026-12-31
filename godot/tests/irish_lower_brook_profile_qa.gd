extends SceneTree
const M=preload("res://scripts/irish_rolling_meadows.gd")
const LOWER=preload("res://scripts/irish_lower_brook_plan.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LOWER BROOK FAIL ",label)
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_lower_brook_meander")
	var explicit:Variant=ExperimentalFeatures.cli_decision(&"irish_lower_brook_meander")
	var active:=p.lower_brook_active
	check(p.rolling_meadows_active and p.natural_banks_active and p.pool_riffle_active,"actual parent landscape and pool active")
	var opw_requested:=ExperimentalFeatures.runtime_requested(&"irish_opw_field_relief")
	check(p.opw_field_relief_active==opw_requested,"actual verified OPW source dependency readback")
	check(active==(requested and p.opw_field_relief_active),"lower source flag negative wins and OPW OFF is never overridden")
	if explicit==true and not p.opw_field_relief_active:check(not active and not requested,"v4 registry dependency blocks requested lower course while OPW explicit OFF")
	var old_sections:=M.river_render_sections(false);var current_sections:=M.river_render_sections(active)
	var prefix_exact:=true
	for i in range(old_sections.size()):prefix_exact=prefix_exact and old_sections[i]==current_sections[i]
	check(old_sections.size()==356 and current_sections.size()==(365 if active else 356) and prefix_exact and current_sections.back()==(826. if active else 808.),"all original native water mesh x stations exact, only terminal marsh appends nine")
	var smooth:=true
	for reach in LOWER.REACHES:
		var knot:float=reach[1]
		if knot>=840.:continue
		smooth=smooth and absf(LOWER.tangent(knot-.001)-LOWER.tangent(knot+.001))<.0002 and absf(LOWER.second_derivative(knot-.001)-LOWER.second_derivative(knot+.001))<.0002
	check(smooth and absf(LOWER.center(500.)-M.river_center(500.))<.000001,"source C² nonperiodic spline continuity and exact prior center")
	var w:=471;var h:=241
	var baseline:=PackedFloat64Array();baseline.resize(w*h)
	var candidate:=PackedFloat64Array();candidate.resize(w*h)
	p.lower_brook_active=false
	for j in range(h):
		for i in range(w):
			baseline[j*w+i]=p.height(-40.+i*2.,-240.+j*2.)
	p.lower_brook_active=active
	for j in range(h):
		for i in range(w):
			candidate[j*w+i]=p.height(-40.+i*2.,-240.+j*2.)
	var upstream_exact:=0;var upstream_leak:=0;var changed:=0;var meaningful:=0;var max_delta:=0.
	var old_grade:=0.;var new_grade:=0.;var changed_grade:=0.;var max_grade_at:=Vector3.ZERO
	for j in range(h):
		for i in range(w):
			var x:float=-40.+i*2.;var z:float=-240.+j*2.;var k:=j*w+i
			var d:float=candidate[k]-baseline[k]
			if x<=500.:
				upstream_exact+=1
				if d!=0.:upstream_leak+=1
			if absf(d)>.0001:changed+=1
			if absf(d)>.5:meaningful+=1
			max_delta=maxf(max_delta,absf(d))
			if i+1<w:
				var a:float=absf(baseline[k+1]-baseline[k])*.5;var b:float=absf(candidate[k+1]-candidate[k])*.5
				old_grade=maxf(old_grade,a)
				if b>new_grade:new_grade=b;max_grade_at=Vector3(x,z,0.)
				if absf(d)>.0001 or absf(candidate[k+1]-baseline[k+1])>.0001:changed_grade=maxf(changed_grade,b)
			if j+1<h:
				var a:float=absf(baseline[k+w]-baseline[k])*.5;var b:float=absf(candidate[k+w]-candidate[k])*.5
				old_grade=maxf(old_grade,a)
				if b>new_grade:new_grade=b;max_grade_at=Vector3(x,z,1.)
				if absf(d)>.0001 or absf(candidate[k+w]-baseline[k+w])>.0001:changed_grade=maxf(changed_grade,b)
	check(upstream_exact>65000 and upstream_leak==0,"actual entire upstream lattice unchanged incl opening and proven brook x440")
	check((meaningful>5000 and max_delta>4.) if active else changed==0,"actual meaningful lower geometry or exact full fallback")
	check(new_grade<=maxf(.75,old_grade+.02) and changed_grade<=.75,"no new artificial physical wall/steep bank in lower terrain")
	var pond_exact:=true;var pond_wet_exact:=0;var pond_samples:=0
	for site in p.meadow_pond_sites:
		var c:Vector2=site.center;var r:Vector2=site.radii
		p.lower_brook_active=false
		var b:=p._dry_height(c.x,c.y)-.12
		p.lower_brook_active=active
		pond_exact=pond_exact and float(site.level)==b
		for z in range(-ceili(r.y*4.4),ceili(r.y*4.4)+1,2):
			for x in range(-ceili(r.x*4.4),ceili(r.x*4.4)+1,2):
				var q:=c+Vector2(x,z)
				if M.pond_distance(q,site,true)>3.2:continue
				p.lower_brook_active=false
				var old:=[p.height(q.x,q.y),p.collision_height(q.x,q.y),p.meadow_water_site_at(q.x,q.y)]
				p.lower_brook_active=active
				var curr:=[p.height(q.x,q.y),p.collision_height(q.x,q.y),p.meadow_water_site_at(q.x,q.y)]
				if old==curr:pond_wet_exact+=1
				pond_samples+=1
	check(pond_exact and pond_wet_exact==pond_samples,"all original ponds and physical wet queries exact")
	var upstream_hydro_exact:=0;var upstream_hydro_samples:=0
	for i in range(100,500,4):
		var x:=float(i)
		for j in range(-22,23,2):
			var z:=M.river_center(x)+float(j)
			p.lower_brook_active=false
			var old:=[p.height(x,z),p.collision_height(x,z),p.meadow_water_site_at(x,z),p.meadow_water_level(x,z)]
			p.lower_brook_active=active
			var curr:=[p.height(x,z),p.collision_height(x,z),p.meadow_water_site_at(x,z),p.meadow_water_level(x,z)]
			upstream_hydro_samples+=1
			if old==curr:upstream_hydro_exact+=1
	check(upstream_hydro_exact==upstream_hydro_samples,"entire earlier water/collision samples exact, including x440 crossings")
	var center_wet:=0;var center_expected:=0;var missing_centers:Array[float]=[]
	var depth_min:=INF;var depth_max:=0.;var wet_width_min:=INF;var wet_width_max:=0.;var analytic_width_min:=INF;var analytic_width_max:=0.
	var max_tangent:=0.;var max_curv:=0.;var max_center_shift:=0.;var max_bank_grade:=0.;var bank_location:=Vector3.ZERO
	var lower_rows:Array[Dictionary]=[]
	var old_gap_sum:=0.;var new_gap_sum:=0.;var lower_gap_count:=0;var no_wet_outside:=true
	for i in range(500,837,2):
		var x:=float(i)
		var c:=M.river_center(x,active);var legacy_c:=M.river_center(x,false);var level:=M.river_level(x)
		var left:=M.river_water_width(x,-1.,true,true,active);var right:=M.river_water_width(x,1.,true,true,active)
		var extent:=M.river_bank_extent(x,active)
		max_center_shift=maxf(max_center_shift,absf(c-legacy_c))
		if active and x>500.:
			max_tangent=maxf(max_tangent,absf(LOWER.tangent(x)))
			max_curv=maxf(max_curv,absf(LOWER.curvature(x)))
		p.lower_brook_active=false
		var legacy_gap:=p._dry_height(x,legacy_c)-level
		var prior_gap:=p._dry_height(x,c)-level
		p.lower_brook_active=active
		var current_gap:=p._dry_height(x,c)-level
		old_gap_sum+=maxf(0.,legacy_gap);new_gap_sum+=maxf(0.,current_gap)
		if current_gap<legacy_gap:lower_gap_count+=1
		if minf(left,right)>=1.:
			center_expected+=1
			var wet:=p.meadow_water_site_at(x,c)==3
			if wet:
				center_wet+=1
				var depth:=level-p.collision_height(x,c)
				depth_min=minf(depth_min,depth);depth_max=maxf(depth_max,depth)
			else:missing_centers.append(x)
			analytic_width_min=minf(analytic_width_min,left+right);analytic_width_max=maxf(analytic_width_max,left+right)
			var wet_width:=0.
			for j in range(-28,29):
				var z:=c+float(j)*.5
				if p.meadow_water_site_at(x,z)==3:
					wet_width+=.5
					if M.river_distance(x,z,true,true,active)>=1.:no_wet_outside=false
			wet_width_min=minf(wet_width_min,wet_width);wet_width_max=maxf(wet_width_max,wet_width)
		for j in range(-ceili(extent),ceili(extent)):
			var z:=c+float(j)
			var slope:=absf(p.collision_height(x,z+1.)-p.collision_height(x,z))
			if slope>max_bank_grade:max_bank_grade=slope;bank_location=Vector3(x,z,slope)
		if i%20==0:lower_rows.append({"x":x,"center":c,"old_center":legacy_c,"old_dry_gap":legacy_gap,"candidate_prechange_gap":prior_gap,"candidate_dry_gap":current_gap,"width":left+right,"left":left,"right":right,"bank_extent":extent,"center_wet":p.meadow_water_site_at(x,c)==3})
	check(center_wet==center_expected and center_expected>140,"actual continuous wet lower centerline over all nontruncated reaches")
	check(depth_min>.025 and depth_max<.35 and no_wet_outside,"all physical water depth shallow and canonical mask respected")
	check(max_bank_grade<=.75,"actual sampled lower cross-bank triangle slopes remain traversable")
	if active:
		check(max_center_shift>70. and max_tangent<1.2 and max_curv<.05,"actual nonperiodic lower geography, plausible center curvature")
		check(new_gap_sum<old_gap_sum*.70 and lower_gap_count>120,"actual new dry valley follows lower swale instead of ridge")
		check(analytic_width_max>10. and wet_width_max>7. and analytic_width_min<5.,"actual lower pools, changing bank widths and terminal shallows")
	else:check(max_center_shift==0. and absf(new_gap_sum-old_gap_sum)<.00001,"negative exact old center and dry profile")
	print("IRISH_LOWER_BROOK_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"cli_requested":explicit,"active":active,"mesh_old_sections":old_sections.size(),"mesh_current_sections":current_sections.size(),"mesh_prefix_exact":prefix_exact,"changed_posts":changed,"meaningful_posts":meaningful,"max_delta_m":max_delta,"upstream_exact":upstream_exact,"upstream_leak":upstream_leak,"pond_levels_exact":pond_exact,"pond_samples_exact":pond_wet_exact,"pond_samples":pond_samples,"upstream_hydro_exact":upstream_hydro_exact,"upstream_hydro_samples":upstream_hydro_samples,"old_grade":old_grade,"new_grade":new_grade,"changed_grade_max":changed_grade,"grade_location":[max_grade_at.x,max_grade_at.y,max_grade_at.z],"center_expected":center_expected,"center_wet":center_wet,"missing_centers":missing_centers,"depth_min":depth_min,"depth_max":depth_max,"analytic_width_min":analytic_width_min,"analytic_width_max":analytic_width_max,"wet_width_min":wet_width_min,"wet_width_max":wet_width_max,"max_center_shift":max_center_shift,"max_tangent":max_tangent,"max_curvature":max_curv,"old_positive_dry_gap_sum":old_gap_sum,"candidate_positive_dry_gap_sum":new_gap_sum,"lower_gap_samples":lower_gap_count,"max_bank_grade":max_bank_grade,"bank_location":[bank_location.x,bank_location.y,bank_location.z],"reaches":lower_rows}))
	quit(0 if failures==0 else 1)
