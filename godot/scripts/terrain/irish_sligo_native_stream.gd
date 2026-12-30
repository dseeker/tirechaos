class_name IrishSligoNativeStream
extends Node3D
## Independent explicit native recordless source streamer. No integration with
## MountainWorld or normal career. Caller must stop on source fault/outside.
## sync_subject must be called at a safe scene/physics boundary, never during
## Jolt contact query flush. No tire write or scoring authority.
const MAX_FINE:=12
const COARSE_STEP:=16
var grid:IrishSligoNativeGrid
var material:Material
var stream_ready:=false
var fault:=""
var visual_map:=false
var coarse:Dictionary={}
var fine:Dictionary={}
var peak_fine:=0
var fine_builds:=0

func configure(source:IrishSligoNativeGrid,source_material:Material=null,visuals:=true)->bool:
	if stream_ready or not is_instance_valid(source) or not source.loaded or not IrishSligoNativeGrid.requested() or global_transform!=Transform3D.IDENTITY:
		fault="explicit recordless native identity stream required";return false
	grid=source;material=source_material;visual_map=visuals and DisplayServer.get_name()!="headless"
	# Every distant tile is still a measured source subset, with full
	# native border vertices; no terrain fabricated outside source bounds.
	if visual_map:
		for y in IrishSligoNativeGrid.TY:
			for x in IrishSligoNativeGrid.TX:
				var k:=Vector2i(x,y);var builder:=IrishSligoNativeMesh.new()
				var mesh:=builder.build(grid,k,COARSE_STEP)
				if mesh==null:
					fault="actual source coarse mesh failed";return false
				var node:=MeshInstance3D.new();node.name="MeasuredCoarse_%d_%d"%[x,y];node.mesh=mesh
				if material!=null:node.material_override=material
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(node);coarse[k]=node
	stream_ready=true
	return sync_subject(Vector3(-12.0,grid.post(IrishSligoNativeGrid.LAUNCH_I,IrishSligoNativeGrid.LAUNCH_J),0.0),Vector3.ZERO)

func _wanted(p:Vector3,v:Vector3)->Array[Vector2i]:
	var center:=grid.key_at(p.x,p.z)
	var wanted:Array[Vector2i]=[]
	if center.x<0:return wanted
	for y in range(-1,2):
		for x in range(-1,2):
			var k:=center+Vector2i(x,y)
			if grid.has_key(k):wanted.append(k)
	# Prefetch additional source tiles in measured travel direction.
	# Not a force, camera path or claim of hitch-free runtime.
	if Vector2(v.x,v.z).length()>.5:
		for lead in [120.0,240.0,360.0]:
			var ahead:Vector3=p+Vector3(v.x,0.0,v.z).normalized()*float(lead)
			var key:=grid.key_at(ahead.x,ahead.z)
			if grid.has_key(key) and not wanted.has(key) and wanted.size()<MAX_FINE:wanted.append(key)
	return wanted

func _build_fine(k:Vector2i)->Node3D:
	var builder:=IrishSligoNativeMesh.new();var mesh:=builder.build(grid,k,1)
	if mesh==null:return null
	var shape:ConcavePolygonShape3D=mesh.create_trimesh_shape()
	if shape==null:return null
	# All vertices are already exact shared world positions. Each root and
	# body remain identity, avoiding per-tile affine rounding seams.
	var node:=Node3D.new();node.name="MeasuredFine_%d_%d"%[k.x,k.y]
	var body:=StaticBody3D.new();body.name="NativeTerrainCollision";body.collision_layer=1;body.collision_mask=0
	var collider:=CollisionShape3D.new();collider.shape=shape;body.add_child(collider);node.add_child(body)
	if visual_map:
		var visual:=MeshInstance3D.new();visual.name="NativeTerrainVisual";visual.mesh=mesh
		if material!=null:visual.material_override=material
		node.add_child(visual)
	return node
func sync_subject(p:Vector3,v:Vector3)->bool:
	if not stream_ready or not grid.loaded or not p.is_finite() or not v.is_finite() or not grid.contains_world(p.x,p.z):
		fault="source unavailable or explicit measured map boundary";return false
	var wanted:=_wanted(p,v)
	if wanted.is_empty() or wanted.size()>MAX_FINE:
		fault="source tile window invalid";return false
	# Prepare all new local shapes before any removal. No partial source
	# collision replacement if a hash or build fails.
	var pending:Dictionary={}
	for k in wanted:
		if fine.has(k):continue
		var node:=_build_fine(k)
		if node==null:
			for n in pending.values():n.free()
			stream_ready=false;fault="native measured tile build failed";return false
		pending[k]=node
	# Single synchronous safe-boundary commit; no intervening solver frame.
	for k in fine.keys():
		if wanted.has(k):continue
		var node:Node3D=fine[k]
		remove_child(node);node.free();fine.erase(k)
		if coarse.has(k):coarse[k].visible=true
	for k in pending:
		var node:Node3D=pending[k];add_child(node);fine[k]=node;fine_builds+=1
		if coarse.has(k):coarse[k].visible=false
	peak_fine=maxi(peak_fine,fine.size())
	return fine.size()<=MAX_FINE
func receipt()->Dictionary:
	return {"ready":stream_ready,"fault":fault,"fine":fine.size(),"peak_fine":peak_fine,"fine_builds":fine_builds,"coarse_visuals":coarse.size(),"recordless_native_only":true,"playable_qualified":false,"actual_source":grid.receipt() if is_instance_valid(grid) else {}}
