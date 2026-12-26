class_name CalderaBiomeScatter
extends Node3D
## Visually irregular weathered ash/scoria patches, not a carpet. Microclasts
## are mostly buried (<8cm exposed), with real solid lower-margin trees.
## Large crater outcrops and talus remain owned by the independent rock field.
const CELL:=CalderaBiomePlan.CELL
const CENTER:=CalderaRadialRegion.CRATER
var world:MountainWorld
var terrain:CalderaRadialRegion
var plan:CalderaBiomePlan
var live:Dictionary={}
var records:Dictionary={}
var trees:Array[Transform3D]=[]
var tree_bodies:Dictionary={}
const TRUNK_PHYSICS_RADIUS:=240.0
var clearance:Dictionary={}
var stone_near:Mesh
var stone_far:Mesh
var deadwood:Mesh
var patch_noise:=FastNoiseLite.new()
var clock:=0.0
var radius:=85.0
var web:=false
var max_cells:=0
var max_instances:=0
var last_generation_ms:=0.0
var focus:=Vector3.INF
var active_count:=0
var pending:=0

func configure(land:MountainWorld,detailed:bool)->bool:
	world=land
	terrain=land.regional_profile as CalderaRadialRegion
	if terrain==null:return false
	web=WebProfile.compatibility()
	var profile:="web" if web else ("high" if detailed else "low")
	var path:="res://assets/caldera_biome/caldera_bake_"+profile+".res"
	if not ResourceLoader.exists(path):return false
	plan=load(path) as CalderaBiomePlan
	if plan==null or plan.version!=CalderaBiomePlan.VERSION or plan.profile!=profile or plan.templates.size()!=16:return false
	radius=58.0 if web else (112.0 if detailed else 85.0)
	patch_noise.seed=36017;patch_noise.frequency=.035;patch_noise.fractal_octaves=3
	var source:=world._import_mesh("caldera_angular_stone")
	if source==null:return false
	var material:=source.surface_get_material(0) as StandardMaterial3D
	if material==null:return false
	var tint:=material.duplicate() as StandardMaterial3D
	tint.vertex_color_use_as_albedo=true
	tint.albedo_color=Color("#b2a7a0")
	# Offline topology-decimated exact source scan with the original UVs.
	# Explicit budget; the original importer LOD missed the Web triangle
	# target and submitted ~120k primitives for only90 small clasts.
	stone_near=world._import_mesh("caldera_angular_stone_lod300") if web or not detailed else source.duplicate() as Mesh
	stone_far=world._import_mesh("caldera_angular_stone_lod120")
	if stone_near==null or stone_far==null:return false
	stone_near=stone_near.duplicate() as Mesh
	stone_far=stone_far.duplicate() as Mesh
	stone_near.surface_set_material(0,tint)
	stone_far.surface_set_material(0,tint)
	if not web and detailed:stone_near=WebProfile.reduced_mesh(stone_near,1600,false)
	# Scene already includes every actual target/parked carton and physical
	# scenery. The independent crater rock field remains untouched.
	clearance=MeadowScatterBake.exclusion_grid(world)
	for target in world.targets.get_children():
		for shape in target.find_children("*","CollisionShape3D",true,false):_exclude_shape(shape)
	for body in world.scenery.fixed:
		for shape in body.find_children("*","CollisionShape3D",true,false):_exclude_shape(shape)
	for body in world.scenery.loose:
		for shape in body.find_children("*","CollisionShape3D",true,false):_exclude_shape(shape)
	for child in world.find_children("*","StaticBody3D",true,false):
		if child.is_in_group("terrain_obstacle"):
			var p:Vector3=child.global_position
			MeadowScatterBake._add_exclusion(clearance,Vector2(p.x,p.z),2.6)
	if is_instance_valid(world.caldera_rock_landscape) and is_instance_valid(world.caldera_rock_landscape.distributed):
		for geo in world.caldera_rock_landscape.distributed.plans:_exclude_plan(geo.p,float(geo.radius)+1.0)
	_build_deadwood()
	sync_at(Vector3(world.START,world.surface_fx_height(world.START,0),0),8)
	return true

func _exclude_shape(c:CollisionShape3D)->void:
	if c.shape==null or c.disabled:return
	var bounds:=c.shape.get_debug_mesh().get_aabb()
	var center:=c.global_transform*bounds.get_center()
	var extent:=bounds.size*.5*c.global_transform.basis.get_scale().abs()
	var pad:=Vector2(extent.x,extent.z).length()
	# Large actual crags span multiple clearance-grid cells; conservatively
	# split their footprint into small discs so neighboring cells query it.
	if pad<=8.0:MeadowScatterBake._add_exclusion(clearance,Vector2(center.x,center.z),pad)
	else:
		var count:=ceili(pad/6.0)
		for x in range(-count,count+1):
			for z in range(-count,count+1):
				var offset:=Vector2(x,z)*6.0
				if offset.length()<=pad+4.0:MeadowScatterBake._add_exclusion(clearance,Vector2(center.x,center.z)+offset,5.0)

func _exclude_plan(p:Vector2,radius:float)->void:
	if radius<=8.0:MeadowScatterBake._add_exclusion(clearance,p,radius);return
	var count:=ceili(radius/6.0)
	for x in range(-count,count+1):
		for z in range(-count,count+1):
			var offset:=Vector2(x,z)*6.0
			if offset.length()<=radius+4.0:MeadowScatterBake._add_exclusion(clearance,p+offset,5.0)

func _deadwood_mesh()->Mesh:
	var source:=world._import_mesh("windswept_tree")
	if source==null:return null
	var out:=ArrayMesh.new()
	# Actual CC0 wood surface, omit green leaves AND alpha leaf/twig cards.
	for i in source.get_surface_count():
		var mat:=source.surface_get_material(i) as StandardMaterial3D
		if mat==null or mat.resource_name!="island_tree_02":continue
		out.add_surface_from_arrays(source.surface_get_primitive_type(i),source.surface_get_arrays(i))
		var bark:=mat.duplicate() as StandardMaterial3D
		bark.resource_name="island_tree_02"
		bark.albedo_color=Color("#5a4b41");bark.roughness=1.0
		out.surface_set_material(out.get_surface_count()-1,bark)
	return out if out.get_surface_count()>0 else null

func _build_deadwood()->void:
	deadwood=_deadwood_mesh()
	if deadwood==null:return
	var aabb:=deadwood.get_aabb()
	# Sparse established lower catchments, >1.35km from vent, cool >70m
	# from active lava and away from channel travel corridors.
	for branch in 8:
		for i in 3:
			var midpoint:=terrain.route_point(1450.0+float(i)*155.0,branch,(-1.0 if (branch+i)%2==0 else 1.0)*(180.0+i*19.0))
			var cell:=Vector2i(floori(midpoint.x/CELL),floori(midpoint.y/CELL))
			var data:=plan.points(cell)
			for k in range(0,data.size(),4):
				var p:=Vector2(data[k],data[k+1])
				if terrain.lava_signed_distance(p.x,p.y)<70.0 or p.distance_to(CENTER)<1350.0:continue
				if terrain.normal_at(p.x,p.y).y<.85 or not MeadowScatterBake.clear_site(clearance,p,5.0):continue
				var scale:=lerpf(2.6,4.9,absf(sin(data[k+2]*3.1)))/maxf(aabb.size.y,.01)
				var basis:=Basis(Vector3.UP,data[k+2]).scaled(Vector3.ONE*scale)
				var base:=Vector3(p.x,terrain.collision_height(p.x,p.y)-.07,p.y)
				var origin:=base-basis*Vector3(aabb.get_center().x,aabb.position.y,aabb.get_center().z)
				trees.append(Transform3D(basis,origin))
				MeadowScatterBake._add_exclusion(clearance,p,3.8)
				break
	# Visuals may be visible on a distant lower margin, but no eager static
	# physics island is added to the upper summit. Actual wood colliders are
	# streamed + hysteresis long before the tire can approach.
	world._instances(deadwood,trees,"CalderaScorchedTrunks")

func sync_trees(position:Vector3)->void:
	var at:=Vector2(position.x,position.z)
	for key in tree_bodies.keys():
		var body:StaticBody3D=tree_bodies[key]
		var p:Vector3=trees[key].origin
		if at.distance_to(Vector2(p.x,p.z))>TRUNK_PHYSICS_RADIUS+60.0:
			world.scenery.fixed.erase(body)
			world.scenery.remove_child(body);body.queue_free();tree_bodies.erase(key)
	for i in trees.size():
		if tree_bodies.has(i):continue
		var p:Vector3=trees[i].origin
		if at.distance_to(Vector2(p.x,p.z))>TRUNK_PHYSICS_RADIUS:continue
		var before:=world.scenery.fixed.size()
		world.scenery.trees(deadwood,[trees[i]],"windswept_tree")
		if world.scenery.fixed.size()>before:
			var body:StaticBody3D=world.scenery.fixed.back()
			body.name="CalderaDeadwood_%d"%i
			tree_bodies[i]=body

func _clast_records(cell:Vector2i)->Array:
	var points:=plan.points(cell)
	var result:Array=[]
	var aabb:=stone_near.get_aabb()
	var span:=maxf(aabb.size.x,maxf(aabb.size.y,aabb.size.z))
	for k in range(0,points.size(),4):
		var p:=Vector2(points[k],points[k+1])
		if not Rect2(terrain.minimum,terrain.dimensions()).has_point(p):continue
		# Independent crater talus pass owns inner200m. Keep cool margins
		# near flowing lava free of misplaced microclasts.
		if p.distance_to(CENTER)<200.0:continue
		var lava:=terrain.lava_signed_distance(p.x,p.y)
		if lava<3.0 or not MeadowScatterBake.clear_site(clearance,p,.25):continue
		var noise:=patch_noise.get_noise_2d(p.x,p.y)
		var rib:=sin(p.x*.028+p.y*.021)*cos(p.y*.039-p.x*.012)
		# Irregular sheets of tephra, between broad exposed cooled crust.
		var chance:=clampf(.28+noise*.85+rib*.22,.035,.80)
		var roll:=absf(sin(points[k+2]*127.5+points[k+3]*53.6))
		if roll>chance:continue
		var normal:=terrain.normal_at(p.x,p.y)
		if normal.y<.69:continue
		var size:=lerpf(.08,.31,absf(cos(points[k+2]*11.6)))
		var y:=terrain.collision_height(p.x,p.y)
		var yaw:=points[k+2]
		# Scale a single actual scan, bury most of it into local ground.
		# Maximum exposed vertical relief <= 8cm; no invisible large rock
		# that a tiny tire can pass through. Macro rocks have real Jolt bodies.
		var axis:=normal.cross(Vector3.FORWARD).normalized()
		var basis:=Basis(axis,normal,axis.cross(normal).normalized())*Basis(Vector3.UP,yaw)
		var uniform:=size/maxf(span,.001)
		var vscale:=minf(uniform,.135/maxf(aabb.size.y,.001))
		basis=basis.scaled_local(Vector3(uniform,vscale,uniform))
		var anchor:=Vector3(p.x,y,p.y)
		var origin:=anchor-basis*Vector3(aabb.get_center().x,aabb.position.y+aabb.size.y*.51,aabb.get_center().z)
		var oxide:=smoothstep(.0,.54,noise+.18*rib)
		var color:=Color("#776763").lerp(Color("#a69780"),oxide)
		if lava<15.0 and noise>.12:color=Color("#bfaa74") # mineral/oxide palette, not actual sulfur mapping
		result.append({"transform":Transform3D(basis,origin),"ground":anchor,"color":color,"size":size,"lava":lava})
	return result

func _center(cell:Vector2i)->Vector2:return (Vector2(cell)+Vector2.ONE*.5)*CELL
func _far(cell:Vector2i,at:Vector2)->bool:return _center(cell).distance_to(at)>(40.0 if web else 58.0)
func _add_cell(cell:Vector2i,at:Vector2)->void:
	var start:=Time.get_ticks_usec()
	var rs:=_clast_records(cell)
	records[cell]=rs
	var inst:=MultiMeshInstance3D.new();inst.name="Scoria_%d_%d"%[cell.x,cell.y]
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true
	mm.mesh=stone_far if _far(cell,at) else stone_near
	mm.instance_count=rs.size()
	var base:=Vector3(cell.x*CELL,0,cell.y*CELL)
	for i in rs.size():
		var tr:Transform3D=rs[i].transform;tr.origin-=base
		mm.set_instance_transform(i,tr);mm.set_instance_color(i,rs[i].color)
	inst.position=base;inst.multimesh=mm;inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst);live[cell]=inst
	active_count+=rs.size()
	last_generation_ms=maxf(last_generation_ms,float(Time.get_ticks_usec()-start)/1000.0)
func sync_at(position:Vector3,limit:=4)->void:
	if plan==null:return
	var at:=Vector2(position.x,position.z)
	var mid:=Vector2i(floori(at.x/CELL),floori(at.y/CELL))
	var r:=ceili(radius/CELL)
	for key in live.keys():
		if _center(key).distance_to(at)>radius+CELL*.4:
			var inst:MultiMeshInstance3D=live[key]
			remove_child(inst);inst.queue_free()
			active_count-=records[key].size();records.erase(key);live.erase(key)
		else:
			var inst:MultiMeshInstance3D=live[key]
			var d:=_center(key).distance_to(at)
			# Hysteresis avoids frame-to-frame far mesh flipping.
			if d<(35.0 if web else 53.0) and inst.multimesh.mesh==stone_far:inst.multimesh.mesh=stone_near
			elif d>(45.0 if web else 63.0) and inst.multimesh.mesh==stone_near:inst.multimesh.mesh=stone_far
	var wanted:Array[Vector2i]=[]
	for x in range(-r,r+1):
		for z in range(-r,r+1):
			var key:=mid+Vector2i(x,z)
			if not live.has(key) and _center(key).distance_to(at)<radius:wanted.append(key)
	wanted.sort_custom(func(a,b):return _center(a).distance_squared_to(at)<_center(b).distance_squared_to(at))
	for i in mini(limit,wanted.size()):_add_cell(wanted[i],at)
	pending=maxi(0,wanted.size()-limit)
	max_cells=maxi(max_cells,live.size());max_instances=maxi(max_instances,active_count)
	focus=position
func step(delta:float,position:Vector3)->void:
	clock+=delta
	if clock<.18:return
	clock=0.0
	sync_trees(position)
	if not focus.is_finite() or pending>0 or position.distance_to(focus)>8.0:sync_at(position,4)
