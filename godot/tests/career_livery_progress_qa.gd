extends SceneTree
## Pure profile qualification fixture: tests state/records, not physical gameplay.
const P=preload("res://scripts/career_progress.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label);if not ok:fails+=1
func finish(p:P,stage:int,id:String,mode:int,score:int,objective:bool,reason:String="RUN COMPLETE",hits:int=10)->Dictionary:
	var a:=p.begin_attempt(stage,id,mode)
	return {} if a.is_empty() else p.finish_attempt(a.serial,score,objective,reason,hits)
func run()->void:
	var p:=P.new();var id:="child_bike";var initial:=p.available_tires().duplicate()
	check(p.available_liveries(id)==[0] and p.livery_for(id)==0 and not p.select_livery(id,1),"fresh profile defaults stock, premium locked")
	check(p.available_liveries("invalid").is_empty() and not p.select_livery("invalid",0) and not p.select_livery(id,3),"unknown tire/fourth appearance cannot equip")
	var failed:=finish(p,0,id,P.Mode.CAREER,9999,true,"OUT OF MAP")
	check(not failed.passed and p.available_liveries(id)==[0],"failed off-map score never unlocks cosmetics")
	failed=finish(p,0,id,P.Mode.CAREER,9999,true,"RUN COMPLETE",2)
	check(not failed.passed and p.available_liveries(id)==[0],"insufficient unique hits never awards appearance")
	var first:=finish(p,0,id,P.Mode.CAREER,1100,false)
	check(first.passed and first.liveries==[1] and p.available_liveries(id)==[0,1] and p.livery_for(id)==0,"first qualified completion earns custom but keeps stock equipped")
	check(p.select_livery(id,1) and p.livery_for(id)==1,"earned custom can be selected")
	var repeat:=finish(p,0,id,P.Mode.CAREER,1100,false)
	check(repeat.liveries.is_empty() and p.livery_progress(id).points==1100,"identical repeat cannot farm qualified points")
	var practice:=finish(p,0,id,P.Mode.PRACTICE,9999,true)
	check(not practice.recorded and p.available_liveries(id)==[0,1] and p.livery_progress(id).points==1100,"recordless practice cannot earn cosmetics")
	var explore:=finish(p,5,id,P.Mode.EXPLORE,9999,true)
	check(not explore.recorded and explore.liveries.is_empty() and p.livery_progress(id).points==1100,"free exploration grants no appearances")
	var before_tires:=p.available_tires().duplicate();var before_stars:=p.clean_stars.duplicate();var before_records:=p.records.duplicate(true)
	check(p.select_livery(id,0) and p.select_livery(id,1) and p.available_tires()==before_tires and p.clean_stars==before_stars and p.records==before_records,"cosmetic selection leaves tire entitlements, scores and records unchanged")
	check(not p.select_livery(id,2),"elite unavailable before earned milestone")
	var second:=finish(p,0,id,P.Mode.CAREER,1265,false)
	check(second.stars==2 and second.liveries==[2] and p.available_liveries(id)==[0,1,2],"two-star medal earns elite and includes lower custom")
	check(p.select_livery(id,2) and p.livery_for(id)==2,"elite selected separately, stock still accessible")
	check(p.available_liveries("adult_bike")==[0] and p.livery_for("adult_bike")==0,"cosmetics earned per tire, not granted to next tire")
	var active:=p.begin_attempt(0,id,P.Mode.CAREER)
	check(not active.is_empty() and not p.select_livery(id,0),"mid-attempt appearance changes denied")
	p.abandon_attempt(active.serial)
	var path:="user://livery-profile-fixture.cfg"
	check(p.save_profile(path)==OK,"cosmetic preference saved with existing V2 atomic profile")
	var loaded:=P.new();check(loaded.load_profile(path,"user://missing-legacy-livery.cfg")==OK and loaded.livery_for(id)==2 and loaded.records==p.records,"reload preserves earned choice and records")
	var cfg:=ConfigFile.new();cfg.load(path);cfg.erase_section("cosmetics");cfg.save(path)
	var old:=P.new();check(old.load_profile(path,"user://missing-legacy-livery.cfg")==OK and old.available_liveries(id)==[0,1,2] and old.livery_for(id)==0,"existing V2 save earns retroactive skins but defaults stock")
	cfg.set_value("cosmetics","liveries",{id:3,"adult_bike":2,"bogus":1});cfg.save(path)
	var corrupt:=P.new();check(corrupt.load_profile(path,"user://missing-legacy-livery.cfg")==OK and corrupt.livery_for(id)==0 and corrupt.livery_selections.is_empty(),"unknown four-state/locked/invalid stored choices sanitize to stock")
	var q:=P.new();finish(q,0,id,P.Mode.CAREER,1100,false);var qualified:=finish(q,1,id,P.Mode.CAREER,1750,false)
	check(qualified.passed and q.livery_progress(id).points==2850 and q.available_liveries(id)==[0,1,2],"distinct qualified mountains combine best scores to unlock elite")
	check(initial==[id],"fresh physical tire inventory unchanged")
	for name_text in [path,path+".previous",path+".tmp"]:
		if FileAccess.file_exists(name_text):DirAccess.remove_absolute(ProjectSettings.globalize_path(name_text))
	print("CAREER LIVERY PROGRESSION QA ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
