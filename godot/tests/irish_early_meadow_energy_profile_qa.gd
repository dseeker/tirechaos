extends SceneTree
const P=preload("res://scripts/irish_regional_terrain.gd")
const D=preload("res://scripts/irish_early_meadow_district.gd")
func _initialize()->void:
	call_deferred("run")
func metrics(p:IrishRegionalTerrain)->Dictionary:
	var rays:Array=[]
	for heading in [-45,-25,-10,0,10,25,45]:
		var low:=INF;var max_rise:=0.;var climb_m:=0;var prior:=0.;var turn:=tan(deg_to_rad(float(heading)))
		for xi in range(44,162,2):
			var x:=float(xi);var z:float=(x+12.)*turn;var h:=p.collision_height(x,z)
			low=minf(low,h);max_rise=maxf(max_rise,h-low)
			if xi>44 and h-prior>.03:climb_m+=2
			prior=h
		rays.append({"heading":heading,"local_max_rise":max_rise,"uphill_m":climb_m})
	var transects:Array[float]=[]
	for zi in range(-170,172,2):
		var low:=INF;var rise:=0.
		for xi in range(44,162,2):
			var h:=p.height(float(xi),float(zi));low=minf(low,h);rise=maxf(rise,h-low)
		transects.append(rise)
	transects.sort()
	return {"rays":rays,"ray_safe":rays.filter(func(r):return r.local_max_rise<=2.5).size(),"transects":transects.size(),"safe":transects.filter(func(r):return r<=2.5).size(),"p50":transects[85],"p90":transects[153],"max":transects[-1]}
func run()->void:
	var p:=P.new();p.configure()
	var baseline:=P.new();baseline.configure();baseline.early_energy_active=false
	var original:=P.new();original.configure();original.early_energy_active=false;original.early_district_active=false
	var active:=p.early_energy_active
	var a:=PackedFloat32Array();var b:=PackedFloat32Array();var c:=PackedFloat32Array()
	var protected:=0;var protect_diff:=0;var water_diff:=0;var wet:=0;var changed:=0;var min_delta:=0.;var max_delta:=0.;var max_grade:=0.;var old_grade:=0.;var grade_at:=Vector2.ZERO
	for ix in 721:
		var x:=float(ix*2-160)
		for iz in 481:
			var z:=float(iz*2-480);var h:=p.height(x,z);var old:=baseline.height(x,z);var orig:=original.height(x,z)
			a.append(h);b.append(old);c.append(orig)
			var delta:=h-old;min_delta=minf(min_delta,delta);max_delta=maxf(max_delta,delta)
			if absf(delta)>.1:changed+=1
			if x<=44 or x>=160 or absf(z)>=195. or D.guard(x,z,p.lower_brook_active)<=0.:
				protected+=1
				if h!=old:protect_diff+=1
			if x>=40 and x<=164 and absf(z)<=270.:
				var pos:=p.meadow_water_site_at(x,z);var neg:=baseline.meadow_water_site_at(x,z)
				if neg>=0:wet+=1
				if pos!=neg or p.meadow_water_level(x,z)!=baseline.meadow_water_level(x,z):water_diff+=1
	for ix in range(1,720):
		var x:=float(ix*2-160)
		if x<44 or x>160:continue
		for iz in range(1,480):
			var z:=float(iz*2-480)
			if absf(z)>262.:continue
			var i:=ix*481+iz
			var g:=maxf(Vector2((a[i+481]-a[i])*.5,(a[i+1]-a[i])*.5).length(),Vector2((a[i+482]-a[i+1])*.5,(a[i+482]-a[i+481])*.5).length())
			var og:=maxf(Vector2((b[i+481]-b[i])*.5,(b[i+1]-b[i])*.5).length(),Vector2((b[i+482]-b[i+1])*.5,(b[i+482]-b[i+481])*.5).length())
			if g>max_grade:max_grade=g;grade_at=Vector2(x,z)
			old_grade=maxf(old_grade,og)
	var receipts:Dictionary={"energy":metrics(p),"v2":metrics(baseline),"original":metrics(original)}
	var anchors:Array=[]
	for s:Dictionary in D.SECTORS:
		var q:Vector2=s.world;anchors.append({"id":s.id,"world":[q.x,q.y],"energy_vs_original":p.height(q.x,q.y)-original.height(q.x,q.y),"v2_vs_original":baseline.height(q.x,q.y)-original.height(q.x,q.y)})
	var hashes:Dictionary={}
	for e in [["energy",a],["v2",b],["original",c]]:
		var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(e[1].to_byte_array());hashes[e[0]]=hash.finish().hex_encode()
	var expected_on:=OS.get_cmdline_user_args().has("--irish-early-meadow-energy-review") and not OS.get_cmdline_user_args().has("--no-irish-early-meadow-energy-review")
	var gates={
		"actual_policy":active==expected_on and p.early_district_active and not p.near_landforms_active,
		"all_physical_source_posts":a.size()==346801 and a.size()==b.size() and b.size()==c.size(),
		"exact_launch_water_outer_field_and_seam":protected>330000 and protect_diff==0 and wet>100 and water_diff==0,
		"bounded_actual_triangle_grade":max_grade<.75,
		"seven_predeclared_geographic_rays":receipts.energy.rays.size()==7 and (receipts.energy.ray_safe>=5 if expected_on else receipts.energy.ray_safe==receipts.v2.ray_safe),
		"whole_171_geographic_transects":receipts.energy.transects==171 and (receipts.energy.safe>=receipts.original.safe if expected_on else receipts.energy.safe==receipts.v2.safe),
		"actual_source_high_flanks":anchors[0].energy_vs_original>3. and anchors[2].energy_vs_original>4. and anchors[2].energy_vs_original==anchors[2].v2_vs_original,
		"source_moderation_reversible":changed>0 if expected_on else changed==0 and hashes.energy==hashes.v2,
	}
	var result={"actual_active":active,"gates":gates,"strict_pass":gates.values().all(func(v):return v),"posts":a.size(),"protected":protected,"protected_diff":protect_diff,"wet":wet,"water_diff":water_diff,"changed":changed,"min_delta":min_delta,"max_delta":max_delta,"max_grade":max_grade,"old_grade":old_grade,"grade_at":[grade_at.x,grade_at.y],"receipts":receipts,"anchors":anchors,"hashes":hashes}
	print("EARLY_ENERGY_SOURCE "+JSON.stringify(result));quit(0 if result.strict_pass else 1)
