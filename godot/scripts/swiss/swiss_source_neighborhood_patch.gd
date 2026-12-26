extends RefCounted
## Detached native-source neighborhood loader/fixture. No stage integration,
## no network endpoint and no automatic source activation. Shared active
## source edges remain exact; feather only the outside neighborhood edge
## into the existing physical base. Render mesh and query use same triangles.
const SIZE:=160.0
const STEP:=.5
const CELLS:=320
const STRIDE:=321
const MAP_ORIGIN:=Vector2(-4960,-5280)
const FEATHER:=12.
const MAX_RESIDENT:=4
var source:Dictionary={}
var display:Dictionary={}
var meshes:Dictionary={}
var base:Resource
var source_paths:Dictionary={}
var exact_posts:=0
var outer_transition_posts:=0
var max_source_error_m:=0.
var max_outer_seam_error_m:=0.
var max_inner_seam_error_m:=0.
var ready:=false

func origin(k:Vector2i)->Vector2:return MAP_ORIGIN+Vector2(k)*SIZE
func key_at(p:Vector2)->Vector2i:return Vector2i(floori((p.x-MAP_ORIGIN.x)/SIZE),floori((p.y-MAP_ORIGIN.y)/SIZE))
func _edge(k:Vector2i,x:int,z:int)->float:
	var e:=FEATHER
	if not source.has(k+Vector2i(-1,0)):e=minf(e,float(x)*STEP)
	if not source.has(k+Vector2i(1,0)):e=minf(e,float(CELLS-x)*STEP)
	if not source.has(k+Vector2i(0,-1)):e=minf(e,float(z)*STEP)
	if not source.has(k+Vector2i(0,1)):e=minf(e,float(CELLS-z)*STEP)
	return e
func configure(base_resource:Resource,directory:String,manifest:Dictionary,pinned_catalog_sha:String)->bool:
	if ready or base_resource==null:return false
	if str(manifest.get("source_catalog_sha256",""))!=pinned_catalog_sha or pinned_catalog_sha.length()!=64:return false
	var rows:Array=manifest.get("microtile_results",[])
	if rows.is_empty() or rows.size()>MAX_RESIDENT:return false
	base=base_resource
	if base.origin_m!=MAP_ORIGIN or base.lv95_anchor!=Vector2(2780960,1190720) or not is_equal_approx(base.absolute_datum_m,1000.):return false
	for row in rows:
		var key:Vector2i=Vector2i(int(row.micro[0]),int(row.micro[1]))
		if key.x<0 or key.y<0 or key.x>=64 or key.y>=64 or source.has(key):return false
		if row.grid_shape!=[321.,321.] or float(row.native_dtm_gsd_m)!=STEP:return false
		var expected:=origin(key)
		if Vector2(row.world_origin_m[0],row.world_origin_m[1])!=expected:return false
		var filename:String=row.dtm_file
		if filename!="micro_%02d_%02d_dtm_50cm.bin"%[key.x,key.y]:return false
		var path:=directory.path_join(filename)
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=str(row.dtm_sha256):return false
		var raw:=FileAccess.get_file_as_bytes(path)
		if raw.size()!=STRIDE*STRIDE*4:return false
		var posts:=raw.to_float32_array()
		for value in posts:
			if not is_finite(value) or value< -1000. or value>5000.:return false
		source[key]=posts;source_paths[key]=path
	# All true source internal edges must match before building anything.
	for k in source:
		var a:PackedFloat32Array=source[k]
		for direction in [Vector2i(1,0),Vector2i(0,1)]:
			if not source.has(k+direction):continue
			var b:PackedFloat32Array=source[k+direction]
			for i in STRIDE:
				var va:float=a[i*STRIDE+CELLS] if direction.x==1 else a[CELLS*STRIDE+i]
				var vb:float=b[i*STRIDE] if direction.x==1 else b[i]
				if va!=vb:return false
	# Blend only actual exposed boundaries, keep shared source edges intact.
	for k in source:
		var raw:PackedFloat32Array=source[k]
		var grid:=raw.duplicate()
		var o:=origin(k)
		for z in STRIDE:
			for x in STRIDE:
				var i:=z*STRIDE+x;var edge:=_edge(k,x,z)
				if edge>=FEATHER:
					exact_posts+=1;max_source_error_m=maxf(max_source_error_m,absf(grid[i]-raw[i]));continue
				outer_transition_posts+=1
				var p:=o+Vector2(x,z)*STEP;var old:float=base.height(p.x,p.y)
				grid[i]=lerpf(old,raw[i],smoothstep(0.,FEATHER,edge))
				if edge==0.:max_outer_seam_error_m=maxf(max_outer_seam_error_m,absf(grid[i]-old))
		display[k]=grid
	# Both sides have the same shared source edge and outer corner weight.
	for k in display:
		var a:PackedFloat32Array=display[k]
		for direction in [Vector2i(1,0),Vector2i(0,1)]:
			if not display.has(k+direction):continue
			var b:PackedFloat32Array=display[k+direction]
			for i in STRIDE:
				var va:float=a[i*STRIDE+CELLS] if direction.x==1 else a[CELLS*STRIDE+i]
				var vb:float=b[i*STRIDE] if direction.x==1 else b[i]
				max_inner_seam_error_m=maxf(max_inner_seam_error_m,absf(va-vb))
	ready=max_inner_seam_error_m<.00015 and max_outer_seam_error_m<.00015
	return ready
func _cell(p:Vector2,k:Vector2i)->Vector4:
	var uv:Vector2=(p-origin(k))/STEP
	var x:=clampi(floori(uv.x),0,CELLS-1);var z:=clampi(floori(uv.y),0,CELLS-1)
	return Vector4(x,z,clampf(uv.x-float(x),0,1),clampf(uv.y-float(z),0,1))
func height(p:Vector2)->float:
	var k:=key_at(p)
	if not display.has(k):return base.height(p.x,p.y)
	var c:=_cell(p,k);var grid:PackedFloat32Array=display[k];var i:=int(c.y)*STRIDE+int(c.x)
	var a:=grid[i];var b:=grid[i+1];var d:=grid[i+STRIDE];var e:=grid[i+STRIDE+1]
	if c.z+c.w<=1.:return a+(b-a)*c.z+(d-a)*c.w
	return e+(d-e)*(1.-c.z)+(b-e)*(1.-c.w)
func normal(p:Vector2)->Vector3:
	var k:=key_at(p)
	if not display.has(k):return base.normal_at(p.x,p.y)
	var c:=_cell(p,k);var grid:PackedFloat32Array=display[k];var i:=int(c.y)*STRIDE+int(c.x)
	var a:=grid[i];var b:=grid[i+1];var d:=grid[i+STRIDE];var e:=grid[i+STRIDE+1]
	return Vector3(a-b,STEP,a-d).normalized() if c.z+c.w<=1. else Vector3(d-e,STEP,b-e).normalized()
func _post(k:Vector2i,x:int,z:int)->float:
	if x>=0 and x<=CELLS and z>=0 and z<=CELLS:return display[k][z*STRIDE+x]
	# Neighbor-grid sampling across exact common source edges. At the outer
	# edge, query the existing base rather than inventing a normal skirt.
	var p:=origin(k)+Vector2(x,z)*STEP
	var next:=key_at(p)
	if display.has(next):
		var uv:Vector2=(p-origin(next))/STEP
		return display[next][roundi(uv.y)*STRIDE+roundi(uv.x)]
	return base.height(p.x,p.y)
func build_mesh(k:Vector2i)->ArrayMesh:
	if not ready or not display.has(k):return null
	if meshes.has(k):return meshes[k]
	var grid:PackedFloat32Array=display[k]
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ix:=PackedInt32Array()
	v.resize(STRIDE*STRIDE);n.resize(v.size());ix.resize(CELLS*CELLS*6)
	for z in STRIDE:
		for x in STRIDE:
			var i:=z*STRIDE+x
			v[i]=Vector3(x*STEP,grid[i],z*STEP)
			n[i]=Vector3(_post(k,x-1,z)-_post(k,x+1,z),2.*STEP,_post(k,x,z-1)-_post(k,x,z+1)).normalized()
	for z in CELLS:
		for x in CELLS:
			var i:=z*STRIDE+x;var j:=(z*CELLS+x)*6
			ix[j]=i;ix[j+1]=i+1;ix[j+2]=i+STRIDE
			ix[j+3]=i+1;ix[j+4]=i+STRIDE+1;ix[j+5]=i+STRIDE
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	meshes[k]=mesh;return mesh
func snapshot()->Dictionary:
	return {"resident_source_microtiles":source.size(),"actual_native_source_posts":exact_posts,"outer_transition_posts":outer_transition_posts,"source_error_m":max_source_error_m,"external_base_seam_error_m":max_outer_seam_error_m,"interior_shared_seam_error_m":max_inner_seam_error_m,"built_meshes":meshes.size(),"triangles":meshes.size()*CELLS*CELLS*2,"ready":ready}
