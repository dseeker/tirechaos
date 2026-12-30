extends SceneTree
## Isolated actual native spatial audio/mixer demonstration. No physical or audible-hardware claim.
## Uses production DescentAudio and the real reviewed helper; never modifies game audio preferences.
const Review=preload("res://scripts/resisted_impact_foley_review.gd")
var failures:=0
var checks:=0
var out:=""
var arm:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func saved_hash()->String:
	return FileAccess.get_sha256("user://tirechaos-settings.cfg") if FileAccess.file_exists("user://tirechaos-settings.cfg") else "absent"
func drain(c:AudioEffectCapture,seconds:float)->PackedVector2Array:
	var samples:=PackedVector2Array()
	var finish:=Time.get_ticks_msec()+int(seconds*1000.)
	while Time.get_ticks_msec()<finish:
		await process_frame
		var available:=c.get_frames_available()
		if available>0:samples.append_array(c.get_buffer(available))
	return samples
func metrics(samples:PackedVector2Array)->Dictionary:
	var peak:=0.;var energy:=0.;var nonzero:=0;var clipped:=0;var finite:=true
	for s in samples:
		finite=finite and s.is_finite()
		var a:=maxf(absf(s.x),absf(s.y));peak=maxf(peak,a);energy+=s.length_squared()
		if a>0.00001:nonzero+=1
		if a>=1.:clipped+=1
	return {"frames":samples.size(),"peak":peak,"rms":sqrt(energy/maxf(1.,samples.size()*2.)),"nonzero":nonzero,"clipped":clipped,"finite":finite}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--foley-arm="):arm=a.trim_prefix("--foley-arm=")
		if a.begins_with("--foley-out="):out=a.trim_prefix("--foley-out=")
	if arm not in ["stock","positive","negative"] or out.is_empty() or DirAccess.dir_exists_absolute(out) or DisplayServer.get_name()=="headless":quit(2);return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	var expected:=arm=="positive"
	check(ExperimentalFeatures.runtime_requested(&"resisted_impact_foley")==expected,"actual startup flag positive/stock/explicit negative")
	var save_before:=saved_hash()
	var world:=Node3D.new();root.add_child(world)
	var camera:=Camera3D.new();world.add_child(camera);camera.position=Vector3(0,0,3);camera.make_current()
	var audio:=DescentAudio.new();world.add_child(audio)
	await process_frame
	var bus:=AudioServer.get_bus_index("Impact")
	check(bus>=0 and AudioServer.is_bus_mute(bus)==false and AudioServer.get_bus_send(bus)=="Master","actual original Impact bus from PlayerSettings")
	if bus<0:quit(3);return
	var before_gain:=AudioServer.get_bus_volume_db(bus)
	var master_gain:=AudioServer.get_bus_volume_db(0)
	var effects_before:=AudioServer.get_bus_effect_count(bus)
	var capture:=AudioEffectCapture.new();capture.buffer_length=3.
	AudioServer.add_bus_effect(bus,capture)
	await create_timer(.2).timeout
	var baseline:=metrics(await drain(capture,.25))
	check(baseline.frames>0 and baseline.nonzero==0 and baseline.finite,"actual real mixer has silent Impact baseline before any cue")
	var cases:Array=[]
	for material in 3:
		var cue:Dictionary=Review.play(audio,material,material,Vector3.ZERO,5.56506633758545)
		await process_frame
		var voices_active:=0;var matched_stream:=false;var actual_db:=0.;var actual_pitch:=0.
		for voice in audio.voices:
			if voice.playing:
				voices_active+=1
				matched_stream=voice.stream==audio.effects[Review.MATERIAL_CUES[material]]
				actual_db=voice.volume_db;actual_pitch=voice.pitch_scale
		check((voices_active==1 and matched_stream and not cue.is_empty()) if expected else (voices_active==0 and cue.is_empty()),"actual spatial voice ownership and original material sample "+str(material))
		var raw:=await drain(capture,1.35)
		var m:=metrics(raw)
		check(m.frames>0 and m.finite and m.clipped==0 and (m.nonzero>0 and m.peak>.0001 if expected else m.nonzero==0),"actual original native PCM mix, no clipping/nonzero only positive "+str(material))
		if expected:
			check(absf(actual_db-clampf(-23.+float(cue.audio_power)*.91,-23.,-4.5))<.0001 and absf(actual_pitch-clampf(.88+float(cue.audio_power)*.009,.8,1.22))<.0001,"actual existing source gain and pitch unchanged")
		var bytes:=PackedByteArray();bytes.resize(raw.size()*8)
		for i in raw.size():bytes.encode_float(i*8,raw[i].x);bytes.encode_float(i*8+4,raw[i].y)
		var f:=FileAccess.open(out.path_join("material-%d-f32le.pcm"%material),FileAccess.WRITE)
		if f!=null:f.store_buffer(bytes);f.close()
		else:check(false,"actual raw PCM write")
		cases.append({"material":Review.MATERIAL_CUES[material],"cue":cue,"voice_count":voices_active,"actual_stream_matched":matched_stream,"actual_db":actual_db,"actual_pitch":actual_pitch,"metrics":m,"raw_sha256":FileAccess.get_sha256(out.path_join("material-%d-f32le.pcm"%material))})
		for voice in audio.voices:voice.stop()
		await create_timer(.2).timeout
		await drain(capture,.15)
	check(audio.audio_events==(3 if expected else 0),"exact one actual source audio event for each material, no extra voices")
	var captured_discard:=capture.get_discarded_frames()
	AudioServer.remove_bus_effect(bus,effects_before)
	check(AudioServer.get_bus_effect_count(bus)==effects_before and AudioServer.get_bus_volume_db(bus)==before_gain and AudioServer.get_bus_volume_db(0)==master_gain and saved_hash()==save_before,"actual original bus and saved preferences restored unchanged")
	check(captured_discard==0,"actual capture ring did not drop samples")
	var report:={"arm":arm,"actual_native_display":DisplayServer.get_name(),"actual_mix_rate":AudioServer.get_mix_rate(),"original_bus_gain_db":before_gain,"original_master_gain_db":master_gain,"baseline":baseline,"cases":cases,"audio_events":audio.audio_events,"discarded_frames":captured_discard,"checks":checks,"failures":failures,"physical_gameplay_claim":false,"physical_speaker_claim":false}
	var proof:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	if proof!=null:proof.store_string(JSON.stringify(report));proof.close()
	else:failures+=1
	world.queue_free();await process_frame;await process_frame
	print("RESISTED FOLEY NATIVE BUS ",checks," checks ",failures," failures")
	quit(int(failures>0))
