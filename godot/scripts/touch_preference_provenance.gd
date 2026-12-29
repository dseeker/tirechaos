extends RefCounted
## Only the new touch feature has profile-dependent default provenance.
## Do not infer an explicit choice from a resolved/profile-derived boolean.
const KEY:="touch_first_controls"
const META:="touch_preference_mode"

static func absent()->Dictionary:return {"mode":"absent"}
static func inherited()->Dictionary:return {"mode":"inherit"}
static func explicit(value:bool)->Dictionary:return {"mode":"explicit","value":value}

static func decode(raw:Dictionary,marker_present:bool=false,marker:Variant=null)->Dictionary:
	if not marker_present:
		if not raw.has(KEY):return absent()
		if raw[KEY] is bool:return explicit(raw[KEY]) # conservative legacy choice
		return {"mode":"invalid"}
	if marker is String:
		if marker=="explicit" and raw.has(KEY) and raw[KEY] is bool:return explicit(raw[KEY])
		if marker=="inherit" and not raw.has(KEY):return inherited()
	return {"mode":"invalid"}

static func from_config(config:ConfigFile)->Dictionary:
	var raw:Dictionary={}
	if config.has_section_key("experimental",KEY):raw[KEY]=config.get_value("experimental",KEY)
	var has_marker:=config.has_section_key("experimental_meta",META)
	var marker:Variant=config.get_value("experimental_meta",META) if has_marker else null
	var state:=decode(raw,has_marker,marker)
	if state.mode=="invalid":
		# A malformed provenance marker must never erase a known legacy bool.
		if raw.has(KEY) and raw[KEY] is bool:return explicit(raw[KEY])
		return absent()
	return state

static func newer(current:Dictionary,incoming:Dictionary)->Dictionary:
	# A legacy journal missing this newly introduced feature cannot itself
	# mean the user explicitly reset a known ConfigFile override; malformed
	# new provenance similarly cannot overwrite known valid prior choice.
	if incoming.get("mode") in ["explicit","inherit"]:return incoming.duplicate()
	return current.duplicate()

static func effective(state:Dictionary,profile_default:bool)->bool:
	return bool(state.value) if state.get("mode")=="explicit" else profile_default

static func serializable(values:Dictionary,state:Dictionary)->Dictionary:
	var payload:=values.duplicate()
	if not values.has(KEY):return {"values":payload}
	var mode:Variant=state.get("mode","absent")
	var result:Dictionary={"values":payload}
	if mode=="explicit":
		payload[KEY]=bool(state.value)
		result[META]="explicit"
	else:
		payload.erase(KEY)
		# Only an intentional Restore Defaults action records inheritance.
		# Mere absence is still absence, including unrelated settings saves.
		if mode=="inherit":result[META]="inherit"
	return result
