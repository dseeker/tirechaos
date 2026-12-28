class_name ArtistChainGoals
extends RefCounted
## Recordless first-through-late cascade qualification targets. The existing
## physics/contact graph and existing score formula continue to award only
## actual physical objects. No forced cascade, extra impulse or score injection.
const FLAG:="--artist-chain-goals-review"
const NEGATIVE:="--no-artist-chain-goals-review"
const OBJECTS:=[8,10,12,14,20]
const DEPTH:=[4,6,8,10,12]
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('artist-chain-goals-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-artist-chain-goals-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)
static func objects(stage:int)->int:return OBJECTS[clampi(stage,0,4)]
static func depth(stage:int)->int:return DEPTH[clampi(stage,0,4)]
static func met(stage:int,count:int,chain_depth:int,direct:int)->bool:
	return count>=objects(stage) and chain_depth>=depth(stage) and count>direct
