extends "res://scripts/descent_audio.gd"
## Sound-only adapter for surveyed terrain. Uses the existing licensed field
## bank and spatial voice pool; it never applies forces or awards points.
var airborne_seconds:=0.0
var landing_cooldown:=0.0
var contact_seconds:=0.0
var landings:=0
var water_entries:=0
var target_hits:=0
var last_target_material:=""
var last_landing_power:=0.0

func reset_contact(biome:int)->void:
	airborne_seconds=0.0;landing_cooldown=0.0;contact_seconds=0.0
	landings=0;water_entries=0;target_hits=0;last_target_material="";last_landing_power=0.0
	for voice in voices:voice.stop()
	update_roll(0.0,false,biome)

func observe_body(tire:TireDeformableBody,terrain_group:String,kind_at:Callable,wet:bool,biome:int,delta:float,slow:bool)->void:
	# One strongest valid *actual* ground manifold, not center-height guesses.
	var strongest:Dictionary={}
	for m in tire.surface_manifolds:
		if not is_instance_valid(m.collider) or not m.collider.is_in_group(terrain_group) or float(m.impulse)<=0.0:continue
		if strongest.is_empty() or float(m.impulse)>float(strongest.impulse):strongest=m
	var grounded:=not strongest.is_empty()
	var speed:=tire.linear_velocity.length()
	landing_cooldown=maxf(0.0,landing_cooldown-delta)
	var surface:=output_surface
	if wet:
		surface="WATER";contact_seconds=0.0;airborne_seconds=0.0
	elif grounded:
		surface=String(kind_at.call(strongest.point))
		if surface in ["","ROCK","WATER"]:surface="BASALT"
		# Suppress one-tick solver gaps and repeated resting impulses. Power
		# represents contact impulse per kg, not arbitrary enormous truck mass.
		var jump:=float(strongest.impulse)/maxf(tire.mass,0.01)
		if airborne_seconds>=0.15 and landing_cooldown<=0.0 and jump>=1.2:
			last_landing_power=clampf(jump,1.2,24.0)
			effect(strongest.point,"landing",last_landing_power)
			landings+=1;landing_cooldown=0.45
		airborne_seconds=0.0;contact_seconds=0.08
	else:
		airborne_seconds+=delta;contact_seconds=maxf(0.0,contact_seconds-delta)
	update_roll(speed,true,biome,surface,tire.global_position,not wet and not grounded and contact_seconds<=0.0,slow)

func pond_entry(point:Vector3,speed:float)->void:
	effect(point,"water",speed)
	water_entries+=1

func target_contact(point:Vector3,category:String,speed:float,measured_role:String="")->void:
	# Authored target category, not an identifier guess or score magnitude.
	var wood:bool=category in ["crate","ski_crate","chalet_crate"]
	last_target_material="wood" if wood else "stone"
	if preload("res://scripts/geographic_material_cue.gd").allowed() and measured_role in ["wood","metal","stone"]:
		last_target_material=measured_role
	impact(point,["wood","metal","stone"].find(last_target_material),speed)
	target_hits+=1

func snapshot()->Dictionary:
	return {"landings":landings,"water_entries":water_entries,"target_hits":target_hits,"surface":output_surface,"airborne_seconds":airborne_seconds,"last_landing_power":last_landing_power,"last_target_material":last_target_material,"audio_events":audio_events}
