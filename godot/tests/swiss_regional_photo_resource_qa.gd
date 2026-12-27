extends SceneTree
# Actual data, texture-array residency and digest validation. No stage mutation.
const Photo=preload("res://scripts/swiss/swiss_regional_photo_streamer.gd")
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("PASS " if ok else "FAIL ")+label);if not ok:failures+=1
func run()->void:
 var mat:=ShaderMaterial.new();mat.shader=load(Photo.BASE)
 var p:=Photo.new()
 check(p.configure(mat,"res://assets/elevation/swiss/source_coverage/photo_macro"),"verified exact source manifest and actual texture array")
 if p.texture_array==null:quit(1);return
 check(p.snapshot().array_layers==4 and p.snapshot().mipped and p.snapshot().gpu_bytes<=2185557,"bounded actual four RGBA8 mipped layers")
 var positions=[Vector2(4060,920),Vector2(3930,900),Vector2(3550,520),Vector2(4400,420)]
 for q in positions:
  var target:=p.desired(q)
  var start:=Time.get_ticks_msec()
  while Time.get_ticks_msec()-start<5000:
   p.service(q)
   var s:=p.snapshot()
   if target.all(func(k):return k in s.active):break
   await process_frame
  var s:=p.snapshot()
  check(target.all(func(k):return k in s.active),"actual decoded mip layers for world "+str(q))
  check(not Vector2i(58,35) in s.active and not Vector2i(58,36) in s.active,"authored tarn source tiles excluded")
  print("REGIONAL PHOTO RESOURCE ",JSON.stringify(s))
  if DisplayServer.get_name()!="headless":
   for i in p.slots.size():
    if p.slots[i]==Photo.INVALID:continue
    var expected:String=p.rows[p.slots[i]].decoded_rgba_sha256
    var data:=p.texture_array.get_layer_data(i)
    check(data!=null and data.get_width()==320,"actual GPU resident layer readback "+str(p.slots[i]))
    if data!=null and data.get_width()==320:
     if data.has_mipmaps():data.clear_mipmaps()
     var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(data.get_data())
     check(ctx.finish().hex_encode()==expected,"actual resident image readback hash "+str(p.slots[i]))
 check(p.snapshot().active.is_empty(),"no stale source metadata after entering protected authored tarn area")
 var snap:=p.snapshot()
 check(snap.rejected==0 and snap.peak_layers<=4 and snap.peak_pending<=1 and snap.verified_count>=8,"actual source moves bounded without decode rejection")
 p.shutdown();quit(0 if failures==0 else 1)
