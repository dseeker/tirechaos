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

static func layout(height:Callable,safe:Callable,origin:Vector2,branch_routes:=false,branch_height:Callable=Callable(),branch_safe:Callable=Callable())->Dictionary:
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
	if branch_routes and result.has("ground_site"):
		var measured_height:=branch_height if branch_height.is_valid() else height
		var measured_safe:=branch_safe if branch_safe.is_valid() else safe
		var branches:=branch_ground_routes(measured_height,measured_safe,origin,ground_candidates,result)
		if not branches.is_empty():result["branch_ground"]=branches
	return result

# Ground-only alternates are intended as rolling routes, not cliff gaps.
# Measure the entire approach and chain footprint at metre intervals, using
# only source terrain. Limit absolute downhill grade and consecutive-grade
# change; no tire, launch speed, observed flight path or goal score input.
static func branch_ground_corridor(height:Callable,safe:Callable,site:Vector2,direction:Vector2)->Dictionary:
	var previous_grade:=0.0
	var max_downhill:=0.0
	var max_grade_change:=0.0
	var max_crossfall:=0.0
	var samples:=0
	var side:=direction.orthogonal()
	for i in 20:
		var q:=site+direction*(float(i)-5.0)
		var grade:=terrain_grade(height,q,direction)
		if grade<-.50 or grade>.04:return {}
		max_downhill=maxf(max_downhill,-grade)
		if i>0:
			var change:=absf(grade-previous_grade)
			if change>.18:return {}
			max_grade_change=maxf(max_grade_change,change)
			var prior:=q-direction
			var measured_step:=float(height.call(q.x,q.y))-float(height.call(prior.x,prior.y))
			if measured_step<-.50 or measured_step>.08:return {}
			max_downhill=maxf(max_downhill,-measured_step)
		previous_grade=grade
		for lateral:float in [-1.4,0.,1.4]:
			var p:=q+side*lateral
			if not safe.call(p):return {}
			var lateral_grade:=terrain_grade(height,p,direction)
			var crossfall:=absf(terrain_grade(height,p,side))
			if lateral_grade<-.50 or lateral_grade>.08 or crossfall>.32:return {}
			max_downhill=maxf(max_downhill,-lateral_grade)
			max_crossfall=maxf(max_crossfall,crossfall)
		samples+=1
	return {"samples":samples,"max_downhill_grade":max_downhill,"max_adjacent_grade_change":max_grade_change,"max_crossfall":max_crossfall}

static func branch_ground_routes(height:Callable,safe:Callable,origin:Vector2,candidates:Array[Dictionary],primary:Dictionary)->Array[Dictionary]:
	# Original primary/ramp/air choice is already final. Select additional
	# complete ground-only chains from the same measured independent pool.
	# Nothing is fitted to a tire/aim/current trajectory or adds a collider.
	var branches:Array[Dictionary]=[]
	var primary_site:Vector2=primary.ground_site
	var primary_bearing:float=(primary_site-origin).angle()
	var used_sites:Array[Vector2]=[primary_site]
	var used_bearings:Array[float]=[primary_bearing]
	var used_centers:Array[Vector3]=[]
	used_centers.assign(primary.get("ground",[]));used_centers.append_array(primary.get("air",[]))
	for side:float in [-1.0,1.0]:
		for candidate in candidates:
			var site:Vector2=candidate.site;var centers:Array=candidate.points
			if centers.size()!=3:continue
			var bearing:float=(site-origin).angle()
			var relative:=wrapf(bearing-primary_bearing,-PI,PI)
			if relative*side<TAU/6.0:continue
			var separated:=true
			for i in used_sites.size():
				if site.distance_to(used_sites[i])<55.0 or absf(wrapf(bearing-used_bearings[i],-PI,PI))<TAU/6.0:separated=false;break
			if not separated:continue
			if primary.has("ramp_site") and site.distance_to(primary.ramp_site)<42.0:continue
			var angle:float=candidate.heading;var direction:=Vector2.from_angle(angle)
			var approach:=site-direction*5.0
			var corridor:=branch_ground_corridor(height,safe,site,direction)
			if corridor.is_empty():continue
			var valid:=true
			for p3:Vector3 in centers:
				for old in used_centers:
					if Vector2(p3.x-old.x,p3.z-old.z).length()<12.0:valid=false;break
				if not valid:break
			if not valid:continue
			var sequence:="GROUND-B" if side<0. else "GROUND-C"
			var row:Dictionary={"sequence":sequence,"site":site,"heading":angle,"points":centers.duplicate(),"summit_bearing_deg":fposmod(rad_to_deg(atan2(site.x-origin.x,-(site.y-origin.y))),360.0),"approach":approach,"ground_corridor":corridor}
			branches.append(row);used_sites.append(site);used_bearings.append(bearing);used_centers.append_array(centers)
			break
	return branches
