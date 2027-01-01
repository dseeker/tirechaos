class_name IrishBroadFieldHabitat
extends Node3D
## Optional whole-map field-scale source vegetation. Distant topology-preserving
## Godot source LODs occupy actual deterministic root transforms; nearby detail
## replaces the same tile, never adds physical bodies or alters solid tree plans.
const ID:=&"irish_broad_field_habitat"
const CELL:=96.0
var mosaic:Node3D
var meadow:Node3D
var world:Node3D
var field:RefCounted
var low:=false
var source_ok:=false
var dense_corridors:=false
var field_patchwork:RefCounted
var mapped_field:RefCounted
var dense_edge_roots:=0
var allocated_dense_corridor_roots:=0
var allocated_dense_connected_roots:=0
var allocated_dense_bank_roots:=0
var plans:Dictionary={}
var far_tiles:Dictionary={}
var far_models:Array[Mesh]=[]
var far_model_tris:Array[int]=[]
var allocation_model_tris:Array[int]=[]
var total_far_allocation_triangles:=0
var total_far_plants:=0
var total_far_triangles:=0
var total_detailed_candidates:=0
var anchor_tree_ids:Dictionary={}
var connected_edges:=0
var candidate_cells:=0
var dense_wet_allocated:Dictionary={}
var hedge_bridge:IrishMappedHedgeBridge
var max_far_plants:=5600
var max_far_triangles:=900000

func configure(host:Node3D,land:Node3D,owner:Node3D,small_budget:bool)->bool:
	mosaic=host;world=land;meadow=owner;field=host.field;low=small_budget
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	dense_corridors=ExperimentalFeatures.runtime_requested(&"irish_dense_habitat_corridors") and ExperimentalFeatures.unavailable_reason(&"irish_dense_habitat_corridors").is_empty()
	max_far_plants=7200 if dense_corridors else (2400 if low else 5600)
	max_far_triangles=1350000 if dense_corridors else (320000 if low else 900000)
	if ExperimentalFeatures.runtime_requested(&"irish_mapped_field_pattern_review"):
		var mapped:=IrishMappedFieldPattern.new()
		if mapped.configure(world,field):
			mapped_field=mapped;field_patchwork=mapped
			max_far_plants=10500;max_far_triangles=2050000
			var bridge:=IrishMappedHedgeBridge.new()
			if bridge.configure(world,mosaic,mapped):hedge_bridge=bridge
	if not is_instance_valid(mapped_field) and ExperimentalFeatures.runtime_requested(&"irish_field_patchwork_review"):
		var patchwork:=IrishFieldPatchwork.new()
		if patchwork.configure(world,field):
			field_patchwork=patchwork
			max_far_plants=8500;max_far_triangles=1650000
	if not is_instance_valid(mapped_field):mosaic.hedge_detail_active=false
	for id in mosaic.models.size():
		var source_model:Dictionary=mosaic.models[id]
		var stock_mesh:=_far_mesh(source_model,id,false)
		if stock_mesh==null:return false
		allocation_model_tris.append(floori(float(stock_mesh.get_faces().size())/3.0))
		var mesh:=_far_mesh(source_model,id,true) if mosaic.hedge_detail_active and int(source_model.role)==0 else stock_mesh
		if mesh==null:return false
		far_models.append(mesh);far_model_tris.append(floori(float(mesh.get_faces().size())/3.0))
	# Replace the near mosaic's camera-centred fade by source topology LOD.
	# Near tile and far tile always show the same root positions, swapping far
	# geometry only at hundreds of metres where the source silhouette agrees.
	for mat in mosaic.builder.material_rows:
		mat.set_shader_parameter("lod_near",1000.0 if low else 1150.0)
		mat.set_shader_parameter("lod_far",1250.0 if low else 1450.0)
	source_ok=true
	return true

func _far_target(asset:String,node_name:String)->int:
	if "hazel-shrub" in asset:
		if "leaves" in node_name:return 86
		if "stems" in node_name:return 128
		return 10
	if "sedge-tuft" in asset:return 136
	if "common-reed" in asset:return 158
	if "meadow-grass-patch" in asset:return 78
	return 200

func _far_mesh(row:Dictionary,id:int,full_hazel_leaf:bool=false)->Mesh:
	var source:=load(String(row.source)) as PackedScene
	if source==null:return null
	var root:=source.instantiate()
	var combined:Mesh=row.mesh
	var result:=ArrayMesh.new();var surface_index:=0
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if mi==null or mi.mesh==null:continue
		var original:Mesh=mi.mesh
		var importer:=ImporterMesh.from_mesh(original)
		for j in original.get_surface_count():
			if surface_index>=combined.get_surface_count():root.free();return null
			var arrays:=combined.surface_get_arrays(surface_index)
			var original_idx:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var chosen:=original_idx
			var target:=_far_target(String(row.source),String(mi.name))
			# Actual Godot importer index sets only, never random triangle
			# removal or altered source vertex/UV/material positions.
			if original_idx.size()>target*3 and not (full_hazel_leaf and "hazel-shrub" in String(row.source) and "leaves" in String(mi.name)):
				for k in importer.get_surface_lod_count(j):
					var indices:=importer.get_surface_lod_indices(j,k)
					if indices.size()>=3 and indices.size()<chosen.size():chosen=indices
					if chosen.size()<=target*3:break
			arrays[Mesh.ARRAY_INDEX]=chosen
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var mat:=combined.surface_get_material(surface_index).duplicate() as ShaderMaterial
			mat.set_shader_parameter("lod_near",1000.0 if low else 1150.0)
			mat.set_shader_parameter("lod_far",1250.0 if low else 1450.0)
			mat.set_shader_parameter("bend_response",.32)
			result.surface_set_material(surface_index,mat)
			surface_index+=1
	root.free()
	return result if surface_index==combined.get_surface_count() and surface_index>0 else null

func _key(p:Vector2)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.y/CELL))

func _edge_extension(key:Vector2i,rows:Array[Dictionary],rng:RandomNumberGenerator)->void:
	var own:Dictionary=field.ribbon(key)
	if own.is_empty():return
	var points:PackedVector2Array=own.points
	var a_candidates:=[points[0],points[points.size()-1]]
	var best:Dictionary={}
	var best_score:=INF
	# Each edge has a unique positive-index owner; irregular candidate
	# endpoint distance/contour alignment avoids duplicated grid walls.
	for offset:Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,-1)]:
		var other:Dictionary=field.ribbon(key+offset)
		if other.is_empty():continue
		var bpts:PackedVector2Array=other.points
		for a:Vector2 in a_candidates:
			for b:Vector2 in [bpts[0],bpts[bpts.size()-1]]:
				var delta:=b-a;var length:=delta.length()
				if length<12.0 or length>126.0:continue
				var n:Vector3=world.normal_at((a.x+b.x)*.5,(a.y+b.y)*.5)
				var contour:=Vector2(n.z,-n.x).normalized()
				var alignment:=absf(delta.normalized().dot(contour))
				if contour.length_squared()>.1 and alignment<.22:continue
				var score:=length*(1.15-.35*alignment)+rng.randf_range(0.0,12.0)
				if score<best_score:best_score=score;best={"a":a,"b":b}
	if best.is_empty() or rng.randf()<.17:return
	var a:Vector2=best.a;var b:Vector2=best.b
	var delta:=b-a;var length:=delta.length()
	var side:=Vector2(-delta.y,delta.x).normalized()
	var bend:=rng.randf_range(-11.0,11.0)
	var count:=maxi(3,floori(length/(rng.randf_range(.92,1.35) if dense_corridors else rng.randf_range(2.2,3.3))))
	var opening:=rng.randf_range(.27,.71);var opening_width:=rng.randf_range(8.0,17.0)/length
	var initial:=rows.size()
	for i in count:
		var t:float=(float(i)+.5)/float(count)
		if absf(t-opening)<opening_width*.5 or rng.randf()<(.025 if dense_corridors else .10):continue
		var p:=a+delta*t+side*(sin(t*PI)*bend+(rng.randf_range(-.44,.44) if dense_corridors else rng.randf_range(-.75,.75)))
		if field._protected(p):continue
		var before:=rows.size()
		mosaic._append(rows,p,0,rng.randf_range(.34,.48) if dense_corridors else rng.randf_range(.23,.41),rng.randf()*TAU,false,true)
		if dense_corridors and rows.size()>before:rows[-1]["corridor"]=true;dense_edge_roots+=1
		if rng.randf()<.38:
			var q:=p+side*rng.randf_range(1.6,3.0)*(1.0 if rng.randf()<.5 else -1.0)
			mosaic._append(rows,q,3,rng.randf_range(.62,.95),rng.randf()*TAU,false,true)
	if rows.size()>initial:connected_edges+=1

func _existing_tree_understorey(key:Vector2i,rows:Array[Dictionary],rng:RandomNumberGenerator)->void:
	# Plant only small flexible understorey around existing actual solid tree
	# plan locations. Never substitute a different mature trunk/collider.
	var landscape:Node3D=meadow.landscape
	for d:Dictionary in landscape.plans:
		if not bool(landscape.models[d.sku].tree):continue
		var center:Vector2=d.p
		if _key(center)!=key or field._protected(center):continue
		var angle_offset:=rng.randf()*TAU
		for i in rng.randi_range(3,5):
			var angle:=angle_offset+float(i)*1.24+rng.randf_range(-.3,.3)
			var p:=center+Vector2.from_angle(angle)*(float(d.radius)+rng.randf_range(1.0,3.2))
			var before:=rows.size()
			mosaic._append(rows,p,0,rng.randf_range(.18,.32),rng.randf()*TAU,false,true)
			if rows.size()>before:
				rows[-1]["anchor_tree_id"]=String(d.id);anchor_tree_ids[String(d.id)]=true

func extend(key:Vector2i,rows:Array[Dictionary])->void:
	# Called by the exact current mosaic cell planner. Source field, wet
	# terrain and original occupancy remain the placement authority.
	var rng:=RandomNumberGenerator.new();rng.seed=572291+key.x*73856093+key.y*19349663
	if is_instance_valid(field_patchwork):field_patchwork.append(key,rows,mosaic)
	else:_edge_extension(key,rows,rng)
	_existing_tree_understorey(key,rows,rng)
	if is_instance_valid(mapped_field):mapped_field.append_support(key,rows,mosaic)

func build_all()->void:
	if not source_ok:return
	var min_key:=_key(field.minimum);var max_key:=_key(field.maximum)
	var total_candidates:=0;var total_candidate_tris:=0
	# Author every playable tile independent of start viewpoint. Retain the
	# exact plan so revisiting near detail uses original deterministic poses.
	for x in range(min_key.x,max_key.x+1):
		for z in range(min_key.y,max_key.y+1):
			var key:=Vector2i(x,z)
			var rows:Array[Dictionary]=mosaic._cell_plan(key)
			if rows.is_empty():continue
			plans[key]=rows;candidate_cells+=1
			total_candidates+=rows.size()
			for row in rows:total_candidate_tris+=allocation_model_tris[row.id]
	total_detailed_candidates=total_candidates
	if is_instance_valid(mapped_field):
		# True mapped centerline roots are the whole-map geometry authority.
		# Allocate every eligible retained mapped root first; distribute other
		# already valid botanical roots round-robin within explicit source caps.
		_build_mapped_selection()
		return
	var keep_ratio:=minf(1.0,minf(float(max_far_plants)/maxf(1.0,float(total_candidates)),float(max_far_triangles)/maxf(1.0,float(total_candidate_tris))))
	# Proportional per-tile deterministic thinning, never front-load the
	# starter ridge. Allocate one actual root per tile first, then round
	# robin additional exact roots until the global source limits are met.
	var selections:Dictionary={}
	var wanted:Dictionary={}
	var allocated_count:=0;var allocated_tri:=0;var rounds:=0
	for key:Vector2i in plans:
		var rows:Array=plans[key]
		var count:=maxi(1,floori(float(rows.size())*keep_ratio))
		var spaced:Array[Dictionary]=[]
		for i in count:
			var index:=mini(rows.size()-1,floori((float(i)+.5)*float(rows.size())/float(count)))
			spaced.append(rows[index])
		wanted[key]=spaced
		selections[key]=[spaced[0]]
		allocated_count+=1;allocated_tri+=allocation_model_tris[spaced[0].id]
		rounds=maxi(rounds,spaced.size())
	for i in range(1,rounds):
		for key:Vector2i in wanted:
			var spaced:Array=wanted[key]
			if i>=spaced.size():continue
			var row:Dictionary=spaced[i];var tri:=allocation_model_tris[row.id]
			if allocated_count>=max_far_plants or allocated_tri+tri>max_far_triangles:continue
			selections[key].append(row);allocated_count+=1;allocated_tri+=tri
	if dense_corridors:_measure_dense_selection(selections)
	if is_instance_valid(field_patchwork):field_patchwork.measure_selected(selections)
	for key:Vector2i in selections:
		var selected:Array[Dictionary]=[]
		selected.assign(selections[key]);_make_far_tile(key,selected)

func _build_mapped_selection()->void:
	var selections:Dictionary={};var secondary:Dictionary={};var support:Dictionary={};var riparian:Dictionary={};var dense_wet:Dictionary={};var count:=0;var triangles:=0;var rounds:=0;var support_rounds:=0;var riparian_rounds:=0;var dense_wet_rounds:=0
	for key:Vector2i in plans:
		selections[key]=[];secondary[key]=[];support[key]=[];riparian[key]=[];dense_wet[key]=[]
		for row in plans[key]:
			if row.has("mapped_hedge_cell"):
				var tri:int=allocation_model_tris[row.id]
				if count>=max_far_plants or triangles+tri>max_far_triangles:continue
				selections[key].append(row);count+=1;triangles+=tri
			elif row.has("mapped_hedge_support_cell"):support[key].append(row)
			elif row.has("riparian_dense_companion"):dense_wet[key].append(row)
			elif row.has("riparian_companion"):riparian[key].append(row)
			else:secondary[key].append(row)
		rounds=maxi(rounds,secondary[key].size());support_rounds=maxi(support_rounds,support[key].size());riparian_rounds=maxi(riparian_rounds,riparian[key].size());dense_wet_rounds=maxi(dense_wet_rounds,dense_wet[key].size())
	for i in rounds:
		for key:Vector2i in secondary:
			if i>=secondary[key].size():continue
			var row:Dictionary=secondary[key][i];var tri:int=allocation_model_tris[row.id]
			if count>=max_far_plants or triangles+tri>max_far_triangles:continue
			selections[key].append(row);count+=1;triangles+=tri
	# The original exact core and all other original accepted roots keep
	# first allocation priority. Added source footprint plants only use spare
	# explicit whole-map capacity so the user does not lose original flora.
	for i in support_rounds:
		for key:Vector2i in support:
			if i>=support[key].size():continue
			var row:Dictionary=support[key][i];var tri:int=allocation_model_tris[row.id]
			if count>=max_far_plants or triangles+tri>max_far_triangles:continue
			selections[key].append(row);count+=1;triangles+=tri
	# The generic shore companion rows are final spare-cap additions, after
	# original foliage and optional actual mapped source canopy roots.
	for i in riparian_rounds:
		for key:Vector2i in riparian:
			if i>=riparian[key].size():continue
			var row:Dictionary=riparian[key][i];var tri:int=allocation_model_tris[row.id]
			if count>=max_far_plants or triangles+tri>max_far_triangles:continue
			selections[key].append(row);count+=1;triangles+=tri
	# Independent explicit additional whole-map source capacity, only after
	# all original and earlier riparian/source canopy allocations finish.
	# Original plant budget and selections never change when this flag is on.
	if is_instance_valid(mosaic.riparian) and mosaic.riparian.dense_active:
		var extra_count:=0;var extra_tri:=0
		for i in dense_wet_rounds:
			for key:Vector2i in dense_wet:
				if i>=dense_wet[key].size():continue
				var row:Dictionary=dense_wet[key][i];var tri:int=allocation_model_tris[row.id]
				if extra_count>=IrishActualRiparianMargin.DENSE_EXTRA_CAP or extra_tri+tri>IrishActualRiparianMargin.DENSE_EXTRA_TRIANGLES:continue
				selections[key].append(row);extra_count+=1;extra_tri+=tri
				var p:Vector2=row.p;dense_wet_allocated[Vector2i(roundi(p.x*1000),roundi(p.y*1000))]=true
		max_far_plants+=extra_count;max_far_triangles+=extra_tri
	# Low source bridges use only actual retained adjacency after every
	# original and optional prior source allocation. No displaced old roots.
	if is_instance_valid(hedge_bridge):
		hedge_bridge.append_selected(selections,plans,allocation_model_tris,far_model_tris)
		max_far_plants+=hedge_bridge.selected_pairs;max_far_triangles+=hedge_bridge.selected_budget_triangles
	if is_instance_valid(mosaic.riparian):mosaic.riparian.measure_selected(selections)
	_measure_dense_selection(selections);mapped_field.measure_selected(selections)
	for key:Vector2i in selections:
		var selected:Array[Dictionary]=[];selected.assign(selections[key])
		if not selected.is_empty():_make_far_tile(key,selected)

func _measure_dense_selection(selections:Dictionary)->void:
	var spatial:Dictionary={}
	for rows in selections.values():
		for row in rows:
			if row.bank:allocated_dense_bank_roots+=1
			if not bool(row.get("corridor",false)):continue
			allocated_dense_corridor_roots+=1
			var p:Vector2=row.p
			var key:=Vector2i(floori(p.x/2.0),floori(p.y/2.0))
			if not spatial.has(key):spatial[key]=[]
			spatial[key].append(p)
	for key:Vector2i in spatial:
		for p:Vector2 in spatial[key]:
			var neighbor:=false
			for i in range(-1,2):
				for j in range(-1,2):
					for q:Vector2 in spatial.get(key+Vector2i(i,j),[]):
						var d:=p.distance_squared_to(q)
						if d>.01 and d<3.24:neighbor=true
			if neighbor:allocated_dense_connected_roots+=1

func _make_far_tile(key:Vector2i,rows:Array[Dictionary])->void:
	var tri:=0;var allocation_tri:=0
	for row in rows:
		tri+=far_model_tris[row.id];allocation_tri+=allocation_model_tris[row.id]
	if total_far_plants+rows.size()>max_far_plants or total_far_allocation_triangles+allocation_tri>max_far_triangles:return
	var root:=Node3D.new();root.name="FieldSourceFar_%d_%d"%[key.x,key.y];add_child(root)
	var place:=Vector3(key.x*CELL,0,key.y*CELL);root.position=place
	var groups:Dictionary={}
	for row in rows:
		if not groups.has(row.id):groups[row.id]=[]
		groups[row.id].append(row.pose)
	for id:int in groups:
		var poses:Array=groups[id]
		var mesh:Mesh=far_models[id]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh
		mm.instance_count=poses.size()
		var bounds:=AABB()
		for i in poses.size():
			var tr:Transform3D=poses[i];tr.origin-=place
			mm.set_instance_transform(i,tr)
			var box:=tr*mesh.get_aabb()
			bounds=box if i==0 else bounds.merge(box)
		mm.custom_aabb=bounds.grow(.5)
		var node:=MultiMeshInstance3D.new();node.multimesh=mm;node.name="SourceTopologyFar_%d"%id
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=1100.0 if low else 1400.0
		node.visibility_range_end_margin=40.0
		root.add_child(node)
	far_tiles[key]={"node":root,"count":rows.size(),"tris":tri}
	total_far_plants+=rows.size();total_far_triangles+=tri;total_far_allocation_triangles+=allocation_tri

func dense_wet_selected(p:Vector2)->bool:return dense_wet_allocated.has(Vector2i(roundi(p.x*1000),roundi(p.y*1000)))

func detailed(key:Vector2i,enabled:bool)->void:
	if far_tiles.has(key):far_tiles[key].node.visible=not enabled

func snapshot()->Dictionary:
	var visible_roots:=0;var visible_tri:=0;var detailed_tiles:=0
	for row in far_tiles.values():
		if row.node.visible:visible_roots+=int(row.count);visible_tri+=int(row.tris)
		else:detailed_tiles+=1
	return {"source_ok":source_ok,"hedge_bridge":hedge_bridge.snapshot() if is_instance_valid(hedge_bridge) else {},"dense_corridors":dense_corridors,"field_patchwork":field_patchwork.snapshot() if is_instance_valid(field_patchwork) else {},"dense_edge_roots":dense_edge_roots,"allocated_dense_corridor_roots":allocated_dense_corridor_roots,"allocated_dense_connected_roots":allocated_dense_connected_roots,"allocated_dense_bank_roots":allocated_dense_bank_roots,"candidate_cells":candidate_cells,"whole_map_far_cells":far_tiles.size(),"all_candidate_roots":total_detailed_candidates,"allocated_far_plants":total_far_plants,"allocated_far_triangles":total_far_triangles,"allocation_far_budget_triangles":total_far_allocation_triangles,"actual_hedge_far_extra_triangles":total_far_triangles-total_far_allocation_triangles,"allocation_source_far_triangles":allocation_model_tris,"shown_far_plants":visible_roots,"shown_far_triangles":visible_tri,"near_replaced_tiles":detailed_tiles,"connected_edges":connected_edges,"actual_existing_tree_anchor_ids":anchor_tree_ids.keys(),"real_source_far_triangles":far_model_tris,"physics_or_score_writes":0,"new_solid_trees":0}


