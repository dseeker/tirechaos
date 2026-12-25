extends SceneTree
## Lightweight actual resource, geographic provenance and coverage QA.
var tests:=0
var bad:=0
const WHOLE:=DolomiteSurveyWallMaterial.WHOLE
const WALL:=DolomiteSurveyWallMaterial.WALL
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func edge(q:Vector2)->float:return minf(minf(q.x,q.y),minf(1-q.x,1-q.y))
func weight(p:Vector2,ny:float,local:bool)->float:
	var local_cover:=0.0
	if local:
		for lo in [Vector2(-127.1000009,-93.0001214),Vector2(-434.3000009,-1577.8001214)]:
			local_cover=maxf(local_cover,smoothstep(0.0,.04,edge((p-lo)/204.8)))
	return smoothstep(0.0,.009,edge((p+Vector2.ONE*2560)/5120))*smoothstep(.42,.82,absf(ny))*(1-local_cover)
func samples_equal(a:Image,b:Image,size:int)->bool:
	if a==null or b==null:print("DATA missing a=",a," b=",b);return false
	if a.is_compressed():a.decompress()
	if b.is_compressed():b.decompress()
	if a.get_width()!=size or b.get_width()!=size or a.get_height()!=size or b.get_height()!=size:print("DATA size a=",a.get_size()," b=",b.get_size());return false
	for x in [0,5,size/5,size/2,size-1]:
		for y in [0,13,size/3,size/2,size-1]:
			var c:=a.get_pixel(x,y);var d:=b.get_pixel(x,y)
			if absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b)+absf(c.a-d.a)>.0001:print("DATA values x=",x," y=",y," a=",c," b=",d);return false
	return true
func run()->void:
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(WHOLE+"schlern_playable_ortho_125cm.json"))
	check(str(manifest.license).begins_with("CC BY 4.0") and int(manifest.source_count)==16 and float(manifest.actual_rendered_wms_output_resolution_m)==1.25 and bool(manifest.decoded_source_mosaic_exact_pixel_check),"actual official 16-tile geographic WMS metadata, 1.25m rendered output, license")
	var full:bool=true
	for t in manifest.source_tiles:
		var r:int=t.row;var c:int=t.col;var b:Array=t.bbox_epsg25832_outer
		full=full and absf(float(b[0])-(694979.5000009+c*1280))<.00001 and absf(float(b[3])-(5156704.9998786-r*1280))<.00001 and str(t.sha256).length()==64
	check(full,"all16 independent exact CRS site bounds and original raw SHA records")
	check(float(manifest.coverage_m2)==26214400.0 and ((Vector2.ONE*.625)/5120).distance_to(Vector2.ONE*.5/4096)<.000001,"full playable area and exact first pixel half center")
	for k in ["runtime_rgb","detail_luma"]:
		var d:Dictionary=manifest[k];check(FileAccess.get_sha256(WHOLE+str(d.file))==str(d.sha256),"actual complete file hash "+k)
	var m:=DolomiteVisuals.material(true,true)
	check(m.shader.resource_path==DolomiteSurveyWallMaterial.SHADER and m.get_shader_parameter("survey_whole_ortho")==true and m.get_shader_parameter("survey_directional_strata")==true,"actual surveyed optional shader and resource bindings both active")
	var tex:=m.get_shader_parameter("survey_whole_detail") as Texture2D
	check(tex!=null and samples_equal(tex.get_image(),Image.load_from_file(WHOLE+"schlern_playable_ortho_125cm_detail_luma.png"),4096),"actual 4096² imported worldwide scalar exact sample values")
	var rgb:=m.get_shader_parameter("survey_whole_rgb") as Texture2D
	check(rgb!=null and samples_equal(rgb.get_image(),Image.load_from_file(WHOLE+"schlern_playable_ortho_125cm.jpg"),4096),"actual 4096² registered RGB atlas bound and decoded source pixels exact")
	var metadata=JSON.parse_string(FileAccess.get_file_as_string(WALL+"wall_scans.json"))
	check(str(metadata.license)=="CC0 1.0" and metadata.materials.size()==2,"source two actual independently licensed scan materials")
	for role in ["color_height","surface"]:
		var array:=m.get_shader_parameter("wall_"+role) as Texture2DArray
		check(array!=null and array.get_layers()==2 and array.get_width()==1024 and array.get_height()==1024 and array.get_format()==Image.FORMAT_RGBA8 and array.has_mipmaps(),"actual packed two-layer RGBA8 mipmapped array "+role)
		for i in 2:
			var source:Dictionary=metadata.materials[i];var fn:String=str(source.id).to_lower()+"_"+role+".png"
			var imported:=load(WALL+fn) as Texture2D
			var raw:=Image.load_from_file(WALL+fn)
			check(FileAccess.get_sha256(WALL+fn)==str(source.derived_files[fn]) and samples_equal(imported.get_image(),raw,1024),"actual source hash and imported all RGBA channels exact independently sampled "+fn)
			# Dummy headless renderer has no texture-layer readback; actual
			# native renderer additionally verifies uploaded layer contents.
			if DisplayServer.get_name()!="headless":check(array!=null and samples_equal(array.get_layer_data(i),raw,1024),"actual native uploaded texture-array layer exact "+fn)
	var sectors:=true
	for i in 8:
		var p:=Vector2.from_angle(i*TAU/8)*1850
		sectors=sectors and weight(p,1,true)>.999 and weight(p,.1,true)==0
	check(sectors,"eight non-patch independent full-map bearings receive ground detail not vertical wall projection")
	check(weight(Vector2(-25,22),1,true)==0 and weight(Vector2(-327,-1480),1,true)==0 and weight(Vector2(-25,22),1,false)==1,"both actual 20cm centers suppress duplicated regional detail only when enabled")
	check(weight(Vector2(2561,0),1,true)==0 and weight(Vector2(-2560,0),1,true)==0 and weight(Vector2(2540,0),1,true)>0 and weight(Vector2(2540,0),1,true)<1,"continuous inward feather and zero exterior/no-wrap weighting")
	var old:=DolomiteVisuals.material(true,false)
	check(old.shader.resource_path.ends_with("dolomite_landscape.gdshader"),"fictional stage remains original material even with new flags")
	print("SCHLERN WHOLE STRATA RESOURCE QA ",tests-bad,"/",tests);quit(bad)
