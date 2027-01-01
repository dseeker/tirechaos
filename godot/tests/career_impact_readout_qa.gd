extends SceneTree
const R=preload("res://scripts/career_impact_readout.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var script:=load("res://scripts/descent.gd") as Script
	ck(script!=null and script.can_instantiate(),"actual full descent script imports with ordinary autoload owners")
	# Actual recorded first native collision: 0.36kg, 9.5475m/s, .353306Ns
	# at actual120Hz, unchanged source equations from production HUD/record.
	var energy:=.5*.36*pow(9.5475,2.)/1000.
	var force:=.353306*120./1000.
	ck(R.energy(energy,true)=="KE EST.  16 J","actual first small-tire kinetic estimate is not rounded to zero")
	ck(R.load(force,true)=="42 N AVG.","actual first load reads average, not instantaneous peak")
	ck(R.energy(energy,false)=="KE EST.  —" and R.load(force,false)=="— AVG.","unobserved collision explicitly absent")
	for v:Array in [[0.,"0.0 J"],[.0000001,"<0.1 J"],[.0001,"0.1 J"],[.0042,"4.2 J"],[.0164,"16 J"],[.8,"800 J"],[1.,"1.0 kJ"],[15.25,"15.3 kJ"],[INF,"—"],[-1.,"—"]]:
		ck(R.magnitude(v[0],"J")==v[1],"magnitude %s"%str(v[0]))
	ck(R.magnitude(.005,"N")=="5.0 N" and R.magnitude(37.8,"N")=="37.8 kN","same SI units for larger tires and small loads")
	var enabled:=false
	for flag:String in OS.get_cmdline_user_args():
		if flag=="--career-impact-readout-review":enabled=true
	if "--no-career-impact-readout-review" in OS.get_cmdline_user_args():enabled=false
	ck(R.active()==enabled,"actual runtime default/positive/negative flag")
	# Both text spans must fit compact existing cinematic telemetry row.
	var font:=ThemeDB.fallback_font
	for words in [[R.energy(.0164,true),R.load(.0424,true)],[R.energy(1550.,true),R.load(3200.,true)],[R.energy(0.,false),R.load(0.,false)]]:
		ck(font.get_string_size(words[0],HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+font.get_string_size(words[1],HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=215.,"actual text widths fit 225px telemetry row")
	print("CAREER_IMPACT_READOUT_QA %d/%d"%[checks-failures,checks]);quit(1 if failures>0 else 0)
