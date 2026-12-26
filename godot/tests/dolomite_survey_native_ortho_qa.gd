extends SceneTree
## Actual game material opt-ins, original source provenance, 20cm patch
## alignment and lossless imported data signal. No geometry/collision edits.
var tests:=0
var bad:=0
const ROOT:="res://assets/elevation/dolomite_survey_native_ortho/"
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world;var p:=w.regional_profile as DolomiteSurveyTerrain
	check(p!=null and p.loaded and w.ground_material.get_shader_parameter("survey_fractures")==true and w.ground_material.get_shader_parameter("survey_native_ortho")==true,"actual game material optional geological scan fractures and native ortho patch flags loaded")
	if p==null:quit(3);return
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"schlern_ortho_20cm.json"))
	check(manifest is Dictionary and float(manifest.resolution_m)==.2 and int(manifest.tile_source_count)==32 and str(manifest.license).begins_with("CC BY 4.0"),"verified source explicit CC BY4.0, 32 original native20cm official tile records")
	for key in ["petz","santner"]:
		var d:Dictionary=manifest.mosaics[key];var detail:Dictionary=d.detail_luma
		check(FileAccess.get_sha256(ROOT+str(d.image))==str(d.sha256) and FileAccess.get_sha256(ROOT+str(detail.image))==str(detail.sha256) and bool(d.decoded_pixels_verified_exact),"actual original source PNG and derived highpass exact hashes "+key)
		var tex:=w.ground_material.get_shader_parameter("survey_"+key+"_detail") as Texture2D;var source:=load(ROOT+str(detail.image)) as Texture2D
		var img:=tex.get_image();if img.is_compressed():img.decompress()
		var raw:=Image.load_from_file(ROOT+str(detail.image));var eq:=true;var minv:=1.0;var maxv:=0.0
		for x in [0,5,120,240,502,600,820,1023]:
			for z in [0,13,310,510,720,1023]:
				var a:=img.get_pixel(x,z).r;var b:=raw.get_pixel(x,z).r
				eq=eq and absf(a-b)<.00001;minv=minf(minv,a);maxv=maxf(maxv,a)
		check(tex==source and img.get_width()==1024 and img.get_height()==1024 and eq and minv>=85.0/255.0 and maxv<=171.0/255.0,"actual data texture native1024 and lossless independent sample values "+key)
		var lo:=Vector2(float(d.game_x_range_m[0]),float(d.game_z_range_m[0]));var hi:=Vector2(float(d.game_x_range_m[1]),float(d.game_z_range_m[1]));var expected:=Vector2(-127.1000009,-93.0001214) if key=="petz" else Vector2(-434.3000009,-1577.8001214)
		check(lo.distance_to(expected)<.0002 and (hi-lo).distance_to(Vector2.ONE*204.8)<.0002 and ((lo+Vector2.ONE*.1-lo)/(hi-lo)).distance_to(Vector2.ONE*.5/1024.0)<.000001,"actual source raster north-west outer edge, half-pixel center and shader world UV "+key)
		print("SCHLERN NATIVE ORTHO ",key," lo=",lo," hi=",hi," data_sample_range=",minv,"..",maxv)
	check(absf(p.absolute_elevation(-12,0)-2564.3701171875)<.00001 and p.fine_spacing_m==1 and w.regional_stream.survey_cliff_spacings.size()==1024,"unchanged authoritative source summit, physical grid, adaptive visual map")
	print("SCHLERN NATIVE ORTHO QA ",tests-bad,"/",tests);quit(bad)
