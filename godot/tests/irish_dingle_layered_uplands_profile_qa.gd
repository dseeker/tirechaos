extends SceneTree
const A=preload("res://scripts/scenic_terrain_apron.gd")
const U=preload("res://scripts/irish_dingle_layered_uplands.gd")
const M=preload("res://scripts/irish_rolling_meadows.gd")
const T=preload("res://scripts/irish_meadow_tributary.gd")
var wet_count:=0
var wet_test:=0
var wet_errors:=0
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func digest(a:PackedFloat32Array)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a.to_byte_array());return h.finish().hex_encode()
func ring(p:IrishRegionalTerrain,active:bool)->Dictionary:
	p.dingle_layered_apron_active=active
	var b:=A.bounds(p)
	var ax:=A.axis(p.minimum.x,p.maximum.x,float(p.coarse_spacing_m),32.,b.position.x,b.end.x)
	var az:=A.axis(p.minimum.y,p.maximum.y,float(p.coarse_spacing_m),32.,b.position.y,b.end.y)
	var areas:Array=[[ax.low,az.full],[ax.high,az.full],[ax.inside,az.low],[ax.inside,az.high]]
	var heights:=PackedFloat32Array();var normals:=PackedFloat32Array();var finite:=0;var exact_distal:=0;var distal:=0;var margin:=INF;var max_h:=-INF;var min_h:=INF;var seams:=0;var seam_errors:=0;var grade:=0.;var worst:Dictionary={}
	for area in areas:
		var xs:PackedFloat32Array=area[0];var zs:PackedFloat32Array=area[1]
		for x:float in xs:
			for z:float in zs:
				var q:=Vector2(x,z);var h:=A.height(q,p);heights.append(h);var n:=A.normal(q,p);normals.append_array(PackedFloat32Array([n.x,n.y,n.z]))
				if is_finite(h) and n.is_finite():finite+=1
				max_h=maxf(max_h,h);min_h=minf(min_h,h)
				var d:=A.clamped_point(q,p).distance_to(q)
				if d<.00001:
					seams+=1
					if h!=p.height(x,z):seam_errors+=1
				if active:
					var uv:Vector2=p.dingle_layered_apron_field.source_uv(q)
					margin=minf(margin,minf(minf(uv.x,uv.y),minf(float(U.WIDTH-1)-uv.x,float(U.HEIGHT-1)-uv.y)))
					if d>=U.TRANSITION_M:
						distal+=1
						if h==p.dingle_layered_apron_field.height(q):exact_distal+=1
				if d>.01 and d<=U.TRANSITION_M:
					for offset:Vector2 in [Vector2(32.,0.),Vector2(0.,32.),Vector2(-32.,0.),Vector2(0.,-32.)]:
						var v:=q+offset;var dv:=A.clamped_point(v,p).distance_to(v)
						if dv>U.TRANSITION_M or not b.grow(.01).has_point(v):continue
						var g:=absf(A.height(v,p)-h)/32.
						if g>grade:grade=g;worst={"xz":[x,z],"neighbor":[v.x,v.y],"distance_to_physical":d,"grade":g}
	return {"bounds":[b.position.x,b.position.y,b.size.x,b.size.y],"posts":heights.size(),"finite":finite,"height_sha256":digest(heights),"normal_sha256":digest(normals),"margin_posts":margin if active else 0.,"max_y":max_h,"min_y":min_h,"seams":seams,"seam_errors":seam_errors,"distal":distal,"distal_exact":exact_distal,"max_transition_grade":grade,"worst_transition":worst}
func horizon(p:IrishRegionalTerrain,o:Vector2,h:float,active:bool)->Dictionary:
	p.dingle_layered_apron_active=active
	var b:=A.bounds(p);var eye:=p.height(o.x,o.y)+1.5;var axis:=Vector2.from_angle(deg_to_rad(h))
	var angle:=-90.;var distance:=0.;var scenic:=-90.;var dist:=0.;var margin:=0.;var near:=-90.;var far:=-90.;var point:=Vector2.ZERO
	for r:int in range(32,7001,32):
		var q:=o+axis*float(r)
		if not b.grow(.01).has_point(q):break
		var d:=A.clamped_point(q,p).distance_to(q);var a:=rad_to_deg(atan2(A.height(q,p)-eye,float(r)))
		if a>angle:angle=a;distance=float(r)
		if d>=120.:
			if r<2000:near=maxf(near,a)
			else:far=maxf(far,a)
			if a>scenic:
				scenic=a;dist=float(r);point=q;margin=minf(minf(q.x-b.position.x,b.end.x-q.x),minf(q.y-b.position.y,b.end.y-q.y))
	return {"angle_deg":angle,"distance_m":distance,"scenic_angle_deg":scenic,"scenic_distance_m":dist,"scenic_xz":[point.x,point.y],"peak_edge_margin_m":margin,"near_layer_angle":near,"far_layer_angle":far}
func water(p:IrishRegionalTerrain,q:Vector2)->void:
	p.dingle_layered_apron_active=false;var y:=p.collision_height(q.x,q.y);var s:=p.meadow_water_site_at(q.x,q.y);var l:=p.meadow_water_level(q.x,q.y)
	p.dingle_layered_apron_active=true;var y1:=p.collision_height(q.x,q.y);var s1:=p.meadow_water_site_at(q.x,q.y);var l1:=p.meadow_water_level(q.x,q.y);wet_test+=1
	if s>=0:wet_count+=1
	if y!=y1 or s!=s1 or l!=l1:wet_errors+=1
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0);var active:bool=p.dingle_layered_apron_active;var requested:=ExperimentalFeatures.runtime_requested(&"irish_dingle_layered_uplands")
	check(active==requested and p.dingle_apron_active and not p.near_landforms_active and not p.broad_landforms_active,"actual independent new visual flag and physical relief alternatives OFF")
	var initial_cache:int=p.dingle_layered_apron_field.values.size()
	check(initial_cache==52891 if active else initial_cache==0,"ordinary positive native source or explicit negative empty cache")
	if not active:check(p.dingle_layered_apron_field.configure(),"independent source comparison cache only; runtime remains disabled")
	check(p.dingle_layered_apron_field.source_sha==U.SOURCE_SHA,"complete native source digest")
	var old:=ring(p,false);var new:=ring(p,true)
	check(old.bounds==[-1760.,-2080.,4640.,4160.] and new.bounds==[-2784.,-3104.,6688.,6208.],"exact +1024m 32m aligned extension each side")
	check(new.posts>=old.posts*1.6 and new.finite==new.posts and new.margin_posts>4.,"actual complete ring/normal source coverage, no fill")
	check(old.seam_errors==0 and new.seam_errors==0 and old.seams==new.seams,"exact playable physical seam")
	check(new.distal>10000 and new.distal==new.distal_exact,"actual distal visual vertices exact source")
	check(new.max_transition_grade<=.75,"no artificial visual boundary wall; actual transition grade")
	var physical:=PackedFloat32Array();physical.resize(721*481);var errors:=0;var i:=0
	for ix in 721:
		for iz in 481:
			var x:=float(ix*2-160);var z:=float(iz*2-480);p.dingle_layered_apron_active=false;var a:=p.height(x,z);p.dingle_layered_apron_active=true;var b:=p.height(x,z);physical[i]=a;i+=1
			if a!=b:errors+=1
	check(errors==0,"complete actual 346801 physical terrain vertices unchanged")
	for ix:int in range(90,841,2):
		var x:=float(ix);var c:=M.river_center(x,true)
		for j:int in range(-24,25):water(p,Vector2(x,c+float(j)))
	for site in p.meadow_pond_sites:
		var c:Vector2=site.center;var r:Vector2=site.radii
		for ii:int in range(-ceili(r.x*1.5),ceili(r.x*1.5)+1):
			for j:int in range(-ceili(r.y*1.5),ceili(r.y*1.5)+1):water(p,c+Vector2(ii,j))
	for ix:int in range(560,659):
		var x:=float(ix);var c:=T.center(x)
		for j:int in range(-12,13):water(p,Vector2(x,c+float(j)*.5))
	check(wet_test==25090 and wet_count>=4000 and wet_errors==0,"actual canonical all water sites, levels and collision unchanged")
	var rows:Array=[];var raised:=0;var strongest:=0.;var center:=0.;var interior:=0;var valley:=false;var max_angle:=-90.
	for o:Vector2 in [Vector2(-12,0),Vector2(450,-78),Vector2(750,270)]:
		for h:int in range(-90,91,5):
			var a:=horizon(p,o,float(h),false);var b:=horizon(p,o,float(h),true);var delta:float=float(b.scenic_angle_deg)-float(a.scenic_angle_deg)
			if o==Vector2(-12,0):
				if abs(h)<=60:
					if delta>=1.5:raised+=1
					strongest=maxf(strongest,delta);max_angle=maxf(max_angle,float(b.scenic_angle_deg))
					if float(b.scenic_angle_deg)>1.5 and float(b.peak_edge_margin_m)>=128.:interior+=1
					if h==0:center=delta
				if float(b.scenic_angle_deg)<1.:valley=true
			rows.append({"observer":[o.x,o.y],"heading":h,"old":a,"new":b,"scenic_delta":delta})
	check(raised>=8 and strongest>=3. and center>=2.,"actual first-view scenic horizon multiple directions materially distinct")
	check(interior>=8 and max_angle<=12. and valley,"actual source interior ridge and open valley, no surrounding wall")
	p.dingle_layered_apron_active=active
	print("IRISH_DINGLE_LAYERED_ACTUAL_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"active":active,"initial_cache":initial_cache,"source_sha256":p.dingle_layered_apron_field.source_sha,"old":old,"new":new,"physical_posts":physical.size(),"physical_errors":errors,"physical_sha256":digest(physical),"water_samples":wet_test,"wet_count":wet_count,"wet_errors":wet_errors,"forward_raised":raised,"strongest_delta":strongest,"center_delta":center,"high_interior":interior,"open_valley":valley,"max_forward_angle":max_angle,"directions":rows}));quit(0 if failures.is_empty() else 1)
