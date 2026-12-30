#!/usr/bin/env python3
"""Actual instrumented mobile Web touch E2E; no mouse/keyboard/game setters.

Chromium touch emulation is not a physical iPad/Safari/M1 device claim.
Only actual CDP touchStart/Move/End/Cancel gestures on real UI geometry.
Refuse unsealed exports, non-active adapter, missing target or false proof.
"""
import argparse, functools, hashlib, http.server, json, math, pathlib, shutil, tempfile, threading, time
from urllib.parse import urlsplit, unquote, parse_qs
from PIL import Image
from playwright.sync_api import sync_playwright
from web_touch_cdp_stream import InitialResponseStream
from web_touch_transition_receipt import verify_transition_receipt
from web_touch_avalanche_reset import verify_planning_return, verify_fresh_countdown
from web_touch_settings_scroll import measured_scrollbar, verify_scroll_arbitration
from web_touch_qa_server import PROTECTED_LARGE, copy_paced_large, verify_initial_large_pace
from web_touch_cdp_surface import METHOD, screenshot_deadline, capture_page_surface, verify_same_target, bind_device_metrics
from web_touch_cdp_screencast import METHOD as SCREENCAST_METHOD, capture_screencast_surface

PUBLIC="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
MODE_GROUPS={"playgrounds":("02","05","06","12"),"precision":("03","04","08","09"),"adrenaline":("07","10","11")}
ALL_MATRIX_MODE_IDS=tuple(f"{n:02d}" for n in range(2,13))
assert sorted(n for group in MODE_GROUPS.values() for n in group)==list(ALL_MATRIX_MODE_IDS)
UA="Mozilla/5.0 (iPad; CPU OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1"
LAND=(1180,820);PORTRAIT=(820,1180);SHORT_SETTINGS=(960,540);DPR=2;MIN_TARGET_CSS=44.0
BAD=("script error","shader error","failed to compile","uncaught runtimeerror","webgl: invalid_operation","webgl: context lost")
DOM_OBSERVER="""(() => {
 const rows=[]; let seq=0;
 Object.defineProperty(window,'__tcTouchE2EDomInputs',{value:rows,writable:false});
 for(const type of ['pointerdown','pointermove','pointerup','pointercancel','touchstart','touchmove','touchend','touchcancel']) {
  document.addEventListener(type,e=>{
   const t=e.changedTouches?.[0];
   const changed=Array.from(e.changedTouches||[],t=>({identifier:t.identifier,x:t.clientX,y:t.clientY}));
   const active=Array.from(e.touches||[],t=>t.identifier);
   rows.push({seq:++seq,type, trusted:e.isTrusted,pointerType:e.pointerType||'touch',id:e.pointerId??t?.identifier??null,
      changed,active,x:e.clientX??t?.clientX??null,y:e.clientY??t?.clientY??null,at:performance.now()});
   if(rows.length>512) rows.shift();
  },{capture:true,passive:true});
 }
})()"""
READ="""() => {
 const canvas=document.querySelector('#canvas'), r=canvas?.getBoundingClientRect(), v=visualViewport;
 return {q:window.__tireChaosTouchE2EReadback||null,w:window.__tireChaosStatus||null,raw_receipt:window.__tireChaosTouchE2ERawReceipt||null,
 dom:window.__tcTouchE2EDomInputs||[], canvas:r?{css:[r.left,r.top,r.width,r.height],backing:[canvas.width,canvas.height]}:null,
 viewport:{inner:[innerWidth,innerHeight],visual:v?[v.width,v.height,v.offsetLeft,v.offsetTop]:null,dpr:devicePixelRatio,maxTouchPoints:navigator.maxTouchPoints,orientation:screen.orientation?.type||null,visibility:document.visibilityState},
 shell:typeof window.__tireChaosIpadViewportSnapshot==='function'?window.__tireChaosIpadViewportSnapshot():null,
 profile:window.__tireChaosIpadFullQualityProfile===true,touch_profile:window.__tireChaosTouchProfileRequested===true};
}"""
def hash_file(path):
 h=hashlib.sha256()
 with path.open("rb") as f:
  for b in iter(lambda:f.read(1024*1024),b""):h.update(b)
 return h.hexdigest()
def verify_dist(dist,seal):
 assert seal["public_base"]==PUBLIC and seal["qa_only"] and not seal["public_media_eligible"]
 assert seal["artifact_manifest_verified"] and seal["package_kind"]=="instrumented_qa_web_export_not_public"
 actual={}
 for f in sorted(dist.rglob("*")):
  assert not f.is_symlink(),f
  if f.is_file():actual[f.relative_to(dist).as_posix()]={"bytes":f.stat().st_size,"sha256":hash_file(f)}
 assert actual==seal["files"],"actual export differs from sealed all-file inventory"
 return actual
def finite(x):return isinstance(x,(int,float)) and math.isfinite(x)
def same(a,b,keys):return all(a.get(k)==b.get(k) for k in keys)
def dist3(a,b):return math.dist(a,b) if a and b else 0
def normal(s):return " ".join((s or "").replace("✓","").split()).casefold()
def state(x):return x["q"]["state"]
def controls(x):return x["q"]["controls"]
def counter(x,k):return x["q"]["input_counters"][k]
def adapter(x):return state(x).get("touch_adapter",{})
def camera(x):
 s=state(x)
 return tuple(s.get(k) for k in ("camera_choice","camera_view","camera_manual","camera_manual_view"))
def progress(x):
 s=state(x)
 return (s.get("run_id"),s.get("shot"),s.get("attempt"),s.get("attempts"),s.get("launches"),s.get("released"))
def score(x):
 s=state(x);return (s.get("stage_score"),s.get("score"),s.get("career_unique_hits"),s.get("hits"))
def assert_zero_input_fallback(x):
 assert counter(x,"key")==0 and counter(x,"mouse_button")==0,x["q"]["input_counters"]
 assert state(x)["actual_input_mouse_from_touch"] is False and state(x)["actual_input_touch_from_mouse"] is False
 assert adapter(x).get("direct_screen_events") is True and adapter(x).get("emulate_mouse_from_touch") is False
class TouchDriver:
 def __init__(self,page,out,profile,layout_arm="both",geographic_screencast=False):
  self.page=page;self.out=out;self.profile=profile;self.cdp=page.context.new_cdp_session(page)
  self.geographic_screencast=geographic_screencast;self.screencast_session=0;self.native_display_initial=None
  self.layout_arm=layout_arm;self.evidence=[];self.actions=[];self.screens=[];self.target_sizes=[];self.cancel_witnesses=[];self.completed_modes=[];self.completed_geographic=[];self.rotation_witnesses=[];self.action_sheet_scroll_witnesses=[];self.screenshot_attempts=[];self.legacy_witnesses=[];self.device_metrics_bindings=[];self.fingers={};self.last=None
 def bind_initial_device_metrics(self):
  assert not self.device_metrics_bindings
  if self.geographic_screencast:self.native_display_initial=self.actual_native_display()
  self.device_metrics_bindings.append({"phase":"initial-before-navigation",**bind_device_metrics(self.page,self.cdp,LAND,DPR)})
 def actual_native_display(self):
  # Independent actual virtual platform screen; not page's emulated DPR.
  native=self.cdp.send("Emulation.getScreenInfos")["screenInfos"]
  assert len(native)==1 and native[0]["devicePixelRatio"]==DPR and [native[0]["width"],native[0]["height"]]==list(LAND),native
  return native
 def read(self):
  self.last=self.page.evaluate(READ)
  return self.last
 def wait(self,pred,label,timeout=60,physics=False):
  end=time.monotonic()+timeout;last_tick=-1;progress_time=time.monotonic()
  while time.monotonic()<end:
   x=self.read()
   if x["q"] and x["w"] and pred(x):
    self.evidence.append({"label":label,"actual":x})
    print(label,json.dumps({"state":state(x),"counters":x["q"]["input_counters"],"adapter":adapter(x)}),flush=True)
    return x
   if physics and x["q"]:
    t=state(x)["physics_tick"]
    if t>last_tick:last_tick=t;progress_time=time.monotonic()
    elif time.monotonic()-progress_time>90:raise AssertionError((label,"90s actual no-physics-progress",state(x)))
   self.page.wait_for_timeout(200)
  raise AssertionError((label,"actual state timeout",self.last))
 def play_document(self,label):
  play=self.page.locator("#play");play.wait_for(state="visible",timeout=30000);rect=play.bounding_box();assert rect
  view=self.page.evaluate("() => ({inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio})")
  vw,vh,vx,vy=view["visual"];iw,ih=view["inner"];assert view["dpr"]==DPR and abs(vx)<=1 and abs(vy)<=1
  binding=self.device_metrics_bindings[-1]["requested"];assert [iw,ih]==[binding["width"],binding["height"]],("actual document viewport not explicit device request",view,binding)
  l=max(0,vx,rect["x"]);top=max(0,vy,rect["y"]);r=min(iw,vx+vw,rect["x"]+rect["width"]);bottom=min(ih,vy+vh,rect["y"]+rect["height"])
  measured=[max(0,r-l),max(0,bottom-top)]
  rec={"path":"#play","kind":"actionable","document":label,"css_rect":[l,top,*measured],"clipped_css_width":measured[0],"clipped_css_height":measured[1],"device_dpr":view["dpr"],"minimum_css":MIN_TARGET_CSS,"qualifies":min(measured)>=MIN_TARGET_CSS}
  self.target_sizes.append(rec);assert rec["qualifies"],("actual HTML Play target below minimum",rec)
  self.tap((l+measured[0]/2,top+measured[1]/2))
  return self.wait(lambda x:state(x).get("state")=="READY" and state(x)["scene"].endswith("descent_next_gen.tscn"),"actual-document-ready-"+label,300)
 def expectation(self,x,mode,value,active,label):
  p=state(x)["settings_persistence"];t=p["touch_preference"];assert state(x)["actual_userfs_persistent"] is True
  assert t["mode"]==mode and t["explicit_value"]==value and bool(adapter(x).get("direct_screen_events"))==active,(label,t,adapter(x))
  if mode!="absent":assert t["config_mode"]==mode and t["config_explicit_value"]==value and t["config_provenance_matches"] is True and p["browser_journal_saved"] is True,(label,p)
  assert state(x)["settings_values"]["quality"]==2
  expected=1.0 if self.profile=="dedicated-ipad" else .8
  assert abs(state(x)["actual_render_scale_3d"]-expected)<1e-5
  if active:assert_zero_input_fallback(x);self._bridge(x)
  else:assert state(x)["actual_input_mouse_from_touch"] is True and not adapter(x),("ordinary mode unexpectedly altered",state(x))
  if self.profile=="dedicated-ipad":
   def owners_settled(z):
    try:
     self._legacy_owner(z,active);self._responsive_owner(z,active)
     return z["q"]["seq"]>x["q"]["seq"] and state(z)["frame"]>state(x)["frame"]
    except (AssertionError,KeyError,TypeError,ZeroDivisionError):return False
   x=self.wait(owners_settled,"actual-preference-owners-settled-"+label,60)
   assert state(x)["settings_persistence"]["touch_preference"]["mode"]==mode and state(x)["settings_persistence"]["touch_preference"]["explicit_value"]==value
  proof=self._copy_profile(x,active)
  self.evidence.append({"label":label,"actual":x,"actual_touch_copy_proof":proof})
 def _legacy_owner(self,x,active):
  # Passive runtime probe is independent of normal driver geometry. The
  # inherited direct owner and explicit saved-OFF geometry owner are
  # mutually exclusive; neither may switch quality or input mid-document.
  p=x["q"]["legacy_settings_actual"];g=p["geometry"]
  assert p["schema"]==1 and p["dedicated"] is True and p["actual_render_scale"]==1.0 and p["actual_quality"]==2
  assert p["actual_direct_adapter_present"]==active and p["actual_direct_requested"]==active and p["legacy_layout_active"]==(not active)
  assert p["actual_mouse_from_touch"]==(not active) and p["actual_touch_from_mouse"] is False
  assert p["actual_scene_id"]==state(x)["scene_instance_id"] and p["actual_paused"]==state(x)["paused"]
  assert g["qualified"] and g["axis_aligned"] and g["touch_points"]==x["viewport"]["maxTouchPoints"]>0
  self.geometry(x);css=x["canvas"]["css"];back=x["canvas"]["backing"];t=x["q"]["viewport_final_transform"]
  assert max(abs(a-b) for a,b in zip(g["canvas"],css))<=1.5 and list(g["backing"])==list(back)
  assert max(abs(a-b) for a,b in zip(g["root_final_transform"],t))<=1e-5
  scale=min(t[0]*css[2]/back[0],t[3]*css[3]/back[1]);minimum=max(44,math.ceil(46/scale))
  assert abs(g["css_per_logical"]-scale)<=1e-5 and g["minimum_logical"]==minimum
  status=x["w"].get("legacy_tablet_settings_layout")
  if active:assert not status or not status.get("active"),status
  else:
   assert status and status["active"] and status["direct_touch_requested"] is False and status["emulate_mouse_from_touch"] is True
   assert status["touch_points"]==g["touch_points"] and status["geometry"]["qualified"] and status["geometry"]["minimum_logical"]==minimum and status["applied_minimum"]==minimum
   assert abs(status["geometry"]["css_per_logical"]-scale)<=1e-5 and p["legacy_entry_same_original"]
  return p
 def _legacy_tap(self,key,label):
  # Actual explicit saved-OFF native emulation; no direct event owner.
  # Cross-check independently clipped geometry and exact original control
  # identity before a single real CDP tap; verify full trusted press/release
  # and mouse pair. No hidden target or fallback synthetic event.
  x=self.read();assert not adapter(x) and state(x)["actual_input_mouse_from_touch"] is True
  probe=self._legacy_owner(x,False)
  aliases={"settings/return_button":"settings/return","settings/touch_settings_scroll":"settings/settings_scroll"}
  t=self.target(x,key);row=probe["targets"][aliases.get(key,key)]
  assert t["path"]==row["path"] and t["instance_id"]==row["id"] and t["class"]==row["class"]
  assert row["actionable_44_css"] and row["full_logical"],(label,row)
  if key.startswith("settings/experiment/"):assert row["toggled_callbacks"]>0
  else:assert row["pressed_callbacks"]>0
  p=self.target_point(x,key);measured=self.target_sizes[-1]["css_rect"]
  assert max(abs(a-b) for a,b in zip(row["clipped_css"],measured))<=.75,(label,row,measured)
  n=counter(x,"touch_press");r=counter(x,"touch_release");m=counter(x,"mouse_button");k=counter(x,"key")
  self.tap(p)
  z=self.wait(lambda z:counter(z,"touch_press")>=n+1 and counter(z,"touch_release")>=r+1 and counter(z,"mouse_button")>=m+2,label,45)
  assert counter(z,"touch_press")==n+1 and counter(z,"touch_release")==r+1 and counter(z,"mouse_button")==m+2 and counter(z,"key")==k and not adapter(z)
  press=self._engine_since(x,z,("touch_press",));release=self._engine_since(x,z,("touch_release",));mouse=self._engine_since(x,z,("mouse_button",))
  ds=self._dom_since(x,z,"touchstart");de=self._dom_since(x,z,"touchend")
  assert len(press)==len(release)==len(self._ids_dom(ds))==len(self._ids_dom(de))==1 and self._ids_dom(ds)==self._ids_dom(de)==[press[0]["index"]]==[release[0]["index"]]
  assert len(mouse)==2 and [v["pressed"] for v in mouse]==[True,False] and all(v["button"]==1 for v in mouse)
  assert not self._dom_since(x,z,"touchcancel") and not self._engine_since(x,z,("touch_cancel",))
  mapping=self._actual_pointer_mapping(x,ds,press,label)+self._actual_pointer_mapping(x,de,release,label)
  self.legacy_witnesses.append({"label":label,"key":key,"original_target":row,"independent_driver_css":measured,"trusted_dom_start":ds,"trusted_dom_end":de,"engine_press":press,"engine_release":release,"engine_mouse":mouse,"actual_pointer_mapping":mapping,"actual_legacy_owner":probe})
  return z
 def _preference_panel(self,active):
  if active:self.action("SETTINGS")
  else:self._legacy_tap("settings/web_entry","actual-legacy-settings-entry")
  z=self.wait(lambda x:x["w"].get("settings_visible") is True,"actual-preference-settings-open")
  if active:
   self.scroll_to("settings/experimental_button","settings/touch_settings_scroll");self.tap_key("settings/experimental_button","actual-preference-experiments-open")
   self.wait(lambda x:x["w"].get("experimental_page_visible") is True,"actual-preference-experimental-page")
   self.tap_key("settings/category/3","actual-preference-category-touch")
   self.wait(lambda x:state(x).get("settings_category")==3,"actual-preference-category-ready")
  else:
   self._legacy_tap("settings/experimental_button","actual-legacy-experiments-open")
   self.wait(lambda x:x["w"].get("experimental_page_visible") is True,"actual-legacy-experiment-page")
   self._legacy_tap("settings/category/3","actual-legacy-category-touch")
   z=self.wait(lambda x:state(x).get("settings_category")==3 and controls(x)["settings/category/3"]["button_pressed"],"actual-legacy-category-ready")
   p=self._legacy_owner(z,False);assert p["legacy_fixed_footer_same_originals"] and p["actual_experimental_visible"] and p["actual_category"]==3
   self.snap("legacy-off-touch-category")
  return self.read()
 def _save_pref(self,active,mode,value):
  x=self._preference_panel(active);old=state(x)["settings_persistence"]["revision"]
  key="settings/experimental_reset" if mode=="inherit" else "settings/experiment/touch_first_controls"
  if mode=="explicit":assert controls(x)[key]["button_pressed"]!=value
  if active:self.tap_key(key,"actual-save-preference-"+mode+str(value))
  else:self._legacy_tap(key,"actual-legacy-save-preference-"+mode+str(value))
  z=self.wait(lambda x:state(x)["settings_persistence"]["revision"]>old and state(x)["settings_persistence"]["touch_preference"]["mode"]==mode and state(x)["settings_persistence"]["touch_preference"]["explicit_value"]==value and state(x)["settings_persistence"]["touch_preference"]["config_provenance_matches"] is True and state(x)["settings_persistence"]["browser_journal_saved"] is True,"actual-config-and-journal-saved-"+str(value))
  assert bool(adapter(z).get("direct_screen_events"))==active,("changed current session instead of next reload",adapter(z))
  self._legacy_owner(z,active)
  if not active:
   # Explicit ON was saved but this document remains legacy until reload.
   # Actual original Back and fixed Return still work with the same IDs.
   self._legacy_tap("settings/experimental_back","actual-legacy-experiment-back")
   z=self.wait(lambda x:x["w"].get("settings_visible") is True and x["w"].get("experimental_page_visible") is False,"actual-legacy-settings-back")
   assert self._legacy_owner(z,False)["legacy_fixed_footer_same_originals"]
   self._legacy_tap("settings/return_button","actual-legacy-settings-return")
   z=self.wait(lambda x:x["w"].get("settings_visible") is False,"actual-legacy-settings-closed")
   self._legacy_owner(z,False)
  return z
 def preference_restarts(self):
  assert self.profile=="dedicated-ipad",("same-origin profile inheritance requires dedicated shell",self.profile)
  x=self.read()
  if state(x).get("hub_visible"):
   self.career_hero("actual-preference-career")
   x=self.wait(lambda x:not state(x).get("hub_visible") and state(x)["scene"].endswith("descent_next_gen.tscn"),"actual-preference-career-ready")
  start=state(x);self.expectation(x,"absent",None,True,"actual-absent-default-on")
  origin=self.page.evaluate("location.origin");url=self.page.url
  for old_active,mode,value,next_active in ((True,"explicit",False,False),(False,"explicit",True,True),(True,"inherit",None,True)):
   z=self._save_pref(old_active,mode,value)
   assert state(z)["career_save_sha256"]==start["career_save_sha256"]
   self.page.reload(wait_until="domcontentloaded",timeout=60000)
   assert self.page.evaluate("location.origin")==origin and self.page.url==url
   z=self.play_document(mode+str(value))
   self.expectation(z,mode,value,next_active,"actual-same-origin-restart-"+mode+str(value))
   assert state(z)["career_save_sha256"]==start["career_save_sha256"]
   self.snap("persistence-"+mode+"-"+str(value))
  return self.read()
 def layout_control(self):
  assert self.layout_arm in ("default","negative") and self.profile=="dedicated-ipad"
  self.ready();self.tap_key("nav/main_menu_button","actual-control-hub-open")
  self.wait(lambda x:state(x).get("hub_visible") is True,"actual-control-hub-visible")
  self.rotate(PORTRAIT);self.snap("actual-control-portrait")
  self.rotate(LAND);self.snap("actual-control-landscape")
  self.career_hero("actual-control-career-selection")
  self.wait(lambda x:not state(x).get("hub_visible") and state(x)["scene"].endswith("descent_next_gen.tscn"),"actual-control-career-return")
 def _copy_profile(self,x,active):
  # Exact source1eb7 copy feature is independent from layout and never
  # enables a disabled direct-touch session. Verify actual runtime status,
  # actual URL and a real existing label, not a generic string heuristic.
  query=parse_qs(urlsplit(self.page.url).query)
  positive=self.profile=="dedicated-ipad" and self.layout_arm=="both"
  if positive:assert query.get("touch-copy-review")==["1"] and "no-touch-copy-review" not in query
  elif self.profile=="dedicated-ipad" and self.layout_arm=="negative":assert query.get("touch-copy-review")==["1"] and query.get("no-touch-copy-review")==["1"]
  else:assert "touch-copy-review" not in query and "no-touch-copy-review" not in query
  feature=x["w"]["experimental_features"]["touch_copy_review"]
  expected=positive and active
  assert feature["id"]=="touch_copy_review" and feature["default_on"] is False and feature["saved"] is False and feature["runtime_effective"]==expected,(feature,expected)
  button=controls(x).get("nav/main_menu_button")
  assert button and normal(button["text"])==normal("☰ MAIN MENU" if expected else "☰ MAIN MENU [F8]"),(button,expected)
  return {"expected":expected,"actual_feature":feature,"actual_existing_main_menu_label":button["text"],"query":query}
 def ready(self):
  x=self.wait(lambda x:adapter(x).get("direct_screen_events") is True and state(x)["scene"].endswith("descent_next_gen.tscn") and state(x).get("state")=="READY","actual-ready",300)
  assert state(x)["renderer"]=="gl_compatibility" and state(x)["physics_engine"]=="Jolt Physics" and state(x)["physics_hz"]==120
  assert x["viewport"]["maxTouchPoints"]>0
  assert_zero_input_fallback(x)
  self._bridge(x)
  self.geometry(x)
  if self.profile=="dedicated-ipad":
   assert x["profile"] and x["touch_profile"] and x["shell"],x
   assert x["w"]["ipad_full_quality_profile"]["active"] is True and x["w"]["ipad_full_quality_profile"]["automatic_downscale"] is False
   assert state(x)["settings_values"]["quality"]==2 and state(x)["actual_render_scale_3d"]==1.0,("full quality not actually active",state(x))
  else:
   assert not x["profile"] and state(x)["settings_values"]["quality"]==2 and abs(state(x)["actual_render_scale_3d"]-.8)<1e-5
  def owner_ready(z):
   try:self._responsive_owner(z,True);return True
   except (AssertionError,KeyError,TypeError,ZeroDivisionError):return False
  x=self.wait(owner_ready,"actual-responsive-owner-ready",60)
  proof=self._copy_profile(x,True);self.evidence.append({"label":"actual-touch-copy-runtime-ready","actual":x,"actual_touch_copy_proof":proof})
  return x
 def geometry(self,x):
  rect=x["canvas"]["css"];back=x["canvas"]["backing"];ev=x["q"]["viewport_engine"]
  assert len(rect)==4 and min(rect[2:])>0 and min(back)>0 and min(ev[2:])>0
  assert x["q"]["schema"]==2
  assert abs(rect[2]/rect[3]-back[0]/back[1])<=.035,(rect,back)
  q=x["q"];t=q["viewport_final_transform"]
  assert len(t)==6 and all(finite(v) for v in t) and t[0]>0 and t[3]>0 and abs(t[1])<1e-6 and abs(t[2])<1e-6,(t,q["viewport_screen_transform"])
  assert list(q["viewport_window_backing"])==list(back),(q["viewport_window_backing"],back)
  e0=self._backing_point(q,ev[0],ev[1]);e1=self._backing_point(q,ev[0]+ev[2],ev[1]+ev[3])
  assert min(e0)>=-2 and e1[0]<=back[0]+2 and e1[1]<=back[1]+2,(e0,e1,back)
  assert x["viewport"]["dpr"]==DPR and x["viewport"]["maxTouchPoints"]>0
  if self.profile=="dedicated-ipad":
   sh=x["shell"];assert sh and sh["automatic_downscale"] is False and sh["dpr"]==DPR
   assert max(abs(a-b) for a,b in zip(sh["css_rect"],rect))<=1.5 and list(sh["backing"])==list(back)
   assert abs(back[0]-round(rect[2]*DPR))<=1 and abs(back[1]-round(rect[3]*DPR))<=1
  vv=x["viewport"]["visual"];assert vv and len(vv)==4 and min(vv[:2])>0
  assert abs(vv[2])<=1 and abs(vv[3])<=1,("unexpected visual viewport offset; no guessed CDP mapping",vv)
  assert rect[0]>=-.5 and rect[1]>=-.5 and rect[0]+rect[2]<=vv[0]+.5 and rect[1]+rect[3]<=vv[1]+.5,(rect,vv)
  if self.profile=="dedicated-ipad":
   assert sh["inner"]==x["viewport"]["inner"] and sh["visual_viewport"] and max(abs(a-b) for a,b in zip(sh["visual_viewport"],vv[:2]))<=1.5
  return rect
 @staticmethod
 def _backing_point(q,lx,ly):
  a,b,c,d,ox,oy=q["viewport_final_transform"]
  return (a*lx+c*ly+ox,b*lx+d*ly+oy)
 def point(self,x,u,v):
  a,b,w,h=self.geometry(x);assert 0<=u<=1 and 0<=v<=1
  ev=x["q"]["viewport_engine"];back=x["canvas"]["backing"]
  bx,by=self._backing_point(x["q"],ev[0]+u*ev[2],ev[1]+v*ev[3])
  px=a+bx*w/back[0];py=b+by*h/back[1]
  assert 0<=px<=x["viewport"]["inner"][0] and 0<=py<=x["viewport"]["inner"][1]
  return (px,py)
 def _actual_pointer_mapping(self,x,dom_rows,raw_rows,label):
  # Official Web4.8 input JS CSS->canvas backing then Viewport::_make_input_local
  # applies inverse Window::get_final_transform. Match actual raw coords.
  css=x["canvas"]["css"];back=x["canvas"]["backing"];t=x["q"]["viewport_final_transform"]
  errors=[]
  for raw in raw_rows:
   matching=[p for row in dom_rows for p in row["changed"] if p["identifier"]==raw["index"]]
   assert len(matching)==1,(label,raw,matching)
   p=matching[0];bx=(p["x"]-css[0])*back[0]/css[2];by=(p["y"]-css[1])*back[1]/css[3]
   expected=((bx-t[4])/t[0],(by-t[5])/t[3]);error=math.dist(expected,raw["position"])
   assert error<=2.5,(label,"actual pointer transform does not match",expected,raw,error,t,css,back)
   errors.append({"id":raw["index"],"expected_logical":expected,"actual_logical":raw["position"],"error_logical":error})
  return errors
 def target(self,x,key):
  t=controls(x).get(key);assert t and t["visible"] and t["enabled"] and t["fully_visible"],(key,t)
  u,v,w,h=t["rect_uv"];assert w>0 and h>0
  return t
 def career_hero(self,label):
  # Exact TireModeHub._build_hero renames source cards[0] from
  # Destination_01 to CareerHero. Actual source button identity/label and
  # ordinary measured CSS geometry are mandatory, not a path fallback.
  key="hub/CareerHero";x=self.scroll_to(key,"hub/scroll")
  t=self.target(x,key)
  assert t["name"]=="CareerHero" and t["path"].endswith("/CareerHero") and t["class"]=="Button" and normal(t["text"])=="descent",t
  return self.tap_key(key,label)
 def label(self,x,label,scope=None):
  # Generic rows are duplicate aliases of semantic refs; dedup by actual path.
  matches={t["path"]:k for k,t in controls(x).items() if t.get("visible") and t.get("enabled") and t.get("fully_visible") and normal(t.get("text"))==normal(label) and (scope is None or scope in t["path"])}
  assert len(matches)==1,(label,scope,list(matches))
  return next(iter(matches.values()))
 def _measure_target(self,x,key,t,kind):
  # Actual Godot effective clipped rect, projected to measured canvas CSS
  # pixels and intersected with both browser layout and visual viewport.
  # CSS points are intentionally NOT multiplied by DPR for CDP coordinates.
  self.geometry(x);u,v,cw,ch=t["clip_uv"];vw,vh,vx,vy=x["viewport"]["visual"];iw,ih=x["viewport"]["inner"]
  p0=self.point(x,u,v);p1=self.point(x,u+cw,v+ch)
  l=max(p0[0],0,vx);top=max(p0[1],0,vy)
  r=min(p1[0],iw,vx+vw);bottom=min(p1[1],ih,vy+vh)
  measured=[max(0,r-l),max(0,bottom-top)]
  record={"path":t["path"],"key":key,"kind":kind,"engine_size":t["size_engine"],"engine_clip_uv":t["clip_uv"],"actual_final_transform":x["q"]["viewport_final_transform"],"css_rect":[l,top,*measured],"clipped_css_width":measured[0],"clipped_css_height":measured[1],"device_dpr":x["viewport"]["dpr"],"device_backing":x["canvas"]["backing"],"minimum_css":MIN_TARGET_CSS if kind=="actionable" else None,"qualifies":min(measured)>=MIN_TARGET_CSS if kind=="actionable" else min(measured)>0,"readback_seq":x["q"]["seq"]}
  self.target_sizes.append(record)
  assert record["qualifies"],("actual clipped CSS touch target below minimum",record)
  return [l,top,*measured]
 def target_point(self,x,key,fx=.5,fy=.5,kind="actionable"):
  t=self.target(x,key);u,v,w,h=t["rect_uv"]
  # Only explicitly identified Range sliders get the separate gesture path
  # treatment; the usable actual slider surface remains measured.
  assert kind=="actionable" or (kind=="slider_gesture" and t["class"] in ("HSlider","VSlider","Slider"))
  clip=self._measure_target(x,key,t,kind);p=self.point(x,u+w*fx,v+h*fy)
  assert clip[0]<=p[0]<=clip[0]+clip[2] and clip[1]<=p[1]<=clip[1]+clip[3],(key,p,clip)
  return p
 def send(self,kind,points):
  assert kind in ("touchStart","touchMove","touchEnd","touchCancel")
  self.cdp.send("Input.dispatchTouchEvent",{"type":kind,"touchPoints":[{"x":x,"y":y,"id":n,"radiusX":7,"radiusY":7,"force":1} for n,(x,y) in points.items()]})
  self.actions.append({"cdp":kind,"actual_css_points":[{"id":n,"x":x,"y":y} for n,(x,y) in points.items()]})
 def start(self,p,id=1):
  assert id not in self.fingers;self.fingers[id]=p;self.send("touchStart",self.fingers)
 def move(self,p,id=1):
  assert id in self.fingers;self.fingers[id]=p;self.send("touchMove",self.fingers)
 def end(self,id=1):
  assert id in self.fingers;self.fingers.pop(id);self.send("touchEnd",self.fingers)
 def cancel(self):
  self.send("touchCancel",{});self.fingers.clear()
 def tap(self,p):
  assert not self.fingers;self.start(p);self.page.wait_for_timeout(80);self.end()
 def gesture(self,start,end,steps=6):
  assert not self.fingers;self.start(start)
  for i in range(1,steps+1):
   t=i/steps;self.move((start[0]+(end[0]-start[0])*t,start[1]+(end[1]-start[1])*t));self.page.wait_for_timeout(33)
  self.end()
 def _bridge(self,x):
  b=adapter(x).get("web_touch_cancel")
  assert b and b.get("installed") is True,("exact Web DOM cancel bridge not active",b)
  return b
 def _dom_since(self,before,after,kind):
  seq=max((e["seq"] for e in before["dom"]),default=0)
  return [e for e in after["dom"] if e["seq"]>seq and e["type"]==kind and e["trusted"]]
 def _engine_since(self,before,after,kinds):
  seq=max((e["seq"] for e in before["q"]["input_history"]),default=0)
  return [e for e in after["q"]["input_history"] if e["seq"]>seq and e["kind"] in kinds]
 def _ids_dom(self,events):
  return [t["identifier"] for e in events for t in e["changed"]]
 def _normal_witness(self,before,after,label):
  b0=self._bridge(before);b1=self._bridge(after)
  p=self._engine_since(before,after,("touch_press",));r=self._engine_since(before,after,("touch_release",))
  d0=self._ids_dom(self._dom_since(before,after,"touchstart"));d1=self._ids_dom(self._dom_since(before,after,"touchend"))
  assert len(d0)==len(d1)==len(p)==len(r)==1 and d0==d1==[p[0]["index"]]==[r[0]["index"]],(label,d0,d1,p,r)
  assert not self._dom_since(before,after,"touchcancel") and not self._engine_since(before,after,("touch_cancel",))
  for k in ("trusted_dom_cancel_events","trusted_dom_identifiers","actual_matched_release_count","malformed_count","stale_discarded","matched_owned","matched_unowned"):
   assert b0[k]==b1[k],(label,k,b0,b1)
  assert not b1["pending_ids"]
  mapping=self._actual_pointer_mapping(before,self._dom_since(before,after,"touchstart"),p,label)+self._actual_pointer_mapping(before,self._dom_since(before,after,"touchend"),r,label)
  self.cancel_witnesses.append({"label":label,"actual_pointer_mapping":mapping,"kind":"ordinary genuine release","dom_identifier":d0[0],"engine_press":p,"engine_release":r,"bridge_before":b0,"bridge_after":b1})
  return d0[0]
 def _cancel_witness(self,before,pressed,after,label,expected):
  # Compare raw changedTouches IDs, not browser pointer IDs or requested CDP
  # IDs. Godot 4.8 reports these genuine cancels as ordinary raw releases.
  b0=self._bridge(before);b1=self._bridge(after)
  p=self._engine_since(before,pressed,("touch_press",));r=self._engine_since(pressed,after,("touch_release","touch_cancel"))
  dp=self._ids_dom(self._dom_since(before,pressed,"touchstart"));events=self._dom_since(pressed,after,"touchcancel");dc=self._ids_dom(events)
  assert len(dp)==len(p)==len(dc)==len(r)==expected["count"] and len(set(dp))==len(dp),(label,dp,dc,p,r)
  assert sorted(dp)==sorted(dc)==sorted(e["index"] for e in p)==sorted(e["index"] for e in r),(label,dp,dc,p,r)
  assert all(e["pressed"] is False for e in r) and all(e["kind"]=="touch_release" and e["canceled"] is False for e in r),(label,r)
  assert not self._dom_since(pressed,after,"touchend"),label
  assert b1["trusted_dom_cancel_events"]-b0["trusted_dom_cancel_events"]==len(events)>0
  assert b1["trusted_dom_identifiers"]-b0["trusted_dom_identifiers"]==b1["actual_matched_release_count"]-b0["actual_matched_release_count"]==expected["count"]
  assert b1["last_dom_ids"]==self._ids_dom(events[-1:]) and b1["last_matched_id"]==r[-1]["index"] and not b1["pending_ids"]
  for k in ("matched_gui","matched_charge_subset","matched_world","matched_blocked","matched_custom","matched_unowned","malformed_count","stale_discarded"):
   assert b1[k]-b0[k]==expected.get(k,0),(label,k,b0,b1)
  assert b1["matched_owned"]-b0["matched_owned"]==expected["count"]
  mapping=self._actual_pointer_mapping(before,self._dom_since(before,pressed,"touchstart"),p,label)
  self.cancel_witnesses.append({"label":label,"actual_pointer_mapping":mapping,"kind":"explicit genuine DOM cancel","dom_pressed":dp,"dom_cancelled":dc,"dom_events":events,"engine_press":p,"engine_release":r,"bridge_before":b0,"bridge_after":b1,"expected":expected})
  return dp
 def tap_key(self,key,label=None,semantic=True):
  x=self.read();before=adapter(x).get("completed",0);press=counter(x,"touch_press");release=counter(x,"touch_release")
  self.tap(self.target_point(x,key))
  y=self.wait(lambda y:counter(y,"touch_press")>=press+1 and counter(y,"touch_release")>=release+1 and (not semantic or adapter(y).get("completed",0)==before+1),label or "actual-touch-"+key,30)
  self._normal_witness(x,y,label or key)
  return y
 def tap_geographic_transition(self,key,label,pred):
  # Only two known heavyweight scene transitions. The already-existing
  # 300s load budget now covers one trusted tap, receipt and semantic
  # destination together; no second tap or separate extra timeout.
  assert key in ("hub/Destination_12","explore/stage_button"),key
  x=self.read();before=adapter(x).get("completed",0);press=counter(x,"touch_press");release=counter(x,"touch_release")
  deadline=time.monotonic()+300
  self.tap(self.target_point(x,key))
  remaining=deadline-time.monotonic()
  assert remaining>0,("transition budget exhausted during input",label)
  y=self.wait(lambda y:counter(y,"touch_press")>=press+1 and counter(y,"touch_release")>=release+1 and adapter(y).get("completed",0)==before+1 and pred(y),label,remaining)
  assert time.monotonic()<=deadline,("actual transition exceeded shared 300s budget",label)
  receipt=verify_transition_receipt(x,y)
  self._normal_witness(x,y,label)
  self.evidence[-1]["actual_transition_raw_receipt"]=receipt
  self.evidence[-1]["actual_transition_elapsed_seconds"]=300-(deadline-time.monotonic())
  return y
 def action(self,label):
  x=self.wait(lambda x:controls(x).get("touch/actions",{}).get("fully_visible") is True,"touch-actions-visible",30)
  self.tap_key("touch/actions","actual-touch-action-sheet")
  x=self.wait(lambda x:any("TouchActionsSheet" in t["path"] and t.get("visible") and t.get("enabled") and normal(t.get("text"))==normal(label) for t in controls(x).values()),"actual-action-present-"+label,30)
  # Resolve the original source action by exact semantic identity even when
  # its actual scrollable row is clipped. Never tap a clipped row.
  matches={t["path"]:k for k,t in controls(x).items() if "TouchActionsSheet" in t["path"] and t.get("visible") and t.get("enabled") and normal(t.get("text"))==normal(label)}
  assert len(matches)==1,(label,matches)
  path,key=next(iter(matches.items()));target=controls(x)[key]
  if not target["fully_visible"]:
   scrollers={t["path"]:k for k,t in controls(x).items() if "TouchActionsSheet" in t["path"] and t.get("name")=="TouchActionsScroll" and t.get("class")=="ScrollContainer" and t.get("visible") and t.get("enabled")}
   assert len(scrollers)==1,("missing actual Action sheet scroll container",label,scrollers)
   scroll_path,scroll_key=next(iter(scrollers.items()));before=adapter(x);scene=state(x)["scene_instance_id"]
   old_rect=target["clip_uv"];old_scroll=controls(x)[scroll_key]["scroll"]
   y=self.scroll_to(key,scroll_key) # genuine original UI swipe(s), no direct scroll setter
   assert state(y)["scene_instance_id"]==scene and adapter(y)["completed"]==before["completed"] and adapter(y)["scroll_drag_events"]>before["scroll_drag_events"],("action scroll must not activate any button",label,before,adapter(y))
   assert controls(y)[scroll_key]["path"]==scroll_path and controls(y)[scroll_key]["scroll"]!=old_scroll
   z=self.target(y,key);assert z["path"]==path and normal(z["text"])==normal(label)
   self.action_sheet_scroll_witnesses.append({"label":label,"actual_action_path":path,"actual_scroll_path":scroll_path,"clipped_before_uv":old_rect,"actual_scroll_before":old_scroll,"actual_scroll_after":controls(y)[scroll_key]["scroll"],"actual_visible_after_uv":z["clip_uv"],"same_scene_no_action":True,"actual_scroll_drag_events_delta":adapter(y)["scroll_drag_events"]-before["scroll_drag_events"]})
   x=y
  key=self.label(x,label,"TouchActionsSheet")
  assert controls(x)[key]["path"]==path,(label,path,controls(x)[key]["path"])
  return self.tap_key(key,"actual-action-"+label)
 def snap(self,label):
  # Capture the actual current page compositor surface once via its same CDP
  # session. PNG stays lossless; no stale alternate viewport or retry.
  before=self.read();self.geometry(before);start=time.monotonic()
  record={"label":label,"actual_capture_method":SCREENCAST_METHOD if self.geographic_screencast else METHOD,"status":"RED_PENDING","original_timeout_seconds":120,"before_seq":before["q"]["seq"],"before_frame":state(before)["frame"]}
  self.screenshot_attempts.append(record);path=self.out/(label+".png")
  assert not path.exists()
  try:
   with screenshot_deadline(120.):
    x=self.wait(lambda y:y["q"]["seq"]>before["q"]["seq"] and state(y)["frame"]>state(before)["frame"] and y["w"]["frame"]>before["w"]["frame"],"actual-fresh-render-for-screenshot-"+label,60)
    self.geometry(x);assert x["viewport"]["dpr"]==DPR
    if self.geographic_screencast:
     # Preselected exact transport only for actual geographic route, never
     # after a failed screenshot. The tiny pinned Chromium probe verified
     # lossless native DPR2 RGB stripes in this startup platform profile.
     assert x["viewport"]["inner"]==list(LAND) and x["canvas"]["backing"]==[n*DPR for n in LAND]
     native=self.actual_native_display()
     record["actual_native_screen"]=native
     raw,capture=capture_screencast_surface(self.page,self.cdp,x["viewport"]["inner"],x["viewport"]["visual"],x["viewport"]["dpr"],self.screencast_session,raw_sink=path.write_bytes)
     self.screencast_session=capture["actual_screencast_session_id"]
     capture["actual_native_screen"]=native
    else:raw,capture=capture_page_surface(self.page,self.cdp,x["viewport"]["inner"],x["viewport"]["visual"],x["viewport"]["dpr"])
    # Bracket actual surface with same target + scene and observed actual
    # render state; no fabricated exact physics-tick association.
    after=self.read();self.geometry(after);verify_same_target(self.page,self.cdp,capture)
    assert same(state(x),state(after),("scene_instance_id","world_instance_id")) and after["viewport"]["inner"]==x["viewport"]["inner"] and after["canvas"]["backing"]==x["canvas"]["backing"]
    assert after["q"]["seq"]>=x["q"]["seq"] and state(after)["frame"]>=state(x)["frame"]
    if self.geographic_screencast:
     assert path.read_bytes()==raw
     assert self.actual_native_display()==native
     assert same(state(x),state(after),("actual_geographic_stage","career_mode","body_instance_id","state","explore_visible","launch_serial","camera_manual_view","body_frozen","renderer","physics_engine","physics_hz","actual_render_scale_3d","settings_values")),("geographic capture state changed",label,state(x),state(after))
     assert state(x)["actual_render_scale_3d"]==1.0 and state(x)["settings_values"]["quality"]==2 and state(x)["renderer"]=="gl_compatibility" and state(x)["physics_engine"]=="Jolt Physics" and state(x)["physics_hz"]==120
     if label.endswith("-map-ready"):assert state(x)["state"]=="READY" and state(x)["explore_visible"] and state(x)["body_frozen"]
     elif label.endswith("-launch-panel"):assert state(x)["state"]=="READY" and not state(x)["explore_visible"] and state(x)["body_frozen"]
     elif label.endswith("-actual-run"):assert state(x)["state"]=="RUNNING" and not state(x)["body_frozen"] and state(x)["launch_serial"]==1
     else:raise AssertionError(("unexpected geographic capture label",label))
    else:path.write_bytes(raw)
    size=capture["actual_pixel_size"];digest=hash_file(path)
    record.update(capture);record.update(status="GREEN",fresh_seq=x["q"]["seq"],fresh_frame=state(x)["frame"],after_seq=after["q"]["seq"],after_frame=state(after)["frame"],actual_capture_elapsed_seconds=time.monotonic()-start,image_sha256=digest)
    self.screens.append({"path":path.name,"sha256":digest,"pixel_size":size,"actual_readback":x,"actual_readback_after":after,"actual_surface_capture":dict(record)})
  except BaseException as exc:
   record.update(status="RED",error=repr(exc),actual_capture_elapsed_seconds=time.monotonic()-start);raise
 def _responsive_owner(self,x,active=True):
  # Exact compound source: both positive independent policies only own a
  # dedicated actual direct-touch session. Default/negative/explicit OFF
  # must have no owner and must retain the original KEEP logical contract.
  q=x["q"];t=q["viewport_final_transform"];logical=q["viewport_engine"];css=x["canvas"]["css"];back=x["canvas"]["backing"]
  requested=self.profile=="dedicated-ipad" and active and self.layout_arm=="both"
  owner=x["w"].get("ipad_portrait_review")
  if requested:
   assert owner and owner["active"] and owner["portrait_enabled"] and owner["landscape_enabled"] and owner["fault"]=="" and owner["reason"]=="",owner
   sample=owner["actual_canvas_sample"];assert sample["valid"] and sample["backing"]==back and sample["dpr"]==DPR and sample["portrait"]==(css[3]>css[2])
   assert max(abs(a-b) for a,b in zip(sample["css_rect"],css))<=1.5
   expected="portrait_expand" if css[3]>css[2] else ("landscape_expand" if back[1]>round(back[0]*9/16)+1 else "legacy")
   assert owner["layout"]==expected and owner["portrait"]==(expected=="portrait_expand")
   assert owner["content_scale_size"]==([960,1280] if expected=="portrait_expand" else [1600,900])
   assert owner["actual_root_size"]==back and owner["actual_quality_scale"]==1.0 and owner["actual_renderer"]=="gl_compatibility"
   assert owner["logical_viewport"]==[logical[:2],logical[2:]]
   assert max(abs(a-b) for a,b in zip([n for v in owner["final_transform"] for n in v],t))<=1e-5
   if expected!="legacy":
    assert abs(t[4])<=2 and abs(t[5])<=2 and abs(logical[2]*t[0]-back[0])<=2 and abs(logical[3]*t[3]-back[1])<=2,(owner,logical,t,back)
  else:
   assert not owner or not owner.get("active"),owner
   assert logical[2:]==[1600,900],(self.layout_arm,active,logical)
   expected="legacy"
  return {"requested":requested,"expected_layout":expected,"actual_owner":owner,"actual_logical_rect":logical,"actual_final_transform":t,"actual_backing":back}
 def _rotation_sample(self,x,prior,size):
  w,h=size;expected_orientation="landscape-primary" if w>h else "portrait-primary"
  q=x["q"];vp=x["viewport"];cam=x["canvas"];m=adapter(x).get("target_metrics",{});sh=x.get("shell")
  record={"seq":q["seq"],"frame":state(x)["frame"],"web_frame":x["w"].get("frame"),"inner":vp["inner"],"orientation":vp["orientation"],"css":cam["css"] if cam else None,"backing":cam["backing"] if cam else None,"root_backing":q.get("viewport_window_backing"),"logical_rect":q.get("viewport_engine"),"actual_target_metrics":m,"actual_minimum_target":adapter(x).get("minimum_target"),"shell_backing":sh["backing"] if sh else None}
  try:
   # A CSS/CDP orientation event is not a settled drawable. Require the
   # actual shell backing, actual Godot window and final stretch transform,
   # fresh root/independent WebStatus frames and current source CSS ratio.
   assert vp["inner"]==[w,h] and vp["orientation"]==expected_orientation,"CSS orientation not yet updated"
   assert self.profile!="dedicated-ipad" or (sh and sh["landscape"]==(w>h)),"actual shell orientation pending"
   assert q["seq"]>prior["q"]["seq"] and state(x)["frame"]>state(prior)["frame"] and x["w"]["frame"]>prior["w"]["frame"],"fresh actual root/WebStatus frame pending"
   self.geometry(x)
   logical=q["viewport_engine"];css=cam["css"];back=cam["backing"];t=q["viewport_final_transform"]
   # Exact current TouchFirstProfile source min(CSS/logical) is checked,
   # then independently compare the actual root final letterbox transform
   # mapped backing->CSS (not DPR alone). Permit only two physical pixel
   # rounding units across root extent; actual control CSS44 remains exact.
   scale=min(css[2]/logical[2],css[3]/logical[3]);minimum=max(44,math.ceil(MIN_TARGET_CSS/max(.01,scale)))
   sx=math.hypot(t[0]*css[2]/back[0],t[1]*css[3]/back[1]);sy=math.hypot(t[2]*css[2]/back[0],t[3]*css[3]/back[1])
   mapped=min(sx,sy);rounding=2*max(css[2]/back[0]/logical[2],css[3]/back[1]/logical[3])
   record.update(expected_point_per_logical=scale,expected_minimum_logical=minimum,actual_mapped_css_per_logical=[sx,sy],actual_letterbox_transform=t,physical_pixel_rounding_tolerance=rounding)
   assert abs(mapped-scale)<=rounding,"actual letterbox CSS mapping not yet consistent with source ratio"
   assert m.get("source")=="canvas-css-rect" and abs(m["point_per_logical"]-scale)<=1e-5 and m["minimum_logical"]==minimum and adapter(x)["minimum_target"]==minimum,"actual touch target scale/minimum pending"
   record["actual_responsive_owner"]=self._responsive_owner(x,True)
   record["consistent"]=True
  except (AssertionError,KeyError,TypeError,ZeroDivisionError) as exc:
   record["consistent"]=False;record["reason"]=str(exc)[:300]
  return record
 def rotate(self,size):
  w,h=size;before=self.read();self.geometry(before)
  self.page.set_viewport_size({"width":w,"height":h})
  self.device_metrics_bindings.append({"phase":"actual-rotation",**bind_device_metrics(self.page,self.cdp,size,DPR)})
  expected_orientation="landscape-primary" if w>h else "portrait-primary";samples=[]
  witness={"requested_css_size":[w,h],"orientation":expected_orientation,"before_seq":before["q"]["seq"],"before_frame":state(before)["frame"],"samples":samples,"accepted":False}
  self.rotation_witnesses.append(witness)
  def settled(x,prior):
   record=self._rotation_sample(x,prior,size)
   if len(samples)<64:samples.append(record)
   elif record["consistent"]:samples.append(record)
   return record["consistent"]
  # Require two distinct current actual readback/render frames after the
  # CSS/backing/engine/source minimum have all agreed. Original final
  # geometry and all later owner/cancel/touch thresholds remain mandatory.
  first=self.wait(lambda x:settled(x,before),"actual-rotation-first-settled-"+str(w)+"x"+str(h),60)
  x=self.wait(lambda x:settled(x,first),"actual-rotation-"+str(w)+"x"+str(h),60)
  self.geometry(x)
  old=before["w"].get("ipad_portrait_review");new=x["w"].get("ipad_portrait_review")
  if old and new and old.get("layout")!=new.get("layout"):
   assert new["transitions"]==old["transitions"]+1 and new["live_cancellations"]==old["live_cancellations"]+1 and new["initial_transitions"]==old["initial_transitions"],(old,new)
  witness.update(accepted=True,first_settled_seq=first["q"]["seq"],final_settled_seq=x["q"]["seq"],final_frame=state(x)["frame"],actual_owner_before=old,actual_owner_after=new);return x
 def scroll_to(self,key,scroll_key):
  for i in range(8):
   x=self.read();t=controls(x).get(key)
   if t and t["fully_visible"] and t["enabled"]:return x
   assert t and t["visible"],(key,t)
   scroll=self.target(x,scroll_key);old=scroll.get("scroll")
   u,v,w,h=scroll["rect_uv"];target_y=t["rect_uv"][1]
   p=self.point(x,u+w*.50,v+h*(.78 if target_y>v else .22));z=self.point(x,u+w*.50,v+h*(.22 if target_y>v else .78))
   before=state(x)["scene_instance_id"];self.gesture(p,z)
   y=self.wait(lambda y:controls(y).get(scroll_key,{}).get("scroll")!=old or controls(y).get(key,{}).get("fully_visible"),"actual-touch-scroll-"+key+"-"+str(i),30)
   assert state(y)["scene_instance_id"]==before
  raise AssertionError(("actual target remains clipped",key))
 def slider_roundtrip(self,key):
  x=self.wait(lambda x:controls(x).get(key,{}).get("fully_visible") is True,"actual-slider-visible-"+key)
  t=self.target(x,key);lo,hi,old,step=(t[k] for k in ("min","max","value","step"));assert hi>lo and step>0
  frac=(old-lo)/(hi-lo);new=.74 if frac<.55 else .28
  self.gesture(self.target_point(x,key,min(.98,max(.02,frac)),kind="slider_gesture"),self.target_point(x,key,new,kind="slider_gesture"))
  y=self.wait(lambda y:abs(controls(y)[key]["value"]-old)>=step,"actual-touch-slider-changed-"+key,30)
  self.gesture(self.target_point(y,key,new,kind="slider_gesture"),self.target_point(y,key,min(.9999,max(.0001,frac)),kind="slider_gesture"))
  z=self.wait(lambda z:abs(controls(z)[key]["value"]-old)<=1e-5,"actual-touch-slider-restored-"+key,30)
  return z
 def _no_cancel_effect(self,before,after,label):
  assert adapter(after)["completed"]==adapter(before)["completed"],label
  assert same(state(before),state(after),("scene_instance_id","world_instance_id","state","phase","run_id","shots","shot","attempt","attempts","launches","released","layout","budget_used","stage_score","score","career_unique_hits","career_save_sha256")),(label,state(before),state(after))
  assert adapter(after)["active_finger"]==-1 and adapter(after).get("world_finger",-1)==-1 and adapter(after).get("secondary_finger",-1)==-1 and not adapter(after).get("blocked_fingers"),(label,adapter(after))
 def _cancel_gui(self,key,label,charge=False,secondary=False):
  x=self.read();self.target(x,key);old=adapter(x);b0=self._bridge(x);press=counter(x,"touch_press")
  p=self.target_point(x,key);self.start(p,1)
  y=self.wait(lambda y:adapter(y).get("active_finger",-1)>=0 and counter(y,"touch_press")>=press+1 and (not charge or state(y).get("timing_charging") is True),label+"-actual-owner-start")
  if secondary:
   owner=adapter(y)["active_finger"];seq=counter(y,"touch_press")
   self.start(self.target_point(y,"scene/aim_slider",kind="slider_gesture"),2)
   y=self.wait(lambda z:counter(z,"touch_press")>=seq+1 and adapter(z).get("blocked_fingers",0)==1,label+"-actual-secondary-blocked")
   assert adapter(y)["active_finger"]==owner and adapter(y)["completed"]==old["completed"]
  self.cancel()
  n=2 if secondary else 1
  z=self.wait(lambda z:self._bridge(z)["actual_matched_release_count"]>=b0["actual_matched_release_count"]+n and adapter(z)["active_finger"]==-1 and adapter(z)["cancelled"]>=old["cancelled"]+1,label+"-actual-dom-cancel")
  ids=self._cancel_witness(x,y,z,label,{"count":n,"matched_gui":1,"matched_charge_subset":int(charge),"matched_blocked":int(secondary)})
  self._no_cancel_effect(x,z,label)
  if charge:assert state(z).get("timing_charging") is False
  return ids
 def cancel_owner(self):
  key="scene/launch_button"
  first=self._cancel_gui(key,"owned-launch-gui")
  second=self._cancel_gui(key,"two-finger-owned-launch",secondary=True)
  # Requested CDP id reused; actual DOM IDs are only claimed if witnessed.
  self.cancel_witnesses.append({"label":"actual identifier reuse observation","requested_cdp_id_reused":1,"first_actual_dom_ids":first,"next_actual_dom_ids":second,"actual_dom_identifier_reused":first[0] in second})
  x=self.read();self.start(self.target_point(x,key),1)
  y=self.wait(lambda y:adapter(y).get("active_finger",-1)>=0,"actual-owner-before-rotation")
  self.rotate(PORTRAIT)
  z=self.wait(lambda z:adapter(z).get("active_finger")==-1 and adapter(z)["cancelled"]>=adapter(x)["cancelled"]+1,"actual-rotation-cancels-owner")
  # Rotation can generate a real DOM cancel already, or root viewport
  # lifecycle can clear the owner before the browser delivers its release.
  # Preserve exact observed transport without inventing a matched owner.
  rotated_cancel_ids=self._ids_dom(self._dom_since(y,z,"touchcancel"))
  press_ids=self._ids_dom(self._dom_since(x,y,"touchstart"))
  if press_ids and all(i in rotated_cancel_ids for i in press_ids):self.fingers.clear()
  else:self.cancel()
  z=self.wait(lambda z:adapter(z).get("active_finger")==-1 and not self._bridge(z)["pending_ids"],"actual-post-rotation-no-stuck-owner")
  self._no_cancel_effect(x,z,"rotation")
  self.cancel_witnesses.append({"label":"rotation-lifecycle","kind":"real orientation boundary; no fabricated transport match","dom_cancel_events":self._dom_since(y,z,"touchcancel"),"engine_releases":self._engine_since(y,z,("touch_release","touch_cancel")),"bridge_before":self._bridge(x),"bridge_after":self._bridge(z),"actual_visibility_before":x["viewport"]["visibility"],"actual_visibility_after":z["viewport"]["visibility"]})
  self.snap("08-portrait-cancelled-owner")
  self.rotate(LAND)
  # The same requested CDP id in a fresh normal genuine release must not
  # inherit any stale cancellation. A nonlaunch settings action is safe;
  # actual subsequent natural launch is still separately checked.
  self.action("SETTINGS")
  v=self.wait(lambda v:v["w"].get("settings_visible") is True,"actual-post-cancel-settings")
  assert normal(self.target(v,"settings/return_button")["text"])==normal("RETURN TO GAME")
  self.tap_key("settings/return_button","actual-post-cancel-normal-release")
  self.wait(lambda v:v["w"].get("settings_visible") is False,"actual-post-cancel-settings-return")
 def settings_categories(self):
  self.action("SETTINGS")
  z=self.wait(lambda x:x["w"].get("settings_visible") is True,"actual-touch-settings-responsive")
  self.rotate(PORTRAIT)
  z=self.wait(lambda x:controls(x).get("settings/value/master",{}).get("fully_visible"),"actual-portrait-settings-slider")
  portrait=z;portrait_bar=measured_scrollbar(z)
  self.evidence.append({"label":"actual-portrait-settings-scroll-capacity","actual":z,"actual_scrollbar":portrait_bar})
  # Expanded portrait can genuinely fit the Settings body. Do not send a
  # slider-origin scroll gesture on a non-scrollable panel. Preserve the
  # actual portrait image, then use exactly one shorter legal viewport.
  if portrait_bar["capacity"]<=.1:
   self.snap("07a-settings-portrait-full-fit")
   self.rotate(SHORT_SETTINGS)
   def overflow_ready(x):
    try:return bool(controls(x).get("settings/value/master",{}).get("fully_visible") and measured_scrollbar(x)["capacity"]>.1)
    except (AssertionError,KeyError,TypeError):return False
   z=self.wait(overflow_ready,"actual-settings-short-overflow",60)
   assert z["viewport"]["inner"]==list(SHORT_SETTINGS) and state(z)["actual_render_scale_3d"]==1.0 and state(z)["settings_values"]==state(portrait)["settings_values"] and state(z)["settings_file_sha256"]==state(portrait)["settings_file_sha256"] and state(z)["career_save_sha256"]==state(portrait)["career_save_sha256"]
   self.evidence[-1]["actual_scrollbar"]=measured_scrollbar(z)
  scroll_geometry=measured_scrollbar(z);assert scroll_geometry["capacity"]>.1 and scroll_geometry["capacity"]-scroll_geometry["value"]>.1
  before_readback=z;before=state(z);old=adapter(z)["scroll_drag_events"];scroll=self.target(z,"settings/touch_settings_scroll")
  u,v,w,h=scroll["rect_uv"];top=self.point(z,u+w*.5,v+h*.08)
  candidates=[]
  for key in ("master","impact","rolling","ambience"):
   key="settings/value/"+key;control=controls(z).get(key,{})
   if control.get("fully_visible") and control.get("enabled"):
    p=self.target_point(z,key,kind="slider_gesture")
    if p[1]-top[1]>=44:candidates.append((key,p))
  assert candidates,("no measured legal slider-origin upward scroll",scroll)
  key,p=candidates[-1]
  # Actual vertical slider-origin gesture upwards in a scrollable panel.
  # No value/save mutation: actual adapter must arbitrate to scroll.
  end=(p[0],p[1]-min(100.,p[1]-top[1]));assert top[1]<=end[1] and p[1]-end[1]>=44
  self.gesture(p,end)
  z=self.wait(lambda x:adapter(x)["scroll_drag_events"]>old and controls(x)["settings/touch_settings_scroll"]["scroll"]!=scroll["scroll"],"actual-slider-vertical-scroll-arbitration",45)
  assert state(z)["settings_values"]==before["settings_values"] and state(z)["settings_file_sha256"]==before["settings_file_sha256"] and state(z)["career_save_sha256"]==before["career_save_sha256"]
  proof=verify_scroll_arbitration(before_readback,z);self.evidence[-1].update(actual_settings_scroll_before=before_readback,actual_settings_scroll_arbitration=proof)
  self.snap("07a-settings-portrait-scroll" if z["viewport"]["inner"]==list(PORTRAIT) else "07a-settings-short-scroll")
  self.rotate(LAND)
  self.scroll_to("settings/experimental_button","settings/touch_settings_scroll")
  self.tap_key("settings/experimental_button","actual-open-experiments")
  z=self.wait(lambda x:x["w"].get("experimental_page_visible") is True,"actual-experiments")
  for i,name in enumerate(("WORLD","LIGHTING","FX / HUD","TOUCH")):
   k="settings/category/"+str(i);self.tap_key(k,"actual-experiment-category-"+name)
   z=self.wait(lambda x:state(x).get("settings_category")==i and controls(x)[k]["button_pressed"],"actual-category-selected-"+name)
   self.snap("07b-experiments-"+str(i))
  assert controls(z)["settings/experiment/touch_first_controls"]["fully_visible"]
  self.tap_key("settings/experimental_back","actual-experiment-back")
  self.tap_key("settings/return_button","actual-settings-close")
  return self.wait(lambda x:x["w"].get("settings_visible") is False,"actual-settings-responsive-return")
 def map_gestures(self):
  z=self.wait(lambda x:state(x).get("map",{}).get("zoom",0)>=1 and controls(x).get("explore/map",{}).get("fully_visible"),"actual-explore-map-geometry",60)
  before=state(z);m=before["map"];t=self.target(z,"explore/map");u,v,w,h=t["map_image_clip_uv"];assert w>0 and h>0
  p0=self.point(z,u+w*.4,v+h*.5);p1=self.point(z,u+w*.6,v+h*.5)
  assert math.dist(p0,p1)>=44
  self.start(p0,1);y=self.wait(lambda y:state(y)["map"]["touch_primary"]>=0,"actual-map-primary")
  self.start(p1,2);y=self.wait(lambda y:state(y)["map"]["touch_secondary"]>=0 and adapter(y)["map_secondary_claims"]==adapter(z)["map_secondary_claims"]+1,"actual-map-secondary")
  self.move(self.point(z,u+w*.28,v+h*.5),1);self.move(self.point(z,u+w*.72,v+h*.5),2)
  y=self.wait(lambda y:state(y)["map"]["zoom"]>m["zoom"]*1.25 and state(y)["map"]["actual_gesture_rebuilds"]>m["actual_gesture_rebuilds"],"actual-map-pinch-zoom",60)
  assert state(y)["map"]["selected"]==m["selected"] and state(y)["map"]["launch_point"]==m["launch_point"]
  self.cancel();base=self._bridge(z)
  zz=self.wait(lambda x:self._bridge(x)["actual_matched_release_count"]>=base["actual_matched_release_count"]+2 and state(x)["map"]["touch_primary"]==-1 and state(x)["map"]["touch_secondary"]==-1,"actual-map-pair-dom-cancel")
  self._cancel_witness(z,y,zz,"actual-map-pair-cancel",{"count":2,"matched_custom":1,"matched_blocked":1})
  self._no_cancel_effect(z,zz,"map-pair-cancel")
  assert state(zz)["map"]["selected"]==m["selected"] and state(zz)["map"]["launch_point"]==m["launch_point"] and adapter(zz)["map_pair_cancellations"]==adapter(z)["map_pair_cancellations"]+1
  t=self.target(zz,"explore/map");u,v,w,h=t["map_image_clip_uv"]
  q0=self.point(zz,u+w*.5,v+h*.5);q1=self.point(zz,u+w*.65,v+h*.6)
  old=state(zz)["map"];self.gesture(q0,q1)
  end=self.wait(lambda x:state(x)["map"]["touch_primary"]==-1 and math.dist(state(x)["map"]["center"],old["center"])>.01,"actual-map-pan",60)
  assert state(end)["map"]["selected"]==m["selected"] and state(end)["map"]["launch_point"]==m["launch_point"] and state(end)["career_save_sha256"]==before["career_save_sha256"]
  assert state(end)["map"]["zoom"]==old["zoom"]
  self.snap("matrix-12-map-pinch-pan")
 def core(self):
  x=self.ready();initial=state(x);self.snap("01-ready-landscape")
  self.tap_key("nav/main_menu_button","actual-open-mode-hub")
  self.wait(lambda x:state(x).get("hub_visible") is True,"actual-hub-visible")
  h=self.read();assert normal(self.target(h,"hub/back")["text"])==normal("RETURN TO GAME" if self.profile=="dedicated-ipad" and self.layout_arm=="both" else "RETURN TO GAME [ESC]")
  self.snap("02-hub-landscape")
  self.rotate(PORTRAIT);self.snap("03-hub-portrait");self.rotate(LAND)
  if self.profile=="dedicated-ipad" and self.layout_arm=="both":self.rotate((1280,720));self.snap("03a-hub-exact-16x9-restored");self.rotate(LAND)
  self.career_hero("actual-career-selection")
  self.wait(lambda x:not state(x).get("hub_visible") and state(x)["scene"].endswith("descent_next_gen.tscn"),"actual-career-return")
  self.action("GARAGE / ATLAS")
  g=self.wait(lambda x:state(x).get("garage_visible") and "garage/stage_picker" in controls(x),"actual-garage")
  assert state(g)["career_selected_tire"]=="child_bike"
  self.snap("04-garage-landscape")
  self.scroll_to("garage/tire/child_bike","garage/catalog_scroll")
  self.tap_key("garage/tire/child_bike","actual-garage-child-tire")
  z=self.wait(lambda x:state(x).get("garage_inspected")==0 and state(x)["career_selected_tire"]=="child_bike","actual-tire-inspection")
  if controls(z).get("garage/detail_view_button",{}).get("fully_visible"):
   self.tap_key("garage/detail_view_button","actual-garage-detail")
   self.wait(lambda x:x["w"].get("garage_detail",{}).get("active") is True,"actual-detail-view")
   self.snap("05-garage-detail")
   self.tap_key("garage/true_scale_button","actual-garage-true-scale")
   self.wait(lambda x:x["w"].get("garage_detail",{}).get("active") is False,"actual-true-scale")
  z=self.read();picker=self.target(z,"garage/stage_picker");items=picker["items"];assert items and items[0]["index"]==0 and not items[0]["disabled"],items
  first=items[0]["text"];self.tap_key("garage/stage_picker","actual-stage-choice-open")
  z=self.wait(lambda x:adapter(x).get("choice_sheet_open") is True,"actual-choice-sheet")
  self.snap("06-stage-choice-sheet")
  self.tap_key(self.label(z,first,"TouchChoiceSheet"),"actual-select-first-stage")
  z=self.wait(lambda x:not adapter(x).get("choice_sheet_open") and controls(x)["garage/stage_picker"]["selected"]==0,"actual-stage-selected")
  old=state(z)["world_instance_id"];load=self.target(z,"garage/short_load_button");assert normal(load["text"])==normal("LOAD MOUNTAIN  →")
  self.tap_key("garage/short_load_button","actual-load-mountain")
  z=self.wait(lambda x:state(x).get("state")=="READY" and not state(x).get("garage_visible") and state(x).get("world_instance_id")!=old,"actual-stage-loaded",300)
  assert state(z)["career_selected_tire"]=="child_bike" and state(z)["stage_score"]==0 and state(z)["shots"]==5
  self.settings_categories()
  self.cancel_owner()
  self.slider_roundtrip("scene/aim_slider");self.slider_roundtrip("scene/power_slider")
  self.snap("09-launch-ready")
  z=self.read();before=state(z);self.tap_key("scene/launch_button","actual-one-touch-launch")
  z=self.wait(lambda x:state(x).get("state")=="RUNNING" and state(x).get("run_id")==before["run_id"]+1 and state(x).get("shots")==before["shots"]-1 and dist3(state(x).get("body_position"),before.get("body_position"))>4,"actual-natural-motion",300,physics=True)
  run=state(z)["run_id"];world=state(z)["world_instance_id"];self.snap("10-touch-actual-rolling")
  x=self.wait(lambda x:state(x).get("run_id")==run and state(x).get("stage_score",0)>0 and state(x).get("career_unique_hits",0)>0 and x["w"].get("audio_events",0)>0,"actual-natural-scored-hit",900,physics=True)
  self.snap("11-touch-actual-impact")
  oldcam=camera(x);self.action("CHANGE CAMERA")
  x=self.wait(lambda x:camera(x)!=oldcam and state(x).get("run_id")==run and state(x).get("world_instance_id")==world,"actual-touch-camera")
  self.snap("12-touch-camera")
  self.action("RETRY CURRENT RUN")
  x=self.wait(lambda x:state(x).get("state")=="READY" and state(x).get("stage_score")==0 and state(x).get("career_unique_hits")==0 and state(x).get("shots")==5 and state(x).get("world_instance_id")!=world,"actual-touch-retry",300)
  self.snap("13-touch-retry")
  self.tap_key("nav/main_menu_button","actual-touch-back-hub")
  x=self.wait(lambda x:state(x).get("hub_visible") is True,"actual-return-hub")
  self.tap_key("hub/back","actual-return-game")
  x=self.wait(lambda x:not state(x).get("hub_visible") and state(x).get("state")=="READY","actual-return-ready")
  assert_zero_input_fallback(x)
  assert adapter(x)["active_finger"]==-1
  return x
 def placement(self,mode):
  x=self.wait(lambda x:bool(x["q"].get("world_probes")),"actual-valid-world-placement-probe-"+mode,60)
  pt=x["q"]["world_probes"][0]["uv"];p=self.point(x,*pt);before=state(x).get("layout");assert isinstance(before,int)
  # Explicit browser cancellation while the real world owner is active,
  # then independently retain the ordinary drag-no-placement and normal
  # one-tap placement proof.
  old=adapter(x);b0=self._bridge(x);self.start(p)
  y=self.wait(lambda y:adapter(y).get("world_finger",-1)>=0 and counter(y,"touch_press")>=counter(x,"touch_press")+1,"actual-world-owner-"+mode)
  self.cancel()
  z=self.wait(lambda z:self._bridge(z)["actual_matched_release_count"]>=b0["actual_matched_release_count"]+1 and adapter(z).get("world_finger",-1)==-1,"actual-world-dom-cancel-"+mode)
  self._cancel_witness(x,y,z,"owned-world-"+mode,{"count":1,"matched_world":1})
  self._no_cancel_effect(x,z,"world-"+mode)
  v=self.wait(lambda v:bool(v["q"].get("world_probes")),"fresh-real-world-probe-"+mode,60)
  pt=v["q"]["world_probes"][0]["uv"];p=self.point(v,*pt)
  self.gesture(p,(p[0]+22,p[1]+22))
  x=self.wait(lambda x:state(x).get("touch_site_index",-1)==-1 and state(x).get("layout")==before,"actual-world-drag-cancel-"+mode)
  self.tap(self.point(x,*pt));x=self.wait(lambda x:state(x).get("layout")==before+1,"actual-once-world-placement-"+mode)
  self.snap("matrix-"+mode+"-placement")
 def atlas_modal_ui(self):
  # UI-only exact real Irish Free Exploration. No heavy Swiss/Everest
  # load, no physics launch, no screencast/stop dependency or state write.
  x=self.ready();ready=state(x);old_settings=self.target(x,"settings/web_entry");settings_id=old_settings["instance_id"];initial_save=ready["career_save_sha256"]
  self.tap_key("nav/main_menu_button","atlas-ui-open-hub")
  self.wait(lambda z:state(z).get("hub_visible"),"atlas-ui-hub-open")
  self.scroll_to("hub/Destination_12","hub/scroll")
  x=self.tap_geographic_transition("hub/Destination_12","atlas-ui-irish-explore-loaded",lambda z:state(z)["scene"].endswith("descent_explore.tscn") and not state(z).get("hub_visible"))
  if not state(x).get("explore_visible"):self.action("FREE EXPLORE MAP")
  x=self.wait(lambda z:state(z).get("explore_visible") and "atlas_actual" in z["q"] and controls(z).get("explore/stage_open",{}).get("fully_visible"),"atlas-ui-actual-open")
  base=state(x)
  assert base["career_mode"]==3 and base["career_save_sha256"]==initial_save and base.get("state")=="READY" and base.get("body_frozen") is True
  assert base["explore_stage_choice"]["selected"]==0 and base["explore_stage_choice"]["items"][0]=="Irish Meadows",base["explore_stage_choice"]
  assert base["explore_tire_choice"]["selected"]==0 and base["explore_tire_choice"]["items"][0]=="Child's bicycle",base["explore_tire_choice"]
  body_keys=("scene_instance_id","world_instance_id","body_instance_id","body_position","body_frozen","state","run_id","shots","stage_score","career_unique_hits","career_selected_tire","career_mode","career_save_sha256")
  def unchanged(z):
   assert same(base,state(z),body_keys),("Atlas changed actual frozen body/progress",base,state(z))
   assert state(z)["map"]["selected"]==base["map"]["selected"],("Atlas changed point without confirm",base["map"],state(z)["map"])
   assert state(z)["actual_render_scale_3d"]==1.0 and state(z)["settings_values"]==base["settings_values"]
  def foreground(z,nested=False):
   p=z["q"]["atlas_actual"];entry=controls(z)["settings/web_entry"]
   assert p["actual_web"] and p["qa"] and p["atlas_owns_view"] is True and p["atlas"]["visible"] and p["choice_overlay_visible"] is nested,p
   assert not p["settings_bar"]["visible"] and not p["settings_entry"]["visible"] and p["settings_entry"]["id"]==settings_id and p["settings_entry"]["clip"][2:]==[0,0],p
   assert entry["instance_id"]==settings_id and entry["visible"] is False and entry["enabled"] is False and not z["w"].get("settings_visible") and not p["settings_visible"],entry
   assert not z["w"].get("settings_button_center"),z["w"]
   for key in ("stage_arrow","tire_arrow"):
    row=p[key];assert row["valid"] and row["ends_with_covered_arrow"] and row["no_old_tofu_codepoint"] and row["glyph_index"]>0 and row["advance"]>0,row
   assert z["w"]["ui_glyphs"]["complete"] is True and z["w"]["ui_glyphs"]["missing"]==[]
   unchanged(z)
   self.evidence.append({"label":"actual-atlas-foreground-nested" if nested else "actual-atlas-foreground","actual":z,"actual_atlas_gui_probe":p})
  x=self.wait(lambda z:z["q"].get("atlas_actual",{}).get("atlas_owns_view") is True and not controls(z).get("settings/web_entry",{}).get("visible",True) and not z["w"].get("settings_button_center"),"atlas-ui-settings-hidden")
  foreground(x)
  # Reproduce the actual observed overlap using the intersection of the
  # former visible entry and the actual passive intro, not a hidden tap.
  intro=controls(x)["explore/intro"];assert intro["visible"] and intro["class"]=="Label"
  a=old_settings["rect_uv"];b=intro["clip_uv"];left=max(a[0],b[0]);top=max(a[1],b[1]);right=min(a[0]+a[2],b[0]+b[2]);bottom=min(a[1]+a[3],b[1]+b[3]);assert right>left and bottom>top,(a,b)
  uv=((left+right)*.5,(top+bottom)*.5)
  def contains(rect):return rect[0]<=uv[0]<=rect[0]+rect[2] and rect[1]<=uv[1]<=rect[1]+rect[3]
  assert not contains(controls(x)["explore/map"]["clip_uv"])
  assert not [k for k,t in controls(x).items() if t.get("visible") and t.get("enabled") and t.get("class") in ("Button","CheckButton","OptionButton","HSlider","SpinBox","LineEdit","TextureButton") and contains(t["clip_uv"])],("former overlap is not passive",uv)
  before=x;press=counter(x,"touch_press");release=counter(x,"touch_release")
  self.tap(self.point(x,*uv))
  x=self.wait(lambda z:counter(z,"touch_press")>=press+1 and counter(z,"touch_release")>=release+1,"atlas-ui-real-passive-former-settings-tap")
  self._normal_witness(before,x,"atlas-ui-real-passive-former-settings-tap");foreground(x)
  # Actual original nested list and Back, then one real changed pending
  # choice and restore for both mountain and tire. Never load a mountain.
  for kind,initial,alternate in (("stage","Irish Meadows","Highland Run"),("tire","Child's bicycle","Adult bicycle")):
   rowkey="explore/"+kind+"_open";statekey="explore_"+kind+"_choice"
   x=self.read();assert normal(self.target(x,rowkey)["text"])==normal(initial+"  →")
   if kind=="stage":
    self.tap_key(rowkey,"atlas-ui-mountain-list-back-open")
    x=self.wait(lambda z:state(z)[statekey]["list_open"] is True,"atlas-ui-mountain-list-back-visible");foreground(x,True)
    self.tap_key("explore/choice_back","atlas-ui-actual-choice-back")
    x=self.wait(lambda z:not state(z)[statekey]["list_open"],"atlas-ui-actual-choice-back-closed");foreground(x)
   for idx,label in ((1,alternate),(0,initial)):
    self.tap_key(rowkey,"atlas-ui-"+kind+"-list-open-"+str(idx))
    x=self.wait(lambda z:state(z)[statekey]["list_open"] is True,"atlas-ui-"+kind+"-list-visible-"+str(idx));foreground(x,True)
    key="explore/choice_row/"+str(idx);x=self.scroll_to(key,"explore/choice_scroll")
    assert normal(self.target(x,key)["text"])==normal(f"{idx+1:02d} · {label}"),self.target(x,key)
    self.tap_key(key,"atlas-ui-"+kind+"-select-"+str(idx))
    x=self.wait(lambda z:state(z)[statekey]["selected"]==idx and not state(z)[statekey]["list_open"],"atlas-ui-"+kind+"-selected-"+str(idx));foreground(x)
    assert normal(self.target(x,rowkey)["text"])==normal(label+"  →")
    if kind=="stage":assert controls(x)["explore/stage_button"]["enabled"]==(idx!=0)
  self.tap_key("explore/cancel_button","atlas-ui-return-without-moving")
  x=self.wait(lambda z:not state(z).get("explore_visible") and controls(z).get("settings/web_entry",{}).get("fully_visible") and z["q"].get("atlas_actual",{}).get("atlas_owns_view") is False,"atlas-ui-original-settings-restored")
  p=x["q"]["atlas_actual"];assert p["settings_bar"]["visible"] and p["settings_entry"]["visible"] and p["settings_entry"]["id"]==settings_id and self.target(x,"settings/web_entry")["instance_id"]==settings_id
  unchanged(x)
  self.tap_key("settings/web_entry","atlas-ui-restored-original-settings")
  x=self.wait(lambda z:z["w"].get("settings_visible") is True,"atlas-ui-actual-settings-open");unchanged(x)
  self.tap_key("settings/return_button","atlas-ui-original-settings-return")
  x=self.wait(lambda z:z["w"].get("settings_visible") is False and controls(z).get("settings/web_entry",{}).get("fully_visible"),"atlas-ui-settings-returned");unchanged(x)
  assert state(x)["settings_file_sha256"]==base["settings_file_sha256"]
  assert_zero_input_fallback(x)
  assert adapter(x)["active_finger"]==-1
  self.atlas_modal_ui_complete=True
  self.evidence.append({"label":"actual-atlas-modal-ui-only-completed","actual":x,"actual_no_geographic_launch":True,"actual_original_settings_id":settings_id})
  return x
 def geographic_explore(self,index):
  # Fresh actual legal recordless Explore UI only. Career/Practice unlocks
  # are earned and never seeded, bypassed, or claimed by this route.
  assert index in (4,5)
  name=("Swiss Alps" if index==4 else "Everest");scene=("swiss_nextgen_stage.tscn" if index==4 else "everest_nextgen_stage.tscn")
  tag="geographic-"+str(index)
  x=self.ready();initial_save=state(x)["career_save_sha256"]
  self.tap_key("nav/main_menu_button",tag+"-hub")
  self.wait(lambda x:state(x).get("hub_visible"),tag+"-hub-open")
  self.scroll_to("hub/Destination_12","hub/scroll")
  x=self.tap_geographic_transition("hub/Destination_12",tag+"-explore-loaded",lambda x:state(x)["scene"].endswith("descent_explore.tscn") and not state(x).get("hub_visible"))
  if not state(x).get("explore_visible"):self.action("FREE EXPLORE MAP")
  x=self.wait(lambda x:state(x).get("explore_visible") and "explore/stage_open" in controls(x),tag+"-map-open")
  choice=state(x)["explore_stage_choice"];assert len(choice["items"])==6 and choice["items"][index]==name and choice["selected"]!=index
  assert state(x)["career_mode"]==3 and state(x)["career_save_sha256"]==initial_save
  self.tap_key("explore/stage_open",tag+"-stage-list")
  x=self.wait(lambda x:state(x)["explore_stage_choice"]["list_open"] is True,tag+"-stage-list-open")
  key="explore/choice_row/"+str(index);x=self.scroll_to(key,"explore/choice_scroll");t=self.target(x,key)
  assert normal(t["text"])==normal(f"{index+1:02d} · {name}"),t
  self.tap_key(key,tag+"-select")
  x=self.wait(lambda x:state(x)["explore_stage_choice"]["selected"]==index and not state(x)["explore_stage_choice"]["list_open"] and controls(x)["explore/stage_button"]["enabled"],tag+"-stage-selected")
  assert state(x)["career_save_sha256"]==initial_save
  x=self.tap_geographic_transition("explore/stage_button",tag+"-true-scale-ready",lambda x:state(x)["scene"].endswith(scene) and state(x).get("actual_geographic_stage")==index and state(x).get("state")=="READY" and state(x).get("explore_visible"))
  s=state(x);assert s["career_mode"]==3 and s["career_save_sha256"]==initial_save and s["shots_left"]==5 and s["launch_serial"]==0 and s["body_frozen"] is True and s["selected_tire_id"]==s["career_selected_tire"]
  assert normal(self.target(x,"explore/cancel_button")["text"]) in (normal("RETURN"),normal("RETURN WITHOUT MOVING"))
  self.snap(tag+"-map-ready")
  self.tap_key("explore/cancel_button",tag+"-map-close")
  x=self.wait(lambda x:not state(x).get("explore_visible") and controls(x).get("scale_launch/launch_button",{}).get("fully_visible"),tag+"-actual-launch-panel")
  assert not controls(x).get("swiss_career_launch/launch_button",{}).get("visible",False),("incorrect career panel in recordless route",index)
  panel=controls(x)["scale_launch/tip"];assert panel["visible"] and "TAP LAUNCH" in panel["text"] and not any(k in panel["text"].upper() for k in ("F7","A/D","W/S","SPACE RELEASE","SPACE LAUNCH")),("touch copy overridden by geographic source",index,panel)
  assert normal(self.target(x,"scale_launch/garage_button")["text"])==normal("MAP")
  self.snap(tag+"-launch-panel")
  # Real source sliders must move and restore actual game-owned heading and
  # power, not merely a QA property. Preserve default legal launch route.
  for key,field in (("scale_launch/aim_slider","heading"),("scale_launch/power_slider","power")):
   old=state(self.read())[field];z=self.slider_roundtrip(key)
   q=next(v["actual"] for v in reversed(self.evidence) if v["label"]=="actual-touch-slider-changed-"+key)
   assert abs(state(q)[field]-old)>1e-5 and abs(state(z)[field]-old)<=1e-5,(key,old,state(q),state(z))
  x=self.read();before=state(x)
  self._cancel_gui("scale_launch/launch_button",tag+"-held-launch")
  c=state(self.read())
  assert same(before,c,("scene_instance_id","world_instance_id","body_instance_id","state","shots_left","launch_serial","actual_geographic_launch_events","stage_score","hit_ids","career_save_sha256"))
  assert c["body_frozen"] is True
  self.tap_key("scale_launch/launch_button",tag+"-normal-launch")
  x=self.wait(lambda x:state(x).get("state")=="RUNNING" and state(x).get("shots_left")==before["shots_left"]-1 and state(x).get("launch_serial")==before["launch_serial"]+1 and state(x).get("actual_geographic_launch_events")==before["actual_geographic_launch_events"]+1 and state(x).get("body_frozen") is False and dist3(state(x).get("body_position"),before.get("body_position"))>.25 and math.sqrt(sum(v*v for v in state(x).get("body_velocity",[0,0,0])))>.1,tag+"-actual-motion",120,physics=True)
  rolling=state(x);assert rolling["body_instance_id"]==before["body_instance_id"] and rolling["career_mode"]==3 and rolling["career_save_sha256"]==initial_save and rolling["physics_tick"]>before["physics_tick"]
  old=state(x)["camera_manual_view"];self.action("CHANGE CAMERA")
  x=self.wait(lambda x:state(x).get("camera_manual_view")==(old+1)%4 and state(x).get("launch_serial")==rolling["launch_serial"],tag+"-actual-camera")
  self.snap(tag+"-actual-run")
  # Explore retry is source-guarded while RUNNING. Do not fake a settle,
  # force a reset, or substitute a new scene for the actual natural result.
  x=self.wait(lambda x:state(x).get("state") in ("RUN COMPLETE","OFF MAP") and state(x).get("body_frozen") is True and state(x).get("launch_serial")==rolling["launch_serial"],tag+"-natural-result",900,physics=True)
  finished=state(x);assert finished["path_length"]>.25 and finished["career_save_sha256"]==initial_save and finished["career_mode"]==3
  self.action("RETRY CURRENT RUN")
  x=self.wait(lambda x:state(x).get("state")=="READY" and state(x).get("shots_left")==5 and state(x).get("body_frozen") is True and state(x).get("body_instance_id")!=finished["body_instance_id"] and state(x).get("stage_score")==0 and state(x).get("hit_ids")==0,tag+"-actual-retry",300)
  assert state(x)["scene_instance_id"]==finished["scene_instance_id"] and state(x)["career_save_sha256"]==initial_save
  self.action("FREE EXPLORE MAP")
  x=self.wait(lambda x:state(x).get("explore_visible") and state(x)["explore_stage_choice"]["selected"]==index,tag+"-map-reopened")
  self.tap_key("explore/cancel_button",tag+"-map-closed")
  self.wait(lambda x:not state(x).get("explore_visible"),tag+"-ready-back")
  self.tap_key("nav/main_menu_button",tag+"-return-hub")
  x=self.wait(lambda x:state(x).get("hub_visible"),tag+"-hub-return")
  assert state(x)["career_save_sha256"]==initial_save
  assert_zero_input_fallback(x)
  self.completed_geographic.append(index)
  return x
 def matrix(self,requested=ALL_MATRIX_MODE_IDS):
  # All current real destination cards in the actual Mode Hub. No future
  # Atlas or future camera. Free Exploration confirms its actual map and
  # navigates out; placement only when separately enabled/verified.
  specs=[("02","avalanche.tscn","avalanche"),("03","tire_bowling.tscn","trial"),("04","tire_curling.tscn","trial"),("05","chaos_creator.tscn","creator"),("06","tire_lab.tscn","lab"),("07","dizzy_derby.tscn","trial"),("08","ring_toss.tscn","trial"),("09","tire_golf.tscn","trial"),("10","avalanche_artist.tscn","trial"),("11","speed_demon.tscn","trial"),("12","descent_explore.tscn","explore")]
  expected=tuple(requested);assert expected and len(set(expected))==len(expected) and set(expected)<=set(ALL_MATRIX_MODE_IDS)
  assert not self.completed_modes,("matrix group already started",self.completed_modes)
  for num,path,kind in specs:
   if num not in expected:continue
   x=self.read()
   if not state(x).get("hub_visible"):
    self.tap_key("nav/main_menu_button","matrix-hub-"+num)
    self.wait(lambda x:state(x).get("hub_visible"),"matrix-hub-visible-"+num)
   key="hub/Destination_"+num;self.scroll_to(key,"hub/scroll");self.tap_key(key,"matrix-select-"+num)
   x=self.wait(lambda x:state(x)["scene"].endswith(path) and not state(x).get("hub_visible"),"matrix-loaded-"+num,300)
   self.snap("matrix-"+num+"-ready")
   if kind=="explore":
    # Source map UI is optional only for independently verified touch
    # placement, never call explore_place directly. Actual map navigation
    # is mandatory for this route if present; a launch is still user-owned.
    if not state(x).get("explore_visible"):self.action("FREE EXPLORE MAP")
    x=self.wait(lambda x:state(x).get("explore_visible"),"matrix-real-explore-map")
    self.snap("matrix-12-map")
    self.map_gestures()
    self.tap_key("explore/cancel_button","matrix-touch-close-map")
    x=self.wait(lambda x:not state(x).get("explore_visible"),"matrix-explore-map-closed")
    before=state(x);self.tap_key("scene/launch_button","matrix-explore-launch")
    x=self.wait(lambda x:state(x).get("state")=="RUNNING" and state(x).get("run_id")==before["run_id"]+1 and dist3(state(x).get("body_position"),before.get("body_position"))>.25,"matrix-explore-running",120,physics=True)
    old=camera(x);self.action("CHANGE CAMERA");self.wait(lambda x:camera(x)!=old,"matrix-explore-camera")
    self.snap("matrix-12-explore-run")
   elif kind=="avalanche":
    self.placement(kind);self.action("START AVALANCHE")
    x=self.wait(lambda x:state(x).get("released",0)>0 and state(x).get("active",0)>0,"matrix-real-storm-release",300,physics=True)
    old=camera(x);self.action("CHANGE CAMERA");self.wait(lambda x:camera(x)!=old,"matrix-storm-camera")
    self.snap("matrix-02-storm")
    # Exact current runtime keeps the historical released count when returning
    # to planning; begin() owns the reset to zero. Prove both real actions.
    prior=self.read();assert state(prior)["released"]>0
    self.action("RETURN TO PLANNING")
    x=self.wait(lambda x:state(x).get("phase")=="PLANNING" and state(x).get("active")==0,"matrix-storm-reset")
    proof=verify_planning_return(prior,x);self.evidence[-1].update(actual_avalanche_before=prior,actual_avalanche_lifecycle=proof)
    prior=x;self.action("START AVALANCHE")
    x=self.wait(lambda x:state(x).get("phase")=="COUNTDOWN" and state(x).get("released")==0 and state(x).get("active")==0,"matrix-storm-fresh-countdown")
    proof=verify_fresh_countdown(prior,x);self.evidence[-1].update(actual_avalanche_before=prior,actual_avalanche_lifecycle=proof)
    prior=self.read();self.action("RETURN TO PLANNING")
    x=self.wait(lambda x:state(x).get("phase")=="PLANNING" and state(x).get("active")==0,"matrix-storm-retry-planning")
    proof=verify_planning_return(prior,x);self.evidence[-1].update(actual_avalanche_before=prior,actual_avalanche_lifecycle=proof)
   elif kind=="creator":
    self.placement(kind);old=state(self.read()).get("launches",0);self.action("LAUNCH")
    x=self.wait(lambda x:state(x).get("running") and state(x).get("launches")==old+1 and math.sqrt(sum(v*v for v in state(x).get("body_velocity",[0,0,0])))>.1,"matrix-creator-running",120,physics=True)
    old=camera(x);self.action("CHANGE CAMERA");self.wait(lambda x:camera(x)!=old,"matrix-creator-camera")
    self.snap("matrix-05-creator-run");self.action("STOP RUN");self.wait(lambda x:not state(x).get("running"),"matrix-creator-stop")
   elif kind=="lab":
    old=state(x).get("attempt",0);self.action("LAUNCH")
    x=self.wait(lambda x:state(x).get("active") is True and state(x).get("attempt")==old+1 and state(x).get("current_speed",0)>.1,"matrix-lab-motion",120,physics=True)
    old=camera(x);self.action("CHANGE CAMERA");self.wait(lambda x:camera(x)!=old,"matrix-lab-camera")
    self.snap("matrix-06-lab-motion");self.action("RESET TRIAL");self.wait(lambda x:state(x).get("active") is False,"matrix-lab-reset")
   else:
    old=state(x).get("shot",0)
    if num=="03":
     self._cancel_gui("timing/charge_button","actual-held-bowling-charge",charge=True)
     x=self.read();assert state(x).get("shot")==old
    # Touch the actual visible source manual launch; never keyboard fallback.
    keys=("timing/set_button","scene/launch_button","scene/shot_button")
    valid=[k for k in keys if controls(x).get(k,{}).get("fully_visible") and controls(x)[k]["enabled"]];assert valid,(num,controls(x))
    self.tap_key(valid[0],"matrix-trial-launch-"+num)
    x=self.wait(lambda x:state(x).get("state")==1 and state(x).get("shot")==old+1 and math.sqrt(sum(v*v for v in state(x).get("body_velocity",[0,0,0])))>.1,"matrix-real-trial-motion-"+num,120,physics=True)
    old=camera(x);self.action("CHANGE CAMERA");self.wait(lambda x:camera(x)!=old,"matrix-trial-camera-"+num)
    self.snap("matrix-"+num+"-trial-motion");self.action("RETRY CURRENT TRIAL");self.wait(lambda x:state(x).get("state")==0,"matrix-trial-reset-"+num)
   self.tap_key("nav/main_menu_button","matrix-return-hub-"+num)
   self.wait(lambda x:state(x).get("hub_visible"),"matrix-return-confirmed-"+num)
   assert_zero_input_fallback(self.read())
   self.completed_modes.append(num)
   print("Actual mode route complete",num,kind,flush=True)
  assert sorted(self.completed_modes)==sorted(expected),(self.completed_modes,expected)
  return self.read()
def main():
 p=argparse.ArgumentParser();p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--seal",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--profile",choices=["dedicated-ipad","ordinary-touch","ordinary-inherited"],required=True);p.add_argument("--all-modes",action="store_true");p.add_argument("--persistence",action="store_true");p.add_argument("--route-group",choices=["full","core","playgrounds","precision","adrenaline","preferences","layout-default","layout-negative","geographic-swiss","geographic-everest","atlas-modal-ui"],default="full");p.add_argument("--chromium",default=shutil.which("google-chrome") or shutil.which("chromium"));a=p.parse_args()
 assert a.chromium and not a.out.exists();a.out.mkdir(parents=True)
 if a.route_group!="full":assert a.profile=="dedicated-ipad" and not a.all_modes and not a.persistence,("partition groups are dedicated-only, not an ordinary or partial full gate",a)
 geographic_screencast=a.route_group in ("geographic-swiss","geographic-everest")
 layout_arm={"layout-default":"default","layout-negative":"negative"}.get(a.route_group,"both")
 requested_modes=MODE_GROUPS.get(a.route_group,ALL_MATRIX_MODE_IDS if a.route_group=="full" and a.all_modes else ())
 seal=json.loads(a.seal.read_text());assert seal["runtime_commit"]=="1e68cca89e59e87dab9ff0f1462e967f7d7f3942" and seal["runtime_tree"]=="670eeddc85307123d7fb4d472418e55b08ac379f" and seal["build_profile"]==a.profile;inventory=verify_dist(a.dist.resolve(),seal)
 server_log=[];network=[];console=[];errors=[];paced_responses=[];driver=None;stream=None;actual_bodies=[];result={"status":"RED","public_media_eligible":False,"actual_hardware_ipad":False,"runtime_commit":seal["runtime_commit"],"runtime_tree":seal["runtime_tree"],"qa_commit":seal["qa_commit"],"profile":a.profile,"all_modes_requested":a.all_modes,"route_group":a.route_group,"layout_arm":layout_arm,"requested_mode_ids":list(requested_modes),"actual_completed_mode_ids":[],"actual_group_complete":False,"actual_capture_profile":"native-display-dpr2-screencast" if geographic_screencast else "existing-from-surface"}
 with tempfile.TemporaryDirectory() as tmp:
  pathlib.Path(tmp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
  class Handler(http.server.SimpleHTTPRequestHandler):
   def log_message(self,fmt,*args):server_log.append(fmt%args)
   def copyfile(self,source,outputfile):
    # Only loopback QA transfer cadence changes; same original HTTP200 file,
    # same response headers/cache/body, independent actual CDP SHA required.
    path=unquote(urlsplit(self.path).path);name=path.removeprefix("/tirechaos/")
    if path.startswith("/tirechaos/") and name in PROTECTED_LARGE:
     copy_paced_large(source,outputfile,name,inventory[name],paced_responses)
    else:super().copyfile(source,outputfile)
   def end_headers(self):
    path=unquote(urlsplit(self.path).path);name=path.removeprefix("/tirechaos/") or "index.html"
    if path.startswith("/tirechaos/") and name in inventory:self.send_header("X-QA-Sealed-File-SHA256",inventory[name]["sha256"])
    super().end_headers()
  server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Handler,directory=tmp));threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
  try:
   with sync_playwright() as pw:
    browser_args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"]
    if geographic_screencast:browser_args.append("--screen-info={2360x1640 devicePixelRatio=2}")
    browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=browser_args)
    context=browser.new_context(viewport={"width":LAND[0],"height":LAND[1]},screen={"width":LAND[0],"height":LAND[1]},device_scale_factor=DPR,is_mobile=True,has_touch=True,user_agent=UA)
    page=context.new_page();page.add_init_script(DOM_OBSERVER);page.on("pageerror",lambda e:errors.append(str(e)));page.on("console",lambda m:console.append(m.type+": "+m.text))
    def response(r):
     if r.url.startswith(base):network.append({"url":r.url,"status":r.status,"headers":r.headers})
    page.on("response",response);driver=TouchDriver(page,a.out,a.profile,layout_arm,geographic_screencast)
    driver.bind_initial_device_metrics()
    stream=InitialResponseStream(driver.cdp,inventory,base)
    query="?qa=1&touch-e2e=1"+("&touch-controls=1" if a.profile=="ordinary-touch" else "")+("&legacy-settings-proof=1" if a.route_group=="preferences" or a.persistence else "")
    if a.profile=="dedicated-ipad" and layout_arm!="default":query+="&ipad-portrait=1&ipad-landscape=1&touch-copy-review=1"+("&no-ipad-portrait=1&no-ipad-landscape=1&no-touch-copy-review=1" if layout_arm=="negative" else "")
    if a.route_group=="atlas-modal-ui":query+="&atlas-ui-proof=1"
    page.goto(base+query,wait_until="domcontentloaded",timeout=60000)
    first=driver.play_document("initial")
    # Browser response bytes independently verified before any reload.
    verify_started=time.monotonic();stream.verify(actual_bodies);result['actual_initial_response_finalize_seconds']=time.monotonic()-verify_started
    assert all(r['stream_enabled'] and r['streamed_bytes']>0 and r['stream_events']>0 and not r['small_body_retrieved'] for r in actual_bodies if r['path'] in ('index.pck','index.wasm')),('actual large incremental data mandatory',actual_bodies)
    result["actual_initial_paced_large_responses"]=verify_initial_large_pace(paced_responses,inventory)
    print("Actual original large QA HTTP response chunk pacing (not performance)",result["actual_initial_paced_large_responses"],flush=True)
    if a.profile=="ordinary-inherited":
     assert not a.all_modes and not a.persistence
     driver.expectation(first,"absent",None,False,"actual-ordinary-inherited-stays-off")
     assert not first["profile"] and not first["touch_profile"] and not first["shell"]
     driver.snap("ordinary-inherited-current")
    elif a.route_group=="full":
     driver.core()
     if a.all_modes:driver.matrix()
     if a.persistence:driver.preference_restarts()
    elif a.route_group=="core":driver.core()
    elif a.route_group in MODE_GROUPS:
     driver.ready();driver.matrix(requested_modes)
    elif a.route_group=="preferences":
     driver.ready();driver.preference_restarts()
    elif a.route_group in ("layout-default","layout-negative"):
     driver.layout_control()
    elif a.route_group=="atlas-modal-ui":driver.atlas_modal_ui()
    elif a.route_group in ("geographic-swiss","geographic-everest"):
     driver.geographic_explore(4 if a.route_group=="geographic-swiss" else 5)
    else:raise AssertionError(a.route_group)
    final=driver.read()
    if a.profile!="ordinary-inherited":assert_zero_input_fallback(final)
    trusted=[x for x in final["dom"] if x.get("trusted") and x.get("pointerType")=="touch"];assert trusted
    assert not errors and not [m for m in console if any(k in m.lower() for k in BAD)],(errors,console[-8:])
    # All actual core requests were from the sealed immutable QA build, no
    # redirect to other host or fallback export. Header is only a serving
    # witness; full independent pre/post file SHA verification remains required.
    for name in ("index.html","index.js","index.pck","index.wasm"):
     rows=[x for x in network if (unquote(urlsplit(x["url"]).path).removeprefix("/tirechaos/") or "index.html")==name and x["status"]==200]
     assert rows and any(x["headers"].get("x-qa-sealed-file-sha256")==inventory[name]["sha256"] for x in rows),(name,rows)
    assert sorted(driver.completed_modes)==sorted(requested_modes),(driver.completed_modes,requested_modes)
    expected_geo={"geographic-swiss":[4],"geographic-everest":[5]}.get(a.route_group,[])
    assert driver.completed_geographic==expected_geo
    if a.route_group=="atlas-modal-ui":assert getattr(driver,"atlas_modal_ui_complete",False) is True and not driver.screens
    browser.close();result["status"]="GREEN";result["actual_touch_core"]=a.profile!="ordinary-inherited" and a.route_group in ("full","core");result["actual_all_modes"]=a.route_group=="full" and a.all_modes;result["actual_same_origin_persistence"]=a.persistence or a.route_group=="preferences";result["actual_ordinary_inherited"]=a.profile=="ordinary-inherited";result["actual_group_complete"]=True
  finally:
   server.shutdown()
   result["source_export_exact_after"]=verify_dist(a.dist.resolve(),seal)==inventory
   result["actual_actions"]=driver.actions if driver else []
   result["actual_measured_touch_targets"]=driver.target_sizes if driver else []
   result["actual_dom_cancel_witnesses"]=driver.cancel_witnesses if driver else []
   result["actual_completed_mode_ids"]=driver.completed_modes if driver else []
   result["actual_completed_geographic_stages"]=driver.completed_geographic if driver else []
   result["actual_atlas_modal_ui_only"]=bool(driver and getattr(driver,"atlas_modal_ui_complete",False))
   result["actual_paced_large_responses"]=paced_responses
   result["actual_rotation_witnesses"]=driver.rotation_witnesses if driver else []
   result["actual_device_metrics_bindings"]=driver.device_metrics_bindings if driver else []
   result["actual_legacy_settings_witnesses"]=driver.legacy_witnesses if driver else []
   result["actual_action_sheet_scroll_witnesses"]=driver.action_sheet_scroll_witnesses if driver else []
   result["actual_native_screen_initial"]=driver.native_display_initial if driver else None
   result["actual_screenshot_attempts"]=driver.screenshot_attempts if driver else []
   if stream is not None:
    report=stream.snapshot();result["actual_browser_response_sha256"]=report["actual_browser_response_sha256"];result["actual_cdp_stream_report"]=report
   else:result["actual_browser_response_sha256"]=actual_bodies
   result["actual_state_evidence"]=driver.evidence if driver else []
   result["actual_screenshots"]=driver.screens if driver else []
   result["last_actual_state"]=driver.last if driver else None
   (a.out/"actual-touch-e2e.json").write_text(json.dumps(result,indent=2)+"\n")
   (a.out/"browser-console.log").write_text("\n".join(console)+"\n")
   (a.out/"browser-errors.json").write_text(json.dumps(errors,indent=2)+"\n")
   (a.out/"browser-network.json").write_text(json.dumps(network,indent=2)+"\n")
   (a.out/"actual-http-server.log").write_text("\n".join(server_log)+"\n")
 print("ACTUAL MOBILE WEB TOUCH QA PASSED (emulation only)",flush=True)
if __name__=="__main__":main()
