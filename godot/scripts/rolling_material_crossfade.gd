extends RefCounted
## Two existing-bank spatial loops, equal-power real-time seam blend.
## A third rapid surface change waits for a silent slot; no audible
## loop replacement and no new impact/ambience or physics behavior.
const FLAG:="--rolling-material-crossfade-review"
const FADE_SECONDS:=.14
const ATTACK_SECONDS:=.045
const NEW_MATERIAL_DWELL_SECONDS:=.035
const SILENT_DB:=-80.
var players:Array[AudioStreamPlayer3D]=[]
var bank:Dictionary={}
var assigned:PackedStringArray=["GRASS",""]
var desired:="GRASS"
var desired_stable_seconds:=0.0
var mix:=0.0 # 0 = original slot, 1 = secondary slot
var envelope:=0.0
var last_usec:=0
var installs:=0
var unsafe_replacements:=0
var last_install:Dictionary={}

static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func weights(m:float)->Vector2:
	var angle:=clampf(m,0.,1.)*PI*.5
	return Vector2(cos(angle),sin(angle))

func configure(primary:AudioStreamPlayer3D,secondary:AudioStreamPlayer3D,surfaces:Dictionary)->void:
	players.assign([primary,secondary]);bank=surfaces
	silence()

func time_step(override:float=-1.0)->float:
	var now:=Time.get_ticks_usec()
	var dt:=float(now-last_usec)/1000000.0 if last_usec>0 else 1.0/60.
	last_usec=now
	if override>=0.:dt=override
	# A resumed/long-blocked render frame must not skip the envelope and
	# produce an abrupt gain step. Normal real-time slow motion is unscaled.
	return clampf(dt,0.,.05)

func silence()->void:
	envelope=0.
	for p in players:
		if is_instance_valid(p):p.volume_db=SILENT_DB

func _install(slot:int,surface:String)->void:
	var p:=players[slot]
	if assigned[slot]==surface:return
	var prior:=p.volume_db
	if prior>SILENT_DB+.01:
		unsafe_replacements+=1
		return # fail closed rather than cut an audible stream
	p.stop()
	last_install={"slot":slot,"from":assigned[slot],"to":surface,"previous_db":prior}
	assigned[slot]=surface;installs+=1
	p.stream=bank[surface]
	p.volume_db=SILENT_DB
	if DisplayServer.get_name()!="headless":p.play()

func _apply_gain(base_db:float)->void:
	var w:=weights(mix)*envelope
	for i in 2:
		var amp:float=w[i]
		var gain:=maxf(SILENT_DB,base_db+linear_to_db(maxf(amp,.000001)))
		players[i].volume_db=gain if amp>.000001 else SILENT_DB

func update(surface:String,base_db:float,pitch:float,p:Vector3,audible:bool,dt:float)->void:
	if bank.has(surface):
		if desired!=surface:desired=surface;desired_stable_seconds=0.
		else:desired_stable_seconds=minf(NEW_MATERIAL_DWELL_SECONDS,desired_stable_seconds+dt)
	for player in players:
		player.global_position=p;player.pitch_scale=pitch
	var wanted:=assigned.find(desired)
	if not audible:
		# Pause/mute/airborne remain immediately silent (as before). While
		# silent select the latest material without ever cutting audible PCM.
		silence()
		# Do not churn streams beneath an airborne/paused/muted tire.
		# Prepare latest unloaded material only when ground sound resumes.
		mix=float(wanted) if wanted>=0 else roundf(mix)
		return
	var was_silent:=envelope<=.000001
	if was_silent and wanted<0:
		wanted=1 if mix<.5 else 0
		_install(wanted,desired)
		mix=float(wanted)
	envelope=move_toward(envelope,1.,dt/ATTACK_SECONDS)
	if wanted<0:
		# A stable third material is heard promptly; transient unknown seam
		# classifications do not continually restart silent playback slots.
		if not assigned.has("") and desired_stable_seconds<NEW_MATERIAL_DWELL_SECONDS:
			_apply_gain(base_db);return
		# With both slots still audible, collapse toward the currently louder
		# material until one true endpoint is silent; latest request wins.
		if mix<=.000001:
			players[1].volume_db=SILENT_DB;_install(1,desired);wanted=1
		elif mix>=.999999:
			players[0].volume_db=SILENT_DB;_install(0,desired);wanted=0
		else:
			var dominant:=0. if mix<.5 else 1.
			mix=move_toward(mix,dominant,dt/FADE_SECONDS)
			_apply_gain(base_db);return
	var target:=float(wanted)
	# Reversing toward an already loaded surface never restarts either loop.
	mix=move_toward(mix,target,dt/FADE_SECONDS)
	_apply_gain(base_db)

func snapshot()->Dictionary:
	var w:=weights(mix)
	return {"assigned":assigned.duplicate(),"desired":desired,"desired_stable_seconds":desired_stable_seconds,"mix":mix,"weights":w,"envelope":envelope,"installs":installs,"unsafe_replacements":unsafe_replacements,"last_install":last_install.duplicate(),"volume_db":[players[0].volume_db,players[1].volume_db] if players.size()==2 else []}
