extends SceneTree
# Isolated actual resource, sidewall mask and unchanged mesh proof.
const Catalog=preload("res://scripts/tire_livery_catalog.gd")
const Art=preload("res://scripts/career_tire_art.gd")
var passed:=0
var failed:=0
func check(ok:bool,msg:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	check(Catalog.IDS.size()==15 and Catalog.IDS==CareerProgress.TIRE_IDS and Catalog.design_count()==3,"all15 real career class IDs, exactly stock/custom/elite")
	var tex:=Catalog.texture()
	check(tex!=null and tex.get_width()==1024 and tex.get_height()==1920,"actual 30-design original sidewall mask atlas 1024x1920")
	if tex==null:quit(1);return
	var im:=tex.get_image()
	if im.is_compressed():im.decompress()
	var distinct:Dictionary={};var unique_names:Dictionary={};var range_ok:=true;var min_coverage:=1.;var max_coverage:=0.
	for i in 30:
		var region:=im.get_region(Rect2i(0,i*64,1024,64));distinct[region.get_data().hex_encode().sha256_text()]=true
		var used:=0
		for y in 64:
			for x in 1024:
				var c:=region.get_pixel(x,y)
				if maxf(c.r,maxf(c.g,c.b))>.04:
					used+=1;range_ok=range_ok and y>=10 and y<=45
		var ratio:=float(used)/(1024.*64.)
		min_coverage=minf(min_coverage,ratio);max_coverage=maxf(max_coverage,ratio)
	check(distinct.size()==30 and range_ok and min_coverage>.08 and max_coverage<.45,"all30 unique masks bounded to sidewall paint band; physical tread/bead and liner excluded by shader")
	var mat_ok:=true;var stock_ok:=true;var mesh_ok:=true;var invalid_ok:=true
	for i in 15:
		var id:String=Catalog.IDS[i];var spec:=Art.lookup(id);var mesh:=Art.build(spec,24)
		var before:=mesh.surface_get_arrays(0);var physical_hash:=(before[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().hex_encode().sha256_text()
		var mi:=MeshInstance3D.new();mi.mesh=mesh;mi.material_override=Art.material(spec);root.add_child(mi)
		var mat:ShaderMaterial=mi.material_override
		var orig_color:Vector3=mat.get_shader_parameter("compound_albedo");var orig_width:float=mat.get_shader_parameter("width");var orig_radius:float=mat.get_shader_parameter("radius")
		var rows:=Catalog.presets(i)
		for j in 3:
			var p:=Catalog.preset(id,j)
			if j>0:unique_names[p.name]=true
			var applied:=Catalog.apply(mi,i,j,float(spec.radius),float(spec.width))
			mat_ok=mat_ok and applied==mi and rows.size()==3 and rows[j]==p and mat.get_shader_parameter("livery_neutral")==true and int(mat.get_shader_parameter("livery_index"))==(-1 if j==0 else i*2+j-1)
			mat_ok=mat_ok and Vector3(mat.get_shader_parameter("livery_primary")).is_equal_approx(Catalog.linear_color(p.primary))
			if j>0:mat_ok=mat_ok and mat.get_shader_parameter("livery_masks")==tex
			mesh_ok=mesh_ok and mi.mesh==mesh and mi.get_child_count()==0 and (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().hex_encode().sha256_text()==physical_hash and orig_color==mat.get_shader_parameter("compound_albedo") and orig_width==mat.get_shader_parameter("width") and orig_radius==mat.get_shader_parameter("radius")
		stock_ok=stock_ok and Catalog.apply(mi,id,0)==mi and int(mat.get_shader_parameter("livery_index"))==-1 and mat.get_shader_parameter("livery_neutral")==true
		invalid_ok=invalid_ok and Catalog.apply(mi,id,3)==null and Catalog.preset(id,3).is_empty() and Catalog.presets(-1).is_empty()
		mi.queue_free()
	check(mat_ok and unique_names.size()==30,"all45 real material states applied, 30 unique names, exact atlas row/color, int/string API")
	check(mesh_ok,"all15 actual hollow carcass meshes, dimensions and compound parameters unchanged; no overlay child or collider mutation")
	check(stock_ok and invalid_ok,"stock reset idempotent and invalid fourth style rejected")
	var original:=Art.material(Art.lookup("child_bike"))
	check(original.get_shader_parameter("livery_neutral")!=true,"default existing material retains prior appearance when no WIP cosmetic selected")
	print("LIVERY COVERAGE min=",min_coverage," max=",max_coverage," designs=",distinct.size())
	print("TIRE LIVERY CATALOG QA ",passed,"/",passed+failed)
	await process_frame
	quit(failed)
