extends SceneTree
## Survey every 40m post of the actual eroded fictional 4.48km map. Independent
## CPU mirror of the integer-hashed world field; no terrain/trajectory edits.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var profile:=CalderaErodedRegion.new();profile.configure()
	var count:=0;var hazard_count:=0;var valid:=true;var bins:Dictionary={};var min_w:=Vector4.ONE;var max_w:=Vector4.ZERO;var fresh_sum:=0.;var fresh_count:=0;var far_sum:=0.;var far_count:=0
	for z in range(-2220,2221,40):
		for x in range(-2220,2221,40):
			var p:=Vector2(x,z);var d:=profile.lava_signed_distance(x,z)
			if d<0.:hazard_count+=1;continue
			var y:=profile.height(x,z);var n:=profile.normal_at(x,z);var w:=CalderaLithofacies.weights(Vector3(x,y,z),n,d)
			valid=valid and w.is_finite() and w.x>=0. and w.y>=0. and w.z>=0. and w.w>=0. and is_equal_approx(w.x+w.y+w.z+w.w,1.)
			for i in 4:min_w[i]=minf(min_w[i],w[i]);max_w[i]=maxf(max_w[i],w[i])
			var q:=p-CalderaRadialRegion.CRATER;var sector:=int(floorf(fposmod(q.angle()+TAU/16.,TAU)/(TAU/8.)));var band:=mini(4,int(q.length()/450.));var key:="%d/%d"%[sector,band]
			if not bins.has(key):bins[key]={"n":0,"strong":[0,0,0,0],"avg":[0.,0.,0.,0.]}
			var row:Dictionary=bins[key];row.n+=1
			for i in 4:row.strong[i]+=int(w[i]>.25);row.avg[i]+=w[i]
			if d<18.:fresh_sum+=w.y;fresh_count+=1
			elif d>100.:far_sum+=w.y;far_count+=1
			count+=1
	check(valid and count>12000,"actual whole-map normalized four scan weights")
	check(bins.size()==40,"eight bearings x five terrain-distance bands")
	check(max_w.x>.9 and max_w.y>.8 and max_w.z>.65 and max_w.w>.65,"all four distinct scan units achieve substantial dominance")
	var varied:=true
	for key in bins:
		var row:Dictionary=bins[key];var types:=0
		for i in 4:types+=int(row.strong[i]>0);row.avg[i]/=float(row.n)
		varied=varied and types>=3
		print("LITHOFACIES_ZONE ",key," ",JSON.stringify(row))
	check(varied,"at least three substantial actual material types per survey band")
	check(fresh_count>20 and fresh_sum/fresh_count>far_sum/maxi(1,far_count)+.25,"real lava-adjacent cooled crust is darker exposed rock, dry surface remains separate")
	for file in ["mountain.gdshader","mountain_web.gdshader"]:
		var shader:Shader=load("res://shaders/"+file)
		check(shader!=null and shader.code.contains("lith_albedo") and shader.code.contains("caldera_lithofacies.gdshaderinc"),file+" shared field actual shader binding")
	check(FileAccess.get_file_as_string("res://scripts/caldera_terrain3d_bridge.gd").contains("lith_weights(v_vertex"),"optional clipmap shares same visual field")
	for id in ["rock_ground","caldera_dark_rock","rocks_ground_01","rock_ground_02"]:
		for channel in ["albedo","normal","roughness"]:
			var t:Texture2D=load("res://assets/terrain/%s_%s.jpg"%[id,channel]);check(t!=null and t.get_width()>=512 and t.get_height()>=512,"actual PBR scan "+id+"/"+channel)
	print("LITHOFACIES_COUNTS ",JSON.stringify({"dry":count,"hazard":hazard_count,"bands":bins.size(),"fresh_exposed_mean":fresh_sum/maxi(1,fresh_count),"far_exposed_mean":far_sum/maxi(1,far_count),"max":str(max_w),"min":str(min_w)}))
	print("CALDERA LITHOFACIES QA ",tests," checks, ",failures," failures")
	quit(int(failures>0))
