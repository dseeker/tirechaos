extends SceneTree
# Pure source entitlement and save protection; no scene or fake award.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:
 var key:=Dev.new();var completions:=0;var ms:=100
 for c in "CHAOSDE":completions+=int(key.feed(c,ms));ms+=100
 check(completions==0 and key.feed("v",ms),"exact case-insensitive code only at final character")
 key.reset()
 for c in "CHAO":key.feed(c,ms);ms+=100
 check(not key.feed("S",ms+3000) and key.prefix.is_empty(),"stale prefix times out")
 key.reset();key.feed("C",ms);key.feed("!",ms+10)
 check(key.prefix.is_empty() and not key.feed("H",ms+20),"unrelated character clears prefix")
 check(not Dev.enabled,"new process begins with developer mode disabled")
 var normal:=Progress.new()
 check(normal.available_tires()==["child_bike"] and normal.stage_available(0,Progress.Mode.CAREER) and not normal.stage_available(5,Progress.Mode.PRACTICE),"default career remains authentically locked")
 var sandbox:=Progress.new();sandbox.developer_sandbox=true
 check(sandbox.available_tires().size()==15 and sandbox.available_tires_for_mode(Progress.Mode.PRACTICE).size()==15 and sandbox.available_tires_for_mode(Progress.Mode.CAREER).is_empty() and sandbox.available_tires_for_mode(Progress.Mode.MASTERY).is_empty(),"all fifteen genuine tires only in test practice")
 var all_stages:=true
 for i in 6:all_stages=all_stages and sandbox.stage_available(i,Progress.Mode.PRACTICE) and not sandbox.stage_available(i,Progress.Mode.CAREER) and not sandbox.stage_available(i,Progress.Mode.MASTERY)
 check(all_stages and not sandbox.stage_available(6,Progress.Mode.PRACTICE) and not sandbox.stage_available(-1,Progress.Mode.PRACTICE),"all six genuine mountains but no invalid index or career/mastery entry")
 check(sandbox.earned_abilities().size()==10 and sandbox.can_equip("rocket","ultra_mining_truck",Progress.Mode.PRACTICE) and not sandbox.can_equip("rocket","child_bike",Progress.Mode.PRACTICE),"all eligible arcade equips without changing light-tire physical eligibility")
 var a:=sandbox.begin_attempt(5,"ultra_mining_truck",Progress.Mode.PRACTICE,"rocket")
 check(not a.is_empty() and sandbox.begin_attempt(5,"ultra_mining_truck",Progress.Mode.CAREER,"").is_empty(),"real runtime token admits sandbox stage with real tire only")
 var r:=sandbox.finish_attempt(a.get("serial",-1),9000,true,"RUN COMPLETE",8)
 check(r.get("passed",false) and not r.get("recorded",true) and r.tires.is_empty() and r.abilities.is_empty() and sandbox.records.is_empty() and sandbox.clean_stars==[0,0,0,0,0,0] and sandbox.mastery_stars==[0,0,0,0,0,0],"test success never records medals or grants career rewards")
 var path:="user://developer_qa_real_profile.cfg"
 var real:=Progress.new();real.clean_stars[0]=1;real.clean_scores[0]=1100
 check(real.save_profile(path)==OK,"isolated normal career profile saved")
 var before:=FileAccess.get_sha256(path)
 check(sandbox.save_profile(path)==ERR_UNAVAILABLE and sandbox.load_profile(path)==ERR_UNAVAILABLE and FileAccess.get_sha256(path)==before,"sandbox cannot read or write real career profile even through direct API")
 var restored:=Progress.new()
 check(restored.load_profile(path)==OK and restored.clean_stars==[1,0,0,0,0,0] and not restored.developer_sandbox and restored.available_tires().size()==2,"normal exact profile and locks preserved after sandbox")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 print("DEVELOPER SANDBOX PURE QA ",checks-bad,"/",checks)
 quit(bad)
