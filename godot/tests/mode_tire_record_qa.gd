extends SceneTree
# Run only with fresh isolated XDG userdata; no DEV/capture flag.
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func run()->void:
	if FileAccess.file_exists(CareerProgress.SAVE_PATH) or FileAccess.file_exists(AdvancedTireTrials.RECORD_PATH):
		print("RECORD QA refused nonempty userdata");quit(2);return
	var p:=CareerProgress.new();p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[1500,2400,3300,3900,4500,5300]
	check(p.save_profile()==OK,"isolated normal career earned-profile fixture saved")
	var g:AdvancedTireTrials=load("res://scenes/avalanche_artist.tscn").instantiate();root.add_child(g)
	for i in 3:await physics_frame
	var chosen:=not g.choice.developer and not g.choice.recordless() and g.choose_tire("heavy_truck")
	check(chosen,"normal earned same-class selection accepted, not DEV")
	if not chosen:quit(1);return
	g.power_slider.value=9.
	g.offset_slider.value=g.chain_bodies[0].position.z
	check(g.launch(),"actual normal custom tire launch")
	for i in 2400:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.chain_count>0 and g.score>0,"real ordinary contact chain and nonzero score from actual physical run")
	var cfg:=ConfigFile.new()
	check(cfg.load(AdvancedTireTrials.RECORD_PATH)==OK and cfg.get_value("AVALANCHE ARTIST / EXTENDED / AIM REVISION 2 / TIRE heavy_truck","score",0)==g.score,"normal per-tire result persisted separately")
	check(not cfg.has_section_key("AVALANCHE ARTIST / EXTENDED","score") and not cfg.has_section_key("AVALANCHE ARTIST / EXTENDED / AIM REVISION 2","score"),"calibrated legacy record not overwritten")
	print("MODE CLASS RECORD ",g.score," chain=",g.chain_count," QA ",checks-bad,"/",checks)
	quit(bad)
