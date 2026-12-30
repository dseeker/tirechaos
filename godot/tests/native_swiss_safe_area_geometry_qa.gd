extends SceneTree
## Actual Controls and pure fit arithmetic only. Never impersonate iOS.
const Owner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:=6)->void:
	for i in n:await process_frame
func run()->void:
	if OS.get_environment("TOUCH_JOURNEY_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("swiss-career-touch-qa"):
		push_error("Use named disposable Swiss profile");quit(2);return
	root.content_scale_size=Vector2i(1280,720);root.size=Vector2i(1280,720)
	await frames()
	var layer:=CanvasLayer.new();root.add_child(layer)
	var outer:=Control.new();outer.name="NativeSwissFullHUDRoot";outer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(outer);outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var interior:=Control.new();interior.name="NativeSwissLaunchSafeInterior";interior.mouse_filter=Control.MOUSE_FILTER_IGNORE
	outer.add_child(interior);interior.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=SwissCareerTouchLaunchPanel.new();interior.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE);panel.layout_for_viewport()
	await frames()
	check(Owner.eligible_layout(root,interior,null,outer),"actual nested full-rect identity qualifies structural owner contract")
	check(not Owner.eligible_layout(root,panel,null,interior),"actual bottom-wide dock cannot be registered as full-rect owner")
	check(panel.get_parent()==interior and not panel.set_native_safe_parent(interior) and not is_instance_valid(panel.native_safe_parent),"actual headless refuses physical native parent activation")
	var minimum:=panel.native_safe_minimum()
	check(minimum.is_finite() and minimum.x>0.0 and minimum.y>0.0,"actual panel fixed-action/scroll minimum measured")
	var policy:Dictionary={"logical_visible":root.get_visible_rect()}
	check(Owner.fits_minimum(policy,Vector4(20,20,-20,-20),minimum),"pure prospective safe extent admits measured dock minimum")
	check(not Owner.fits_minimum(policy,Vector4(500,350,-500,-350),minimum),"pure insufficient safe extent refuses dock")
	outer.position+=Vector2(2,0);await frames(2)
	check(not Owner.eligible_layout(root,interior,null,outer),"actual translated outer root refused")
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);await frames(2)
	check(Owner.eligible_layout(root,interior,null,outer),"actual restored identity is eligible")
	var nav:Variant=root.get_node("ModeNavigation")
	var snapshot:Dictionary=nav.native_swiss_surface_snapshot()
	check(not nav.native_safe_review_requested() and not snapshot.configured and not snapshot.active and not is_instance_valid(nav.native_hub_safe_area),"actual headless/ordinary native-owner negative no-op")
	check(not snapshot.sheet_suspended and not snapshot.sheet_return_pending,"no phantom touch sheet owner")
	layer.queue_free();await frames()
	print("NATIVE SWISS SAFE GEOMETRY QA %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
