extends SceneTree
# Actual source and geometry-only silhouette evaluation, not native raster.
const A=preload("res://scripts/scenic_terrain_apron.gd")
const D=preload("res://scripts/irish_dingle_apron.gd")
const ORIGINAL=preload("res://tests/irish_dingle_original_scenic.gd")
const PHYSICAL_SHA:="21287ba16e1cbe0cc1387ba3d505a8bdb773e85834705e5309fdf221a82c66b5"
const CAMS:=[Vector2(0.,0.),Vector2(400.,-120.),Vector2(940.,-350.)]
var checks:=0
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label)
func _initialize()->void:
	var p:=IrishRegionalTerrain.new();p.configure(0)
	var requested:=ExperimentalFeatures.runtime_requested(&"irish_dingle_skyline")
	var active:=p.dingle_apron_active
	var actual_posts:=p.dingle_apron_field.values.size()
	check(p.rolling_meadows_active and p.far_geomorph_active and p.opw_field_relief_active and p.lower_brook_active,"actual full terrain parent")
	check(active==requested and actual_posts==(23707 if active else 0),"actual optional source receipt and negative")
	if not active:check(p.dingle_apron_field.configure(),"independent QA-only source load")
	var f:=p.dingle_apron_field
	check(f.source_sha==D.SOURCE_SHA and f.values.size()==23707,"actual complete verified source data")
	var grid:=PackedFloat64Array()
	for x in range(-160,1281,8):
		for z in range(-480,481,8):grid.append(p.height(float(x),float(z)))
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(grid.to_byte_array())
	var digest:=h.finish().hex_encode()
	check(digest==PHYSICAL_SHA,"exact restored far playable physical grid unchanged")
	var bounds:=A.bounds(p)
	var min_uv:=Vector2(INF,INF);var max_uv:=Vector2(-INF,-INF)
	var valid:=0;var nonfinite:=0;var altered:=0;var max_delta:=0.;var old_min:=INF;var old_max:=-INF;var min_h:=INF;var max_h:=-INF
	var distal:=0;var source_exact:=0;var source_min:=INF;var source_max:=-INF
	var edge:=0;var edge_exact:=0;var near_edge_error:=0.;var near_normal_error:=0.
	var old_ring:=PackedFloat64Array();var original_exact:=0;var original_normal_exact:=0;var normal_checks:=0
	# Exact actual common 32m ring lattice; compare the old function to the
	# new optional field at identical coordinates, not render sampling counts.
	for x in range(-1760,2881,32):
		for z in range(-2080,2081,32):
			var q:=Vector2(x,z)
			var c:=A.clamped_point(q,p);var d:=q.distance_to(c)
			if d<.00001:continue
			var uv:=f.source_uv(q);min_uv=min_uv.min(uv);max_uv=max_uv.max(uv)
			var src:=f.sample(q)
			if is_finite(src):
				valid+=1;source_min=minf(source_min,src);source_max=maxf(source_max,src)
			else:nonfinite+=1
			p.dingle_apron_active=false;var y0:=A.height(q,p);old_ring.append(y0)
			if y0==ORIGINAL.height(q,p):original_exact+=1
			if (x+1760)%160==0 and (z+2080)%160==0:
				normal_checks+=1
				if A.normal(q,p)==ORIGINAL.normal(q,p):original_normal_exact+=1
			p.dingle_apron_active=true;var y1:=A.height(q,p)
			old_min=minf(old_min,y0);old_max=maxf(old_max,y0);min_h=minf(min_h,y1);max_h=maxf(max_h,y1)
			var delta:=absf(y1-y0);max_delta=maxf(max_delta,delta)
			if delta>5.:altered+=1
			if d>=D.TRANSITION:
				distal+=1
				if y1==f.height(q):source_exact+=1
	for x in range(-160,1281,8):
		for side in [-1,1]:
			var q:=Vector2(x,480*side);var e:=p.height(q.x,q.y)
			edge+=1
			if A.height(q,p)==e:edge_exact+=1
			var outer:=q+Vector2(0.,float(side)*.01)
			p.dingle_apron_active=false;var h0:=A.height(outer,p);var n0:=A.normal(outer,p)
			p.dingle_apron_active=true;var h1:=A.height(outer,p);var n1:=A.normal(outer,p)
			near_edge_error=maxf(near_edge_error,absf(h1-h0));near_normal_error=maxf(near_normal_error,n1.distance_to(n0))
	for z in range(-472,473,8):
		for side in [-1,1]:
			var q:=Vector2(-160 if side<0 else 1280,z);var e:=p.height(q.x,q.y)
			edge+=1
			if A.height(q,p)==e:edge_exact+=1
			var outer:=q+Vector2(float(side)*.01,0.)
			p.dingle_apron_active=false;var h0:=A.height(outer,p);var n0:=A.normal(outer,p)
			p.dingle_apron_active=true;var h1:=A.height(outer,p);var n1:=A.normal(outer,p)
			near_edge_error=maxf(near_edge_error,absf(h1-h0));near_normal_error=maxf(near_normal_error,n1.distance_to(n0))
	check(bounds.position==Vector2(-1760,-2080) and bounds.end==Vector2(2880,2080),"unchanged complete outer footprint")
	check(valid>15000 and nonfinite==0 and min_uv.x>0. and min_uv.y>0. and max_uv.x<D.WIDTH-1 and max_uv.y<D.HEIGHT-1,"every actual ring source sample strictly inside verified crop")
	check(edge==600 and edge_exact==edge and near_edge_error<.00001 and near_normal_error<.00001,"exact playable seam and near-continuity")
	check(original_exact==valid and original_normal_exact==normal_checks,"explicit OFF exact original source height and sampled normals")
	check(source_exact==distal and distal>10000,"actual distal geometry exclusively verified source")
	check(altered>5000 and max_h>old_max+40. and max_delta>50.,"substantial distinct silhouette relief")
	var horizons:Array=[]
	for cam:Vector2 in CAMS:
		var eye:=p.height(cam.x,cam.y)+1.5
		var horizon0:Array=[];var horizon1:Array=[]
		for deg in range(0,360,10):
			var dir:=Vector2(cos(deg_to_rad(deg)),sin(deg_to_rad(deg)))
			var a0:=-90.;var a1:=-90.
			for dist in range(40,4001,40):
				var q:=cam+dir*float(dist)
				if not bounds.has_point(q):break
				p.dingle_apron_active=false;var h0:=A.height(q,p)
				p.dingle_apron_active=true;var h1:=A.height(q,p)
				a0=maxf(a0,rad_to_deg(atan2(h0-eye,float(dist))));a1=maxf(a1,rad_to_deg(atan2(h1-eye,float(dist))))
			horizon0.append(a0);horizon1.append(a1)
		var changed:=0;var max_angle:=0.
		for i in horizon0.size():
			var delta:=absf(float(horizon1[i])-float(horizon0[i]))
			if delta>1.:changed+=1
			max_angle=maxf(max_angle,delta)
		horizons.append({"xz":[cam.x,cam.y],"observer_y":eye,"changed_gt_1deg":changed,"max_angle_delta_deg":max_angle,"before":horizon0,"after":horizon1})
	p.dingle_apron_active=active
	check(horizons[0].changed_gt_1deg+horizons[1].changed_gt_1deg+horizons[2].changed_gt_1deg>5,"actual geographic silhouette angular variation")
	print("IRISH_DINGLE_APRON_PROFILE ",JSON.stringify({"checks":checks,"failures":failures,"requested":requested,"active":active,"actual_source_posts":actual_posts,"physical_sha":digest,"ring_valid":valid,"ring_nonfinite":nonfinite,"source_uv_min":[min_uv.x,min_uv.y],"source_uv_max":[max_uv.x,max_uv.y],"source_min":source_min,"source_max":source_max,"edge_posts":edge,"edge_exact":edge_exact,"near_edge_error":near_edge_error,"near_normal_error":near_normal_error,"distal_source_exact":source_exact,"distal_total":distal,"negative_original_exact":original_exact,"negative_original_normal_exact":original_normal_exact,"negative_original_normal_checks":normal_checks,"old_min_max":[old_min,old_max],"new_min_max":[min_h,max_h],"changed_gt_5m":altered,"max_delta_m":max_delta,"horizons":horizons}))
	quit(0 if failures.is_empty() else 1)
