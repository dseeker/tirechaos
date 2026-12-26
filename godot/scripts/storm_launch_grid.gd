extends RefCounted
## Exact real tire footprint, not scale-to-fit. The conservative enclosing
## sphere accounts for width and arbitrary initial axle lean/rotation.
static func layout(spec:Dictionary,bounds:Rect2,launch_x:float,mountain:bool)->Dictionary:
	if spec.is_empty():return {}
	var radius:=float(spec.radius)
	var width:=float(spec.width)
	var envelope:=sqrt(radius*radius+width*width*.25)
	var spacing:=2.*envelope+.35
	var row_gap:=maxf(1.65,spacing)
	var lane_gap:=maxf(4.2 if mountain else 1.62,spacing)
	var lateral:=minf(absf(bounds.position.y),bounds.end.y)-envelope-3.
	var lanes:=mini(64,maxi(0,floori(2.*lateral/lane_gap)+1))
	if lanes<1:return {}
	var span:float=(lanes-1)*lane_gap*.5
	# Reserve the widest V formation setback in *every* pattern capacity
	# calculation. Extra margin leaves all actual collider bounds inside.
	var depth:=launch_x-bounds.position.x-envelope-4.-span*.18
	var rows:=maxi(0,floori(depth/row_gap)+1)
	return {"lanes":lanes,"rows":rows,"capacity":lanes*rows,"row_gap":row_gap,"lane_gap":lane_gap,"envelope":envelope,"lateral_span":span}

static func position(grid:Dictionary,id:int,launch_x:float,pattern:int,preview:bool)->Vector2:
	if grid.is_empty() or id<0 or id>=int(grid.capacity):return Vector2.INF
	var lanes:int=grid.lanes
	var lane:=id%lanes
	var row:=floori(float(id)/lanes)
	var x:=launch_x-float(row)*float(grid.row_gap)
	var z:float=(float(lane)-float(lanes-1)*.5)*float(grid.lane_gap)
	if preview:
		z=(float(id)-2.)*float(grid.lane_gap)
		x=launch_x
	elif pattern==2:
		x-=absf(z)*.18
	elif pattern==3:
		# Cyclic offset preserves a unique lane in each row, for any lane
		# count (unlike multiply-modulo when count shares a divisor).
		lane=posmod(lane+3*row,lanes)
		z=(float(lane)-float(lanes-1)*.5)*float(grid.lane_gap)
	return Vector2(x,z)
