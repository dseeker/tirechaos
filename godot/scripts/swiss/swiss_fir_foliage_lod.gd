class_name SwissFirFoliageLOD
extends RefCounted
## Real licensed original fir source with disconnected photographed needle
## islands. Generic mesh simplification removed all visible foliage. Retain
## complete source triangle islands and real normals/UV/materials, stratified
## by measured height, azimuth and radial silhouette, compact selected data.
const ROOT:=Vector3(5.006950,0.0,.003843)
static var cache:Dictionary={}
static func _root(parent:PackedInt32Array,i:int)->int:
	var q:=i
	while parent[q]!=q:q=parent[q]
	while parent[i]!=i:
		var n:=parent[i];parent[i]=q;i=n
	return q
static func _join(parent:PackedInt32Array,a:int,b:int)->void:
	var x:=_root(parent,a);var y:=_root(parent,b)
	if x==y:return
	if x<y:parent[y]=x
	else:parent[x]=y
static func _hash(i:int)->float:return float(posmod(i*19349663+73856093,2147483647))/2147483647.
static func _component_data(a:Array)->Dictionary:
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var parent:=PackedInt32Array();parent.resize(v.size())
	for i in v.size():parent[i]=i
	for i in range(0,ids.size(),3):
		_join(parent,ids[i],ids[i+1]);_join(parent,ids[i],ids[i+2])
	# Explicit compact root IDs, actual source centroids of whole islands.
	var roots:=PackedInt32Array();roots.resize(v.size())
	var sums:=PackedVector3Array();sums.resize(v.size())
	var count:=PackedInt32Array();count.resize(v.size())
	for i in v.size():
		var r:=_root(parent,i);roots[i]=r;sums[r]+=v[i];count[r]+=1
	var centers:=PackedVector3Array();centers.resize(v.size())
	var bins:Dictionary={}
	var island_count:=0
	for r in v.size():
		if count[r]<=0:continue
		island_count+=1
		var c:=sums[r]/float(count[r]);centers[r]=c
		var d:=c-ROOT
		var az:=posmod(floori((atan2(d.x,-d.z)+PI)*16./TAU),16)
		var key:=Vector3i(floori(d.y/.32),az,floori(Vector2(d.x,d.z).length()/.31))
		if not bins.has(key) or _hash(r)<_hash(int(bins[key])):bins[key]=r
	var guaranteed:=PackedByteArray();guaranteed.resize(v.size())
	for r in bins.values():guaranteed[int(r)]=1
	return {"roots":roots,"centers":centers,"counts":count,"guaranteed":guaranteed,"islands":island_count,"bins":bins.size()}
static func _subset(a:Array,data:Dictionary,ratio:float,grow:float,max_grow:float)->Dictionary:
	var original:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var has_t:bool=a[Mesh.ARRAY_TANGENT]!=null and a[Mesh.ARRAY_TANGENT].size()==v.size()*4
	var ot:PackedFloat32Array=a[Mesh.ARRAY_TANGENT] if has_t else PackedFloat32Array()
	var roots:PackedInt32Array=data.roots;var centers:PackedVector3Array=data.centers;var guaranteed:PackedByteArray=data.guaranteed
	var keep:=PackedByteArray();keep.resize(v.size());var island_count:=0
	for r in v.size():
		if data.counts[r]>0 and (guaranteed[r] or _hash(r)<ratio):
			keep[r]=1;island_count+=1
	var map:=PackedInt32Array();map.resize(v.size());map.fill(-1)
	var nv:=PackedVector3Array();var nn:=PackedVector3Array();var nu:=PackedVector2Array();var nt:=PackedFloat32Array();var idx:=PackedInt32Array()
	for i in range(0,original.size(),3):
		var r:=roots[original[i]]
		if not keep[r]:continue
		for e in 3:
			var old:=original[i+e]
			if map[old]<0:
				map[old]=nv.size()
				var displacement:=v[old]-centers[r]
				# Slightly enlarge selected tiny original foliage islands to
				# recover projected coverage, limiting offset to centimetres.
				displacement*=minf(grow-1.0,max_grow/maxf(.0001,displacement.length()))
				nv.append(v[old]+displacement);nn.append(n[old]);nu.append(uv[old])
				if has_t:
					for j in 4:nt.append(ot[old*4+j])
			idx.append(map[old])
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=nv;arr[Mesh.ARRAY_NORMAL]=nn;arr[Mesh.ARRAY_TEX_UV]=nu;arr[Mesh.ARRAY_INDEX]=idx
	if has_t:arr[Mesh.ARRAY_TANGENT]=nt
	return {"arrays":arr,"islands":island_count,"triangles":idx.size()/3}
static func _combine(source:Mesh,branches:Mesh,leaves:Dictionary,foliage:int)->ArrayMesh:
	var result:=ArrayMesh.new()
	for i in source.get_surface_count():
		var a:Array=leaves.arrays if i==foliage else branches.surface_get_arrays(i)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.surface_set_material(i,source.surface_get_material(i))
		result.surface_set_name(i,source.surface_get_name(i))
	return result
static func create(source:Mesh,compatibility:bool,web:=false)->Dictionary:
	var key:=str(source.get_instance_id())+":"+str(compatibility)+":"+str(web)
	if cache.has(key):return cache[key]
	var foliage:=-1
	for i in source.get_surface_count():
		if "twigs" in source.surface_get_name(i):foliage=i;break
	if foliage<0:return {}
	var a:=source.surface_get_arrays(foliage)
	var data:=_component_data(a)
	var near:=_subset(a,data,.20 if web else (.38 if compatibility else .46),1.27,.035)
	var mid:=_subset(a,data,.08 if web else (.13 if compatibility else .17),1.48,.06)
	var branches_near:=WebProfile.reduced_mesh(source,1800 if compatibility else 3000)
	var branches_mid:=WebProfile.reduced_mesh(source,300)
	var result:Dictionary={"near":_combine(source,branches_near,near,foliage),"mid":_combine(source,branches_mid,mid,foliage),"source_leaf_triangles":a[Mesh.ARRAY_INDEX].size()/3,"source_islands":data.islands,"silhouette_bins":data.bins,"near_leaf_triangles":near.triangles,"near_islands":near.islands,"mid_leaf_triangles":mid.triangles,"mid_islands":mid.islands}
	cache[key]=result
	return result
