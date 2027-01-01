#!/usr/bin/env python3
"""Actual native 1280x720 compact wide dock, controls and 2s legal physical route."""
import pathlib,json,sys,re,math
from PIL import Image,ImageChops
from verify_fragment_contact_sidecar import decode,verify_rows
def need(ok,msg):
 if not ok:raise ValueError(msg)
def rows(p):return decode(p)
def normal_trace(t):
 names={};by={};n=[];launch=next(x for x in t if x["event"]=="launch")["physics_tick"]
 for row in t:
  d=row["data"].copy();event=row["event"]
  if event in ("regional_upland_layout","regional_upland_stream"):
   for k in ("activation_max_ms","setup_ms"):d.pop(k,None)
  for k in ("body","source_actor"):
   value=d.get(k)
   if not isinstance(value,str):continue
   m=re.fullmatch(r"@([^@]+)@([0-9]+)",value)
   if m:
    typ=m.group(1)
    if value not in names:
     by[typ]=by.get(typ,0)+1;names[value]=f"@{typ}@anonymous-{by[typ]}"
    d[k]=names[value]
  n.append({"event":event,"relative_physics_tick":row["physics_tick"]-launch,"trial":row["trial"],"data":d})
 return n
def read(root,arm):
 p=root/arm;q=json.loads((p/'receipt.json').read_text());v=q['ready']
 need(q['arm']==arm and q['failures']==0 and q['actual_renderer']=='forward_plus' and q['actual_display']!='headless' and v['window']==[1280,720] and q['actual_window_eligible'],'actual native eligible window identity')
 need(len(q['actual_rows'])==21 and q['state']=='RUNNING' and v['all_original_controls_clear'],'actual genuine route and actual control bounds')
 need(v['actual_wide_owner']==(arm=='positive') and not v['actual_narrow_owner'] and v['actual_aim_source_identity'] and v['actual_power_source_identity'] and v['actual_launch_identity'],'actual single source owner and original real controls')
 if arm=='positive':need(v['height_fraction']<=.181 and v['actual_targets_44px'] and v['panel_alpha']<=.70001 and not v['range_visible'],'actual native compact bounds physical target min')
 im=Image.open(p/'ready.png').convert('RGB');need(im.size==(1280,720),'actual genuine native PNG')
 t=rows(p/'trace.jsonl');need(t[0]['event']=='session_start' and t[-1]['event']=='session_end','actual complete source trace')
 launch=next(r['physics_tick'] for r in t if r['event']=='launch')
 f=rows(p/'trace.fragment-callback-order.jsonl');verify_rows(t,f)
 cam=rows(p/'trace.camera-render-order.jsonl');need(cam[0]['event']=='session_start' and cam[-1]['event']=='session_end' and len(cam)>2,'actual camera current render sidecar complete')
 raw=[{k:v for k,v in x.items() if k not in ('raw_monotonic_usec','physics_tick')}|{'relative_physics_tick':x['physics_tick']-launch} for x in f[1:-1]]
 return q,im,normal_trace(t),raw
def main(argv):
 root=pathlib.Path(argv[1]);arms={};errors=[];strict=[];pairs={}
 for arm in ('stock','positive','negative'):
  try:arms[arm]=read(root,arm)
  except Exception as e:errors.append(arm+': '+str(e))
 for l,r in (('stock','negative'),('stock','positive'),('negative','positive')):
  try:
   a,im,ta,ra=arms[l];b,jm,tb,rb=arms[r]
   need(all(a[k]==b[k] for k in ('actual_rows','score','ledger','state')),'actual source physics/score differs')
   exact_ui=a['ready']==b['ready'];exact_png=ImageChops.difference(im,jm).getbbox() is None
   if r=='negative':
    need(exact_ui,'actual stock and explicit OFF layout differs')
    if not exact_png:strict.append(l+' vs '+r+' original READY pixel identity RED')
   else:need(not exact_ui and not exact_png and b['ready']['height_fraction']<=a['ready']['height_fraction']*.75,'actual expected compact layout/pixels absent')
   if ta!=tb or ra!=rb:strict.append(l+' vs '+r+' original raw/canonical trace mismatch')
   pairs[l+'-'+r]={'actual_physics_score_exact':True,'actual_ui_exact':exact_ui,'actual_READY_png_exact':exact_png,'actual_original_raw_fragment_order_exact':ra==rb,'actual_complete_canonical_exact':ta==tb,'height_fraction':[a['ready']['height_fraction'],b['ready']['height_fraction']],'minimum_physical_target_px':[a['ready']['minimum_actual_physical_target_px'],b['ready']['minimum_actual_physical_target_px']]}
  except Exception as e:errors.append(l+' vs '+r+': '+str(e))
 result={'actual_native_controls_geometry_physics_qualified':len(pairs)==3 and not errors,'actual_original_complete_raw_pixel_identity':len(pairs)==3 and not errors and not strict,'actual_pairs':pairs,'errors':errors,'strict_errors':strict,'public_release_eligible':False}
 print(json.dumps(result,indent=2));return int(bool(errors or strict))
if __name__=='__main__':raise SystemExit(main(sys.argv))
