extends RefCounted
## Godot Web4.8 maps DOM touchcancel to an ordinary ScreenTouch release.
## Keep genuine DOM cancellation IDs until the exact engine release; no DOM
## event interception, synthetic input, coordinate or gameplay state writes.
const MAX_IDS:=32 # exact official Web JSTouchEvent identifier[32]
var _canvas:JavaScriptObject
var _callback:JavaScriptObject
var _pending:Dictionary={}
var installed:=false
var trusted_event_count:=0
var trusted_id_count:=0
var actual_matched_count:=0
var malformed_count:=0
var stale_discarded:=0
var last_dom_ids:Array[int]=[]
var last_matched_id:Variant=null

func install()->bool:
	if not OS.has_feature("web") or installed:return false
	var document:=JavaScriptBridge.get_interface("document")
	if document==null:return false
	_canvas=document.getElementById("canvas")
	if _canvas==null:return false
	_callback=JavaScriptBridge.create_callback(_dom_cancel)
	if _callback==null:return false
	# Target-phase capture runs before the existing Godot bubble listener.
	# Keep the callback reference until removal. Do not prevent or stop event.
	_canvas.addEventListener("touchcancel",_callback,true)
	installed=true
	return true

func dispose()->void:
	if installed and _canvas!=null and _callback!=null:_canvas.removeEventListener("touchcancel",_callback,true)
	installed=false
	_canvas=null;_callback=null
	clear()

func _identifier(value:Variant)->Variant:
	# Touch.identifier WebIDL long, written to i32 by Godot Web input bridge.
	# Never renumber; native event index is signed int32.
	if not (value is int or value is float):return null
	var f:=float(value)
	if not is_finite(f) or floorf(f)!=f or f< -2147483648. or f>2147483647.:return null
	return int(f)

func _stage_ids(values:Array)->bool:
	# Official non-threaded Web callback flushes actual releases synchronously.
	# Any old unmatched batch is stale: retain no unbounded cross-event queue.
	clear()
	last_dom_ids=[]
	if values.is_empty() or values.size()>MAX_IDS:
		malformed_count+=1;return false
	var parsed:Array[int]=[]
	for value in values:
		var identifier:Variant=_identifier(value)
		if identifier==null or parsed.has(identifier):
			malformed_count+=1;return false
		parsed.append(int(identifier))
	for identifier in parsed:_pending[identifier]=true
	last_dom_ids=parsed
	return true

func _dom_cancel(args:Array)->void:
	if not installed or args.size()!=1 or not args[0] is JavaScriptObject:return
	var event:JavaScriptObject=args[0]
	if not bool(event.isTrusted) or str(event.type)!="touchcancel":return
	trusted_event_count+=1
	var touches:JavaScriptObject=event.changedTouches
	if touches==null:
		clear();last_dom_ids=[];malformed_count+=1;return
	var count:Variant=_identifier(touches.length)
	if count==null or int(count)<1 or int(count)>MAX_IDS:
		clear();last_dom_ids=[];malformed_count+=1;return
	var values:Array=[]
	for i in int(count):
		var touch:JavaScriptObject=touches.item(i)
		if touch==null:
			clear();last_dom_ids=[];malformed_count+=1;return
		values.append(touch.identifier)
	if _stage_ids(values):trusted_id_count+=values.size()

func actual_start(index:int)->void:
	# A fresh actual press with a reused ID can never inherit old cancellation.
	if _pending.erase(index):stale_discarded+=1

func consume_actual_release(index:int)->bool:
	if not _pending.erase(index):return false
	actual_matched_count+=1
	last_matched_id=index
	return true

func clear()->void:
	stale_discarded+=_pending.size()
	_pending.clear()

func snapshot()->Dictionary:
	var pending:=_pending.keys();pending.sort()
	return {"installed":installed,"trusted_dom_cancel_events":trusted_event_count,"trusted_dom_identifiers":trusted_id_count,"actual_matched_release_count":actual_matched_count,"malformed_count":malformed_count,"stale_discarded":stale_discarded,"pending_ids":pending,"last_dom_ids":last_dom_ids.duplicate(),"last_matched_id":last_matched_id}
