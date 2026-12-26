class_name RegionalTargetLayout
extends RefCounted
## Deterministic authored sparse target sites based on the launch fan and
## terrain catchments, never on a recorded or live tire trajectory. All
## objects are the existing real colliders with unchanged hit/yield gates.
static func generate(profile:RegionalTerrainScale)->Array[Dictionary]:
	var stage:=profile.stage
	var r:=RandomNumberGenerator.new()
	r.seed=71432+stage*23
	var out:Array[Dictionary]=[]
	var places:Array[Vector2]=[]
	# One isolated starter off the axis; legacy CareerStageTargets replaces
	# Highland with its genuine lightweight tray using the same stable ID.
	_add(profile,out,places,Vector2(2,-5),0,0.0,5.0)
	# Real approachable field, broad enough to miss every object. Deliberate
	# alternation of wood, supplies, stone and genuinely light empty props.
	# Nothing steers the tire toward these sites or forces a hit.
	var early_rows:=[18.0,33.0,49.0,68.0,88.0,110.0,136.0,168.0,205.0,245.0]
	for row in early_rows.size():
		var x:float=early_rows[row]
		var fan:=minf(43.0,10.0+x*.22)
		for j in 5:
			var z:=lerpf(-fan,fan,float(j)/4.0)
			z+=r.randf_range(-2.2,2.2)
			var px:=x+r.randf_range(-3.2,3.2)
			if r.randf()<.17:continue
			var light:=.18 if (stage==1 and (row<5 or j%2==0)) or (stage==2 and row<3 and j%2==0) else 0.0
			var kind:=0 if light>0 else (0 if r.randf()<.63 else (1 if r.randf()<.6 else 2))
			_add(profile,out,places,Vector2(px,z),kind,light,6.2)
	# Broad branching glens and alpine terraces. A little coverage at the
	# centre of each natural catchment, plus non-lane offset shelf sites.
	var step:=54.0 if stage==1 else 62.0
	for branch in 3:
		var x:=280.0+float(branch)*13.0
		while x<profile.finish_x+95.0:
			var px:=x+r.randf_range(-12.0,12.0)
			var center:=profile.catchment(px,branch)
			var z:=center+r.randf_range(-11.0,11.0)
			if r.randf()<.22:z+=r.randf_range(-43.0,43.0)
			var kind:=0 if r.randf()<.56 else (1 if r.randf()<.63 else 2)
			if stage==1 and r.randf()<.12 and absf(z-center)>13:kind=6 if r.randf()<.5 else 4
			var light:=.18 if stage==1 and kind==0 and r.randf()<.42 else 0.0
			_add(profile,out,places,Vector2(px,z),kind,light,11.0)
			x+=step
	# Isolated accessible prop/seam around each distant destination, no
	# repeat-cluster of all models and no hit requirement weakened.
	for branch in 3:
		var pos:=Vector2(profile.finish_x+40.0,profile.catchment(profile.finish_x+40,branch))
		for j in 3:
			_add(profile,out,places,pos+Vector2(float(j-1)*23.0,(-1.0 if j%2==0 else 1.0)*r.randf_range(12.0,25.0)),j%3,0.0,9.0)
	return out
static func _add(profile:RegionalTerrainScale,out:Array[Dictionary],places:Array[Vector2],p:Vector2,kind:int,light:float,separation:float)->void:
	var max_sites:=150 if profile.stage==1 else 190
	if out.size()>=max_sites:return
	if profile.outside(Vector3(p.x,profile.height(p.x,p.y),p.y)) or profile.normal_at(p.x,p.y).y<.76:return
	if places.any(func(old):return old.distance_to(p)<separation):return
	places.append(p)
	out.append({"position":p,"kind":kind,"light_mass":light})
