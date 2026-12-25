extends SceneTree
# Actual stable career scene, real keyboard sequence and real garage controls.
# Uses isolated userdata; no fabricated completion or award. No render needed.
const Dev=preload("res://scripts/developer_sandbox_session.gd")
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func type_code()->void:
 for letter in "CHAOSDEV":
  var e:=InputEventKey.new();e.pressed=true;e.keycode=letter.to_upper().unicode_at(0);e.unicode=letter.to_lower().unicode_at(0)
  root.push_input(e)
  await process_frame
  e=InputEventKey.new();e.pressed=false;e.keycode=letter.to_upper().unicode_at(0);root.push_input(e)
func new_scene_from(old_id:int,nav:CanvasLayer)->Node:
 for i in 300:
  await process_frame
  if is_instance_valid(current_scene) and current_scene.get_instance_id()!=old_id and not nav.pending_scene_change:
   await process_frame;await physics_frame
   return current_scene
 return null
func run()->void:
 var seed:=Progress.new();seed.clean_stars[0]=1;seed.clean_scores[0]=1100;seed.selected_tire="adult_bike"
 check(seed.save_profile()==OK,"isolated normal career profile seeded")
 var hash:=FileAccess.get_sha256(Progress.SAVE_PATH)
 var original:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(original);current_scene=original
 for i in 4:await physics_frame
 var nav:CanvasLayer=root.get_node("ModeNavigation")
 check(original.career.progress.available_tires().size()==2 and original.career.progress.clean_stars[0]==1 and not Dev.enabled and original.career.selected_id=="adult_bike","actual released career starts with legitimate saved locks and real selected tire")
 check(original._career_set_stage(0,Progress.Mode.CAREER) and original.biome==0,"normal player chooses a nonrecommended previously unlocked mountain before dev toggle")
 check(not nav._developer_code_surface(),"actual gameplay cannot consume code")
 var old_id:=original.get_instance_id();nav.open_modes();await process_frame
 check(nav.menu_open and nav.hub.visible,"actual in-game mode menu open")
 await type_code()
 var g:Node3D=await new_scene_from(old_id,nav)
 if g==null:check(false,"actual developer code scene transition");quit(bad+1);return
 var p:Progress=g.career.progress;var garage:Control=g.career_panel
 check(Dev.enabled and p.developer_sandbox and g.career.mode==Progress.Mode.PRACTICE and g.career.read_only and nav.dev_badge.visible and garage.visible,"actual keyboard CHAOSDEV opens unmistakable no-record developer garage")
 var all_stages:=true
 for i in 6:all_stages=all_stages and not garage.stage_picker.is_item_disabled(i)
 check(all_stages and garage.rows.size()==15 and garage.mode_picker.is_item_disabled(0) and garage.mode_picker.is_item_disabled(1),"actual garage UI exposes six stage choices and fifteen tires, only dev practice mode")
 garage.rows[14].pressed.emit();await process_frame
 check(g.career.selected_id=="ultra_mining_truck" and absf(g.tire.mass-4700.)<.1,"actual garage equips real 4700kg legendary tire and rebuilds physical body")
 garage.stage_picker.select(1)
 var button:Button
 for b:Button in garage.find_children("*","Button",true,false):
  if b.text.begins_with("LOAD MOUNTAIN"):button=b;break
 if button==null:check(false,"actual load mountain control exists");quit(bad+1);return
 button.pressed.emit();await physics_frame;await process_frame
 check(g.biome==1 and g.career.selected_id=="ultra_mining_truck" and g.state=="READY" and not garage.visible,"actual mountain picker loads Highland with selected dev tire")
 check(p.records.is_empty() and FileAccess.get_sha256(Progress.SAVE_PATH)==hash,"real persistent profile byte-identical after developer selection and stage change")
 old_id=g.get_instance_id();nav.open_modes();await process_frame
 await type_code()
 var restored:Node3D=await new_scene_from(old_id,nav)
 if restored==null:check(false,"actual toggle off scene transition");quit(bad+1);return
 check(not Dev.enabled and not nav.dev_badge.visible and not restored.career.progress.developer_sandbox and restored.career.mode==Progress.Mode.CAREER,"same actual code disables dev mode and restores normal career")
 check(restored.career.progress.clean_stars[0]==1 and restored.career.progress.available_tires().size()==2 and not restored.career.progress.stage_available(5,Progress.Mode.CAREER) and restored.biome==0 and restored.career.selected_id=="adult_bike" and FileAccess.get_sha256(Progress.SAVE_PATH)==hash,"normal real unlocks, original mountain/tire and saved file restored exactly")
 print("DEVELOPER SANDBOX ACTUAL FLOW QA ",checks-bad,"/",checks)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.SAVE_PATH))
 quit(bad)
