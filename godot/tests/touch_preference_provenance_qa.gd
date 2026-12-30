extends SceneTree
## Pure actual GDScript provenance fixture. No user:// writes or game autoload.
## Separate actual PlayerSettings and Web cross-path persistence still required.
const Touch=preload("res://scripts/touch_preference_provenance.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1;printerr("FAIL "+label)

func _initialize()->void:
	var stock:Dictionary={"touch_first_controls":false,"existing_feature":true,"other_feature":false}
	var tablet:=stock.duplicate();tablet[Touch.KEY]=true
	var ordinary:=Touch.absent()
	check(not Touch.effective(ordinary,false) and Touch.effective(ordinary,true),"absent derives each profile without override")
	var absent_ordinary:=Touch.serializable(stock,ordinary)
	var absent_tablet:=Touch.serializable(tablet,ordinary)
	check(absent_ordinary==absent_tablet,"ordinary/iPad unrelated saves exact same sparse values")
	check(not absent_tablet.values.has(Touch.KEY) and not absent_tablet.has(Touch.META),"derived tablet true not serialized")
	check(absent_tablet.values=={"existing_feature":true,"other_feature":false},"other flags preserved exactly")
	check(Touch.serializable({"existing_feature":true},ordinary)=={"values":{"existing_feature":true}},"unregistered touch no behavior change")
	var legacy_false:=Touch.decode({Touch.KEY:false})
	var legacy_true:=Touch.decode({Touch.KEY:true})
	check(legacy_false==Touch.explicit(false) and legacy_true==Touch.explicit(true),"legacy bool conservative explicit")
	check(not Touch.effective(legacy_false,true) and not Touch.effective(legacy_false,false),"legacy explicit false retained both profiles")
	check(Touch.effective(legacy_true,true) and Touch.effective(legacy_true,false),"legacy explicit true retained both profiles")
	var explicit_false:=Touch.serializable(tablet,legacy_false)
	var explicit_true:=Touch.serializable(stock,legacy_true)
	check(explicit_false.values[Touch.KEY]==false and explicit_false[Touch.META]=="explicit","false stored not resolved tablet true")
	check(explicit_true.values[Touch.KEY]==true and explicit_true[Touch.META]=="explicit","true stored not resolved ordinary false")
	check(explicit_false.values.existing_feature and not explicit_false.values.other_feature and explicit_true.values.existing_feature and not explicit_true.values.other_feature,"explicit touch choice does not change others")
	check(Touch.decode(explicit_false.values,true,explicit_false[Touch.META])==legacy_false and Touch.decode(explicit_true.values,true,explicit_true[Touch.META])==legacy_true,"explicit serialized roundtrip")
	var copy_flags:Dictionary={Touch.KEY:true,"touch_copy_review":false,"existing_feature":true}
	var copy_payload:=Touch.serializable(copy_flags,legacy_false)
	check(copy_payload.values=={Touch.KEY:false,"touch_copy_review":false,"existing_feature":true},"touch explicit OFF and copy explicit OFF remain exact alongside old keys")
	copy_flags["touch_copy_review"]=true
	var blocked_copy:=Touch.serializable(copy_flags,legacy_false)
	check(blocked_copy.values=={Touch.KEY:false,"touch_copy_review":true,"existing_feature":true},"dependent saved ON retained while touch explicitly OFF")
	check(Touch.serializable(copy_flags,ordinary).values=={"touch_copy_review":true,"existing_feature":true},"derived touch absent remains sparse without removing copy preference")
	var reset:=Touch.inherited()
	var reset_payload:=Touch.serializable(tablet,reset)
	check(not reset_payload.values.has(Touch.KEY) and reset_payload[Touch.META]=="inherit","deliberate reset sparse marker")
	check(Touch.decode(reset_payload.values,true,reset_payload[Touch.META])==reset,"intentional inherit roundtrip")
	check(not Touch.effective(reset,false) and Touch.effective(reset,true),"reset profile-specific default")
	check(Touch.newer(legacy_false,legacy_true)==legacy_true and Touch.newer(legacy_true,legacy_false)==legacy_false,"newer valid explicit wins")
	check(Touch.newer(legacy_false,ordinary)==legacy_false and Touch.newer(legacy_true,ordinary)==legacy_true,"missing legacy journal never erases explicit config")
	check(Touch.newer(legacy_false,reset)==reset,"newer intentional inherit accepted")
	check(Touch.decode({},true,"explicit").mode=="invalid" and Touch.decode({Touch.KEY:false},true,"inherit").mode=="invalid","contradictory provenance invalid")
	check(Touch.decode({Touch.KEY:"false"}).mode=="invalid" and Touch.decode({},true,null).mode=="invalid","malformed raw value or marker invalid")
	check(Touch.newer(legacy_false,Touch.decode({Touch.KEY:true},true,"bogus"))==legacy_false,"malformed journal must not overwrite known false")
	var config:=ConfigFile.new()
	check(Touch.from_config(config)==ordinary,"missing CFG mode/key")
	config.set_value("experimental",Touch.KEY,false)
	check(Touch.from_config(config)==legacy_false,"legacy actual ConfigFile explicit false")
	config.set_value("experimental_meta",Touch.META,"bogus")
	check(Touch.from_config(config)==legacy_false,"malformed actual ConfigFile provenance preserves valid legacy bool")
	config.set_value("experimental_meta",Touch.META,"explicit")
	check(Touch.from_config(config)==legacy_false,"actual ConfigFile explicit marker")
	config.erase_section_key("experimental",Touch.KEY)
	config.set_value("experimental_meta",Touch.META,"inherit")
	check(Touch.from_config(config)==reset,"actual ConfigFile deliberate reset")
	var raw:=ConfigFile.new()
	raw.set_value("settings","quality",2);raw.set_value("experimental","existing_feature",true)
	var stored:=Touch.serializable(tablet,ordinary)
	for key in stored.values:raw.set_value("experimental",key,stored.values[key])
	check(raw.get_value("settings","quality")==2 and raw.get_value("experimental","existing_feature")==true and not raw.has_section_key("experimental",Touch.KEY),"unrelated quality and other flag exact, no touch materialization")
	print("TOUCH PROVENANCE CHECKS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
