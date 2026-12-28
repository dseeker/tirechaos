extends SceneTree
## Real public entry and actual native renderer. Only standard pressed/released
## inputs; no game state or progression updates. Native viewport bounds and
## keyboard/controller focus must stay within the visible settings page.
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=4)->void:
 for i in n:await process_frame
func key(code:Key)->void:
 var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
 await frames(2);e=InputEventKey.new();e.keycode=code;e.pressed=false;root.push_input(e,true);await frames()
func joy(code:JoyButton)->void:
 var e:=InputEventJoypadButton.new();e.button_index=code;e.pressed=true;root.push_input(e,true)
 await frames(2);e=InputEventJoypadButton.new();e.button_index=code;e.pressed=false;root.push_input(e,true);await frames()
func click(c:Control)->void:
 var p:=c.get_global_rect().get_center()
 var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true)
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=true;root.push_input(e,true)
 await frames(2);e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=false;root.push_input(e,true);await frames()
func snap(name:String)->void:
 await process_frame;await RenderingServer.frame_post_draw
 var out:=OS.get_environment("EXPERIMENTAL_OUTPUT")
 if not out.is_empty():check(root.get_texture().get_image().save_png(out+"/"+name+".png")==OK,"actual native framebuffer "+name)
func verify_focus(p:Node,expected:Control,label:String)->void:
 var f:=root.gui_get_focus_owner()
 check(f==expected and f.is_visible_in_tree() and f.focus_mode!=Control.FOCUS_NONE,label)
 if f is CheckButton:
  check(not f.disabled and p.experimental_scroll.get_global_rect().encloses(f.get_global_rect()),"enabled focused switch entirely visible inside list "+str(f.name))
func run()->void:
 change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"));await scene_changed;await frames(5)
 var game=current_scene;var p=root.get_node("PlayerSettings")
 var world_id:int=game.world.get_instance_id();var score:int=game.stage_score;var shots:int=game.shots
 await key(KEY_F12);check(p.panel.visible and paused,"real public settings opens and pauses the game")
 await click(p.experimental_button);check(p.experimental_visible,"real click opens experiment page")
 var vr:=root.get_visible_rect();var col:Rect2=p.experimental_column.get_global_rect();var scroll:Rect2=p.experimental_scroll.get_global_rect()
 check(vr.encloses(col) and vr.encloses(scroll) and vr.encloses(p.experimental_back.get_global_rect()) and vr.encloses(p.experimental_reset.get_global_rect()),"whole settings content, list and footer inside actual viewport")
 check(col.size.x>=vr.size.x*.55 and scroll.size.y>=vr.size.y*.48,"wide readable feature panel on actual logical viewport")
 print("ACTUAL EXPERIMENTAL LAYOUT ",JSON.stringify({"window_pixels":str(DisplayServer.window_get_size()),"visible_rect":str(vr),"page_rect":str(col),"scroll_rect":str(scroll)}))
 var order:Array[Control]=[]
 for feature in p.experimental_controls.values():
  if feature.disabled:check(feature.focus_mode==Control.FOCUS_NONE,"unavailable or overridden feature cannot receive focus "+str(feature.name))
  else:order.append(feature)
 order.append(p.experimental_reset);order.append(p.experimental_back)
 check(order.size()>2,"actual feature switches available")
 verify_focus(p,order[0],"initial focus actual first enabled switch");await snap("native-experiments-first-focus")
 for i in range(1,order.size()):
  await joy(JOY_BUTTON_DPAD_DOWN);verify_focus(p,order[i],"real controller D-pad follows visible enabled sequence "+str(i))
 await snap("native-experiments-bottom-focus")
 await joy(JOY_BUTTON_DPAD_DOWN);verify_focus(p,order[0],"real controller wraps to first enabled control")
 await key(KEY_TAB);verify_focus(p,order[1],"real keyboard Tab follows enabled sequence")
 await key(KEY_UP);verify_focus(p,order[0],"real keyboard Up returns to previous enabled control")
 await key(KEY_ESCAPE);check(p.panel.visible and not p.experimental_visible and paused,"Escape returns to ordinary Settings")
 await key(KEY_ESCAPE);check(not p.panel.visible and not paused,"second Escape returns to same live game")
 check(game.world.get_instance_id()==world_id and game.stage_score==score and game.shots==shots,"UI navigation preserves actual run")
 print("EXPERIMENTAL UI NATIVE QA ",tests," checks, ",failed," failures");quit(failed)
