extends SceneTree
# Isolated actual merged registry/photo native source support policy.
# No full game settings, browser output, or native renderer claim.
const ID:=&"irish_actual_dingle_c_photo_sward_review"
var checks:=0
var errors:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func check(v:bool,n:String)->void:
	checks+=1
	if not v:errors.append(n);push_error(n)
func _run()->void:
	var defs:=ExperimentalFeatures.definitions();var seen:Dictionary={}
	for d in defs:
		seen[d.id]=true
	check(defs.size()==136 and seen.size()==136,"actual merged136 unique features, prior133 photo union retained")
	var d:=ExperimentalFeatures.find(ID)
	check(d!=null and not d.default_on and d.support==ExperimentalFeatures.Support.DESKTOP,"actual photo source native independent default OFF")
	check(not ExperimentalFeatures.requested(ID,PackedStringArray(),false) and not bool(ExperimentalFeatures.validate({str(ID):false})[str(ID)]),"actual saved photo OFF unchanged")
	var args:=PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-low-flora-review","--irish-actual-dingle-c-photo-sward-review"])
	check(ExperimentalFeatures.effective_requested(ID,args,false),"actual complete source hierarchy allows optional photo")
	for blocked in ["--no-irish-actual-dingle-c-review","--no-irish-actual-dingle-c-habitat-review","--no-irish-actual-dingle-c-low-flora-review","--no-irish-actual-dingle-c-photo-sward-review"]:
		check(not ExperimentalFeatures.effective_requested(ID,args+PackedStringArray([blocked]),false),"explicit OFF after source positive "+blocked)
		check(not ExperimentalFeatures.effective_requested(ID,PackedStringArray([blocked])+args,false),"explicit OFF before source positive "+blocked)
	check(not ExperimentalFeatures.effective_requested(ID,PackedStringArray(["--irish-actual-dingle-c-review","--irish-actual-dingle-c-habitat-review","--irish-actual-dingle-c-photo-sward-review"]),false),"actual source low flora prerequisite")
	check(ExperimentalFeatures.effective_requested(ID,args+PackedStringArray(["--no-irish-actual-dingle-c-material-review","--no-irish-actual-dingle-c-visual-normals","--no-irish-actual-dingle-c-wide-vista","--no-irish-actual-dingle-c-apron-art-review"]),false),"independent photo art not coupled to optional geographic material or terrain shading")
	check(ExperimentalFeatures.unavailable_reason(ID).is_empty(),"actual imported source assets shader and native manifest available")
	print(JSON.stringify({"checks":checks,"errors":errors,"actual_registry_definitions":defs.size(),"scope":"isolated actual merged C photo feature registry and native source asset support; no full game/browser/native raster claim"}))
	quit(0 if errors.is_empty() else 1)
