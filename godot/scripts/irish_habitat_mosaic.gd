class_name IrishHabitatMosaic
extends Node3D
## Whole-route Irish botanical mosaic. Streamed flexible vegetation only.
## Existing substantial physical tree trunks/rocks remain authoritative;
## no extra solid crowns or colliders introduced by the visual experiment.
const ID:=&"irish_habitat_mosaic"
const CELL:=96.0
const BUILDER:=preload("res://scripts/irish_lush_pasture.gd")
const FIELD:=preload("res://scripts/irish_habitat_mosaic_field.gd")
var world:Node3D
var meadow:Node3D
var low:=false
var models:Array[Dictionary]=[]
var roles:Array[Array]=[[],[],[],[]]
var field:=FIELD.new()
var builder:=BUILDER.new()
var live:Dictionary={}
var empty:Dictionary={}
var camera_center:=Vector2.INF
var live_count:=0
var live_triangles:=0
var hedge_detail_active:=false
var hedge_detail_model:Dictionary={}
var live_hedge_detail_roots:=0
var live_hedge_detail_triangles:=0
var live_hedge_detail_extra_triangles:=0
var peak_actual_render_triangles:=0
var live_bridge_count:=0
var live_bridge_budget_triangles:=0
var live_bridge_render_triangles:=0
var live_dense_wet_count:=0
var live_dense_wet_triangles:=0
var peak_count:=0
var peak_triangles:=0
var source_ok:=false
var bank_roots:=0
var peak_banks:=0
var broad:Node3D
var riparian:IrishActualRiparianMargin

func configure(land:Node3D,owner:Node3D,small_budget:bool)->bool:
	world=land;meadow=owner;low=small_budget
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	if not field.configure(world):return false
	builder.owner=self;builder.world=world;builder.low=low
	# Mature Rowan is deliberately not placed by this visual-only feature.
	# Tiny flexible hazel coppice, actual sedge/reed and meadow grass are safe
	# to bend visually; real solid tree collision remains original landscape.
	if not builder._catalog("hazel-shrub",2,0):return false
	if not builder._catalog("sedge-tuft",2,1):return false
	if not builder._catalog("common-reed",2,2):return false
	if not builder._catalog("meadow-grass-patch",2,3):return false
	# Exact existing licensed Tevy LOD1 source, including its original leaf
	# geometry, UV and higher-resolution alpha/normal atlas. The original LOD2
	# model ID and role remain sole placement/clearance authority.
	if ExperimentalFeatures.runtime_requested(&"irish_mapped_hedge_source_detail_review") and ExperimentalFeatures.unavailable_reason(&"irish_mapped_hedge_source_detail_review").is_empty():
		if builder._catalog("hazel-shrub",1,0):
			hedge_detail_model=models.pop_back();roles[0].pop_back();hedge_detail_active=true
	for mat in builder.material_rows:
		mat.set_shader_parameter("lod_near",130.0 if low else 190.0)
		mat.set_shader_parameter("lod_far",190.0 if low else 250.0)
		mat.set_shader_parameter("bend_response",.72)
	source_ok=true
	if ExperimentalFeatures.runtime_requested(&"irish_broad_field_habitat") and ExperimentalFeatures.unavailable_reason(&"irish_broad_field_habitat").is_empty():
		# Detailed real reed source is an additional role variant. Base OFF
		# still selects original provider LOD2 and its exact original layout.
		if builder._catalog("common-reed",1,2):
			var candidate:=preload("res://scripts/irish_broad_field_habitat.gd").new()
			add_child(candidate)
			if candidate.configure(self,world,meadow,low):
				broad=candidate
				if is_instance_valid(candidate.mapped_field):
					var margin:=IrishActualRiparianMargin.new()
					if margin.configure(world,self):riparian=margin
				candidate.build_all()
			else:remove_child(candidate);candidate.free()
	return true

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))
func _mid(key:Vector2i)->Vector2:return (Vector2(key)+Vector2.ONE*.5)*CELL
func _contains(key:Vector2i,p:Vector2)->bool:return _key(p)==key

func _safe(p:Vector2,radius:float,wet_bank:bool,allow_dirt:bool=false)->bool:
	if not field._dry(p) or (field._protected(p) and not wet_bank) or (wet_bank and p.x<35.0):return false
	if world.normal_at(p.x,p.y).y<(.74 if wet_bank else .83):return false
	if not wet_bank and world.surface_kind(p.x,p.y)!="GRASS":
		if not allow_dirt or world.surface_kind(p.x,p.y)!="DIRT" or world.earth_exposure(p.x,p.y)>.78:return false
	if wet_bank and world.lake_distance(p.x,p.y)>1.65:return false
	for sign_v in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
		var q:Vector2=p+sign_v*radius*.55
		if world.in_lake(q.x,q.y):return false
	# Honor existing regional props, original physical fauna and substantial
	# real trees. No extra physics occupancy is inserted in the world.
	var key:Vector2i=meadow._key(p,8.0)
	for i in range(-1,2):
		for j in range(-1,2):
			for v:Vector3 in meadow.clearance.get(key+Vector2i(i,j),[]):
				var clearance_radius:=v.z+radius
				if p.distance_squared_to(Vector2(v.x,v.y))<clearance_radius*clearance_radius:return false
	return is_finite(world.height(p.x,p.y))

func _dense()->bool:return is_instance_valid(broad) and broad.dense_corridors
func _patchwork()->bool:return is_instance_valid(broad) and is_instance_valid(broad.field_patchwork)

func _append(rows:Array[Dictionary],p:Vector2,role:int,scale:float,yaw:float,wet:bool,allow_dirt:bool=false)->void:
	var id:int=roles[role][-1] if is_instance_valid(broad) and role==2 else roles[role][0]
	if _dense() and role==0:scale=minf(scale,1.38/maxf(float(models[id].height),.01))
	if _patchwork() and role==2:scale=minf(scale,1.42/maxf(float(models[id].height),.01))
	var footprint:Vector2=models[id].footprint_m
	var radius:=maxf(footprint.x,footprint.y)*scale*.5
	if not _safe(p,radius,wet,allow_dirt):return
	# Keep natural patches rather than a repeating continuous artificial wall.
	for row in rows:
		var previous:Vector2=row.p
		if previous.distance_to(p)<maxf(.42,minf(radius,float(row.radius))*.82):return
	var pose:Transform3D=builder._patch_pose(p,yaw,Vector3.ONE*scale)
	rows.append({"id":id,"p":p,"pose":pose,"radius":radius,"bank":wet})

func _bank_rows(key:Vector2i,rows:Array[Dictionary],rng:RandomNumberGenerator)->void:
	if not world.has_method("has_irish_meadow_water") or not world.has_irish_meadow_water():return
	# Uses the active runtime pond sites and river API, never stale fixed
	# authoring coordinates. Root validation uses actual in_lake/terrain.
	var profile:IrishRegionalTerrain=world.regional_profile
	var sites:Array=profile.meadow_pond_sites
	for site in sites:
		var center:Vector2=site.center;var radii:Vector2=site.radii
		if center.distance_to(_mid(key))>CELL*.8+maxf(radii.x,radii.y)*1.6:continue
		var circumference:=TAU*maxf(radii.x,radii.y)
		var count:=clampi(floori(circumference/(.85 if _dense() else (1.35 if is_instance_valid(broad) else 2.5))),12,112 if _dense() else (80 if is_instance_valid(broad) else 48))
		for j in count:
			var a:=float(j)*TAU/float(count)
			var direction:=Vector2.from_angle(a)*radii
			if is_instance_valid(broad):
				var group:=sin(a*3.0+center.x*.041)+.42*sin(a*5.0+center.y*.08)
				if group<(-.72 if _dense() else -.35) or (group<.25 and rng.randf()<(.20 if _dense() else .64)):continue
			var p:=center+direction*(rng.randf_range(1.04,1.28) if _dense() else rng.randf_range(1.05,1.35))
			if not _contains(key,p):continue
			var role:=2 if rng.randf()<(.14 if _patchwork() else (.26 if _dense() else (.46 if is_instance_valid(broad) else .38))) else 1
			var scale:=rng.randf_range(.48,.78) if role==2 and is_instance_valid(broad) else (rng.randf_range(.42,.68) if role==2 else rng.randf_range(.72,1.12))
			if _patchwork() and role==1:scale=rng.randf_range(.88,1.35)
			_append(rows,p,role,scale,rng.randf()*TAU,true)
	var origin:=Vector2(key)*CELL
	var begin:=maxf(origin.x,IrishRegionalTerrain.MEADOWS.RIVER_START)
	var end:=minf(origin.x+CELL,IrishRegionalTerrain.MEADOWS.RIVER_END)
	if end<=begin:return
	var x:=begin+2.0
	while x<end:
		var lower:bool=profile.lower_brook_active and x>500.
		var middle:float=IrishRegionalTerrain.MEADOWS.river_center(x,lower)
		var water_width:float=IrishRegionalTerrain.MEADOWS.river_water_width(x)
		for side in [-1.0,1.0]:
			var width:float=IrishRegionalTerrain.MEADOWS.river_water_width(x,float(side),profile.natural_banks_active,profile.pool_riffle_active,true) if lower else water_width
			if lower and width<.25:continue
			var p:=Vector2(x,middle+float(side)*width*rng.randf_range(1.08,1.42))
			if not _contains(key,p) or rng.randf()<(.12 if _dense() else .28):continue
			if is_instance_valid(broad):
				var group:=sin(x*.067+float(side)*1.7)+.42*sin(x*.13+float(side))
				if group<(-.75 if _dense() else -.35) or (group<.18 and rng.randf()<(.17 if _dense() else .62)):continue
			var role:=2 if rng.randf()<(.14 if _patchwork() else (.26 if _dense() else (.44 if is_instance_valid(broad) else .27))) else 1
			var scale:=rng.randf_range(.46,.72) if role==2 and is_instance_valid(broad) else (rng.randf_range(.40,.64) if role==2 else rng.randf_range(.66,1.1))
			if _patchwork() and role==1:scale=rng.randf_range(.88,1.35)
			_append(rows,p,role,scale,rng.randf()*TAU,true)
		x+=rng.randf_range(.75,1.35) if _dense() else (rng.randf_range(1.8,3.8) if is_instance_valid(broad) else rng.randf_range(3.0,6.0))

func _cell_plan(key:Vector2i)->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=123973+key.x*73856093+key.y*19349663
	var ribbon:Dictionary={} if _patchwork() else field.ribbon(key)
	if not ribbon.is_empty():
		var points:PackedVector2Array=ribbon.points
		var global_t:=0.0
		for i in points.size()-1:
			var start:Vector2=points[i];var delta:=points[i+1]-start
			var span:=delta.length()
			var count:=maxi(1,floori(span/(.95 if _dense() else 1.6)))
			var lateral:=Vector2(-delta.y,delta.x).normalized()
			for j in count:
				var u:float=(float(j)+.5)/float(count)
				global_t=(float(i)+u)/float(points.size()-1)
				if absf(global_t-float(ribbon.gap_start))<float(ribbon.gap_width)*.5 or rng.randf()<(.025 if _dense() else .11):continue
				var p:=start+delta*u+lateral*rng.randf_range(-.65,.65)*float(ribbon.width)*.45
				# True young coppice (sub-metre to about 1.15m flexible
				# shrub) not full-size rigid trees masquerading as scenery.
				var before:=rows.size()
				_append(rows,p,0,rng.randf_range(.34,.48) if _dense() else (rng.randf_range(.20,.38) if is_instance_valid(broad) else rng.randf_range(.13,.25)),rng.randf()*TAU,false,is_instance_valid(broad))
				if _dense() and rows.size()>before:rows[-1]["corridor"]=true
				if rng.randf()<.55:
					var q:=p+lateral*rng.randf_range(1.0,2.4)*(1.0 if rng.randf()<.5 else -1.0)
					_append(rows,q,3,rng.randf_range(.56,.94),rng.randf()*TAU,false,is_instance_valid(broad))
	_bank_rows(key,rows,rng)
	if is_instance_valid(broad):broad.extend(key,rows)
	if is_instance_valid(riparian):riparian.append(key,rows)
	return rows

func _create(key:Vector2i)->void:
	var rows:Array[Dictionary]=broad.plans[key] if is_instance_valid(broad) and broad.plans.has(key) else _cell_plan(key)
	if is_instance_valid(riparian) and riparian.dense_active:
		# Every additional source root is exactly the same from distant
		# allocation to detailed near LOD. No unallocated dense row can pop in.
		var chosen:Array[Dictionary]=[]
		for row in rows:
			if not bool(row.get("riparian_dense_companion",false)) or broad.dense_wet_selected(row.p):chosen.append(row)
		rows=chosen
	if rows.is_empty():empty[key]=true;return
	var tri:=0;var dense_count:=0;var dense_tri:=0;var bridge_count:=0;var bridge_tri:=0;var bridge_actual_tri:=0
	for d in rows:
		var source_tri:=int(models[d.id].triangles);tri+=source_tri
		if bool(d.get("riparian_dense_companion",false)):dense_count+=1;dense_tri+=source_tri
		if bool(d.get("mapped_hedge_bridge",false)):
			bridge_count+=1;bridge_tri+=source_tri;bridge_actual_tri+=int(hedge_detail_model.triangles) if hedge_detail_active else source_tri
	# The added bounded source is separate from original near budget; it
	# cannot prevent an otherwise accepted original near tile from swapping.
	if live_count-live_dense_wet_count-live_bridge_count+rows.size()-dense_count-bridge_count>(1250 if _dense() else (420 if low else 850)) or live_triangles-live_dense_wet_triangles-live_bridge_budget_triangles+tri-dense_tri-bridge_tri>(980000 if _dense() else (320000 if low else 680000)):return
	var root:=Node3D.new();root.name="HabitatMosaic_%d_%d"%[key.x,key.y];add_child(root)
	var place:=Vector3(key.x*CELL,0,key.y*CELL);root.position=place
	var groups:Dictionary={};var hedge_roots:=0;var hedge_triangles:=0;var hedge_extra:=0
	var wet:=0
	for row in rows:
		if not groups.has(row.id):groups[row.id]=[]
		groups[row.id].append(row.pose)
		if row.bank:wet+=1
	for id:int in groups:
		var poses:Array=groups[id]
		var mesh:Mesh=models[id].mesh
		if hedge_detail_active and int(models[id].role)==0:
			mesh=hedge_detail_model.mesh;hedge_roots+=poses.size();hedge_triangles+=poses.size()*int(hedge_detail_model.triangles);hedge_extra+=poses.size()*(int(hedge_detail_model.triangles)-int(models[id].triangles))
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
		mm.instance_count=poses.size()
		var bounds:=AABB()
		for i in poses.size():
			var tr:Transform3D=poses[i];tr.origin-=place
			mm.set_instance_transform(i,tr)
			var box:=tr*mesh.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds.grow(.5)
		var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.name="FlexibleSource_%d"%id
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	live[key]={"node":root,"count":rows.size(),"tris":tri,"bank":wet,"records":rows,"dense_wet_count":dense_count,"dense_wet_tri":dense_tri,"hedge_detail_roots":hedge_roots,"hedge_detail_triangles":hedge_triangles,"hedge_detail_extra":hedge_extra,"bridge_count":bridge_count,"bridge_budget_tri":bridge_tri,"bridge_actual_tri":bridge_actual_tri}
	if is_instance_valid(broad):broad.detailed(key,true)
	live_count+=rows.size();live_triangles+=tri;bank_roots+=wet
	live_dense_wet_count+=dense_count;live_dense_wet_triangles+=dense_tri
	live_hedge_detail_roots+=hedge_roots;live_hedge_detail_triangles+=hedge_triangles;live_hedge_detail_extra_triangles+=hedge_extra
	live_bridge_count+=bridge_count;live_bridge_budget_triangles+=bridge_tri;live_bridge_render_triangles+=bridge_actual_tri
	peak_count=maxi(peak_count,live_count);peak_triangles=maxi(peak_triangles,live_triangles);peak_actual_render_triangles=maxi(peak_actual_render_triangles,live_triangles+live_hedge_detail_extra_triangles);peak_banks=maxi(peak_banks,bank_roots)

func _drop(key:Vector2i)->void:
	var row:Dictionary=live[key]
	remove_child(row.node);row.node.queue_free()
	live_count-=int(row.count);live_triangles-=int(row.tris);bank_roots-=int(row.bank)
	live_dense_wet_count-=int(row.get("dense_wet_count",0));live_dense_wet_triangles-=int(row.get("dense_wet_tri",0))
	live_hedge_detail_roots-=int(row.get("hedge_detail_roots",0));live_hedge_detail_triangles-=int(row.get("hedge_detail_triangles",0));live_hedge_detail_extra_triangles-=int(row.get("hedge_detail_extra",0))
	live_bridge_count-=int(row.get("bridge_count",0));live_bridge_budget_triangles-=int(row.get("bridge_budget_tri",0));live_bridge_render_triangles-=int(row.get("bridge_actual_tri",0))
	live.erase(key)
	if is_instance_valid(broad):broad.detailed(key,false)

func sync(center:Vector2,force:bool)->void:
	if not source_ok:return
	if not force and camera_center.is_finite() and camera_center.distance_to(center)<14.0:return
	camera_center=center
	var cell:=_key(center)
	var range_m:=260.0 if low else 320.0
	# Cull only beyond shader zero plus tile diagonal. Native source
	# foliage remains world-rooted and stable well outside playing camera.
	for k:Vector2i in live.keys():
		if _mid(k).distance_to(center)>(278.0 if low else 338.0):_drop(k)
	for k:Vector2i in empty.keys():
		if _mid(k).distance_to(center)>460.0:empty.erase(k)
	var wanted:Array[Vector2i]=[]
	var radius:=ceili((range_m+CELL)/CELL)
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			var k:=cell+Vector2i(x,z)
			if _mid(k).distance_to(center)<=range_m and not live.has(k) and not empty.has(k):wanted.append(k)
	wanted.sort_custom(func(a,b):return _mid(a).distance_squared_to(center)<_mid(b).distance_squared_to(center))
	for i in mini(wanted.size(),wanted.size() if force else 2):_create(wanted[i])

func step(dt:float,tire:Vector3,motion:float)->void:
	if source_ok:builder.step(dt,tire,motion)

func snapshot()->Dictionary:
	var kinds:Dictionary={}
	for d in live.values():
		for row in d.records:
			var k:=str(models[row.id].source)
			kinds[k]=int(kinds.get(k,0))+1
	return {"source_ok":source_ok,"actual_riparian_margin":riparian.snapshot() if is_instance_valid(riparian) else {},"broad_field":broad.snapshot() if is_instance_valid(broad) else {},"hedge_detail_active":hedge_detail_active,"hedge_detail_source":hedge_detail_model.get("source",""),"actual_hedge_detail_near_roots":live_hedge_detail_roots,"actual_hedge_detail_near_triangles":live_hedge_detail_triangles,"actual_hedge_detail_near_extra_triangles":live_hedge_detail_extra_triangles,"actual_near_bridge_roots":live_bridge_count,"actual_near_bridge_render_triangles":live_bridge_render_triangles,"actual_near_bridge_budget_triangles":live_bridge_budget_triangles,"live_cells":live.size(),"actual_dense_wet_live_roots":live_dense_wet_count,"actual_dense_wet_live_triangles":live_dense_wet_triangles,"plants":live_count,"triangles":live_triangles+live_hedge_detail_extra_triangles,"allocation_near_triangles":live_triangles,"bank_roots":bank_roots,"peak_banks":peak_banks,"peak_plants":peak_count,"peak_triangles":peak_actual_render_triangles,"peak_allocation_near_triangles":peak_triangles,"kinds":kinds,"physics_or_score_writes":0,"new_solid_trees":0}


