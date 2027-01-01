#!/usr/bin/env python3
"""Actual matched native live cue HUD, pause/resume, physical and strict raw/raster witness."""
import pathlib,json,sys,re
from PIL import Image,ImageChops
from verify_fragment_contact_sidecar import decode,verify_rows
NAMES=('ready','rolling','impact','paused','resumed','returned')
def require(ok,msg):
 if not ok:raise ValueError(msg)
def canonical_trace(t):
 # Existing wide-dock comparator: only outer wall-clock keys (not simulated
 # time) and opaque anonymous engine instance suffixes are incomparable.
 names={};by={};n=[];launch=next(x for x in t if x['event']=='launch')['physics_tick']
 for row in t:
  d=row['data'].copy();event=row['event']
  if event in ('regional_upland_layout','regional_upland_stream'):
   for k in ('activation_max_ms','setup_ms'):d.pop(k,None)
  for k in ('body','source_actor'):
   value=d.get(k)
   if not isinstance(value,str):continue
   m=re.fullmatch(r'@([^@]+)@([0-9]+)',value)
   if m:
    typ=m.group(1)
    if value not in names:
     by[typ]=by.get(typ,0)+1;names[value]=f'@{typ}@anonymous-{by[typ]}'
    d[k]=names[value]
  n.append({'event':event,'relative_physics_tick':row['physics_tick']-launch,'trial':row['trial'],'data':d})
 return n
def load_arm(root,arm):
 p=root/arm;q=json.loads((p/'receipt.json').read_text());ui=q['observed_ui'];positive=arm=='positive'
 require(q['arm']==arm and q['failures']==0 and q['actual_renderer']=='forward_plus' and q['actual_window']==[0,0,1280,720] and q['images']==list(NAMES),'actual source native windows, complete real screenshots and all gates')
 require(q['cue_frames']>=8 and q['score']>0 and q['ledger'] and len(q['physical_rows'])>10,'actual genuine physical cue and earned ledger')
 require(set(ui)==set(NAMES) and all(v['actual_compact_owner']==positive for v in ui.values()),'actual independent layout owner')
 for name,v in ui.items():
  require(v['actual_secondary_hidden']==(positive and name in ('impact','resumed')),'actual cue-only secondary hierarchy '+name)
  require(v['labels']['mission']['visible'],'actual primary mission retained '+name)
  if positive:require(v['actual_font_clear'] and v['actual_rows_clear'] and v['actual_compact_span_clear'],'actual physical font/visible Label bounds '+name)
 require(ui['paused']['actual_paused'] and not ui['paused']['actual_contact_cue'] and ui['paused']['actual_cue_active'] and ui['resumed']['actual_contact_cue'] and not ui['returned']['actual_cue_active'],'actual P pause, resume same cue and genuine automatic completion')
 require(ui['impact']['actual_load_label']==ui['impact']['load'] and 'J' in ui['impact']['energy'] and 'N' in ui['impact']['load'],'actual J/N source metric not invented')
 imgs={name:Image.open(p/(name+'.png')).convert('RGB') for name in NAMES}
 require(all(im.size==(1280,720) for im in imgs.values()),'all real native screenshots 1280x720')
 t=decode(p/'trace.jsonl');rf=decode(p/'trace.fragment-callback-order.jsonl');verify_rows(t,rf)
 require(sum(row['event']=='launch' for row in t)==1,'one genuine launch');launch=next(r['physics_tick'] for r in t if r['event']=='launch')
 pauses=[r['data'].get('paused') for r in t if r['event']=='pause'];require(pauses==[True,False],'actual source pause/resume input receipt')
 require(any(r['event']=='career_hit' for r in t),'actual direct source scoring trace')
 cam=decode(p/'trace.camera-render-order.jsonl');require(cam[0]['event']=='session_start' and cam[-1]['event']=='session_end' and len(cam)>2 and cam[-1]['actual_render_count']==len(cam)-2 and all(r['render_ordinal']==i+1 for i,r in enumerate(cam[1:-1])),'complete actual camera render sidecar, no truncation')
 raw=[{k:v for k,v in x.items() if k not in ('raw_monotonic_usec','physics_tick')}|{'relative_physics_tick':x['physics_tick']-launch} for x in rf[1:-1]]
 return q,imgs,canonical_trace(t),raw

def main(argv):
 root=pathlib.Path(argv[1]);arms={};errors=[];strict=[];pairs={}
 for arm in ('stock','positive','negative'):
  try:arms[arm]=load_arm(root,arm)
  except Exception as exc:errors.append(arm+': '+str(exc))
 for l,r in (('stock','negative'),('stock','positive'),('negative','positive')):
  try:
   a,im,ta,ra=arms[l];b,jm,tb,rb=arms[r]
   require(all(a[k]==b[k] for k in ('physical_rows','score','ledger','cue_frames')),'actual physical/score/cue step sequence differs')
   ui_same=a['observed_ui']==b['observed_ui'];pixels={name:ImageChops.difference(im[name],jm[name]).getbbox() is None for name in NAMES}
   if r=='negative':
    require(ui_same,'actual original stock/explicit OFF Label state must be exact')
    if not all(pixels.values()):strict.append(l+' vs '+r+' original native pixel mismatch: '+','.join(k for k,v in pixels.items() if not v))
   else:require(not ui_same and not pixels['ready'] and not pixels['impact'],'actual native intended compact layout difference absent')
   if ta!=tb or ra!=rb:strict.append(l+' vs '+r+' original raw/canonical trace mismatch')
   pairs[l+'-'+r]={'actual_physics_score_cue_exact':True,'actual_label_ui_exact':ui_same,'actual_png_identity':pixels,'actual_original_raw_fragment_order_exact':ra==rb,'actual_complete_canonical_exact':ta==tb}
  except Exception as exc:errors.append(l+' vs '+r+': '+str(exc))
 result={'actual_native_live_hud_qualified':len(pairs)==3 and not errors,'actual_original_complete_raw_pixel_identity':len(pairs)==3 and not errors and not strict,'actual_pairs':pairs,'errors':errors,'strict_errors':strict,'public_release_eligible':False}
 print(json.dumps(result,indent=2));return int(bool(errors or strict))
if __name__=='__main__':raise SystemExit(main(sys.argv))
