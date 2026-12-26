extends SceneTree
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.build()
	var p:=w.summit_position();check(w.radial_launch and absf(w.altitude_m(p.y)-2840.7915)<.01,"selected surveyed highest summit is true-scale2840.79m")
	for i in 8:
		var a:=float(i)*TAU/8.;var d:=Vector2(sin(a),-cos(a));var q:=Vector2(p.x,p.z)+d*50.0
		var h:=w.height(q.x,q.y);check(p.y-h>3.0 and w.destination_bearing_index(Vector3(q.x,h,q.y))==i and absf(w.progress_distance(Vector3(q.x,h,q.y))-50.0)<.01,"%d° actual descent and radial compass progress, %.1fm lower at 50m"%[i*45,p.y-h])
	for site in SwissTerrain.VALLEYS.slice(4):
		var q:=w.local_from_lv95(site.lv95);var target:=Vector3(q.x,w.height(q.x,q.y)+22,q.y);var eye:=p+Vector3.UP*12;var min_clear:=INF
		for i in range(1,500):
			var q3:=eye.lerp(target,float(i)/500);min_clear=minf(min_clear,q3.y-w.height(q3.x,q3.z))
		print("TRUE SUMMIT VIEW ",site.name," distance=",eye.distance_to(target)," clearance=",min_clear)
		check(min_clear>0 and eye.distance_to(target)>3000,"measured unobstructed view to planned "+str(site.name)+" valley church")
	check(w.outside_map(Vector3(6000,1000,0)) and w.destination_bearing_index(p)==-1,"actual map failure boundary remains, no forced destination at launch")
	print("SWISS RADIAL GEOMETRY QA %d assertions, %d failures"%[tests,failed]);quit(failed)
