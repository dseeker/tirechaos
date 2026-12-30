class_name IrishSligoNativeMesh
extends RefCounted
## Native source lattice mesh. Fine collision and render use the identical
## 1-post diagonal. Coarse visual-only interiors sample original posts,
## full-resolution source boundaries remain identical between all LODs.
var grid:IrishSligoNativeGrid
var vertices:PackedVector3Array
var normals:PackedVector3Array
var uv:PackedVector2Array
var uv2:PackedVector2Array
var tangents:PackedFloat32Array
var indices:PackedInt32Array
func _reset()->void:
	vertices=PackedVector3Array();normals=PackedVector3Array();uv=PackedVector2Array();uv2=PackedVector2Array();tangents=PackedFloat32Array();indices=PackedInt32Array()
func _vertex(i:int,j:int)->int:
	var index:=vertices.size();var p:=grid.position_at_post(i,j)
	var n:=grid.normal_at_post(i,j)
	var tangent:Vector3=(Vector3.RIGHT-n*n.x).normalized()
	if tangent.length_squared()<.5:tangent=Vector3.FORWARD
	vertices.append(p);normals.append(n);uv.append(Vector2(p.x,p.z)/3.2)
	# Exact point-centre categorical raster coordinate for future shader.
	# No source photographs or material colours claimed by this mesh.
	uv2.append(Vector2((float(i)+.5)/IrishSligoNativeGrid.WIDTH,(float(j)+.5)/IrishSligoNativeGrid.HEIGHT))
	for t in [tangent.x,tangent.y,tangent.z,-1.0]:tangents.append(t)
	return index
func build(source:IrishSligoNativeGrid,k:Vector2i,step:=1)->ArrayMesh:
	grid=source;_reset()
	if not is_instance_valid(grid) or not grid.loaded or not grid.has_key(k) or step not in [1,2,4,8,16,20,40]:return null
	var ox:=k.x*IrishSligoNativeGrid.TILE;var oz:=k.y*IrishSligoNativeGrid.TILE
	if step==1:
		for j in IrishSligoNativeGrid.POSTS:
			for i in IrishSligoNativeGrid.POSTS:_vertex(ox+i,oz+j)
		for j in IrishSligoNativeGrid.TILE:
			for i in IrishSligoNativeGrid.TILE:
				var a:=j*IrishSligoNativeGrid.POSTS+i
				var b:=a+1;var c:=a+IrishSligoNativeGrid.POSTS;var d:=c+1
				# Same clockwise diagonal used in exact height interpolation.
				for idx in [a,b,c,b,d,c]:indices.append(idx)
	else:
		# Coarse visual cells use exact measured centre post and perimeter.
		# Refine only outer tile edges to every native post (no T-junction
		# against fine neighbour; no synthetic skirt, no physical face).
		var tile_size:=IrishSligoNativeGrid.TILE
		for j in range(0,tile_size,step):
			for i in range(0,tile_size,step):
				var top:=1 if j==0 else step
				var right:=1 if i+step==tile_size else step
				var bottom:=1 if j+step==tile_size else step
				var left:=1 if i==0 else step
				var edge:PackedInt32Array=PackedInt32Array()
				for x in range(i,i+step,top):edge.append(_vertex(ox+x,oz+j))
				for z in range(j,j+step,right):edge.append(_vertex(ox+i+step,oz+z))
				for x in range(i+step,i,-bottom):edge.append(_vertex(ox+x,oz+j+step))
				for z in range(j+step,j,-left):edge.append(_vertex(ox+i,oz+z))
				var center:=_vertex(ox+i+floori(float(step)*.5),oz+j+floori(float(step)*.5))
				for h in edge.size():
					indices.append(edge[h]);indices.append(edge[(h+1)%edge.size()]);indices.append(center)
	if not grid.loaded:return null
	for p in vertices:
		if not p.is_finite():return null
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_TANGENT]=tangents;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
