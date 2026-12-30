extends SceneTree
# Actual owner upload paths and authored shader resources, deterministic
# fixture contact/replay inputs (not an autonomous or physical gameplay run).
# Audit counters surround actual setter calls. No render/FPS/GPU claim.
const ID:=&"lake_impact_uniform_reuse"
const SHADERS:=[preload("res://shaders/lake.gdshader"),preload("res://shaders/lake_web.gdshader")]
var rows:Array=[]
var summaries:Array=[]
func _initialize()->void:call_deferred("run")
func digest(v:Variant)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
func material(shader:Shader,index:int)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=shader
	mat.set_shader_parameter("water_level",float(41+index))
	return mat
func materials(shader:Shader)->Array[ShaderMaterial]:
	var mats:Array[ShaderMaterial]=[]
	for i in 4:mats.append(material(shader,i))
	return mats
func witness(label:String,mats:Array[ShaderMaterial],impacts:Array[Vector4],clock:float,legacy:bool,records:Array=[])->void:
	var expected:=PackedVector4Array();expected.resize(8)
	for i in 8:expected[i]=impacts[i] if i<impacts.size() else (Vector4(0,0,-100,0) if legacy else Vector4.ZERO)
	var actual_rows:Array=[]
	for i in mats.size():
		var mat:=mats[i]
		var actual_clock:Variant=mat.get_shader_parameter("lake_clock")
		var actual_count:Variant=mat.get_shader_parameter("impact_count")
		var raw:Variant=mat.get_shader_parameter("impacts")
		assert(raw is PackedVector4Array or raw is Array)
		var packed:=PackedVector4Array(raw)
		assert(actual_clock==clock and actual_count==impacts.size() and packed.size()==8 and digest(packed)==digest(expected))
		assert(mat.get_shader_parameter("water_level")==float(41+i))
		actual_rows.append({"clock":actual_clock,"count":actual_count,"packed_sha":digest(packed),"raw_type":typeof(raw),"shader":mat.shader.resource_path,"water_level":mat.get_shader_parameter("water_level")})
	rows.append({"label":label,"source_sha":digest(impacts),"record_sha":digest(records),"actual":actual_rows})
func swiss(shader:Shader)->void:
	var s:=SwissTarns.new();root.add_child(s);s.set_process(false)
	s.materials=materials(shader);s._impact_uniforms.audit=true
	var start:=rows.size()
	s._process(0.0);witness("first",s.materials,s.impacts,s.clock,false)
	for i in 120:
		s._process(1.0/120.0);witness("dry",s.materials,s.impacts,s.clock,false)
	# Exact owner data boundary; not a claimed physical solver contact.
	s.impacts.append(Vector4(17.25,-8.5,s.clock,.71))
	s._process(0.0);witness("fixture_contact",s.materials,s.impacts,s.clock,false)
	for i in 60:
		s._process(1.0/120.0);witness("stable_wet",s.materials,s.impacts,s.clock,false)
	s.impacts[0]=Vector4(-17.25,8.5,s.clock,.82)
	s._process(0.0);witness("same_count_changed",s.materials,s.impacts,s.clock,false)
	s.materials[2]=material(shader,2)
	s._process(0.0);witness("new_material_same_shader",s.materials,s.impacts,s.clock,false)
	s.materials[1].shader=SHADERS[1] if shader==SHADERS[0] else SHADERS[0]
	s.materials[1].set_shader_parameter("water_level",42.0)
	s._process(0.0);witness("same_material_new_shader",s.materials,s.impacts,s.clock,false)
	s._process(4.01);assert(s.impacts.is_empty());witness("expired",s.materials,s.impacts,s.clock,false)
	s.reset();s._process(0.0);witness("reset",s.materials,s.impacts,s.clock,false)
	assert(s.water_entries==0 and s.water_skips==0 and s.splashes.is_empty())
	var count:=rows.size()-start;var audit:=s._impact_uniforms.audit_snapshot()
	assert(audit.clock_setters==count*4)
	summaries.append({"owner":"SwissTarns","shader":shader.resource_path,"updates":count,"audit":audit,"baseline_packs":count*4,"baseline_impact_setters":count*8})
	s.free()
func legacy(shader:Shader)->void:
	var w:=MountainWorld.new();root.add_child(w);w.biome=4
	w.lake_materials=materials(shader);w._lake_impact_uniforms.audit=true
	var start:=rows.size()
	w._update_lake_material_at(0.0);witness("legacy_first",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	for i in 120:
		w.life_clock=float(i+1)/120.0;w._update_lake_material();witness("legacy_dry",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	w.add_lake_impulse(Vector3(39.0,63.3,-.5),Vector3(10.,-3.,2.),.3,true)
	witness("legacy_contact_input",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	var replay:=w.lake_snapshot()
	for i in 9:
		w.life_clock+=.01;w.add_lake_impulse(Vector3(39.+i,63.3,-.5),Vector3(8.+i,-2.,1.),.3,false)
		witness("legacy_bounded_queue",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	assert(w.lake_impacts.size()==8 and w.lake_records.size()==8)
	for i in 60:
		w.life_clock+=1.0/120.0;w._update_lake_material();witness("legacy_stable_wet",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	w.apply_lake_snapshot(replay);assert(w.lake_impacts==replay.impacts and w.lake_records==replay.records)
	witness("legacy_replay",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	w.lake_materials[2]=material(shader,2)
	w._update_lake_material_at(float(replay.clock));witness("legacy_new_material",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	w._update_lake_material_at(float(replay.clock)+4.01);assert(w.lake_impacts.is_empty() and w.lake_records.is_empty())
	witness("legacy_expired",w.lake_materials,w.lake_impacts,w.lake_render_clock,true,w.lake_records)
	assert(w.lake_fx.is_empty()) # headless does not create actual splash nodes
	var count:=rows.size()-start;var audit:=w._lake_impact_uniforms.audit_snapshot()
	assert(audit.clock_setters==count*4)
	summaries.append({"owner":"MountainWorld","shader":shader.resource_path,"updates":count,"audit":audit,"baseline_packs":count,"baseline_impact_setters":count*8})
	w.targets.free();w.debris.free();w.free()
func run()->void:
	assert(DisplayServer.get_name()=="headless")
	var args:=OS.get_cmdline_user_args()
	var stored_off:bool="--lake-uniform-qa-stored-off" in args
	var settings_path:="user://tirechaos-settings.cfg"
	var config:=ConfigFile.new()
	var loaded:=config.load(settings_path)==OK
	var key_present:=loaded and config.has_section_key("experimental",String(ID))
	var settings_before:=FileAccess.get_sha256(settings_path) if loaded else "absent"
	var settings:Variant=root.get_node("PlayerSettings")
	var status:Dictionary=settings.experimental_snapshot()[String(ID)]
	assert(status.saved==false and status.cli_locked==("--lake-impact-uniform-reuse" in args or "--no-lake-impact-uniform-reuse" in args))
	if stored_off:
		assert(key_present and config.get_value("experimental",String(ID))==false and not status.cli_locked)
	else:assert(not loaded and not key_present)
	var expected:bool="--lake-impact-uniform-reuse" in args and "--no-lake-impact-uniform-reuse" not in args
	assert(not ExperimentalFeatures.defaults()[String(ID)] and LakeImpactUniformsReview.enabled()==expected)
	assert(not ExperimentalFeatures.requested(ID,PackedStringArray(["--lake-impact-uniform-reuse","--no-lake-impact-uniform-reuse"]),false))
	for shader in SHADERS:
		swiss(shader);legacy(shader)
	for row in summaries:
		var a:Dictionary=row.audit
		assert(a.packed_arrays<row.baseline_packs and a.impact_setters<row.baseline_impact_setters if expected else a.packed_arrays==row.baseline_packs and a.impact_setters==row.baseline_impact_setters)
	var settings_after:=FileAccess.get_sha256(settings_path) if FileAccess.file_exists(settings_path) else "absent"
	assert(settings_after==settings_before and settings.experimental_snapshot()[String(ID)].saved==false)
	print("LAKE IMPACT UNIFORM REUSE QA ",JSON.stringify({"requested":expected,"actual_stored_off_key_present":key_present,"actual_saved":status.saved,"actual_cli_locked":status.cli_locked,"actual_settings_hash_before":settings_before,"actual_settings_hash_after":settings_after,"actual_shader_readback_rows":rows,"actual_rows_sha":digest(rows),"summaries":summaries,"hardware_claim":false,"actual_gameplay_claim":false}))
	quit(0)
