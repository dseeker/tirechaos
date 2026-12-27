class_name TajogaiteCrestStations
extends RefCounted
## Optional original-source 360 crest layout. Source-only stable slope and
## real hull seating; no live/recorded tire paths, steering or score changes.
## Sparse mixed-height survey equipment and ordinary crate/drum/cairn
## opportunities; existing physical target and score behavior unchanged.
const CATALOG:Array[String]=["warning_cones","folding_sign","lava_monitor_case","sample_canisters","portable_fan","duct_elbow","survey_tripod","ash_sampling_bucket","equipment_trolley","hose_manifold","vent_cage","survey_battery_cart"]
static func _base(world:MountainWorld,p:Vector2,dir:Vector2,launch:Vector2)->Dictionary:
	var profile:=world.regional_profile as TajogaiteSurveyRegion
	if p.x<profile.minimum.x+5. or p.x>profile.maximum.x-5. or p.y<profile.minimum.y+5. or p.y>profile.maximum.y-5.:return {}
	if p.distance_to(launch)<38. and p.x>launch.x and absf(p.y-launch.y)<2.8:return {}
	if profile.lava_signed_distance(p.x,p.y)<6.0:return {}
	var h:=world.surface_fx_height(p.x,p.y)
	var n:=world.normal_at(p.x,p.y)
	var before:=p-dir*1.6;var after:=p+dir*1.6
	var inward:=world.surface_fx_height(before.x,before.y)-h
	var outward:=h-world.surface_fx_height(after.x,after.y)
	var cross:=dir.orthogonal()*1.8
	var across:float=(world.surface_fx_height(p.x+cross.x,p.y+cross.y)+world.surface_fx_height(p.x-cross.x,p.y-cross.y))*.5-h
	if n.y<.83 or inward<-.14 or outward<-.14:return {}
	return {"h":h,"n":n,"inward":inward,"outward":outward,"across":across}
static func _clear(p:Vector2,r:float,occupied:Array[Vector3],gap:=2.1)->bool:
	return not occupied.any(func(q):return p.distance_to(Vector2(q.x,q.y))<r+q.z+gap)
static func _equipment(world:MountainWorld,p:Vector2,dir:Vector2,launch:Vector2,occupied:Array[Vector3],parts:PackedVector3Array,yaw:float)->Dictionary:
	var base:=_base(world,p,dir,launch)
	if base.is_empty():return {}
	var seat:=WhimsicalTargetSites.seat(world,p,parts,yaw)
	if seat.is_empty() or seat.normal_y<.83 or seat.seat_spread>.22 or not _clear(p,seat.radius,occupied):return {}
	seat["h"]=base.h
	seat["rank"]=clampf(float(base.inward)+float(base.outward),-.3,1.)*.5+float(base.n.y)*.45+clampf(float(base.across),-.4,.6)*.3
	return seat
# Static source terrain affordance: align small packing stations only
# on genuinely consistent fall-line shelves. Not a tire path predictor;
# no tire mass, launch input, collision or previous trajectory read.
static func _shelf_quality(world:MountainWorld,launch:Vector2,dir:Vector2,radius:float)->float:
	var side:=dir.orthogonal();var cross:=0.;var bend:=0.;var count:=0
	var last_grade:=0.
	for i in range(2,maxi(3,roundi(radius))):
		var q:=launch+dir*float(i)
		var n:=world.normal_at(q.x,q.y)
		var horizontal:=Vector2(n.x,n.z)
		var along:=horizontal.dot(dir)
		cross+=absf(horizontal.dot(side))
		if i>2:bend+=absf(along-last_grade)
		last_grade=along;count+=1
	return -cross/maxi(1,count)*5.0-bend/maxi(1,count)*2.5
static func _drum_points()->PackedVector3Array:
	var pts:=PackedVector3Array()
	for i in 16:
		var q:=Vector2.from_angle(TAU*i/16.)*.42
		for y in [-.5,.5]:pts.append(Vector3(q.x,y,q.y))
	return pts
static func _place(world:MountainWorld,occupied:Array[Vector3],out:Array[Dictionary],q:Vector2,catalog:String,seat:Dictionary,sector:int,band:int,angle:float)->void:
	var target:=DescentTarget.new();target.kind=0
	if catalog=="supply_drum":target.kind=1
	elif catalog=="loose_cairn":target.kind=2
	else:target.prop_catalog_id=catalog
	target.target_id="B3-TAJ-STA-%02d-%02d"%[sector,band];target.name=target.target_id
	target.transform=seat.transform;target.set_meta("source_crest_station",true)
	world.targets.add_child(target);world.target_count+=1
	for vis in target.find_children("*","MeshInstance3D",true,false):vis.visibility_range_end=420.;vis.visibility_range_end_margin=30.
	occupied.append(Vector3(q.x,q.y,float(seat.radius)+.75))
	out.append({"id":target.target_id,"catalog":catalog,"position":q,"sector":sector,"band":band,"angle_rad":angle,"radius_m":seat.radius,"normal_y":seat.normal_y,"seat_spread_m":seat.seat_spread,"height_m":seat.h,"lava_clearance_m":world.regional_profile.lava_signed_distance(q.x,q.y),"finite_carton":false})
static func _cairn_points()->PackedVector3Array:
	var pts:=PackedVector3Array()
	for x in [-.48,.48]:
		for y in [-.5,.5]:
			for z in [-.48,.48]:pts.append(Vector3(x,y,z))
	return pts
static func build(world:MountainWorld,course:RefCounted)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var profile:=world.regional_profile as TajogaiteSurveyRegion
	if profile==null or not profile.crest_enabled():return out
	var occupied:Array[Vector3]=[]
	for target in world.targets.get_children():occupied.append(Vector3(target.position.x,target.position.z,1.85))
	for center in course.ground_centers+course.air_centers:occupied.append(Vector3(center.x,center.z,2.7))
	if is_instance_valid(course.ramp):occupied.append(Vector3(course.ramp.global_position.x,course.ramp.global_position.z,5.2))
	var launch:=profile.launch_point();var h0:=world.height(launch.x,launch.y)
	# Six accessible sparse source-supported pairs in distinct directions,
	# second object at realistic field-supply distance. No intersecting
	# collision hulls, no surrounding wall, neutral corridor stays open.
	var first_ids:Array[String]=["folding_sign","warning_cones","lava_monitor_case","sample_canisters","portable_fan","duct_elbow"]
	for k in 6:
		var sector:=1+k*2
		var heading:=TAU*float(sector)/12.
		var first_id:=first_ids[k]
		var second_id:="supply_drum" if k%2==0 else "loose_cairn"
		var p1:=WhimsicalTargetSites.vertices(RegionalTargetCatalog.build(first_id))
		var p2:=_drum_points() if second_id=="supply_drum" else _cairn_points()
		var candidates:Array[Dictionary]=[]
		for angle_off in [-.23,-.16,-.09,-.02,.06,.14,.22]:
			var angle:float=heading+float(angle_off);var dir:=Vector2.from_angle(angle)
			var shelf:=_shelf_quality(world,launch,dir,12.)
			for r in [5.8,7.0,8.2,9.4,10.6,11.8]:
				var p:=launch+dir*float(r)
				var first:=_equipment(world,p,dir,launch,occupied,p1,angle+PI*.5)
				if first.is_empty() or h0-float(first.h)<.12:continue
				for d in [3.8,4.6,5.5,6.6]:
					for skew in [-.11,-.045,.045,.11]:
						var q:=launch+Vector2.from_angle(angle+float(skew))*(float(r)+float(d))
						var second:=_equipment(world,q,dir,launch,occupied,p2,angle+float(skew))
						if second.is_empty() or float(second.h)>float(first.h)-.12 or p.distance_to(q)<float(second.radius)+float(first.radius)+2.35:continue
						var rank:=float(first.rank)+float(second.rank)+shelf*.62-absf(float(d)-4.6)*.12-float(r)*.025
						candidates.append({"p":p,"q":q,"first":first,"second":second,"angle":angle,"rank":rank})
		if candidates.is_empty():continue
		candidates.sort_custom(func(a,b):return float(a.rank)>float(b.rank))
		var best:Dictionary=candidates.front()
		_place(world,occupied,out,best.p,first_id,best.first,sector,0,best.angle)
		_place(world,occupied,out,best.q,second_id,best.second,sector,1,best.angle)
	# Six separated lone equipment sites; four additional genuinely
	# downstream supported objects, not a repeated launch ring.
	for sector in [0,2,4,6,8,10]:
		var heading:=TAU*float(sector)/12.
		var catalog:=CATALOG[(sector+4)%CATALOG.size()]
		var parts:=WhimsicalTargetSites.vertices(RegionalTargetCatalog.build(catalog))
		var candidates:Array[Dictionary]=[]
		for off in [-.16,0.,.16]:
			var angle:=heading+float(off);var dir:=Vector2.from_angle(angle)
			for r in [11.,16.,22.,30.,44.,64.]:
				var p:=launch+dir*float(r)
				var seat:=_equipment(world,p,dir,launch,occupied,parts,angle+PI*.5)
				if not seat.is_empty() and h0-float(seat.h)>.75:candidates.append({"p":p,"angle":angle,"seat":seat,"rank":seat.rank})
		if candidates.is_empty():continue
		candidates.sort_custom(func(a,b):return float(a.rank)>float(b.rank))
		var best:Dictionary=candidates.front();_place(world,occupied,out,best.p,catalog,best.seat,sector,0,best.angle)
	for sector in [1,5,7,11]:
		var heading:=TAU*float(sector)/12.;var catalog:=CATALOG[(sector+6)%CATALOG.size()]
		var parts:=WhimsicalTargetSites.vertices(RegionalTargetCatalog.build(catalog))
		var candidates:Array[Dictionary]=[]
		for off in [-.22,-.07,.08,.23]:
			var angle:=heading+float(off);var dir:=Vector2.from_angle(angle)
			for r in [26.,36.,49.,62.]:
				var p:=launch+dir*float(r)
				var seat:=_equipment(world,p,dir,launch,occupied,parts,angle+PI*.5)
				if not seat.is_empty() and h0-float(seat.h)>1.5:candidates.append({"p":p,"angle":angle,"seat":seat,"rank":seat.rank})
		if candidates.is_empty():continue
		candidates.sort_custom(func(a,b):return float(a.rank)>float(b.rank))
		var best:Dictionary=candidates.front();_place(world,occupied,out,best.p,catalog,best.seat,sector,2,best.angle)
	return out
