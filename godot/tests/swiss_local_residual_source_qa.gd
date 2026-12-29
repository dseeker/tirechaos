extends SceneTree
const Local=preload("res://scripts/swiss/swiss_local_residual.gd")
var tests:=0
var failed:=0
func check(ok:bool,label:String)->void:
 tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:
 var im:=Local.validated_image();check(im!=null,"actual source CPU Image exact signed-half mip resource")
 if im==null:quit(failed);return
 check(im.get_pixel(0,200).a==0.0 and im.get_pixel(399,200).a==0.0 and im.get_pixel(200,0).a==0.0 and im.get_pixel(200,399).a==0.0,"actual source border zero in every orientation")
 var pp:=im.get_pixel(144,176)
 check(pp.a==1.0 and Vector3(pp.r,pp.g,pp.b).length()>.5,"actual registered interior residual is nontrivial, signed data")
 check(not ExperimentalFeatures.defaults()["swiss_local_residual"],"registered default OFF")
 check(not ExperimentalFeatures.validate({"swiss_local_residual":false})["swiss_local_residual"],"validated saved OFF not overwritten")
 check(ExperimentalFeatures.cli_decision(&"swiss_local_residual",PackedStringArray(["--swiss-local-residual-review","--no-swiss-local-residual-review"]))==false,"explicit negative beats positive")
 for path in [Local.BASELINE,Local.ENHANCED]:
  check(Local.choice(path,false,true,false,false,true,"forward_plus",false,32)==path,"stock exact shader path unchanged")
  check(Local.choice(path,true,false,false,false,true,"forward_plus",false,32)==path,"unqualified surface survey path preserved")
  check(Local.choice(path,true,true,true,false,true,"forward_plus",false,32)==path,"compatibility preserves exact path")
  check(Local.choice(path,true,true,false,true,true,"forward_plus",false,32)==path,"Web preserves exact path")
  check(Local.choice(path,true,true,false,false,false,"forward_plus",false,32)==path,"nonphysical lighting preserves exact path")
  check(Local.choice(path,true,true,false,false,true,"mobile",false,32)==path,"non Forward+ renderer preserves exact path")
  check(Local.choice(path,true,true,false,false,true,"forward_plus",true,32)==path,"Terrain3D incompatibility preserves exact path")
 check(Local.choice(Local.BASELINE,true,true,false,false,true,"forward_plus",false,11)==Local.BASELINE,"insufficient native sampler limit preserves baseline")
 check(Local.choice(Local.BASELINE,true,true,false,false,true,"forward_plus",false,12)==Local.BASELINE_RESIDUAL,"baseline capacity selects distinct 12 sampler source variant")
 check(Local.choice(Local.ENHANCED,true,true,false,false,true,"forward_plus",false,16)==Local.ENHANCED,"enhanced at 16 sampler ceiling preserved, never replaced with lesser detail")
 check(Local.choice(Local.ENHANCED,true,true,false,false,true,"forward_plus",false,17)==Local.ENHANCED_RESIDUAL,"enhanced requires distinct 17 sampler variant")
 var material:=ShaderMaterial.new();material.shader=load(Local.BASELINE)
 check(not Local.install(material,true,false) and material.shader.resource_path==Local.BASELINE,"actual headless device unavailable or disabled preserves original shader")
 print("SWISS LOCAL RESIDUAL SOURCE CPU QA %d assertions, %d failures"%[tests,failed]);quit(failed)
