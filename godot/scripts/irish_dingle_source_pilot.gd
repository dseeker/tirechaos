class_name IrishDingleSourcePilot
extends RegionalTerrainScale
## Explicit native-only 320m source pilot, not the complete Irish career stage.
## All physical source data is the verified OPW bare-earth grid; no micro-relief.
const FLAG="--irish-dingle-source-world"
const LEGACY_FLAG="--irish-dingle-source-pilot"
const PACK_SHA="45eb92b5c9700fa0b0553706516db191ec7fdf7dccb7548f568eacaaac2f8e83"
const ROOT="res://assets/elevation/irish_dingle_native/"
const LAUNCH_Q=Vector2(0.,-5.)
const LAUNCH_AIM=atan2(-25.,-200.)
const O=Vector2(-230.,-70.)
const NX=641
const STEP=.5
const PINNED={
 "art-palette-manifest.json":"7e53f3082828072d21106fdc716e594e64ab4e8d865c541b477d68c3d0121c01",
 "collar-manifest.json":"b3390138f69ed58a4c5a58b103eae980d12a9e875b3456310ebd40ce867ffbea",
 "far.bin":"4837a31d4606a89979f70785ce71d5f7f08ec939d8799d51876d219f107859e2",
 "kloppenheim_03_puresky_1k.hdr":"9806bc452fc8e1564418e7b45b50683732c0b37584423fa026ff0e2edf4eb1ce",
 "manifest.json":"72c9ac3462f15197041e3a1b2b6d157847e3ed62abc92b099c1c2f79931c55fb",
 "medium_field_roles.png":"261c86f067c486091329d29981201a204900748dc68127433b1b88418a47e487",
 "near.bin":"99905f2a68b3a22e38a002968a652e380487ed41576908b82741b392000d2172",
 "near_field_variation.png":"12eacf7f80dea9073cc7bbb92b8d0b8c1b8f63cb19a9873040cdc35e22494f5d",
 "ocean-context-manifest.json":"b4a5ea8a5de92308bc109cab7d790137a0c64de0c5b18428b387eeaa92a4adba",
 "ocean_context_dsm.bin":"d4b4794360afb1a5dc0b63eb671bef12191ffc4587881f4e8b3228f4608207bc",
 "ocean_source_mask.png":"ae71e8c23eabfd1200d8de11d9987666a59ded0414874dc3e9b5f7b119e6497e",
 "roles.png":"9bcd81a9f27dbd1df0baabbf96ce4d4127b60bcccb3ec69116b2782700247b5b",
 "sward-manifest.json":"e5f79edb6a24dfe329f789199e13fd82ea1f051a291b021c0f8903654cf0ebb1",
 "sward_normal.png":"60229807146dfd0db9b7733408b9fde52f073688bbcee7bcfb802453f657e2a7",
 "sward_rgba.png":"08c3a6dfdca0be1b016fe9816378963bc0ae1bc401d7be9f9b7bee305a1f120d",
 "sward_rough.png":"42e28003c3c0b98f09dbb059ce636daa0e639fd84c0cdd38bc97b7e1247c5abc",
 "sward_scattering.png":"bc2aa7c148ffbadff1e073f281de87659e0bb864cc82e947100aef69dda817c8",
 "visual_collar.bin":"abad3367dc21614e7f87351b3df2905c0d78cdfb82a08e351a2c69b02f3c2b95",
 "actual-atlantic-wall-palette-v1.glb":"efd716d8ffb28108ad3f26eb381d2c45860cf520d04ea68639123db47221bbc1",
 "observed_macro_chroma.png":"6c170d5f1a6fb7c67abd709163ceb54e312be617dedc5a4d36dd27efe43f1d9b",
 "scenic_source_relief.bin":"1caad05fab7e9abcbc316a6c50b1e90bdb20e2cf411b7991b8d133a62bde2be2",
 "scenic_surface_dsm.bin":"c2af79c91a200a1422de3b9e80be947206958e9f8723ea99f88ed1a8e4ebb779",
 "observed_surface_detail_1m.png":"2ff29256abe4034ce868e1b9e91d9b539a0ecfce2e7ed15745d51a9c9e4f4813",
 "observed_surface_detail_near20cm.png":"5426d749fe706d6ddb1fc72b021189c0fa559bd61810df8a8877ad6a6de68288",
 "observed_surface_detail_remote20cm.png":"3130fbcae9c24be205ff08e4a5ca89f8378b524ff6552bf84cd2a56617809e9e",
 "actual-atlantic-wall-palette-v1.json":"7f85437993a9a016d193325fbc08dcbc94cb87f297ab9b7db91edf7698ea92a5",
 "observed-macro-manifest.json":"9794e2f8979a6412520f40a9568d952a6ee5799d02f24032428cfbf598aa0b70",
 "scenic-relief-manifest.json":"28167cc9bfe68b654dcd4f15863780ae694c2e527f56c9a0708d33ad34372072",
 "scenic-surface-dsm-manifest.json":"ec9d86286dc313c8bc010cfb0f71eec318fa47e112dc43c7eb4f647800c4aa0b",
 "observed-surface-detail-manifest.json":"73aac7b2fa834ba9e755fe9fc1b49c813cc33e8a5bddec7c7a489a54c69c2dea"
}
var loaded:=false
var status:="unconfigured"
var source_info:Dictionary={}
var near_data:PackedFloat32Array
var far_data:PackedFloat32Array
var area_mask:Image
# The optional source world is a single desktop Forward+ selection. Native
# Compatibility/Mobile and Web always retain the normal Irish stage.
static func requested()->bool:
 var args:=OS.get_cmdline_user_args()
 return not OS.has_feature("web") and RenderingServer.get_current_rendering_method()=="forward_plus" and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)) and (FLAG in args or LEGACY_FLAG in args) and "--no-irish-dingle-source-world" not in args and "--baseline-world-preview" not in args
# Original received source bytes are retained separately in desktop PCKs
# because Godot remaps imported image/GLB filenames to runtime resources.
static func raw_asset_path(path:String)->String:
 return path+".source-bytes" if FileAccess.file_exists(path+".source-bytes") else path
static func asset_hash(path:String)->String:
 var raw:=raw_asset_path(path)
 return FileAccess.get_sha256(raw) if FileAccess.file_exists(raw) else ""
static func asset_bytes(path:String)->PackedByteArray:
 var raw:=raw_asset_path(path)
 return FileAccess.get_file_as_bytes(raw) if FileAccess.file_exists(raw) else PackedByteArray()
static func source_image(path:String)->Image:
 var img:=Image.new()
 if img.load_png_from_buffer(asset_bytes(path))!=OK:return null
 return img
func configure(_index:int=0)->void:
 stage=0;radial_launch=true
 minimum=O;maximum=O+Vector2.ONE*320.
 finish_x=200.;drop=17.53918;valley_y=-17.5
 if asset_hash(ROOT+"source-pack-manifest.json")!=PACK_SHA:
  status="missing or mismatched optional native Dingle source pack";return
 for file in PINNED:
  if asset_hash(ROOT+file)!=PINNED[file]:
   status="missing or mismatched verified Dingle native source: "+file;return
 for file in ["actual-atlantic-wall-palette-v1.glb","kloppenheim_03_puresky_1k.hdr","ocean_source_mask.png","roles.png","medium_field_roles.png","near_field_variation.png","sward_rgba.png","sward_normal.png","sward_rough.png","sward_scattering.png"]:
  if not ResourceLoader.exists(ROOT+file):status="missing imported optional native source resource: "+file;return
 var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
 if not raw is Dictionary:status="bad source manifest";return
 source_info=raw
 if source_info.get("source_uuid","")!="3deeb826-8e48-44f9-a5a6-15ef603feb30" or source_info.get("near_sha256","")!=PINNED["near.bin"] or source_info.get("far_sha256","")!=PINNED["far.bin"]:status="source identifier mismatch";return
 near_data=FileAccess.get_file_as_bytes(ROOT+"near.bin").to_float32_array()
 far_data=FileAccess.get_file_as_bytes(ROOT+"far.bin").to_float32_array()
 area_mask=Image.new()
 if area_mask.load_png_from_buffer(asset_bytes(ROOT+"roles.png"))!=OK:status="source role mask decode failure";return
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
 return {"native_explicit_only":true,"source_pack_sha256":PACK_SHA,"physical_extent_m":[320,320],"source_uuid":source_info.get("source_uuid",""),"near_sha256":PINNED["near.bin"],"actual_source_sample_m":.5,"actual_source_route_m":201.55644,"actual_source_route_drop_m":17.53918,"actual_launch_xz":[LAUNCH_Q.x,LAUNCH_Q.y],"actual_launch_heading_rad":LAUNCH_AIM,"no_complete_irish_stage_claim":true,"source_status":status}
