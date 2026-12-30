extends SceneTree
# Pure source contract, not actual game rendering or solver evidence.
var checks:int=0
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var feature:=ExperimentalFeatures.find(&"irish_sward_complementary_lod")
	var all_flags:=PackedStringArray(["--irish-plush-sward","--irish-plush-fine-sward","--irish-plush-lush-sward","--irish-sward-complementary-lod"])
	check(feature!=null and not feature.default_on,"independent default OFF")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_complementary_lod",PackedStringArray(["--irish-sward-complementary-lod"]),false),"all three upstream feature parents required")
	check(ExperimentalFeatures.effective_requested(&"irish_sward_complementary_lod",all_flags,false),"all explicit positive feature parents")
	var negative:=all_flags.duplicate();negative.append("--no-irish-sward-complementary-lod")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_complementary_lod",negative,false),"explicit negative wins")
	var parent_negative:=all_flags.duplicate();parent_negative.append("--no-irish-plush-fine-sward")
	check(not ExperimentalFeatures.effective_requested(&"irish_sward_complementary_lod",parent_negative,false),"explicit upstream negative prevents complementary")
	for kind in ["grass","turf"]:
		check(IrishSwardComplementaryCoverage.eligible(false,"forward_plus",false,0,true,true,kind),"native Irish actual lush legacy "+kind)
	for kind in ["fern","heather","other"]:
		check(not IrishSwardComplementaryCoverage.eligible(false,"forward_plus",false,0,true,true,kind),"preserve botanical "+kind)
	check(not IrishSwardComplementaryCoverage.eligible(true,"forward_plus",false,0,true,true,"grass"),"Web blocked")
	check(not IrishSwardComplementaryCoverage.eligible(false,"gl_compatibility",false,0,true,true,"grass"),"Compatibility blocked")
	check(not IrishSwardComplementaryCoverage.eligible(false,"forward_plus",true,0,true,true,"grass"),"low profile blocked")
	check(not IrishSwardComplementaryCoverage.eligible(false,"forward_plus",false,1,true,true,"grass"),"other stage blocked")
	check(not IrishSwardComplementaryCoverage.eligible(false,"forward_plus",false,0,true,false,"grass"),"actual lush source inactive blocked")
	check(not IrishSwardComplementaryCoverage.eligible(false,"forward_plus",false,0,false,true,"grass"),"optional OFF blocked")
	check(IrishSwardComplementaryCoverage.source_qualified(Color(.80,.12,.08,.04)),"dominant actual class0 weight")
	check(not IrishSwardComplementaryCoverage.source_qualified(Color(.64,.20,.16,.01)),"mixed class retained")
	check(not IrishSwardComplementaryCoverage.source_qualified(Color(.70,.10,.10,.20)),"bare/other source retained")
	check(not IrishSwardComplementaryCoverage.source_qualified(Color(.67,.75,.05,.01)),"other dominant source retained")
	var roots:Array[Dictionary]=[]
	var key:=Vector2i(-2,-3)
	var base:Vector2=Vector2(key)*2.
	for j in 3:
		for i in 3:
			var p:=base+Vector2(.035+float(i)*.08,.035+float(j)*.08)
			roots.append({"root":Vector3(p.x,17.,p.y)})
	roots.append({"root":Vector3(base.x+.3,17.,base.y+.05)})
	roots.append({"root":Vector3(base.x+1.995,17.,base.y+1.995)})
	roots.append({"root":Vector3(base.x+2.005,17.,base.y+.05)})
	var counts:=IrishSwardComplementaryCoverage.root_counts(key,roots)
	var total:int=0
	for n in counts:total+=int(n)
	check(counts.size()==64 and counts[0]==9 and counts[1]==1 and counts[63]==1 and total==11,"actual signed-cell count and outside root rejected")
	var allowed:=PackedByteArray();allowed.resize(64);allowed.fill(0);allowed[0]=1;allowed[63]=1
	var mask:=IrishSwardComplementaryCoverage.new()
	mask.add_cell(key,counts,allowed)
	check(mask.refresh(base),"first actual image generation")
	check(mask.image.get_size()==Vector2i(152,152) and mask.image.get_format()==Image.FORMAT_R8,"bounded R8 mask")
	check(mask.count_at(base+Vector2(.1,.1))==9,"actual exact dense count")
	check(mask.count_at(base+Vector2(.3,.1))==0,"source unqualified neighboring bin remains zero")
	check(mask.count_at(base+Vector2(1.9,1.9))==1,"actual sparse qualified bin unchanged")
	check(mask.count_at(base+Vector2(2.1,.1))==0 and mask.count_at(base-Vector2(.1,.1))==0,"boundary/other resident absence remains zero")
	check(mask.count_at(base+Vector2(50.,50.))==0,"out-of-image zero")
	check(mask.covered_bins==1 and mask.uploads==1,"actual dense bin count")
	check(not mask.refresh(base+Vector2(.15,.15)) and mask.uploads==1,"no repeated stable same-origin upload")
	check(mask.refresh(base+Vector2(2.2,0.)) and mask.count_at(base+Vector2(.1,.1))==9 and mask.uploads==2,"exact world-root count across camera anchor")
	mask.remove_cell(key)
	check(mask.refresh(base+Vector2(2.2,0.)) and mask.count_at(base+Vector2(.1,.1))==0 and mask.covered_bins==0,"retired cell clears exact old density")
	check(not mask.refresh(base+Vector2(2.3,.1)) and mask.uploads==3,"no stale update churn")
	print("Complementary source contract: ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
