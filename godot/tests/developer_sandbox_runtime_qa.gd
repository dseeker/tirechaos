extends SceneTree
# Actual runtime and persistent menu gating, deliberately no game-world allocation.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
const Progress=Runtime.Progress
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func key(letter:String)->InputEventKey:
 var e:=InputEventKey.new();e.pressed=true;e.keycode=letter.to_upper().unicode_at(0);e.unicode=letter.unicode_at(0);return e
func run()->void:
 var normal:=Progress.new();normal.clean_stars[0]=1;normal.clean_scores[0]=1100
 check(normal.save_profile()==OK,"isolated normal career profile written")
 var before:=FileAccess.get_sha256(Progress.SAVE_PATH)
 var ordinary:=Runtime.new();ordinary.setup(false)
 check(not ordinary.progress.developer_sandbox and ordinary.mode==Progress.Mode.CAREER and ordinary.progress.available_tires().size()==2,"actual normal runtime uses real unlocked profile")
 var normal_selection:=ModeTireSelection.new();normal_selection.configure(PackedStringArray([]))
 check(not normal_selection.developer and normal_selection.available_ids().size()==2 and not normal_selection.choose("mining_truck"),"normal standalone selector honors earned real disk locks")
 Dev.enabled=true
 var trial_selection:=ModeTireSelection.new();trial_selection.configure(PackedStringArray([]))
 check(trial_selection.developer and trial_selection.recordless() and trial_selection.available_ids().size()==15 and trial_selection.choose("ultra_mining_truck") and FileAccess.get_sha256(Progress.SAVE_PATH)==before,"global developer session unlocks standalone choices in memory without modifying saved career")
 var sandbox:=Runtime.new();sandbox.setup(false)
 check(sandbox.read_only and sandbox.progress.developer_sandbox and sandbox.mode==Progress.Mode.PRACTICE and sandbox.progress.clean_stars==[0,0,0,0,0,0],"actual test runtime starts separate memory-only practice")
 var all:=true
 for i in 15:
  all=all and sandbox.select(i)
  var spec:=sandbox.spec()
  all=all and spec.has("mass") and float(spec.mass)>0. and float(spec.radius)>0.
 check(all and sandbox.selected_id=="ultra_mining_truck" and absf(float(sandbox.spec().mass)-4700.)<.001,"actual all 15 real tire specs selectable, 4700kg legendary retained")
 check(not sandbox.set_mode(Progress.Mode.CAREER) and not sandbox.set_mode(Progress.Mode.MASTERY) and sandbox.mode==Progress.Mode.PRACTICE,"actual runtime cannot leave practice while developer enabled")
 check(sandbox.choose_equip(11) and sandbox.begin(5),"actual legendary variant and Everest attempt token usable in dev")
 var ids:Array[String]=[]
 for i in 8:ids.append("test-target-"+str(i))
 var res:=sandbox.finish(9000,true,"RUN COMPLETE",false,{"hit_count":8,"hit_ids":ids})
 sandbox.save()
 check(res.get("passed",false) and not res.get("recorded",true) and sandbox.progress.records.is_empty() and FileAccess.get_sha256(Progress.SAVE_PATH)==before,"actual practice token finish cannot change real career bytes")
 var avalanche:Node=load("res://scripts/avalanche.gd").new()
 var dummy_path:="user://developer-avalanche-test-record.json"
 check(not avalanche._write_save(dummy_path,{"score":999}) and not FileAccess.file_exists(dummy_path),"actual Avalanche record/layout write blocked")
 avalanche.free()
 var trials:Node=load("res://scripts/advanced_trials.gd").new()
 var old_trials:=FileAccess.get_sha256(trials.RECORD_PATH) if FileAccess.file_exists(trials.RECORD_PATH) else ""
 trials._save_record()
 check((FileAccess.get_sha256(trials.RECORD_PATH) if FileAccess.file_exists(trials.RECORD_PATH) else "")==old_trials,"actual precision trial record write blocked")
 trials.free()
 Dev.enabled=false
 var normal_again:=ModeTireSelection.new();normal_again.configure(PackedStringArray([]))
 check(not normal_again.developer and not normal_again.recordless() and normal_again.available_ids().size()==2 and not normal_again.choose("mining_truck") and FileAccess.get_sha256(Progress.SAVE_PATH)==before,"new standalone selector after disabling developer restores byte-identical normal disk progression")
 var restored:=Runtime.new();restored.setup(false)
 check(not restored.progress.developer_sandbox and restored.progress.clean_stars[0]==1 and restored.progress.available_tires().size()==2 and FileAccess.get_sha256(Progress.SAVE_PATH)==before,"new real runtime restores legitimate saved progress")
 # Real universal navigation and its actual buttons, with a tiny empty scene.
 var nav:CanvasLayer=root.get_node("ModeNavigation")
 var placeholder:=Node3D.new();root.add_child(placeholder);current_scene=placeholder
 await process_frame
 check(not nav._developer_code_surface() and not nav._developer_key(key("C")),"actual gameplay/empty scene never recognizes code")
 nav.open_modes();await process_frame
 check(nav._developer_code_surface() and nav.hub.cards.size()==12 and nav.hub.cards.all(func(card):return not card.disabled) and TireModeHub.MODES[11][4]==FreeExplorePlacement.SCENE,"actual in-game menu supports code and all 12 modes including Free Exploration")
 var input_box:=LineEdit.new();nav.hub.add_child(input_box);input_box.grab_focus();await process_frame
 check(not nav._developer_code_surface() and not nav._developer_key(key("C")) and nav.developer_code.prefix.is_empty(),"focused real text field never captures the code")
 input_box.free();nav.hub.cards[0].grab_focus();await process_frame
 var all_prefix:=true
 for c in "CHAOSDE":all_prefix=all_prefix and nav._developer_key(key(c))
 check(all_prefix and not Dev.enabled and nav.developer_code.prefix=="CHAOSDE","actual menu key path accumulates prefix without premature scene change")
 nav.resume();await process_frame
 check(nav.developer_code.prefix.is_empty() and not nav._developer_code_surface(),"leaving menu clears partial code")
 Dev.enabled=true;nav._refresh_button()
 check(nav.dev_badge.visible,"global DEV MODE indicator visible during test session")
 Dev.enabled=false;nav._refresh_button()
 check(not nav.dev_badge.visible,"global DEV MODE indicator hidden when off")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.SAVE_PATH))
 print("DEVELOPER SANDBOX ACTUAL RUNTIME QA ",checks-bad,"/",checks)
 quit(bad)
