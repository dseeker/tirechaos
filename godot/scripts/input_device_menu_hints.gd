class_name InputDeviceMenuHints
extends Node
## Opt-in adapter for the exact MIT Input Helper 4.7.0 runtime. It observes
## actual menu input and maps prompts only; no gameplay remap, rumble, editor
## update checks, synthetic controller identities, or changed menu actions.
const FLAG:="--input-helper-menu-prompts"
const NO_FLAG:="--no-input-helper-menu-prompts"
const SOURCE_PATH:="res://addons/input_helper/input_helper.gd"
const RuntimeHelper=preload(SOURCE_PATH)
const KEYBOARD:="keyboard"
const DIRECTIONS:PackedStringArray=["ui_up","ui_down","ui_left","ui_right"]
const FAMILY_NAMES={"xbox":"XBOX CONTROLLER","switch":"SWITCH CONTROLLER","playstation":"PLAYSTATION CONTROLLER","steamdeck":"STEAM DECK","generic":"CONTROLLER"}
var helper:Node
var own_helper:=false
var prompt:Label
var return_button:Button
var original_prompt:=""
var original_return:=""
var actual_device:=""
var labels:Dictionary={}

static func requested(args:PackedStringArray=OS.get_cmdline_user_args())->bool:
 return FLAG in args and NO_FLAG not in args

static func attach(owner:Node,label:Label,back:Button)->InputDeviceMenuHints:
 if not requested():return null
 var adapter:=InputDeviceMenuHints.new();adapter.name="InputHelperMenuPrompts"
 adapter.prompt=label;adapter.return_button=back
 adapter.original_prompt=label.text;adapter.original_return=back.text
 owner.add_child(adapter)
 if not is_instance_valid(adapter.helper):adapter.queue_free();return null
 return adapter

func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 if Engine.has_singleton("InputHelper"):
  # Do not silently replace another singleton or report it as the pinned source.
  var existing:=Engine.get_singleton("InputHelper")
  if existing is Node and existing.get_script()==RuntimeHelper:helper=existing
  else:return
 else:
  helper=RuntimeHelper.new();helper.name="PinnedRuntimeInputHelper";own_helper=true
  add_child(helper)
 if not helper.has_signal("device_changed") or not helper.has_method("get_label_for_input"):return
 helper.connect("device_changed",_refresh)
 prompt.clip_text=true;prompt.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 _refresh(str(helper.get("device")),int(helper.get("device_index")))

func _exit_tree()->void:
 if own_helper and Engine.has_singleton("InputHelper") and Engine.get_singleton("InputHelper")==helper:
  Engine.unregister_singleton("InputHelper")

func _input_label(action:String)->String:
 if not InputMap.has_action(action):return ""
 var variants:Array=helper.call("get_keyboard_or_joypad_inputs_for_action",action)
 if variants.is_empty():return ""
 var event:InputEvent=variants[0]
 # Prefer a real digital button for navigation where the actual action has
 # both D-pad and analog bindings; otherwise display its existing real event.
 for candidate in variants:
  if (actual_device==KEYBOARD and candidate is InputEventKey) or (actual_device!=KEYBOARD and candidate is InputEventJoypadButton):event=candidate;break
 var native_label:=str(helper.call("get_label_for_input",event))
 return native_label

func _short(value:String)->String:
 var s:=value.to_upper().trim_suffix(" BUTTON").replace("LEFT STICK ","LS ").replace("RIGHT STICK ","RS ")
 return {"UP":"↑","DOWN":"↓","LEFT":"←","RIGHT":"→","ESCAPE":"ESC"}.get(s,s)

func _refresh(device:String,_device_index:int)->void:
 if not is_instance_valid(prompt) or not is_instance_valid(return_button):return
 actual_device=device;labels.clear()
 for action in DIRECTIONS:labels[action]=_input_label(action)
 labels["ui_accept"]=_input_label("ui_accept")
 labels["ui_cancel"]=_input_label("ui_cancel")
 var directions:=PackedStringArray()
 for action in DIRECTIONS:
  if not str(labels[action]).is_empty():directions.append(_short(labels[action]))
 var accept:=_short(labels["ui_accept"])
 if actual_device==KEYBOARD:
  return_button.text=original_return
  if directions.size()!=4 or accept.is_empty():prompt.text=original_prompt;return
  # Existing ModeNavigation handles its exact ESC key; arbitrary cancel
  # remapping is deliberately not advertised by this presentation adapter.
  prompt.text="KEYBOARD  /  %s  SELECT  •  %s  PLAY  •  ESC  BACK"%[" ".join(directions),accept]
 else:
  return_button.text="RETURN TO GAME"
  var family:String=FAMILY_NAMES.get(actual_device,"CONTROLLER")
  if directions.is_empty() or accept.is_empty():prompt.text=family+"  /  MENU CONTROLS NOT MAPPED";return
  # Accept selects the focused button, including the actual Return button.
  # Do not advertise a controller cancel/back action that the game lacks.
  prompt.text="%s  /  %s  SELECT  •  %s  PLAY / RETURN"%[family," ".join(directions),accept]

func snapshot()->Dictionary:
 return {"backend":"Input Helper 4.7.0" if is_instance_valid(helper) else "original","actual_device":actual_device,"actual_labels":labels.duplicate(),"prompt":prompt.text if is_instance_valid(prompt) else "","source_script":helper.get_script().resource_path if is_instance_valid(helper) else ""}
