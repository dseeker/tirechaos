extends SceneTree
const Map=preload("res://tests/helpers/framebuffer_projection.gd")
var tests:=0
var failures:=0
func check(ok:bool,label:String)->void:
 tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:
 var logical:=Rect2(0,0,1600,900)
 var extent:=Vector2i(960,540)
 var a:Dictionary=Map.pixel_from_logical(Vector2(800,450),logical,extent)
 check(a.pixel_xy==[480,270] and a.normalized_xy==[.5,.5],"logical1600x900 -> native actual960x540 center")
 var c:float=1.65*900.0/(18.0*tan(deg_to_rad(25.0)))
 for row in [[Vector2(800-c,450-c),[374,164]],[Vector2(800+c,450-c),[586,164]],[Vector2(800-c,450+c),[374,376]],[Vector2(800+c,450+c),[586,376]]]:
  var q:Dictionary=Map.pixel_from_logical(row[0],logical,extent)
  check(q.pixel_xy==row[1],"meter source analytic logical coordinate -> exact framebuffer ROI")
 for row in [[Vector2i(1600,900),[800,450]],[Vector2i(1280,720),[640,360]],[Vector2i(1920,1080),[960,540]],[Vector2i(800,600),[400,300]],[Vector2i(320,180),[160,90]]]:
  check(Map.pixel_from_logical(Vector2(800,450),logical,row[0]).pixel_xy==row[1],"logical center maps to actual independent X/window/image extent")
 check(Map.pixel_from_logical(Vector2(900,500),Rect2(100,50,1600,900),extent).pixel_xy==[480,270],"nonzero logical viewport origin exact")
 for p in [Vector2(-1,450),Vector2(1600,450),Vector2(800,900),Vector2(1601,901),Vector2(NAN,5),Vector2(1599.99,450)]:
  check(Map.pixel_from_logical(p,logical,extent)==null,"outside, nonfinite or rounded out-of-image rejects without clamping")
 check(Map.pixel_from_logical(Vector2(0,0),logical,extent).pixel_xy==[0,0],"actual origin valid without arbitrary offset")
 check(Map.pixel_from_logical(Vector2.ZERO,Rect2(),extent)==null and Map.pixel_from_logical(Vector2.ZERO,logical,Vector2i.ZERO)==null,"nonpositive logical or actual extent rejected")
 print("FRAMEBUFFER PROJECTION QA %d assertions, %d failures"%[tests,failures]);quit(failures)
