extends Node3D
## Optional native render-only projected-size LOD using the authoritative
## full SwissALTI3D 2m national residuals. Replaces only existing visual
## MeshInstance3D meshes; physical source cache, bodies, world queries and
## gameplay never read this independent render cache.
const BUDGET:=200000
const NEAR_BUDGET:=120000
const MEDIUM_BUDGET:=80000
const MAX_MESHES:=32
const MAX_CACHE:=6
const POLL_SECONDS:=.20
const ORIGIN:=Vector2(-4960,-5280)
const WORLD_CHUNKS:=16
const CHUNK:=640
const MICRO:=160
const RAW_BYTES:=321*321*2
var world:Node3D
var archive_rows:Dictionary={}
var cache:Dictionary={}
var cache_order:Array[Vector2i]=[]
var applied:Dictionary={}
var requested:Dictionary={}
var elapsed:=POLL_SECONDS
var actual_triangles:=0
var peak_triangles:=0
var peak_cache:=0
var builds:=0
var source_reads:=0
var max_seam_error_m:=0.
var max_source_error_m:=0.
var source_posts:=0
var last_pending:=0

func configure(terrain:Node3D)->bool:
	world=terrain
	if OS.has_feature("web") or world.survey_detail==null or not world.survey_detail.full_coverage_enabled:return false
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(SwissSurveyDetail.FULL_MANIFEST))
	if not m is Dictionary or FileAccess.get_sha256(SwissSurveyDetail.FULL_MANIFEST)!=SwissSurveyDetail.FULL_MANIFEST_SHA:return false
	for row:Dictionary in m.chunks:archive_rows[Vector2i(int(row.key[0]),int(row.key[1]))]=row
	return archive_rows.size()==256
func _process(delta:float)->void:
	elapsed+=delta
	var camera:=get_viewport().get_camera_3d()
	if camera!=null and elapsed>=POLL_SECONDS:
		elapsed=0.;sync_view(camera,false)
func _live(node:Variant)->bool:return is_instance_valid(node) and not node.is_queued_for_deletion() and is_instance_valid(node.get_parent()) and not node.get_parent().is_queued_for_deletion()
func _micro_mesh(micro:Vector2i)->MeshInstance3D:
	if not world.detail_patch_nodes.has(micro):return null
	var patch:Node3D=world.detail_patch_nodes[micro]
	if not _live(patch):return null
	for child in patch.get_children():
		if child is MeshInstance3D:return child
	return null
func _candidate(cam:Camera3D,origin:Vector2,size:int,chunk:Vector2i,micro:Vector2i,node:MeshInstance3D,focal:float)->Dictionary:
	if not _live(node):return {}
	var p:=origin+Vector2.ONE*size*.5
	var center:=Vector3(p.x,world._base_height(p.x,p.y),p.y)
	var ray:=center-cam.global_position;var distance:=maxf(10.,ray.length());var direction:Vector3=-cam.global_basis.z
	# Conservative frustum expansion for the tile radius. Never selects a
	# tiny unseen tile solely because a tire is in its vicinity.
	var radius:=float(size)*.8
	var depth:=direction.dot(ray)
	if distance>3600.+radius or depth< -radius:return {}
	var width_px:=float(size)*focal/distance
	if width_px<24.:return {}
	var visible:=cam.is_position_in_frustum(center)
	if not visible:
		for offset in [Vector2(0,0),Vector2(size,0),Vector2(0,size),Vector2.ONE*size]:
			var q:Vector2=origin+offset
			if cam.is_position_in_frustum(Vector3(q.x,world._base_height(q.x,q.y),q.y)):visible=true;break
	if not visible and distance>radius*1.6:return {}
	var step:=8 if size==CHUNK else (2 if distance<250. or width_px>=150. else 4)
	var row:Dictionary=archive_rows[chunk];var quant:Dictionary=row.absolute_residual_quantiles_m
	var projected_error:=float(quant.get("0.99",quant.get("0.95",0.)))*focal/distance
	var cells:=size/step
	# Real perimeter fans include the old 10m edge vertices; this conservative
	# estimate exceeds actual triangles even for non-commensurate 8m grids.
	var cost:=cells*cells*2+8*cells
	var score:float=maxf(projected_error,width_px*.025)/sqrt(float(cost))
	var id:=node.get_instance_id()
	if applied.has(id) and applied[id].step==step:score*=1.14 # mild residency hysteresis
	return {"id":id,"node":node,"origin":origin,"size":size,"chunk":chunk,"micro":micro,"step":step,"cost":cost,"score":score,"screen_px":width_px,"projected_error_px":projected_error}
func sync_view(camera:Camera3D,immediate:=false)->void:
	if archive_rows.size()!=256 or not is_instance_valid(camera):return
	var vfov:float=camera.fov
	if camera.attributes is CameraAttributesPhysical:vfov=(camera.attributes as CameraAttributesPhysical).get_fov()
	var focal:=maxf(float(camera.get_viewport().get_visible_rect().size.y),270.)/(2.*tan(deg_to_rad(vfov*.5)))
	var candidates:Array[Dictionary]=[]
	for k:Vector2i in world.coarse:
		if world.fine.has(k):continue
		var c:=_candidate(camera,ORIGIN+Vector2(k)*CHUNK,CHUNK,k,Vector2i(-1,-1),world.coarse[k],focal)
		if not c.is_empty():candidates.append(c)
	for micro:Vector2i in world.detail_patch_nodes:
		if world.survey_detail.active.has(micro):continue
		var k:Vector2i=world.survey_detail.chunk_at(micro)
		var c:=_candidate(camera,ORIGIN+Vector2(micro)*MICRO,MICRO,k,micro,_micro_mesh(micro),focal)
		if not c.is_empty():candidates.append(c)
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.score>b.score if not is_equal_approx(a.score,b.score) else a.id<b.id)
	var wanted:Dictionary={};var planned:=0;var near_planned:=0;var medium_planned:=0;var near_count:=0
	for c in candidates:
		if wanted.size()>=MAX_MESHES:break
		if planned+int(c.cost)>BUDGET:continue
		if int(c.size)==MICRO:
			if near_planned+int(c.cost)>NEAR_BUDGET or near_count>=24:continue
			near_planned+=int(c.cost);near_count+=1
		else:
			if medium_planned+int(c.cost)>MEDIUM_BUDGET:continue
			medium_planned+=int(c.cost)
		wanted[c.id]=c;planned+=int(c.cost)
	for id in applied.keys():
		if not wanted.has(id) or wanted[id].step!=applied[id].step or not _live(applied[id].node):_restore(id)
	requested=wanted
	var uploads:=0;last_pending=0
	for id in wanted:
		if applied.has(id):continue
		if not immediate and uploads>=2:last_pending+=1;continue
		var c:Dictionary=wanted[id]
		if not _live(c.node):continue
		if c.size==MICRO and world.survey_detail.active.has(c.micro):continue
		var data:=_source(c.chunk)
		if data.is_empty():continue
		var mesh:=_build_mesh(c,data)
		var count:int=mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
		if actual_triangles+count>BUDGET:continue
		var node:MeshInstance3D=c.node
		applied[id]={"node":node,"original":node.mesh,"mesh":mesh,"triangles":count,"step":c.step,"micro":c.micro,"chunk":c.chunk,"size":c.size,"screen_px":c.screen_px}
		node.mesh=mesh;actual_triangles+=count;peak_triangles=maxi(peak_triangles,actual_triangles);builds+=1;uploads+=1
func _restore(id:int)->void:
	var old:Dictionary=applied[id];var node:Variant=old.node
	if _live(node) and node.mesh==old.mesh:node.mesh=old.original
	actual_triangles-=int(old.triangles);applied.erase(id)
func _exit_tree()->void:
	for id in applied.keys():_restore(id)
func _source(k:Vector2i)->PackedByteArray:
	if cache.has(k):cache_order.erase(k);cache_order.append(k);return cache[k]
	var path:String=world.survey_detail._path(k);var row:Dictionary=archive_rows[k]
	if FileAccess.get_sha256(path)!=str(row.packed_sha256):return PackedByteArray()
	var raw:=FileAccess.get_file_as_bytes(path).decompress(RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=RAW_BYTES:return PackedByteArray()
	while cache_order.size()>=MAX_CACHE:cache.erase(cache_order.pop_front())
	cache[k]=raw;cache_order.append(k);source_reads+=1;peak_cache=maxi(peak_cache,cache.size());return raw
func _weight(p:Vector2,origin:Vector2,size:int)->float:
	# Preserve eventual physical microtile seams and authored ponds exactly;
	# the manager never calls/activates SwissSurveyDetail's streaming cache.
	var q:=p-origin;var boundary:=minf(minf(q.x,size-q.x),minf(q.y,size-q.y))
	var micro:Vector2=Vector2(fposmod(p.x-ORIGIN.x,MICRO),fposmod(p.y-ORIGIN.y,MICRO))
	var edge:=minf(minf(micro.x,MICRO-micro.x),minf(micro.y,MICRO-micro.y))
	var weight:=smoothstep(0.,8.,minf(boundary,edge))
	for pond:Dictionary in world.ponds:weight*=smoothstep(float(pond.radius)*1.05,float(pond.radius)+18.,p.distance_to(pond.center))
	return weight
func _height(p:Vector2,c:Dictionary,raw:PackedByteArray)->float:
	var base:float=world._base_height(p.x,p.y);var w:=_weight(p,c.origin,c.size)
	if w<=0.:return base
	var g:Vector2=(p-ORIGIN-Vector2(c.chunk)*CHUNK)/2.
	var x:=clampi(roundi(g.x),0,320);var z:=clampi(roundi(g.y),0,320)
	var residual:=float(raw.decode_s16((z*321+x)*2))*.01
	var source:=base+residual*w
	if is_equal_approx(w,1.):
		source_posts+=1
		max_source_error_m=maxf(max_source_error_m,absf(source-(base+residual)))
	return source
func _boundary(c:Dictionary,p:Vector2)->bool:
	var q:=p-Vector2(c.origin)
	return is_equal_approx(q.x,0.) or is_equal_approx(q.y,0.) or is_equal_approx(q.x,float(c.size)) or is_equal_approx(q.y,float(c.size))
func _edge_interiors(a:float,b:float)->Array[float]:
	var values:Array[float]=[];var lo:=minf(a,b);var hi:=maxf(a,b)
	var start:float=(floorf(lo/10.)+1.)*10.
	while start<hi-.0001:values.append(start);start+=10.
	if a>b:values.reverse()
	return values
func _edge_points(x:int,z:int,step:int,size:int)->Array[Vector2]:
	var p:=Vector2(x,z);var b:=p+Vector2(step,0);var c:=p+Vector2.ONE*step;var d:=p+Vector2(0,step)
	var points:Array[Vector2]=[p]
	if z==0:
		for q in _edge_interiors(p.x,b.x):points.append(Vector2(q,p.y))
	points.append(b)
	if x+step==size:
		for q in _edge_interiors(b.y,c.y):points.append(Vector2(c.x,q))
	points.append(c)
	if z+step==size:
		for q in _edge_interiors(c.x,d.x):points.append(Vector2(q,c.y))
	points.append(d)
	if x==0:
		for q in _edge_interiors(d.y,p.y):points.append(Vector2(p.x,q))
	return points
func _build_mesh(c:Dictionary,raw:PackedByteArray)->ArrayMesh:
	var step:int=c.step;var size:int=c.size;var cells:=size/step;var stride:=cells+1;var origin:Vector2=c.origin
	var heights:=PackedFloat32Array();heights.resize(stride*stride)
	for z in stride:
		for x in stride:heights[z*stride+x]=_height(origin+Vector2(x,z)*step,c,raw)
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var idx:=PackedInt32Array()
	for z in stride:
		for x in stride:
			var q:=Vector2(x,z)*step;var p:=origin+q;var k:=z*stride+x;var h:float=heights[k]
			vertices.append(Vector3(q.x,h,q.y))
			if _boundary(c,p):
				normals.append(world._base_visual_normal(p));max_seam_error_m=maxf(max_seam_error_m,absf(h-world._base_height(p.x,p.y)))
			else:
				var n:=Vector3(heights[k-1]-heights[k+1],2.*step,heights[k-stride]-heights[k+stride]).normalized()
				var w:=_weight(p,origin,size)
				normals.append(n if w>=.999 else world._base_visual_normal(p).lerp(n,w).normalized())
	for z in cells:
		for x in cells:
			var k:=z*stride+x
			if x>0 and z>0 and x<cells-1 and z<cells-1:
				idx.append_array(PackedInt32Array([k,k+1,k+stride,k+1,k+stride+1,k+stride]));continue
			# Every previous 10m edge post is retained exactly, even when
			# 2/4/8m source spacing doesn't divide the original edge spacing.
			var points:=_edge_points(x*step,z*step,step,size);var center:=Vector2(x*step,z*step)+Vector2.ONE*step*.5
			var base:=vertices.size();var mid:Vector2=origin+center
			# At a fan center use the original sampled plane's exact midpoint;
			# no off-grid rounding of a true source residual is introduced.
			var mh:float=(heights[k+1]+heights[k+stride])*.5
			vertices.append(Vector3(center.x,mh,center.y));normals.append(world._base_visual_normal(mid))
			for q in points:
				var p:=origin+q;var h:float
				if _boundary(c,p):h=world._base_height(p.x,p.y);max_seam_error_m=maxf(max_seam_error_m,absf(h-world._base_height(p.x,p.y)))
				else:h=heights[roundi(q.y/step)*stride+roundi(q.x/step)]
				vertices.append(Vector3(q.x,h,q.y));normals.append(world._base_visual_normal(p))
			for i in points.size():idx.append(base);idx.append(base+1+i);idx.append(base+1+(i+1)%points.size())
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func snapshot()->Dictionary:
	var tiers:Dictionary={"2m":0,"4m":0,"8m":0}
	for a:Dictionary in applied.values():tiers["%dm"%a.step]+=1
	return {"enabled":archive_rows.size()==256,"render_meshes":applied.size(),"triangles":actual_triangles,"peak_triangles":peak_triangles,"budget":BUDGET,"tiers":tiers,"source_reads":source_reads,"cached_source_chunks":cache.size(),"peak_cache":peak_cache,"max_cache":MAX_CACHE,"builds":builds,"source_exact_vertices":source_posts,"max_source_error_m":max_source_error_m,"max_base_seam_error_m":max_seam_error_m,"pending":last_pending,"physics_cache_mutation":false}
