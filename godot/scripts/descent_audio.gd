class_name DescentAudio
extends Node3D
# Hybrid non-musical Foley: licensed real field recordings for surface detail,
# material contact, splashes and ambience, plus original synthetic tire resonance.
var samples: Array[AudioStreamWAV]=[]
const RollingMaterialFade=preload("res://scripts/rolling_material_crossfade.gd")
var roll: AudioStreamPlayer3D
var roll_secondary:AudioStreamPlayer3D
var rolling_fade:RollingMaterialFade
var ambience: AudioStreamPlayer
var wind: AudioStreamPlayer
var field_beds: Dictionary={}
var recorded_bank_count:=0
var small_splash:AudioStreamWAV
var active_bed:=""
var effects: Dictionary={}
var surfaces: Dictionary={}
var voices: Array[AudioStreamPlayer3D]=[]
var wildlife_voices: Array[AudioStreamPlayer3D]=[]
var wildlife_samples: Dictionary={}
var wildlife_events:=0
var wildlife_next_call:=1.5
var wildlife_recent: Dictionary={}
var output_surface:="GRASS"
var audio_events:=0
var muted:=false:
	set(value):
		muted=value
		if value:
			for voice in voices+wildlife_voices:
				if is_instance_valid(voice): voice.stop()
			if is_instance_valid(roll): roll.volume_db=-80
			if rolling_fade!=null:rolling_fade.silence()
			if is_instance_valid(ambience): ambience.volume_db=-80
			if is_instance_valid(wind): wind.volume_db=-80

func _ready() -> void:
	for kind in 3:
		samples.append(_impact_sample(kind))
	for k in ["GRASS","DIRT","BASALT","POWDER","ICE","WATER","LAVA"]:
		var file:String={"GRASS":"roll_grass","DIRT":"roll_dirt","BASALT":"roll_basalt","POWDER":"roll_powder","WATER":"roll_water"}.get(k,"")
		surfaces[k]=_field(file,true) if not file.is_empty() else null
		if surfaces[k]==null: surfaces[k]=_rolling_sample(k)
	for k in ["water","wing","landing","wood","metal","stone"]:
		var file:String={"water":"splash_large","wing":"wing_takeoff","landing":"landing","wood":"impact_wood","metal":"impact_metal","stone":"impact_stone"}.get(k,"")
		effects[k]=_field(file) if not file.is_empty() else null
		if effects[k]==null: effects[k]=_transient(k)
	for cue in ["cow_moo","sheep_bleat","corvid_call"]:
		var sample:=_field(cue)
		if sample: wildlife_samples[cue]=sample
	effects["ring_pickup"]=preload("res://scripts/route_ring_sound.gd").chime(false)
	effects["ring_chain"]=preload("res://scripts/route_ring_sound.gd").chime(true)
	small_splash=_field("splash_small")
	if small_splash==null: small_splash=effects["water"]
	for k in ["meadow","alpine","gale","wind"]:
		var field:=_field(k,true)
		if field: field_beds[k]=field
		else: field_beds[k]=_atmosphere(k=="wind")
	roll=AudioStreamPlayer3D.new()
	roll.stream=surfaces["GRASS"]
	roll.bus="Rolling"
	roll.unit_size=8.0
	roll.max_distance=42.0
	roll.volume_db=-80
	add_child(roll)
	if RollingMaterialFade.enabled():
		roll_secondary=AudioStreamPlayer3D.new();roll_secondary.name="RollingMaterialSecondary"
		roll_secondary.bus="Rolling";roll_secondary.unit_size=8.0;roll_secondary.max_distance=42.0;roll_secondary.volume_db=-80
		add_child(roll_secondary)
		rolling_fade=RollingMaterialFade.new();rolling_fade.configure(roll,roll_secondary,surfaces)

	ambience=AudioStreamPlayer.new()
	ambience.stream=field_beds["meadow"]
	ambience.bus="Ambience"
	active_bed="meadow"
	ambience.volume_db=-80
	add_child(ambience)
	wind=AudioStreamPlayer.new()
	wind.stream=field_beds["wind"]
	wind.bus="Ambience"
	wind.volume_db=-80
	add_child(wind)
	# Bounded reusable spatial voice pool prevents collision storms flooding audio.
	for i in 12:
		var voice:=AudioStreamPlayer3D.new()
		voice.bus="Impact"
		voice.unit_size=7.0
		voice.max_distance=75.0
		voice.doppler_tracking=AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		add_child(voice)
		voices.append(voice)
	# Separate, quiet ambient voices can't evict impact sounds.
	for i in 3:
		var voice:=AudioStreamPlayer3D.new()
		voice.bus="Ambience"
		voice.unit_size=4.0
		voice.max_distance=42.0
		add_child(voice)
		wildlife_voices.append(voice)
	if DisplayServer.get_name()!="headless":
		roll.play()
		ambience.play()
		wind.play()

func _field(file:String,looped:=false) -> AudioStreamWAV:
	var path:="res://assets/audio/field/"+file+".wav"
	if not ResourceLoader.exists(path): return null
	var stream:=load(path) as AudioStreamWAV
	if stream==null or stream.format!=AudioStreamWAV.FORMAT_16_BITS: return null
	recorded_bank_count+=1
	if looped:
		stream=stream.duplicate() as AudioStreamWAV
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=stream.data.size()/(4 if stream.stereo else 2)
	return stream

func _wave(frames: PackedFloat32Array, looped: bool=false) -> AudioStreamWAV:
	var bytes:=PackedByteArray()
	bytes.resize(frames.size()*2)
	for i in frames.size():
		bytes.encode_s16(i*2,roundi(clampf(frames[i],-0.98,0.98)*32767.0))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=22050
	wave.data=bytes
	if looped:
		wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin=0
		wave.loop_end=frames.size()
	return wave

func _impact_sample(kind: int) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=12371+kind*15
	var frames:=PackedFloat32Array()
	var smooth:=0.0
	for i in 15435:
		var t:=float(i)/22050.0
		var n:=rng.randf_range(-1,1)
		smooth=lerpf(smooth,n,0.19)
		var crack:=exp(-t*24.0)*n*0.36
		var thud:=sin(TAU*(65.0+kind*18.0)*t)*exp(-t*13.0)*0.43
		var ring:=0.0
		if kind==1:
			ring=(sin(TAU*410.0*t)+0.4*sin(TAU*733.0*t))*exp(-t*8.0)*0.19
		elif kind==2:
			ring=smooth*exp(-t*7.0)*0.33
		else:
			ring=(n-smooth)*exp(-t*35.0)*(0.5+0.5*sin(t*410.0))*0.15
		frames.append((crack+thud+ring)*minf(1.0,t*850.0))
	return _wave(frames)

func _rolling_sample(surface: String) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=410+absi(surface.hash())%10000
	var frames:=PackedFloat32Array()
	var low:=0.0
	var mid:=0.0
	var response:float={"GRASS":0.040,"DIRT":0.10,"BASALT":0.15,"POWDER":0.025,"ICE":0.14,"WATER":0.05,"LAVA":0.19}[surface]
	for i in 22050:
		var t:=float(i)/22050.0
		var n:=rng.randf_range(-1,1)
		low=lerpf(low,n,response)
		mid=lerpf(mid,n,0.28)
		var grain: float=(n-mid)*0.20 if surface in ["DIRT","BASALT","LAVA"] else (mid-low)*0.12
		if surface=="POWDER": grain*=0.45
		if surface=="ICE": grain=(n-mid)*0.07+sin(TAU*183.0*t+0.7*sin(TAU*31*t))*0.03
		if surface=="WATER": grain=(mid-low)*0.28*(0.6+0.4*sin(TAU*4*t))
		var seam:=minf(1.0,minf(t,1.0-t)*30.0)
		frames.append((low*0.52+grain+0.06*sin(TAU*49.0*t))*seam)
	return _wave(frames,true)

func _transient(kind:String) -> AudioStreamWAV:
	# Original layered foley: water sheet + droplets, flutter, rubber landing,
	# and a second independent resonance layer for wood/metal/stone.
	var rng:=RandomNumberGenerator.new()
	rng.seed=9153+absi(kind.hash())%10000
	var frames:=PackedFloat32Array()
	var a:=0.0
	var b:=0.0
	for i in 19845:
		var t:=float(i)/22050.0
		var n:=rng.randf_range(-1.0,1.0)
		a=lerpf(a,n,0.045)
		b=lerpf(b,n,0.32)
		var value:=0.0
		match kind:
			"water":
				value=(n-a)*0.30*exp(-t*5.5)*(1.0-exp(-t*35.0))+b*0.24*exp(-t*2.9)*(0.4+0.6*pow(sin(TAU*17*t),2.0))+a*0.5*exp(-t*7.0)
			"wing":
				value=(b-a)*0.48*exp(-t*9.0)*(0.4+0.6*pow(sin(TAU*5.0*t),2.0))+a*0.19*exp(-t*12)
			"landing":
				value=sin(TAU*53*t)*exp(-t*14)*0.45+a*0.5*exp(-t*6.8)+(n-b)*0.12*exp(-t*24)
			"wood":
				value=(n-b)*exp(-t*16)*0.38*(0.5+0.5*sin(t*198))+sin(TAU*116*t)*exp(-t*15)*0.16
			"metal":
				value=(sin(TAU*392*t)+0.4*sin(TAU*719*t)+0.25*sin(TAU*1317*t))*exp(-t*7.8)*0.20+(n-b)*exp(-t*26)*0.24
			"stone":
				value=b*0.49*exp(-t*9.0)+sin(TAU*79*t)*exp(-t*17)*0.24
		frames.append(value*minf(1,t*650))
	return _wave(frames)

func _atmosphere(gust:bool) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=7115 if gust else 7116
	var frames:=PackedFloat32Array()
	var smooth:=0.0
	var band:=0.0
	for i in 88200:
		var t:=float(i)/22050
		var n:=rng.randf_range(-1,1)
		smooth=lerpf(smooth,n,0.018 if gust else 0.006)
		band=lerpf(band,n,0.10 if gust else 0.032)
		var breath:=0.70+0.17*sin(TAU*t/4.0)+0.13*sin(TAU*t/2.0)
		frames.append((smooth*0.76+(band-smooth)*(0.33 if gust else 0.18))*breath*minf(1,minf(t,4-t)*12))
	return _wave(frames,true)

func _play_voice(p: Vector3,stream: AudioStreamWAV,db:float,pitch:float) -> void:
	audio_events+=1
	if muted or DisplayServer.get_name()=="headless": return
	var player:=voices[0]
	for v in voices:
		if not v.playing:
			player=v
			break
		elif v.volume_db<player.volume_db: player=v
	player.stop()
	player.global_position=p
	player.stream=stream
	player.volume_db=db
	player.pitch_scale=pitch
	player.play()

func impact(p: Vector3,kind: int,power: float) -> void:
	var k:=clampi(kind,0,2)
	var gain:=clampf(-18.0+power*0.78,-17.0,-4.0)
	var pitch:=clampf(0.90+power*0.009,0.9,1.18)
	_play_voice(p,samples[k],gain,pitch)
	_play_voice(p,effects[["wood","metal","stone"][k]],gain-7.5,pitch*0.91)

func collect_ring(p:Vector3,index:int,chain:bool)->void:
	_play_voice(p,effects["ring_chain" if chain else "ring_pickup"],-11.0,1.0 if chain else 1.0+index*.08)

func effect(p: Vector3,kind:String,power:float) -> void:
	if not effects.has(kind): return
	var cue:AudioStreamWAV=small_splash if kind=="water" and power<8.0 else effects[kind]
	_play_voice(p,cue,clampf(-23.0+power*0.91,-23.0,-4.5),clampf(0.88+power*0.009,0.8,1.22))

func update_roll(speed: float,running: bool,biome: int,surface: String="GRASS",p:Vector3=Vector3.ZERO,airborne:=false,slow:=false,review_real_dt:float=-1.0) -> void:
	if rolling_fade!=null:
		if surfaces.has(surface):output_surface=surface
		var gain:=clampf(-43.0+speed*0.90,-45.0,-12.0)
		var pitch:=clampf(0.54+speed*0.056,0.5,1.78)*(0.63 if slow else 1.0)
		rolling_fade.update(output_surface,gain,pitch,p,running and not airborne and not muted,rolling_fade.time_step(review_real_dt))
	else:
		if surfaces.has(surface) and surface!=output_surface:
			output_surface=surface
			roll.stream=surfaces[surface]
			if DisplayServer.get_name()!="headless": roll.play()
		roll.global_position=p
		roll.volume_db=clampf(-43.0+speed*0.90,-45.0,-12.0) if running and not airborne and not muted else -80.0
		roll.pitch_scale=clampf(0.54+speed*0.056,0.5,1.78)*(0.63 if slow else 1.0)
	var bed: String="meadow" if biome<=0 else ("alpine" if biome in [1,2,4] else "gale")
	if active_bed!=bed:
		active_bed=bed
		ambience.stream=field_beds[bed]
		if DisplayServer.get_name()!="headless": ambience.play()
	ambience.volume_db=-80 if muted else (-26.0 if biome<=1 else -28.0)
	wind.volume_db=clampf(-46.0+speed*0.88+(4.0 if airborne else 0.0),-45.0,-13.0) if running and not muted else -80.0
	wind.pitch_scale=0.76 if slow else clampf(0.7+speed*0.035,0.7,1.5)

func reset_wildlife_calls() -> void:
	wildlife_next_call=1.5
	wildlife_recent.clear()
	for voice in wildlife_voices: voice.stop()

func pause_wildlife(enable: bool) -> void:
	for voice in wildlife_voices: voice.stream_paused=enable

func wildlife_ambient(world: MountainWorld, listener: Vector3) -> Dictionary:
	# Deterministic staggered, proximity-limited calls; no offscreen chorus.
	if world.biome>4 or world.life_clock<wildlife_next_call or muted: return {}
	wildlife_next_call=world.life_clock+3.0
	var candidates: Array[Dictionary]=[]
	for animal in world.wildlife:
		if animal.broken or animal.kind not in [3,6]: continue
		var distance:=animal.global_position.distance_to(listener)
		if distance<32.0 and float(wildlife_recent.get(animal.target_id,-100.0))+20.0<world.life_clock:
			candidates.append({"id":animal.target_id,"cue":"cow_moo" if animal.kind==3 else "sheep_bleat","position":animal.global_position+Vector3.UP*0.4,"distance":distance})
	for bird in world.birds:
		if bird.struck or not bird.visible or not is_instance_valid(bird.bird_skeleton): continue
		var distance:=bird.global_position.distance_to(listener)
		if distance<24.0 and float(wildlife_recent.get(bird.bird_id,-100.0))+14.0<world.life_clock:
			candidates.append({"id":bird.bird_id,"cue":"corvid_call","position":bird.global_position,"distance":distance+3.0})
	if candidates.is_empty(): return {}
	candidates.sort_custom(func(a,b):return a.distance<b.distance)
	var chosen: Dictionary=candidates[0]
	if not wildlife_samples.has(chosen.cue): return {}
	wildlife_recent[chosen.id]=world.life_clock
	wildlife_next_call=world.life_clock+4.0+float(absi(String(chosen.id).hash())%30)*0.1
	wildlife_events+=1
	if DisplayServer.get_name()!="headless":
		for voice in wildlife_voices:
			if voice.playing: continue
			voice.global_position=chosen.position
			voice.stream=wildlife_samples[chosen.cue]
			voice.volume_db=-15.0 if chosen.cue=="cow_moo" else -18.0
			voice.pitch_scale=0.96+float(absi(String(chosen.id).hash())%9)*0.01
			voice.play()
			break
	return chosen

func wildlife_impact(p: Vector3, kind: int, speed: float) -> String:
	# A muted grassy contact, not metal/stone or an artificial distress cry.
	_play_voice(p,effects["landing"],clampf(-25.0+speed*0.75,-24.0,-10.0),0.84)
	var cue: String={3:"cow_moo",6:"sheep_bleat"}.get(kind,"")
	if wildlife_samples.has(cue):
		_play_voice(p,wildlife_samples[cue],-17.0,1.04)
		return cue
	return "landing"
