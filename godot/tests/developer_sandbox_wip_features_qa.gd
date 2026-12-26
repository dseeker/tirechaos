extends SceneTree
# Pure WIP coexistence test: neither normal Free Explore behavior nor livery
# awards are repurposed as persistent developer entitlement.
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:
 var normal:=Progress.new()
 check(normal.available_tires().size()==1 and normal.available_tires_for_mode(Progress.Mode.EXPLORE).size()==15 and normal.stage_available(5,Progress.Mode.EXPLORE),"existing normal Free Explore retains all real stages and tires")
 check(not normal.can_equip("rocket","ultra_mining_truck",Progress.Mode.EXPLORE),"existing Free Explore still disallows arcade equips")
 var e:=normal.begin_attempt(5,"ultra_mining_truck",Progress.Mode.EXPLORE)
 var r:=normal.finish_attempt(e.serial,10000,true,"RUN COMPLETE",8)
 check(not r.recorded and r.stars==0 and r.liveries.is_empty() and normal.records.is_empty(),"existing Free Explore never grants records, medals or cosmetics")
 var dev:=Progress.new();dev.developer_sandbox=true
 check(dev.available_tires_for_mode(Progress.Mode.PRACTICE).size()==15 and dev.available_tires_for_mode(Progress.Mode.EXPLORE).is_empty() and dev.available_tires_for_mode(Progress.Mode.CAREER).is_empty(),"developer entitlement is isolated in practice, not normal Explore or Career")
 check(dev.can_equip("rocket","ultra_mining_truck",Progress.Mode.PRACTICE) and not dev.can_equip("rocket","child_bike",Progress.Mode.PRACTICE),"developer practice keeps physical equip classes")
 var a:=dev.begin_attempt(5,"ultra_mining_truck",Progress.Mode.PRACTICE,"rocket")
 var d:=dev.finish_attempt(a.serial,10000,true,"RUN COMPLETE",8)
 check(not d.recorded and d.liveries.is_empty() and d.tires.is_empty() and d.abilities.is_empty() and dev.records.is_empty() and dev.livery_selections.is_empty(),"developer result never creates real earned cosmetics, tire entitlements, or saved records")
 print("DEVELOPER SANDBOX WIP FEATURES QA ",checks-bad,"/",checks)
 quit(bad)
