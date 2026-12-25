class_name CareerHitLedger
extends RefCounted
## One stage, many real launches. Unique collision IDs are credited once.
## No timer/launch/terrain roll may create a hit.
const HIT_GOALS:=[3,4,5,6,7,8]
const SPEED_GOALS:=[40,50,60,70,80,95]
const DISTANCE_GOALS:=[65,70,80,90,100,115]
const TEN_HIT_GOAL:=10
const COMBO_GOAL:=3
const HIT_REWARD:=300
const SPEED_REWARD:=100
const COMBO_REWARD:=120
const DISTANCE_REWARD:=75
var stage:=0
var hits:Dictionary={}
var hit_combo:=0
var best_combo:=0
var last_hit_time:=-99.0
var best_speed_kmh:=0.0
var best_distance:=0.0
var speed_points:=0
var rewards:Dictionary={}
var volleys:=1
var launches:=0

static func hit_goal_for(index:int)->int:
	return HIT_GOALS[index] if index>=0 and index<HIT_GOALS.size() else 0

func reset(index:int)->void:
	stage=clampi(index,0,HIT_GOALS.size()-1)
	hits.clear()
	hit_combo=0
	best_combo=0
	last_hit_time=-99.0
	best_speed_kmh=0.0
	best_distance=0.0
	speed_points=0
	rewards.clear()
	volleys=1
	launches=0

func begin_launch()->void:
	hit_combo=0
	last_hit_time=-99.0
	launches+=1

func refill()->void:volleys+=1

func hit(id:String,category:String,speed:float,impulse:float,shot_time:float)->bool:
	if id.is_empty() or hits.has(id) or not is_finite(speed) or not is_finite(impulse) or speed<1.2 or impulse<=0.0:return false
	hits[id]={"category":category,"speed_mps":speed,"evidence_ns":impulse,"launch":launches}
	hit_combo=hit_combo+1 if shot_time-last_hit_time<=2.0 else 1
	last_hit_time=shot_time
	best_combo=maxi(best_combo,hit_combo)
	return true

func observe(speed_mps:float,distance_m:float)->void:
	if is_finite(speed_mps):best_speed_kmh=maxf(best_speed_kmh,maxf(0.0,speed_mps)*3.6)
	if is_finite(distance_m):best_distance=maxf(best_distance,distance_m)

func claim_rewards()->Dictionary:
	# Positive speed PB contribution once per distinct increment; repeated
	# identical shots cannot farm this source. Other rewards are one-time.
	var result:Dictionary={}
	var earned_speed:=mini(150,int(best_speed_kmh*1.5))
	if earned_speed>speed_points:
		result["SPEED PB"]=earned_speed-speed_points
		speed_points=earned_speed
	for key in ["TEN HITS","SPEED TARGET","COMBO TRIPLE","DISTANCE TARGET"]:
		if rewards.has(key):continue
		var reached:=false
		var points:=0
		match key:
			"TEN HITS":reached=hits.size()>=TEN_HIT_GOAL;points=HIT_REWARD
			"SPEED TARGET":reached=best_speed_kmh>=SPEED_GOALS[stage];points=SPEED_REWARD
			"COMBO TRIPLE":reached=best_combo>=COMBO_GOAL;points=COMBO_REWARD
			"DISTANCE TARGET":reached=best_distance>=DISTANCE_GOALS[stage];points=DISTANCE_REWARD
		if reached:
			rewards[key]=true
			result[key]=points
	return result

func snapshot()->Dictionary:
	return {"hit_count":hits.size(),"hit_goal":HIT_GOALS[stage],"hit_ids":hits.keys(),"best_combo":best_combo,
		"best_speed_kmh":best_speed_kmh,"best_distance_m":best_distance,"ten_hit_badge":rewards.has("TEN HITS"),
		"speed_badge":rewards.has("SPEED TARGET"),"combo_badge":rewards.has("COMBO TRIPLE"),"distance_badge":rewards.has("DISTANCE TARGET"),
		"volleys":volleys,"launches":launches,"speed_points":speed_points}

func status()->String:
	return "10 HITS %d/10  ·  SPEED %d/%d km/h  ·  COMBO %d/3  ·  DIST %d/%dm"%[mini(hits.size(),10),roundi(best_speed_kmh),SPEED_GOALS[stage],mini(best_combo,3),roundi(best_distance),DISTANCE_GOALS[stage]]
