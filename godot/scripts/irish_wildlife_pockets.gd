class_name IrishWildlifePockets
extends RefCounted
## Add-only licensed physical grazing pockets on the ordinary authored Irish map.
## All original target IDs, placements, animals, rings, score and physics remain.
## Static geography only: independent of tire type, heading, player motion or score.
const FLAG:="--irish-wildlife-pockets"
const NEGATIVE:="--no-irish-wildlife-pockets"
const LABELS:=["dairy_cow","mountain_hare","pig","sheep","roe_deer","red_fox"]
# Existing DescentTarget.graze source uses these radii for the 6-second
# complete curved walk. A conservative enclosing disk covers all headings,
# plus actual box/model footprint, ground tilt and a clearance margin.
const GAIT_RADII:=[.78,.25,.57,.52,.62,.85]
const MAX_ADDED:=32
const MIN_START_X:=45.
const MAX_END_X:=1120.
# Distinct dry field/woodland edge habitat areas sampled relative to the
# authored broad geographic catchments, never measured tire trajectories.
# [position x, catchment branch, lateral offset, species kind, herd count]
const POCKETS:=[
	[58.,0,-39.,3,2],[77.,2,40.,6,3],
	[142.,2,37.,5,2],[174.,0,-38.,4,2],
	[249.,1,78.,7,2],[307.,0,-43.,3,2],
	[395.,2,37.,6,3],[463.,0,-56.,8,1],
	[535.,2,63.,7,2],[648.,1,-72.,5,2],
	[726.,0,-42.,6,2],[834.,2,36.,3,2],
	[933.,0,-45.,4,2],[1011.,1,77.,7,2],
	[1084.,2,38.,6,2],[1112.,1,-83.,8,1]
]
const MEMBER_OFFSETS:=[Vector2(-4.8,-3.0),Vector2(7.7,2.1),Vector2(-1.6,9.2)]
static func active(world:MountainWorld)->bool:
	if OS.has_feature("web") or OS.has_feature("mobile") or not ExperimentalFeatures.runtime_requested(&"irish_wildlife_pockets") or not ExperimentalFeatures.unavailable_reason(&"irish_wildlife_pockets").is_empty():return false
	if world.biome!=0 or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain:return false
	if not (world.regional_profile as IrishRegionalTerrain).rolling_meadows_active:return false
	var game:=world.get_parent()
	if not is_instance_valid(game) or not "next_gen_career" in game or not "exploration_mode" in game or not "career" in game:return false
	return bool(game.next_gen_career) and not bool(game.exploration_mode) and game.career!=null and int(game.career.mode)==CareerProgress.Mode.CAREER

static func footprint(kind:int)->float:
	var sizes:Vector3=DescentTarget.ANIMAL_SIZES[kind-3]
	# Existing Holstein physical proxy is shifted .2067m along local z.
	# Full pivot gait radius=2r, plus box projected diagonal and tilt margin.
	return 2.*float(GAIT_RADII[kind-3])+Vector2(sizes.x,sizes.z).length()*.5+(.21 if kind==3 else 0.)+.65

static func _projected_bounds(component:CollisionShape3D)->Dictionary:
	var mesh:=component.shape.get_debug_mesh()
	if mesh==null:return {}
	var source:=mesh.get_aabb()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in 8:
		var q:Vector3=component.global_transform*source.get_endpoint(i)
		var flat:=Vector2(q.x,q.z)
		lo=lo.min(flat);hi=hi.max(flat)
	if not lo.is_finite() or not hi.is_finite():return {}
	return {"lo":lo,"hi":hi}

static func _inventory(world:MountainWorld)->Dictionary:
	var bounds:Array[Dictionary]=[]
	var missing:Array[String]=[]
	for child in world.find_children("*","CollisionShape3D",true,false):
		var component:=child as CollisionShape3D
		if component==null or component.disabled or component.shape==null:continue
		var owner:=component.get_parent() as PhysicsBody3D
		# Terrain is the support: never classify its tiled full bounds as
		# obstacles. All actual nonterrain solid physical colliders included.
		if owner==null or owner==world.surface or owner.collision_layer==0:continue
		var b:=_projected_bounds(component)
		if b.is_empty():missing.append(String(component.get_path()));continue
		b["id"]=String(owner.name)
		bounds.append(b)
	var animals:Array[Dictionary]=[]
	for animal in world.wildlife:
		if not is_instance_valid(animal) or animal.kind<3:continue
		var origin:Vector3=(animal.get_parent() as Node3D).to_global(animal.graze_origin)
		animals.append({"center":Vector2(origin.x,origin.z),"radius":footprint(animal.kind),"id":animal.target_id})
	return {"bounds":bounds,"missing":missing,"animals":animals}

static func _physical_normal(world:MountainWorld,p:Vector2)->Vector3:
	var h:=.5
	return Vector3(world.surface_fx_height(p.x-h,p.y)-world.surface_fx_height(p.x+h,p.y),2.*h,
		world.surface_fx_height(p.x,p.y-h)-world.surface_fx_height(p.x,p.y+h)).normalized()

static func _dry_sample(world:MountainWorld,p:Vector2,kind:int)->Dictionary:
	var h:float=world.surface_fx_height(p.x,p.y)
	if not is_finite(h) or world.outside_map(Vector3(p.x,h,p.y)):return {"ok":false,"why":"outside physical map"}
	var surface:=world.surface_kind(p.x,p.y)
	if world.in_lake(p.x,p.y) or world.lake_distance(p.x,p.y)<1.32 or surface not in ["GRASS","DIRT"]:return {"ok":false,"why":"wet or unsafe bank/ground"}
	var authored:Vector3=world.normal_at(p.x,p.y)
	var physical:=_physical_normal(world,p)
	var min_y:=minf(authored.y,physical.y)
	if not authored.is_finite() or not physical.is_finite() or min_y<(.91 if kind in [3,5,6,7] else .88):return {"ok":false,"why":"physical gait slope"}
	var gap:float=absf(world.height(p.x,p.y)-h)
	if gap>(.14 if kind in [3,5,6,7] else .09):return {"ok":false,"why":"physical height/hoof support mismatch"}
	return {"ok":true,"surface":surface,"normal_y":min_y,"height_error_m":gap,"water_distance":world.lake_distance(p.x,p.y)}

static func _clear_site(world:MountainWorld,p:Vector2,kind:int,inventory:Dictionary,rings:Array[Vector3])->Dictionary:
	var radius:=footprint(kind)
	if p.x<MIN_START_X or p.x>MAX_END_X or absf(p.y)>460. or IrishStarterHardClearance.intersects(p,radius):return {"ok":false,"why":"protected opening or edge"}
	var sample:=_dry_sample(world,p,kind)
	if not sample.ok:return sample
	# All true shape projected AABBs and each existing animal's complete
	# conservative gait disk. A wide dry field leaves shared open pathways.
	for body in inventory.bounds:
		var lo:Vector2=body.lo;var hi:Vector2=body.hi
		var nearest:=Vector2(clampf(p.x,lo.x,hi.x),clampf(p.y,lo.y,hi.y))
		if p.distance_to(nearest)<radius+.55:return {"ok":false,"why":"physical shape "+String(body.id)}
	for animal in inventory.animals:
		if p.distance_to(Vector2(animal.center))<radius+float(animal.radius)+.65:return {"ok":false,"why":"existing full gait "+String(animal.id)}
	for ring in rings:
		if p.distance_to(Vector2(ring.x,ring.z))<radius+CampaignChallenges.RING_RADIUS+.75:return {"ok":false,"why":"existing ring approach"}
	var grass:=1 if sample.surface=="GRASS" else 0
	var samples:=1
	var min_normal:float=sample.normal_y
	var max_error:float=sample.height_error_m
	var min_water:float=sample.water_distance
	# Full enclosing disk samples including center and outer boundary.
	# This is a conservative static source test, not a physical playtest.
	for fraction in [.34,.67,1.0]:
		for i in 16:
			var q:Vector2=p+Vector2.from_angle(TAU*float(i)/16.+fraction*.31)*radius*fraction
			var row:=_dry_sample(world,q,kind)
			if not row.ok:return row
			samples+=1
			if row.surface=="GRASS":grass+=1
			min_normal=minf(min_normal,float(row.normal_y))
			max_error=maxf(max_error,float(row.height_error_m))
			min_water=minf(min_water,float(row.water_distance))
	if float(grass)/float(samples)<.58:return {"ok":false,"why":"not an actual predominantly grassy field"}
	return {"ok":true,"radius_m":radius,"samples":samples,"grass_samples":grass,"min_normal_y":min_normal,"max_height_error_m":max_error,"min_water_distance":min_water}

static func _find(world:MountainWorld,seed:Vector2,kind:int,inventory:Dictionary,rings:Array[Vector3])->Dictionary:
	var candidates:Array[Vector2]=[seed]
	for radius in [2.,4.,6.,9.,12.,16.]:
		for i in 12:candidates.append(seed+Vector2.from_angle(TAU*float(i)/12.+radius*.19)*radius)
	var rejected:Dictionary={}
	for p in candidates:
		var proof:=_clear_site(world,p,kind,inventory,rings)
		if proof.ok:return {"ok":true,"site":p,"proof":proof,"rejections":rejected}
		var reason:String=proof.why
		rejected[reason]=int(rejected.get(reason,0))+1
	return {"ok":false,"rejections":rejected}

static func _place(world:MountainWorld,animal:DescentTarget,p:Vector2,index:int,member:int)->void:
	var normal:=world.normal_at(p.x,p.y)
	var yaw:=fposmod(float(index)*1.71+float(member)*.79,TAU)
	animal.position=Vector3(p.x,world.height(p.x,p.y),p.y)+normal*.53
	animal.rotation=Vector3(0.,yaw,atan2(-normal.x,normal.y))
	animal.graze_origin=animal.position
	animal.graze_rotation=animal.rotation
	animal.graze_phase=fposmod(float(index)*3.17+float(member)*4.41,16.)
	animal.gait_last_time=-1.
	animal.gait_animation_time=-1.
	animal.set_career_physical_scale()
	animal.graze(0.)

static func build(world:MountainWorld,rings:Array[Vector3])->Dictionary:
	var report:Dictionary={"active":active(world),"sites":[],"rejected":[],"added":0,"max_added":MAX_ADDED,"original_count":world.target_count,"original_wildlife_count":world.wildlife.size(),"actual_physical_shapes":0,"source_only_layout":true}
	if not report.active:return report
	var inventory:=_inventory(world)
	report["actual_physical_shapes"]=inventory.bounds.size()
	report["missing_actual_shape_geometry"]=inventory.missing
	if not inventory.missing.is_empty():return report
	var profile:=world.regional_profile as IrishRegionalTerrain
	for index in POCKETS.size():
		var entry:Array=POCKETS[index]
		var kind:int=entry[3]
		var model_path:String="res://assets/models/"+DescentTarget.ANIMAL_MODELS[kind-3]+".glb"
		if not ResourceLoader.exists(model_path) or not load(model_path) is PackedScene:
			report.rejected.append({"pocket":index,"species":LABELS[kind-3],"reason":"licensed source rig unavailable"});continue
		var x:float=entry[0]
		var center:=Vector2(x,profile.catchment(x,int(entry[1]))+float(entry[2]))
		for member in int(entry[4]):
			if int(report.added)>=MAX_ADDED:break
			var seed:Vector2=center+Vector2(MEMBER_OFFSETS[member]).rotated(float(index)*.83)
			var id:="B0-HABITAT-WILD-%s-%02d-%02d"%[LABELS[kind-3],index,member]
			if world.targets.has_node(id):
				report.rejected.append({"id":id,"reason":"existing identity"});continue
			var choice:=_find(world,seed,kind,inventory,rings)
			if not choice.ok:
				report.rejected.append({"id":id,"pocket":index,"species":LABELS[kind-3],"reasons":choice.rejections});continue
			var p:Vector2=choice.site
			var animal:=DescentTarget.new();animal.kind=kind;animal.target_id=id;animal.name=id
			animal.position=Vector3(p.x,world.height(p.x,p.y)+.53,p.y)
			animal.set_meta("irish_wildlife_pocket",index)
			world.targets.add_child(animal)
			# Refuse a placeholder body/rig. Existing licensed models, skeletal
			# gait, actual target collision and ordinary score path are reused.
			if not is_instance_valid(animal.animal_model) or not is_instance_valid(animal.animal_skeleton) or not is_instance_valid(animal.animal_animation):
				world.targets.remove_child(animal);animal.queue_free()
				report.rejected.append({"id":id,"reason":"actual licensed skeletal actor failed"});continue
			_place(world,animal,p,index,member)
			animal.force_update_transform()
			world.wildlife.append(animal);world.target_count+=1
			report.added=int(report.added)+1
			inventory.animals.append({"center":p,"radius":footprint(kind),"id":id})
			report.sites.append({"id":id,"pocket":index,"species":LABELS[kind-3],"authored_site":[p.x,p.y],"actual_position":LabTrace.vec(animal.global_position),
				"actual_mass_kg":animal.physical_animal_mass(),"actual_collision_layer":animal.collision_layer,"actual_collision_mask":animal.collision_mask,"rig":model_path,
				"full_gait":choice.proof,"site_rejections":choice.rejections})
		if int(report.added)>=MAX_ADDED:break
	report["actual_final_count"]=world.target_count
	report["actual_final_wildlife_count"]=world.wildlife.size()
	return report
