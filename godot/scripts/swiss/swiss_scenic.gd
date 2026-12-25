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
var triangle_count:=0
var visual_meshes:Array[MeshInstance3D]=[]
func configure(w:Node3D,render:=true)->void:
	source=w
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
func _add(v:Array[Vector3],n:Array[Vector3],p:Vector2)->void:
	v.append(Vector3(p.x,height(p.x,p.y),p.y));n.append(_normal(p))
func _section(rect:Rect2i)->ArrayMesh:
	var v:Array[Vector3]=[];var n:Array[Vector3]=[];var idx:=PackedInt32Array()
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p:Vector2=DEM.origin_m+Vector2(x,z)*STEP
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
