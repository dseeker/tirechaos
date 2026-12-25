class_name DolomiteSurveyDenseForest
extends Node3D
## Opt-in actual surveyed canopy-guided crown field, independently seeded
## offline, no terrain edits. Existing sparse habitat and targets retained.
## Compact per-cell crown records; scenic exterior never gains a body.
const PATH:="res://assets/elevation/dolomite_survey/"
const SOURCE_STRIDE:=11
const STRIDE:=12
const CELL:=256.
const FAR_CELL:=512.
const CLEAR_CELL:=16.
const HEIGHTS:=[11.,14.,17.,20.,23.]
const MAX_PHYSICAL:=256
const CONTACT_GUARD:=45.
const MAX_SWEEP:=105.
var world:MountainWorld
var habitat:DolomiteSurveyHabitat
var profile:DolomiteSurveyTerrain
var low:=true
var refined_light:=false
var models:Array[Dictionary]=[]
var shapes:Array[Dictionary]=[]
var clearance:Dictionary={}
var cells:Dictionary={}
var far_nodes:Dictionary={}
var physical:Dictionary={}
var promoted:Dictionary={}
var local_nodes:Array[MultiMeshInstance3D]=[]
var source_count:=0
var physical_count:=0
var scenic_count:=0
var removed_overlap:=0
var species_counts:=PackedInt32Array([0,0])
var physical_sectors:=PackedInt32Array([0,0,0,0,0,0,0,0])
var last_phys:=Vector2.INF
var last_velocity:=Vector2.ZERO
var last_view:=Vector2.INF
var last_view_tire:=Vector2.INF
var view_clock:=0.0
var tire_position:=Vector3.ZERO
var peak_bodies:=0
var peak_guard_misses:=0
var peak_shape_tris:=0
var peak_visual_tris:=0
var peak_near_models:=0
var peak_mid_models:=0
var setup_ms:=0.0
var activation_ms:=0.0
var view_ms:=0.0
var field_digest:=""
var pm:=PhysicsMaterial.new()

static func allowed()->bool:
	return "--dolomite-survey-forest-density" in OS.get_cmdline_user_args() and DolomiteSurveyArt.allowed()

func configure(owner:DolomiteSurveyHabitat,detailed:bool)->bool:
	habitat=owner;world=owner.world;profile=world.regional_profile as DolomiteSurveyTerrain
	if profile==null or not profile.loaded or not allowed():return false
	low=WebProfile.compatibility() or not detailed
	refined_light="--dolomite-survey-forest-light" in OS.get_cmdline_user_args()
	var start:=Time.get_ticks_usec()
	pm.friction=.82;pm.bounce=.08
	for species in 2:
		var model:=DolomiteDenseTreeAsset.make(species)
		if model.is_empty():return false
		models.append(model)
		DolomiteDenseTreeAsset.set_refined_light(model,refined_light)
		var by_bin:Dictionary={}
		for i in HEIGHTS.size():
			var vs:PackedVector3Array=model.faces.duplicate()
			var scale:float=HEIGHTS[i]/float(model.height)
			for k in vs.size():vs[k]*=scale
			var shape:=ConcavePolygonShape3D.new();shape.set_faces(vs);shape.backface_collision=true
			by_bin[i]=shape
		shapes.append(by_bin)
	_build_clearance()
	if not _load_field():return false
	_build_far()
	# Original sparse trunks remain visible well beyond the physical
	# contact radius, unchanged colliders; only distant stick-like old
	# HLOD is superseded by genuine mature source forest silhouettes.
	for group in habitat.batches.values():
		if habitat.models[group.sku].tree:group.node.visibility_range_end=360.0 if low else 600.0
	setup_ms=float(Time.get_ticks_usec()-start)/1000.
	return physical_count>20000 and scenic_count>20000

func _key(p:Vector2,size:=CELL)->Vector2i:return Vector2i(floori(p.x/size),floori(p.y/size))

func _build_clearance()->void:
	var actual:Dictionary={}
	for d in habitat.plans:actual[d.p]=d.physical_radius
	for old:Vector3 in habitat.occupancy:
		if old.z<.30:continue # cosmetic shrubs/gravel are not hard objects
		var p:=Vector2(old.x,old.y);var rad:=maxf(2.5,float(actual.get(p,old.z))+1.35)
		var a:=_key(p-Vector2.ONE*rad,CLEAR_CELL);var b:=_key(p+Vector2.ONE*rad,CLEAR_CELL)
		for x in range(a.x,b.x+1):
			for z in range(a.y,b.y+1):
				var key:=Vector2i(x,z)
				if not clearance.has(key):clearance[key]=[]
				clearance[key].append(Vector3(p.x,p.y,rad))

func is_clear(p:Vector2)->bool:
	for v:Vector3 in clearance.get(_key(p,CLEAR_CELL),[]):
		if p.distance_squared_to(Vector2(v.x,v.y))<v.z*v.z:return false
	return true

func _load_field()->bool:
	var meta:Variant=JSON.parse_string(FileAccess.get_file_as_string(PATH+"schlern_dense_forest_manifest.json"))
	if not meta is Dictionary or meta.record_stride!=SOURCE_STRIDE or meta.exact_dtm_original_sha256!=profile.field.manifest.original_float32_le_sha256:return false
	if FileAccess.get_sha256(PATH+"schlern_dense_forest.bin")!=str(meta.compressed_sha256):return false
	var image:=DolomiteSurveyArt.atlas.duplicate() as Image
	if image.has_mipmaps():image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var mask_hash:=HashingContext.new();mask_hash.start(HashingContext.HASH_SHA256);mask_hash.update(image.get_data())
	if mask_hash.finish().hex_encode()!=str(meta.habitat_rgba_sha256):return false
	source_count=int(meta.record_count)
	if source_count>170000:return false
	var raw:=FileAccess.get_file_as_bytes(PATH+"schlern_dense_forest.bin").decompress(source_count*SOURCE_STRIDE*4,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=source_count*SOURCE_STRIDE*4:return false
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw);field_digest=h.finish().hex_encode()
	if field_digest!=str(meta.raw_sha256):return false
	var values:=raw.to_float32_array();raw.clear()
	for i in range(0,values.size(),SOURCE_STRIDE):
		var p:=Vector2(values[i],values[i+1])
		var reachable:bool=values[i+10]>.5
		if reachable:
			if p.x<profile.minimum.x or p.x>profile.maximum.x or p.y<profile.minimum.y or p.y>profile.maximum.y:return false
			if not is_clear(p) or world.in_lake(p.x,p.y):removed_overlap+=1;continue
			physical_count+=1
			var sector:=posmod(roundi(atan2(p.x+12.,-p.y)/TAU*8.),8);physical_sectors[sector]+=1
		else:
			if p.x>=profile.minimum.x and p.x<=profile.maximum.x and p.y>=profile.minimum.y and p.y<=profile.maximum.y:return false
			scenic_count+=1
		var key:=_key(p);var arr:PackedFloat32Array=cells.get(key,PackedFloat32Array())
		arr.append_array(values.slice(i,i+SOURCE_STRIDE));arr.append(-1.0);cells[key]=arr
		species_counts[int(values[i+6])]+=1
	return true

func _color(tint:float)->Color:
	var tone:=lerpf(.72,1.05,tint)
	return Color(tone*.94,tone,tone*.88,1.)

func _pose(a:PackedFloat32Array,i:int,far:bool)->Transform3D:
	var species:=int(a[i+6]);var factor:float=HEIGHTS[int(a[i+5])]/float(models[species].height)
	var basis:=Basis(Vector3.UP,a[i+4]).scaled(Vector3.ONE*factor)
	return Transform3D(basis,Vector3(a[i],a[i+3] if far else a[i+2],a[i+1]))

func _build_far()->void:
	# Two triangles per genuine source-raster silhouette; coarse 512m
	# far groups aggregate four physical query cells for lower draw cost.
	# Near promotion hides only its exact corresponding far instance.
	var groups:Dictionary={}
	for key in cells:
		var a:PackedFloat32Array=cells[key]
		for i in range(0,a.size(),STRIDE):
			var s:=int(a[i+6]);var k:=_key(Vector2(a[i],a[i+1]),FAR_CELL)
			var g:=Vector3i(k.x,k.y,s)
			if not groups.has(g):groups[g]=[]
			a[i+11]=groups[g].size();groups[g].append(Vector3i(key.x,key.y,i/STRIDE))
		cells[key]=a
	for g in groups:
		var ids:Array=groups[g]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=models[g.z].far;mm.instance_count=ids.size()
		var origin:=Vector3(g.x*FAR_CELL,0.,g.y*FAR_CELL)
		for k in ids.size():
			var id:Vector3i=ids[k];var a:PackedFloat32Array=cells[Vector2i(id.x,id.y)];var i:=id.z*STRIDE
			var pose:=_pose(a,i,true);pose.origin-=origin
			mm.set_instance_transform(k,pose);mm.set_instance_color(k,_color(a[i+7]))
		var node:=MultiMeshInstance3D.new();node.name="SchlernForestFar_%d_%d_%d"%[g.x,g.y,g.z];node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end=7500.0;node.visibility_range_end_margin=120.0
		add_child(node);node.position=origin;far_nodes[g]=node

func far_key(id:Vector3i)->Vector3i:
	var a:PackedFloat32Array=cells[Vector2i(id.x,id.y)];var i:=id.z*STRIDE
	var k:=_key(Vector2(a[i],a[i+1]),FAR_CELL)
	return Vector3i(k.x,k.y,int(a[i+6]))


func record(id:Vector3i)->Dictionary:
	var arr:PackedFloat32Array=cells[Vector2i(id.x,id.y)]
	var i:=id.z*STRIDE
	return {"id":id,"pos":Vector3(arr[i],arr[i+2],arr[i+1]),"far_pos":Vector3(arr[i],arr[i+3],arr[i+1]),"tint":arr[i+7],"yaw":arr[i+4],"bin":int(arr[i+5]),"species":int(arr[i+6]),"canopy":arr[i+8],"group":int(arr[i+9]),"inside":arr[i+10]>.5,"far_index":int(arr[i+11])}

func _segment_distance(p:Vector2,a:Vector2,b:Vector2)->float:
	var ab:=b-a
	var t:=clampf((p-a).dot(ab)/maxf(.0001,ab.length_squared()),0.,1.)
	return p.distance_to(a+ab*t)

func _query(lo:Vector2,hi:Vector2)->Array[Vector3i]:
	var first:=_key(lo);var end:=_key(hi);var out:Array[Vector3i]=[]
	for x in range(first.x,end.x+1):
		for z in range(first.y,end.y+1):
			var key:=Vector2i(x,z)
			if not cells.has(key):continue
			var a:PackedFloat32Array=cells[key]
			for i in range(0,a.size(),STRIDE):
				if a[i]<lo.x or a[i]>hi.x or a[i+1]<lo.y or a[i+1]>hi.y:continue
				out.append(Vector3i(x,z,i/STRIDE))
	return out

func _activate(id:Vector3i)->void:
	var row:=record(id)
	if not row.inside:return
	var body:=StaticBody3D.new()
	body.name="SchlernDenseTree_%d_%d_%d"%[id.x,id.y,id.z]
	body.add_to_group("terrain_obstacle");body.set_meta("schlern_dense_tree",true)
	body.set_meta("source_species",row.species);body.set_meta("source_height_m",HEIGHTS[row.bin])
	body.collision_layer=1;body.collision_mask=4|8;body.physics_material_override=pm
	add_child(body);body.position=row.pos;body.rotation.y=row.yaw
	var col:=CollisionShape3D.new();col.shape=shapes[row.species][row.bin];body.add_child(col)
	physical[id]=body

func _remove(id:Vector3i)->void:
	var b:StaticBody3D=physical[id];remove_child(b);b.queue_free();physical.erase(id)

func sync_physics(pos:Vector3,velocity:Vector3,force:=false)->void:
	tire_position=pos
	var p:=Vector2(pos.x,pos.z);var v:=Vector2(velocity.x,velocity.z)
	if not force and last_phys.is_finite() and p.distance_to(last_phys)<4.0 and v.distance_to(last_velocity)<8.0:return
	var start:=Time.get_ticks_usec();last_phys=p;last_velocity=v
	var projected:=p+v.normalized()*minf(MAX_SWEEP,v.length()*.95)
	var lowp:=p.min(projected)-Vector2.ONE*(CONTACT_GUARD+2.0)
	var highp:=p.max(projected)+Vector2.ONE*(CONTACT_GUARD+2.0)
	var candidates:Array[Dictionary]=[]
	for id in _query(lowp,highp):
		var row:=record(id)
		if not row.inside:continue
		var loc:=Vector2(row.pos.x,row.pos.z)
		var gap:=_segment_distance(loc,p,projected)
		if gap<=CONTACT_GUARD+1.5:candidates.append({"id":id,"gap":gap,"distance":loc.distance_to(p)})
	candidates.sort_custom(func(a,b):return a.gap+a.distance*.07<b.gap+b.distance*.07)
	var keep:Dictionary={};var tris:=0;var misses:=0
	for d in candidates:
		var id:Vector3i=d.id;var row:=record(id)
		if keep.size()>=MAX_PHYSICAL:
			misses+=1;continue
		keep[id]=true;tris+=int(models[row.species].trunk_tris)
	for id in physical.keys():
		if not keep.has(id):_remove(id)
	for id in keep:
		if not physical.has(id):_activate(id)
	peak_bodies=maxi(peak_bodies,physical.size());peak_guard_misses=maxi(peak_guard_misses,misses);peak_shape_tris=maxi(peak_shape_tris,tris)
	activation_ms=maxf(activation_ms,float(Time.get_ticks_usec()-start)/1000.)

func _far_visible(id:Vector3i,show:bool)->void:
	var a:PackedFloat32Array=cells[Vector2i(id.x,id.y)];var i:=id.z*STRIDE
	var node:MultiMeshInstance3D=far_nodes[far_key(id)]
	var pose:=_pose(a,i,true);pose.origin-=node.position
	if not show:pose.basis=Basis.IDENTITY.scaled(Vector3.ZERO)
	node.multimesh.set_instance_transform(int(a[i+11]),pose)

func sync_view(camera:Vector3,tire:Vector3,force:=false)->void:
	var p:=Vector2(camera.x,camera.z);var t:=Vector2(tire.x,tire.z)
	if not force and last_view.is_finite() and last_view_tire.is_finite() and p.distance_to(last_view)<8. and t.distance_to(last_view_tire)<8.:return
	last_view=p;last_view_tire=t
	var start:=Time.get_ticks_usec()
	var radius:=84. if low else 125.
	var candidates:Dictionary={}
	for id in _query(p-Vector2.ONE*radius,p+Vector2.ONE*radius):
		var row:=record(id);var loc:=Vector2(row.pos.x,row.pos.z)
		var d:=loc.distance_to(p)
		if d<=radius:candidates[id]={"id":id,"distance":d,"priority":d,"contact":false}
	# Actual imminent tire-contact trunks are visible in exact source
	# geometry regardless of independent camera position.
	for id in physical:
		var row:=record(id);var loc:=Vector2(row.pos.x,row.pos.z);var d:=loc.distance_to(t)
		if d>37.:continue
		var camera_dist:=loc.distance_to(p)
		candidates[id]={"id":id,"distance":camera_dist,"priority":minf(d*.40,camera_dist),"contact":true}
	var order:Array=candidates.values()
	order.sort_custom(func(a,b):return a.priority<b.priority)
	var next:Dictionary={};var near_count:=0;var mid_count:=0;var visual_tris:=0
	var max_models:=112 if low else 200
	var max_full:=8 if low else 20
	for d in order:
		if next.size()>=max_models:break
		var id:Vector3i=d.id;var row:=record(id)
		var tier:=2 if near_count<max_full and d.distance<(22. if low else 38.) else 1
		if tier==2:near_count+=1;visual_tris+=int(models[row.species].near_tris)
		else:mid_count+=1;visual_tris+=int(models[row.species].mid_tris)
		next[id]=tier
	if next==promoted:return
	for id in promoted:
		if not next.has(id):_far_visible(id,true)
	for id in next:
		if not promoted.has(id):_far_visible(id,false)
	promoted=next
	for node in local_nodes:remove_child(node);node.queue_free()
	local_nodes.clear()
	var grouped:Dictionary={}
	for id in promoted:
		var row:=record(id);var key:=Vector2i(row.species,promoted[id])
		if not grouped.has(key):grouped[key]=[]
		grouped[key].append(id)
	for key in grouped:
		var ids:Array=grouped[key];var model:Dictionary=models[key.x]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true
		mm.mesh=model.near if key.y==2 else model.mid;mm.instance_count=ids.size()
		var origin:=Vector3(p.x,0.,p.y)
		for i in ids.size():
			var id:Vector3i=ids[i];var data:PackedFloat32Array=cells[Vector2i(id.x,id.y)];var idx:=id.z*STRIDE
			var pose:=_pose(data,idx,data[idx+10]<.5);pose.origin-=origin
			mm.set_instance_transform(i,pose);mm.set_instance_color(i,_color(data[idx+7]))
		var node:=MultiMeshInstance3D.new();node.name="SchlernForestLocal_%d_%d"%[key.x,key.y];node.multimesh=mm
		node.set_meta("source_ids",ids)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.y==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node);node.position=origin;local_nodes.append(node)
	peak_visual_tris=maxi(peak_visual_tris,visual_tris);peak_near_models=maxi(peak_near_models,near_count);peak_mid_models=maxi(peak_mid_models,mid_count)
	view_ms=maxf(view_ms,float(Time.get_ticks_usec()-start)/1000.)

func step(delta:float,tire:Vector3)->void:
	view_clock+=delta
	if view_clock<.20:return
	view_clock=0.
	var camera:=get_viewport().get_camera_3d()
	sync_view(camera.global_position if is_instance_valid(camera) else tire,tire)

func set_refined_light(enabled:bool)->void:
	refined_light=enabled
	for model in models:DolomiteDenseTreeAsset.set_refined_light(model,enabled)

func snapshot()->Dictionary:
	return {"refined_needle_light":refined_light,"source_candidates":source_count,"physical_sites":physical_count,"scenic_sites":scenic_count,"excluded_existing":removed_overlap,"cells":cells.size(),"far_batches":far_nodes.size(),"far_source_triangles":(physical_count+scenic_count)*2,"source_record_bytes":(physical_count+scenic_count)*STRIDE*4,"species":Array(species_counts),"physical_sectors":Array(physical_sectors),"active_bodies":physical.size(),"peak_bodies":peak_bodies,"guard_misses":peak_guard_misses,"peak_trunk_triangles":peak_shape_tris,"current_promoted":promoted.size(),"peak_near":peak_near_models,"peak_mid":peak_mid_models,"peak_local_visual_triangles":peak_visual_tris,"setup_ms":setup_ms,"activation_max_ms":activation_ms,"visual_max_ms":view_ms,"field_digest":field_digest}
