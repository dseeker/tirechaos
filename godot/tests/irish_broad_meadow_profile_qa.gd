extends SceneTree
## Pure exact actual source height/collision-post geography; no trajectory,
## no gravity/force change, no fabricated native image.
const B=preload("res://scripts/irish_broad_meadow_landforms.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func sha(a:PackedFloat32Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a.to_byte_array());return h.finish().hex_encode()
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var enabled:bool=p.broad_landforms_active;var expected:=ExperimentalFeatures.runtime_requested(&"irish_broad_meadow_landforms")
	check(enabled==expected and not p.near_landforms_active,"actual independent broad/near OFF flag")
	check(p.starter_relief_active and p.rolling_meadows_active and p.opw_field_relief_active and p.lower_brook_active and p.pool_riffle_active and p.natural_banks_active and p.far_geomorph_active and p.glacial_meadow_active and p.tributary_active and p.bank_landforms_active,"actual prior source/terrain/water flags")
	var initial_cache:int=p.broad_landforms_field.field.size()
	check(initial_cache>0 if enabled else initial_cache==0,"ordinary positive source loaded, explicit negative cache absent")
	if not enabled:
		check(p.broad_landforms_field.prepare(),"independent source-only comparison cache, runtime remains disabled")
	var ds:Dictionary=p.broad_landforms_field.diagnostics()
	check(ds.source_sha256=="fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa" and ds.sectors.size()==5 and ds.field_posts==9312,"complete actual Dingle source and all five independent crop recipes")
	var w:=721;var h:=481;var old:=PackedFloat32Array();old.resize(w*h);var newer:=PackedFloat32Array();newer.resize(w*h)
	var open_count:=0;var open_changes:=0;var protected_count:=0;var protected_changes:=0;var changed:=0;var over5:=0;var max_delta:=0.;var min_delta:=0.;var near_visible:=0;var angular_max:=0.;var unchanged_far:=0
	var max_grade:=0.;var worst_grade_site:Dictionary={};var old_max_grade:=0.;var changed_wet:=0;var wet_count:=0;var wet_test:=0
	p.broad_landforms_active=false;var observer_y:=p.height(-12.,0.)+1.5
	for ix in w:
		var x:=float(ix*2-160)
		for iz in h:
			var z:=float(iz*2-480);var i:=ix*h+iz
			p.broad_landforms_active=false;var a:=p.height(x,z)
			p.broad_landforms_active=true;var b:=p.height(x,z)
			old[i]=a;newer[i]=b
			var delta:=b-a
			if x<=160.:
				open_count+=1
				if a!=b:open_changes+=1
			if B.guard(x,z,p.lower_brook_active,p.tributary_active)==0.:
				protected_count+=1
				if a!=b:protected_changes+=1
			if absf(delta)>.1:changed+=1
			if absf(delta)>=5.:over5+=1
			max_delta=maxf(max_delta,delta);min_delta=minf(min_delta,delta)
			if x>=160. and x<=500. and absf(z)<=280.:
				var distance:=Vector2(x+12.,z).length();var angle:=absf(rad_to_deg(atan2(b-observer_y,distance)-atan2(a-observer_y,distance)))
				if angle>1.:near_visible+=1
				angular_max=maxf(angular_max,angle)
			if x>=920.:
				if a==b:unchanged_far+=1
	for ix in w-1:
		for iz in h-1:
			var i:=ix*h+iz
			if newer[i]==old[i] and newer[i+1]==old[i+1] and newer[i+h]==old[i+h] and newer[i+h+1]==old[i+h+1]:continue
			for f:Array in [[i,i+h,i+1],[i+h+1,i+1,i+h]]:
				var gg:=Vector2((newer[f[1]]-newer[f[0]])*.5,(newer[f[2]]-newer[f[0]])*.5).length()
				var g0:=Vector2((old[f[1]]-old[f[0]])*.5,(old[f[2]]-old[f[0]])*.5).length()
				if gg>max_grade:
					var location:=Vector2(float(ix*2-160),float(iz*2-480))
					worst_grade_site={"location":[location.x,location.y],"old_grade":g0,"new_grade":gg,"old_vertices":[old[f[0]],old[f[1]],old[f[2]]],"new_vertices":[newer[f[0]],newer[f[1]],newer[f[2]]],"guard":B.guard(location.x,location.y,p.lower_brook_active,p.tributary_active)}
				max_grade=maxf(max_grade,gg);old_max_grade=maxf(old_max_grade,g0)
	# Actual existing physical water lattice and complete dense old/active
	# near bank transects, independent of candidate masks.
	for ix in range(90,841,2):
		var x:=float(ix);var c:=M.river_center(x,true)
		for j in range(-24,25):
			var z:=c+float(j);p.broad_landforms_active=false;var y0:=p.collision_height(x,z);var s0:=p.meadow_water_site_at(x,z)
			p.broad_landforms_active=true;var y1:=p.collision_height(x,z);var s1:=p.meadow_water_site_at(x,z);wet_test+=1
			if s0>=0:wet_count+=1
			if s0!=s1 or (s0>=0 and y0!=y1):changed_wet+=1
	for row in p.meadow_pond_sites:
		var c:Vector2=row.center;var r:Vector2=row.radii
		for i in range(-ceili(r.x*1.5),ceili(r.x*1.5)+1):
			for j in range(-ceili(r.y*1.5),ceili(r.y*1.5)+1):
				var q:=c+Vector2(i,j);p.broad_landforms_active=false;var y0:=p.collision_height(q.x,q.y);var s0:=p.meadow_water_site_at(q.x,q.y)
				p.broad_landforms_active=true;var y1:=p.collision_height(q.x,q.y);var s1:=p.meadow_water_site_at(q.x,q.y);wet_test+=1
				if s0>=0:wet_count+=1
				if s0!=s1 or (s0>=0 and y0!=y1):changed_wet+=1
	for ix in range(560,659):
		var x:=float(ix);var c:=T.center(x)
		for j in range(-12,13):
			var z:=c+float(j)*.5;p.broad_landforms_active=false;var y0:=p.collision_height(x,z);var s0:=p.meadow_water_site_at(x,z)
			p.broad_landforms_active=true;var y1:=p.collision_height(x,z);var s1:=p.meadow_water_site_at(x,z);wet_test+=1
			if s0>=0:wet_count+=1
			if s0!=s1 or (s0>=0 and y0!=y1):changed_wet+=1
	check(open_count==77441 and open_changes==0,"entire x<=160 physical collision posts and all lateral coordinates exact")
	check(protected_changes==0 and unchanged_far==87061,"all analytical protected areas and far terrain exact")
	check(wet_count>=2000 and changed_wet==0,"actual existing water sites and ground collision exact, no invented wet")
	check(changed>=20000 and over5>=2000 and max_delta>=8. and min_delta<=-5. and max_delta<=15. and min_delta>=-15.,"genuine broad nonperiodic terrain relief not surface noise")
	check(max_grade<=.75,"no broad artificial cliff in changed actual 2m triangle")
	check(near_visible>=500 and angular_max>=1.5,"actual source geometry changes first-view broad field, not native screenshot claim")
	var sectors:Array=[];var centers_over5:=0
	for s in B.SECTORS:
		var q:Vector2=s.world;p.broad_landforms_active=false;var a:=p.height(q.x,q.y);p.broad_landforms_active=true;var b:=p.height(q.x,q.y)
		if absf(b-a)>=5.:centers_over5+=1
		var count:=0;var positive_area:=0;var negative_area:=0
		for i in range(-60,61,2):
			for j in range(-60,61,2):
				var xx:=clampi(int((q.x+i+160.)*.5),0,w-1);var zz:=clampi(int((q.y+j+480.)*.5),0,h-1);var delta:=newer[xx*h+zz]-old[xx*h+zz]
				if absf(delta)>3.:count+=1
				if delta>3.:positive_area+=1
				if delta<-3.:negative_area+=1
		sectors.append({"id":s.id,"world":[q.x,q.y],"old_y":a,"new_y":b,"center_delta":b-a,"changed_over3_near_posts":count,"positive_area":positive_area,"negative_area":negative_area})
	check(centers_over5>=3,"at least three distinct broad ridge/hollow geography centers >=5m relief")
	var transects:Array=[];var rolling_transects:=0
	for z in [-240,-190,-140,-78,0,120,180,230,270]:
		var iz:=int((z+480)*.5);var old_up:=0.;var new_up:=0.;var added:=0;var sgn:=0;var switches:=0;var max_up:=0.;var max_down:=0.;var longest_new:=0;var run:=0
		for x:int in range(162,842,2):
			var ix:=int((x+160)*.5);var i:=ix*h+iz;var d0:=old[i]-old[i-h];var d1:=newer[i]-newer[i-h]
			old_up+=maxf(d0,0.);new_up+=maxf(d1,0.);max_up=maxf(max_up,d1*.5);max_down=minf(max_down,d1*.5)
			if d1>.05 and d0<=.01:added+=1;run+=2;longest_new=maxi(longest_new,run)
			else:run=0
			var sign_now:=1 if d1>.05 else (-1 if d1<-.05 else 0)
			if sign_now!=0:
				if sgn!=0 and sgn!=sign_now:switches+=1
				sgn=sign_now
		if added>=5 and new_up-old_up>=1.5:rolling_transects+=1
		transects.append({"z":z,"old_cumulative_up_m":old_up,"new_cumulative_up_m":new_up,"new_uphill_posts":added,"longest_new_uphill_m":longest_new,"grade_switches":switches,"max_up_grade":max_up,"max_down_grade":max_down})
	check(rolling_transects>=3,"actual long-wavelength source adds independent rolling longitudinal hill traversals")
	p.broad_landforms_active=enabled
	print("IRISH_BROAD_MEADOW_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"active":enabled,"initial_cache":initial_cache,"source":ds,"old_sha256":sha(old),"new_sha256":sha(newer),"actual_runtime_height_sha256":sha(newer) if enabled else sha(old),"opening_posts":open_count,"opening_changes":open_changes,"protected_posts":protected_count,"protected_changes":protected_changes,"unchanged_far":unchanged_far,"wet_test":wet_test,"wet_count":wet_count,"changed_wet":changed_wet,"changed_posts":changed,"over5_posts":over5,"min_delta":min_delta,"max_delta":max_delta,"max_changed_triangle_grade":max_grade,"old_triangle_grade":old_max_grade,"worst_grade_site":worst_grade_site,"first_view_angular_posts":near_visible,"first_view_max_angle_deg":angular_max,"sectors":sectors,"rolling_transects":rolling_transects,"transects":transects}));quit(0 if failures.is_empty() else 1)
