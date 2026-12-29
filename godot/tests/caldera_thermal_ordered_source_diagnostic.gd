extends SceneTree
## Separate QA-only expanded Caldera ordered per-point diagnostic. Derived unchanged
## assertions from exact 5012 source fixture, preserves prior failure intact.
## No scene, GPU draw, tire/score or physics mutation.
const P=preload("res://scripts/caldera_lava_photometric_preview.gd")
func _initialize()->void:call_deferred("run")
func run()->void:
	var output_path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ropy-diagnostic-output="):output_path=arg.trim_prefix("--ropy-diagnostic-output=")
	assert(not output_path.is_empty())
	var partial:=FileAccess.open(output_path+".partial.jsonl",FileAccess.WRITE);assert(partial!=null)
	partial.store_line(JSON.stringify({"kind":"header","source":"thermal-candidate"}));partial.flush()
	var sdf_rows:Array[Dictionary]=[];var field_rows:Array[Dictionary]=[]
	var f:=PackedStringArray([P.FLAG]);assert(P.policy(f,true,true,true,true));assert(not P.policy(PackedStringArray([]),true,true,true,true))
	for a in [P.NEGATIVE,"--no-caldera-lava-ropy","--no-caldera-lava-ropy-radiance","--no-caldera-lava-art-refined","--caldera-lava-geometry","--caldera-lava-reservoir"]:
		assert(not P.policy(PackedStringArray([P.FLAG,a]),true,true,true,true))
	assert(not P.policy(f,false,true,true,true) and not P.policy(f,true,false,true,true) and not P.policy(f,true,true,false,true) and not P.policy(f,true,true,true,false))
	var prior:=0.0
	for c in range(1000,1251):
		var y:=P.luminance(float(c));assert(y>prior and y>=372.83 and y<=8419.22);prior=y
	for i in 6:assert(absf(P.luminance(float(1000+i*50))-P.KNOTS[i])<.002)
	var profile:=CalderaErodedRegion.new();profile.configure(3)
	var shader:Shader=load(P.NATIVE_SHADER);var web:Shader=load("res://shaders/mountain_web.gdshader");assert(shader!=null and web!=null)
	var native_names:Array[String]=[];var web_names:Array[String]=[]
	for item in shader.get_shader_uniform_list():native_names.append(str(item.name))
	for item in web.get_shader_uniform_list():web_names.append(str(item.name))
	assert("caldera_lava_photometry" in native_names and "caldera_lava_photometry" not in web_names)
	var material:=ShaderMaterial.new();material.shader=shader
	for key in ["caldera_lava_refined","caldera_lava_ropy","caldera_lava_radiance"]:material.set_shader_parameter(key,true)
	var expected:=P.active(profile);assert(P.bind(material,profile)==expected and bool(material.get_shader_parameter("caldera_lava_photometry"))==expected)
	material.set_shader_parameter("caldera_lava_radiance",false);assert(not P.bind(material,profile) and not bool(material.get_shader_parameter("caldera_lava_photometry")))
	var web_mat:=ShaderMaterial.new();web_mat.shader=web;assert(not P.bind(web_mat,profile))
	# Whole actual authored square sampled independently of previous shot.
	# More detailed pool coverage, 3 fissure/feeder directions inherently in
	# signed distance. CPU sample uses actual existing ropy field unchanged.
	var tested:=0;var inside:=0;var outside:=0;var emissive:=0;var max_channel:=0.0;var max_luma:=0.0;var old_lumas:Array[float]=[];var new_lumas:Array[float]=[];var hue_error:=0.0;var pools:Array[int]=[0,0,0,0,0];var field_hash:=HashingContext.new();field_hash.start(HashingContext.HASH_SHA256)
	var points:Dictionary={}
	for z in range(-2240,2241,20):
		for x in range(-2240,2241,20):points[Vector2i(x,z)]=true
	for pool:Vector4 in CalderaRadialRegion.RADIAL_POOLS:
		for z in range(floori(pool.y-pool.w-4),ceili(pool.y+pool.w+4),3):
			for x in range(floori(pool.x-pool.z-4),ceili(pool.x+pool.z+4),3):points[Vector2i(x,z)]=true
	for pi:Vector2i in points:
		var p:=Vector2(pi);var sdf:=profile.lava_signed_distance(p.x,p.y);tested+=1
		var sr:={"x":pi.x,"z":pi.y,"sdf":sdf};sdf_rows.append(sr)
		partial.store_line(JSON.stringify({"kind":"sdf","row":sr}))
		if sdf_rows.size()%128==0:partial.flush()
		if sdf>=0.0:
			outside+=1;assert(P.emission(p,sdf,3.0,.07,Vector4(1,1,1,1))==Vector3.ZERO);continue
		inside+=1
		for i in CalderaRadialRegion.RADIAL_POOLS.size():
			var pool:Vector4=CalderaRadialRegion.RADIAL_POOLS[i]
			if ((p-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)).length()<1.0:pools[i]+=1
		var pairs:=[[0.,.035],[3.5,.15],[16.,.9]]
		for i in pairs.size():
			var pair:Array=pairs[i]
			var field:=CalderaLavaArt.ropy_field(p,sdf,pair[0],pair[1]);field_hash.update(var_to_bytes(field))
			var components:=PackedFloat32Array([field.x,field.y,field.z,field.w])
			var fr:={"x":pi.x,"z":pi.y,"pair":i,"clock":pair[0],"footprint":pair[1],"f32_le_hex":components.to_byte_array().hex_encode(),"values":[field.x,field.y,field.z,field.w]};field_rows.append(fr)
			partial.store_line(JSON.stringify({"kind":"field","row":fr}));partial.flush()
			var old:=CalderaLavaArt.liquid_skin(p,pair[0],pair[1],field)*1880.;var e:=P.emission(p,sdf,pair[0],pair[1],field)
			assert(e.is_finite() and e.x>=0 and e.y>=0 and e.z>=0 and P.dot_luma(e)<=P.KNOTS[5]+.02 and P.dot_luma(e)<=P.KNOTS[5]*field.x+.02)
			if field.x==0.:assert(e==Vector3.ZERO)
			else:
				emissive+=1;assert(old.x>0 and e.x>0);hue_error=maxf(hue_error,(old/old.x).distance_to(e/e.x));old_lumas.append(P.dot_luma(old));new_lumas.append(P.dot_luma(e))
			max_channel=maxf(max_channel,maxf(e.x,maxf(e.y,e.z)));max_luma=maxf(max_luma,P.dot_luma(e))
	partial.flush();partial.close()
	var prior_guard_ok:=tested>50000 and inside>500 and outside>50000 and emissive>500 and pools.all(func(n):return n>10) and hue_error<.00001 and max_channel<32768.
	old_lumas.sort();new_lumas.sort()
	var nonempty:=not old_lumas.is_empty() and not new_lumas.is_empty()
	var report:Dictionary={"enabled":expected,"authored_sdf_sample_points":tested,"inside_points":inside,"outside_exact_zero":outside,"all_five_pool_samples":pools,"existing_ropy_field_samples_sha256":field_hash.finish().hex_encode(),"positive_emission_samples":emissive,"old_luma_median_nits_model":old_lumas[old_lumas.size()/2] if nonempty else null,"new_luma_median_nits_model":new_lumas[new_lumas.size()/2] if nonempty else null,"old_luma_p90_model":old_lumas[roundi((old_lumas.size()-1)*.9)] if nonempty else null,"new_luma_p90_model":new_lumas[roundi((new_lumas.size()-1)*.9)] if nonempty else null,"new_max_luma_nits_model":max_luma,"new_max_channel":max_channel,"max_original_hue_ratio_error":hue_error,"native_only_uniform":true,"old_field_and_sdf_read_only":true,"source_only_no_render":true}
	var expected_counts_ok:=tested==53854 and inside==2236 and outside==51618 and emissive==2979 and field_rows.size()==6708
	sdf_rows.sort_custom(func(a,b):return a.z<b.z if a.z!=b.z else a.x<b.x)
	field_rows.sort_custom(func(a,b):return a.z<b.z if a.z!=b.z else (a.x<b.x if a.x!=b.x else a.pair<b.pair))
	var ordered:={"points":tested,"inside":inside,"outside":outside,"emissive":emissive,"rows":field_rows,"sdf_rows":sdf_rows,"legacy_variant_insertion_sha256":report.existing_ropy_field_samples_sha256,"actual_thermal_source_report":report,"expected_counts_ok":expected_counts_ok,"prior_guard_ok":prior_guard_ok}
	var file:=FileAccess.open(output_path,FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(ordered)+"\n");file.close()
	print("CALDERA_THERMAL_PHOTOMETRY_SOURCE ",JSON.stringify(report));quit(int(not prior_guard_ok or not expected_counts_ok))

