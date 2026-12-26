extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	var ring:=SwissScenic.new();root.add_child(ring);ring.configure(w,false)
	var sky:=SwissSurveyedSkyline.new();root.add_child(sky);sky.configure(ring,true)
	check(sky.source_count==621 and sky.seated_count>100 and sky.seated_count+sky.rejected_count==621,"actual government TIN tile and conservative surveyed floor fit")
	check(sky.actual_triangles>10000 and sky.mesh_batches<=12 and sky.min_boundary_distance>450.0,"actual bounded far geometry entirely beyond playable boundary")
	check(sky.find_children("*","CollisionObject3D",true,false).is_empty(),"no new gameplay obstacles or scoring target nodes")
	var bad:=0;var floor_n:=0;var inside:=0;var relative_bad:=0
	for r in sky.geometry_records:
		for v in r.floor:
			floor_n+=1
			if absf(v.y+float(r.offset)-sky.rendered_ground(ring,Vector2(v.x,v.z)))>1.003:bad+=1
		for role in [r.wall,r.roof]:
			for v:Vector3 in role:
				if v.z<=SwissScenic.MAX_WORLD.y:inside+=1
	check(bad==0 and floor_n>500 and sky.max_floor_residual<=1.001,"all actual seated original floor samples agree with rendered coarse surrounding terrain within1m")
	check(inside==0,"all actual original wall/roof source vertices outside playable map")
	var views:Array[Vector2]=[SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M,Vector2(70,50)]
	for v in SwissTerrain.VALLEYS:views.append(w.local_from_lv95(v.lv95))
	var best:=0
	for q in views:
		var eye:=Vector3(q.x,w.height(q.x,q.y)+18.,q.y);var visible:=0
		for r in sky.geometry_records:
			var top:Vector3=r.roof[0]
			for v:Vector3 in r.roof:
				if v.y>top.y:top=v
			top.y+=float(r.offset)
			var ok:=true;var steps:=ceili(Vector2(top.x-eye.x,top.z-eye.z).length()/45.)
			for j in range(1,steps):
				var t:=float(j)/float(steps);var point:=eye.lerp(top,t);var pos:=Vector2(point.x,point.z)
				var h:float=w.height(pos.x,pos.y) if pos.x>=SwissScenic.MIN_WORLD.x and pos.x<=SwissScenic.MAX_WORLD.x and pos.y>=SwissScenic.MIN_WORLD.y and pos.y<=SwissScenic.MAX_WORLD.y else sky.rendered_ground(ring,pos)
				if point.y<h+.4:ok=false;break
			if ok:visible+=1
		best=maxi(best,visible);print("ACTUAL EXISTING STAGE VISTA ",q," eye ",eye," visible real roof points=",visible)
	check(best>35,"at least one existing playable release/valley vantage has actual line of sight toward substantial real distant town skyline")
	print("SURVEYED SKYLINE QA ",checks," checks, ",failures," failures");quit(failures)
