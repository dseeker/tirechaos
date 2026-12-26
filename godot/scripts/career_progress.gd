class_name CareerProgress
extends RefCounted
## Pure progression state. No dependency on render, physics, legacy tire indices
## or any paid currency. Runtime must start/finish actual attempts through this
## API; all grants derive from completed clean/mastery stage records.

const VERSION:=2
const HitLedger=preload("res://scripts/career_hit_ledger.gd")
const SAVE_PATH:="user://descent_career_v2.cfg"
const LEGACY_PATH:="user://descent_scores.cfg"
enum Mode { CAREER, MASTERY, PRACTICE, EXPLORE }
const STAGE_IDS:=["irish_meadows","highland_run","dolomite_descent","caldera_run","swiss_alps","everest"]
const STAGE_NAMES:=["Irish Meadows","Highland Run","Dolomite Descent","Caldera Run","Swiss Alps","Everest"]
const STAGE_GOALS:=[1100,1750,2500,3000,3400,4000]
const TIRE_IDS:=["child_bike","adult_bike","wheelbarrow","motorcycle","mini_car","luxury_car","suv","forklift","skid_steer","heavy_truck","tractor","monster_truck","quarry_loader","mining_truck","ultra_mining_truck"]
const TIRE_LABELS:=["Child's bicycle","Adult bicycle","Wheelbarrow","Motorcycle","Mini car","Performance car","SUV","Forklift","Skid steer","Heavy truck","Tractor","Monster truck","Quarry loader","Mining truck","Ultra mining truck"]
const CAR_RANK:=4
const LEGENDARY_IDS:=["quarry_loader","mining_truck","ultra_mining_truck"]
const MONSTER_ID:="monster_truck"
# A score/medal reward can accelerate the ladder; ordinary clears always
# unlock the intermediate vehicles by the next stage. Monster reward
# specifically requires a clean 2-star portfolio across all six mountains.
# Legendary tiers are separate mastery achievements, not clean gates.
# [contiguous clears, total stars, alternative ordinary clears]
const TIRE_GATES:=[[0,0,0],[1,1,1],[1,2,2],[2,3,3],[3,3,3],[3,5,4],[4,6,5],[5,5,5],[5,7,6],[5,9,6],[5,10,6]]
const LEGACY_TIRES:=["Standard","Monster","Slick","Tractor","Spare","Ice","Flaming","Sticky","Spring","Rocket"]
const LEGACY_UNLOCK_STAGE:=[0,2,3,4,1,4,3,5,5,6]
# Original special tire mechanics are now optional variants; the five stage
# consumables are optional arcade equips. One slot across both categories.
const ABILITY_IDS:=["time_slow","ghost_tire","size_mutator","tire_cluster","magnetize","ice_studs","flaming","sticky","spring","rocket"]
const ABILITY_LABELS:=["Time Slow","Ghost Tire","Size Mutator","Tire Cluster","Magnetize","Ice Studs","Flaming","Sticky","Spring","Rocket"]
const LEGACY_VARIANTS:={"Ice":"ice_studs","Flaming":"flaming","Sticky":"sticky","Spring":"spring","Rocket":"rocket"}
const MASTERY_MEDAL_GATE:={"time_slow":0,"ghost_tire":1,"size_mutator":3,"tire_cluster":5,"magnetize":7}
const VARIANT_STAGE:={"ice_studs":4,"flaming":3,"sticky":0,"spring":2,"rocket":5}
const PASS_REASONS:=["RUN COMPLETE"] # only physical rest, not a landmark crossing

var clean_stars:Array[int]=[0,0,0,0,0,0]
var clean_scores:Array[int]=[0,0,0,0,0,0]
var mastery_stars:Array[int]=[0,0,0,0,0,0]
var mastery_scores:Array[int]=[0,0,0,0,0,0]
var legacy_stars:Array[int]=[0,0,0,0,0,0]
var legacy_best_score:=0
var legacy_furthest:=0
var legacy_tires: Array[String]=[]
var records:Dictionary={}
var selected_tire:="child_bike"
# Optional V2 cosmetic section; old saves have stock defaults.
var livery_selections:Dictionary={}
var fitting_preferences:Dictionary={}
var attempt_serial:=0
var active_attempt:Dictionary={}
var write_blocked:=false
# Explicit in-memory testing entitlement, never written to a profile.
var developer_sandbox:=false
var load_origin:="new"

static func _integer(value:Variant,maximum:=1000000000) -> int:
	if value is int: return clampi(value,0,maximum)
	if value is float and is_finite(value): return clampi(int(clampf(value,0.0,float(maximum))),0,maximum)
	return 0

static func _six(values:Variant,maximum:int) -> Array[int]:
	var out:Array[int]=[0,0,0,0,0,0]
	if values is Array:
		for i in mini(out.size(),values.size()): out[i]=_integer(values[i],maximum)
	return out

static func _sum(values:Array[int]) -> int:
	var total:=0
	for n in values: total+=n
	return total

static func _contiguous(stars:Array[int]) -> int:
	var n:=0
	for star in stars:
		if star<=0: break
		n+=1
	return n

static func target_for(stage:int) -> int:
	return STAGE_GOALS[stage] if stage>=0 and stage<STAGE_GOALS.size() else 0

static func stars_for(stage:int,score:int,objective_complete:bool,reason:String) -> int:
	var goal:=target_for(stage)
	if goal<=0 or reason not in PASS_REASONS or score<goal: return 0
	if score<ceili(goal*1.15): return 1
	return 3 if objective_complete else 2

func portfolio_stars() -> Array[int]:
	# Old campaign records are preserved for access/base-tire entitlements,
	# but may have used special tires. They never substitute for clean medals.
	var result:Array[int]=[]
	for i in STAGE_IDS.size():
		result.append(maxi(clean_stars[i],maxi(legacy_stars[i],1 if i<legacy_furthest else 0)))
	return result

func cleared_count() -> int:
	return _contiguous(portfolio_stars())

func mastery_unlocked() -> bool:
	return clean_stars.all(func(value): return value>=2)

func mastery_tire_medal(tire_id:String,minimum:int) -> bool:
	# Best recorded successful mastery result with the specified real tire.
	# Stage-independent so large tyres can choose open routes that suit them.
	for stage in STAGE_IDS:
		var record:Dictionary=records.get("mastery:"+stage+":"+tire_id,{})
		if int(record.get("best_stars",0))>=minimum and int(record.get("clears",0))>0: return true
	return false

func legendary_eligible(tire_id:String) -> bool:
	if not mastery_unlocked(): return false
	var full_silver:=mastery_stars.all(func(value):return value>=2)
	match tire_id:
		"quarry_loader": return full_silver
		"mining_truck": return full_silver and _sum(mastery_stars)>=15 and mastery_tire_medal("quarry_loader",2)
		"ultra_mining_truck": return full_silver and _sum(mastery_stars)==18 and mastery_tire_medal("mining_truck",3)
	return false

func available_tires() -> Array[String]:
	var result:Array[String]=[]
	if developer_sandbox:
		result.assign(TIRE_IDS);return result
	var clears:=cleared_count()
	var medals:=_sum(portfolio_stars())
	for i in TIRE_IDS.size():
		var id:String=TIRE_IDS[i]
		var unlocked:=false
		if id==MONSTER_ID: unlocked=mastery_unlocked()
		elif id in LEGENDARY_IDS: unlocked=legendary_eligible(id)
		else:
			var gate:Array=TIRE_GATES[i]
			unlocked=(clears>=gate[0] and medals>=gate[1]) or clears>=gate[2]
		if not unlocked: break
		result.append(id)
	return result

func can_select_tire(tire_id:String) -> bool:
	return tire_id in available_tires()

func available_tires_for_mode(mode:int) -> Array[String]:
	var result:Array[String]=[]
	if developer_sandbox:return available_tires() if mode==Mode.PRACTICE else result
	if mode==Mode.EXPLORE:
		for id in TIRE_IDS:result.append(id)
		return result
	if mode not in [Mode.CAREER,Mode.MASTERY,Mode.PRACTICE]: return result
	if mode==Mode.MASTERY and not mastery_unlocked(): return result
	for id in available_tires():
		if mode==Mode.CAREER and id in LEGENDARY_IDS: continue
		result.append(id)
	return result

func can_select_tire_for_mode(tire_id:String,mode:int) -> bool:
	return tire_id in available_tires_for_mode(mode)

func select_tire(tire_id:String,mode:int=Mode.CAREER) -> bool:
	if not active_attempt.is_empty() or not can_select_tire_for_mode(tire_id,mode): return false
	selected_tire=tire_id
	return true

# One best qualified rest/clear per distinct mountain, irrespective of
# clean/mastery mode. Repeating the same score never farms currency.
func livery_progress(tire_id:String)->Dictionary:
	var points:=0;var medal:=0;var cleared:=0
	if tire_id not in TIRE_IDS:return {"points":0,"medal":0,"cleared":0}
	for stage in STAGE_IDS:
		var best:=0;var stage_medal:=0
		for mode_key in ["clean","mastery"]:
			if mode_key=="mastery" and not mastery_unlocked():continue
			var row:Dictionary=records.get(mode_key+":"+stage+":"+tire_id,{})
			var score:=_integer(row.get("best_score",0));var stars:=_integer(row.get("best_stars",0),3)
			if _integer(row.get("clears",0))<=0 or _integer(row.get("plays",0))<=0 or stars<=0 or score<target_for(STAGE_IDS.find(stage)):continue
			best=maxi(best,score);stage_medal=maxi(stage_medal,stars)
		if stage_medal>0:points+=best;cleared+=1;medal=maxi(medal,stage_medal)
	return {"points":points,"medal":medal,"cleared":cleared}
func available_liveries(tire_id:String)->Array[int]:
	var ids:Array[int]=[]
	if tire_id not in TIRE_IDS:return ids
	ids.append(0)
	var p:=livery_progress(tire_id)
	# Higher achievements imply every lower livery even if a future goal
	# changes independently of the points ladder.
	var tier:=2 if p.points>=2500 or p.medal>=2 else (1 if p.points>=1100 else 0)
	for i in range(1,tier+1):ids.append(i)
	return ids
func livery_gate_text(tire_id:String,design_id:int)->String:
	if tire_id not in TIRE_IDS or design_id<0 or design_id>2:return "Unknown appearance"
	if design_id==0:return "Stock • always available"
	var p:=livery_progress(tire_id)
	var requirement:String=["","1,100 qualified points","2,500 qualified points or a 2-star medal"][design_id]
	return ("Earned • " if design_id in available_liveries(tire_id) else "Earn with this tire • ")+requirement+"  |  %d pts • best %d★"%[p.points,p.medal]
func livery_for(tire_id:String)->int:
	var stored:Variant=livery_selections.get(tire_id,0)
	return int(stored) if stored is int and tire_id in TIRE_IDS and stored in available_liveries(tire_id) else 0
func select_livery(tire_id:String,design_id:int)->bool:
	if not active_attempt.is_empty() or not can_select_tire(tire_id) or design_id not in available_liveries(tire_id):return false
	if design_id==0:livery_selections.erase(tire_id)
	else:livery_selections[tire_id]=design_id
	return true

# Functional fittings are distinct from livery and earned abilities. The
# preference is persistable after genuine clean mastery but is not a launch
# permission: the runtime must independently resolve a recordless context.
func fitting_preference_available(tire_id:String,level:int)->bool:
	return tire_id in TIRE_IDS and level in [0,1,2] and (level==0 or (mastery_unlocked() and can_select_tire(tire_id)))
func fitting_preference_for(tire_id:String)->int:
	var stored:Variant=fitting_preferences.get(tire_id,0)
	return int(stored) if stored is int and fitting_preference_available(tire_id,stored) else 0
func select_fitting_preference(tire_id:String,level:int)->bool:
	if not active_attempt.is_empty() or not can_select_tire(tire_id) or not fitting_preference_available(tire_id,level):return false
	if level==0:fitting_preferences.erase(tire_id)
	else:fitting_preferences[tire_id]=level
	return true

func tire_gate_text(tire_id:String) -> String:
	var index:=TIRE_IDS.find(tire_id)
	if index<0: return "Unknown tire"
	if developer_sandbox:return "DEV SANDBOX • Available for testing only"
	if can_select_tire(tire_id): return "Earned"
	if tire_id==MONSTER_ID: return "Complete all six stages with 2+ clean stars each"
	match tire_id:
		"quarry_loader": return "Complete every mastery stage with 2+ stars"
		"mining_truck": return "Earn 15 mastery stars + 2 stars with Quarry Loader"
		"ultra_mining_truck": return "Earn all 18 mastery stars + 3 stars with Mining Truck"
	var gate:Array=TIRE_GATES[index]
	if gate[0]==gate[2] and gate[1]<=gate[0]: return "Clear %d stage%s"%[gate[0],"" if gate[0]==1 else "s"]
	return "Clear %d stages + %d portfolio stars, or clear %d stages"%[gate[0],gate[1],gate[2]]

func next_tire() -> String:
	var count:=available_tires().size()
	return TIRE_IDS[count] if count<TIRE_IDS.size() else ""

func stage_available(stage:int,mode:int) -> bool:
	if stage<0 or stage>=STAGE_IDS.size(): return false
	if developer_sandbox:return mode==Mode.PRACTICE
	match mode:
		Mode.EXPLORE: return true
		Mode.CAREER,Mode.PRACTICE: return stage<=mini(cleared_count(),STAGE_IDS.size()-1)
		Mode.MASTERY: return mastery_unlocked() and stage<=mini(_contiguous(mastery_stars),STAGE_IDS.size()-1)
	return false

static func _weakest_medal_stage(stars:Array[int])->int:
	# Once the entire tour is available, improve bronze (or missing clean
	# migration proof) before silver, and use the earliest route on ties.
	# All gold falls back to the gentle first stage for optional tire goals.
	var weakest:=0
	for i in range(1,stars.size()):
		if stars[i]<stars[weakest]:weakest=i
	return weakest

func recommended_stage(mode:int) -> int:
	if developer_sandbox:return 0 if mode==Mode.PRACTICE else -1
	if mode==Mode.EXPLORE:return 0
	if mode==Mode.MASTERY:
		if not mastery_unlocked():return -1
		var next:=_contiguous(mastery_stars)
		return next if next<STAGE_IDS.size() else _weakest_medal_stage(mastery_stars)
	if mode not in [Mode.CAREER,Mode.PRACTICE]: return -1
	# Continue an incomplete tour, otherwise guide the weakest clean medal,
	# including silver-to-gold improvements after mastery unlocks.
	var next:=cleared_count()
	if next<STAGE_IDS.size(): return next
	return _weakest_medal_stage(clean_stars)

func earned_abilities() -> Array[String]:
	var result:Array[String]=[]
	if developer_sandbox:
		result.assign(ABILITY_IDS);return result
	if not mastery_unlocked(): return result
	var medals:=_sum(mastery_stars)
	for ability in ABILITY_IDS:
		var eligible:=false
		if MASTERY_MEDAL_GATE.has(ability): eligible=medals>=MASTERY_MEDAL_GATE[ability]
		elif VARIANT_STAGE.has(ability):
			var stage:int=VARIANT_STAGE[ability]
			eligible=clean_stars[stage]>=3 or mastery_stars[stage]>=2
			# Historical unlocks are honoured once the clean mastery gate is
			# reached. Nothing is re-granted as a powered base tire.
			for old in legacy_tires:
				if LEGACY_VARIANTS.get(old,"")==ability: eligible=true
		if eligible: result.append(ability)
	return result

func ability_gate_text(ability:String) -> String:
	if ability not in ABILITY_IDS: return "Unknown ability"
	if developer_sandbox:return "DEV SANDBOX • car tiers and up"
	if not mastery_unlocked(): return "Complete every stage with 2+ clean stars"
	if ability in earned_abilities(): return "Earned • car tiers and up in mastery/practice"
	if MASTERY_MEDAL_GATE.has(ability): return "Earn %d mastery stars"%MASTERY_MEDAL_GATE[ability]
	var stage:int=VARIANT_STAGE[ability]
	return "3 clean stars or 2 mastery stars on "+STAGE_NAMES[stage]

func can_equip(ability:String,tire_id:String,mode:int) -> bool:
	if not can_select_tire_for_mode(tire_id,mode): return false
	if ability.is_empty(): return true
	if developer_sandbox:return mode==Mode.PRACTICE and TIRE_IDS.find(tire_id)>=CAR_RANK and ability in ABILITY_IDS
	if mode==Mode.EXPLORE:return false
	return mode!=Mode.CAREER and mastery_unlocked() and TIRE_IDS.find(tire_id)>=CAR_RANK and ability in earned_abilities()

func begin_attempt(stage:int,tire_id:String,mode:int,ability: String="") -> Dictionary:
	if not active_attempt.is_empty() or not stage_available(stage,mode) or not can_equip(ability,tire_id,mode): return {}
	attempt_serial+=1
	active_attempt={"serial":attempt_serial,"stage":stage,"tire_id":tire_id,"mode":mode,"ability":ability}
	return active_attempt.duplicate()

func abandon_attempt(serial:int) -> bool:
	if active_attempt.is_empty() or active_attempt.serial!=serial: return false
	active_attempt.clear()
	return true

func finish_attempt(serial:int,score:int,objective_complete:bool,reason:String,hit_count:int=0,stage_metrics:Dictionary={}) -> Dictionary:
	if active_attempt.is_empty() or active_attempt.serial!=serial: return {}
	var attempt:=active_attempt.duplicate()
	active_attempt.clear()
	var stage:int=attempt.stage
	var mode:int=attempt.mode
	score=clampi(score,0,1000000000)
	var hit_goal:=HitLedger.hit_goal_for(stage)
	hit_count=clampi(hit_count,0,1000000000)
	var stars:=stars_for(stage,score,objective_complete,reason) if hit_count>=hit_goal and mode!=Mode.EXPLORE else 0
	var before_tires:=available_tires()
	var before_abilities:=earned_abilities()
	var before_mastery:=mastery_unlocked()
	var before_liveries:=available_liveries(attempt.tire_id)
	var recorded:=mode not in [Mode.PRACTICE,Mode.EXPLORE] and not developer_sandbox
	if recorded:
		# Failed completions never set a cleared score; retries don't sum
		# medals or grant another copy of a one-time entitlement.
		var mode_key: String="clean" if mode==Mode.CAREER else "mastery"
		var key: String=mode_key+":"+STAGE_IDS[stage]+":"+attempt.tire_id
		var record:Dictionary=records.get(key,{"plays":0,"clears":0,"best_score":0,"best_stars":0})
		record.plays=mini(1000000000,int(record.plays)+1)
		record.best_hits=maxi(int(record.get("best_hits",0)),hit_count)
		record.best_combo=maxi(int(record.get("best_combo",0)),_integer(stage_metrics.get("best_combo",0)))
		record.best_speed_kmh=maxi(int(record.get("best_speed_kmh",0)),_integer(stage_metrics.get("best_speed_kmh",0)))
		record.best_distance_m=maxi(int(record.get("best_distance_m",0)),_integer(stage_metrics.get("best_distance_m",0)))
		record.ten_hit_badge=bool(record.get("ten_hit_badge",false)) or hit_count>=10
		record.speed_badge=bool(record.get("speed_badge",false)) or bool(stage_metrics.get("speed_badge",false))
		record.combo_badge=bool(record.get("combo_badge",false)) or bool(stage_metrics.get("combo_badge",false))
		record.distance_badge=bool(record.get("distance_badge",false)) or bool(stage_metrics.get("distance_badge",false))
		if stars>0:
			record.clears=mini(1000000000,int(record.clears)+1)
			record.best_score=maxi(record.best_score,score)
			record.best_stars=maxi(record.best_stars,stars)
			if mode==Mode.CAREER:
				clean_scores[stage]=maxi(clean_scores[stage],score)
				clean_stars[stage]=maxi(clean_stars[stage],stars)
			else:
				mastery_scores[stage]=maxi(mastery_scores[stage],score)
				mastery_stars[stage]=maxi(mastery_stars[stage],stars)
		records[key]=record
	var granted_tires:=available_tires().filter(func(id):return id not in before_tires)
	var granted_abilities:=earned_abilities().filter(func(id):return id not in before_abilities)
	return {"attempt":attempt,"score":score,"stars":stars,"passed":stars>0,
		"recorded":recorded,"hits":hit_count,"hit_goal":hit_goal,"challenge_metrics":stage_metrics.duplicate(true),"tires":granted_tires,"abilities":granted_abilities,
		"mastery_unlocked":not before_mastery and mastery_unlocked(),"liveries":available_liveries(attempt.tire_id).filter(func(id):return id not in before_liveries)}

func _migrate_legacy(data:ConfigFile) -> void:
	legacy_best_score=_integer(data.get_value("scores","best",0))
	legacy_furthest=_integer(data.get_value("progress","furthest_stage",0),6)
	legacy_stars=_six(data.get_value("progress","stage_stars",[]),3)
	# If legacy records are partially missing, the persisted furthest-stage
	# unlock still preserves access. A star in a later row is historical only
	# and cannot skip a missing stage unless the old save said it was cleared.
	for i in LEGACY_TIRES.size():
		if LEGACY_UNLOCK_STAGE[i]<=legacy_furthest: legacy_tires.append(LEGACY_TIRES[i])

func _read_current(data:ConfigFile) -> Error:
	var schema:Variant=data.get_value("meta","version",0)
	if schema!=VERSION:
		write_blocked=true
		return ERR_UNAVAILABLE
	clean_stars=_six(data.get_value("career","clean_stars",[]),3)
	clean_scores=_six(data.get_value("career","clean_scores",[]),1000000000)
	mastery_stars=_six(data.get_value("career","mastery_stars",[]),3)
	mastery_scores=_six(data.get_value("career","mastery_scores",[]),1000000000)
	legacy_stars=_six(data.get_value("legacy","stage_stars",[]),3)
	legacy_best_score=_integer(data.get_value("legacy","best_score",0))
	legacy_furthest=_integer(data.get_value("legacy","furthest_stage",0),6)
	var migrated:Variant=data.get_value("legacy","tires",[])
	if migrated is Array:
		for tire in LEGACY_TIRES:
			if tire in migrated: legacy_tires.append(tire)
	# Ratings cannot be stronger than their accompanying score. Keep the
	# historical V1 medals separately; validate only V2 clean/mastery records.
	for i in STAGE_IDS.size():
		var maximum:=stars_for(i,clean_scores[i],true,"RUN COMPLETE")
		clean_stars[i]=mini(clean_stars[i],maximum)
		if clean_stars[i]==0: clean_scores[i]=0
		maximum=stars_for(i,mastery_scores[i],true,"RUN COMPLETE")
		mastery_stars[i]=mini(mastery_stars[i],maximum)
		if mastery_stars[i]==0: mastery_scores[i]=0
	if not mastery_unlocked():
		mastery_stars=[0,0,0,0,0,0]
		mastery_scores=[0,0,0,0,0,0]
	var raw:Variant=data.get_value("career","records",{})
	if raw is Dictionary:
		for mode in ["clean","mastery"]:
			for stage in STAGE_IDS:
				for tire in TIRE_IDS:
					var key:String=mode+":"+stage+":"+tire
					var row:Variant=raw.get(key,{})
					if not row is Dictionary or row.is_empty():continue
					var plays:=_integer(row.get("plays",0))
					var best:=_integer(row.get("best_score",0))
					var medal:=mini(_integer(row.get("best_stars",0),3),stars_for(STAGE_IDS.find(stage),best,true,"RUN COMPLETE"))
					var clears:=mini(plays,_integer(row.get("clears",0)))
					# A malformed row with no actual qualified clear cannot
					# manufacture a medal or cosmetic tier. Preserve its
					# failure/physical best statistics separately.
					if clears<=0:medal=0
					records[key]={"plays":plays,"clears":clears if medal>0 else 0,"best_score":best if medal>0 else 0,"best_stars":medal}
					for field in ["best_hits","best_combo","best_speed_kmh","best_distance_m"]:
						if row.has(field):records[key][field]=_integer(row[field])
					for field in ["ten_hit_badge","speed_badge","combo_badge","distance_badge"]:
						if row.has(field):records[key][field]=bool(row[field])
	attempt_serial=_integer(data.get_value("career","attempt_serial",0))
	var saved_liveries:Variant=data.get_value("cosmetics","liveries",{})
	livery_selections.clear()
	if saved_liveries is Dictionary:
		for id in TIRE_IDS:
			var value:Variant=saved_liveries.get(id,0)
			if value is int and value in [1,2] and can_select_tire(id) and value in available_liveries(id):livery_selections[id]=value
	var saved_fittings:Variant=data.get_value("cosmetics","fittings",{})
	fitting_preferences.clear()
	if saved_fittings is Dictionary:
		for id in TIRE_IDS:
			var value:Variant=saved_fittings.get(id,0)
			if value is int and value in [1,2] and fitting_preference_available(id,value):fitting_preferences[id]=value
	var stored_tire:Variant=data.get_value("career","selected_tire","child_bike")
	if stored_tire is String and can_select_tire(stored_tire): selected_tire=stored_tire
	return OK

func load_profile(path:String=SAVE_PATH,legacy_path:String=LEGACY_PATH) -> Error:
	if developer_sandbox:return ERR_UNAVAILABLE
	# Use a fresh instance when loading a different player/profile.
	if FileAccess.file_exists(path):
		var data:=ConfigFile.new()
		var err:=data.load(path)
		if err==OK and data.has_section_key("meta","version"):
			# An explicit future version is not a corrupt file; never silently
			# replace it with an older backup.
			load_origin="current"
			return _read_current(data)
		if FileAccess.file_exists(path+".previous"):
			var backup:=ConfigFile.new()
			if backup.load(path+".previous")==OK and backup.has_section_key("meta","version"):
				load_origin="recovered"
				return _read_current(backup)
		write_blocked=true
		return ERR_FILE_CORRUPT if err==OK else err
	# The primary may be missing after an interrupted replacement or an
	# external filesystem failure. Prefer the actual known-good previous
	# snapshot over re-migrating legacy or silently starting from zero.
	if FileAccess.file_exists(path+".previous"):
		var backup:=ConfigFile.new()
		var backup_err:=backup.load(path+".previous")
		if backup_err==OK and backup.has_section_key("meta","version"):
			load_origin="recovered"
			return _read_current(backup)
		write_blocked=true
		return ERR_FILE_CORRUPT if backup_err==OK else backup_err
	if FileAccess.file_exists(legacy_path):
		var old:=ConfigFile.new()
		var err:=old.load(legacy_path)
		if err!=OK:
			write_blocked=true
			return err
		_migrate_legacy(old)
		load_origin="migrated"
	return OK

func save_profile(path:String=SAVE_PATH) -> Error:
	if write_blocked or developer_sandbox: return ERR_UNAVAILABLE
	var data:=ConfigFile.new()
	data.set_value("meta","version",VERSION)
	data.set_value("career","clean_stars",clean_stars)
	data.set_value("career","clean_scores",clean_scores)
	data.set_value("career","mastery_stars",mastery_stars)
	data.set_value("career","mastery_scores",mastery_scores)
	data.set_value("career","records",records)
	data.set_value("career","selected_tire",selected_tire)
	data.set_value("career","attempt_serial",attempt_serial)
	data.set_value("cosmetics","liveries",livery_selections)
	data.set_value("cosmetics","fittings",fitting_preferences)
	data.set_value("legacy","best_score",legacy_best_score)
	data.set_value("legacy","furthest_stage",legacy_furthest)
	data.set_value("legacy","stage_stars",legacy_stars)
	data.set_value("legacy","tires",legacy_tires)
	var temp:=path+".tmp"
	var err:=data.save(temp)
	if err!=OK: return err
	# Never replace a known-good backup with the corrupt current file.
	if FileAccess.file_exists(path) and load_origin!="recovered":
		err=DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".previous"))
		if err!=OK:return err
	err=DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))
	if err==OK: load_origin="current"
	return err
