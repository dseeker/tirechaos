extends SceneTree
## Pure optional landscape/portrait/legacy decision test, not actual Web/device.
const P=preload("res://scripts/ipad_web_portrait_layout_policy.gd")
const R=preload("res://scripts/ipad_web_responsive_layout_policy.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _expect(condition:bool,description:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(description)

func _canvas(width:float,height:float,dpr:float=2.0)->Dictionary:
	var backing:=Vector2i(roundi(width*dpr),roundi(height*dpr))
	return P.validate_sample({"css_rect":[0,0,width,height],"backing":[backing.x,backing.y],"dpr":dpr,"automatic_downscale":false},backing)

func _run()->void:
	var no_args:=PackedStringArray()
	var yes:=PackedStringArray([R.POSITIVE])
	var both:=PackedStringArray([R.POSITIVE,R.NEGATIVE])
	_expect(not R.landscape_requested(true,true,true,no_args,0),"landscape default OFF independent")
	_expect(R.landscape_requested(true,true,true,yes,0),"landscape positive")
	_expect(R.landscape_requested(true,true,true,no_args,1),"landscape explicit query")
	_expect(not R.landscape_requested(true,true,true,both,1),"landscape CLI negative wins")
	_expect(not R.landscape_requested(true,true,true,yes,-1),"landscape query negative wins")
	_expect(not R.landscape_requested(false,true,true,yes,1),"native unchanged")
	_expect(not R.landscape_requested(true,false,true,yes,1),"ordinary Web unchanged")
	_expect(not R.landscape_requested(true,true,false,yes,1),"saved touch OFF preserves inactivity")
	_expect(not R.landscape_requested(true,true,true,PackedStringArray([P.POSITIVE]),0),"portrait flag not landscape flag")
	_expect(not P.requested(true,true,true,yes,0),"landscape flag not portrait flag")
	var landscape:=_canvas(1180,820)
	var review:=R.next_layout(landscape,R.LEGACY,false,true)
	_expect(review.change and review.layout==R.LANDSCAPE and review.size==Vector2i(1600,900) and review.aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"actual-product-shaped 1.44 chooses width-preserving expand")
	_expect(not R.next_layout(landscape,R.LANDSCAPE,false,true).change,"same landscape mode no write")
	var ipad:=_canvas(1024,768)
	var plan:=R.next_layout(ipad,R.LEGACY,false,true)
	_expect(plan.change and plan.layout==R.LANDSCAPE and plan.size==Vector2i(1600,900),"4:3 iPad chooses same logical base")
	var desktop:=_canvas(1920,1080,1.0)
	var same:=R.next_layout(desktop,R.LEGACY,true,true)
	_expect(not same.change and same.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"true16:9 retains exact legacy contract")
	var near:=_canvas(1920,1081,1.0)
	_expect(not R.next_layout(near,R.LEGACY,true,true).change,"one backing pixel rounding legacy")
	var narrow:=_canvas(1920,1082,1.0)
	_expect(R.next_layout(narrow,R.LEGACY,true,true).layout==R.LANDSCAPE,"two backing pixels beyond rounding chooses landscape review")
	var wide:=_canvas(1920,800,1.0)
	_expect(not R.next_layout(wide,R.LEGACY,true,true).change,"wider-than-legacy untouched")
	var portrait:=_canvas(820,1180)
	_expect(not R.next_layout(portrait,R.LEGACY,false,true).change,"landscape-only does not activate portrait")
	var prior:=P.next_layout(portrait,false)
	var both_on:=R.next_layout(portrait,R.LANDSCAPE,true,true)
	_expect(both_on.change and both_on.layout==R.PORTRAIT and both_on.size==prior.size and both_on.aspect==prior.aspect,"realistic rotation lands exact existing portrait plan")
	var back:=R.next_layout(landscape,R.PORTRAIT,true,true)
	_expect(back.change and back.layout==R.LANDSCAPE and back.aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"rotate back to landscape expand")
	var restore:=R.next_layout(desktop,R.LANDSCAPE,true,true)
	_expect(restore.change and restore.layout==R.LEGACY and restore.size==Vector2i(1600,900) and restore.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"restore exact legacy at16:9")
	var old_landscape:=R.next_layout(landscape,R.PORTRAIT,true,false)
	_expect(old_landscape.change and old_landscape.layout==R.LEGACY and old_landscape.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"portrait-only exact prior restoration")
	var negative:=R.next_layout(landscape,R.LANDSCAPE,false,false)
	_expect(negative.change and negative.layout==R.LEGACY,"explicit both-off plan restores legacy")
	var invalid:=P.validate_sample(null,Vector2i.ZERO)
	_expect(not R.next_layout(invalid,R.LANDSCAPE,true,true).change,"invalid actual sample retains previous layout")
	var malformed:Dictionary={"valid":true,"portrait":false,"backing":[INF,820]}
	_expect(not R.next_layout(malformed,R.LEGACY,true,true).change,"malformed validated backing cannot write")
	_expect(not R.next_layout(landscape,"unexpected",true,true).change,"unknown external mode cannot force change")
	print("IPAD RESPONSIVE LANDSCAPE POLICY CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
