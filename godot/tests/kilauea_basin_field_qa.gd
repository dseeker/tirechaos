extends SceneTree
# Isolated actual authored heat data and survey field QA. No scene/game
# launch, no claim of actual player heat contact, no renderer benchmark.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var region:=KilaueaSurveyRegion.new();region.configure(3)
	check(region.loaded and region.basin_heat!=null,"explicit survey basin option loaded and source hashes verified")
	if not region.loaded or region.basin_heat==null:quit(1);return
	var b:=region.basin_heat
	check(b.values.size()==396*283,"actual 112068 authored signed field samples")
	check(b.manifest.source_float32_sha256==region.field.raw_hash,"same original measured source hash")
	var image:=Image.create_from_data(b.width,b.height_count,false,Image.FORMAT_RF,b.values.to_byte_array())
	check(image.get_format()==Image.FORMAT_RF and image.get_width()==b.width and image.get_height()==b.height_count,"actual exact float image format and dimensions")
	var neg:=0;var safe_border:=true;var parity:=true;var max_e:=0.0;var min_abs:=INF;var max_abs:=-INF
	for z in b.height_count:
		for x in b.width:
			var d:=b.values[z*b.width+x]
			var q:=b.origin+Vector2(x,z)*2.
			var cpu:=b.distance_at(q)
			var texel:=image.get_pixel(x,z).r
			parity=parity and is_finite(d) and absf(cpu-d)<.00001
			max_e=maxf(max_e,absf(d-texel))
			if x==0 or z==0 or x==b.width-1 or z==b.height_count-1:safe_border=safe_border and d>0.
			if d<0.:
				neg+=1
				var a:=region.absolute_elevation(q.x,q.y)
				min_abs=minf(min_abs,a);max_abs=maxf(max_abs,a)
				parity=parity and region.is_lava(q.x,q.y)
	check(neg==61965 and neg*4==247860,"exact original connected hot crust area, not arbitrary widening")
	check(safe_border,"actual positive dry border encloses hot crust")
	check(parity and max_e<.00001,"every actual source CPU post and signed RF texture texel match exactly")
	check(min_abs>=562.0 and max_abs<=float(b.manifest.authored_threshold_m)+.001,"actual geographic lower-quarter altitude selection")
	var max_interp:=0.
	for z in range(0,b.height_count-1,3):
		for x in range(0,b.width-1,3):
			var q:=b.origin+(Vector2(x,z)+Vector2(.31,.67))*2.
			# Independent exact shader expression from actual uploaded-format
			# image texels, not a second transform of CPU output.
			var va:=image.get_pixel(x,z).r;var vb:=image.get_pixel(x+1,z).r
			var vc:=image.get_pixel(x,z+1).r;var vd:=image.get_pixel(x+1,z+1).r
			var expected:=lerpf(lerpf(va,vb,.31),lerpf(vc,vd,.31),.67)
			max_interp=maxf(max_interp,absf(expected-b.distance_at(q)))
	check(max_interp<.0002,"actual four-texel bilinear CPU and upload-format data match")
	check(not region.is_lava(KilaueaSurveyRegion.START.x,KilaueaSurveyRegion.START.y),"actual launch dry and far outside authored basin")
	check(b.distance_at(b.origin-Vector2.ONE)==1e6,"outside heat field no extrapolation")
	# Raw physical terrain is unchanged by hazard selection, including
	# every originally corrected runtime post and exact triangle positions.
	var terrain_parity:=true
	for z in range(-2100,1901,40):
		for x in range(-612,3389,40):
			terrain_parity=terrain_parity and absf(region.height(x,z)-(region.field.absolute_height(x,z)-KilaueaSurveyRegion.DATUM))<.00001
	check(terrain_parity,"actual entire-map sampled source heights unchanged")
	check(not WorldPreviewProfile.enabled(KilaueaBasinHeat.FLAG,PackedStringArray([WorldPreviewProfile.FLAG,KilaueaSurveyRegion.FLAG])),"basin heat remains explicit opt-in")
	print("KILAUEA_BASIN_ACTUAL ",JSON.stringify({"source":b.snapshot(),"component_posts":neg,"area_m2":neg*4,"actual_min_abs_m":min_abs,"actual_max_abs_m":max_abs,"raw_texture_max_error":max_e,"interpolation_max_error":max_interp,"actual_gameplay_heat_claim":false}))
	print("KILAUEA BASIN FIELD QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
