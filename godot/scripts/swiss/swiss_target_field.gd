class_name SwissTargetField
extends Node3D
## Authored game debris, not satellite-surveyed objects. Deterministic field
## clusters in terrain gullies and open slopes, not a lane or moving target.
var world:SwissTerrain
var placements:Dictionary={}
var live:Dictionary={}
var struck:Dictionary={}
var enabled:=true
var peak_live:=0
var _park_tick:=0
var unpark_count:=0
var last_sync:=Vector3.INF
var source_count:=0
var visual:=false
var _rng:=RandomNumberGenerator.new()
var occupied:Dictionary={}
const ResortGear=preload("res://scripts/swiss/swiss_resort_target_family.gd")
const LightGear=preload("res://scripts/swiss/swiss_light_resort_family.gd")
var light_gear_sites:Array[Dictionary]=[]
var resort_gear_sites:Array[Dictionary]=[]
var resort_landmarks:Node

func configure(terrain:SwissTerrain,show_visuals:bool,landmark_source:Node=null)->void:
	world=terrain
	visual=show_visuals
	resort_landmarks=landmark_source
	_rng.seed=62002
	var all:Array[Vector2]=[]
	# Distributed objects by real elevation/landcover in every physical
	# tile, with wider natural catchment patches independently derived from
	# measured DEM, not recorded tire tracks or invisible guiding lines.
	for z in SwissTerrain.CHUNKS:
		for x in SwissTerrain.CHUNKS:
			var k:=Vector2i(x,z);var o:=world._chunk_origin(k)
			for j in 32:
				var p:=Vector2(o.x+_rng.randf_range(24,616),o.z+_rng.randf_range(24,616))
				if _eligible(p):_register(p,all,0)
	var dem=SwissTerrain.DEM
	for release in [Vector2(-10,10),Vector2(-30,-90),Vector2(70,50)]:
		for bearing in range(0,360,20):
			var a:=deg_to_rad(float(bearing));var start:Vector2=release+Vector2(sin(a),-cos(a))*65.0
			var cell:=Vector2i(roundi((start.x-dem.origin_m.x)/10.0),roundi((start.y-dem.origin_m.y)/10.0))
			for step in 230:
				if cell.x<1 or cell.x>1023 or cell.y<1 or cell.y>1023:break
				var h:float=dem.sample_vertex(cell.x,cell.y)
				var best:=cell;var grade:=0.0
				for dz in range(-1,2):
					for dx in range(-1,2):
						if dx==0 and dz==0:continue
						var n:=cell+Vector2i(dx,dz);var g:float=(h-dem.sample_vertex(n.x,n.y))/Vector2(dx,dz).length()
						if g>grade:grade=g;best=n
				if best==cell:break
				if step%7==1:
					var p:Vector2=dem.origin_m+Vector2(cell)*10.0
					var heading:=Vector2(best-cell).normalized();var cross:=Vector2(-heading.y,heading.x)
					for j in range(-3,4):
						if _rng.randf()<.42:continue
						var q:=p+cross*(float(j)*10.0+_rng.randf_range(-2.2,2.2))+heading*_rng.randf_range(-6,6)
						if _eligible(q):_register(q,all,1)
				cell=best
	# Independent source catchments around the highest surveyed summit and
	# optional southwest ski shoulder. Appended after the existing broad
	# field so the previous tested default release placements stay identical.
	_rng.seed=620703
	for release in [SwissTerrain.TRUE_SUMMIT_M,SwissTerrain.SOUTHWEST_RIDGE_M]:
		for bearing in range(0,360,30):
			var a:=deg_to_rad(float(bearing));var start:Vector2=release+Vector2(sin(a),-cos(a))*65.0
			var cell:=Vector2i(roundi((start.x-dem.origin_m.x)/10.0),roundi((start.y-dem.origin_m.y)/10.0))
			for step in 230:
				if cell.x<1 or cell.x>1023 or cell.y<1 or cell.y>1023:break
				var h:float=dem.sample_vertex(cell.x,cell.y);var best:=cell;var grade:=0.0
				for dz in range(-1,2):
					for dx in range(-1,2):
						if dx==0 and dz==0:continue
						var n:=cell+Vector2i(dx,dz);var g:float=(h-dem.sample_vertex(n.x,n.y))/Vector2(dx,dz).length()
						if g>grade:grade=g;best=n
				if best==cell:break
				if step%8==1:
					var p:Vector2=dem.origin_m+Vector2(cell)*10.0;var heading:=Vector2(best-cell).normalized();var side:=Vector2(-heading.y,heading.x)
					for j in range(-2,3):
						if _rng.randf()<.48:continue
						var q:=p+side*(float(j)*10.0+_rng.randf_range(-2,2))+heading*_rng.randf_range(-5,5)
						var altitude:=world.absolute_elevation(q.x,q.y)
						if q.distance_to(release)>25 and altitude>1150 and altitude<2840.5 and world.normal_at(q.x,q.y).y>.68 and not world.in_lake(q.x,q.y):_register(q,all,1)
				cell=best
	preload("res://scripts/whimsical_target_sites.gd").assign_registered(placements,4,world.release_m,world)
	if ResortGear.allowed():
		resort_gear_sites=ResortGear.assign_registered(placements,world,resort_landmarks)
		print("SWISS RESORT GEAR registered sparse replacement sites=",resort_gear_sites.size())
	if LightGear.allowed():
		light_gear_sites=LightGear.assign_registered(placements,world,resort_landmarks,resort_gear_sites)
		print("SWISS LIGHT RESORT GEAR registered sparse replacement sites=",light_gear_sites.size())
	print("TARGET FIELD authored placements=",source_count)
func _eligible(p:Vector2)->bool:
	if world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)) or world.in_lake(p.x,p.y):return false
	for launch in [Vector2(-10,10),Vector2(-30,-90),Vector2(70,50)]:
		if p.distance_to(launch)<25.0:return false
	var altitude:=world.absolute_elevation(p.x,p.y)
	var n:=world.normal_at(p.x,p.y)
	return altitude>1100.0 and altitude<2700.0 and n.y>.68
func _register(p:Vector2,all:Array[Vector2],patch:int)->void:
	var grid:=Vector2i(floori(p.x/6),floori(p.y/6))
	for dz in range(-1,2):
		for dx in range(-1,2):
			for q in occupied.get(grid+Vector2i(dx,dz),[]):
				if p.distance_squared_to(q)<36.0:return
	if not occupied.has(grid):occupied[grid]=[]
	occupied[grid].append(p)
	var k:=world._chunk_key(Vector3(p.x,world.height(p.x,p.y),p.y))
	var list:Array=placements.get(k,[])
	# Bounded count per active 960m tile. Local snow ice / loose rock or
	# abandoned inert expedition crate; visually simple placeholder assets.
	if list.size()>=140:return
	var r:=_rng.randf_range(.35,.8) if patch==0 else _rng.randf_range(.38,1.05)
	var id:="SWISS-TARGET-%04d"%source_count
	var category:="rock" if _rng.randf()<0.45 else ("ski_crate" if world.absolute_elevation(p.x,p.y)>2100 else "chalet_crate")
	if _rng.randf()<.25:category="resort_barrel"
	list.append({"id":id,"position":p,"radius":r,"category":category,"mass":clampf((70.0 if category=="rock" else 12.0)*r*r*r,8.0,480.0)})
	placements[k]=list
	source_count+=1

# Actual finite-mass Jolt bodies are activated shortly before the tire
# reaches the local patch. Distant targets remain frozen at authored seats.
# Once struck, the real body is allowed to fall/tumble, then culled on unload.
func sync(p:Vector3)->void:
	if not enabled:return
	_park_tick+=1
	# Refresh actual parked props close to the moving tire every fourth
	# solver tick independently of the 15m streaming refresh. Nearby terrain
	# must be physically resident before a finite-mass body is released.
	if _park_tick%4==0:
		for body in live.values():
			if is_instance_valid(body) and body.freeze and body.position.distance_squared_to(p)<=144.0 and world.fine.has(world._chunk_key(body.position)):
				body.freeze=false;unpark_count+=1
	# Refresh local candidate set only as the actual tire travels, never
	# allocate every target body in a kilometer-scale tile.
	if last_sync.is_finite() and p.distance_squared_to(last_sync)<225.0:return
	last_sync=p
	for id in live.keys():
		var body:RigidBody3D=live[id]
		if not is_instance_valid(body):live.erase(id);continue
		var distance:=Vector2(body.position.x-p.x,body.position.z-p.z).length()
		if distance>145.0 or world.outside_map(body.position) or body.position.y<world.height(body.position.x,body.position.z)-8.0:
			body.collision_layer=0;body.queue_free();live.erase(id)
	var candidates:Array[Dictionary]=[]
	var point:=Vector2(p.x,p.z)
	for k in world.fine:
		for spec in placements.get(k,[]):
			if not struck.has(spec.id) and not live.has(spec.id) and point.distance_squared_to(spec.position)<12100.0 and world.release_m.distance_squared_to(spec.position)>324.0:candidates.append(spec)
	candidates.sort_custom(func(a,b):return point.distance_squared_to(a.position)<point.distance_squared_to(b.position))
	for spec in candidates:
		if live.size()>=128:break
		live[spec.id]=_spawn(spec)
	peak_live=maxi(peak_live,live.size())
func _spawn(spec:Dictionary)->RigidBody3D:
	var body:=RigidBody3D.new()
	body.name=spec.id
	body.set_meta("target_id",spec.id)
	body.set_meta("target_category",spec.category)
	body.set_meta("base_points",420 if spec.category=="rock" else 440)
	body.add_to_group("everest_nextgen_target")
	body.mass=spec.mass
	body.freeze=true
	body.collision_layer=2
	body.collision_mask=1|4
	body.continuous_cd=true
	var pm:=PhysicsMaterial.new();pm.friction=0.92;pm.bounce=0.08
	body.physics_material_override=pm
	if preload("res://scripts/whimsical_target_sites.gd").build_rigid(body,spec,world,visual):
		add_child(body);return body
	if ResortGear.build_rigid(body,spec,world,visual,resort_landmarks):
		add_child(body);return body
	if LightGear.build_rigid(body,spec,world,visual,resort_landmarks):
		add_child(body);return body
	# Original target identity/mass/score remain; the optional genuine PBR
	# scan replaces the primitive sphere and gives it a matching bounded hull.
	if PhotogrammetryDetail.allowed() and PhotogrammetryDetail.attach_target_rock(body,spec,world,visual,4):
		add_child(body);return body
	var shape:=CollisionShape3D.new()
	var r:float=spec.radius
	var mesh:PrimitiveMesh
	if spec.category!="rock":
		var box:=BoxShape3D.new();box.size=Vector3(r*1.6,r*1.25,r*1.4);shape.shape=box
		var m:=BoxMesh.new();m.size=box.size;mesh=m
	else:
		var sphere:=SphereShape3D.new();sphere.radius=r;shape.shape=sphere
		var m:=SphereMesh.new();m.radius=r;m.height=r*2.0;m.radial_segments=12;m.rings=6;mesh=m
	body.add_child(shape)
	if visual:
		var mi:=MeshInstance3D.new();mi.mesh=mesh
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#87919b") if spec.category=="rock" else (Color("#a54443") if spec.category=="resort_barrel" else Color("#8b6545"));mat.roughness=0.85
		mi.material_override=mat;body.add_child(mi)
	var p:Vector2=spec.position
	body.position=Vector3(p.x,world.height(p.x,p.y)+r/maxf(world.normal_at(p.x,p.y).y,0.67)+0.06,p.y)
	add_child(body)
	return body
func mark_hit(body:RigidBody3D)->void:
	if is_instance_valid(body):struck[body.get_meta("target_id")]=true
func clear_live()->void:
	for body in live.values():
		if is_instance_valid(body):body.collision_layer=0;body.queue_free()
	live.clear()
	last_sync=Vector3.INF
