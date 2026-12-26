class_name SwissScenic
extends Node3D
## Surrounding geographic ring, 30.72km square from adjacent real GLO30
## source. No replicated mountains, physics collision, or route changes.
const DEM=preload("res://assets/elevation/swiss/swiss_scenic_160m.res")
const GRID:=192
const INNER_LO:=64
const INNER_HI:=128
const STEP:=160.0
const MIN_WORLD:=Vector2(-4960,-5280)
const MAX_WORLD:=Vector2(5280,4960)
var source:Node3D
var exterior_patch:SwissExteriorSurveyPatch
var refined_ring:Node3D
const REFINED=preload("res://scripts/swiss/swiss_scenic_refinement.gd")
var exterior_replaced_cells:=0
var exterior_transition_cells:=0
var exterior_seam_vertices:Array[Vector3]=[]
var legacy_height_cache:Dictionary={}
var legacy_normal_cache:Dictionary={}
var triangle_count:=0
var visual_meshes:Array[MeshInstance3D]=[]
func configure(w:Node3D,render:=true,exterior:=false)->void:
	source=w
	if exterior:
		exterior_patch=SwissExteriorSurveyPatch.new();add_child(exterior_patch)
		if not exterior_patch.configure(self,render):
			exterior_patch.queue_free();exterior_patch=null
	if (WorldPreviewProfile.enabled("--swiss-scenic-40m") or "--swiss-last-light-slice" in OS.get_cmdline_user_args() or "--swiss-last-light-surface" in OS.get_cmdline_user_args() or preload("res://scripts/swiss/swiss_last_light_road_layout.gd").requested()) and not WebProfile.compatibility():
		refined_ring=REFINED.new();add_child(refined_ring)
		if refined_ring.configure(self,render):return
		refined_ring.queue_free();refined_ring=null
		push_warning("Swiss scenic 40m source unavailable/invalid; preserving existing 160m ring")
	if not render:return
	for rect in [Rect2i(0,0,GRID,INNER_LO),Rect2i(0,INNER_HI,GRID,GRID-INNER_HI),Rect2i(0,INNER_LO,INNER_LO,INNER_HI-INNER_LO),Rect2i(INNER_HI,INNER_LO,GRID-INNER_HI,INNER_HI-INNER_LO)]:
		var mesh:=_section(rect)
		var m:=MeshInstance3D.new();m.mesh=mesh;m.material_override=source.visual_material;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(m);visual_meshes.append(m)
func height(x:float,z:float)->float:
	var p:=Vector2(x,z);var nearest:=p.clamp(MIN_WORLD,MAX_WORLD)
	# A local boundary-only datum/survey correction; the physical map and
	# all elevations in the outside far terrain stay at true source scale.
	var raw:float=DEM.height(x,z)
	var gap:=p.distance_to(nearest)
	if gap>=640.0:return raw
	var offset:float=source.height(nearest.x,nearest.y)-DEM.height(nearest.x,nearest.y)
	return raw+offset*(1.0-smoothstep(0.0,640.0,gap))
func _normal(p:Vector2)->Vector3:
	if p.x>=MIN_WORLD.x and p.x<=MAX_WORLD.x and p.y>=MIN_WORLD.y and p.y<=MAX_WORLD.y:return source.normal_at(p.x,p.y)
	return Vector3(height(p.x-40,p.y)-height(p.x+40,p.y),80.0,height(p.x,p.y-40)-height(p.x,p.y+40)).normalized()
func _legacy_post_height(k:Vector2i)->float:
	if not legacy_height_cache.has(k):
		var p:Vector2=DEM.origin_m+Vector2(k)*STEP
		legacy_height_cache[k]=height(p.x,p.y)
	return legacy_height_cache[k]
func _legacy_post_normal(k:Vector2i)->Vector3:
	if not legacy_normal_cache.has(k):
		legacy_normal_cache[k]=_normal(DEM.origin_m+Vector2(k)*STEP)
	return legacy_normal_cache[k]
# Exact original regular coarse triangle interpolation. The optional exterior
# patch and its immediately adjacent cells are wholly beyond the existing
# inner-perimeter fan cells, so no altered physical or inner ring topology.
func legacy_rendered_ground(p:Vector2)->float:
	var uv:Vector2=(p-DEM.origin_m)/STEP;var k:=Vector2i(floori(uv.x),floori(uv.y))
	var u:=uv.x-float(k.x);var v:=uv.y-float(k.y)
	var a:=_legacy_post_height(k);var b:=_legacy_post_height(k+Vector2i(1,0));var c:=_legacy_post_height(k+Vector2i(0,1));var d:=_legacy_post_height(k+Vector2i.ONE)
	return a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)
func legacy_rendered_normal(p:Vector2)->Vector3:
	var uv:Vector2=(p-DEM.origin_m)/STEP;var k:=Vector2i(floori(uv.x),floori(uv.y))
	var u:=uv.x-float(k.x);var v:=uv.y-float(k.y)
	var a:=_legacy_post_normal(k);var b:=_legacy_post_normal(k+Vector2i(1,0));var c:=_legacy_post_normal(k+Vector2i(0,1));var d:=_legacy_post_normal(k+Vector2i.ONE)
	return (a+(b-a)*u+(c-a)*v if u+v<=1. else d+(c-d)*(1.-u)+(b-d)*(1.-v)).normalized()
func exterior_rendered_ground(p:Vector2)->float:
	if is_instance_valid(exterior_patch) and exterior_patch.data_ready and exterior_patch.contains(p):return exterior_patch.height_at(p)
	if is_instance_valid(refined_ring) and refined_ring.data_ready:return refined_ring.rendered_ground(p)
	return legacy_rendered_ground(p)
func _legacy_triangle(v:Array[Vector3],n:Array[Vector3],idx:PackedInt32Array,a:Vector2,b:Vector2,c:Vector2)->void:
	for p in [a,b,c]:
		idx.append(v.size());v.append(Vector3(p.x,legacy_rendered_ground(p),p.y));n.append(legacy_rendered_normal(p))
func _edge_subdivide(v:Array[Vector3],n:Array[Vector3],idx:PackedInt32Array,a:Vector2,b:Vector2,opposite:Vector2)->void:
	# Subdivide ONLY the original triangle edge; all inserted triangles remain
	# in that original exact plane, no modified exterior terrain beyond patch.
	for i in 16:
		var p:=a.lerp(b,float(i)/16.);var q:=a.lerp(b,float(i+1)/16.)
		exterior_seam_vertices.append(Vector3(p.x,legacy_rendered_ground(p),p.y))
		_legacy_triangle(v,n,idx,p,q,opposite)
	exterior_seam_vertices.append(Vector3(b.x,legacy_rendered_ground(b),b.y))
func _exterior_transition_side(p:Vector2)->int:
	if not is_instance_valid(exterior_patch) or not exterior_patch.data_ready:return -1
	var lo:=SwissExteriorSurveyPatch.ORIGIN;var hi:=SwissExteriorSurveyPatch.END
	if is_equal_approx(p.y,hi.y) and p.x>=lo.x and p.x<hi.x:return 0 # top edge
	if is_equal_approx(p.x+STEP,lo.x) and p.y>=lo.y and p.y<hi.y:return 1 # right edge
	if is_equal_approx(p.y+STEP,lo.y) and p.x>=lo.x and p.x<hi.x:return 2 # bottom edge
	if is_equal_approx(p.x,hi.x) and p.y>=lo.y and p.y<hi.y:return 3 # left edge
	return -1
func _exterior_transition(v:Array[Vector3],n:Array[Vector3],idx:PackedInt32Array,p:Vector2,side:int)->void:
	var a:=p;var b:=p+Vector2(STEP,0);var c:=p+Vector2(0,STEP);var d:=p+Vector2.ONE*STEP
	match side:
		0:_edge_subdivide(v,n,idx,a,b,c);_legacy_triangle(v,n,idx,b,d,c)
		1:_legacy_triangle(v,n,idx,a,b,c);_edge_subdivide(v,n,idx,b,d,c)
		2:_legacy_triangle(v,n,idx,a,b,c);_edge_subdivide(v,n,idx,d,c,b)
		3:_edge_subdivide(v,n,idx,c,a,b);_legacy_triangle(v,n,idx,b,d,c)
	exterior_transition_cells+=1
func _add(v:Array[Vector3],n:Array[Vector3],p:Vector2)->void:
	v.append(Vector3(p.x,height(p.x,p.y),p.y));n.append(_normal(p))
func _section(rect:Rect2i)->ArrayMesh:
	var v:Array[Vector3]=[];var n:Array[Vector3]=[];var idx:=PackedInt32Array()
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p:Vector2=DEM.origin_m+Vector2(x,z)*STEP
			if is_instance_valid(exterior_patch) and exterior_patch.data_ready and exterior_patch.contains_cell(p):
				exterior_replaced_cells+=1;continue
			var transition:=_exterior_transition_side(p)
			if transition>=0:
				_exterior_transition(v,n,idx,p,transition);continue
			var top:=10 if z==INNER_HI and x>=INNER_LO and x<INNER_HI else 160
			var right:=10 if x==INNER_LO-1 and z>=INNER_LO and z<INNER_HI else 160
			var bottom:=10 if z==INNER_LO-1 and x>=INNER_LO and x<INNER_HI else 160
			var left:=10 if x==INNER_HI and z>=INNER_LO and z<INNER_HI else 160
			var base:=v.size()
			if top==160 and right==160 and bottom==160 and left==160:
				for q in [p,p+Vector2(STEP,0),p+Vector2(0,STEP),p+Vector2.ONE*STEP]:_add(v,n,q)
				for i in [0,1,2,1,3,2]:idx.append(base+i)
			else:
				# Every inner perimeter 10m post matches exact Swiss surveyed
				# edge to the neighboring fine/coarse terrain, no seam skirt.
				var ring:Array[Vector2]=[]
				for u in range(0,160,top):ring.append(p+Vector2(u,0))
				for u in range(0,160,right):ring.append(p+Vector2(STEP,u))
				for u in range(0,160,bottom):ring.append(p+Vector2(STEP-u,STEP))
				for u in range(0,160,left):ring.append(p+Vector2(0,STEP-u))
				_add(v,n,p+Vector2.ONE*STEP*.5)
				for q in ring:_add(v,n,q)
				for i in ring.size():idx.append(base);idx.append(base+1+i);idx.append(base+1+(i+1)%ring.size())
	triangle_count+=idx.size()/3
	var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=PackedVector3Array(v);a[Mesh.ARRAY_NORMAL]=PackedVector3Array(n);a[Mesh.ARRAY_INDEX]=idx
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
