extends SceneTree
# Actual CareerTireArt / Runtime material and mesh contract (not fake tire).
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var bad:=0
func check(ok:bool,msg:String)->void:
	if not ok:bad+=1;printerr("FAIL "+msg)
	else:print("PASS "+msg)
func _initialize()->void:
	var rows:Array=[]
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	for i in Art.LOOK_IDS.size():
		var id:String=Art.LOOK_IDS[i]
		var spec:Dictionary=Art.lookup(id)
		var enabled:=CareerGiantTireSource.active(id)
		var mesh:=Art.build(spec,128)
		var arrays:=mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var max_r:=0.
		var min_r:=INF
		var max_width:=0.
		var inner:=0
		for j in vertices.size():
			var v:=vertices[j]
			max_r=maxf(max_r,Vector2(v.x,v.y).length())
			min_r=minf(min_r,Vector2(v.x,v.y).length())
			max_width=maxf(max_width,absf(v.z)*2.)
			if colors[j].b>.9:inner+=1
		check(absf(max_r-float(spec.radius))<.002 and absf(min_r-float(spec.bead_radius))<.0005 and absf(max_width-float(spec.width))<.001 and inner>0,id+" exact radius width bore and actual hollow inner vertices")
		var mat:=Art.material(spec,0)
		var texture:Texture2D=mat.get_shader_parameter("giant_observed_rubber")
		var tread_tex:Texture2D=mat.get_shader_parameter("tread_atlas")
		check(tread_tex!=null and tread_tex.resource_path==(CareerGiantTireSource.TREAD_PATH if enabled else Art.TREAD_PATH),id+" exact compact tread route or original fallback")
		check(int(mat.get_shader_parameter("giant_tread_row"))==CareerGiantTireSource.tread_row(id),id+" matching geometry and shader tread row")
		check(mat.get_shader_parameter("giant_observed_enabled")==enabled,id+" explicit option routing")
		var source_path:=""
		if enabled:
			source_path=CareerGiantTireSource.ROOT+id+"-residual.png"
			check(texture!=null and texture.resource_path==source_path,id+" actual independent texture bound")
			var rgb:Image=Image.load_from_file(source_path)
			var actual:Image=texture.get_image()
			if actual.is_compressed():actual.decompress()
			rgb.convert(Image.FORMAT_RGBA8);actual.convert(Image.FORMAT_RGBA8)
			check(actual.get_data()==rgb.get_data(),id+" exact imported source pixels")
			check(mat.get_shader_parameter("source_art_profile").z<0.,id+" unrelated generic proxy disabled")
		for design in 3:
			var livery:=Runtime.livery_material(spec,design)
			check(livery.get_shader_parameter("giant_observed_enabled")==enabled,id+" actual livery retains profile "+str(design))
			if enabled:check(livery.get_shader_parameter("giant_observed_rubber")==texture,id+" actual livery independent observed texture "+str(design))
		var finish:=TireFinish.new();finish.configure(mat,spec)
		check(mat.get_shader_parameter("giant_observed_enabled")==enabled and mat.get_shader_parameter("soil_sectors")!=null,id+" contact finish retains material")
		rows.append({"id":id,"active":enabled,"texture":source_path,"physical_spec":spec,"inertia":str(Runtime.ring_inertia(spec)),"radius":max_r,"width":max_width,"bead":min_r,"inner_vertices":inner,"vertex_hash":vertices.to_byte_array().hex_encode().sha256_text(),"normal_hash":normals.to_byte_array().hex_encode().sha256_text(),"livery_ids":[-1,0,1],"tread_path":tread_tex.resource_path,"tread_row":int(mat.get_shader_parameter("giant_tread_row"))})
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var f:=FileAccess.open(output.path_join("actual-shape-physical.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(rows));f.close()
	print("GIANT SOURCE QA ",bad," failures")
	quit(1 if bad>0 else 0)
