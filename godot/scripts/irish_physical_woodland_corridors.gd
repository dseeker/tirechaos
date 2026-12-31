class_name IrishPhysicalWoodlandCorridors
extends Node3D
## Independent true-source mature woods. All new trunk/branch colliders
## and their visible source roots authorised at normal stage READY after
## original targets, regional streaming and rolling tire are registered.
## No source target identity, old placement, terrain or score change.
const FEATURE:=&"irish_physical_woodland_corridors"
const GROUPED_FEATURE:=&"irish_woodland_grove_bodies"
const MAX_TREES:=48
const MAX_WOOD_TRIANGLES:=95000
const SEED:=943827
var world:MountainWorld
var geo:RegionalUplandLandscape
var roots:Array[Dictionary]=[]
var groves:Array[Dictionary]=[]
var mesh_near:Mesh
var mesh_far:Mesh
var faces:PackedVector3Array
var root_base:=Vector3.ZERO
var wood_triangles:=0
var near_triangles:=0
var far_triangles:=0
var occupied:Array[Vector3]=[]
var fixed_protection:Array[Vector3]=[]
var current_groups:Array[Dictionary]=[]
var source_ok:=false
var grouped_bodies:=false
var spawn:=Vector2.ZERO

func configure(land:MountainWorld,landscape:RegionalUplandLandscape,initial_tire:Vector3)->bool:
	world=land;geo=landscape;spawn=Vector2(initial_tire.x,initial_tire.z)
	grouped_bodies=ExperimentalFeatures.runtime_requested(GROUPED_FEATURE) and ExperimentalFeatures.unavailable_reason(GROUPED_FEATURE).is_empty()
	if not ExperimentalFeatures.runtime_requested(FEATURE) or not ExperimentalFeatures.unavailable_reason(FEATURE).is_empty():return false
	if world.biome!=0 or not world.regional_profile is IrishRegionalTerrain or world.regional_profile is IrishMappedTerrain:return false
	mesh_near=RegionalMatureTreeArt.mesh_for("silver-birch",1)
	mesh_far=RegionalMatureTreeArt.mesh_for("silver-birch",2)
	if mesh_near==null or mesh_far==null:return false
	faces=geo._faces(mesh_near,true)
	if faces.size()<9 or faces.size()%3!=0:return false
	var low:=INF;var top:=-INF
	for v in faces:low=minf(low,v.y);top=maxf(top,v.y)
	var n:=0
	for v in faces:
		if v.y<=low+(top-low)*.08:root_base+=v;n+=1
	if n==0:return false
	root_base/=float(n);root_base.y=low
	near_triangles=mesh_near.get_faces().size()/3;far_triangles=mesh_far.get_faces().size()/3
	_collect_protection()
	var profile:=world.regional_profile as IrishRegionalTerrain
	# Existing geographic water centers, quiet side flanks and lower
	# slope pockets. Actual dry terrain determines final accepted roots.
	var sites:Array[Vector2]=[Vector2(92,-95),Vector2(108,105),Vector2(196,-111),Vector2(340,173),Vector2(475,-165),Vector2(730,205),Vector2(925,-180)]
	if world.has_irish_meadow_water():
		var river_x:=292.0;var river_z:=IrishRegionalTerrain.MEADOWS.river_center(river_x)
		sites.append(Vector2(river_x,river_z+23.0))
		for p in profile.meadow_pond_sites:
			var c:Vector2=p.center;var r:Vector2=p.radii
			if c.x>=120.0:sites.append(c+Vector2(r.x+18.0,-r.y-16.0))
	var rng:=RandomNumberGenerator.new();rng.seed=SEED
	for i in sites.size():
		if roots.size()>=MAX_TREES:break
		var center:=sites[i]
		var count:=0;var indices:Array[int]=[]
		for attempt in 100:
			if count>=6 or roots.size()>=MAX_TREES or wood_triangles+faces.size()/3>MAX_WOOD_TRIANGLES:break
			# Irregular interlocking crowns around a stable anchor; static
			# trunk clearance below is independent from canopy extent.
			var angle:=rng.randf()*TAU
			var radius:=sqrt(rng.randf())*20.0
			var q:=center+Vector2(cos(angle)*radius*1.25,sin(angle)*radius*.80)
			var scale:=rng.randf_range(.66,.93)
			if not _safe(q,scale):continue
			var yaw:=rng.randf()*TAU
			var d:=_root(q,scale,yaw,i,count)
			if d.is_empty():continue
			indices.append(roots.size());roots.append(d)
			occupied.append(Vector3(q.x,q.y,maxf(2.4,scale*2.7)))
			wood_triangles+=faces.size()/3;count+=1
		if count>0:groves.append({"site":i,"center":center,"indices":indices})
	if roots.size()<12:return false
	# Register all actual wood first. No visibility-dependent collider
	# allocation, activation deadline, camera/tire proximity or body pop.
	if grouped_bodies:
		for group in groves:_grove_body(group)
	else:
		for row in roots:_body(row)
	for group in groves:_batch(group)
	source_ok=true
	return true

func _collect_protection()->void:
	for d in geo.plans:
		var q:Vector2=d.p;fixed_protection.append(Vector3(q.x,q.y,float(d.physical_radius)+2.4))
	for b in world.find_children("*","CollisionObject3D",true,false):
		if b==world.surface:continue
		if b.is_in_group("terrain_obstacle") or b.is_in_group("scenery_obstacle") or b.is_in_group("field_wall") or b.is_in_group("farm_structure") or b is RigidBody3D:
			for c:CollisionShape3D in b.find_children("*","CollisionShape3D",true,false):
				if c.disabled or c.shape==null:continue
				var aabb:=c.global_transform*c.shape.get_debug_mesh().get_aabb()
				var q:=aabb.get_center();var ext:=aabb.size*.5
				var r:=Vector2(ext.x,ext.z).length()
				fixed_protection.append(Vector3(q.x,q.z,r+1.6))
	for t in world.targets.get_children():
		var q:Vector3=t.global_position;fixed_protection.append(Vector3(q.x,q.z,3.0))
	for o in world.wildlife:
		if is_instance_valid(o):
			var q:Vector3=o.global_position;fixed_protection.append(Vector3(q.x,q.z,3.2))

func _safe(p:Vector2,scale:float)->bool:
	var profile:=world.regional_profile
	if not Rect2(profile.minimum+Vector2.ONE*10.0,profile.dimensions()-Vector2.ONE*20.0).has_point(p):return false
	# Protect launch fan and example early play corridors, not observed
	# tire trajectory. All directions remain selectable, no fences.
	if p.x<48.0 or (p.x<160.0 and absf(p.y)<63.0):return false
	if p.distance_to(spawn)<12.0:return false
	if world.surface_kind(p.x,p.y)!="GRASS" or world.normal_at(p.x,p.y).y<.83 or world.in_lake(p.x,p.y):return false
	if world.lake_distance(p.x,p.y)<1.45:return false
	# Source trunk and root footprint fixed physical clearance. Crowns may
	# interlock naturally well above playable space.
	for old:Vector3 in fixed_protection:
		if p.distance_squared_to(Vector2(old.x,old.y))<pow(old.z+scale*1.25,2):return false
	for old:Vector3 in occupied:
		if p.distance_squared_to(Vector2(old.x,old.y))<pow(old.z+scale*2.0,2):return false
	return is_finite(world.surface_fx_height(p.x,p.y))

func _root(p:Vector2,factor:float,yaw:float,region:int,index:int)->Dictionary:
	var basis:=Basis(Vector3.UP,yaw)
	# Exact low source wood roots against actual collision geometry.
	var threshold:Array[float]=[]
	var height:=mesh_near.get_aabb().size.y
	for v in faces:
		if v.y>root_base.y+height*.09:continue
		var q:=basis*((v-root_base)*factor)
		threshold.append(world.surface_fx_height(p.x+q.x,p.y+q.z)-q.y)
	if threshold.size()<3:return {}
	threshold.sort()
	var h:=world.surface_fx_height(p.x,p.y)
	var y:=minf(h+.02,threshold[floori(float(threshold.size()-1)*.34)])-.025
	if not is_finite(y) or absf(y-h)>.35:return {}
	var origin:=Vector3(p.x,y,p.y)
	var move:=-root_base*factor
	return {"id":"IrishWoodland_%02d_%02d"%[region,index],"site":region,"p":p,"origin":origin,"factor":factor,"yaw":yaw,"move":move,"render":Transform3D(basis.scaled(Vector3.ONE*factor),origin+basis*move),"root_offset":y-h}

func _body(row:Dictionary)->void:
	var body:=StaticBody3D.new();body.name=row.id;body.add_to_group("terrain_obstacle")
	body.set_meta("upland_ecology_kind","Irish source physical woodland")
	body.collision_layer=1;body.collision_mask=4|8
	var material:=PhysicsMaterial.new();material.friction=.81;material.bounce=.14;body.physics_material_override=material
	add_child(body);body.position=row.origin;body.rotation.y=row.yaw
	var verts:=faces.duplicate()
	for i in verts.size():verts[i]*=float(row.factor)
	var shape:=ConcavePolygonShape3D.new();shape.set_faces(verts);shape.backface_collision=true
	var col:=CollisionShape3D.new();col.shape=shape;col.position=row.move;body.add_child(col)
	row.body=body;row.shape_ref=col

func _grove_body(group:Dictionary)->void:
	# All tree solids exist at ordinary READY; fewer broadphase proxies,
	# never a visibility-distance collider or a collisionless tall tree.
	var body:=StaticBody3D.new();body.name="IrishWoodlandGrove_%02d"%int(group.site)
	body.add_to_group("terrain_obstacle");body.add_to_group("irish_woodland_grove")
	body.set_meta("upland_ecology_kind","Irish source physical woodland grove")
	body.collision_layer=1;body.collision_mask=4|8
	var material:=PhysicsMaterial.new();material.friction=.81;material.bounce=.14;body.physics_material_override=material
	add_child(body)
	var center:Vector2=group.center
	body.position=Vector3(center.x,world.surface_fx_height(center.x,center.y),center.y)
	for index:int in group.indices:
		var row:=roots[index]
		var verts:=faces.duplicate()
		for i in verts.size():verts[i]*=float(row.factor)
		var shape:=ConcavePolygonShape3D.new();shape.set_faces(verts);shape.backface_collision=true
		var col:=CollisionShape3D.new();col.name=row.id;col.shape=shape
		col.set_meta("irish_woodland_tree_id",row.id)
		col.set_meta("irish_woodland_tree_origin",row.origin)
		col.rotation.y=row.yaw
		col.position=row.origin-body.position+Basis(Vector3.UP,float(row.yaw))*Vector3(row.move)
		body.add_child(col)
		row.body=body;row.shape_ref=col
	# Source shape owners are actual assigned engine shape indices, not
	# iteration order or a nearest-tree approximation.

static func actual_tree_owner(body:StaticBody3D,shape_index:int)->Dictionary:
	if not is_instance_valid(body) or not body.is_in_group("irish_woodland_grove") or shape_index<0:return {}
	var count:=0
	for owner_id in body.get_shape_owners():count+=body.shape_owner_get_shape_count(owner_id)
	if shape_index>=count:return {}
	var owner_id:=body.shape_find_owner(shape_index)
	var node:=body.shape_owner_get_owner(owner_id) as CollisionShape3D
	if not is_instance_valid(node) or not node.has_meta("irish_woodland_tree_id"):return {}
	return {"id":String(node.get_meta("irish_woodland_tree_id")),"node":node,"origin":node.get_meta("irish_woodland_tree_origin")}

func _batch(group:Dictionary)->void:
	var node:=MultiMeshInstance3D.new();node.name="WoodlandSourceGrove_"+str(group.site)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh_far;mm.instance_count=group.indices.size()
	var bounds:=AABB()
	for i in group.indices.size():
		var row:=roots[group.indices[i]]
		mm.set_instance_transform(i,row.render)
		var box:AABB=row.render*mesh_near.get_aabb();bounds=box if i==0 else bounds.merge(box)
	mm.custom_aabb=bounds.grow(.5);node.multimesh=mm;add_child(node)
	current_groups.append({"node":node,"center":group.center,"near":false})

func _process(_dt:float)->void:
	# Same full crown source model tiers, actual trunk stays authoritative
	# even at far distance. Broad hysteresis avoids rapid visual toggles.
	if not source_ok:return
	var camera:=get_viewport().get_camera_3d()
	if camera==null:return
	var p:=Vector2(camera.global_position.x,camera.global_position.z)
	for group in current_groups:
		var dist:=p.distance_to(group.center)
		if not group.near and dist<125.0:group.node.multimesh.mesh=mesh_near;group.near=true
		elif group.near and dist>155.0:group.node.multimesh.mesh=mesh_far;group.near=false

func snapshot()->Dictionary:
	var native:Array=[]
	for d in roots:native.append({"id":d.id,"site":d.site,"root":[d.origin.x,d.origin.y,d.origin.z],"root_offset":d.root_offset,"factor":d.factor,"actual_registered":is_instance_valid(d.get("body")) and is_instance_valid(d.get("shape_ref"))})
	return {"source_ok":source_ok,"roots":native,"registered":get_children().filter(func(n):return n is StaticBody3D).size(),"registered_shapes":roots.size(),"grouped_bodies":grouped_bodies,"wood_triangles":wood_triangles,"source_near_triangles":near_triangles,"source_far_triangles":far_triangles,"groves":groves.size(),"all_collision_registered_at_ready":source_ok,"native_source_roots":roots.size(),"physics_or_score_writes":0}


