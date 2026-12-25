extends SceneTree
# CPU-only exact measured data and coordinate overlap proof.
const F=preload("res://scripts/highland_survey_exterior_field.gd")
const L=preload("res://scripts/highland_survey_field.gd")
func _initialize()->void:
 var lidar:=L.new();var os50:=F.new()
 if not lidar.initialize():push_error("LiDAR "+lidar.status);quit(1);return
 if not os50.initialize(lidar.manifest.original_float32_le_sha256):push_error("OS50 "+os50.status);quit(2);return
 var err:=0.;var count:=0;var max_identity:=0.
 var bounds:=lidar.bounds()
 for x in 600:
  for z in 600:
   var p:=os50.point(x,z);var v:=os50.post(x,z)
   max_identity=maxf(max_identity,absf(os50.absolute_height(p)-v))
   if bounds.has_point(p):
    var d:=v-lidar.absolute_height(p.x,p.y);err+=d*d;count+=1
 var rms:=sqrt(err/float(count))
 if count!=3540 or absf(rms-float(os50.manifest.overlap_rmse_m))>.002 or max_identity>.025:push_error("measured coordinate overlap mismatched");quit(3);return
 print("HIGHLAND SURVEY ACTUAL OS50 FIELD PASS ",JSON.stringify({"posts":os50.values.size(),"measured_overlap_count":count,"rmse_m":rms,"maximum_float_post_identity_error_m":max_identity,"source_hash":os50.manifest.exact_float32_le_sha256,"original_lidar_hash":lidar.manifest.original_float32_le_sha256,"datum":os50.manifest.vertical_crs}))
 quit()
