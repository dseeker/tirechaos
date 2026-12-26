class_name ModeTireSelection
extends RefCounted
## Read-only career entitlement and actual stock carcass adapter for
## standalone modes. Fixed calibrated challenge equipment remains a
## distinct explicit choice; custom / developer runs are recordless.
const Progress=preload("res://scripts/career_progress.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const Art=preload("res://scripts/career_tire_art.gd")
var progress:=Progress.new()
var developer:=false
var capture:=false
var selected_id:=""
var run_started:=false
var run_tire_id:=""
var mixed_run:=false
var picker:OptionButton
var fit:Callable
var challenge_label:="Challenge tire"
func configure(args:PackedStringArray=OS.get_cmdline_user_args())->void:
	# The in-game CHAOSDEV toggle is process-local, not a CLI flag.
	# Every standalone mode is reconstructed on navigation; honor that
	# same temporary entitlement without loading or altering real progress.
	developer=DeveloperSandboxSession.enabled or "--dev-all-tires" in args or "--dev-trial-tires" in args
	capture="--capture-mode" in args
	if not developer and not capture:progress.load_profile()
func is_unlocked(id:String)->bool:return id in Progress.TIRE_IDS and (developer or progress.can_select_tire(id))
func available_ids()->Array[String]:
	var result:Array[String]=[]
	for id in Progress.TIRE_IDS:
		if is_unlocked(id):result.append(id)
	return result
func reason(id:String)->String:
	if id.is_empty():return ""
	if not is_unlocked(id):return progress.tire_gate_text(id)
	return str(fit.call(Art.lookup(id))) if fit.is_valid() else ""
func valid(id:String)->bool:return reason(id).is_empty()
func choose(id:String)->bool:
	if not valid(id):return false
	selected_id=id
	if is_instance_valid(picker):
		for i in picker.item_count:
			if str(picker.get_item_metadata(i))==id:picker.select(i);break
	return true
func recordless()->bool:return developer or capture or mixed_run
func mark_launch()->void:
	if not run_started:run_started=true;run_tire_id=selected_id
	elif selected_id!=run_tire_id:mixed_run=true
func reset_run()->void:
	run_started=false;run_tire_id="";mixed_run=false
func spec()->Dictionary:
	if selected_id.is_empty():return {}
	var s:=Art.lookup(selected_id);var i:=Progress.TIRE_IDS.find(selected_id)
	if s.is_empty() or i<0:return {}
	s.friction=Runtime.FRICTION[i];s.bounce=Runtime.BOUNCE[i];s.max_launch_speed=Runtime.MAX_SPEED[i]
	s.linear_damp=.035;s.angular_damp=.035;s.tread=1.;return s
func description()->String:
	if selected_id.is_empty():return challenge_label+("  •  NO RECORD" if recordless() else "  •  SCORED CHALLENGE")
	var s:=spec()
	return "%s  ·  Ø %.2f m  ·  %.2f kg  •  %s"%[s.name,2.*float(s.radius),float(s.mass),"DEV / RECORDLESS" if developer else ("MIXED / NO RECORD" if recordless() else "TIRE-SPECIFIC LOCAL BEST")]
func build_picker(parent:Container,callback:Callable,fit_check:Callable=Callable(),fixed_label:="Challenge tire")->OptionButton:
	fit=fit_check;challenge_label=fixed_label
	picker=OptionButton.new();picker.name="ModeTirePicker";picker.custom_minimum_size=Vector2(230,33);picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(picker)
	picker.add_item(challenge_label);picker.set_item_metadata(0,"")
	for i in Progress.TIRE_IDS.size():
		var id:String=Progress.TIRE_IDS[i];var s:=Art.lookup(id);var reason:=str(fit.call(s)) if fit.is_valid() else ""
		var earned:=is_unlocked(id);var text:String=Progress.TIRE_LABELS[i]+"  ·  %.2f kg"%float(s.mass)
		if not earned:text+="  🔒"
		elif not reason.is_empty():text+="  · DOES NOT FIT"
		picker.add_item(text);picker.set_item_metadata(i+1,id)
		picker.set_item_disabled(i+1,not earned or not reason.is_empty())
		picker.set_item_tooltip(i+1,reason if earned else progress.tire_gate_text(id))
	picker.item_selected.connect(func(i):
		var id:=str(picker.get_item_metadata(i))
		if valid(id):callback.call(id))
	choose(selected_id if valid(selected_id) else "")
	return picker
func refresh_picker()->void:
	if not is_instance_valid(picker):return
	for i in range(1,picker.item_count):
		var id:=str(picker.get_item_metadata(i));var text:String=Progress.TIRE_LABELS[Progress.TIRE_IDS.find(id)]+"  ·  %.2f kg"%float(Art.lookup(id).mass)
		var gate:=reason(id)
		if not is_unlocked(id):text+="  🔒"
		elif not gate.is_empty():text+="  · DOES NOT FIT"
		picker.set_item_text(i,text);picker.set_item_disabled(i,not gate.is_empty());picker.set_item_tooltip(i,gate)
func set_editable(enabled:bool)->void:
	if is_instance_valid(picker):picker.disabled=not enabled
func mesh(rings:int=128)->ArrayMesh:return Art.build(spec(),rings)
func material()->ShaderMaterial:return Art.material(spec(),progress.livery_for(selected_id))
func inertia(horizontal:=false)->Vector3:
	var x:=Runtime.ring_inertia(spec())
	return Vector3(x.x,x.z,x.y) if horizontal else x
