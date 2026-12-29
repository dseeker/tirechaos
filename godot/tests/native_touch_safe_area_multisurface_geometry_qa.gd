extends SceneTree
# Isolated actual Control tree + synthetic safe-area arithmetic only.
# No active native owner or real device/scene input is fabricated.
const Owner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
const Safe=preload("res://scripts/native_touch_safe_area_policy.gd")
var checks:=0
var failures:=0
var canceled:=0
var minimum_calls:=0

func _initialize()->void:
	_run.call_deferred()

func _expect(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(label)

func _cancel()->bool:
	canceled+=1
	return true

func _minimum()->Vector2:
	minimum_calls+=1
	return Vector2(700,300)

func _rect(parent:Node,control:Control,filter:int)->Control:
	parent.add_child(control)
	control.mouse_filter=filter
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control

func _apply_fixture(control:Control,offsets:Vector4)->void:
	# Fixture geometry, never real owner/platform activation.
	control.offset_left=offsets.x
	control.offset_top=offsets.y
	control.offset_right=offsets.z
	control.offset_bottom=offsets.w

func _run()->void:
	var yes:=PackedStringArray([Owner.POSITIVE])
	var both:=PackedStringArray([Owner.POSITIVE,Owner.NEGATIVE])
	_expect(not Owner.requested(PackedStringArray(),true,true,false),"default OFF")
	_expect(Owner.requested(yes,true,true,false),"explicit active real native review policy")
	_expect(not Owner.requested(both,true,true,false),"negative wins")
	_expect(not Owner.requested(yes,false,true,false) and not Owner.requested(yes,true,false,false) and not Owner.requested(yes,true,true,true),"Web/touch OFF/headless never activate")
	var layer:=CanvasLayer.new();root.add_child(layer)
	var outer:=_rect(layer,Control.new(),Control.MOUSE_FILTER_IGNORE)
	var launch:=_rect(outer,Control.new(),Control.MOUSE_FILTER_IGNORE)
	var garage:=_rect(outer,ColorRect.new(),Control.MOUSE_FILTER_STOP) as ColorRect
	var garage_content:=_rect(garage,MarginContainer.new(),Control.MOUSE_FILTER_PASS)
	var settings:=_rect(layer,ColorRect.new(),Control.MOUSE_FILTER_STOP) as ColorRect
	var settings_content:=_rect(settings,MarginContainer.new(),Control.MOUSE_FILTER_PASS)
	var overlay:=_rect(layer,ColorRect.new(),Control.MOUSE_FILTER_STOP) as ColorRect
	var overlay_content:=_rect(overlay,Control.new(),Control.MOUSE_FILTER_PASS)
	await process_frame
	_expect(Owner.eligible_layout(root,launch,null,outer),"exact nested launch interior accepted")
	_expect(Owner.eligible_layout(root,garage_content,garage,outer),"exact nested Garage STOP interior accepted")
	_expect(Owner.eligible_layout(root,settings_content,settings),"existing direct Settings STOP interior accepted")
	_expect(Owner.eligible_layout(root,overlay_content,overlay),"original direct Hub contract still accepted")
	_expect(not Owner.eligible_layout(root,launch),"implicit nested launch rejected")
	_expect(not Owner.eligible_layout(root,garage_content,garage),"implicit outer root rejected")
	_expect(not Owner.eligible_layout(root,garage_content,settings,outer),"wrong backdrop rejected")
	_expect(not Owner.eligible_layout(root,launch,garage,outer),"wrong launch backdrop rejected")
	_expect(not Owner.eligible_layout(root,outer,null,outer),"no double-inset ancestor ownership")
	outer.mouse_filter=Control.MOUSE_FILTER_STOP
	_expect(not Owner.eligible_layout(root,launch,null,outer),"outer must remain IGNORE")
	outer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	garage.mouse_filter=Control.MOUSE_FILTER_PASS
	_expect(not Owner.eligible_layout(root,garage_content,garage,outer),"Garage backdrop must remain STOP")
	garage.mouse_filter=Control.MOUSE_FILTER_STOP
	outer.offset_left=8
	_expect(not Owner.eligible_layout(root,launch,null,outer) and not Owner.eligible_layout(root,garage_content,garage,outer),"already-inset outer rejects double inset")
	outer.offset_left=0
	launch.scale=Vector2(0.9,1.0)
	_expect(not Owner.eligible_layout(root,launch,null,outer),"transformed safe content rejected")
	launch.scale=Vector2.ONE
	await process_frame
	var visible:=root.get_visible_rect()
	var safe_rect:=Rect2(visible.position+Vector2(20,12),visible.size-Vector2(45,28))
	var geometry:=Safe.from_pixels(visible,safe_rect,visible,Transform2D.IDENTITY,1.0)
	var proposal:=Owner.plan(geometry,Vector4.ZERO,{},Vector4.ZERO)
	_expect(not proposal.qualifies_actual,"synthetic geometry not actual iOS proof")
	var original_outer:=outer.get_global_rect()
	var original_garage:=garage.get_global_rect()
	var original_settings:=settings.get_global_rect()
	# Exercise one explicit interior at a time, restore exact baseline
	# before the next. No real owner/callback or platform fake.
	for content in [launch,garage_content,settings_content]:
		_apply_fixture(content,proposal.offsets)
		await process_frame
		_expect(content.get_global_rect()==geometry.logical_safe_inward,"actual chosen interior matches synthetic insets")
		_expect(outer.get_global_rect()==original_outer and garage.get_global_rect()==original_garage and settings.get_global_rect()==original_settings and root.get_visible_rect()==visible,"full backdrops/viewport untouched")
		_apply_fixture(content,Vector4.ZERO)
		await process_frame
		_expect(content.get_global_rect()==visible,"actual interior restored; no accumulated inset")
	_expect(Owner.fits_minimum(geometry,proposal.offsets,Vector2(1,1)),"actual proposed safe extent fits")
	_expect(not Owner.fits_minimum(geometry,proposal.offsets,visible.size+Vector2(1,1)),"minimum overflow never clipped")
	var owner:=Owner.new();root.add_child(owner)
	_expect(not owner.register_native_root(root,launch,true,_cancel,null,outer,_minimum),"actual headless nested launch registration refused")
	_expect(not owner.register_native_root(root,garage_content,true,_cancel,garage,outer),"actual headless nested Garage registration refused")
	_expect(not owner.register_native_root(root,settings_content,true,_cancel,settings),"actual headless Settings registration refused")
	owner.request_sample()
	await process_frame
	_expect(not owner.snapshot().active and owner.snapshot().writes==0 and canceled==0 and minimum_calls==0,"no active headless owner/callback/minimum query")
	owner.unregister_native_root()
	owner.queue_free();layer.queue_free()
	await process_frame
	_expect(canceled==0,"inactive teardown no native claim")
	print("NATIVE SAFE AREA MULTISURFACE GEOMETRY CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
