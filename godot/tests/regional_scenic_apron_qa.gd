extends SceneTree
## Pure exact regional height geometry boundary and actual streamed map
## invariants. Far apron has NO terrain collision or gameplay path changes.
const A=preload("res://scripts/scenic_terrain_apron.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func run()->void:
	var profiles:Array[RegionalTerrainScale]=[IrishRegionalTerrain.new(),RegionalTerrainScale.new(),DolomiteRadialTerrain.new(),CalderaRegion.new(),CalderaRadialRegion.new()]
	var stages:Array[int]=[0,1,2,3,3]
	for i in profiles.size():
		var p:=profiles[i];p.configure(stages[i]);var lo:=p.minimum;var hi:=p.maximum
		var bounds:=p.dimensions();var ax:=A.axis(lo.x,hi.x,float(p.coarse_spacing_m));var az:=A.axis(lo.y,hi.y,float(p.coarse_spacing_m))
		check(ax.inside.size()==roundi(bounds.x/p.coarse_spacing_m)+1 and az.inside.size()==roundi(bounds.y/p.coarse_spacing_m)+1,"actual exact coarse edge grid profile "+str(i))
		check(ax.low[-1]==lo.x and ax.high[0]==hi.x and az.low[-1]==lo.y and az.high[0]==hi.y and ax.full.size()==ax.low.size()+ax.inside.size()+ax.high.size()-2,"shared strips align at every corner/edge "+str(i))
		var edge_error:=0.0;var normal_error:=0.0;var safe:=true
		var max_old:=-INF;var max_new:=-INF;var min_new:=INF
		for j in 121:
			var z:=lerpf(lo.y,hi.y,float(j)/120.0);var x:=lerpf(lo.x,hi.x,float(j)/120.0)
			for k in 4:
				var edge:=Vector2(lo.x,z) if k==0 else (Vector2(hi.x,z) if k==1 else (Vector2(x,lo.y) if k==2 else Vector2(x,hi.y)))
				var dir:=Vector2.LEFT if k==0 else (Vector2.RIGHT if k==1 else (Vector2.UP if k==2 else Vector2.DOWN))
				edge_error=maxf(edge_error,absf(A.height(edge,p)-p.height(edge.x,edge.y)))
				var n:=A.normal(edge,p);var next:=A.normal(edge+dir*.01,p)
				normal_error=maxf(normal_error,n.distance_to(next));safe=safe and n.is_finite() and next.is_finite() and n.y>0.0
				var outer:=edge+dir*A.EXTRA_M
				max_old=maxf(max_old,p.height(outer.x,outer.y));max_new=maxf(max_new,A.height(outer,p));min_new=minf(min_new,A.height(outer,p))
		# Outer corners: formerly worst radial quadratic extrapolation.
		for sx in [-1,1]:
			for sz in [-1,1]:
				var corner:=Vector2(lo.x if sx<0 else hi.x,lo.y if sz<0 else hi.y)+Vector2(sx,sz)*A.EXTRA_M
				max_old=maxf(max_old,p.height(corner.x,corner.y));max_new=maxf(max_new,A.height(corner,p));min_new=minf(min_new,A.height(corner,p))
		check(edge_error<.000001 and safe and normal_error<.01,"exact original boundary height and continuous finite edge normal "+str(i))
		check(max_new<=[75.,155.,250.,230.,230.][i]+.001 and min_new>=0.0 and max_old>max_new,"bounded real visual horizon not unbounded playable extrapolation "+str(i))
		check(p.minimum==lo and p.maximum==hi and p.dimensions()==bounds,"scenic helper never modifies playable bounds "+str(i))
		print("SCENIC ENVELOPE profile=",i," old_outer_max=",max_old," new_outer_max=",max_new," min=",min_new," edge_height_error=",edge_error," edge_normal_jump=",normal_error)
	# Actual radial controller uses same unchanged measured physical height.
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual radial stage")
	var stream:RegionalTerrainStream=g.world.regional_stream
	var p:RegionalTerrainScale=g.world.regional_profile
	var q:=Vector2(p.maximum.x,p.maximum.y*.35)
	check(is_equal_approx(stream._scenic_height(q.x,q.y),p.height(q.x,q.y)) and stream._scenic_height(q.x+1600.0,q.y)<230.01,"actual installed scalloped regional stream uses bounded scenic adapter")
	check(g.world.outside_map(Vector3(q.x+1,p.height(q.x,q.y),q.y)),"former physical map boundary unchanged")
	check(stream.collider.collision_layer==1 and stream.fine.size()>0,"actual unchanged fine physical collision tiles")
	g._select_tire(5);g.aim_slider.value=90.0;g.power_slider.value=g.power_slider.max_value;g.slow_enabled=false;g.launch()
	for i in 480:await physics_frame
	print("SCENIC REAL PHYSICS ",JSON.stringify({"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"mass":g.tire.mass,"heat":g.heat,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"state":g.state,"path":g.total_path}))
	check(g.tire.position.is_finite() and g.total_path>0.0,"actual normal radial launch finite")
	print("REGIONAL SCENIC APRON QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
