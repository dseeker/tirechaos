extends SceneTree
# Pure source policy, not native window proof or render claim.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(label:String,ok:bool)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var v:=Vector2(1600,900)
	ck("actual 1280x720 desktop policy eligible",CareerDesktopWideDock.eligible(v,Vector2(1280,720)))
	ck("44px actual pointer target at scale 0.8",CareerDesktopWideDock.physical_target_logical(v,Vector2(1280,720))==55.)
	ck("actual 1920x1080 desktop policy eligible",CareerDesktopWideDock.eligible(v,Vector2(1920,1080)))
	ck("physical target remains >=44 and never reduces logical 44",CareerDesktopWideDock.physical_target_logical(v,Vector2(1920,1080))==44.)
	ck("actual 1600x900 desktop policy eligible",CareerDesktopWideDock.eligible(v,v))
	ck("actual 2560x1080 wide pixel scaling supported",CareerDesktopWideDock.eligible(v,Vector2(2560,1080)))
	ck("portrait or too short or too physically small retains old owner",not CareerDesktopWideDock.eligible(Vector2(900,1600),Vector2(900,1600)) and not CareerDesktopWideDock.eligible(Vector2(1600,600),Vector2(1600,600)) and not CareerDesktopWideDock.eligible(v,Vector2(800,450)))
	ck("native optional disabled by default and negative wins",not ExperimentalFeatures.requested(CareerDesktopWideDock.ID,PackedStringArray([]),false) and ExperimentalFeatures.requested(CareerDesktopWideDock.ID,PackedStringArray(["--career-desktop-compact-dock-review"]),false) and not ExperimentalFeatures.requested(CareerDesktopWideDock.ID,PackedStringArray(["--career-desktop-compact-dock-review","--no-career-desktop-compact-dock-review"]),false))
	ck("cannot activate without real launch instrument",not ExperimentalFeatures.effective_requested(CareerDesktopWideDock.ID,PackedStringArray(["--career-desktop-compact-dock-review"]),false))
	ck("both source owners required, explicit instrument negative wins",ExperimentalFeatures.effective_requested(CareerDesktopWideDock.ID,PackedStringArray(["--career-desktop-compact-dock-review","--career-launch-instrument"]),false) and not ExperimentalFeatures.effective_requested(CareerDesktopWideDock.ID,PackedStringArray(["--career-desktop-compact-dock-review","--career-launch-instrument","--no-career-launch-instrument"]),false))
	print("CAREER_WIDE_DOCK_POLICY_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
