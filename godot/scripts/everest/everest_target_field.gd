class_name EverestTargetField
extends Node3D
## Authored game debris, not satellite-surveyed objects. Deterministic field
## clusters in terrain gullies and open slopes, not a lane or moving target.
signal retiring(body:RigidBody3D)
var world:EverestTerrain
var placements:Dictionary={}
var live:Dictionary={}
var struck:Dictionary={}
var enabled:=true
var peak_live:=0
var last_sync:=Vector3.INF
var previous_companions:Array[Vector3]=[]
var source_count:=0
var visual:=false
var magnetic_mode:=false
var equipment_cursor:=0
var _rng:=RandomNumberGenerator.new()

func configure(terrain:EverestTerrain,show_visuals:bool)->void:
	world=terrain
	visual=show_visuals
	_rng.seed=62002
	equipment_cursor=0
	var all:Array[Vector2]=[]
	# Sparse broad-field props in all four terrain directions; slope and
	# altitude criteria keep boulders/seracs off implausibly vertical surfaces.
	for z in 8:
		for x in 8:
			var k:=Vector2i(x,z)
			var o:=world._chunk_origin(k)
			for j in 35:
				var p:=Vector2(o.x+_rng.randf_range(24,936),o.z+_rng.randf_range(24,936))
				if _eligible(p):_register(p,all,0)
	# Authored local debris patches along multiple *source* steepest-neighbor
	# catchments. Positions derived from DEM independent of actual tire route.
	# Clusters offset both sides, no rails, no hidden force or guaranteed hit.
	var summit:=world.summit_position()
	var dem=EverestTerrain.DEM
	for bearing in range(0,360,30):
		var a:=deg_to_rad(float(bearing))
		var start:=Vector2(summit.x,summit.z)+Vector2(sin(a),-cos(a))*135.0
		var cell:=Vector2i(roundi((start.x-dem.origin_m.x)/30.0),roundi((start.y-dem.origin_m.y)/30.0))
		for step in 155:
			if cell.x<1 or cell.x>255 or cell.y<1 or cell.y>255:break
			var h:float=dem.sample_vertex(cell.x,cell.y)
			if h+5000.0<6180:break
			var best:=cell
			var grade:=0.0
			for dz in range(-1,2):
				for dx in range(-1,2):
					if dx==0 and dz==0:continue
					var n:=cell+Vector2i(dx,dz)
					var g:float=(h-dem.sample_vertex(n.x,n.y))/Vector2(dx,dz).length()
					if g>grade:grade=g;best=n
			if best==cell:break
			if step%5==1:
				var p:Vector2=dem.origin_m+Vector2(cell)*30.0
				var heading:=Vector2(best-cell).normalized()
				var cross:=Vector2(-heading.y,heading.x)
				for j in range(-1,2):
					var q:=p+cross*(float(j)*8.0+_rng.randf_range(-2.2,2.2))+heading*_rng.randf_range(-5,5)
					if _eligible(q):_register(q,all,1)
			cell=best
	if not magnetic_mode:preload("res://scripts/whimsical_target_sites.gd").assign_registered(placements,5,Vector2.ZERO,world)
	print("TARGET FIELD authored placements=",source_count)
func _eligible(p:Vector2)->bool:
	if world.outside_map(Vector3(p.x,0,p.y)):return false
	var altitude:=world.absolute_elevation(p.x,p.y)
	var n:=world.normal_at(p.x,p.y)
	return altitude>6200.0 and altitude<8675.0 and n.y>0.67 and n.y<0.98
func _register(p:Vector2,all:Array[Vector2],patch:int)->void:
	for q in all:
		if p.distance_squared_to(q)<36.0:return
	all.append(p)
	var k:=world._chunk_key(Vector3(p.x,0,p.y))
	var list:Array=placements.get(k,[])
	# Bounded count per active 960m tile. Local snow ice / loose rock or
	# abandoned inert expedition crate; visually simple placeholder assets.
	if list.size()>=120:return
	var r:=_rng.randf_range(0.7,1.8) if patch==0 else _rng.randf_range(1.05,2.4)
	var id:="EVEREST-TARGET-%04d"%source_count
	var category:="rock" if _rng.randf()<0.45 else "ice"
	if _rng.randf()<0.17:category="crate";r*=0.7
	var recipe:=""
	if category=="crate":
		var ids:=RegionalTargetCatalog.ids(5)
		recipe=ids[equipment_cursor%ids.size()];equipment_cursor+=1
	list.append({"id":id,"position":p,"radius":r,"category":category,"recipe":recipe,"mass":clampf((70.0 if category=="rock" else 22.0)*r*r*r,8.0,480.0)})
	placements[k]=list
	source_count+=1

# Actual finite-mass Jolt bodies are activated shortly before the tire
# reaches the local patch. Distant targets remain frozen at authored seats.
# Once struck, the real body is allowed to fall/tumble, then culled on unload.
func _horizontal_distance(p:Vector3,others:Array[Vector3],q:Vector2)->float:
	var value:=Vector2(p.x,p.z).distance_squared_to(q)
	for point in others:value=minf(value,Vector2(point.x,point.z).distance_squared_to(q))
	return sqrt(value)

func sync(p:Vector3,companions:Array[Vector3]=[])->void:
	if not enabled:return
	# Refresh local candidate set only as the actual tire travels, never
	# allocate every target body in a kilometer-scale tile.
	var changed:=companions.size()!=previous_companions.size()
	if not changed:
		for i in companions.size():
			if companions[i].distance_squared_to(previous_companions[i])>=400.0:changed=true;break
	if not changed and last_sync.is_finite() and p.distance_squared_to(last_sync)<400.0:return
	last_sync=p;previous_companions.assign(companions)
	for k in world.fine:
		for spec in placements.get(k,[]):
			if not struck.has(spec.id) and not live.has(spec.id) and _horizontal_distance(p,companions,spec.position)<180.0:
				live[spec.id]=_spawn(spec)
	for id in live.keys():
		var body:RigidBody3D=live[id]
		if not is_instance_valid(body):live.erase(id);continue
		var distance:=_horizontal_distance(p,companions,Vector2(body.position.x,body.position.z))
		if distance>300.0 or world.outside_map(body.position) or body.position.y<world.height(body.position.x,body.position.z)-8.0:
			retiring.emit(body)
			body.collision_layer=0;body.queue_free();live.erase(id)
		elif body.freeze and distance<80.0:body.freeze=false
	peak_live=maxi(peak_live,live.size())
func _spawn(spec:Dictionary)->RigidBody3D:
	var body:=RigidBody3D.new()
	body.name=spec.id
	body.set_meta("target_id",spec.id)
	body.set_meta("target_category",spec.category)
	# In this explicitly equipped mode crates depict steel expedition gear.
	body.set_meta("ferromagnetic",magnetic_mode and spec.category=="crate")
	body.set_meta("base_points",500 if spec.category=="rock" else (350 if spec.category=="crate" else 400))
	body.add_to_group("everest_nextgen_target")
	body.mass=spec.mass
	body.freeze=true
	body.collision_layer=2
	body.collision_mask=1|4
	body.continuous_cd=true
	var pm:=PhysicsMaterial.new();pm.friction=0.92;pm.bounce=0.08
	body.physics_material_override=pm
	if not magnetic_mode and preload("res://scripts/whimsical_target_sites.gd").build_rigid(body,spec,world,visual):
		add_child(body);return body
	# Genuine photographed rock geometry, trialed only in the desktop
	# lookdev flag. Leave the existing magnetic mastery recipe path intact.
	if not magnetic_mode and PhotogrammetryDetail.allowed() and PhotogrammetryDetail.attach_target_rock(body,spec,world,visual,5):
		add_child(body);return body
	var shape:=CollisionShape3D.new()
	var r:float=spec.radius
	var mesh:PrimitiveMesh
	# Keep the existing explicit ferromagnetic mastery-mode crate behavior.
	# Clean expedition equipment uses varied genuine material/shape recipes.
	if not magnetic_mode and not str(spec.get("recipe","")).is_empty():
		var parts:=RegionalTargetCatalog.build(spec.recipe)
		var total_mass:=0.0
		for part in parts:
			total_mass+=part.mass
			var collider:=CollisionShape3D.new()
			collider.shape=part.shape;collider.transform=part.transform
			preload("res://scripts/geographic_material_cue.gd").tag(collider,str(part.role))
			body.add_child(collider)
			if visual:
				var mi:=MeshInstance3D.new()
				mi.mesh=part.mesh;mi.material_override=part.material
				mi.transform=part.transform;mi.scale=part.scale
				body.add_child(mi)
		if not parts.is_empty():
			body.mass=total_mass
			body.set_meta("target_recipe",spec.recipe)
			var point:Vector2=spec.position
			var normal:=world.normal_at(point.x,point.y)
			var axis:=Vector3.RIGHT.slide(normal).normalized()
			body.transform=Transform3D(Basis(axis,normal,axis.cross(normal)),Vector3(point.x,world.height(point.x,point.y)+.54,point.y))
			shape.free()
			add_child(body)
			return body
	if spec.category=="crate":
		var box:=BoxShape3D.new();box.size=Vector3(r*1.6,r*1.25,r*1.4);shape.shape=box
		var m:=BoxMesh.new();m.size=box.size;mesh=m
	else:
		var sphere:=SphereShape3D.new();sphere.radius=r;shape.shape=sphere
		var m:=SphereMesh.new();m.radius=r;m.height=r*2.0;m.radial_segments=12;m.rings=6;mesh=m
	preload("res://scripts/geographic_material_cue.gd").tag(shape,"metal" if body.get_meta("ferromagnetic",false) else ("wood" if spec.category=="crate" else ("stone" if spec.category=="rock" else "")))
	body.add_child(shape)
	if visual:
		var mi:=MeshInstance3D.new();mi.mesh=mesh
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#87919b") if spec.category=="rock" else (Color("#8b6545") if spec.category=="crate" else Color("#d1e8ed"));mat.roughness=0.85
		if body.get_meta("ferromagnetic",false):
			mat.albedo_color=Color("#606973");mat.metallic=.75;mat.roughness=.38
		mi.material_override=mat;body.add_child(mi)
	var p:Vector2=spec.position
	body.position=Vector3(p.x,world.height(p.x,p.y)+r/maxf(world.normal_at(p.x,p.y).y,0.67)+0.06,p.y)
	add_child(body)
	return body
func mark_hit(body:RigidBody3D)->void:
	if is_instance_valid(body):struck[body.get_meta("target_id")]=true
func clear_live()->void:
	for body in live.values():
		if is_instance_valid(body):
			retiring.emit(body);body.collision_layer=0;body.queue_free()
	live.clear()
	last_sync=Vector3.INF
	previous_companions.clear()
