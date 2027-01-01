extends SceneTree
const P=preload("res://scripts/irish_regional_terrain.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var profile:=P.new();profile.configure()
	var baseline:=P.new();baseline.configure();baseline.broad_saddles_active=false
	var stock:=P.new();stock.configure();stock.broad_saddles_active=false;stock.broad_landforms_active=false
	var actual_active:=profile.broad_saddles_active
	var a:=PackedFloat32Array();var b:=PackedFloat32Array();var c:=PackedFloat32Array()
	var protected:=0;var protect_diff:=0;var water_diff:=0;var wet:=0
	var max_delta:=0.;var min_delta:=0.;var changed:=0;var max_grade:=0.;var old_grade:=0.;var grade_at:=Vector2.ZERO
	for ix in 721:
		var x:=float(ix*2-160)
		for iz in 481:
			var z:=float(iz*2-480)
			var h:=profile.height(x,z);var old:=baseline.height(x,z);var st:=stock.height(x,z)
			a.append(h);b.append(old);c.append(st)
			var delta:=h-old;max_delta=maxf(max_delta,delta);min_delta=minf(min_delta,delta)
			if absf(delta)>.1:changed+=1
			if x<=160 or x>=420 or IrishBroadMeadowLandforms.guard(x,z,profile.lower_brook_active,profile.tributary_active)<=0.:
				protected+=1
				if h!=old:protect_diff+=1
			if x>=158 and x<=422 and absf(z)<=400.:
				var pos:=profile.meadow_water_site_at(x,z);var neg:=baseline.meadow_water_site_at(x,z)
				if neg>=0:wet+=1
				if pos!=neg or profile.meadow_water_level(x,z)!=baseline.meadow_water_level(x,z):water_diff+=1
	for ix in range(1,720):
		var x:=float(ix*2-160)
		if x<160 or x>420:continue
		for iz in range(1,480):
			var z:=float(iz*2-480)
			if absf(z)>382.:continue
			var i:=ix*481+iz
			var g:=maxf(Vector2((a[i+481]-a[i])*.5,(a[i+1]-a[i])*.5).length(),Vector2((a[i+482]-a[i+1])*.5,(a[i+482]-a[i+481])*.5).length())
			var og:=maxf(Vector2((b[i+481]-b[i])*.5,(b[i+1]-b[i])*.5).length(),Vector2((b[i+482]-b[i+1])*.5,(b[i+482]-b[i+481])*.5).length())
			if g>max_grade:max_grade=g;grade_at=Vector2(x,z)
			old_grade=maxf(old_grade,og)
	var stats:Dictionary={}
	for e in [["saddle",a],["v1",b],["original",c]]:
		var field:PackedFloat32Array=e[1]
		var maxima:Array[float]=[]
		for iz in range(80,401):
			var lowest:=INF;var rise:=0.
			for ix in range(160,261):
				var h:float=field[ix*481+iz]
				lowest=minf(lowest,h);rise=maxf(rise,h-lowest)
			maxima.append(rise)
		maxima.sort()
		var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(field.to_byte_array())
		stats[e[0]]={"transects":maxima.size(),"le_2_5":maxima.filter(func(v):return v<=2.5).size(),"le_4":maxima.filter(func(v):return v<=4.).size(),"p50":maxima[160],"p90":maxima[288],"max":maxima[-1],"sha":hash.finish().hex_encode()}
	var crests:Array=[]
	for q:Vector2 in [Vector2(278,-190),Vector2(320,230),Vector2(448,-78),Vector2(650,-210),Vector2(750,270)]:
		var i:=roundi((q.x+160.)*.5)*481+roundi((q.y+480.)*.5)
		crests.append({"q":[q.x,q.y],"saddle_vs_original":float(a[i]-c[i]),"v1_vs_original":float(b[i]-c[i])})
	var result:Dictionary={"actual_active":actual_active,"broad_active":profile.broad_landforms_active,"early_off":not profile.early_district_active and not profile.near_landforms_active,"protected":protected,"protected_diff":protect_diff,"wet":wet,"water_diff":water_diff,"changed":changed,"min_delta":min_delta,"max_delta":max_delta,"max_grade":max_grade,"base_grade":old_grade,"grade_at":[grade_at.x,grade_at.y],"posts":a.size(),"stats":stats,"crest_source":crests}
	var expected_on:=OS.get_cmdline_user_args().has("--irish-broad-meadow-saddles") and not OS.get_cmdline_user_args().has("--no-irish-broad-meadow-saddles")
	var st:Dictionary=stats.saddle;var v1:Dictionary=stats.v1;var orig:Dictionary=stats.original
	var gates={
		"actual_policy":actual_active==expected_on and result.broad_active and result.early_off,
		"all_physical_source_posts":a.size()==346801 and b.size()==a.size() and c.size()==a.size(),
		"exact_protected_launch_water_and_distal":protected>300000 and protect_diff==0 and wet>400 and water_diff==0,
		"bounded_actual_grade":max_grade<.75,
		"whole_field_actual_source_changes":changed>20000 if expected_on else changed==0 and st.sha==v1.sha,
		"321_independent_geographic_transects":st.transects==321 and orig.transects==321 and v1.transects==321,
		"actual_energy_envelope_improves_original":st.le_2_5>orig.le_2_5 and st.le_2_5>v1.le_2_5 and st.p50<=2.5 if expected_on else st.le_2_5==v1.le_2_5 and st.p50==v1.p50,
		"actual_broad_high_flanks_retained":crests[0].saddle_vs_original>5. and crests[1].saddle_vs_original>5.,
		"actual_later_source_exact":crests.slice(2).all(func(r):return r.saddle_vs_original==r.v1_vs_original),
		"actual_near_and_saddle_not_overlapping":result.early_off
	}
	result["gates"]=gates;result["strict_pass"]=gates.values().all(func(v):return v)
	print("SADDLE_ACTUAL_SOURCE "+JSON.stringify(result));quit(0 if result.strict_pass else 1)
