extends SceneTree
## CPU mirror of the exact common shader's analytic field. Sample live authored
## rugged height/normal + exact lava SDF throughout all play-area cells, not
## selected camera views. CPU field check is not GPU visual acceptance.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func weights(p:Vector2,y:float,n:Vector3,hazard:float)->Vector3:
	var v:=p-Vector2(50,0);var r:=v.length();var a:=atan2(v.y,v.x) if r>.001 else 0.
	var slope:=1.-absf(n.normalized().y)
	var warp:=sin(p.x*.008+p.y*.004)*.54+sin(p.y*.012-p.x*.003)*.31
	var strata:=sin(a*5.+r*.008+warp*2.7)*.48+sin(p.x*.021-p.y*.011+warp)*.30+sin(p.y*.039+p.x*.018)*.22
	var ash_field:=.50+.24*sin(p.x*.005+p.y*.009+warp)+.17*sin(p.x*.017-p.y*.013)+.09*sin(p.y*.046+p.x*.033)
	var fresh:=1.-smoothstep(8.,95.,hazard);var high:=smoothstep(100.,730.,y)
	var bedrock:=smoothstep(.07,.34,slope+strata*.065+fresh*.07)
	var scoria:=smoothstep(-.26,.53,strata+(.42-fresh*.24)*high)*(1.-bedrock)*.88
	var ash:=smoothstep(.22,.80,ash_field+.20*(1.-high))*(1.-bedrock)*(1.-scoria)*.93
	return Vector3(bedrock,scoria,ash)
func run()->void:
	var profile:=CalderaRadialRegion.new();profile.configure();profile.enable_rugged_geology()
	var count:=0;var lava:=0;var valid:=true
	var bins:Dictionary={};var min_w:=Vector3.ONE;var max_w:=Vector3.ZERO
	for z in range(-2220,2221,40):
		for x in range(-2220,2221,40):
			var p:=Vector2(x,z);var d:=profile.lava_signed_distance(x,z)
			if d<0.:lava+=1;continue
			var y:=profile.height(x,z);var n:=profile.normal_at(x,z);var w:=weights(p,y,n,d)
			valid=valid and w.is_finite() and w.x>=0. and w.y>=0. and w.z>=0. and w.x<=1. and w.y<=1. and w.z<=1.
			min_w=min_w.min(w);max_w=max_w.max(w)
			var q:=p-Vector2(50,0);var bearing:=int(floorf(fposmod(q.angle()+TAU/16.,TAU)/(TAU/8.)))
			var band:=mini(4,int(q.length()/450.))
			var key:="%d/%d"%[bearing,band]
			if not bins.has(key):bins[key]={"n":0,"bedrock":0,"scoria":0,"ash":0,"quiet":0,"min":[1.,1.,1.],"max":[0.,0.,0.]}
			var row:Dictionary=bins[key];row.n+=1;row.bedrock+=int(w.x>.20);row.scoria+=int(w.y>.25);row.ash+=int(w.z>.25);row.quiet+=int(w.length()<.22)
			for i in 3:row.min[i]=minf(row.min[i],w[i]);row.max[i]=maxf(row.max[i],w[i])
			count+=1
	check(valid and count>12000,"entire 4.48km square 40m grid finite normalized field ("+str(count)+" dry posts)")
	check(bins.size()==40,"all eight bearings and five distance bands measured")
	check(max_w.x>.9 and max_w.y>.8 and max_w.z>.8,"actual field reaches distinct exposed rock, coarse scoria and ash")
	var variety:=true
	for id in bins:
		var row:Dictionary=bins[id]
		var kinds:=int(row.bedrock>0)+int(row.scoria>0)+int(row.ash>0)
		if kinds<2:variety=false
		print("FULLMAP BAND ",id," ",JSON.stringify(row))
	check(variety,"at least two measurable geological materials in every bearing-distance band")
	for p in ["mountain.gdshader","mountain_web.gdshader"]:
		var shader:Shader=load("res://shaders/"+p)
		check(shader!=null and shader.code.contains("caldera_geology_weights") and shader.code.contains("caldera_geology_material.gdshaderinc"),p+" actual common shader include wired")
	check(FileAccess.get_file_as_string("res://scripts/caldera_terrain3d_bridge.gd").contains("caldera_geology_material.gdshaderinc"),"optional native clipmap uses same stage-wide field")
	for file in ["rock_ground","caldera_dark_rock","rocks_ground_01","rock_ground_02"]:
		for channel in ["albedo","normal","roughness"]:
			var tex:Texture2D=load("res://assets/terrain/%s_%s.jpg"%[file,channel])
			check(tex!=null and tex.get_width()>=512 and tex.get_height()>=512,"actual PBR source "+file+"/"+channel)
	print("FULLMAP MATERIAL QA ",tests," checks, ",failures," failures. dry=",count," actual lava=",lava," field min=",min_w," max=",max_w)
	quit(failures)
