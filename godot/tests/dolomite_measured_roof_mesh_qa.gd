extends SceneTree
# Original real mapped footprints, source elevations, imported architecture
# and confidence-filtered coarse DSM data. No whole-world allocation.
const PATH:="res://assets/elevation/dolomite_survey_settlement/"
const DTM:="res://assets/elevation/dolomite_survey/manifest.json"
var passed:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:
		passed+=1;print("PASS ",label)
	else:
		failed+=1;printerr("FAIL ",label)
func mesh_vertices(mesh:Mesh)->Dictionary:
	var v:Dictionary={}
	for i in mesh.get_surface_count():
		for p in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:v[p]=true
	return v
func make_building(art:DolomiteMappedArchitecture,record:Dictionary,poly:PackedVector2Array,heights:PackedFloat32Array,ridge:Vector2,hint:Dictionary={}) -> Dictionary:
	var body:=StaticBody3D.new();root.add_child(body)
	var result:=art.build(body,poly,heights,ridge,int(record.id),str(record.use),float(record.area_m2),hint)
	var shape:CollisionShape3D=body.get_node("ExactAuthoredExteriorCollider")
	var shell:MeshInstance3D=body.get_node("MappedFootprintExterior")
	var faces:PackedVector3Array=shape.shape.get_faces()
	var vertices:=mesh_vertices(shell.mesh)
	var current:=true
	for p in faces:current=current and p.is_finite() and vertices.has(p)
	var bounds:=shell.mesh.get_aabb()
	var coll_count:=body.find_children("*","CollisionShape3D",true,false).size()
	body.free()
	return {"result":result,"faces":faces,"bounds":bounds,"shell_match":current,"colliders":coll_count}
func run()->void:
	var dtm:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DTM))
	var footprint:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(PATH+"schlern_buildings.json"))
	var dsm:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(DolomiteMeasuredRoof.DATA_PATH))
	var disabled:=DolomiteMeasuredRoof.new()
	check(not disabled.configure(PATH+"schlern_buildings.json",dtm,false) and disabled.entries.is_empty(),"measured roof off by default and no data loaded")
	var helper:=DolomiteMeasuredRoof.new()
	check(helper.configure(PATH+"schlern_buildings.json",dtm,true) and helper.loaded,"official DSM sample manifest matches actual footprint and exact DTM source hashes")
	var bad:=dtm.duplicate(true);bad.original_float32_le_sha256="wrong"
	var wrong:=DolomiteMeasuredRoof.new()
	check(not wrong.configure(PATH+"schlern_buildings.json",bad,true) and wrong.entries.is_empty(),"mismatched DTM checksum fails closed")
	var sample_count:=0;var unit:float=float(dsm.dsm.spacing_m)
	for record in dsm.buildings.values():
		sample_count+=record.samples.size()
	check(sample_count==1148 and unit==2.5 and dsm.fitted_count==1 and dsm.height_calibrated_count==3,"actual 1148 aligned DSM-DTM source return pairs, four conservative candidates")
	var old_art:=DolomiteMappedArchitecture.new()
	var candidate_art:=DolomiteMappedArchitecture.new()
	var fallback_count:=0;var shape_count:=0;var height_count:=0
	var shell_match_count:=0;var xz_count:=0;var bad_base_count:=0;var unchanged_count:=0
	var accepted:Array[int]=[]
	for record in footprint.buildings:
		var id:=int(record.id);var row:Dictionary=dsm.buildings[str(id)]
		var center:=Vector2(record.center_xz[0],record.center_xz[1])
		var poly:=PackedVector2Array()
		for q in record.world_xz:poly.append(Vector2(q[0],q[1])-center)
		var base:float=float(row.center_ground_absolute_m)-float(dtm.datum_offset_m)
		var heights:=PackedFloat32Array()
		for y in record.vertex_absolute_elevation_m:heights.append(float(y)-float(row.center_ground_absolute_m))
		var ridge:=Vector2(record.ridge_axis[0],record.ridge_axis[1]).normalized()
		var hint:=helper.hint(record,base,heights)
		bad_base_count+=int(helper.hint(record,base+.5,heights).is_empty())
		var prev:=make_building(old_art,record,poly,heights,ridge)
		var next:=make_building(candidate_art,record,poly,heights,ridge,hint)
		var b0:AABB=prev.bounds;var b1:AABB=next.bounds
		xz_count+=int(absf(b0.position.x-b1.position.x)<.001 and absf(b0.position.z-b1.position.z)<.001 and absf(b0.end.x-b1.end.x)<.001 and absf(b0.end.z-b1.end.z)<.001)
		shell_match_count+=int(prev.shell_match and next.shell_match and prev.colliders==1 and next.colliders==1)
		if hint.is_empty():
			fallback_count+=1
			unchanged_count+=int(prev.faces==next.faces and next.result.roof_source=="authored")
			continue
		accepted.append(id)
		var mode:String=hint.mode
		var same_effective:bool=next.result.roof_source==mode and absf(next.result.authored_eave_m-hint.eave_m)<.001 and absf(next.result.authored_rise_m-hint.rise_m)<.001
		if mode=="inferred_coarse_gable":
			shape_count+=int(same_effective and prev.faces!=next.faces and id==1006994)
		elif mode=="authored_gable_height_calibration":
			height_count+=int(same_effective and prev.faces!=next.faces and absf(next.result.authored_rise_m-prev.result.authored_rise_m)<.001)
		print("DSM ROOF ACTUAL ",id," mode=",mode," old_eave=",prev.result.authored_eave_m," new_eave=",next.result.authored_eave_m," old_rise=",prev.result.authored_rise_m," new_rise=",next.result.authored_rise_m," faces=",next.faces.size()," shell_match=",next.shell_match)
	check(fallback_count==51 and unchanged_count==51,"all 51 unsupported/protected roofs keep byte-identical actual collision faces")
	check(shape_count==1 and height_count==3 and accepted==[1006994,1141438,1142484,1151781],"one coarse gable and three authored-shape measured-height calibrations only")
	check(shell_match_count==55,"all actual mesh collision face vertices are generated visible structural shell vertices")
	check(xz_count==55,"all 55 original building footprint bounds remain unchanged")
	check(bad_base_count==55,"all mismatched terrain datum/center samples fall back")
	print("DOLOMITE MEASURED ROOF QA %d assertions, %d failures"%[passed+failed,failed])
	quit(1 if failed>0 else 0)
