class_name IrishDingleSourcePilot
extends RegionalTerrainScale
## Explicit native-only 320m source pilot, not the complete Irish career stage.
## All physical source data is the verified OPW bare-earth grid; no micro-relief.
const FLAG="--irish-dingle-source-pilot"
const ROOT="res://assets/elevation/irish_dingle_native/"
const LAUNCH_Q=Vector2(0.,-5.)
const LAUNCH_AIM=atan2(-25.,-200.)
const O=Vector2(-230.,-70.)
const NX=641
const STEP=.5
const PINNED={
 "near.bin":"99905f2a68b3a22e38a002968a652e380487ed41576908b82741b392000d2172",
 "far.bin":"4837a31d4606a89979f70785ce71d5f7f08ec939d8799d51876d219f107859e2",
 "roles.png":"9bcd81a9f27dbd1df0baabbf96ce4d4127b60bcccb3ec69116b2782700247b5b",
 "visual_collar.bin":"abad3367dc21614e7f87351b3df2905c0d78cdfb82a08e351a2c69b02f3c2b95",
 "near_field_variation.png":"12eacf7f80dea9073cc7bbb92b8d0b8c1b8f63cb19a9873040cdc35e22494f5d",
 "medium_field_roles.png":"261c86f067c486091329d29981201a204900748dc68127433b1b88418a47e487",
 "ocean_context_dsm.bin":"d4b4794360afb1a5dc0b63eb671bef12191ffc4587881f4e8b3228f4608207bc",
 "ocean_source_mask.png":"ae71e8c23eabfd1200d8de11d9987666a59ded0414874dc3e9b5f7b119e6497e",
 "kloppenheim_03_puresky_1k.hdr":"9806bc452fc8e1564418e7b45b50683732c0b37584423fa026ff0e2edf4eb1ce",
 "sward_rgba.png":"08c3a6dfdca0be1b016fe9816378963bc0ae1bc401d7be9f9b7bee305a1f120d",
 "sward_normal.png":"60229807146dfd0db9b7733408b9fde52f073688bbcee7bcfb802453f657e2a7",
 "sward_rough.png":"42e28003c3c0b98f09dbb059ce636daa0e639fd84c0cdd38bc97b7e1247c5abc"
}
var loaded:=false
var status:="unconfigured"
var source_info:Dictionary={}
var near_data:PackedFloat32Array
var far_data:PackedFloat32Array
var area_mask:Image
static func requested()->bool:
 return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args() and "--no-irish-dingle-source-pilot" not in OS.get_cmdline_user_args()
func configure(_index:int=0)->void:
 stage=0;radial_launch=true
 minimum=O;maximum=O+Vector2.ONE*320.
 finish_x=200.;drop=17.53918;valley_y=-17.5
 for file in PINNED:
  if not FileAccess.file_exists(ROOT+file) or FileAccess.get_sha256(ROOT+file)!=PINNED[file]:
   status="missing or mismatched verified Dingle native source: "+file;return
 for file in ["manifest.json","collar-manifest.json","art-palette-manifest.json","sward-manifest.json","ocean-context-manifest.json"]:
  if not FileAccess.file_exists(ROOT+file):status="missing source metadata: "+file;return
 var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
 if not raw is Dictionary:status="bad source manifest";return
 source_info=raw
 if source_info.get("source_uuid","")!="3deeb826-8e48-44f9-a5a6-15ef603feb30" or source_info.get("near_sha256","")!=PINNED["near.bin"] or source_info.get("far_sha256","")!=PINNED["far.bin"]:status="source identifier mismatch";return
 near_data=FileAccess.get_file_as_bytes(ROOT+"near.bin").to_float32_array()
 far_data=FileAccess.get_file_as_bytes(ROOT+"far.bin").to_float32_array()
 area_mask=Image.new()
 if area_mask.load_png_from_buffer(FileAccess.get_file_as_bytes(ROOT+"roles.png"))!=OK:status="source role mask decode failure";return
 loaded=near_data.size()==NX*NX and far_data.size()==376*326 and area_mask.get_width()==640 and area_mask.get_height()==640
 status="verified real source 320m Dingle native pilot" if loaded else "source resource dimensions invalid"
func height(x:float,z:float)->float:
 if near_data.is_empty():return 0.
 var uv:Vector2=(Vector2(x,z)-O)/STEP
 var i:=clampi(floori(uv.x),0,NX-2)
 var j:=clampi(floori(uv.y),0,NX-2)
 var u:=clampf(uv.x-i,0.,1.);var v:=clampf(uv.y-j,0.,1.)
 var a:=near_data[j*NX+i];var b:=near_data[j*NX+i+1]
 var c:=near_data[(j+1)*NX+i];var d:=near_data[(j+1)*NX+i+1]
 if u+v<=1.:return a+(b-a)*u+(c-a)*v
 return d+(c-d)*(1.-u)+(b-d)*(1.-v)
func collision_height(x:float,z:float)->float:return height(x,z)
func normal_at(x:float,z:float)->Vector3:
 return Vector3(-(height(x+.5,z)-height(x-.5,z)),1.,-(height(x,z+.5)-height(x,z-.5))).normalized()
func source_height(q:Vector2)->float:return height(q.x,q.y)
func valid(q:Vector2)->bool:
 return q.x>minimum.x+.5 and q.x<maximum.x-.5 and q.y>minimum.y+.5 and q.y<maximum.y-.5
func role(q:Vector2)->Color:
 var uv:Vector2=(q-O)/320.
 return area_mask.get_pixel(clampi(int(uv.x*640),0,639),clampi(int(uv.y*640),0,639))
func surface_kind(x:float,z:float)->String:
 return "DIRT" if role(Vector2(x,z)).g>.35 else "GRASS"
func open_site(q:Vector2)->bool:
 if not valid(q) or not Rect2(minimum+Vector2.ONE*5,dimensions()-Vector2.ONE*10).has_point(q):return false
 var r:=role(q)
 return r.g<.12 and r.b<.12 and normal_at(q.x,q.y).y>.86
func outside(p:Vector3)->bool:return p.x<minimum.x or p.x>maximum.x or p.z<minimum.y or p.z>maximum.y or p.y<height(p.x,p.z)-10.
func progress_distance(p:Vector3)->float:return Vector2(p.x-LAUNCH_Q.x,p.z-LAUNCH_Q.y).length()
# No arbitrary end gate; the measured crop edge is its actual physical limit.
func destination(_p:Vector3)->int:return -1
func destination_positions()->Array[Vector3]:return []
func seats()->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 var positions:Array[Vector2]=[]
 # Real-source grassy seats verified in actual raw DTM and source role mask.
 # Authored game props at fixed world positions, not surveyed objects.
 var fixed:=[Vector2(-5.4,-5.7),Vector2(-12.,-6.5),Vector2(-23.,-8.),Vector2(-52.,-3.),Vector2(-54.,-16.),Vector2(-86.,10.),Vector2(-95.,-31.),Vector2(-145.,35.),Vector2(-190.,-20.),Vector2(-20.,-32.),Vector2(-34.,16.),Vector2(-90.,65.)]
 var kinds:=[0,0,0,1,6,2,4,3,7,5,1,8]
 for i in fixed.size():
  if not open_site(fixed[i]):continue
  result.append({"site":fixed[i],"kind":kinds[i],"light_mass":.18 if i<3 else 0.})
  positions.append(fixed[i])
 var rng:=RandomNumberGenerator.new();rng.seed=712945
 for i in 2000:
  if result.size()>=52:break
  var q:=Vector2(rng.randf_range(-205.,65.),rng.randf_range(-51.,224.))
  if q.distance_to(LAUNCH_Q)<18. or not open_site(q) or positions.any(func(p):return p.distance_to(q)<7.):continue
  var kind:=i%9
  result.append({"site":q,"kind":kind,"light_mass":.18 if kind==0 else 0.})
  positions.append(q)
 return result
func source_snapshot()->Dictionary:
 return {"native_explicit_only":true,"physical_extent_m":[320,320],"source_uuid":source_info.get("source_uuid",""),"near_sha256":PINNED["near.bin"],"actual_source_sample_m":.5,"actual_source_route_m":201.55644,"actual_source_route_drop_m":17.53918,"actual_launch_xz":[LAUNCH_Q.x,LAUNCH_Q.y],"actual_launch_heading_rad":LAUNCH_AIM,"no_complete_irish_stage_claim":true,"source_status":status}
