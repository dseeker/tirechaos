extends SceneTree
# Asset-only actual source map/mesh contract, no modified physical properties.
const Art=preload("res://scripts/career_tire_art.gd")
const Livery=preload("res://scripts/tire_livery_catalog.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:
	var path:=Art.SUV_SCAN_ROOT+"source_manifest.json"
	var m:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	var verified:bool=m.get("source_author","")=="MP" and m.get("source_license","")=="CC0 1.0" and m.get("source_triangles",0)==2880 and m.original_source_files.size()==5
	for d in m.outputs:
		var file:String=Art.SUV_SCAN_ROOT+d.file
		var t:Texture2D=load(file)
		verified=verified and FileAccess.get_sha256(file)==d.sha256 and t!=null and t.get_width()==int(d.size[0]) and t.get_height()==int(d.size[1])
	check(verified,"actual imported native maps, original published source and exact derived SHA-256 manifest")
	var spec:=Art.lookup("suv")
	check(Art.references().size()==15 and is_equal_approx(float(spec.radius),.4025) and is_equal_approx(float(spec.width),.272) and is_equal_approx(float(spec.mass),19.05) and is_equal_approx(float(spec.bead_radius),.2159),"original 15 types and physical SUV dimensions/mass unchanged")
	if not Art.suv_scan_supported(spec):check(false,"native SUV full source present");quit(1);return
	var old:=Art.build(spec,128,false)
	var new:=Art.build(spec,128,true)
	var oa:=old.surface_get_arrays(0);var na:=new.surface_get_arrays(0)
	var ov:PackedVector3Array=oa[Mesh.ARRAY_VERTEX];var nv:PackedVector3Array=na[Mesh.ARRAY_VERTEX];var c:PackedColorArray=oa[Mesh.ARRAY_COLOR]
	var changed:=0;var valid:=true;var inner_same:=true;var min_radius:=INF;var max_radius:=0.;var max_width:=0.
	var profile:=Art.profile(spec)
	var sides:int=profile.points.size()
	for i in ov.size():
		var radial:=Vector2(nv[i].x,nv[i].y).length()
		min_radius=minf(min_radius,radial);max_radius=maxf(max_radius,radial);max_width=maxf(max_width,absf(nv[i].z)*2.)
		valid=valid and nv[i].is_finite() and is_equal_approx(nv[i].z,ov[i].z) and radial<=float(spec.radius)+.0001
		if nv[i]!=ov[i]:
			changed+=1
			var row:Vector2=profile.points[i%sides]
			var exterior:bool=profile.outer_flags[i%sides]
			var height_ratio:float=(row.x-float(spec.bead_radius))/(float(spec.radius)-float(spec.bead_radius))
			# Vertex COLOR is quantized by Mesh import; use the actual
			# unchanged source meridian flag and analytic crown threshold.
			inner_same=inner_same and exterior and height_ratio>.58
		if not profile.outer_flags[i%sides]:inner_same=inner_same and nv[i]==ov[i]
	check(oa[Mesh.ARRAY_INDEX]==na[Mesh.ARRAY_INDEX] and oa[Mesh.ARRAY_COLOR]==na[Mesh.ARRAY_COLOR] and ov.size()==nv.size(),"same closed hollow shell topology and material part classification")
	check(valid and inner_same and changed>0 and absf(min_radius-float(spec.bead_radius))<.0005 and absf(max_radius-float(spec.radius))<.002 and absf(max_width-float(spec.width))<.001,"source-derived visual crown relief only; exact hollow bore, section width and outer envelope retained")
	var mat:=Art.material(spec,0,true)
	check(mat.get_shader_parameter("suv_full_scan_enabled")==true and Art.material(spec,0,false).get_shader_parameter("suv_full_scan_enabled")!=true,"native full-source material opt-in; default unchanged")
	var preserved:=true
	for i in 3:
		preserved=preserved and Livery.apply_material(mat,"suv",i) and int(mat.get_shader_parameter("livery_index"))==(-1 if i==0 else 6*2+i-1) and mat.get_shader_parameter("suv_full_scan_enabled")==true
	for ref in Art.references():
		if str(ref.id)=="suv":continue
		preserved=preserved and not Art.suv_scan_supported(ref) and Art.build(ref,64,true)==Art.build(ref,64,false) and Art.material(ref,0,true).get_shader_parameter("suv_full_scan_enabled")!=true
	check(preserved,"stock and both original SUV liveries retained; all other 14 tire visuals unaffected")
	print("SUV FULL SCAN GEOMETRY ",JSON.stringify({"changed_crown_vertices":changed,"total_vertices":nv.size(),"indices":na[Mesh.ARRAY_INDEX].size(),"bore_m":min_radius*2.,"outer_diameter_m":max_radius*2.,"section_width_m":max_width}))
	print("SUV FULL SCAN QA ",checks-bad,"/",checks)
	quit(bad)
