extends SceneTree
const P=preload("res://scripts/irish_regional_terrain.gd")
const D=preload("res://scripts/irish_early_meadow_district.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var pos:=P.new();pos.configure()
	var actual_active:=pos.early_district_active
	var neg:=P.new();neg.configure();neg.early_district_active=false
	var a:=PackedFloat64Array();var b:=PackedFloat64Array()
	var max_grade:=0.;var old_max_grade:=0.;var minimum:=0.;var maximum:=0.;var changed:=0;var changed1:=0;var protected:=0;var changed_protected:=0;var water_diff:=0;var wet:=0
	var max_grade_at:=Vector2.ZERO
	for ix in 721:
		var x:=float(ix*2-160)
		for iz in 481:
			var z:=float(iz*2-480)
			var h:=pos.height(x,z);var old:=neg.height(x,z);a.append(h);b.append(old)
			var diff:=h-old;minimum=minf(minimum,diff);maximum=maxf(maximum,diff)
			if absf(diff)>.1:changed+=1
			if absf(diff)>1.:changed1+=1
			if x<=44. or x>=160. or D.guard(x,z,pos.lower_brook_active)<=0.:
				protected+=1
				if h!=old:changed_protected+=1
			if x>=40 and x<=164 and absf(z)<=270.:
				var p:=pos.meadow_water_site_at(x,z);var n:=neg.meadow_water_site_at(x,z)
				if n>=0:wet+=1
				if p!=n or pos.meadow_water_level(x,z)!=neg.meadow_water_level(x,z):water_diff+=1
	for ix in range(1,720):
		var x:=float(ix*2-160)
		if x<44 or x>160:continue
		for iz in range(1,480):
			var z:=float(iz*2-480)
			if absf(z)>262.:continue
			var i:=ix*481+iz
			var g:=Vector2((a[i+481]-a[i])*.5,(a[i+1]-a[i])*.5).length()
			var g2:=Vector2((a[i+482]-a[i+1])*.5,(a[i+482]-a[i+481])*.5).length()
			if maxf(g,g2)>max_grade:max_grade=maxf(g,g2);max_grade_at=Vector2(x,z)
			old_max_grade=maxf(old_max_grade,maxf(Vector2((b[i+481]-b[i])*.5,(b[i+1]-b[i])*.5).length(),Vector2((b[i+482]-b[i+1])*.5,(b[i+482]-b[i+481])*.5).length()))
	var rows:Array=[]
	for z in [-180.,-140.,-108.,-90.,-60.,-30.,0.,30.,60.,90.,118.,140.,165.,190.,225.,245.]:
		var up:=0;var down:=0;var oldup:=0;var olddown:=0;var switches:=0;var last:=0;var gmin:=0.;var gmax:=0.;var dhs:Array=[]
		for x in range(44,160,2):
			var dx:float=(pos.height(x+2,z)-pos.height(x,z))*.5
			var ox:float=(neg.height(x+2,z)-neg.height(x,z))*.5
			gmin=minf(gmin,dx);gmax=maxf(gmax,dx)
			var s:=1 if dx>.015 else (-1 if dx<-.015 else 0)
			if s==1:up+=1
			if s==-1:down+=1
			if s!=0 and last!=0 and s!=last:switches+=1
			if s!=0:last=s
			if ox>.015:oldup+=1
			if ox<-.015:olddown+=1
			if x%10==0:dhs.append([x,pos.height(x,z),neg.height(x,z)])
		rows.append({"z":z,"up_m":up*2,"down_m":down*2,"old_up_m":oldup*2,"old_down_m":olddown*2,"switches":switches,"grade_min":gmin,"grade_max":gmax,"profile":dhs})
	var sectors:Array=[]
	for s:Dictionary in D.SECTORS:
		var q:Vector2=s.world;sectors.append({"id":s.id,"world":[q.x,q.y],"source_value":pos.opw_field_relief.local_source_contour(s.source,s.source_center),"actual_delta":pos.height(q.x,q.y)-neg.height(q.x,q.y),"guard":D.guard(q.x,q.y,pos.lower_brook_active)})
	var hash1:=HashingContext.new();hash1.start(HashingContext.HASH_SHA256);hash1.update(a.to_byte_array())
	var hash2:=HashingContext.new();hash2.start(HashingContext.HASH_SHA256);hash2.update(b.to_byte_array())
	var result:Dictionary={"actual_active":actual_active,"dependency":pos.starter_relief_active and pos.rolling_meadows_active and pos.opw_field_relief_active and pos.lower_brook_active and pos.broad_landforms_active,"near_off":not pos.near_landforms_active,"posts":a.size(),"changed_gt_point1":changed,"changed_gt1":changed1,"delta_min":minimum,"delta_max":maximum,"protected_posts":protected,"protected_changed":changed_protected,"water_diff":water_diff,"wet_sampled":wet,"max_grade":max_grade,"max_grade_at":[max_grade_at.x,max_grade_at.y],"base_grade":old_max_grade,"sectors":sectors,"transects":rows,"sha":hash1.finish().hex_encode(),"base_sha":hash2.finish().hex_encode()}
	var expected_on:=OS.get_cmdline_user_args().has("--irish-early-meadow-district") and not OS.get_cmdline_user_args().has("--no-irish-early-meadow-district")
	var gates:Dictionary={
		"actual_policy":actual_active==expected_on,
		"actual_dependencies":result.dependency and result.near_off,
		"all_physical_source_posts":a.size()==346801 and b.size()==a.size(),
		"exact_protected_opening_and_seam":protected>330000 and changed_protected==0,
		"exact_canonical_water":wet>100 and water_diff==0,
		"bounded_actual_triangle_grade":max_grade<.75,
		"actual_coverage":changed>5000 and changed1>2500 if expected_on else changed==0 and changed1==0,
		"source_crest_and_hollow_actual":minimum< -4. and maximum>4. if expected_on else minimum==0 and maximum==0,
		"actual_source_distinct_geography":absf(float(sectors[0].actual_delta))>4. and absf(float(sectors[1].actual_delta))>4. and absf(float(sectors[2].actual_delta))>4. if expected_on else sectors.all(func(r):return r.actual_delta==0.),
		"actual_no_source_in_negative":expected_on or result.sha==result.base_sha,
		"actual_multiple_longitudinal_grade_switches":rows.filter(func(r):return r.switches>=2 and r.up_m>=8 and r.down_m>=50).size()>=5,
	}
	result["gates"]=gates;result["strict_pass"]=gates.values().all(func(v):return v)
	print("EARLY_GEOGRAPHY "+JSON.stringify(result));quit(0 if result.strict_pass else 1)
