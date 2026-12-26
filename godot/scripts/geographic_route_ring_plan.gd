extends RefCounted
## Deterministic authored challenge layout; terrain source itself is never
## altered. Candidate grade and crossfall measured via the exact height API.
## Independent route placement, not fitted to a recorded or current launch.
const RADII=[35.,50.,70.,95.,125.,165.,220.,300.,400.,520.]
static func terrain_grade(height:Callable,p:Vector2,d:Vector2)->float:
	return (float(height.call(p.x+d.x*2.0,p.y+d.y*2.0))-float(height.call(p.x-d.x*2.0,p.y-d.y*2.0)))/4.0
static func air_plan(height:Callable,safe:Callable,site:Vector2,dir:Vector2)->Array[Vector3]:
	var start:=site-dir*2.4
	var end:=site+dir*2.4
	var a:float=height.call(start.x,start.y)
	var b:float=float(height.call(end.x,end.y))-a
	var crest:=maxf(b+1.65,1.45)
	var slope:=atan2(crest-.04,4.8)
	var ramp_top:=Vector3(end.x,a+crest,end.y)
	for nominal_speed in [14.0,16.0,18.0,20.0,22.0]:
		var centers:Array[Vector3]=[]
		var vx:float=nominal_speed*cos(slope)
		var vy:float=nominal_speed*sin(slope)
		for i in 5:
			var distance:=3.5+float(i)*3.0
			var t:=distance/vx
			var p:=ramp_top+Vector3(dir.x,0,dir.y)*distance
			if not safe.call(Vector2(p.x,p.z)):break
			p.y+=.7+vy*t-4.9*t*t
			if p.y-float(height.call(p.x,p.z))<1.6:break
			centers.append(p)
		if centers.size()==5:return centers
	return []

static func layout(height:Callable,safe:Callable,origin:Vector2,ramp_support:Callable=Callable())->Dictionary:
	var ground_candidates:Array[Dictionary]=[]
	var air_candidates:Array[Dictionary]=[]
	# All 16 bearings, broad distance bands, no selected aim input.
	for radius in RADII:
		for k in 16:
			var bearing:=float(k)*TAU/16.0
			var outward:=Vector2.from_angle(bearing)
			var site:=origin+outward*float(radius)
			if not safe.call(site):continue
			for turn in [-.35,0.,.35]:
				var angle:float=bearing+turn
				var direction:=Vector2.from_angle(angle)
				var side:=direction.orthogonal()
				var grade:=terrain_grade(height,site,direction)
				var crossfall:=absf(terrain_grade(height,site,side))
				if grade>-.035 or grade<-.70 or crossfall>.42:continue
				# Ground arcs follow actual gentle-to-moderate downhill
				# walkable terrain; no floating or below-ground center.
				var points:Array[Vector3]=[]
				var route_crossfall:=absf(terrain_grade(height,site-direction*5.0,side))
				for i in 3:
					var q:=site+direction*float(i)*7.0
					var lateral_grade:=absf(terrain_grade(height,q,side))
					if not safe.call(q) or terrain_grade(height,q,direction)>.04 or lateral_grade>.32:break
					route_crossfall=maxf(route_crossfall,lateral_grade)
					points.append(Vector3(q.x,float(height.call(q.x,q.y))+1.15,q.y))
				if points.size()>=2 and route_crossfall<.32:
					# Prefer a coherent fall-line over the nearest slope:
					# crossfall across the approach AND entire sequence,
					# measured without knowing any actual launch or tire.
					ground_candidates.append({"site":site,"heading":angle,"points":points,"score":float(radius)*.018+route_crossfall*17.0+absf(grade+.24)*2.0+(3-points.size())*8.0})
				# Ramp footprint, approach, and its own minor crossfall;
				# don't build a ramp on the cliff or across a water edge.
				if grade<-.52 or crossfall>.22:continue
				var valid:=true
				for along in [-9.,-5.,-2.4,0.,2.4]:
					for lateral in [-1.4,0.,1.4]:
						var q:Vector2=site+direction*along+side*lateral
						if not safe.call(q) or terrain_grade(height,q,direction)<-.65 or terrain_grade(height,q,direction)>.08 or absf(terrain_grade(height,q,side))>.26:valid=false
				if not valid:continue
				if ramp_support.is_valid() and not ramp_support.call(site,direction):continue
				var air:=air_plan(height,safe,site,direction)
				if air.size()==5:
					air_candidates.append({"site":site,"heading":angle,"points":air,"score":float(radius)*.02+crossfall*5.0+absf(grade+.20)*3.0})
	ground_candidates.sort_custom(func(a,b):return a.score<b.score)
	air_candidates.sort_custom(func(a,b):return a.score<b.score)
	var result:Dictionary={"ground":[],"air":[]}
	if not ground_candidates.is_empty():
		var g:Dictionary=ground_candidates.front()
		result.merge({"ground":g.points,"ground_heading":g.heading,"ground_site":g.site},true)
	for a in air_candidates:
		if result.has("ground_site") and a.site.distance_to(result.ground_site)<28.0:continue
		result.merge({"air":a.points,"air_heading":a.heading,"ramp_site":a.site},true)
		break
	return result
