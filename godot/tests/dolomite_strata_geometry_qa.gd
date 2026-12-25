extends SceneTree
## Compare real original and experimental 1m terrain derivatives over all
## eight sectors, five altitude bands, actual stream and Jolt parity.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func stats(a:Array[float])->Dictionary:
	a.sort();return {"count":a.size(),"p50":a[a.size()/2],"p95":a[int(a.size()*.95)],"p99":a[int(a.size()*.99)],"max":a.back()}
func run()->void:
	var old:=DolomiteRadialTerrain.new();old.configure();old.enable_dense_geometry()
	var p:=DolomiteStrataTerrain.new();p.configure();p.enable_dense_geometry()
	var max_delta:=0.0;var min_delta:=INF;var max_at:=Vector2.ZERO;var changed:=0;var protected:=0;var protect_error:=0.0;var total:=0;var sum_delta:=0.0
	var old_min:=INF;var old_max:=-INF;var new_min:=INF;var new_max:=-INF
	for x in range(-2560,2561,32):
		for z in range(-2560,2561,32):
			var q:=Vector2(x,z)-DolomiteRadialTerrain.ORIGIN;var r:=q.length();var f:=r/p.radius_at(atan2(q.x,-q.y))
			var h:=p.height(x,z);var prev:=old.height(x,z);var d:=h-prev
			if absf(d)>max_delta:max_delta=absf(d);max_at=Vector2(x,z)
			min_delta=minf(min_delta,d);sum_delta+=absf(d);total+=1
			old_min=minf(old_min,prev);new_min=minf(new_min,h);old_max=maxf(old_max,prev);new_max=maxf(new_max,h)
			if r<=150.0 or f>=.93:protected+=1;protect_error=maxf(protect_error,absf(d))
			if absf(d)>5.0:changed+=1
	check(p.minimum==old.minimum and p.maximum==old.maximum and p.fine_spacing_m==old.fine_spacing_m and p.radial_launch,"original 5.12km map and exact 1m physical grid")
	var old_layout:=DolomiteRadialTargetLayout.generate(old);var new_layout:=DolomiteRadialTargetLayout.generate(p)
	check(old_layout==new_layout and old_layout.size()==90,"original 90 actual authored site/kind order and horizontal coordinates exactly preserved")
	check(protect_error<.0001 and protected>1000,"original complete crown, receiving basin and outside boundary geometry preserved")
	check(max_delta>36.0 and max_delta<95.0 and changed>250 and sum_delta/total<15.0,"meaningful broad actual exposed relief; bounded local physical change")
	check(absf((new_max-new_min)-(old_max-old_min))<8.0,"original overall elevation range retained")
	print("STRATA FULL MAP ",JSON.stringify({"total":total,"protected":protected,"protected_error_m":protect_error,"changed_over_5m":changed,"max_delta":max_delta,"min_delta":min_delta,"max_site":[max_at.x,max_at.y],"mean_abs_delta":sum_delta/total,"old_range":[old_min,old_max],"new_range":[new_min,new_max]}))
	var all_old:Array[float]=[];var all_new:Array[float]=[];var all_old_c:Array[float]=[];var all_new_c:Array[float]=[]
	var region_max:=0.0
	for sector in 8:
		var a:=TAU*sector/8.0+PI/8.0
		for frac in [.17,.31,.47,.63,.79]:
			var q:=p.radial_site(a,p.radius_at(a)*float(frac)).round()
			var s0:Array[float]=[];var s1:Array[float]=[];var c0:Array[float]=[];var c1:Array[float]=[]
			for dx in range(-15,16):
				for dz in range(-15,16):
					var pt:=q+Vector2(dx,dz)
					for j in 2:
						var v:RegionalTerrainScale=old if j==0 else p
						var h:=v.height(pt.x,pt.y);var w:=v.height(pt.x-1,pt.y);var e:=v.height(pt.x+1,pt.y);var n:=v.height(pt.x,pt.y-1);var s:=v.height(pt.x,pt.y+1)
						var slope:=maxf(maxf(absf(w-h),absf(e-h)),maxf(absf(n-h),absf(s-h)))
						var curve:=maxf(absf(w+e-2*h),absf(n+s-2*h))
						if j==0:s0.append(slope);c0.append(curve);all_old.append(slope);all_old_c.append(curve)
						else:s1.append(slope);c1.append(curve);all_new.append(slope);all_new_c.append(curve)
			var snew:=stats(s1);region_max=maxf(region_max,snew.max)
			print("STRATA WINDOW ",JSON.stringify({"sector":sector,"fraction":frac,"xy":[q.x,q.y],"old_slope":stats(s0),"new_slope":snew,"old_curvature":stats(c0),"new_curvature":stats(c1)}))
	var total_s:=stats(all_new);var total_c:=stats(all_new_c)
	print("STRATA DERIVATIVES ",JSON.stringify({"windows":40,"old_slope":stats(all_old),"new_slope":total_s,"old_curvature":stats(all_old_c),"new_curvature":total_c}))
	check(region_max<4.2 and float(total_s.p99)<2.5 and float(total_c.p99)<.6,"bounded actual 1m shoulder derivatives; no extreme metre-scale needle spikes")
	for sector in 8:
		var a:=TAU*sector/8.0;var q:=p.radial_site(a,100.0);var d:=p.destination_positions()[sector]
		check(p.height(q.x,q.y)<p.height(-12,0)-20.0 and p.destination(d)==sector and absf(d.y-old.destination_positions()[sector].y)<.0001,"actual radial descent and unchanged geographical outlet "+str(sector))
	var land:=Node3D.new();root.add_child(land)
	var surface:=StaticBody3D.new();surface.collision_layer=1;land.add_child(surface)
	var stream:=RegionalTerrainStream.new();land.add_child(stream);stream.configure(land,p,surface,null)
	var positions:Array[Vector2]=[Vector2(-12.2,.3),max_at+Vector2(.27,.44)]
	for sector in 8:
		var a:=TAU*sector/8.0+PI/8.0
		positions.append(p.radial_site(a,p.radius_at(a)*(.18+.075*sector))+Vector2(.31,.43))
	var max_ray:=0.0;var max_face:=0.0
	for q in positions:
		var h:=p.collision_height(q.x,q.y);var pos:=Vector3(q.x,h,q.y)
		stream.sync(pos)
		for i in 2:await physics_frame
		var query:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*30.0,pos-Vector3.UP*30.0,1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(query)
		var err:=absf(float(hit.get("position",Vector3.INF).y)-h);max_ray=maxf(max_ray,err)
		check(hit.get("collider")==surface and err<.025,"exact actual Jolt shoulder/crown ray "+str(q))
		var key:=stream._key(pos);var data:Dictionary=stream._prepare_dense_arrays(key)
		var vertices:PackedVector3Array=data.arrays[Mesh.ARRAY_VERTEX];var origin:=stream._origin(key)
		for i in range(0,vertices.size(),257):
			var v:=vertices[i]+origin;max_face=maxf(max_face,absf(v.y-p.height(v.x,v.z)))
	check(max_face<.025 and stream.peak_fine<=6 and stream.peak_collision_triangles<=307200,"actual emitted mesh posts and bounded local physical collision")
	print("STRATA PHYSICAL ",JSON.stringify({"max_jolt_height_error_m":max_ray,"max_emitted_mesh_post_error_m":max_face,"stream":stream.snapshot()}))
	print("DOLOMITE STRATA QA ",checks-bad,"/",checks);quit(bad)
