extends SceneTree
# Detached native mesh test uses the exact production HighlandSurveyField
# and original measured source height method. No gameplay or physics claims.
class SourceView extends RefCounted:
	var field:=HighlandSurveyField.new()
	var minimum:=Vector2(-1280.,-1600.)
	func height(x:float,z:float)->float:
		return field.absolute_height(x,z)-float(field.manifest.datum_offset_m)
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,msg:String)->void:
	checks+=1;bad+=int(not v)
	print(("PASS " if v else "FAIL ")+msg)
func original_mesh(p:SourceView,k:Vector2i,spacing:int)->ArrayMesh:
	var origin:=p.minimum+Vector2(k)*160.
	var cells:=int(160/spacing)
	var stride:=cells+1
	var vertices:=PackedVector3Array()
	var ix:=PackedInt32Array()
	for i in stride:
		for j in stride:
			var q:=Vector2(i*spacing,j*spacing)
			vertices.append(Vector3(q.x,p.height(origin.x+q.x,origin.y+q.y),q.y))
	for i in cells:
		for j in cells:
			var a:=i*stride+j
			var b:=a+stride
			ix.append_array(PackedInt32Array([a,b,a+1,b,b+1,a+1]))
	var ar:=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=vertices
	ar[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	return mesh
func sample_original(mesh:ArrayMesh,q:Vector2,spacing:int)->float:
	var cells:=int(160/spacing)
	var i:=mini(cells-1,floori(q.x/spacing))
	var j:=mini(cells-1,floori(q.y/spacing))
	var f:=q.x/spacing-i
	var g:=q.y/spacing-j
	var arrays:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var stride:=cells+1
	var aa:=v[i*stride+j].y
	var bb:=v[(i+1)*stride+j].y
	var cc:=v[i*stride+j+1].y
	var dd:=v[(i+1)*stride+j+1].y
	return aa+(bb-aa)*f+(cc-aa)*g if f+g<=1. else dd+(cc-dd)*(1.-f)+(bb-dd)*(1.-g)
func area(mesh:ArrayMesh)->float:
	var ar:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
	var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	var result:=0.
	for i in range(0,ix.size(),3):
		var a:=v[ix[i]]
		var b:=v[ix[i+1]]
		var c:=v[ix[i+2]]
		var projected:=Vector2(b.x-a.x,b.z-a.z).cross(Vector2(c.x-a.x,c.z-a.z))
		if projected<=0.:return -1.
		result+=projected*.5
	return result
func run()->void:
	var p:=SourceView.new()
	check(p.field.initialize(),"actual original production DTM decoded and Float32 bit hash verified")
	if not p.field.values.size()>0:quit(2);return
	var cliff:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/elevation/highland_observed_cliff_lod.json"))
	var spacing:Dictionary={}
	for row in cliff.rows:spacing[Vector2i(int(row.tile[0]),int(row.tile[1]))]=int(row.spacing_m)
	var helper:=HighlandCanopyRootRelief.new()
	check(helper.configure(p,spacing),"exact pinned source root visual relief plan with original measured source field")
	if helper.tiles.size()!=25:quit(3);return
	var areas_ok:=true
	var meshes_ok:=true
	var max_area_error:=0.
	for k in helper.tiles:
		var mesh:=helper.build(k,int(spacing[k]))
		if mesh==null:
			meshes_ok=false
			continue
		var projected_area:=area(mesh)
		max_area_error=maxf(max_area_error,absf(projected_area-25600.))
		areas_ok=areas_ok and absf(projected_area-25600.)<.08
	check(meshes_ok and helper.actual_meshes==25 and helper.added_triangles==26731,"actual all25 native source mesh replacements exact triangle accounting")
	check(areas_ok,"actual every triangle consistent winding and full projected source tile area no holes or overlaps")
	check(helper.max_perimeter_error<.0002 and helper.max_shared_vertex_error<.0002,"actual original tile perimeter and shared indexed edge continuity")
	var originals:Dictionary={}
	var errors:Array[float]=[]
	var old_errors:Array[float]=[]
	var expected_error:=0.
	var max_root_error:=0.
	for row in helper.plan.roots:
		var k:=Vector2i(int(row.tile[0]),int(row.tile[1]))
		if not originals.has(k):originals[k]=original_mesh(p,k,int(spacing[k]))
		var q:=Vector2(float(row.world_xz[0]),float(row.world_xz[1]))-(p.minimum+Vector2(k)*160.)
		var old:=sample_original(originals[k],q,int(spacing[k]))
		var new:float=helper.samples.get(row.id,old)
		var src:=p.height(q.x+p.minimum.x+k.x*160.,q.y+p.minimum.y+k.y*160.)
		var err:=absf(new-src)
		if not is_finite(new):
			bad+=1
			continue
		max_root_error=maxf(max_root_error,err)
		expected_error=maxf(expected_error,absf(new-float(row.new_visual_y)))
		errors.append(err)
		old_errors.append(absf(old-src))
	errors.sort()
	old_errors.sort()
	var p95:=errors[floori((errors.size()-1)*.95)]
	var op95:=old_errors[floori((old_errors.size()-1)*.95)]
	check(errors.size()==398 and expected_error<.002 and max_root_error<.19 and p95<.09,"all398 actual native source visual root heights measured on actual mesh; source plan reproduced")
	print("HIGHLAND ROOT RELIEF ACTUAL ",JSON.stringify({"metrics":helper.snapshot(),"actual_old_p95_m":op95,"actual_candidate_p95_m":p95,"actual_max_root_error_m":max_root_error,"max_native_plan_prediction_error_m":expected_error,"max_projected_tile_area_error_m2":max_area_error,"source_roots":errors.size(),"actual_original_mesh_tiles":originals.size()}))
	print("HIGHLAND ROOT RELIEF QA ",checks-bad,"/",checks)
	quit(bad)
