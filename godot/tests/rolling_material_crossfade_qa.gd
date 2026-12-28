extends SceneTree
## Actual DescentAudio players, WAV resources, bus/volume/pitch state.
## Deterministic real-dt fixture, no gameplay or audio audition/rendering.
const Fade=preload("res://scripts/rolling_material_crossfade.gd")
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func run()->void:
	var f:=DescentAudio.new();root.add_child(f)
	var active:=Fade.enabled()
	var pos:=Vector3(10,4,-2);var gain:=clampf(-43.+15.*.90,-45.,-12.);var pitch:=clampf(.54+15.*.056,.5,1.78)
	check(f.recorded_bank_count==19 and f.voices.size()==12 and f.wildlife_voices.size()==3 and f.surfaces.size()==7,"same existing licensed field bank, rolling materials and impact/ambient voice counts")
	check(f.roll.bus=="Rolling" and f.roll.unit_size==8. and f.roll.max_distance==42. and f.wind.bus=="Ambience" and f.voices[0].bus=="Impact","existing independent buses and actual positional range")
	check(AudioServer.get_bus_index("Rolling")>=0 and AudioServer.get_bus_index("Impact")>=0 and AudioServer.get_bus_index("Ambience")>=0,"actual settings audio buses are present")
	if not active:
		check(f.rolling_fade==null and not is_instance_valid(f.roll_secondary),"unflagged/explicit-negative legacy single rolling node")
		f.update_roll(15.,true,0,"DIRT",pos,false,false,.016)
		check(f.roll.stream==f.surfaces.DIRT and f.output_surface=="DIRT" and is_equal_approx(f.roll.volume_db,gain) and is_equal_approx(f.roll.pitch_scale,pitch) and f.roll.global_position==pos,"exact legacy immediate DIRT stream, gain/pitch/follow")
		f.update_roll(15.,true,0,"ICE",pos,false,true,.016)
		check(f.roll.stream==f.surfaces.ICE and is_equal_approx(f.roll.pitch_scale,pitch*.63),"exact old slow pitch and instantaneous stream switch")
		f.update_roll(15.,true,0,"ICE",pos,true,false,.016)
		check(f.roll.volume_db<=-75.,"legacy airborne silence")
		f.muted=true;check(f.roll.volume_db<=-75. and f.wind.volume_db<=-75. and f.ambience.volume_db<=-75.,"legacy mute still silences same layers")
		print("ROLL_CROSSFADE_QA ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0));return
	check(f.rolling_fade!=null and is_instance_valid(f.roll_secondary) and f.roll_secondary.bus=="Rolling" and f.roll_secondary.unit_size==f.roll.unit_size and f.roll_secondary.max_distance==f.roll.max_distance,"actual two bounded spatial loop players share exact Rolling bus and attenuation")
	var mix:=f.rolling_fade
	for i in 12:f.update_roll(15.,true,0,"GRASS",pos,false,false,.016)
	check(mix.assigned==PackedStringArray(["GRASS",""]) and mix.envelope==1. and mix.mix==0. and is_equal_approx(f.roll.volume_db,gain) and f.roll_secondary.volume_db==-80.,"stable same material full legacy gain, second player silent")
	var start_installs:=mix.installs
	for i in 5:f.update_roll(15.,true,0,"GRASS",pos,false,false,.016)
	check(mix.installs==start_installs,"never restart unchanged rolling material")
	f.update_roll(15.,true,0,"DIRT",pos,false,false,.020)
	var midpoint:=mix.snapshot()
	check(mix.assigned==PackedStringArray(["GRASS","DIRT"]) and f.output_surface=="DIRT" and mix.mix>0. and mix.mix<1.,"actual second material loaded into silent slot while contact identity is immediate")
	check(f.roll.stream==f.surfaces.GRASS and f.roll_secondary.stream==f.surfaces.DIRT and mix.last_install.previous_db==-80. and mix.unsafe_replacements==0,"actual outgoing WAV stays loaded and new WAV starts only silent")
	var w:=Fade.weights(mix.mix)
	check(absf(w.length_squared()-1.)<.00001 and absf(pow(db_to_linear(f.roll.volume_db),2)+pow(db_to_linear(f.roll_secondary.volume_db),2)-pow(db_to_linear(gain),2))<.00001,"actual player levels equal-power with fixed legacy level budget")
	check(f.roll.global_position==pos and f.roll_secondary.global_position==pos and is_equal_approx(f.roll.pitch_scale,pitch) and is_equal_approx(f.roll_secondary.pitch_scale,pitch),"both actual players follow tire and share exact speed pitch")
	var before_reverse:=mix.installs;var angle_before:=mix.mix
	f.update_roll(15.,true,0,"GRASS",pos,false,false,.010)
	check(mix.mix<angle_before and mix.installs==before_reverse,"rapid reversal to still-loaded GRASS preserves phase; no replacement")
	f.update_roll(15.,true,0,"DIRT",pos,false,false,.030)
	var third_start:=mix.installs
	f.update_roll(15.,true,0,"BASALT",pos,false,false,.010)
	check(mix.installs==third_start and mix.assigned.has("GRASS") and mix.assigned.has("DIRT"),"third rapid material defers while both players audible")
	f.update_roll(15.,true,0,"ICE",pos,false,true,.010)
	for i in 18:f.update_roll(15.,true,0,"ICE",pos,false,true,.016)
	check(mix.assigned.has("ICE") and mix.desired=="ICE" and not mix.assigned.has("BASALT") and mix.installs==third_start+1 and mix.unsafe_replacements==0,"latest third request wins; only one safe replacement and bounded convergence")
	var chosen:=mix.assigned.find("ICE")
	check((chosen==0 and mix.mix==0. or chosen==1 and mix.mix==1.) and is_equal_approx(mix.players[chosen].volume_db,gain) and mix.players[1-chosen].volume_db==-80.,"settled new material at original loudness, inactive slot silent")
	check(is_equal_approx(f.roll.pitch_scale,pitch*.63) and is_equal_approx(f.roll_secondary.pitch_scale,pitch*.63),"slow-motion pitch exact on both real loop players")
	var before_air:=mix.installs
	f.update_roll(15.,true,4,"ICE",pos,true,false,.016)
	check(f.roll.volume_db==-80. and f.roll_secondary.volume_db==-80. and f.wind.volume_db>-45. and mix.envelope==0.,"airborne immediate rolling silence; usual wind unchanged")
	f.update_roll(15.,true,4,"ICE",pos,false,false,.010)
	check(mix.envelope>0. and mix.envelope<1. and mix.installs==before_air and mix.players[chosen].volume_db<gain,"grounded resume uses short smooth attack and same loaded material")
	f.update_roll(15.,false,4,"DIRT",pos,false,false,.016)
	check(f.roll.volume_db==-80. and f.roll_secondary.volume_db==-80. and f.wind.volume_db==-80. and mix.envelope==0.,"pause/result/replay running=false silences both plus wind")
	f.muted=true
	var before_muted:=mix.installs
	f.update_roll(15.,true,4,"WATER",pos,false,false,.016)
	check(f.roll.volume_db==-80. and f.roll_secondary.volume_db==-80. and f.wind.volume_db==-80. and f.ambience.volume_db==-80. and mix.desired=="WATER" and mix.installs==before_muted and mix.unsafe_replacements==0,"mute both players and all old layers; no restarting inaudible material chatter" )
	f.muted=false
	f.update_roll(15.,true,4,"WATER",pos,false,false,.020)
	check(mix.envelope>0. and mix.envelope<1. and mix.assigned.has("WATER") and f.active_bed=="alpine","unmute safely resumes target and untouched alpine bed")
	# Rapid seam alternation between the current two loaded streams:
	# preserve both WAV assignments and exact original volume power while
	# moving the transition target many times.
	for i in 12:f.update_roll(15.,true,4,"WATER",pos,false,false,.016)
	var before_seam:=mix.installs;var bounded:=true
	for i in 100:
		var surf:="DIRT" if i%2==0 else "WATER"
		f.update_roll(15.,true,4,surf,pos,false,false,.006)
		for p in mix.players:bounded=bounded and p.volume_db>=-80.001 and p.volume_db<=gain+.001
	check(mix.installs==before_seam and mix.unsafe_replacements==0 and bounded,"100 rapid two-material reversals keep both actual WAV streams and bounded gain")
	var sequence:=["GRASS","DIRT","BASALT","POWDER","ICE","WATER","LAVA"]
	var before_chatter:=mix.installs
	for i in 180:
		f.update_roll(15.,true,4,sequence[i%sequence.size()],pos,false,false,.007)
		for p in mix.players:bounded=bounded and is_finite(p.volume_db) and p.volume_db>=-80.001 and p.volume_db<=gain+.001
	for i in 36:f.update_roll(15.,true,4,"POWDER",pos,false,false,.012)
	var powder:=mix.assigned.find("POWDER")
	check(bounded and mix.unsafe_replacements==0 and powder>=0 and absf(mix.mix-float(powder))<.00001 and mix.players.size()==2 and mix.installs==before_chatter+1,"180 rapid multi-material requests do not churn slots; safely converge to latest, finite bounded gains with exactly two slots")
	var before:=f.audio_events;f.impact(pos,1,13.);f.effect(pos,"water",12.)
	check(f.audio_events==before+3 and f.voices.size()==12,"existing two-layer impact and water event mix not altered")
	# Fixture calls state with explicit elapsed times. Production uses a
	# bounded monotonic real clock; a stalled frame cannot snap the fade.
	check(mix.time_step(.8)==.05 and mix.time_step(0.)==0.,"real time fixture step and long-frame clamp")
	print("ROLL_CROSSFADE_STATE ",JSON.stringify(mix.snapshot()))
	print("ROLL_CROSSFADE_QA ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
