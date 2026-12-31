class_name IrishRockField
extends Node3D
## Irish meadow geology only. Authored, varied CC0 scanned stones from
## existing game assets. Near-field fixed stones use precisely the same
## triangles for visual surface and static Jolt collision; no proxy barriers.
## Relative protrusion is measured against the actual 2m terrain triangles,
## not an analytic smooth height approximation.
const BURIED_COUNT:=38
const MID_COUNT:=9
const OUTCROP_COUNT:=6
const LOOSE_COUNT:=10
var world:MountainWorld
var meshes:Array[Mesh]=[]
var records:Array[Dictionary]=[]
var placed:Array[Vector2]=[]
var batches:Dictionary={}
var rng:=RandomNumberGenerator.new()
var triangle_count:=0
var loose_count:=0

func configure(terrain:MountainWorld)->void:
	world=terrain
	rng.seed=665319
	var model:Node=load("res://assets/models/farm_wall_stones.glb").instantiate()
	var found:=model.find_children("*","MeshInstance3D",true,false)
	found.sort_custom(func(a,b):return str(a.name)<str(b.name))
	for visual in found:
		if visual.mesh!=null:meshes.append(visual.mesh)
	model.free()
	# Large exposed side outcrops use a second original source model. An
	# imported real LOD is shared by both render profiles and collision.
	var hero:Mesh=world._import_mesh("boulder")
	if hero!=null:meshes.append(WebProfile.reduced_mesh(hero,1800,false))

func _safe_site(p:Vector2,clearance:float)->bool:
	if p.distance_to(Vector2(world.START,0.0))<6.0 or world.outside_map(Vector3(p.x,world.height(p.x,p.y),p.y)):return false
	if world.normal_at(p.x,p.y).y<.82:return false
	for other in placed:
		if other.distance_to(p)<clearance:return false
	# Only avoid physical overlap with actual known object sites, never
	# reserve continuous rails/lanes or exclude the central meadow.
	for target in world.targets.get_children():
		if Vector2(target.position.x,target.position.z).distance_to(p)<clearance*.60+1.1:return false
	for site in CareerStageTargets.SITES:
		if p.distance_to(site)<clearance*.60+.7:return false
	if is_instance_valid(world.farm_props):
		for child in world.farm_props.get_children():
			if child is StaticBody3D and child.is_in_group("field_wall") and Vector2(child.position.x,child.position.z).distance_to(p)<clearance+1.4:return false
	var shelters:Array[Vector2]=world.farm_props.shelter_sites() if is_instance_valid(world.farm_props) else IrishFarmProps.SHELTER_SITES
	for site in shelters:
		if p.distance_to(site)<5.0+clearance*.5:return false
	# Trees and other scanned rigid scenery already exist; do not put a
	# stone through the rooted trunks.
	for obj in world.scenery.fixed:
		if obj.get_meta("scenery_kind","")=="tree" and Vector2(obj.global_position.x,obj.global_position.z).distance_to(p)<clearance*.6:return false
	return true

func _position(min_side:float,max_side:float,min_x:float,max_x:float,clearance:float)->Vector2:
	for attempt in 180:
		var p:=Vector2(rng.randf_range(min_x,max_x),rng.randf_range(min_side,max_side)*(-1.0 if rng.randf()<.5 else 1.0))
		if _safe_site(p,clearance):return p
	return Vector2.INF

func _batch(mesh:Mesh,index:int,tr:Transform3D)->void:
	var key:=Vector3i(index,floori(tr.origin.x/24.0),floori(tr.origin.z/24.0))
	if not batches.has(key):batches[key]=[]
	batches[key].append(tr)

func _anchor(p:Vector2,index:int,dimensions:Vector3,protrusion:float,kind:String,hazard_id:=-1)->StaticBody3D:
	var mesh:=meshes[index]
	var box:=mesh.get_aabb()
	var scale:=dimensions/box.size
	var center:=box.get_center()
	# Source-axis scale followed by rotation, consistently in both paths.
	var basis:=Basis.from_euler(Vector3(rng.randf_range(-.25,.25),rng.randf()*TAU,rng.randf_range(-.22,.22)))*Basis.from_scale(scale)
	var faces:=mesh.get_faces()
	var original_site:=p
	var hard_clearance_unresolved:=false
	# Measure the actual rotated/source-scaled projected mesh. Move only
	# potentially blocking near-axle relief leaving low stones unchanged.
	# No source object deletion, no random trajectory tuning.
	if IrishStarterHardClearance.active(world) and protrusion>=IrishStarterHardClearance.ROCK_HARD_PROTRUSION:
		var footprint:=0.0
		for vertex in faces:
			var q:Vector3=basis*(vertex-center)
			footprint=maxf(footprint,Vector2(q.x,q.z).length())
		if IrishStarterHardClearance.hard_rock(protrusion,footprint) and IrishStarterHardClearance.intersects(p,footprint):
			var clearance:=3.8 if kind=="weathered" else (5.0 if kind=="hazard" else 6.0)
			var found:=false
			for candidate in IrishStarterHardClearance.relocation_candidates(p,footprint):
				if not _safe_site(candidate,clearance):continue
				p=candidate;found=true;break
			hard_clearance_unresolved=not found
	var transformed:=PackedVector3Array()
	transformed.resize(faces.size())
	var peak_delta:=-INF
	var lower_delta:=INF
	var top_point:=Vector3.ZERO
	for i in faces.size():
		var vertex:=basis*(faces[i]-center)
		transformed[i]=vertex
		var rel:=vertex.y-world._lake_ground_height(p.x+vertex.x,p.y+vertex.z)
		if rel>peak_delta:peak_delta=rel;top_point=vertex
		lower_delta=minf(lower_delta,rel)
	var pos:=Vector3(p.x,protrusion-peak_delta,p.y)
	var body:=StaticBody3D.new()
	body.name="FixedBoulder_%02d"%hazard_id if hazard_id>=0 else "IrishStone_%03d"%records.size()
	body.collision_layer=1
	body.collision_mask=4|8
	body.set_meta("irish_geology",kind)
	body.set_meta("rock_protrusion_m",protrusion)
	body.set_meta("rock_peak",pos+top_point)
	body.set_meta("rock_model_index",index)
	if p!=original_site or hard_clearance_unresolved:
		body.set_meta("starter_hard_original_site",original_site)
		body.set_meta("starter_hard_clearance_unresolved",hard_clearance_unresolved)
	body.set_meta("rock_buried_depth_m",maxf(0.0,-(lower_delta+pos.y)))
	if hazard_id>=0:body.add_to_group("terrain_obstacle")
	else:
		body.add_to_group("scenery_obstacle")
		body.set_meta("scenery_kind","rock")
	var pm:=PhysicsMaterial.new()
	pm.friction=.77;pm.bounce=.14
	body.physics_material_override=pm
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(transformed)
	var col:=CollisionShape3D.new();col.shape=shape;body.add_child(col)
	add_child(body);body.position=pos
	if hazard_id<0:world.scenery.fixed.append(body)
	var tr:=Transform3D(basis,pos-basis*center)
	_batch(mesh,index,tr)
	records.append({"body":body,"mesh":mesh,"transform":tr,"protrusion":protrusion,"buried":body.get_meta("rock_buried_depth_m"),"kind":kind,"model_index":index,"peak":pos+top_point})
	placed.append(p);triangle_count+=faces.size()/3
	return body

func _flush()->void:
	for key in batches:
		var trs:Array=batches[key]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=meshes[key.x]
		mm.instance_count=trs.size()
		var origin:=Vector3(key.y*24.,0,key.z*24.)
		for i in trs.size():
			var tr:Transform3D=trs[i];tr.origin-=origin
			mm.set_instance_transform(i,tr)
		var inst:=MultiMeshInstance3D.new()
		inst.name="IrishGeology_%d_%d_%d"%[key.x,key.y,key.z]
		inst.multimesh=mm;inst.position=origin
		if WebProfile.compatibility():inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	batches.clear()

func build()->void:
	if meshes.size()<6:return
	var hero:=meshes.size()-1
	# Worn glacial/field stones sit *in* the meadow. Many are low enough
	# for a bicycle tire to roll across rather than encounter a giant wall.
	# Several near the rolling field; placement spans both sides and center.
	for i in BURIED_COUNT:
		var p:=_position(0.0,39.0,8.0,world.finish_x+12.0,2.1)
		if not p.is_finite():continue
		var dimensions:=Vector3(rng.randf_range(.27,.75),rng.randf_range(.18,.38),rng.randf_range(.28,.82))
		_anchor(p,i%6,dimensions,rng.randf_range(.025,.095),"buried")
	for i in MID_COUNT:
		var p:=_position(8.0,46.0,12.0,world.finish_x+18.0,3.8)
		if not p.is_finite():continue
		_anchor(p,(i+2)%6,Vector3(rng.randf_range(.42,1.1),rng.randf_range(.34,.62),rng.randf_range(.48,1.2)),rng.randf_range(.12,.24),"weathered")
	for i in OUTCROP_COUNT:
		var p:=_position(35.0,66.0,-16.0,world.finish_x+22.0,6.0)
		if not p.is_finite():continue
		var variant:=hero if i%2==0 else i%6
		_anchor(p,variant,Vector3(rng.randf_range(1.0,2.1),rng.randf_range(.65,1.30),rng.randf_range(.95,1.8)),rng.randf_range(.34,.72),"outcrop")
	# Preserve the original three fixed hazard identities and difficulty
	# accounting: real varied outcrops placed away from the gentle center.
	world.hazard_count=3
	for i in 3:
		var p:=_position(28.0+float(i)*4.0,62.0,18.0+float(i)*19.,45.0+float(i)*26.,5.0)
		if not p.is_finite():continue
		var dims:Vector3=[Vector3(.88,.52,.76),Vector3(1.35,.8,1.16),Vector3(1.85,1.22,1.48)][i]
		_anchor(p,hero if i==2 else (i+3)%6,dims,[.22,.39,.66][i],"hazard",i)
	# A handful of true finite-mass loose stones. SceneryPhysics owns
	# actual body/mesh and replay lifecycle; these aren't hidden blockers.
	for i in LOOSE_COUNT:
		var p:=_position(10.0,45.0,9.0,world.finish_x-7.,2.2)
		if not p.is_finite():continue
		var mesh:=meshes[(i+1)%6]
		var box:=mesh.get_aabb()
		var dimensions:=Vector3(rng.randf_range(.09,.17),rng.randf_range(.045,.085),rng.randf_range(.10,.18))
		var b:=Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(dimensions/box.size)
		var tr:=Transform3D(b,Vector3(p.x,world._lake_ground_height(p.x,p.y),p.y)-b*box.get_center())
		var arr:Array[Transform3D]=[tr]
		var existing:=world.scenery.loose.size()
		world.scenery.rocks(mesh,arr)
		if world.scenery.loose.size()>existing:
			loose_count+=1
			var loose:RigidBody3D=world.scenery.loose.back()
			loose.set_meta("irish_geology","loose")
			var shape:=loose.get_child(0).shape as ConvexPolygonShape3D
			var lift:=-INF
			for vertex in shape.points:
				var point:=loose.transform*vertex
				lift=maxf(lift,world._lake_ground_height(point.x,point.z)-point.y)
			loose.position.y+=lift+.013
			loose.sleeping=true
		placed.append(p)
	_flush()
