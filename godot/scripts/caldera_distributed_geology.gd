class_name CalderaDistributedGeology
extends Node3D
## Deterministic field of real scanned rock clusters, distributed across
## the actual radial massif; only local substantial terrain is physical.
## Nothing follows a test route or moves toward a player. Far render LODs
## cannot be contacted; near full scan and collider share exact transforms.
const CENTER:=CalderaRadialRegion.CRATER
const BAND_RADII:=[245.0,440.0,645.0,850.0,1055.0,1260.0,1465.0,1665.0,1860.0]
const TILE:=128.0
const MAX_ACTIVE:=24
const MAX_PHYSICAL_TRIANGLES:=145000
const ACTIVATE_RADIUS:=245.0
const CONTACT_GUARD:=90.0
var world:MountainWorld
var field:CalderaRockLandscape
var profile:CalderaRadialRegion
var plans:Array[Dictionary]=[]
var occupancy:Array[Vector3]=[]
var cells:Dictionary={}
var batches:Dictionary={}
var active:Dictionary={}
var source:Array[Mesh]=[]
var far_mesh:Array[Mesh]=[]
var faces:Array[PackedVector3Array]=[]
var near_triangles:PackedInt32Array
var far_triangles:PackedInt32Array
var talus_mesh:Mesh
var talus_transforms:Dictionary={}
var sector_counts:=PackedInt32Array()
var band_counts:=PackedInt32Array()
var physical_triangles:=0
var peak_active:=0
var peak_triangles:=0
var peak_near_misses:=0
var peak_visual_triangles:=0
var far_visual_triangles:=0
var build_ms:=0.0
var activation_ms:=0.0
var physics_events:=0
var last_focus:=Vector2.INF
var last_radius:=0.0
var low_budget:=false
var activated_once:=false

func setup(land:MountainWorld,existing:CalderaRockLandscape,detailed:bool)->bool:
	world=land;field=existing;profile=world.regional_profile as CalderaRadialRegion
	if profile==null or field.meshes.size()<3:return false
	low_budget=WebProfile.compatibility() or not detailed
	var start:=Time.get_ticks_usec()
	for i in 3:
		source.append(field.meshes[i]);faces.append(field.faces[i])
		var id:String=["caldera_crag_a_lod360","caldera_crag_b_lod360","caldera_angular_stone_lod300"][i]
		far_mesh.append(world._import_mesh(id))
		if source.back()==null or far_mesh.back()==null:return false
		near_triangles.append(faces.back().size()/3);far_triangles.append(far_mesh.back().get_faces().size()/3)
	talus_mesh=world._import_mesh("caldera_angular_stone_lod120")
	if talus_mesh==null:return false
	# All original target and anchored scenery footprints, including the
	# localized editable volcanic arch, precede this independent layout.
	for t in world.targets.get_children():
		var p:Vector3=t.position
		occupancy.append(Vector3(p.x,p.z,2.5))
	for b in world.scenery.fixed:
		var p:Vector3=b.global_position
		occupancy.append(Vector3(p.x,p.z,3.0))
	for b in world.scenery.loose:
		var p:Vector3=b.global_position
		occupancy.append(Vector3(p.x,p.z,2.0))
	for b in world.find_children("*","StaticBody3D",true,false):
		if not b.is_in_group("terrain_obstacle"):continue
		var p:Vector3=b.global_position
		var r:=float(b.radius_m)+2.0 if b is VoxelSnowOutcrop else 3.2
		occupancy.append(Vector3(p.x,p.z,r))
	for d in field.placements:
		var p:Vector2=d.p;occupancy.append(Vector3(p.x,p.y,d.radius))
	sector_counts.resize(8);band_counts.resize(BAND_RADII.size())
	_author()
	_build_visuals()
	build_ms=float(Time.get_ticks_usec()-start)/1000.0
	return not plans.is_empty()

func _clear(p:Vector2,radius:float)->bool:
	if p.distance_to(CENTER)<200.0+radius or p.distance_to(CENTER)>1900.0-radius:return false
	if p.x<profile.minimum.x+radius or p.x>profile.maximum.x-radius or p.y<profile.minimum.y+radius or p.y>profile.maximum.y-radius:return false
	# Lava signed distance is a conservative footprint envelope; also
	# inspect actual perimeter bearings (not just center or visual shader).
	if profile.lava_signed_distance(p.x,p.y)<radius+3.0:return false
	for i in 8:
		var q:=p+Vector2.from_angle(float(i)*TAU/8.0)*radius
		if profile.is_lava(q.x,q.y):return false
	for other in occupancy:
		if p.distance_squared_to(Vector2(other.x,other.y))<pow(radius+other.z+2.0,2):return false
	return true

func _author()->void:
	# Each spatial sector/radial interval has a separately seeded habitat
	# search. No shared random sequence advances when another zone rejects
	# a site; wide coverage is repeatable, irregular and nonuniform.
	for band in BAND_RADII.size():
		for sector in 8:
			var r:=RandomNumberGenerator.new()
			r.seed=912763+band*93821+sector*73453
			var chosen:Dictionary={}
			for attempt in 14:
				var radius:float=BAND_RADII[band]+r.randf_range(-48.0,48.0 if band<8 else 28.0)
				var theta:=profile._route_angle(radius,sector)+PI/8.0+r.randf_range(-.235,.235)
				var p:=CENTER+Vector2.from_angle(theta)*radius
				var slope:=profile.normal_at(p.x,p.y).y
				if slope<.56:continue
				# Weathered crags are tied to the steeper upper/intermediate
				# shoulders. Lower depositional shelves favor angular blocks.
				var cliff:=band<7 and slope<.95 and r.randf()<.82
				var sku:=r.randi_range(0,1) if cliff else 2
				var size:=r.randf_range(7.0,15.0) if cliff else r.randf_range(2.4,6.0)
				var yaw:=theta+PI*.5+r.randf_range(-.80,.80)
				chosen=_plan(sku,p,size,yaw,cliff,sector,band,0,r)
				if not chosen.is_empty():break
			if chosen.is_empty():continue
			_append(chosen)
			# One independently placed large block at the deposit margin,
			# not a uniform row. Each sector has genuine distinct ground.
			for attempt in 7:
				var p:Vector2=chosen.p+Vector2.from_angle(r.randf()*TAU)*(float(chosen.radius)+r.randf_range(7.0,20.0))
				var block:=_plan(2,p,r.randf_range(1.0,3.2),r.randf_range(-PI,PI),false,sector,band,1,r)
				if not block.is_empty():_append(block);break
			_talus(chosen,r)

func _plan(sku:int,p:Vector2,size:float,yaw:float,cliff:bool,sector:int,band:int,part:int,r:RandomNumberGenerator)->Dictionary:
	# World size from exact shared source bounds; visual and physical
	# scaled faces preserve the source mesh/UV alignment.
	var mesh:=source[sku];var box:=mesh.get_aabb()
	var span:=maxf(.001,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	var factor:=maxf(.025,roundf(size/span*40.0)/40.0)
	var radius:=maxf(.45,Vector2(box.size.x,box.size.z).length()*.53*factor)
	if not _clear(p,radius):return {}
	var center:=Vector3(box.get_center().x,box.position.y,box.get_center().z)
	var basis:=Basis(Vector3.UP,yaw)
	# Exact collision terrain sampling, supported intersection quantile.
	var thresholds:Array[float]=[]
	var stride:=maxi(1,faces[sku].size()/80)
	for i in range(0,faces[sku].size(),stride):
		var q:Vector3=basis*((faces[sku][i]-center)*factor)
		thresholds.append(world.surface_fx_height(p.x+q.x,p.y+q.z)-q.y)
	thresholds.sort()
	if thresholds.is_empty():return {}
	var seat:float=thresholds[clampi(floori((thresholds.size()-1)*(.60 if cliff else .70)),0,thresholds.size()-1)]
	var high:=world.surface_fx_height(p.x,p.y)
	for offset in [Vector2(radius*.67,0),Vector2(-radius*.67,0),Vector2(0,radius*.67),Vector2(0,-radius*.67)]:
		high=maxf(high,world.surface_fx_height(p.x+offset.x,p.y+offset.y))
	seat=minf(seat,high+box.size.y*factor*.15)
	var exposed:=0;var embedded:=0
	for h in thresholds:
		if seat>h+.025:exposed+=1
		elif seat<h-.025:embedded+=1
	var er:=float(exposed)/thresholds.size();var ir:=float(embedded)/thresholds.size()
	if er<.30 or ir<.15:return {}
	var body_origin:=Vector3(p.x,seat,p.y)
	var move:=-center*factor
	var render:=Transform3D(basis.scaled(Vector3.ONE*factor),body_origin+basis*move)
	return {"id":"CalderaGeology_%02d_%02d_%d"%[sector,band,part],"sector":sector,"band":band,"p":p,"radius":radius,"sku":sku,"factor":factor,"origin":body_origin,"yaw":yaw,"move":move,"render":render,"exposed_ratio":er,"embedded_ratio":ir,"variant":r.randi_range(0,3),"size":size,"triangles":faces[sku].size()/3}

func _tile(p:Vector2)->Vector2i:return Vector2i(floori(p.x/TILE),floori(p.y/TILE))

func _append(d:Dictionary)->void:
	var i:=plans.size()
	plans.append(d)
	sector_counts[d.sector]+=1;band_counts[d.band]+=1
	var p:Vector2=d.p;occupancy.append(Vector3(p.x,p.y,d.radius))
	var cell:=_tile(p)
	if not cells.has(cell):cells[cell]=[]
	cells[cell].append(i)

func _talus(anchor:Dictionary,r:RandomNumberGenerator)->void:
	var box:=talus_mesh.get_aabb()
	var dim:=maxf(.001,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	for j in 5:
		var p:Vector2=anchor.p+Vector2.from_angle(r.randf()*TAU)*(float(anchor.radius)+r.randf_range(2.0,8.0))
		if not _clear(p,.20):continue
		if profile.normal_at(p.x,p.y).y<.60:continue
		var factor:=r.randf_range(.10,.24)/dim
		var basis:=Basis(Vector3.UP,r.randf()*TAU).scaled(Vector3.ONE*factor)
		var center:=Vector3(box.get_center().x,box.position.y+box.size.y*.55,box.get_center().z)
		var origin:=Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y)-basis*center
		var cell:=_tile(p)
		if not talus_transforms.has(cell):talus_transforms[cell]=[]
		talus_transforms[cell].append(Transform3D(basis,origin))

func _batch(mesh:Mesh,poses:Array,mat:Material,label:String,cell:Vector2i,macro:bool)->MultiMeshInstance3D:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
	mm.instance_count=poses.size()
	var origin:=Vector3(cell.x*TILE,0,cell.y*TILE)
	for i in poses.size():
		var pose:Transform3D=poses[i];pose.origin-=origin
		mm.set_instance_transform(i,pose)
	var node:=MultiMeshInstance3D.new();node.name=label
	node.multimesh=mm;node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not macro else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end=(1500.0 if low_budget else 2300.0) if macro else (90.0 if low_budget else 140.0)
	node.visibility_range_end_margin=30.0 if macro else 14.0
	add_child(node);node.position=origin
	return node

func _group_key(cell:Vector2i,sku:int,variant:int)->String:return "%d:%d:%d:%d"%[cell.x,cell.y,sku,variant]

func _build_visuals()->void:
	for cell in cells:
		var groups:Dictionary={}
		for i:int in cells[cell]:
			var d:Dictionary=plans[i]
			var key:=_group_key(cell,d.sku,d.variant)
			d.group=key
			if not groups.has(key):groups[key]={"sku":d.sku,"variant":d.variant,"poses":[]}
			d.group_index=groups[key].poses.size()
			groups[key].poses.append(d.render)
		for key in groups:
			var group:Dictionary=groups[key];var sku:int=group.sku
			var node:=_batch(far_mesh[sku],group.poses,field._placement_material(source[sku],"distributed",group.variant),"VolcanicField_"+key.replace(":","_"),cell,true)
			batches[key]={"node":node,"sku":sku,"resident":0,"count":group.poses.size(),"poses":group.poses}
			far_visual_triangles+=far_triangles[sku]*group.poses.size()
	for cell in talus_transforms:
		var data:Array=talus_transforms[cell]
		_batch(talus_mesh,data,field._placement_material(source[2],"talus",1),"ClusterTalus_%d_%d"%[cell.x,cell.y],cell,false)
		far_visual_triangles+=talus_mesh.get_faces().size()/3*data.size()
	peak_visual_triangles=far_visual_triangles

func _activate(i:int)->void:
	var d:Dictionary=plans[i]
	var body:=StaticBody3D.new();body.name=d.id
	body.add_to_group("terrain_obstacle")
	body.set_meta("distributed_geology",true)
	body.set_meta("sector",d.sector);body.set_meta("band",d.band)
	body.collision_layer=1;body.collision_mask=4|8
	var pm:=PhysicsMaterial.new();pm.friction=.82;pm.bounce=.14;body.physics_material_override=pm
	add_child(body);body.position=d.origin;body.rotation.y=d.yaw
	var verts:=faces[d.sku].duplicate()
	for j in verts.size():verts[j]*=float(d.factor)
	var shape:=ConcavePolygonShape3D.new();shape.set_faces(verts);shape.backface_collision=true
	var col:=CollisionShape3D.new();col.shape=shape;col.position=d.move;body.add_child(col)
	active[i]=body;physical_triangles+=d.triangles
	var group:Dictionary=batches[d.group]
	group.resident+=1
	# Actual visible near batch uses the same full source triangles.
	group.node.multimesh.mesh=source[d.sku]
	physics_events+=1

func _deactivate(i:int)->void:
	var d:Dictionary=plans[i]
	var body:StaticBody3D=active[i]
	remove_child(body);body.queue_free();active.erase(i)
	physical_triangles-=d.triangles
	var group:Dictionary=batches[d.group]
	group.resident-=1
	if group.resident==0:group.node.multimesh.mesh=far_mesh[d.sku]

func sync(position:Vector3,velocity:Vector3=Vector3.ZERO,force:=false)->void:
	if plans.is_empty():return
	var p:=Vector2(position.x,position.z)
	var radius:=ACTIVATE_RADIUS+clampf(velocity.length()*.85,0.0,125.0)
	if not force and last_focus.is_finite() and p.distance_to(last_focus)<12.0 and absf(radius-last_radius)<20.0:return
	var start:=Time.get_ticks_usec()
	last_focus=p;last_radius=radius
	# Preserve upper summit physics island. Every new rock is at least200m
	# from vent; activation begins at125m radial, safely ahead of contact.
	var upper:=p.distance_to(CENTER)<125.0
	var wanted:Array[int]=[]
	if not upper:
		for i in plans.size():
			var d:Dictionary=plans[i]
			if p.distance_to(d.p)<=radius+float(d.radius):wanted.append(i)
	wanted.sort_custom(func(a,b):return p.distance_squared_to(plans[a].p)<p.distance_squared_to(plans[b].p))
	# Deterministic nearest-first budget. With sparse actual habitat
	# density, the mandatory near contact guard is covered in every cell.
	var keep:Dictionary={};var budget:=0
	for i in wanted:
		var d:Dictionary=plans[i]
		if keep.size()>=MAX_ACTIVE or budget+int(d.triangles)>MAX_PHYSICAL_TRIANGLES:continue
		keep[i]=true;budget+=d.triangles
	# Unload before creating, preserve bounded physics at stream jumps.
	for i in active.keys():
		if not keep.has(i):_deactivate(i)
	for i in keep:
		if not active.has(i):_activate(i)
	var missed:=0
	for i in wanted:
		if p.distance_to(plans[i].p)<CONTACT_GUARD+float(plans[i].radius) and not active.has(i):missed+=1
	peak_near_misses=maxi(peak_near_misses,missed)
	peak_active=maxi(peak_active,active.size());peak_triangles=maxi(peak_triangles,physical_triangles)
	var vis:=far_visual_triangles
	for group in batches.values():
		if group.resident>0:
			vis+=(near_triangles[group.sku]-far_triangles[group.sku])*group.count
	peak_visual_triangles=maxi(peak_visual_triangles,vis)
	activation_ms=maxf(activation_ms,float(Time.get_ticks_usec()-start)/1000.0)

func snapshot()->Dictionary:
	return {"planned":plans.size(),"sectors":Array(sector_counts),"radial_bands":Array(band_counts),"visual_batches":batches.size(),"active":active.size(),"active_triangles":physical_triangles,"peak_active":peak_active,"peak_triangles":peak_triangles,"peak_unprotected_near":peak_near_misses,"peak_visual_triangles":peak_visual_triangles,"far_visual_triangles":far_visual_triangles,"layout_ms":build_ms,"activation_max_ms":activation_ms,"physics_activations":physics_events}
