class_name CareerRuntime
extends RefCounted
## Opt-in realistic career adapter; legacy tire indices are not career IDs.
const Art=preload("res://scripts/career_tire_art.gd")
const Progress=preload("res://scripts/career_progress.gd")
const MODES=["Clean career","Mastery replay","Practice (no records)","Free exploration (no records)"]
# Two mutually exclusive size choices share the same earned ability ID.
const CHOICE_IDS=["","time_slow","ghost_tire","size_mutator","size_mutator","tire_cluster","magnetize","ice_studs","flaming","sticky","spring","rocket"]
const CHOICE_LABELS=["NO EQUIP","TIME SLOW","GHOST TIRE","SIZE +","SIZE −","TIRE CLUSTER","MAGNETIZE","ICE STUDS","FLAMING","STICKY","SPRING","ROCKET"]
const CHOICE_POWERS=[CampaignPowerups.Power.NONE,CampaignPowerups.Power.SLOW,CampaignPowerups.Power.GHOST,CampaignPowerups.Power.GROW,CampaignPowerups.Power.SHRINK,CampaignPowerups.Power.CLUSTER,CampaignPowerups.Power.MAGNET,CampaignPowerups.Power.NONE,CampaignPowerups.Power.NONE,CampaignPowerups.Power.NONE,CampaignPowerups.Power.NONE,CampaignPowerups.Power.NONE]
const CHOICE_VARIANTS=[-1,-1,-1,-1,-1,-1,-1,TireSpec.Type.ICE,TireSpec.Type.FLAMING,TireSpec.Type.STICKY,TireSpec.Type.SPRING,TireSpec.Type.ROCKET]
# Proposed game compound/launch parameters (not manufacturer certification).
const FRICTION=[.72,.74,.78,.85,.82,.91,.85,.9,.92,.79,1.08,.96,1.0,.88,.84]
const BOUNCE=[.38,.35,.30,.28,.25,.23,.25,.22,.21,.23,.19,.24,.20,.18,.16]
# Launch apparatus capped by tire bracket; velocity UI is not a fixed impulse.
const MAX_SPEED=[13.,13.5,12.,13.5,14.,14.,14.,12.,12.,12.,10.,11.,9.,8.,7.]
var progress:=Progress.new()
var mode:=Progress.Mode.CAREER
var read_only:=false
var selected_id:="child_bike"
var attempt_serial:=-1
var selected_choice:=0
var attempt_choice:=0
var stage_choice:=-1
var stage_tire_id:=""
var last_result:Dictionary={}
func setup(capture:bool)->void:
	read_only=capture
	if not capture:
		var err:=progress.load_profile()
		if err!=OK: read_only=true
	selected_id=progress.selected_tire
	if not progress.can_select_tire_for_mode(selected_id,mode): selected_id="child_bike"
# Dedicated ephemeral runtime: never read or write the real career profile.
func setup_exploration()->void:
	progress=Progress.new();read_only=true;mode=Progress.Mode.EXPLORE
	selected_id="child_bike";selected_choice=0;attempt_serial=-1;stage_choice=-1;stage_tire_id=""
func exploring()->bool:return mode==Progress.Mode.EXPLORE
func spec()->Dictionary:
	var s:=Art.lookup(selected_id)
	var i:=Progress.TIRE_IDS.find(selected_id)
	if i<0: return {}
	s.friction=FRICTION[i]
	s.bounce=BOUNCE[i]
	s.tread=1.0
	s.linear_damp=.035
	s.angular_damp=.035
	var variant:=variant_type(attempt_serial<0)
	if variant==TireSpec.Type.ICE:
		s.linear_damp=.018
		s.angular_damp=.025
	elif variant==TireSpec.Type.SPRING:
		s.bounce=maxf(float(s.bounce),.84)
	s.max_launch_speed=MAX_SPEED[i]
	return s
static func ring_inertia(s:Dictionary)->Vector3:
	# Uniform annular body approximation, true kg/m dimensions. The Jolt
	# collision envelope remains a cylinder, not a hollow deformable solver.
	var axial:=.5*float(s.mass)*(pow(float(s.radius),2)+pow(float(s.bead_radius),2))
	var diametric:=.5*axial+float(s.mass)*pow(float(s.width),2)/12.0
	return Vector3(diametric,diametric,axial)
func select(index:int)->bool:
	if stage_choice>=0 or index<0 or index>=Progress.TIRE_IDS.size():return false
	var id:String=Progress.TIRE_IDS[index]
	if not progress.select_tire(id,mode):return false
	selected_id=id
	if not choice_available(selected_choice):selected_choice=0
	if mode not in [Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]:save()
	return true
func set_mode(next_mode:int)->bool:
	# Normal career/garage cannot switch to an ephemeral unrestricted mode.
	if exploring() or next_mode==Progress.Mode.EXPLORE:return exploring() and next_mode==Progress.Mode.EXPLORE
	if next_mode<0 or next_mode>=MODES.size():return false
	if next_mode==Progress.Mode.MASTERY and not progress.mastery_unlocked():return false
	cancel()
	if mode!=next_mode: selected_choice=0
	mode=next_mode as Progress.Mode
	if not progress.can_select_tire_for_mode(selected_id,mode):
		selected_id="child_bike"
		progress.select_tire(selected_id,mode)
	if not choice_available(selected_choice):selected_choice=0
	return true
func choice_available(index:int)->bool:
	return index>=0 and index<CHOICE_IDS.size() and progress.can_equip(CHOICE_IDS[index],selected_id,mode)

func choose_equip(index:int)->bool:
	if stage_choice>=0 or attempt_serial>=0 or not choice_available(index):return false
	selected_choice=index
	return true

func selected_power()->int:
	return CHOICE_POWERS[selected_choice] if choice_available(selected_choice) else CampaignPowerups.Power.NONE

func active_choice()->int:
	# Active effects consult the verified token snapshot, never the mutable
	# UI selection or legacy TireSpec index. Mode/class/award checked again.
	var a:=progress.active_attempt
	if attempt_serial<0 or a.is_empty() or a.serial!=attempt_serial:return 0
	if a.mode!=mode or a.tire_id!=selected_id or not progress.can_equip(a.ability,a.tire_id,a.mode):return 0
	if attempt_choice<0 or attempt_choice>=CHOICE_IDS.size() or CHOICE_IDS[attempt_choice]!=a.ability:return 0
	return attempt_choice

func active_power()->int:
	return CHOICE_POWERS[active_choice()]

func variant_type(ready:bool=false)->int:
	var index:=selected_choice if ready and choice_available(selected_choice) else active_choice()
	return CHOICE_VARIANTS[index]

func trace_context()->Dictionary:
	var a:=progress.active_attempt
	var choice:=active_choice()
	return {"career_mode":mode,"career_mode_name":MODES[mode],"career_tire_id":a.get("tire_id",selected_id),"career_ability_id":a.get("ability",""),"career_equip_choice":choice,"career_attempt_serial":a.get("serial",-1)}

func start_stage()->void:
	cancel()
	stage_choice=-1
	stage_tire_id=""
	if not choice_available(selected_choice):selected_choice=0

func begin(stage:int)->bool:
	if not choice_available(selected_choice) or (stage_choice>=0 and (stage_choice!=selected_choice or stage_tire_id!=selected_id)):return false
	var a:=progress.begin_attempt(stage,selected_id,mode,CHOICE_IDS[selected_choice])
	if a.is_empty():return false
	attempt_serial=a.serial
	attempt_choice=selected_choice
	stage_choice=selected_choice
	stage_tire_id=selected_id
	return true
func finish(score:int,objective:bool,reason:String,ability_used:bool=false,stage_metrics:Dictionary={})->Dictionary:
	# The runtime requires the actual ledger's unique target identities,
	# not a naked count from a caller. The pure profile API remains usable
	# for an explicit qualification fixture and old-save migration.
	var ids:Variant=stage_metrics.get("hit_ids",[])
	var verified:Dictionary={}
	if ids is Array:
		for id in ids:
			if id is String and not String(id).is_empty():verified[id]=true
	var hit_count:=int(stage_metrics.get("hit_count",0))
	if verified.size()!=hit_count:hit_count=0
	last_result=progress.finish_attempt(attempt_serial,score,objective,reason,hit_count,stage_metrics)
	if not last_result.is_empty():
		last_result.equip_choice=attempt_choice
		last_result.ability_used=ability_used
	attempt_serial=-1
	attempt_choice=0
	if last_result.get("recorded",false):save()
	return last_result
func cancel()->void:
	if attempt_serial>=0: progress.abandon_attempt(attempt_serial)
	attempt_serial=-1
	attempt_choice=0
func save()->void:
	if not read_only and not exploring():progress.save_profile()
