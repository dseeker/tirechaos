extends Node3D
## Thin bridge to the actual Swiss/Everest stage; shared CampaignChallenges
## owns pickup geometry, original sweep, one-time ledger and animations.
## Stage's real tire is the only collector. Optional points are not hits.
const Challenges=preload("res://scripts/campaign_challenges.gd")
const Planner=preload("res://scripts/geographic_route_ring_plan.gd")
const Sound=preload("res://scripts/route_ring_sound.gd")
var challenges:=Challenges.new()
var stage:Node3D
var world:Node3D
var biome:=0
var tire:RigidBody3D
var foley:Node3D
var surface_name:=""
var heat:=0.0
var plan:Dictionary={}
var occupied:Array[Dictionary]=[]
var planning:=false
var branch_routes:=false
var height_cache:Dictionary={}
var branch_height_cache:Dictionary={}
func configure(owner:Node3D,index:int)->void:
	stage=owner;world=owner.world;biome=index
	foley=Sound.new();add_child(foley)
	var summit:Vector3=world.summit_position()
	# The actual stage target catalog remains unchanged. Conservatively avoid
	# its nearby real prop footprint rather than moving any target.
	var target_field:Variant=stage.get("targets")
	if target_field!=null:
		for records in target_field.placements.values():
			for record in records:
				if record.position.distance_to(Vector2(summit.x,summit.z))<580.0:occupied.append(record)
	branch_routes=ExperimentalFeatures.runtime_requested(&"geographic_branch_ring_routes") and ExperimentalFeatures.unavailable_reason(&"geographic_branch_ring_routes").is_empty()
	planning=true
	plan=Planner.layout(ring_ground_height,ring_site_safe,Vector2(summit.x,summit.z),branch_routes,branch_ground_height,branch_site_safe)
	challenges.build_geographic(self,plan)
	planning=false;height_cache.clear();branch_height_cache.clear();occupied.clear()
func ring_ground_height(x:float,z:float)->float:
	# Swiss stable eventual detail seating is exact to the shared collision
	# post source; active terrain queries remain authoritative in step().
	var key:=Vector2(x,z)
	if planning and height_cache.has(key):return height_cache[key]
	var y:float=world.survey_height_at(x,z) if world.has_method("survey_height_at") else world.height(x,z)
	if planning:height_cache[key]=y
	return y
# New optional branch corridor measures the exact same canonical
# Vector2 coordinates that key its own cache, regardless of earlier
# primary/air planner requests at slightly different double coordinates.
# Do not change the original primary/air height cache or its behavior.
func branch_ground_height(x:float,z:float)->float:
	var key:=Vector2(x,z)
	if planning and branch_height_cache.has(key):return branch_height_cache[key]
	var y:float=world.survey_height_at(key.x,key.y) if world.has_method("survey_height_at") else world.height(key.x,key.y)
	if planning:branch_height_cache[key]=y
	return y
func branch_site_safe(p:Vector2)->bool:
	var y:=branch_ground_height(p.x,p.y)
	if not is_finite(y) or world.outside_map(Vector3(p.x,y,p.y)):return false
	if world.has_method("water_site_at") and world.water_site_at(p.x,p.y)>=0:return false
	for record in occupied:
		if p.distance_squared_to(record.position)<pow(float(record.radius)+2.0,2.0):return false
	return true
func ring_contact_height(x:float,z:float)->float:return float(world.height(x,z))
func ring_site_safe(p:Vector2)->bool:
	var y:=ring_ground_height(p.x,p.y)
	if not is_finite(y) or world.outside_map(Vector3(p.x,y,p.y)):return false
	if world.has_method("water_site_at") and world.water_site_at(p.x,p.y)>=0:return false
	for record in occupied:
		if p.distance_squared_to(record.position)<pow(float(record.radius)+2.0,2.0):return false
	return true
func effective_spec()->Dictionary:return stage.spec
func event(kind:String,data:Dictionary)->void:stage._event(kind,data)
func _bonus(points:int,kind:String)->void:
	stage.stage_score+=points
	if "score_claims" in stage:stage.score_claims[kind]=int(stage.score_claims.get(kind,0))+points
	# Existing exact score conservation suites aggregate ledger_reward,
	# while the source and separate trick_gate/route_ring_chain prove this
	# was style scoring, never a target or physical hit quota update.
	stage._event("ledger_reward",{"label":kind,"points":points,"score":stage.stage_score,"source":"route_ring"})
func bind_tire(body:RigidBody3D)->void:
	tire=body
	challenges.prepare()
	tire.body_entered.connect(_contact)
func _contact(body:Node)->void:
	if stage.state=="RUNNING":challenges.ramp_contact(self,body)
func step(previous:Vector3,p:Vector3,v:Vector3)->void:
	if stage.state!="RUNNING" or not p.is_finite() or not v.is_finite() or world.outside_map(p):return
	challenges.step(self,previous,p,v)
func status()->String:
	var result:=challenges.route_status()
	if not branch_routes or stage.state!="READY" or not is_instance_valid(tire):return result
	var hints:Array[String]=[]
	for branch in plan.get("branch_ground",[]):
		var first:Vector3=branch.points[0]
		var offset:=Vector2(first.x-tire.position.x,first.z-tire.position.z)
		if offset.length_squared()<.01:continue
		var degrees:=posmod(roundi(rad_to_deg(atan2(offset.x,-offset.y))),360)
		var sequence:String=branch.sequence
		if challenges.sequence_awards.has(sequence):continue
		hints.append("%s %03d°"%[sequence.right(1),degrees])
	if not hints.is_empty():result+=" / "+" · ".join(hints)
	return result
func dispose()->void:
	challenges.clear_geometry()
	queue_free()
