extends SceneTree
# Independent actual authored 1m terrain priority-flood, including each
# hazard pool's surrounding 12m margin. No envelope is a reservoir merely
# because its SDF is labelled lava.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func push(heap:Array[Vector2],entry:Vector2)->void:
	var i:=heap.size();heap.append(entry)
	while i>0:
		var parent:=floori(float(i-1)*.5)
		if heap[parent].x<=entry.x:break
		heap[i]=heap[parent];i=parent
	heap[i]=entry
func pop(heap:Array[Vector2])->Vector2:
	var result:=heap[0];var tail:Vector2=heap.pop_back()
	if heap.is_empty():return result
	var i:=0
	while i*2+1<heap.size():
		var a:=i*2+1;var b:=a+1;var child:=a
		if b<heap.size() and heap[b].x<heap[a].x:child=b
		if tail.x<=heap[child].x:break
		heap[i]=heap[child];i=child
	heap[i]=tail
	return result
func survey(p:CalderaErodedRegion,i:int)->Dictionary:
	var pool:Vector4=CalderaRadialRegion.RADIAL_POOLS[i]
	var margin:=64. if i==0 else 12.
	var xmin:=floori(pool.x-pool.z-margin);var xmax:=ceili(pool.x+pool.z+margin)
	var zmin:=floori(pool.y-pool.w-margin);var zmax:=ceili(pool.y+pool.w+margin)
	var w:=xmax-xmin+1;var h:=zmax-zmin+1
	var elev:=PackedFloat64Array();var mask:=PackedByteArray();var fill:=PackedFloat64Array();var seen:=PackedByteArray()
	var heap:Array[Vector2]=[];var count:=0;var min_y:=INF;var max_y:=-INF;var lowest:=-1
	for z in h:
		for x in w:
			var id:=z*w+x;var y:=p.height(x+xmin,z+zmin)
			var actual:=Vector2(x+xmin,z+zmin)
			var wet:=((actual-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)).length()<1. and p.lava_signed_distance(x+xmin,z+zmin)<0.
			elev.append(y);fill.append(y);mask.append(int(wet));seen.append(0)
			if wet:
				count+=1
				if y<min_y:min_y=y;lowest=id
				max_y=maxf(max_y,y)
			if x==0 or z==0 or x==w-1 or z==h-1:
				seen[id]=1;push(heap,Vector2(y,id))
	while not heap.is_empty():
		var q:=pop(heap);var id:=int(q.y);var z:=floori(float(id)/w);var x:=id%w
		for dz in range(-1,2):
			for dx in range(-1,2):
				var a:=z+dz;var b:=x+dx
				if a<0 or b<0 or a>=h or b>=w:continue
				var j:=a*w+b
				if seen[j]!=0:continue
				seen[j]=1;fill[j]=maxf(elev[j],float(q.x));push(heap,Vector2(fill[j],j))
	var dep:=0.;var depressed:=0
	for j in elev.size():
		if mask[j]==0:continue
		dep=maxf(dep,fill[j]-elev[j]);depressed+=int(fill[j]-elev[j]>.02)
	return {"pool":i,"sampled_posts":elev.size(),"hazard_posts":count,"minimum":min_y,"maximum":max_y,"maximum_closed_depth":dep,"depressed_hazard_posts":depressed,"lowest_xz":[xmin+lowest%w,zmin+floori(float(lowest)/w)],"lowest_spill":fill[lowest]}
func run()->void:
	var p:=CalderaErodedRegion.new();p.configure()
	check(p.fine_spacing_m==1,"actual one-metre physical grid")
	var reports:Array[Dictionary]=[]
	for i in 5:reports.append(survey(p,i))
	check(reports[0].hazard_posts==1649 and reports[0].depressed_hazard_posts==1649 and absf(float(reports[0].maximum_closed_depth)-49.33461)<.005 and reports[0].lowest_xz==[36,4],"actual crater closed depression across entire rim/outside and measured-grid fill-to-spill depth")
	for i in range(1,5):
		check(float(reports[i].maximum_closed_depth)<.002 and reports[i].depressed_hazard_posts==0 and float(reports[i].maximum)-float(reports[i].minimum)>25.,"exterior hazard %d drains on real steep terrain: no fabricated reservoir"%i)
	var r:=CalderaLavaReservoir.new();var data:=r.build(p)
	check(not data.is_empty() and r.wet_posts>=20 and r.wall_margin>.03 and absf(r.floor_level-748.921740866508)<.005,"validated local shallow partial fill within actual crater basin")
	if data.is_empty():r.free();quit(2);return
	var v:PackedVector3Array=data.vertices;var depths:PackedVector2Array=data.depths
	var wholly_wet:=true;var flat:=true;var depth_error:=0.;var max_d:=0.;var min_d:=INF
	for i in v.size():
		var q:=v[i];var d:=q.y-p.collision_height(q.x,q.z)
		wholly_wet=wholly_wet and p.lava_signed_distance(q.x,q.z)<0. and d>=.008
		flat=flat and absf(q.y-r.level)<.0001
		depth_error=maxf(depth_error,absf(d-depths[i].x));max_d=maxf(max_d,d);min_d=minf(min_d,d)
	check(wholly_wet and flat and depth_error<.0002 and max_d<=.2001,"true horizontal planar free surface lies only above actual submerged physical triangles")
	check(r.area_m2>10. and r.area_m2<30. and r.volume_m3>0. and r.volume_m3<r.area_m2*.20 and r.triangle_count>=20,"bounded physically contained shallow visual area and volume")
	check(r.level<float(reports[0].lowest_spill)-40.,"partial fill physical spill constraint; no artificial deep lake")
	print("RESERVOIR_TOPOLOGY ",JSON.stringify({"pools":reports,"area_m2":r.area_m2,"volume_m3":r.volume_m3,"level":r.level,"floor":r.floor_level,"min_depth":min_d,"max_depth":max_d,"depth_error":depth_error,"wall_margin":r.wall_margin,"wet_posts":r.wet_posts,"triangles":r.triangle_count}))
	r.free();print("CALDERA RESERVOIR TOPOLOGY QA ",tests," checks, ",failures," failures");quit(int(failures>0))
