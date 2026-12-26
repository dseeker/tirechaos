extends SceneTree
const F=preload("res://scripts/highland_survey_halo_field.gd")
func _initialize()->void:
 var f:=F.new()
 if not f.initialize("42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c"):push_error(f.status);quit(1);return
 var valid:=0;var fallback:=0;var max_identity:=0.
 for ix in range(0,3981,10):
  for iz in range(0,3981,10):
   if ix>=500 and ix<=3480 and iz>=500 and iz<=3480:continue
   var h:=f.post(ix,iz);var actual:=f.exact_value(f.point(ix,iz))
   if is_finite(h):
    if not is_finite(actual):push_error("lost exact source point");quit(2);return
    max_identity=maxf(max_identity,absf(actual-h));valid+=1
   else:
    if is_finite(actual):push_error("NoData fabricated");quit(3);return
    fallback+=1
 print("EXACT HALO CPU ",JSON.stringify({"source":f.snapshot(),"valid_10m_samples":valid,"fallback_10m_samples":fallback,"max_identity_m":max_identity}))
 var exact:=valid>0 and fallback>0 and max_identity==0.
 print(("PASS " if exact else "FAIL ")+"actual measured halo source samples match exactly and NoData remains unfilled")
 quit(0 if exact else 4)
