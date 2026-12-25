class_name DeveloperSandboxSession
extends RefCounted
## Pure, process-local testing entitlement. Never serialized or loaded.
const CODE:="CHAOSDEV"
const KEY_GAP_MS:=2500
static var enabled:=false
# Non-sensitive selection context only, never the mutable real career profile.
static var return_context:Dictionary={}
var prefix:=""
var last_key_ms:=-1
func reset()->void:
	prefix="";last_key_ms=-1
func feed(letter:String,at_ms:int)->bool:
	if last_key_ms>=0 and at_ms-last_key_ms>KEY_GAP_MS:reset()
	if letter.length()!=1:
		reset();return false
	var codepoint:=letter.to_upper().unicode_at(0)
	if codepoint<65 or codepoint>90:
		reset();return false
	letter=letter.to_upper();last_key_ms=at_ms
	var candidate:=prefix+letter
	prefix=candidate if CODE.begins_with(candidate) else (letter if CODE.begins_with(letter) else "")
	if prefix==CODE:
		reset();return true
	return false
