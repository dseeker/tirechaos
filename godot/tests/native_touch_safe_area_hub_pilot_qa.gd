extends SceneTree
## Deterministic owner/Hub interior geometry + actual headless no-op.
## Synthetic pixel samples never activate or qualify actual native iOS.
const Owner=preload("res://scripts/native_touch_safe_area_owner_review.gd")
const Safe=preload("res://scripts/native_touch_safe_area_policy.gd")
var checks:=0
var failures:=0
var canceled:=0

func _initialize()->void:
	_run.call_deferred()

func _expect(condition:bool,description:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error(description)

func _cancel()->void:
	canceled+=1

func _run()->void:
	var no_args:=PackedStringArray()
	var yes:=PackedStringArray([Owner.POSITIVE])
	var both:=PackedStringArray([Owner.POSITIVE,Owner.NEGATIVE])
	_expect(not Owner.requested(no_args,true,true,false),"default OFF")
	_expect(Owner.requested(yes,true,true,false),"explicit positive iOS")
	_expect(not Owner.requested(both,true,true,false),"negative wins")
	_expect(not Owner.requested(yes,false,true,false),"non-iOS unchanged")
	_expect(not Owner.requested(yes,true,false,false),"disabled touch unchanged")
	_expect(not Owner.requested(yes,true,true,true),"headless/native mock not allowed")
	var visible:=Rect2(0,0,800,400)
	var window:=Rect2(100,50,1600,800)
	var transform:=Transform2D(Vector2(2,0),Vector2(0,2),Vector2.ZERO)
	var baseline:=Vector4(10,8,-10,-8)
	var p:=Safe.from_pixels(window,Rect2(140,90,1520,720),visible,transform,2.0)
	var first:=Owner.plan(p,baseline,{},baseline)
	_expect(first.offsets==Vector4(30,28,-30,-28),"insets added once to baseline")
	_expect(first.fingerprint_changed and first.geometry_changed and first.requires_cancel,"initial actual movement would cancel")
	_expect(not first.qualifies_actual,"synthetic geometry not actual iOS proof")
	_expect(Owner.fits_minimum(p,first.offsets,Vector2(700,300)),"safe extent fits actual proposed minimum")
	_expect(not Owner.fits_minimum(p,first.offsets,Vector2(750,300)),"minimum overflow fails instead of clipping")
	var repeat:=Owner.plan(p,baseline,first.fingerprint,first.offsets)
	_expect(not repeat.fingerprint_changed and not repeat.geometry_changed and not repeat.requires_cancel,"same sample no write/cancel")
	_expect(repeat.offsets==first.offsets,"no accumulated insets")
	var shifted:=Safe.from_pixels(window,Rect2(180,90,1480,720),visible,transform,2.0)
	var change:=Owner.plan(shifted,baseline,repeat.fingerprint,repeat.offsets)
	_expect(change.geometry_changed and change.requires_cancel,"same viewport size, different safe area reflows and cancels")
	_expect(change.offsets==Vector4(50,28,-30,-28),"changed inset based original offsets")
	var raw_changed:=shifted.duplicate(true)
	raw_changed["screen"]=2
	var raw_step:=Owner.plan(raw_changed,baseline,change.fingerprint,change.offsets)
	_expect(raw_step.fingerprint_changed and not raw_step.geometry_changed and raw_step.requires_cancel,"screen identity changes without geometry still cancel")
	var invalid:=Safe.from_pixels(window,Rect2(),visible,transform,2.0)
	var fallback:=Owner.plan(invalid,baseline,raw_step.fingerprint,raw_step.offsets)
	_expect(fallback.offsets==baseline and fallback.geometry_changed and fallback.requires_cancel,"invalid geometry restores original layout")
	_expect(not fallback.qualifies_actual,"fallback unqualified")
	var same_fallback:=Owner.plan(invalid,baseline,fallback.fingerprint,fallback.offsets)
	_expect(not same_fallback.geometry_changed and not same_fallback.requires_cancel,"repeated invalid fallback stable")
	var full:=Safe.from_pixels(window,window,visible,transform,2.0)
	var full_step:=Owner.plan(full,baseline,{},baseline)
	_expect(full_step.offsets==baseline and not full_step.geometry_changed,"no safe inset leaves offsets untouched")
	var point_changed:=Safe.from_pixels(window,window,visible,transform,3.0)
	var point_step:=Owner.plan(point_changed,baseline,full_step.fingerprint,full_step.offsets)
	_expect(point_step.fingerprint_changed and point_step.requires_cancel and not point_step.geometry_changed,"point scale change witnessed without offsets")
	_expect(point_changed.point_metrics.minimum_logical==66,"realistic minimum derived independently")
	var layer:=CanvasLayer.new()
	root.add_child(layer)
	var control:=Control.new()
	layer.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.offset_left=10
	var owner:=Owner.new()
	root.add_child(owner)
	var original:=control.offset_left
	var viewport:=root.get_visible_rect()
	var result:=owner.register_native_root(root,control,true,_cancel)
	_expect(not result and not owner.snapshot().active,"actual headless native review cannot register")
	owner.request_sample()
	await process_frame
	await process_frame
	_expect(owner.snapshot().writes==0 and canceled==0,"inactive source no callback or writes")
	_expect(control.offset_left==original and root.get_visible_rect()==viewport,"inactive controls and viewport unchanged")
	owner.unregister_native_root()
	var backdrop:=ColorRect.new()
	layer.add_child(backdrop)
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content:=MarginContainer.new()
	backdrop.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	_expect(Owner.eligible_layout(root,content,backdrop),"explicit direct full-screen STOP backdrop accepts one content root")
	_expect(not Owner.eligible_layout(root,content),"nested root without explicit backdrop rejected")
	_expect(not Owner.eligible_layout(root,backdrop,backdrop),"never register backdrop itself as nested content")
	backdrop.mouse_filter=Control.MOUSE_FILTER_PASS
	_expect(not Owner.eligible_layout(root,content,backdrop),"non-blocking backdrop rejected")
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	backdrop.offset_left=5
	_expect(not Owner.eligible_layout(root,content,backdrop),"already-inset backdrop rejects double inset")
	backdrop.offset_left=0
	await process_frame
	var before_backdrop:=backdrop.get_global_rect()
	var before_content:=content.get_global_rect()
	var v:=root.get_visible_rect()
	var synthetic_safe:=Rect2(v.position+Vector2(20,12),v.size-Vector2(45,28))
	var geometry:=Safe.from_pixels(v,synthetic_safe,v,Transform2D.IDENTITY,1.0)
	var proposal:=Owner.plan(geometry,Vector4.ZERO,{},Vector4.ZERO)
	_expect(not proposal.qualifies_actual,"synthetic actual-control geometry is unqualified")
	_expect(Owner.fits_minimum(geometry,proposal.offsets,content.get_combined_minimum_size()),"actual synthetic shell minimum fits")
	# Only the fixture applies its synthetic proposal to an isolated Control.
	# No actual native registration, game owner or touch action is bypassed.
	content.offset_left=proposal.offsets.x
	content.offset_top=proposal.offsets.y
	content.offset_right=proposal.offsets.z
	content.offset_bottom=proposal.offsets.w
	await process_frame
	_expect(backdrop.get_global_rect()==before_backdrop and backdrop.mouse_filter==Control.MOUSE_FILTER_STOP,"full dimmer and STOP untouched")
	_expect(content.get_global_rect()==geometry.logical_safe_inward and content.get_global_rect()!=before_content,"actual nested UI geometry only")
	_expect(root.get_visible_rect()==viewport,"3D root viewport unchanged")
	var nested_result:=owner.register_native_root(root,content,true,_cancel,backdrop)
	_expect(not nested_result and owner.snapshot().writes==0 and canceled==0,"actual non-iOS nested registration remains no-op")
	content.offset_left=0
	content.offset_top=0
	content.offset_right=0
	content.offset_bottom=0
	await process_frame
	_expect(content.get_global_rect()==before_content,"actual Control baseline restored exactly in isolated fixture")
	owner.queue_free()
	layer.queue_free()
	await process_frame
	_expect(canceled==0,"inactive lifetime no cancellation")
	print("NATIVE SAFE AREA OWNER CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
