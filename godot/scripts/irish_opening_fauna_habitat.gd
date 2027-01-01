class_name IrishOpeningFaunaHabitat
extends Node3D
## Optional fixed-world small meadow-edge habitat at the ordinary Irish
## launch geography. World terrain, actual imported flora, existing physical
## bodies and deterministic geographic bearings select sites. No camera,
## launch heading, tire trajectory, steering, collision or score input.
const ID:=&"irish_opening_fauna_habitat_review"
const ORIGIN:=Vector2(-12.0,0.0)
const MAX_PATCHES:=6
const MAX_FLOWERS:=18
const MAX_CORVIDS:=2
var meadow:Node3D
var world:Node3D
var source_ok:=false
var floral_rows:Array[Dictionary]=[]
var butterflies:Array[IrishMeadowButterfly]=[]
var birds:Array[LivingBird]=[]
var candidate_patches:=0
var candidate_flocks:=0
var bird_clock:=0.0
var flower_triangles:=0

func configure(owner:Node3D,land:Node3D)->bool:
	meadow=owner;world=land
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty() or not meadow.richer_fauna or meadow.roles[2].is_empty():return false
	var old_flora:Array[Vector2]=[]
	for cell:Dictionary in meadow.live.values():
		for row:Dictionary in cell.records:
			if int(meadow.models[row.id].role)==2:old_flora.append(row.p)
	var base:Vector2i=meadow._key(ORIGIN,8.0)
	for x in range(-2,3):
		for z in range(-2,3):
			var key:=base+Vector2i(x,z)
			if meadow.live.has(key):continue
			for row:Dictionary in meadow._cell_plan(key).records:
				if int(meadow.models[row.id].role)==2:old_flora.append(row.p)
	var model_id:int=meadow.roles[2][0]
	var model:Dictionary=meadow.models[model_id]
	var selected:Array[Vector2]=[]
	# Equal compass sectors across fixed geography before evaluating any
	# launch; staggered distances and actual clearance produce natural
	# irregular patches. At most six, exactly three source flowers each.
	for sector:int in [0,4,2,6,1,5,3,7]:
		if butterflies.size()>=MAX_PATCHES:break
		var rng:=RandomNumberGenerator.new();rng.seed=927331+sector*19349663
		var a:=float(sector)*TAU/8.0+.19
		var direction:=Vector2.from_angle(a)
		for radius:float in [3.8,6.6,9.7,13.4]:
			var p:=ORIGIN+direction*radius+Vector2(rng.randf_range(-.42,.42),rng.randf_range(-.42,.42))
			candidate_patches+=1
			if not _safe_flight(p) or not _separated(p,old_flora,1.3) or not _separated(p,selected,2.4):continue
			var roots:Array[Vector2]=[p]
			for i in 2:
				var q:=p+Vector2.from_angle(a+float(i+1)*2.39996323)*rng.randf_range(.32,.68)
				if meadow._safe(q) and _separated(q,old_flora,.26) and _separated(q,selected,.38):roots.append(q)
			if roots.size()!=3:continue
			var patch:=Node3D.new();patch.name="NativeFlowerWindow_%02d"%sector;add_child(patch)
			for i in roots.size():
				var q:Vector2=roots[i]
				var scale:=rng.randf_range(.78,1.02)
				var pose:=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),Vector3(q.x,world.surface_fx_height(q.x,q.y)-.004,q.y))
				var flower:=MeshInstance3D.new();flower.name="ImportedFlower_%02d"%i;flower.mesh=model.mesh;flower.transform=pose
				flower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;patch.add_child(flower)
				floral_rows.append({"patch":sector,"p":q,"pose":pose,"model_id":model_id,"source":model.source,"node":flower})
				flower_triangles+=int(model.triangles)
			var morph:=sector%2
			var bug:=IrishMeadowButterfly.new();bug.name="OpeningPollinator_%02d"%sector;add_child(bug)
			bug.configure(world,p,rng.randf()*TAU,morph,meadow.wing_meshes[morph],meadow.butterfly_body);bug.step(meadow.clock)
			butterflies.append(bug);selected.append(p)
			break
	_build_corvid_habitat()
	source_ok=true
	return true

func _separated(p:Vector2,others:Array[Vector2],d:float)->bool:
	for q in others:
		if p.distance_squared_to(q)<d*d:return false
	return true

func _safe_flight(p:Vector2)->bool:
	if not meadow._safe(p):return false
	# Source butterfly orbit <1m. Require all surrounding actual grass/
	# clearance posts, never just a dry center over a pond or solid prop.
	for i in 8:
		if not meadow._safe(p+Vector2.from_angle(float(i)*TAU/8.0)*.98):return false
	return true

func _build_corvid_habitat()->void:
	var old_sites:Array[Vector2]=[]
	for b:LivingBird in world.birds:old_sites.append(Vector2(b.anchor.x,b.anchor.z))
	for b:LivingBird in meadow.birds:old_sites.append(Vector2(b.anchor.x,b.anchor.z))
	var bounds:=Rect2(meadow.profile.minimum+Vector2.ONE*15.0,meadow.profile.dimensions()-Vector2.ONE*30.0)
	# Search the fixed forward/downhill meadow flanks only. All candidates
	# are geographic bearing/radius sites, independent of actual camera,
	# tire heading or path and chosen before the ordinary run. Several
	# radii per bearing prevent a failed forward candidate from selecting
	# a site on the opposite (uphill/behind) side of the meadow.
	var bearings:=[.18,-.18,.38,-.38,.62,-.62,.82,-.82]
	var radii:=[48.0,54.0,60.0,66.0,72.0,78.0]
	for sector in bearings.size():
		for ring in radii.size():
			var rng:=RandomNumberGenerator.new();rng.seed=629413+sector*73856093+ring*19349663
			var p:=ORIGIN+Vector2.from_angle(float(bearings[sector]))*float(radii[ring])
			candidate_flocks+=1
			if not bounds.has_point(p) or world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="GRASS" or world.normal_at(p.x,p.y).y<.85 or not _separated(p,old_sites,38.0):continue
			var clear:=true
			for i in 12:
				var q:=p+Vector2.from_angle(float(i)*TAU/12.0)*15.0
				if not bounds.has_point(q) or not is_finite(world.height(q.x,q.y)) or not _separated(q,old_sites,22.0):clear=false
			if not clear:continue
			for i in MAX_CORVIDS:
				var b:=LivingBird.new();add_child(b)
				b.configure("OpeningScenicCorvid_%02d"%i,Vector3(p.x,world.height(p.x,p.y),p.y),rng.randf()*TAU,Vector2(12.0+float(i)*2.0,8.0+float(i)*1.5),4.5+float(i)*1.0,0,world)
				# Actual licensed source rig and low pasture foraging
				# altitude, not a camera-following or collidable actor.
				if not is_instance_valid(b.bird_skeleton) or not is_instance_valid(b.bird_animation):
					remove_child(b);b.free();continue
				b.position=b._flight(meadow.clock);b.previous_position=b.position
				birds.append(b)
			return

func step(clock:float,dt:float)->void:
	for bug in butterflies:bug.step(clock)
	bird_clock+=dt
	if bird_clock>=1.0/(15.0 if meadow.low else 24.0):
		for b in birds:b.step(clock,bird_clock)
		bird_clock=0.0

func snapshot()->Dictionary:
	var flowers:Array=[];var bugs:Array=[];var flock:Array=[]
	for row in floral_rows:flowers.append({"patch":row.patch,"p":[row.p.x,row.p.y],"source":row.source})
	for bug in butterflies:bugs.append({"id":str(bug.name),"anchor":[bug.anchor.x,bug.anchor.y],"span_m":.054 if bug.species==0 else .04698})
	for bird in birds:flock.append({"id":bird.bird_id,"anchor":[bird.anchor.x,bird.anchor.y,bird.anchor.z],"span_m":bird.wing_span,"rig":is_instance_valid(bird.bird_skeleton)})
	return {"source_ok":source_ok,"candidate_patches":candidate_patches,"candidate_flocks":candidate_flocks,"actual_flower_roots":floral_rows.size(),"actual_flower_triangles":flower_triangles,"actual_pollinators":butterflies.size(),"actual_scenic_corvids":birds.size(),"flowers":flowers,"butterflies":bugs,"corvids":flock,"physics_or_score_writes":0,"new_physical_fauna":0}
