extends SceneTree
# Validate recorded and procedural PCM, independent material banks and live mix. This is not
# an audition through speakers (headless renderer has no audio listener).
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func valid_sample(w:AudioStreamWAV,min_bytes:=15000) -> bool:
	if w.mix_rate not in [22050,44100] or w.data.size()<min_bytes: return false
	var peak:=0
	var pcm:=w.data
	for i in range(0,pcm.size(),2):
		peak=maxi(peak,absi(pcm.decode_s16(i)))
	return peak>450 and peak<32767
func run() -> void:
	var game:Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var f:DescentAudio=game.foley
	var cues:=["water","wing","landing","wood","metal","stone","ring_pickup","ring_chain"]
	check(f.samples.size()==3 and f.effects.size()==cues.size() and f.effects.has_all(cues) and f.surfaces.size()==7,"exact six original material/event cues plus two ring cues and seven rolling banks")
	var unique:Dictionary={}
	for k in f.surfaces:
		var w:AudioStreamWAV=f.surfaces[k]
		check(valid_sample(w) and w.loop_mode==AudioStreamWAV.LOOP_FORWARD and w.loop_end==w.data.size()/2 and w.data.decode_s16(0)==0 and absi(w.data.decode_s16(w.data.size()-2))<20,"seam-safe distinct "+k+" rolling loop")
		unique[hash(w.data)]=true
	check(unique.size()==7,"all seven surface timbres vary")
	check(f.recorded_bank_count==19,"19 actual licensed field recordings loaded, no silent fallback")
	for k in ["GRASS","DIRT","BASALT","POWDER","WATER"]:
		check(f.surfaces[k].mix_rate==44100 and f.surfaces[k].get_length()>=4.9,"recorded continuous "+k+" contact loop")
	check(valid_sample(f.small_splash) and hash(f.small_splash.data)!=hash(f.effects["water"].data),"independent small skip and big splash recordings")
	var effect_hashes:Dictionary={}
	for k in f.effects:
		var min_bytes:=10000 if String(k).begins_with("ring_") else 15000
		check(valid_sample(f.effects[k],min_bytes),"finite non-clipping "+k+" transient")
		effect_hashes[hash(f.effects[k].data)]=true
	check(effect_hashes.size()==cues.size(),"all material/event and ring transient streams distinct")
	check(f.voices.size()==12 and valid_sample(f.ambience.stream) and valid_sample(f.wind.stream),"bounded spatial voice pool and field ambience layers")
	f.update_roll(15,true,0,"DIRT",Vector3(10,4,0))
	check(f.output_surface=="DIRT" and f.roll.global_position.is_equal_approx(Vector3(10,4,0)) and f.roll.volume_db>-40,"source follows tire and actual surface")
	var fast:float=f.roll.pitch_scale
	f.update_roll(15,true,0,"ICE",Vector3.ZERO,false,true)
	check(f.roll.pitch_scale<fast and f.output_surface=="ICE","slow-mo lowers roll pitch; ice swaps timbre")
	f.update_roll(15,true,4,"POWDER",Vector3.ZERO,true,false)
	check(f.roll.volume_db<=-75 and f.wind.volume_db>-45,"airtime fades roll and increases wind")
	check(f.active_bed=="alpine" and f.ambience.stream==f.field_beds["alpine"],"Swiss stage uses field-recorded mountain ambience")
	f.update_roll(30,true,5,"ICE",Vector3.ZERO,true,false)
	check(f.active_bed=="gale" and f.ambience.stream==f.field_beds["gale"],"Everest has independent high wind ambience")
	f.muted=true
	check(f.roll.volume_db<=-75 and f.wind.volume_db<=-75 and f.ambience.volume_db<=-75,"mute includes environment layers")
	f.muted=false
	var before:int=f.audio_events
	f.impact(Vector3.ZERO,1,13)
	f.effect(Vector3.ZERO,"water",12)
	check(f.audio_events==before+3,"material hit uses two layers; water has dedicated cue")
	print("AUDIO MIX QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
