class_name CareerRuntime
extends RefCounted
## Opt-in realistic career adapter; legacy tire indices are not career IDs.
const Art=preload("res://scripts/career_tire_art.gd")
const Progress=preload("res://scripts/career_progress.gd")
const DevSession=preload("res://scripts/developer_sandbox_session.gd")
const Fittings=preload("res://scripts/tire_fittings.gd")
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
var temporary_liveries:Dictionary={}
var temporary_fittings:Dictionary={}
var developer_livery_preview:=false
var attempt_fitting_id:="stock"
const LIVERY_CATALOG_PATH="res://scripts/tire_livery_catalog.gd"
func setup(capture:bool)->void:
	if DevSession.enabled:
		progress=Progress.new();progress.developer_sandbox=true;mode=Progress.Mode.PRACTICE
		read_only=true;selected_id="child_bike";attempt_serial=-1;selected_choice=0;attempt_choice=0;stage_choice=-1;stage_tire_id="";last_result={}
		temporary_liveries.clear();temporary_fittings.clear();attempt_fitting_id="stock";developer_livery_preview=true;return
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
	temporary_liveries.clear();temporary_fittings.clear();developer_livery_preview=false;attempt_fitting_id="stock"
func exploring()->bool:return mode==Progress.Mode.EXPLORE
# Developer UI may opt into all cosmetics only on an already read-only
# runtime. It does not award or persist the colors or touch tire eligibility.
func set_developer_livery_preview(enabled:bool)->bool:
	if (enabled and not read_only) or attempt_serial>=0 or not progress.active_attempt.is_empty():return false
	developer_livery_preview=enabled;temporary_liveries.clear();temporary_fittings.clear();return true
func livery_available(tire_id:String,design_id:int)->bool:
	if tire_id not in Progress.TIRE_IDS or design_id<0 or design_id>2:return false
	return (developer_livery_preview and read_only) or design_id in progress.available_liveries(tire_id)
func livery_for(tire_id:String="")->int:
	var id:=selected_id if tire_id.is_empty() else tire_id
	var design:=int(temporary_liveries.get(id,progress.livery_for(id)))
	return design if livery_available(id,design) else 0
func choose_livery(tire_id:String,design_id:int)->bool:
	if attempt_serial>=0 or not progress.active_attempt.is_empty() or (not progress.can_select_tire_for_mode(tire_id,mode) and not (developer_livery_preview and read_only)) or not livery_available(tire_id,design_id):return false
	if read_only or mode in [Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]:temporary_liveries[tire_id]=design_id;return true
	if not progress.select_livery(tire_id,design_id):return false
	save();return true
static func livery_catalog()->Script:
	return load(LIVERY_CATALOG_PATH) as Script if ResourceLoader.exists(LIVERY_CATALOG_PATH) else null
static func livery_preset(tire_id:String,design_id:int)->Dictionary:
	var catalog:=livery_catalog()
	if catalog!=null:return catalog.call("preset",Progress.TIRE_IDS.find(tire_id),design_id)
	return {"id":design_id,"name":"STOCK" if design_id==0 else "PREMIUM %02d"%design_id,"accent":Color("#a6afb7"),"description":"Appearance preview"}
static func livery_thumbnail(tire_id:String,design_id:int)->String:
	var catalog:=livery_catalog()
	if catalog!=null:return str(catalog.call("thumbnail_path",Progress.TIRE_IDS.find(tire_id),design_id))
	return "res://assets/career_tires/garage/"+tire_id+".png" if design_id==0 else ""
static func apply_livery_material(mat:ShaderMaterial,tire_id:String,design_id:int)->bool:
	if mat==null:return false
	var catalog:=livery_catalog()
	if catalog!=null:return bool(catalog.call("apply_material",mat,Progress.TIRE_IDS.find(tire_id),design_id))
	return design_id==0
static func livery_material(spec:Dictionary,design_id:int)->ShaderMaterial:
	var mat:=Art.material(spec)
	apply_livery_material(mat,str(spec.get("id","")),design_id)
	return mat
func fitting_preference_available(tire_id:String,level:int)->bool:
	return tire_id in Progress.TIRE_IDS and level in [0,1,2] and ((developer_livery_preview and read_only) or progress.fitting_preference_available(tire_id,level))
func fitting_preference_for(tire_id:String="")->int:
	var id:=selected_id if tire_id.is_empty() else tire_id;var level:=int(temporary_fittings.get(id,progress.fitting_preference_for(id)))
	return level if fitting_preference_available(id,level) else 0
func fitting_recordless()->bool:
	return mode in [Progress.Mode.PRACTICE,Progress.Mode.EXPLORE]
func developer_fitting_recordless()->bool:
	return read_only and developer_livery_preview and fitting_recordless()
func resolved_fitting_id(tire_id:String="")->String:
	var id:=selected_id if tire_id.is_empty() else tire_id
	var requested:=Fittings.id_for_level(id,fitting_preference_for(id))
	if attempt_serial>=0:
		var a:=progress.active_attempt
		if a.is_empty() or a.serial!=attempt_serial or a.tire_id!=id or a.mode!=mode:return "stock"
		requested=attempt_fitting_id
	# A stored selection alone is NOT permission to change physical stats.
	# Scored clean/mastery remain stock; DEV is explicitly read-only +
	# recordless and never manufactures a mastery medal or saved entitlement.
	return requested if Fittings.allowed(requested,id,progress,mode,fitting_recordless(),developer_fitting_recordless()) else "stock"
func fitting_grip(surface:String,tire_id:String="")->float:
	var id:=selected_id if tire_id.is_empty() else tire_id
	var kind:="BASALT" if surface in ["ROCK","ROAD_HARD"] else "DIRT" if surface=="ROAD_NATURAL" else surface
	return Fittings.grip_multiplier(resolved_fitting_id(id),id,kind,progress,mode,fitting_recordless(),developer_fitting_recordless())
func fitting_yield(material:String,tread_contact:bool)->float:
	return Fittings.yield_energy_multiplier(resolved_fitting_id(),selected_id,material,tread_contact,progress,mode,fitting_recordless(),developer_fitting_recordless())
func brittle_fitting_yield(original_j:float,approach_energy_j:float,measured:Dictionary,material:String,momentum_ok:bool)->float:
	if not momentum_ok or original_j<=0.0 or approach_energy_j>=original_j:return original_j
	var work:=float(measured.get("normal_work_j",0.))
	if not is_finite(work) or work<=0.0:return original_j
	var lowered:=original_j*fitting_yield(material,bool(measured.get("tread_contact",false)))
	return lowered if lowered<original_j and approach_energy_j>=lowered and work>=lowered else original_j
func choose_fitting_preference(tire_id:String,level:int)->bool:
	if attempt_serial>=0 or not progress.active_attempt.is_empty() or not fitting_preference_available(tire_id,level):return false
	if read_only or mode==Progress.Mode.EXPLORE:
		temporary_fittings[tire_id]=level;return true
	if not progress.select_fitting_preference(tire_id,level):return false
	save();return true
func stock_spec()->Dictionary:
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
func spec()->Dictionary:
	var s:=stock_spec()
	if s.is_empty():return s
	var fitting:=resolved_fitting_id()
	if fitting=="stock":return s
	var adjusted:=Fittings.adjusted_spec(s,fitting,progress,mode,fitting_recordless(),developer_fitting_recordless())
	adjusted["mechanical_fitting_id"]=fitting
	return adjusted
func fitted_inertia(s:Dictionary)->Vector3:
	var id:=str(s.get("id",""));var fitting:=resolved_fitting_id(id)
	if fitting=="stock" or str(s.get("mechanical_fitting_id","stock"))!=fitting:return ring_inertia(s)
	# Recover the unfitted mass at *this* actual tire size, including a
	# legitimate size-mutator scale. Apply added exterior ring inertia once.
	var base:=s.duplicate(true);base.mass=float(s.mass)/(1.+float(Fittings.lookup(fitting).mass_fraction))
	return Fittings.ring_inertia(base,ring_inertia(base),fitting,progress,mode,fitting_recordless(),developer_fitting_recordless())
func mount_fitting_visual(mesh:Node3D,s:Dictionary)->void:
	if not is_instance_valid(mesh):return
	var existing:=mesh.get_node_or_null("MechanicalFitting")
	if existing!=null:mesh.remove_child(existing);existing.queue_free()
	var id:=str(s.get("id",""));var fitting:=resolved_fitting_id(id)
	if fitting=="stock" or str(s.get("mechanical_fitting_id","stock"))!=fitting:return
	var visual:=Fittings.build_visual(fitting,id);mesh.add_child(visual)
	var base:=Art.lookup(id);visual.scale=Vector3.ONE*float(s.radius)/float(base.radius)
func install_ready_fitting(body:RigidBody3D,mesh:Node3D,s:Dictionary,surface:String)->bool:
	# The frozen launch body is the sole place a new selected fitting can
	# change mass, inertia or restitution. Nothing can equip mid-roll.
	if not is_instance_valid(body) or not body.freeze or s.is_empty():return false
	var id:=str(s.get("id",""));var fitting:=resolved_fitting_id(id)
	if str(s.get("mechanical_fitting_id","stock"))!=fitting:return false
	body.mass=float(s.mass);body.inertia=fitted_inertia(s)
	if body.physics_material_override==null:body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.bounce=float(s.bounce)
	body.physics_material_override.friction=float(s.friction)*fitting_grip(surface,id)
	body.set_meta("mechanical_fitting_id",fitting)
	mount_fitting_visual(mesh,s)
	return true
func update_rolling_fitting_grip(body:RigidBody3D,surface:String,stock_friction:float)->bool:
	if not is_instance_valid(body) or body.freeze or body.physics_material_override==null:return false
	var fitting:=resolved_fitting_id()
	if fitting=="stock" or str(body.get_meta("mechanical_fitting_id","stock"))!=fitting:return false
	var effective:=stock_friction*fitting_grip(surface)
	if is_equal_approx(body.physics_material_override.friction,effective):return false
	body.physics_material_override.friction=effective;return true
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
	if progress.developer_sandbox and next_mode!=Progress.Mode.PRACTICE:return false
	if next_mode==Progress.Mode.MASTERY and not progress.mastery_unlocked():return false
	cancel()
	if mode!=next_mode: selected_choice=0;temporary_liveries.clear();temporary_fittings.clear()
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
	return {"career_mode":mode,"career_mode_name":MODES[mode],"career_tire_id":a.get("tire_id",selected_id),"career_ability_id":a.get("ability",""),"career_equip_choice":choice,"career_attempt_serial":a.get("serial",-1),"career_livery":livery_for(),"career_fitting":resolved_fitting_id()}

func start_stage()->void:
	cancel()
	stage_choice=-1
	stage_tire_id=""
	if not choice_available(selected_choice):selected_choice=0

func begin(stage:int)->bool:
	if not choice_available(selected_choice) or (stage_choice>=0 and (stage_choice!=selected_choice or stage_tire_id!=selected_id)):return false
	var fitting:=resolved_fitting_id()
	var a:=progress.begin_attempt(stage,selected_id,mode,CHOICE_IDS[selected_choice])
	if a.is_empty():return false
	attempt_serial=a.serial
	attempt_fitting_id=fitting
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
		last_result.mechanical_fitting_id=attempt_fitting_id
	attempt_serial=-1
	attempt_fitting_id="stock"
	attempt_choice=0
	if last_result.get("recorded",false):save()
	return last_result
func cancel()->void:
	if attempt_serial>=0: progress.abandon_attempt(attempt_serial)
	attempt_serial=-1
	attempt_fitting_id="stock"
	attempt_choice=0
func save()->void:
	if not read_only and not exploring() and not progress.developer_sandbox:progress.save_profile()
