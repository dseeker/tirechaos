extends SceneTree
# Visual geometry is bounded to the unchanged physical slab envelope and
# varies deterministically without using the physical random generator.
const Snow=preload("res://scripts/everest_snow_avalanche.gd")
func _initialize()->void:
	var size:=Vector3(.60,.25,.68)
	var a:=Snow._snow_slab_visual(size,1924)
	var b:=Snow._snow_slab_visual(size,1924)
	var c:=Snow._snow_slab_visual(size,1988)
	var av:PackedVector3Array=a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bv:PackedVector3Array=b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cv:PackedVector3Array=c.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var tan:PackedFloat32Array=a.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
	var good:=av==bv and av!=cv and av.size()>200 and n.size()==av.size() and tan.size()==av.size()*4
	for p in av:
		if not p.is_finite() or absf(p.x)>size.x*.516 or absf(p.y)>size.y*.516 or absf(p.z)>size.z*.516:good=false
	for v in n:
		if not v.is_finite() or absf(v.length()-1.0)>.001:good=false
	print(("PASS " if good else "FAIL ")+"deterministic distinct textured snow slab geometry inside physical envelope, vertices ",av.size())
	quit(0 if good else 1)
