extends SceneTree
# Shared adapter policy; alignment metadata guard only, not a source scan.
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	check(CinematicLensFX.default_enabled(false,PackedStringArray()),"native default enabled")
	check(not CinematicLensFX.default_enabled(true,PackedStringArray()),"web/compatibility default off")
	check(CinematicLensFX.default_enabled(true,PackedStringArray(["--lens-effects"])),"explicit compatibility opt-in")
	check(not CinematicLensFX.default_enabled(false,PackedStringArray(["--lens-effects","--no-lens-effects"])),"explicit negative wins")
	for compatibility:bool in [false,true]:
		check(not CinematicLensFX.default_enabled(compatibility,PackedStringArray(["--no-lens-effects","--lens-effects"])),"negative wins reverse argument order "+str(compatibility))
		check(not CinematicLensFX.default_enabled(compatibility,PackedStringArray(["--lens-effects","--no-lens-effects"])),"negative wins forward argument order "+str(compatibility))
		check(not CinematicLensFX.default_enabled(compatibility,PackedStringArray(["--no-lens-effects"])),"explicit OFF unchanged "+str(compatibility))
		check(CinematicLensFX.default_enabled(compatibility,PackedStringArray(["--lens-effects"])),"explicit ON unchanged "+str(compatibility))
	var owner:=Node3D.new();root.add_child(owner)
	var env:=WorldEnvironment.new();owner.add_child(env)
	check(CinematicLensFX.aligned_standalone_light(owner)==null,"no invented solar source for unaligned/indoor lighting")
	env.set_meta(StandaloneModeLighting.SOURCE_ALIGNED_META,true)
	check(CinematicLensFX.aligned_standalone_light(owner)==owner,"only actual source-aligned lighting registration permits solar ghosts")
	check(CinematicLensFX.create_for_scene(owner)==null,"headless modes do not allocate visual optics")
	print("CINEMA MODE POLICY QA %d assertions, %d failures"%[checks,failed])
	quit(failed)
