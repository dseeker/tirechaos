class_name IrishDingleCLivingFauna
extends Node3D
## Actual C source habitat scenic actors, not hit/score/physics bodies.
## Geographic source territories and existing flower source plans determine
## sites, never the active camera, launch heading or tire trajectory.
## Authored wildlife presence, not a surveyed animal-location claim.
const ID:=&"irish_actual_dingle_c_living_fauna_review"
const CROW:="res://assets/models/hooded-crow.glb"
const BIRD_SITES:=[
	{"name":"near_north_open","p":Vector2(61,-93),"oid":790541,"source_class":12,"orbit":Vector2(18,11),"alt":5.2},
	{"name":"near_south_open","p":Vector2(1,57),"oid":790541,"source_class":12,"orbit":Vector2(18,11),"alt":5.2},
	{"name":"middle_north","p":Vector2(335,-227),"oid":374178,"source_class":12,"orbit":Vector2(22,13),"alt":6},
	{"name":"middle_south","p":Vector2(473,103),"oid":637361,"source_class":12,"orbit":Vector2(22,13),"alt":6},
	{"name":"lower_wet_margin","p":Vector2(795,329),"oid":2764814,"source_class":22,"orbit":Vector2(14,9),"alt":4.6},
	{"name":"far_north_open","p":Vector2(1045,-149),"oid":895614,"source_class":12,"orbit":Vector2(22,13),"alt":6}
]
const FLOWER_TERRITORIES:=[
	["opening_north",Rect2(-48,-56,64,56)],
	["opening_south",Rect2(-48,0,64,56)],
	["upper_north",Rect2(16,-64,96,64)],
	["upper_south",Rect2(16,0,96,64)],
	["field_north",Rect2(120,-240,280,240)],
	["field_south",Rect2(120,0,280,240)],
	["middle_north",Rect2(400,-320,280,320)],
	["middle_south",Rect2(400,0,280,320)],
	["lower_north",Rect2(680,-400,320,400)],
	["lower_south",Rect2(680,0,320,400)],
	["far_north",Rect2(1000,-400,240,400)],
	["far_south",Rect2(1000,0,240,400)]
]
const MAX_FLOWER_CELLS:=24
const ORBIT_HALF:=Vector2(1.05,.67)
var world:Node3D
var authority:IrishDingleCSurfaceHabitat
var flora:IrishDingleCLowHabitat
var birds:Array[LivingBird]=[]
var butterflies:Array[IrishMeadowButterfly]=[]
var bird_sources:Array[Dictionary]=[]
var flower_sources:Array[Dictionary]=[]
var rejected_bird_territories:Array[String]=[]
var rejected_flower_territories:Array[String]=[]
var clock:=0.
var source_ok:=false
var source_failure:=""
var candidate_cells:=0
var candidate_flower_rows:=0
var wing_meshes:Array[Mesh]=[]
var butterfly_body:Mesh

static func allowed(a:IrishDingleCSurfaceHabitat,f:IrishDingleCLowHabitat)->bool:
	return a!=null and a.source_ok and f!=null and f.source_ok and f.authority==a and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

func configure(land:Node3D,a:IrishDingleCSurfaceHabitat,f:IrishDingleCLowHabitat)->bool:
	if not allowed(a,f) or land.regional_profile!=a.profile:return false
	world=land;authority=a;flora=f
	if not ResourceLoader.exists(CROW):return _fail("licensed actual hooded crow source unavailable")
	for row:Dictionary in BIRD_SITES:
		if not _add_bird(row):
			if not source_failure.is_empty():return _fail(source_failure)
			rejected_bird_territories.append(str(row.name))
	wing_meshes=[IrishMeadowButterfly.build_wing(0),IrishMeadowButterfly.build_wing(1)]
	butterfly_body=IrishMeadowButterfly.build_body()
	for i in FLOWER_TERRITORIES.size():
		var entry:Array=FLOWER_TERRITORIES[i]
		if not _select_flower(str(entry[0]),entry[1],i):rejected_flower_territories.append(str(entry[0]))
	# No candidate fallback. New pond or physical source invalidation can
	# remove an authored territory; the tiny/source and actual route gates
	# must report resulting counts, not manufacture replacement sites.
	source_ok=true;set_process(true)
	return true

func _fail(reason:String)->bool:
	source_failure=reason;source_ok=false
	for b in birds:remove_child(b);b.queue_free()
	for bug in butterflies:remove_child(bug);bug.queue_free()
	birds.clear();butterflies.clear();bird_sources.clear();flower_sources.clear()
	return false

func _cell(p:Vector2)->Vector2i:return Vector2i(((p-IrishDingleCSurfaceHabitat.MINIMUM)*.5).floor())

func _dry_native_cell(cell:Vector2i,required_oid:int=0)->bool:
	if cell.x<0 or cell.x>=720 or cell.y<0 or cell.y>=480:return false
	var q:=IrishDingleCSurfaceHabitat.MINIMUM+(Vector2(cell)+Vector2.ONE*.5)*2.
	var s:=authority.source_support(q)
	if s.is_empty() or int(s.source_class) not in IrishDingleCSurfaceHabitat.PHYSICAL_GRASS:return false
	if required_oid>0 and int(s.source_oid)!=required_oid:return false
	# Any actual authored wet triangle in the native cell makes the
	# territory ineligible, even if a single source dry point is sampled.
	var t:=(cell.x*480+cell.y)*2
	if authority.profile.pond_triangles.has(t) or authority.profile.pond_triangles.has(t+1):return false
	if world.in_lake(q.x,q.y) or world.surface_kind(q.x,q.y)!="GRASS" or not is_finite(world.height(q.x,q.y)):return false
	return true

func _bird_territory(p:Vector2,r:Vector2,oid:int,cls:int)->bool:
	var s:=authority.source_support(p)
	if s.is_empty() or int(s.source_oid)!=oid or int(s.source_class)!=cls:return false
	# Whole continuous orbit lies inside actual native grass cells with a
	# further 2m safety margin. No source tree/woodland/road/building or
	# ambiguous polygon boundary underneath the scenic flight path.
	var center:=_cell(p)
	var dx:=ceili((r.x+2.)*.5);var dz:=ceili((r.y+2.)*.5)
	for x in range(-dx,dx+1):
		for z in range(-dz,dz+1):
			if not _dry_native_cell(center+Vector2i(x,z)):return false
	return true

func _add_bird(row:Dictionary)->bool:
	var p:Vector2=row.p;var radii:Vector2=row.orbit
	if not _bird_territory(p,radii,int(row.oid),int(row.source_class)):return false
	var rng:=RandomNumberGenerator.new();rng.seed=int(row.oid)*31+int(p.x)*73856093+int(p.y)*19349663
	var b:=LivingBird.new();add_child(b)
	var name_id:="ActualCScenicCorvid_"+str(row.name)
	var altitude:=float(row.alt)
	b.configure(name_id,Vector3(p.x,world.height(p.x,p.y),p.y),rng.randf()*TAU,radii,altitude,0,world)
	# Exact licensed skinned model and actual fly clip required. The
	# stock LivingBird fallback is deliberately not accepted here.
	if not is_instance_valid(b.bird_skeleton) or not is_instance_valid(b.bird_animation) or not b.bird_animation.has_animation("fly"):
		remove_child(b);b.queue_free();source_failure="actual imported crow rig/fly asset unavailable";return false
	b.angular_speed=.33
	b.position=b._flight(0.);b.previous_position=b.position;b.velocity=(b._flight(.01)-b.position)/.01
	birds.append(b)
	bird_sources.append({"name":name_id,"territory":str(row.name),"p":p,"source_oid":int(row.oid),"source_class":int(row.source_class),"orbit":radii,"min_terrain_clearance":altitude-.65,"source_model":CROW,"rig_bones":b.bird_skeleton.get_bone_count(),"fly_clip":b.bird_animation.get_animation("fly").length})
	return true

func _flower_orbit(p:Vector2,oid:int)->bool:
	# Existing butterfly source X excursion <=.97, Z <=.58 metres.
	# Every intersected native cell in slightly larger closed rectangle
	# is checked. No water fallback/anchor teleport required on actual C.
	var lo:=_cell(p-ORBIT_HALF);var hi:=_cell(p+ORBIT_HALF)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			if not _dry_native_cell(Vector2i(x,z),oid):return false
	return true

func _rank(key:Vector2i,territory:int)->int:
	return absi(key.x*73856093+key.y*19349663+territory*83492791+72913)%2147483647

func _select_flower(name_id:String,area:Rect2,territory:int)->bool:
	var keys:Array[Vector2i]=[]
	var lo:=Vector2i((area.position/IrishDingleCLowHabitat.CELL).floor())
	var hi:=Vector2i(((area.end-Vector2.ONE*.01)/IrishDingleCLowHabitat.CELL).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):keys.append(Vector2i(x,z))
	keys.sort_custom(func(a:Vector2i,b:Vector2i)->bool:
		var ra:=_rank(a,territory);var rb:=_rank(b,territory)
		return ra<rb if ra!=rb else (a.x<b.x if a.x!=b.x else a.y<b.y))
	# Existing source low flora plan is exact source authority. Do not
	# generate extra flowers or move a flower to suit the butterfly.
	for j in mini(MAX_FLOWER_CELLS,keys.size()):
		var key:=keys[j];candidate_cells+=1
		for row:Dictionary in flora.plan(key):
			if int(row.role)!=2:continue
			candidate_flower_rows+=1
			var p:Vector2=row.p;var oid:=int(row.source_oid)
			if not area.has_point(p) or not _flower_orbit(p,oid):continue
			var far:=true
			for old in flower_sources:
				if p.distance_to(Vector2(old.p))<4.:far=false;break
			if not far:continue
			var rng:=RandomNumberGenerator.new();rng.seed=oid*31+territory*73856093
			var morph:=territory%2
			var bug:=IrishMeadowButterfly.new();bug.name="ActualCPollinator_"+name_id;add_child(bug)
			bug.configure(world,p,rng.randf()*TAU,morph,wing_meshes[morph],butterfly_body)
			butterflies.append(bug)
			flower_sources.append({"territory":name_id,"p":p,"source_oid":oid,"source_class":int(row.source_class),"source_flower":row.source,"tile":key,"id":str(bug.name),"span_m":.054 if morph==0 else .04698})
			return true
	return false

func _process(dt:float)->void:
	if not source_ok:return
	# Physical flora source fail-closed invalidates scenic pollinators;
	# never replace source scenery or teleport them to new habitat.
	if not flora.source_ok:_fail("actual low-flora source lost");return
	step(dt)

func step(dt:float)->void:
	if not source_ok or dt<=0.:return
	if flora==null or not flora.source_ok:_fail("actual low-flora source lost");return
	clock+=dt
	for b in birds:b.step(clock,dt)
	for bug in butterflies:bug.step(clock)

func snapshot()->Dictionary:
	var actual_birds:Array=[];var actual_bugs:Array=[]
	for i in birds.size():
		var b:=birds[i];var r:Dictionary=bird_sources[i].duplicate()
		r["position"]=b.position;r["velocity"]=b.velocity;r["actual_clip_time"]=b.bird_clip_time;actual_birds.append(r)
	for i in butterflies.size():
		var bug:=butterflies[i];var r:Dictionary=flower_sources[i].duplicate();r["position"]=bug.position;r["pose_clock"]=bug.pose_clock;actual_bugs.append(r)
	return {"source_ok":source_ok,"source_failure":source_failure,"source_bird_territories":BIRD_SITES.size(),"source_flower_territories":FLOWER_TERRITORIES.size(),"actual_scenic_corvids":birds.size(),"actual_pollinators":butterflies.size(),"actual_candidate_flower_cells":candidate_cells,"actual_candidate_flower_rows":candidate_flower_rows,"rejected_bird_territories":rejected_bird_territories,"rejected_flower_territories":rejected_flower_territories,"bird_sources":actual_birds,"flower_sources":actual_bugs,"new_physical_fauna":0,"physics_or_score_writes":0,"source_identity":authority.macro_receipt() if authority!=null else {}}
