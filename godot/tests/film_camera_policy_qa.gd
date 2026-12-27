extends SceneTree
var failed:=0
var count:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	count+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	check(FilmLookPolicy.grade_strength(1,2,false,false,true)==0.0,"grade opt-in only")
	check(FilmLookPolicy.grade_strength(1,0,false,true,true)==0.0,"performance neutral")
	check(FilmLookPolicy.grade_strength(1,2,false,true,false)==0.0,"disabled neutral")
	check(is_equal_approx(FilmLookPolicy.grade_strength(1,2,true,true,true),.58),"compat grade lower")
	check(not FilmLookPolicy.compatible_motion(true,3,1,false,"HERO"),"Compatibility never temporal blur")
	check(not FilmLookPolicy.compatible_motion(false,1,1,false,"HERO"),"balanced never velocity blur")
	check(not FilmLookPolicy.compatible_motion(false,2,1,true,"HERO"),"reduce motion disables")
	check(not FilmLookPolicy.compatible_motion(false,2,1,false,"LAUNCH_WIDE"),"planning no blur")
	check(FilmLookPolicy.compatible_motion(false,2,1,false,"HERO"),"native high motion eligible")
	check(FilmLookPolicy.focus_aperture(9,24,true,"WIDE",true,1)==9.0,"wide unchanged")
	check(FilmLookPolicy.focus_aperture(2.4,65,false,"IMPACT_DETAIL",false,1)==2.4,"default detail unchanged")
	check(FilmLookPolicy.focus_aperture(2.4,65,false,"IMPACT_DETAIL",true,1)>=2.0 and FilmLookPolicy.focus_aperture(2.4,65,false,"IMPACT_DETAIL",true,1)<2.4,"bounded selective detail")
	check(FilmLookPolicy.focus_aperture(2.4,40,false,"IMPACT_DETAIL",true,1)==2.4,"short lens unchanged")
	check(FilmLookPolicy.focus_aperture(2.4,65,false,"CHASE_WIDE",true,1)==2.4,"no incidental profiles")
	print("FILM POLICY ",count," checks, ",failed," failures")
	quit(int(failed>0))
