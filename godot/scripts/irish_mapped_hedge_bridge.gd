class_name IrishMappedHedgeBridge
extends RefCounted
## Optional thin low connecting foliage between actual adjacent retained
## mapped class5 source roots, never a new solid object or formal hedge wall.
const ID:=&"irish_mapped_hedge_bridge_review"
const CELL:=96.0
const CAP:=900
const ACTUAL_FAR_TRI_CAP:=600000
var world:Node3D
var mosaic:Node3D
var mapped:IrishMappedFieldPattern
var source_ok:=false
var candidate_pairs:=0
var eligible_pairs:=0
var selected_pairs:=0
var selected_actual_far_triangles:=0
var selected_budget_triangles:=0
var selected_by_tile:Dictionary={}
func configure(land:Node3D,owner:Node3D,source:IrishMappedFieldPattern)->bool:
	world=land;mosaic=owner;mapped=source
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty() or not is_instance_valid(mapped) or not mapped.source_ok:return false
	source_ok=true;return true
func _spatial(p:Vector2)->Vector2i:return Vector2i(floori(p.x/3.0),floori(p.y/3.0))
func _occupancy_add(occupancy:Dictionary,row:Dictionary)->void:
	var p:Vector2=row.p;var key:=_spatial(p)
	if not occupancy.has(key):occupancy[key]=[]
	occupancy[key].append(row)
func _clear_plant_roots(p:Vector2,occupancy:Dictionary)->bool:
	var key:=_spatial(p)
	for i in range(-1,2):
		for j in range(-1,2):
			for row in occupancy.get(key+Vector2i(i,j),[]):
				if p.distance_squared_to(row.p)<.42*.42:return false
	return true
func _source_footprint(p:Vector2,direction:Vector2,length:float,width:float)->bool:
	var lateral:=Vector2(-direction.y,direction.x)
	for x:float in [-.42,0.0,.42]:
		for z:float in [-.36,0.0,.36]:
			var q:=p+direction*length*x+lateral*width*z
			if mapped.class_at(q)!=5 or not mapped._dry(q):return false
	return true
func append_selected(selections:Dictionary,plans:Dictionary,allocation_model_tris:Array[int],actual_model_tris:Array[int])->void:
	if not source_ok:return
	var source_roots:Dictionary={};var occupancy:Dictionary={};var by_tile:Dictionary={}
	# Use only actual retained core/support rows, not authored-but-unselected
	# data and never a route trajectory. All original near plans matter for
	# occupancy so a low bridge cannot suddenly duplicate a nearby source.
	for rows in plans.values():
		for row in rows:_occupancy_add(occupancy,row)
	for rows in selections.values():
		for row in rows:
			if row.has("mapped_hedge_cell"):source_roots[row.mapped_hedge_cell]=row
			elif row.has("mapped_hedge_support_cell"):source_roots[row.mapped_hedge_support_cell]=row
	var id:int=mosaic.roles[0][0];var model:Dictionary=mosaic.models[id];var footprint:Vector2=model.footprint_m;var source_height:float=model.height
	for cell:Vector2i in source_roots:
		for offset in [Vector2i(1,0),Vector2i(0,1)]:
			var other:Vector2i=cell+offset
			if not source_roots.has(other):continue
			var a:Dictionary=source_roots[cell];var b:Dictionary=source_roots[other];var p0:Vector2=a.p;var p1:Vector2=b.p;var d:=p1-p0
			if absf(d.length()-2.0)>.02:continue
			candidate_pairs+=1
			var direction:=d.normalized();var normal2:=Vector2(-direction.y,direction.x)
			var rng:=RandomNumberGenerator.new();rng.seed=735927+cell.x*73856093+cell.y*19349663+offset.x*97
			var p:Vector2=(p0+p1)*.5+normal2*rng.randf_range(-.12,.12)
			var length:=rng.randf_range(1.38,1.78);var width:=rng.randf_range(.66,1.01);var height:=rng.randf_range(.59,.91)
			var radius:=maxf(length,width)*.5
			if not _source_footprint(p,direction,length,width) or not mosaic._safe(p,radius,false,true) or not _clear_plant_roots(p,occupancy):continue
			var key:=Vector2i(floori(p.x/CELL),floori(p.y/CELL))
			# No empty tiles fabricated: actual mapped source rows have already
			# supplied the geography of this root's tile.
			if not plans.has(key) or not selections.has(key):continue
			var n:Vector3=world.normal_at(p.x,p.y).normalized()
			var along:=Vector3(direction.x,0,direction.y).slide(n).normalized()
			if rng.randf()<.5:along=-along
			var side:=along.cross(n).normalized()
			var scale:=Vector3(length/maxf(footprint.x,.01),height/maxf(source_height,.01),width/maxf(footprint.y,.01))
			var basis:=Basis(along,n,side)*Basis.from_scale(scale)
			var pose:=Transform3D(basis,Vector3(p.x,world.surface_fx_height(p.x,p.y)-.008,p.y))
			var row:Dictionary={"id":id,"p":p,"pose":pose,"radius":radius,"bank":false,"mapped_hedge_bridge":true,"bridge_pair_a":cell,"bridge_pair_b":other,"bridge_direction":direction,"bridge_length":length,"bridge_width":width,"bridge_height":height,"bridge_gap_score":maxf(0.0,d.length()-.72*(float(a.radius)+float(b.radius)))}
			if not by_tile.has(key):by_tile[key]=[]
			by_tile[key].append(row);eligible_pairs+=1
	var keys:Array[Vector2i]=[];keys.assign(by_tile.keys());keys.sort_custom(func(a,b):return a.x<b.x or (a.x==b.x and a.y<b.y))
	var rounds:=0
	for key in keys:
		var rows:Array=by_tile[key];rows.sort_custom(func(a,b):return float(a.bridge_gap_score)>float(b.bridge_gap_score));rounds=maxi(rounds,rows.size())
	# Fair distribution of extra low branch roots over all existing actual
	# source tiles, within a measured actual render triangle cap.
	for i in rounds:
		for key in keys:
			if i>=by_tile[key].size():continue
			var row:Dictionary=by_tile[key][i];var cost:int=actual_model_tris[id]
			if selected_pairs>=CAP or selected_actual_far_triangles+cost>ACTUAL_FAR_TRI_CAP:continue
			if not _clear_plant_roots(row.p,occupancy):continue
			selections[key].append(row);plans[key].append(row);_occupancy_add(occupancy,row)
			selected_pairs+=1;selected_actual_far_triangles+=cost;selected_budget_triangles+=allocation_model_tris[id];selected_by_tile[key]=int(selected_by_tile.get(key,0))+1
func snapshot()->Dictionary:
	return {"source_ok":source_ok,"actual_adjacent_candidate_pairs":candidate_pairs,"actual_dry_eligible_pairs":eligible_pairs,"actual_selected_bridge_roots":selected_pairs,"actual_selected_tiles":selected_by_tile.size(),"actual_selected_far_triangles":selected_actual_far_triangles,"allocation_budget_triangles":selected_budget_triangles,"explicit_root_cap":CAP,"explicit_actual_far_triangle_cap":ACTUAL_FAR_TRI_CAP,"new_solid_bodies":0,"physics_or_score_writes":0}
