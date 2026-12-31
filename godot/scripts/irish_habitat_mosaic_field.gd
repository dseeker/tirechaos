class_name IrishHabitatMosaicField
extends RefCounted
## Pure shared deterministic Irish habitat composition. No scene nodes,
## colliders or terrain modifications. Channels R turf vigor, G actual
## planned broken hedge/grove corridor, B dry wet-bank potential, A flowers.
## Ground art should not paint corridor G unless ecology itself is enabled.
const CELL:=96.0
const EDGE:=8.0
var world:Node3D
var minimum:=Vector2.ZERO
var maximum:=Vector2.ZERO
var ribbons:Dictionary={}
var broad:=FastNoiseLite.new()
var detail:=FastNoiseLite.new()

func configure(land:Node3D)->bool:
	world=land
	if land==null or land.biome!=0 or not land.regional_profile is IrishRegionalTerrain or land.regional_profile is IrishMappedTerrain:return false
	minimum=land.regional_profile.minimum
	maximum=land.regional_profile.maximum
	broad.seed=246571;broad.frequency=.011;broad.fractal_octaves=3
	detail.seed=86521;detail.frequency=.043;detail.fractal_octaves=2
	return true

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))

func _dry(p:Vector2)->bool:
	return p.x>minimum.x+EDGE and p.x<maximum.x-EDGE and p.y>minimum.y+EDGE and p.y<maximum.y-EDGE and not world.in_lake(p.x,p.y)

func _protected(p:Vector2)->bool:
	# Leave the launch fan open; original occupied objects remain independently
	# respected by scene placement. No previous tire trajectories are used.
	return p.x<48.0 or (p.x<160.0 and absf(p.y)<62.0)

func ribbon(key:Vector2i)->Dictionary:
	if ribbons.has(key):return ribbons[key]
	var rng:=RandomNumberGenerator.new()
	rng.seed=739321+key.x*73856093+key.y*19349663
	var seed:=Vector2(key)*CELL+Vector2(rng.randf_range(24.0,72.0),rng.randf_range(24.0,72.0))
	var chance:=rng.randf()
	var length:=rng.randf_range(29.0,70.0)
	var bend:=rng.randf_range(-11.0,11.0)
	var width:=rng.randf_range(2.4,6.6)
	var turn:=rng.randf_range(-.72,.72)
	if chance>.56 or not _dry(seed) or _protected(seed) or world.normal_at(seed.x,seed.y).y<.83:
		ribbons[key]={};return {}
	var n:Vector3=world.normal_at(seed.x,seed.y)
	var axis:=Vector2(-n.z,n.x)
	if axis.length_squared()<.0002:axis=Vector2.from_angle(rng.randf()*TAU)
	else:axis=axis.normalized().rotated(turn)
	var perpendicular:=Vector2(-axis.y,axis.x)
	var points:=PackedVector2Array()
	for i in 9:
		var t:=float(i)/8.0
		var p:=seed+(t-.5)*axis*length+sin(t*PI)*perpendicular*bend
		if not _dry(p) or _protected(p) or world.normal_at(p.x,p.y).y<.78:
			ribbons[key]={};return {}
		points.append(p)
	# Not a solid boundary: two natural open gaps, variable width and
	# mixed shrubs/spaced trees. Gap positions are world-stable.
	var result:Dictionary={"seed":seed,"points":points,"width":width,"gap_start":rng.randf_range(.27,.53),"gap_width":rng.randf_range(.11,.23)}
	ribbons[key]=result
	return result

func corridor(p:Vector2)->float:
	var key:=_key(p)
	var influence:=0.0
	for ix in range(key.x-1,key.x+2):
		for iz in range(key.y-1,key.y+2):
			var row:=ribbon(Vector2i(ix,iz))
			if row.is_empty():continue
			var points:PackedVector2Array=row.points
			for i in range(points.size()-1):
				var t:float=(float(i)+.5)/float(points.size()-1)
				if absf(t-float(row.gap_start))<float(row.gap_width)*.5:continue
				var a:Vector2=points[i];var d:=points[i+1]-a
				var u:=clampf((p-a).dot(d)/maxf(.001,d.length_squared()),0.0,1.0)
				var width:float=float(row.width)*(.72+.28*sin((float(i)+u)*.7+1.0))
				var distance:=p.distance_to(a+d*u)
				influence=maxf(influence,1.0-smoothstep(width*.35,width,distance))
	return influence

func sample(p:Vector2,include_corridor:bool=true)->Color:
	if world==null:return Color(0.0,0.0,0.0,0.0)
	if not _dry(p):return Color(0.0,0.0,0.0,0.0)
	var b:=.5+.5*broad.get_noise_2d(p.x,p.y)
	var d:=.5+.5*detail.get_noise_2d(p.x,p.y)
	var vigor:=clampf(.42+.51*b+.15*d,0.0,1.0)
	var wet_distance:float=world.lake_distance(p.x,p.y)
	var wetness:=1.0-smoothstep(1.0,1.55,wet_distance)
	var grass:bool=world.surface_kind(p.x,p.y)=="GRASS"
	var g:=corridor(p) if include_corridor else 0.0
	var flowers:=smoothstep(.45,.77,b*.63+d*.37)*(1.0-wetness*.5)*(1.0-g*.6)
	return Color(vigor if grass else vigor*.35,g,wetness,flowers if grass else 0.0)
