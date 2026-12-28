extends SceneTree
## Native source-only technical gate (does not claim a rendered game frame).
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
 var expected:="--expect-sentinel-chroma" in OS.get_cmdline_user_args()
 var p:=HighlandSentinelChroma.new()
 check(HighlandSentinelChroma.allowed()==expected,"opt-in and explicit negative precedence")
 if expected:
  var wrong:=HighlandSentinelChroma.new()
  check(not wrong.configure("not DTM") and not wrong.enabled,"wrong physical source rejected")
  check(p.configure(HighlandSentinelChroma.DTM_SHA),"actual imported verified geographic chroma pixels")
  if p.enabled:
   check(p.valid_pixels==81099 and p.cpu.get_size()==Vector2i(301,300) and p.confidence_counts=={0:9201,85:5511,170:5790,255:69798},"exact observed confidences including no-data")
   var good:=Vector2i(-1,-1);var missing:=Vector2i(-1,-1)
   for y in p.cpu.get_height():
    for x in p.cpu.get_width():
     if p.cpu.get_pixel(x,y).a>0. and good.x<0:good=Vector2i(x,y)
     if p.cpu.get_pixel(x,y).a==0. and missing.x<0:missing=Vector2i(x,y)
   var lo:=Vector2(p.bounds.x,p.bounds.y)
   check(good.x>=0 and p.sample_value(lo+(Vector2(good)+Vector2(.5,.5))*10.)==p.cpu.get_pixelv(good),"actual observed source pixel aligned to measured world edges")
   check(missing.x>=0 and p.sample_value(lo+(Vector2(missing)+Vector2(.5,.5))*10.)==Color(0,0,0,0),"actual invalid source cell has zero confidence")
   check(p.sample_value(lo-Vector2.ONE)==Color(0,0,0,0),"outside source bounds retained")
   var source:=p.cpu.get_pixelv(good);var ratio:=Vector3(source.r,source.g,source.b)*1.5/source.a
   var luma:=Vector3(.2126,.7152,.0722);var original:=Vector3(.19,.12,.08);var target:=ratio*(original.dot(luma)/ratio.dot(luma));var mixed:=original.lerp(target,.72*source.a)
   check(absf(mixed.dot(luma)-original.dot(luma))<1e-6,"confidence blend conserves original luminance")
   var mat:=ShaderMaterial.new();mat.shader=load("res://shaders/highland_regional_scan.gdshader")
   p.apply(mat)
   check(mat.get_shader_parameter("sentinel_chroma_enabled")==true and mat.get_shader_parameter("sentinel_chroma_map")==p.map and mat.get_shader_parameter("sentinel_chroma_bounds")==p.bounds,"actual optional material bindings")
   print("HIGHLAND SENTINEL CHROMA QA ",JSON.stringify(p.snapshot()))
 else:
  check(not p.configure(HighlandSentinelChroma.DTM_SHA) and not p.enabled and p.map==null,"off path does not load source map")
 print("HIGHLAND SENTINEL CHROMA QA COMPLETE failures=",failed)
 quit(int(failed>0))
