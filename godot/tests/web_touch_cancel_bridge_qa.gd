extends SceneTree
## Bounded ID correlation only. No DOM/browser input claim.
const Transport=preload("res://scripts/web_touch_cancel_bridge.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok)
	if not ok:printerr("FAIL "+label)
func _initialize()->void:
	var t:=Transport.new()
	check(not t.install() and not t.snapshot().installed,"native transport does not install DOM listener")
	check(t._stage_ids([2,4,8]),"bounded exact identifier batch")
	check(t.snapshot().pending_ids==[2,4,8],"ordered exact pending IDs")
	check(not t.consume_actual_release(3) and t.snapshot().pending_ids==[2,4,8],"unmatched release never eats next ID")
	check(t.consume_actual_release(4) and t.snapshot().last_matched_id==4,"match exact actual release ID")
	check(not t.consume_actual_release(4) and t.snapshot().actual_matched_release_count==1,"one shot match only")
	t.actual_start(2)
	check(not t.consume_actual_release(2) and t.snapshot().stale_discarded==1,"new actual press reusing old ID clears stale cancel")
	check(t.consume_actual_release(8) and t.snapshot().pending_ids.is_empty(),"other actual matching ID unaffected")
	check(t._stage_ids([0,2147483647,-2147483648]) and t.consume_actual_release(-2147483648),"exact signed i32 boundaries, no renumbering")
	t.clear()
	check(t.snapshot().pending_ids.is_empty(),"explicit lifecycle clears pending")
	check(not t._stage_ids([1,1]),"duplicate malformed batch rejected")
	check(not t._stage_ids([1,2.1]) and t.snapshot().pending_ids.is_empty(),"fractional malformed ID batch rejected")
	check(not t._stage_ids([2147483648]) and not t._stage_ids([-2147483649]),"out-of-range ID rejected")
	check(not t._stage_ids(["7"]) and not t._stage_ids([]),"non-numeric and empty malformed batch rejected")
	var oversized:Array=[]
	for i in 33:oversized.append(i)
	check(not t._stage_ids(oversized) and t.snapshot().pending_ids.is_empty(),"engine 32-ID bound enforced")
	check(t._stage_ids([88]) and t._stage_ids([99]) and not t.consume_actual_release(88),"new cancel event discards never matched stale batch")
	check(t.consume_actual_release(99),"new exact batch still works")
	check(t._stage_ids([17]) and not t.consume_actual_release(18),"different ID cannot steal real cancel")
	t.dispose()
	check(not t.snapshot().installed and t.snapshot().pending_ids.is_empty() and not t.consume_actual_release(17),"dispose clears pending")
	print("WEB TOUCH CANCEL CORRELATION CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
