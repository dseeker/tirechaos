extends SceneTree
## Pure portrait gate and canvas witness checks. No browser, native or game
## device identity spoof, no engine runtime owner or input setters.
const Policy=preload("res://scripts/ipad_web_portrait_layout_policy.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _expect(condition:bool,description:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(description)

func _canvas(width:float,height:float,dpr:float=2.0)->Dictionary:
	return {"css_rect":[0,0,width,height],"backing":[roundi(width*dpr),roundi(height*dpr)],"dpr":dpr,"automatic_downscale":false}

func _run()->void:
	var none:=PackedStringArray()
	var yes:=PackedStringArray([Policy.POSITIVE])
	var both:=PackedStringArray([Policy.POSITIVE,Policy.NEGATIVE])
	_expect(not Policy.requested(true,true,true,none,0),"default OFF")
	_expect(Policy.requested(true,true,true,yes,0),"explicit CLI positive")
	_expect(Policy.requested(true,true,true,none,1),"explicit query positive")
	_expect(not Policy.requested(true,true,true,both,1),"CLI negative wins")
	_expect(not Policy.requested(true,true,true,yes,-1),"query negative wins")
	_expect(not Policy.requested(false,true,true,yes,1),"native unchanged")
	_expect(not Policy.requested(true,false,true,yes,1),"ordinary Web unchanged")
	_expect(not Policy.requested(true,true,false,yes,1),"explicit touch OFF not overridden")
	var raw:=_canvas(820,1180)
	var portrait:=Policy.validate_sample(raw,Vector2i(1640,2360))
	_expect(portrait.valid and portrait.portrait,"actual-product-shaped portrait sample")
	var next:=Policy.next_layout(portrait,false)
	_expect(next.change and next.portrait and next.size==Vector2i(960,1280) and next.aspect==Window.CONTENT_SCALE_ASPECT_EXPAND,"strict portrait logical config")
	_expect(not Policy.next_layout(portrait,true).change,"same orientation no write")
	var raw_landscape:=_canvas(1180,820)
	var landscape:=Policy.validate_sample(raw_landscape,Vector2i(2360,1640))
	var restored:=Policy.next_layout(landscape,true)
	_expect(restored.change and not restored.portrait and restored.size==Vector2i(1600,900) and restored.aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"restore exact legacy only")
	_expect(not Policy.next_layout(landscape,false).change,"ordinary initial landscape no write")
	var square:=Policy.validate_sample(_canvas(800,800),Vector2i(1600,1600))
	_expect(square.valid and not square.portrait,"square keeps landscape contract")
	_expect(not Policy.validate_sample(raw,Vector2i(2360,1640)).valid,"unsynchronized actual root backing rejected")
	var malformed:=raw.duplicate(true);malformed.backing=[1620,2360]
	_expect(not Policy.validate_sample(malformed,Vector2i(1620,2360)).valid,"wrong DPR backing rejected")
	malformed=raw.duplicate(true);malformed.automatic_downscale=true
	_expect(not Policy.validate_sample(malformed,Vector2i(1640,2360)).valid,"downscaled sample rejected")
	malformed=raw.duplicate(true);malformed.dpr=0
	_expect(not Policy.validate_sample(malformed,Vector2i(1640,2360)).valid,"zero DPR rejected")
	malformed=raw.duplicate(true);malformed.css_rect=[0,0,0,1180]
	_expect(not Policy.validate_sample(malformed,Vector2i(1640,2360)).valid,"hidden sample rejected")
	malformed=raw.duplicate(true);malformed.css_rect=[0,0,820,INF]
	_expect(not Policy.validate_sample(malformed,Vector2i(1640,2360)).valid,"nonfinite sample rejected")
	_expect(not Policy.validate_sample(null,Vector2i(1640,2360)).valid,"missing sample rejected")
	_expect(not Policy.next_layout(Policy.validate_sample(null,Vector2i()),true).change,"invalid sample retains actual previous layout")
	var fractional:=_canvas(819.25,1179.75,2.0)
	var valid_fractional:=Policy.validate_sample(fractional,Vector2i(1639,2360))
	_expect(valid_fractional.valid and valid_fractional.portrait,"rounded CSS/DPR backing accepted")
	_expect(raw.backing==[1640,2360] and raw.css_rect==[0,0,820.0,1180.0],"read-only source sample unchanged")
	print("IPAD PORTRAIT LAYOUT POLICY CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
