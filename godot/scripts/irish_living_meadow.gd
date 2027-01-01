class_name IrishLivingMeadow
extends Node3D
## Additional authored summer habitat, strictly visual. Existing regional
## terrain, physical wildlife, colliders, hit ledger and progress own gameplay.
## Deterministic roots tied to world metres; bounded close streamed cells.
const ROOT:="res://assets/irish_surface/"
const CELL:=8.0
const ID:=&"irish_living_meadow"
const TURF_VARIANTS:=["tiny_a","tiny_e","tiny_f"]
const KINDS:=["short_turf","medium_grass","flower","herb"]
var world:Node3D
var landscape:Node3D
var profile:RegionalTerrainScale
var low:=false
var models:Array[Dictionary]=[]
var materials:Array[ShaderMaterial]=[]
var roles:Array[Array]=[[],[],[],[]]
var live:Dictionary={}
var dry_cells:Dictionary={}
var blocked:Dictionary={}
var blocked_center:=Vector2.INF
var clearance:Dictionary={}
var habitat:=FastNoiseLite.new()
var clock:=0.0
var sync_clock:=0.0
var camera_center:=Vector2.INF
var live_count:=0
var live_triangles:=0
var live_butterflies:=0
var peak_count:=0
var peak_triangles:=0
var roots_built:=0
var water_edge_roots:=0
var peak_butterflies:=0
var birds:Array[LivingBird]=[]
var wing_meshes:Array[Mesh]=[]
var butterfly_body:Mesh
var flocks_key:=Vector2i(-9999,-9999)
var bird_anim_clock:=0.0
var richer_fauna:=false
var scenic_flocks:Dictionary={}
var scenic_flock_candidates:Dictionary={}
var source_ok:=false
var pasture:RefCounted
var mosaic:Node3D
var grass_renderer:IrishOpenGrassAdapter
var opening_fauna:IrishOpeningFaunaHabitat

static func allowed(land:Node3D)->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty() and land.biome==0 and land.regional_profile is IrishRegionalTerrain and not land.regional_profile is IrishMappedTerrain

func configure(owner:Node3D,land:Node3D,low_budget:bool)->bool:
	landscape=owner;world=land;profile=world.regional_profile;low=low_budget
	if not allowed(world):return false
	richer_fauna=ExperimentalFeatures.runtime_requested(&"irish_meadow_living_fauna_review") and ExperimentalFeatures.unavailable_reason(&"irish_meadow_living_fauna_review").is_empty()
	habitat.seed=783619;habitat.frequency=.055;habitat.fractal_octaves=3
	# Local source-only meshes and textures, prepared from already verified
	# CC0 Poly Haven imports. No external runtime asset or copied image.
	var proposed:=preload("res://scripts/irish_lush_pasture.gd").new()
	if proposed.configure(self,world,low):
		pasture=proposed
	else:
		# Invalid/unavailable or explicit saved OFF never replaces the existing
		# stock habitat. Clear any partial asset catalog before fallback.
		models.clear();materials.clear();roles=[[],[],[],[]]
		if not _catalog(ROOT+"grass_medium_01.glb","grass_medium_01",TURF_VARIANTS,0):return false
		if not _catalog("res://assets/models/upland_ground/grass_medium_02-near.glb","grass_medium_02",["c"],1):return false
		if not _catalog(ROOT+"dandelion_01.glb","dandelion_01",["c"],2):return false
		if not _catalog(ROOT+"shrub_03.glb","shrub_03",["c"],3):return false
	wing_meshes=[IrishMeadowButterfly.build_wing(0),IrishMeadowButterfly.build_wing(1)]
	butterfly_body=IrishMeadowButterfly.build_body()
	_build_clearance()
	if ExperimentalFeatures.runtime_requested(&"irish_opengrass_renderer") and ExperimentalFeatures.unavailable_reason(&"irish_opengrass_renderer").is_empty():
		var renderer:=IrishOpenGrassAdapter.new();renderer.name="IrishOpenGrass";add_child(renderer)
		if renderer.configure(world,self):grass_renderer=renderer
		else:remove_child(renderer);renderer.free()
	if ExperimentalFeatures.runtime_requested(&"irish_habitat_mosaic"):
		var candidate:=preload("res://scripts/irish_habitat_mosaic.gd").new()
		add_child(candidate)
		if candidate.configure(world,self,low):mosaic=candidate
		else:remove_child(candidate);candidate.free()
	source_ok=true
	_sync(Vector2(-12.0,0.0),true)
	if ExperimentalFeatures.runtime_requested(&"irish_opening_fauna_habitat_review"):
		var windows:=IrishOpeningFaunaHabitat.new();windows.name="IrishOpeningFaunaHabitat";add_child(windows)
		if windows.configure(self,world):opening_fauna=windows
		else:remove_child(windows);windows.free()
	return true

func _catalog(path:String,id:String,wanted:Array,role:int)->bool:
	if not ResourceLoader.exists(path) or not ResourceLoader.exists(ROOT+id+"_color.png"):return false
	if not low and (not ResourceLoader.exists(ROOT+id+"_normal.jpg") or not ResourceLoader.exists(ROOT+id+"_orm.jpg")):return false
	var scene:=load(path) as PackedScene
	if scene==null:return false
	var source:=scene.instantiate()
	var variants:=source.find_children("*","MeshInstance3D",true,false)
	variants.sort_custom(func(a,b):return str(a.name)<str(b.name))
	for n in variants:
		var mi:=n as MeshInstance3D
		if mi==null or mi.mesh==null or str(mi.name) not in wanted:continue
		var m:=WebProfile.reduced_mesh(mi.mesh,360 if role>=2 else 130,false) if low else mi.mesh
		var pose:=Transform3D.IDENTITY
		var cur:Node=mi
		while is_instance_valid(cur) and cur!=source:
			if cur is Node3D:pose=(cur as Node3D).transform*pose
			cur=cur.get_parent()
		var mesh:=_ground_mesh(m,pose)
		if mesh==null:continue
		var h:=mesh.get_aabb().size.y
		var material:=ShaderMaterial.new()
		material.shader=preload("res://shaders/irish_vegetation_web.gdshader") if low else preload("res://shaders/irish_vegetation.gdshader")
		var color_path:=("res://assets/models/upland_ground/"+id+"_padded_color.png") if role<=1 else ROOT+id+"_color.png"
		if not ResourceLoader.exists(color_path):source.free();return false
		material.set_shader_parameter("plant_color",load(color_path))
		if not low:
			material.set_shader_parameter("plant_normal",load(ROOT+id+"_normal.jpg"))
			material.set_shader_parameter("plant_orm",load(ROOT+id+"_orm.jpg"))
		material.set_shader_parameter("height_m",h)
		material.set_shader_parameter("wind_response",.46 if role==0 else .78)
		material.set_shader_parameter("lod_near",7.0 if low else 12.0)
		material.set_shader_parameter("lod_far",13.0 if low else 21.0)
		for i in mesh.get_surface_count():mesh.surface_set_material(i,material)
		materials.append(material)
		var tris:=floori(float(mesh.get_faces().size())/3.0)
		roles[role].append(models.size())
		models.append({"mesh":mesh,"role":role,"triangles":int(tris),"height":h,"source":path,"variant":str(mi.name)})
	source.free()
	return roles[role].size()==wanted.size()

func _ground_mesh(source:Mesh,pose:Transform3D)->ArrayMesh:
	# Preserve source UV, actual shape and scale; sit its root at y=0.
	var result:=ArrayMesh.new()
	var bounds:AABB=pose*source.get_aabb()
	var base:=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	var normal_basis:=pose.basis.inverse().transposed()
	for i in source.get_surface_count():
		var a:=source.surface_get_arrays(i)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
		var tangents:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
		for j in v.size():
			v[j]=pose*v[j]-base
			if j<n.size():n[j]=(normal_basis*n[j]).normalized()
			if j*4+3<tangents.size():
				var t:Vector3=(pose.basis*Vector3(tangents[j*4],tangents[j*4+1],tangents[j*4+2])).normalized()
				tangents[j*4]=t.x;tangents[j*4+1]=t.y;tangents[j*4+2]=t.z
		a[Mesh.ARRAY_VERTEX]=v
		if not n.is_empty():a[Mesh.ARRAY_NORMAL]=n
		if not tangents.is_empty():a[Mesh.ARRAY_TANGENT]=tangents
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return result

func _key(p:Vector2,size:float)->Vector2i:return Vector2i(floori(p.x/size),floori(p.y/size))
func _mid(key:Vector2i)->Vector2:return (Vector2(key)+Vector2.ONE*.5)*CELL
func _build_clearance()->void:
	# Respect already planned actual objects/rigs. Micro plants remain
	# noncolliding even if a loose gameplay prop later traverses foliage.
	for record:Vector3 in landscape.occupancy:
		var p:=Vector2(record.x,record.y)
		var radius:=maxf(.1,record.z)+.09
		var lo:=_key(p-Vector2.ONE*radius,CELL)
		var hi:=_key(p+Vector2.ONE*radius,CELL)
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var key:=Vector2i(x,z)
				if not clearance.has(key):clearance[key]=[]
				clearance[key].append(Vector3(p.x,p.y,radius))

func _safe(p:Vector2)->bool:
	if not Rect2(profile.minimum+Vector2.ONE,profile.dimensions()-Vector2.ONE*2.0).has_point(p):return false
	if world.in_lake(p.x,p.y) or world.surface_kind(p.x,p.y)!="GRASS" or world.normal_at(p.x,p.y).y<.83:return false
	for v:Vector3 in clearance.get(_key(p,CELL),[]):
		if p.distance_squared_to(Vector2(v.x,v.y))<v.z*v.z:return false
	return is_finite(world.height(p.x,p.y))

func _bank(p:Vector2)->bool:
	# Same physical water query as player, no fake painted shoreline:
	# wet only if a real water body sits at 1.75–3.5 m from dry roots.
	if world.in_lake(p.x,p.y):return false
	for angle in 8:
		var d:=Vector2.from_angle(float(angle)*TAU/8.0)
		for radius in [1.75,3.5]:
			var q:Vector2=p+d*float(radius)
			if world.in_lake(q.x,q.y):return true
	return false

func _cell_plan(key:Vector2i)->Dictionary:
	if is_instance_valid(pasture):return _replacement_plan(pasture.plan(key))
	var rng:=RandomNumberGenerator.new()
	rng.seed=341528+key.x*73856093+key.y*19349663
	var origin:=Vector2(key)*CELL
	var mid:=_mid(key)
	var bank:=_bank(mid)
	var wet_neighbors:=bank
	# A wider tile-edge sample resolves a narrow river crossing even if
	# the tile centre is not on its shore.
	for corner in [Vector2(1,1),Vector2(7,1),Vector2(1,7),Vector2(7,7)]:
		wet_neighbors=wet_neighbors or _bank(origin+corner)
	var data:Array[Dictionary]=[]
	var floral:Array[Vector2]=[]
	var total_tri:=0
	var grid:=15 if low else 29
	var patch_center:=origin+Vector2(rng.randf_range(1.7,6.3),rng.randf_range(1.7,6.3))
	# High density low blade geometry, never oversized shrub islands.
	# Patch density varies continuously in fixed world space. Real source
	# short blades form the foreground carpet; surrounding base art is intact.
	for i in grid:
		for j in grid:
			var p:=origin+Vector2(i+rng.randf(),j+rng.randf())*CELL/float(grid)
			var chance:=rng.randf()
			var selector:=rng.randf()
			var size:=rng.randf()
			var yaw:=rng.randf()*TAU
			var lush:=.5+.5*habitat.get_noise_2d(p.x,p.y)
			var density:=clampf(.62+.40*lush,.60,.92)
			if chance>density or not _safe(p):continue
			var role:=1 if selector<.028+.055*lush else 0
			var ids:Array=roles[role];var id:int=ids[floori(selector*871.0)%ids.size()]
			var scale:=lerpf(.82,1.28,size)
			if role==0:scale=lerpf(.96,1.46,size)
			# Avoid repeating bunches: vary width slightly while keeping
			# source leaf height in the real 4–16 cm range.
			var basis:=Basis(Vector3.UP,yaw).scaled(Vector3(scale*1.14,scale*.86,scale*1.14) if role==0 else Vector3.ONE*scale)
			var tr:=Transform3D(basis,Vector3(p.x,world.surface_fx_height(p.x,p.y)-.004,p.y))
			data.append({"id":id,"pose":tr,"p":p,"bank":false})
			total_tri+=int(models[id].triangles)
	# Botanical communities are irregular compact groups, not lane-side
	# confetti. Dandelion/leafy herbs on short grass; more tall green
	# tufts and herbs beside real wet edges.
	if habitat.get_noise_2d(mid.x,mid.y)>-.20 or wet_neighbors:
		for i in (2 if low else 4):
			var p:=patch_center+Vector2(rng.randf_range(-1.5,1.5),rng.randf_range(-1.5,1.5))
			if not _safe(p):continue
			var on_bank:=wet_neighbors and _bank(p)
			var role:=3 if on_bank or (i==0 and rng.randf()<.38) else 2
			var id:int=roles[role][0]
			var scale:=rng.randf_range(.8,1.14)
			var t:=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),Vector3(p.x,world.surface_fx_height(p.x,p.y)-.005,p.y))
			data.append({"id":id,"pose":t,"p":p,"bank":on_bank})
			total_tri+=int(models[id].triangles)
			if role==2:floral.append(p)
	return _replacement_plan({"records":data,"triangles":total_tri,"flowers":floral})

func _replacement_plan(plan:Dictionary)->Dictionary:
	if not is_instance_valid(grass_renderer):return plan
	var rows:Array=[];var tris:=0
	for row in plan.records:
		if int(models[row.id].role)==0 and grass_renderer.covers(row.p):continue
		rows.append(row);tris+=int(models[row.id].triangles)
	return {"records":rows,"triangles":tris,"flowers":plan.flowers}

func _max_instances()->int:return 3400 if low else 14500
func _max_triangles()->int:return 510000 if low else 1480000
func _max_insects()->int:return (12 if low else 24) if richer_fauna else (7 if low else 16)

func _create(key:Vector2i,center:Vector2)->void:
	var plan:=_cell_plan(key)
	var rows:Array=plan.records
	if rows.is_empty():dry_cells[key]=true;return
	if live_count+rows.size()>_max_instances() or live_triangles+int(plan.triangles)>_max_triangles():
		blocked[key]=true;return
	var groups:Dictionary={}
	var bank_count:=0
	for d in rows:
		var id:int=d.id
		if not groups.has(id):groups[id]=[]
		groups[id].append(d.pose)
		if d.bank:bank_count+=1
	var container:=Node3D.new();container.name="MeadowHabitat_%d_%d"%[key.x,key.y];add_child(container)
	var root_origin:=Vector3(key.x*CELL,0,key.y*CELL)
	container.position=root_origin
	for id:int in groups:
		var transforms:Array=groups[id]
		var mesh:Mesh=models[id].mesh
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
		mm.instance_count=transforms.size()
		var bounds:=AABB()
		for i in transforms.size():
			var tr:Transform3D=transforms[i];tr.origin-=root_origin
			mm.set_instance_transform(i,tr)
			var bound:=tr*mesh.get_aabb();bounds=bound if i==0 else bounds.merge(bound)
		mm.custom_aabb=bounds.grow(.20)
		var node:=MultiMeshInstance3D.new();node.multimesh=mm
		node.name=KINDS[int(models[id].role)]+"_"+str(id)
		node.visibility_range_end=25.0 if low else 35.0
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(node)
	var insects:Array[IrishMeadowButterfly]=[]
	var flowers:Array=plan.flowers
	# One or two small natural flyers only at a qualifying flower patch;
	# keep near insects within the actual measured visual budget.
	if richer_fauna and not flowers.is_empty() and _mid(key).distance_to(center)<(15.0 if low else 20.0):
		var candidates:Array[Vector2]=[];candidates.assign(flowers)
		# Flora records are actual existing imported flower roots, not arbitrary
		# camera companions. Retain two/three distinct source pollinator sites.
		var chosen:Array[Vector2]=[];var first:=absi(key.x+key.y)%candidates.size()
		for i in candidates.size():
			if chosen.size()>=(2 if low else 3) or live_butterflies>=_max_insects():break
			var index:=(first+i)%candidates.size();var p:Vector2=candidates[index]
			if world.in_lake(p.x,p.y):continue
			var separated:=true
			for other in chosen:
				if other.distance_to(p)<.88:separated=false
			if not separated:continue
			var morph:=absi(key.x*19+key.y*31+index*7)%2
			var b:=IrishMeadowButterfly.new();b.name="Pollinator_%d_%d_%d"%[key.x,key.y,index];add_child(b)
			b.configure(world,p,float(key.x*17+key.y*61+index*13)*.79,morph,wing_meshes[morph],butterfly_body)
			b.step(clock);insects.append(b);chosen.append(p);live_butterflies+=1
	elif not richer_fauna and not flowers.is_empty() and live_butterflies<_max_insects() and _mid(key).distance_to(center)<(12.0 if low else 19.0):
		var morph:=absi(key.x*19+key.y*31)%2
		var b:=IrishMeadowButterfly.new();add_child(b)
		var p:Vector2=flowers[absi(key.x+key.y)%flowers.size()]
		b.configure(world,p,float(key.x*17+key.y*61)*.79,morph,wing_meshes[morph],butterfly_body)
		b.step(clock);insects.append(b);live_butterflies+=1
	live[key]={"node":container,"insects":insects,"count":rows.size(),"tris":int(plan.triangles),"bank":bank_count,"records":rows}
	live_count+=rows.size();live_triangles+=int(plan.triangles);roots_built+=rows.size();water_edge_roots+=bank_count

func _drop(key:Vector2i)->void:
	var d:Dictionary=live[key]
	for b in d.insects:
		remove_child(b);b.queue_free()
	live_butterflies-=d.insects.size()
	remove_child(d.node);d.node.queue_free()
	live_count-=int(d.count);live_triangles-=int(d.tris);live.erase(key)

func _sync(center:Vector2,force:bool)->void:
	camera_center=center
	if not blocked_center.is_finite() or blocked_center.distance_to(center)>4.0:
		blocked_center=center;blocked.clear()
	var cell:=_key(center,CELL)
	var range_m:=((19.0 if low else 22.0) if is_instance_valid(pasture) else (15.0 if low else 23.0))
	# Existing shader has reached zero size before this eviction guard
	# including full cell diagonal. No visible tile replacement/popping.
	for k:Vector2i in live.keys():
		if _mid(k).distance_to(center)>((20.0 if low else 23.5) if is_instance_valid(pasture) else (22.0 if low else 31.0)):_drop(k)
	for k:Vector2i in dry_cells.keys():
		if _mid(k).distance_to(center)>48.0:dry_cells.erase(k)
	var wanted:Array[Vector2i]=[]
	var radius:=ceili((range_m+CELL)/CELL)
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			var k:=cell+Vector2i(x,z)
			if _mid(k).distance_to(center)<=range_m and not live.has(k) and not dry_cells.has(k) and not blocked.has(k):wanted.append(k)
	wanted.sort_custom(func(a,b):return _mid(a).distance_squared_to(center)<_mid(b).distance_squared_to(center))
	var budget:=wanted.size() if force else (2 if low else 3)
	for i in mini(budget,wanted.size()):_create(wanted[i],center)
	if is_instance_valid(pasture):pasture.refresh_tiers(center)
	peak_count=maxi(peak_count,live_count);peak_triangles=maxi(peak_triangles,live_triangles)
	peak_butterflies=maxi(peak_butterflies,live_butterflies)
	_sync_scenic_birds(center)
	if is_instance_valid(mosaic):mosaic.sync(center,force)
	if force and is_instance_valid(grass_renderer):grass_renderer.prime()

func _flock_candidate(key:Vector2i)->Dictionary:
	if scenic_flock_candidates.has(key):return scenic_flock_candidates[key]
	var rng:=RandomNumberGenerator.new();rng.seed=57243+key.x*73856093+key.y*19349663
	var center:=(Vector2(key)+Vector2(.5,.5))*128.0
	for attempt in 8:
		var p:=center+Vector2(rng.randf_range(-32.0,32.0),rng.randf_range(-32.0,32.0))
		if not Rect2(profile.minimum+Vector2.ONE*36.0,profile.maximum-profile.minimum-Vector2.ONE*72.0).has_point(p) or world.in_lake(p.x,p.y):continue
		var clear:=true
		for physical:LivingBird in world.birds:
			if p.distance_to(Vector2(physical.anchor.x,physical.anchor.z))<36.0:clear=false;break
		if not clear:continue
		var row:={"p":p,"phase":rng.randf()*TAU,"count":rng.randi_range(3,4),"height":rng.randf_range(7.5,10.5),"orbit":Vector2(rng.randf_range(23.0,29.0),rng.randf_range(15.0,20.0))}
		scenic_flock_candidates[key]=row;return row
	scenic_flock_candidates[key]={};return {}

func _sync_world_flocks(center:Vector2)->void:
	# Nearby fixed-world clusters; individual paths always derive from the
	# same absolute anchor and world clock. No collision/score actor or
	# duplicated physical bird. A distant flock can be reloaded identically.
	var cell:=_key(center,128.0)
	for key:Vector2i in scenic_flocks.keys():
		var row:Dictionary=scenic_flock_candidates[key]
		if center.distance_to(row.p)<=177.0:continue
		for bird:LivingBird in scenic_flocks[key]:birds.erase(bird);remove_child(bird);bird.queue_free()
		scenic_flocks.erase(key)
	var candidates:Array[Dictionary]=[]
	for x in range(-1,2):
		for z in range(-1,2):
			var key:=cell+Vector2i(x,z)
			if scenic_flocks.has(key):continue
			var row:=_flock_candidate(key)
			if row.is_empty():continue
			var distance:=center.distance_to(row.p)
			if distance>=30.0 and distance<=145.0:candidates.append({"key":key,"row":row,"distance":distance})
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	for candidate in candidates:
		if scenic_flocks.size()>=(1 if low else 2):break
		var row:Dictionary=candidate.row;var key:Vector2i=candidate.key;var members:Array[LivingBird]=[]
		for i in int(row.count):
			var p:Vector2=row.p+Vector2.from_angle(float(i)*2.399963)*(1.3+float(i)*.45)
			var bird:=LivingBird.new();add_child(bird)
			bird.configure("ScenicCorvid_%d_%d_%d"%[key.x,key.y,i],Vector3(p.x,world.height(p.x,p.y),p.y),float(row.phase)+float(i)*.105,Vector2(row.orbit)+Vector2(float(i)*.95,float(i)*.64),float(row.height)+float(i)*.37,0,world)
			bird.position=bird._flight(clock);bird.previous_position=bird._flight(maxf(0.0,clock-.01));bird._animate(clock,0.0)
			members.append(bird);birds.append(bird)
		scenic_flocks[key]=members

func _sync_scenic_birds(center:Vector2)->void:
	if richer_fauna:_sync_world_flocks(center);return
	# Extra high corvids are explicitly scenic; the original swept physical
	# gameplay birds in world.birds and wildlife array are untouched.
	# Anchor flocks in world metre cells, far away from the rolling tire.
	var key:=_key(center,96.0)
	if key==flocks_key:return
	if not birds.is_empty() and center.distance_to(Vector2(birds[0].anchor.x,birds[0].anchor.z))<110.0:return
	for bird in birds:
		remove_child(bird);bird.queue_free()
	birds.clear();flocks_key=key
	var origin:Vector2=Vector2(key)*96.0+Vector2(112.0,38.0)
	for i in (2 if low else 4):
		var p:=origin+Vector2(float(i%2)*18.0,float(floori(float(i)/2.0))*(-44.0))
		p=p.clamp(profile.minimum+Vector2.ONE*15.0,profile.maximum-Vector2.ONE*15.0)
		var bird:=LivingBird.new();add_child(bird)
		bird.configure("ScenicCorvid_%d_%d_%d"%[key.x,key.y,i],Vector3(p.x,world.height(p.x,p.y),p.y),float(i)*1.76,Vector2(14.+float(i)*2.1,10.+float(i)),6.0+float(i)*1.4,0,world)
		bird.position=bird._flight(clock);bird.previous_position=bird.position
		birds.append(bird)

func step(dt:float,tire:Vector3,motion:float)->void:
	if not source_ok:return
	clock+=dt;sync_clock+=dt
	if is_instance_valid(opening_fauna):opening_fauna.step(clock,dt)
	if is_instance_valid(grass_renderer):grass_renderer.step(dt,tire,motion)
	if is_instance_valid(pasture):pasture.step(dt,tire,motion)
	if is_instance_valid(mosaic):mosaic.step(dt,tire,motion)
	var camera:=get_viewport().get_camera_3d()
	var center:=Vector2(camera.global_position.x,camera.global_position.z) if is_instance_valid(camera) else Vector2(tire.x,tire.z)
	if sync_clock>=.20 or camera_center.distance_to(center)>CELL:
		sync_clock=0.0;_sync(center,false)
	for mat in materials:
		mat.set_shader_parameter("wind_clock",clock)
		mat.set_shader_parameter("tire_position",tire)
		mat.set_shader_parameter("tire_motion",motion)
	for d in live.values():
		for b:IrishMeadowButterfly in d.insects:b.step(clock)
	bird_anim_clock+=dt
	if bird_anim_clock>=1.0/(15.0 if low else 24.0):
		for bird in birds:bird.step(clock,bird_anim_clock)
		bird_anim_clock=0.0

func snapshot()->Dictionary:
	var kinds:Dictionary={}
	var wet:=0
	for d in live.values():
		for row in d.records:
			var k:String=KINDS[int(models[row.id].role)]
			kinds[k]=int(kinds.get(k,0))+1
			if row.bank:wet+=1
	return {"source_ok":source_ok,"open_grass":grass_renderer.snapshot() if is_instance_valid(grass_renderer) else {},"lush_pasture":is_instance_valid(pasture),"solver_tread":pasture.solver_tread_snapshot() if is_instance_valid(pasture) else {},"pasture_detail":pasture.detail_snapshot() if is_instance_valid(pasture) else {},"mosaic":mosaic.snapshot() if is_instance_valid(mosaic) else {},"live_cells":live.size(),"plants":live_count,"triangles":live_triangles,"kinds":kinds,"shore_plants":wet,"peak_plants":peak_count,"peak_triangles":peak_triangles,"roots_built":roots_built,"butterflies":live_butterflies,"wing_span_m":[.054,.04698],"peak_butterflies":peak_butterflies,"scenic_birds":birds.size(),"living_fauna_review":richer_fauna,"opening_fauna":opening_fauna.snapshot() if is_instance_valid(opening_fauna) else {},"scenic_fixed_flock_count":scenic_flocks.size(),"physical_birds":world.birds.size(),"world_wildlife":world.wildlife.size(),"physics_or_score_writes":0}

