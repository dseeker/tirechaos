#!/usr/bin/env python3
"""Actual instrumented mobile Web touch E2E; no mouse/keyboard/game setters.

Chromium touch emulation is not a physical iPad/Safari/M1 device claim.
Only actual CDP touchStart/Move/End/Cancel gestures on real UI geometry.
Refuse unsealed exports, non-active adapter, missing target or false proof.
"""
import argparse, functools, hashlib, http.server, json, math, pathlib, shutil, tempfile, threading, time
from urllib.parse import urlsplit, unquote
from PIL import Image
from playwright.sync_api import sync_playwright

PUBLIC="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
UA="Mozilla/5.0 (iPad; CPU OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1"
LAND=(1180,820);PORTRAIT=(820,1180);DPR=2;MIN_TARGET_CSS=44.0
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
 return {q:window.__tireChaosTouchE2EReadback||null,w:window.__tireChaosStatus||null,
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
 def __init__(self,page,out,profile):
  self.page=page;self.out=out;self.profile=profile;self.cdp=page.context.new_cdp_session(page)
  self.evidence=[];self.actions=[];self.screens=[];self.target_sizes=[];self.cancel_witnesses=[];self.fingers={};self.last=None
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
 def ready(self):
  x=self.wait(lambda x:adapter(x).get("direct_screen_events") is True and state(x)["scene"].endswith("descent_next_gen.tscn") and state(x).get("state")=="READY","actual-ready",300)
  assert state(x)["renderer"]=="gl_compatibility" and state(x)["physics_engine"]=="Jolt Physics" and state(x)["physics_hz"]==120
  assert x["viewport"]["maxTouchPoints"]>0
  assert_zero_input_fallback(x)
  self._bridge(x)
  self.geometry(x)
  if self.profile=="dedicated-ipad":
   assert x["profile"] and x["touch_profile"] and x["shell"],x
  else:assert not x["profile"],x
  return x
 def geometry(self,x):
  rect=x["canvas"]["css"];back=x["canvas"]["backing"];ev=x["q"]["viewport_engine"]
  assert len(rect)==4 and min(rect[2:])>0 and min(back)>0 and min(ev[2:])>0
  assert abs(rect[2]/rect[3]-ev[2]/ev[3])<=.035,(rect,ev)
  assert abs(rect[2]/rect[3]-back[0]/back[1])<=.035,(rect,back)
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
 def point(self,x,u,v):
  a,b,w,h=self.geometry(x);assert 0<=u<=1 and 0<=v<=1
  px=a+u*w;py=b+v*h
  assert 0<=px<=x["viewport"]["inner"][0] and 0<=py<=x["viewport"]["inner"][1]
  return (px,py)
 def target(self,x,key):
  t=controls(x).get(key);assert t and t["visible"] and t["enabled"] and t["fully_visible"],(key,t)
  u,v,w,h=t["rect_uv"];assert w>0 and h>0
  return t
 def label(self,x,label,scope=None):
  # Generic rows are duplicate aliases of semantic refs; dedup by actual path.
  matches={t["path"]:k for k,t in controls(x).items() if t.get("visible") and t.get("enabled") and t.get("fully_visible") and normal(t.get("text"))==normal(label) and (scope is None or scope in t["path"])}
  assert len(matches)==1,(label,scope,list(matches))
  return next(iter(matches.values()))
 def _measure_target(self,x,key,t,kind):
  # Actual Godot effective clipped rect, projected to measured canvas CSS
  # pixels and intersected with both browser layout and visual viewport.
  # CSS points are intentionally NOT multiplied by DPR for CDP coordinates.
  a,b,w,h=self.geometry(x);u,v,cw,ch=t["clip_uv"];vw,vh,vx,vy=x["viewport"]["visual"];iw,ih=x["viewport"]["inner"]
  l=max(a+u*w,0,vx);top=max(b+v*h,0,vy)
  r=min(a+(u+cw)*w,iw,vx+vw);bottom=min(b+(v+ch)*h,ih,vy+vh)
  measured=[max(0,r-l),max(0,bottom-top)]
  record={"path":t["path"],"key":key,"kind":kind,"engine_size":t["size_engine"],"engine_clip_uv":t["clip_uv"],"css_rect":[l,top,*measured],"clipped_css_width":measured[0],"clipped_css_height":measured[1],"device_dpr":x["viewport"]["dpr"],"device_backing":x["canvas"]["backing"],"minimum_css":MIN_TARGET_CSS if kind=="actionable" else None,"qualifies":min(measured)>=MIN_TARGET_CSS if kind=="actionable" else min(measured)>0,"readback_seq":x["q"]["seq"]}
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
  self.cancel_witnesses.append({"label":label,"kind":"ordinary genuine release","dom_identifier":d0[0],"engine_press":p,"engine_release":r,"bridge_before":b0,"bridge_after":b1})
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
  self.cancel_witnesses.append({"label":label,"kind":"explicit genuine DOM cancel","dom_pressed":dp,"dom_cancelled":dc,"dom_events":events,"engine_press":p,"engine_release":r,"bridge_before":b0,"bridge_after":b1,"expected":expected})
  return dp
 def tap_key(self,key,label=None,semantic=True):
  x=self.read();before=adapter(x).get("completed",0);press=counter(x,"touch_press");release=counter(x,"touch_release")
  self.tap(self.target_point(x,key))
  y=self.wait(lambda y:counter(y,"touch_press")>=press+1 and counter(y,"touch_release")>=release+1 and (not semantic or adapter(y).get("completed",0)==before+1),label or "actual-touch-"+key,30)
  self._normal_witness(x,y,label or key)
  return y
 def action(self,label):
  x=self.wait(lambda x:controls(x).get("touch/actions",{}).get("fully_visible") is True,"touch-actions-visible",30)
  self.tap_key("touch/actions","actual-touch-action-sheet")
  x=self.wait(lambda x:any("TouchActionsSheet" in t["path"] and t.get("visible") and normal(t.get("text"))==normal(label) for t in controls(x).values()),"actual-action-present-"+label,30)
  key=self.label(x,label,"TouchActionsSheet")
  return self.tap_key(key,"actual-action-"+label)
 def snap(self,label):
  x=self.read();self.geometry(x);path=self.out/(label+".png")
  self.page.screenshot(path=str(path),type="png",scale="device",animations="allow",timeout=120000)
  with Image.open(path) as im:assert im.format=="PNG";size=im.size;im.verify()
  with Image.open(path) as im:im.load()
  self.screens.append({"path":path.name,"sha256":hash_file(path),"pixel_size":size,"actual_readback":x})
 def rotate(self,size):
  w,h=size;self.page.set_viewport_size({"width":w,"height":h})
  self.cdp.send("Emulation.setDeviceMetricsOverride",{"width":w,"height":h,"deviceScaleFactor":DPR,"mobile":True,"screenWidth":w,"screenHeight":h,"screenOrientation":{"type":"landscapePrimary" if w>h else "portraitPrimary","angle":90 if w>h else 0}})
  expected_orientation="landscape-primary" if w>h else "portrait-primary"
  x=self.wait(lambda x:x["viewport"]["inner"]==[w,h] and x["viewport"]["orientation"]==expected_orientation and (self.profile!="dedicated-ipad" or x["shell"] and x["shell"]["landscape"]==(w>h)),"actual-rotation-"+str(w)+"x"+str(h),60)
  self.geometry(x);return x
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
  assert adapter(after)["active_finger"]==-1 and adapter(after).get("world_finger",-1)==-1 and not adapter(after).get("blocked_fingers"),(label,adapter(after))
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
  self.tap_key(self.label(v,"RETURN TO GAME"),"actual-post-cancel-normal-release")
  self.wait(lambda v:v["w"].get("settings_visible") is False,"actual-post-cancel-settings-return")
 def core(self):
  x=self.ready();initial=state(x);self.snap("01-ready-landscape")
  self.tap_key("nav/main_menu_button","actual-open-mode-hub")
  self.wait(lambda x:state(x).get("hub_visible") is True,"actual-hub-visible")
  self.snap("02-hub-landscape")
  self.rotate(PORTRAIT);self.snap("03-hub-portrait");self.rotate(LAND)
  self.tap_key("hub/Destination_01","actual-career-selection")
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
  old=state(z)["world_instance_id"];self.tap_key(self.label(z,"LOAD MOUNTAIN  →"),"actual-load-mountain")
  z=self.wait(lambda x:state(x).get("state")=="READY" and not state(x).get("garage_visible") and state(x).get("world_instance_id")!=old,"actual-stage-loaded",300)
  assert state(z)["career_selected_tire"]=="child_bike" and state(z)["stage_score"]==0 and state(z)["shots"]==5
  self.action("SETTINGS")
  z=self.wait(lambda x:x["w"].get("settings_visible") is True,"actual-settings-open")
  self.snap("07-touch-settings")
  self.tap_key(self.label(z,"RETURN TO GAME"),"actual-settings-return")
  self.wait(lambda x:x["w"].get("settings_visible") is False,"actual-settings-closed")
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
 def matrix(self):
  # All current real destination cards in the actual Mode Hub. No future
  # Atlas or future camera. Free Exploration confirms its actual map and
  # navigates out; placement only when separately enabled/verified.
  specs=[("02","avalanche.tscn","avalanche"),("03","tire_bowling.tscn","trial"),("04","tire_curling.tscn","trial"),("05","chaos_creator.tscn","creator"),("06","tire_lab.tscn","lab"),("07","dizzy_derby.tscn","trial"),("08","ring_toss.tscn","trial"),("09","tire_golf.tscn","trial"),("10","avalanche_artist.tscn","trial"),("11","speed_demon.tscn","trial"),("12","descent_explore.tscn","explore")]
  for num,path,kind in specs:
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
    self.action("RETURN TO PLANNING");self.wait(lambda x:state(x).get("phase")=="PLANNING" and state(x).get("released",0)==0,"matrix-storm-reset")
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
  return self.read()
def main():
 p=argparse.ArgumentParser();p.add_argument("--dist",type=pathlib.Path,required=True);p.add_argument("--seal",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--profile",choices=["dedicated-ipad","ordinary-touch"],required=True);p.add_argument("--all-modes",action="store_true");p.add_argument("--chromium",default=shutil.which("google-chrome") or shutil.which("chromium"));a=p.parse_args()
 assert a.chromium and not a.out.exists();a.out.mkdir(parents=True)
 seal=json.loads(a.seal.read_text());inventory=verify_dist(a.dist.resolve(),seal)
 server_log=[];network=[];console=[];errors=[];driver=None;result={"status":"RED","public_media_eligible":False,"actual_hardware_ipad":False,"runtime_commit":seal["runtime_commit"],"runtime_tree":seal["runtime_tree"],"qa_commit":seal["qa_commit"],"profile":a.profile,"all_modes_requested":a.all_modes}
 with tempfile.TemporaryDirectory() as tmp:
  pathlib.Path(tmp,"tirechaos").symlink_to(a.dist.resolve(),target_is_directory=True)
  class Handler(http.server.SimpleHTTPRequestHandler):
   def log_message(self,fmt,*args):server_log.append(fmt%args)
   def end_headers(self):
    path=unquote(urlsplit(self.path).path);name=path.removeprefix("/tirechaos/") or "index.html"
    if path.startswith("/tirechaos/") and name in inventory:self.send_header("X-QA-Sealed-File-SHA256",inventory[name]["sha256"])
    super().end_headers()
  server=http.server.ThreadingHTTPServer(("127.0.0.1",0),functools.partial(Handler,directory=tmp));threading.Thread(target=server.serve_forever,daemon=True).start();base=f"http://127.0.0.1:{server.server_port}/tirechaos/"
  try:
   with sync_playwright() as pw:
    browser=pw.chromium.launch(executable_path=a.chromium,headless=True,args=["--no-sandbox","--disable-dev-shm-usage","--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
    context=browser.new_context(viewport={"width":LAND[0],"height":LAND[1]},screen={"width":LAND[0],"height":LAND[1]},device_scale_factor=DPR,is_mobile=True,has_touch=True,user_agent=UA)
    page=context.new_page();page.add_init_script(DOM_OBSERVER);page.on("pageerror",lambda e:errors.append(str(e)));page.on("console",lambda m:console.append(m.type+": "+m.text))
    def response(r):
     if r.url.startswith(base):network.append({"url":r.url,"status":r.status,"headers":r.headers})
    page.on("response",response);driver=TouchDriver(page,a.out,a.profile)
    query="?qa=1&touch-e2e=1"+("&touch-controls=1" if a.profile=="ordinary-touch" else "")
    page.goto(base+query,wait_until="domcontentloaded",timeout=60000)
    play=page.locator("#play");play.wait_for(state="visible",timeout=30000);rect=play.bounding_box();assert rect
    # The actual HTML Play button is also an actionable touch target.
    view=page.evaluate("() => ({inner:[innerWidth,innerHeight],visual:[visualViewport.width,visualViewport.height,visualViewport.offsetLeft,visualViewport.offsetTop],dpr:devicePixelRatio})")
    vw,vh,vx,vy=view["visual"];iw,ih=view["inner"];assert view["dpr"]==DPR and abs(vx)<=1 and abs(vy)<=1
    l=max(0,vx,rect["x"]);top=max(0,vy,rect["y"]);r=min(iw,vx+vw,rect["x"]+rect["width"]);bottom=min(ih,vy+vh,rect["y"]+rect["height"])
    measured=[max(0,r-l),max(0,bottom-top)]
    rec={"path":"#play","kind":"actionable","css_rect":[l,top,*measured],"clipped_css_width":measured[0],"clipped_css_height":measured[1],"device_dpr":view["dpr"],"minimum_css":MIN_TARGET_CSS,"qualifies":min(measured)>=MIN_TARGET_CSS}
    driver.target_sizes.append(rec);assert rec["qualifies"],("actual HTML Play target below minimum",rec)
    driver.tap((l+measured[0]/2,top+measured[1]/2))
    driver.core()
    if a.all_modes:driver.matrix()
    final=driver.read();assert_zero_input_fallback(final)
    trusted=[x for x in final["dom"] if x.get("trusted") and x.get("pointerType")=="touch"];assert trusted
    assert not errors and not [m for m in console if any(k in m.lower() for k in BAD)],(errors,console[-8:])
    # All actual core requests were from the sealed immutable QA build, no
    # redirect to other host or fallback export. Header is only a serving
    # witness; full independent pre/post file SHA verification remains required.
    for name in ("index.html","index.js","index.pck","index.wasm"):
     rows=[x for x in network if (unquote(urlsplit(x["url"]).path).removeprefix("/tirechaos/") or "index.html")==name and x["status"]==200]
     assert rows and any(x["headers"].get("x-qa-sealed-file-sha256")==inventory[name]["sha256"] for x in rows),(name,rows)
    browser.close();result["status"]="GREEN";result["actual_touch_core"]=True;result["actual_all_modes"]=a.all_modes
  finally:
   server.shutdown()
   result["source_export_exact_after"]=verify_dist(a.dist.resolve(),seal)==inventory
   result["actual_actions"]=driver.actions if driver else []
   result["actual_measured_touch_targets"]=driver.target_sizes if driver else []
   result["actual_dom_cancel_witnesses"]=driver.cancel_witnesses if driver else []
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
