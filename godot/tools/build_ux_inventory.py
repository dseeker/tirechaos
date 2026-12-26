#!/usr/bin/env python3
"""Build labeled contact sheets and exact coverage from original native PNGs.

No screenshot synthesis, scene substitution, fake screen states or image edits.
Each image is verified against its native capture manifest before inclusion.
"""
from pathlib import Path
from collections import defaultdict
import argparse, csv, hashlib, json, textwrap
from PIL import Image, ImageDraw, ImageFont
MODES=('descent','avalanche','bowling','curling','creator','tutorial','dizzy','ring','golf','artist','speed','explore')
EXPECTED={m:['ready','in-play','pause','results'] for m in MODES}
for m in ('bowling','curling','dizzy','ring','golf','artist','speed'):
    EXPECTED[m].insert(1,'manual-aim')
EXPECTED['explore'].insert(0,'map')
EXPECTED['hub']=['top','bottom','pause','settings']
EXPECTED['garage']=['fresh','locked-custom','locked-fitting','locked-fitting-model','demo-collection','demo-legendary-fitting','demo-legendary','stage-picker']
INK=(13,22,29); CARD=(27,38,47); CREAM=(247,237,214); MIST=(174,191,202); ORANGE=(254,170,100); CYAN=(143,218,231)
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'; BOLD='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; MONO='/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'
def font(n,kind=FONT):return ImageFont.truetype(kind,n)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def unique_paths(inputs):
    seen=set()
    for i in inputs:
        p=Path(i).resolve()
        for f in ([p] if p.is_file() else sorted(p.rglob('manifest.json'))):
            if f not in seen:seen.add(f);yield f

def load(inputs,source):
    entries={};gaps=[];manifest_docs=[]
    for p in unique_paths(inputs):
        m=json.loads(p.read_text());assert m['schema']==1, f'{p}: unknown schema'
        if m['source_sha']!=source:raise ValueError(f'{p}: source {m["source_sha"]} differs from requested exact {source}')
        assert m['resolution']==[1280,720],f'{p}: bad native resolution'
        manifest_docs.append({'case':m['case'],'manifest':str(p),'renderer':m['renderer'],'phase':m['phase_requested'],'failure':m['failure']})
        for g in m['gaps']:gaps.append(dict(g,mode=m['case'],source_sha=source,renderer=m['renderer']))
        for r in m['screens']:
            img=(p.parent/r['file']).resolve();assert img.parent==p.parent.resolve(),f'Unsafe screenshot path {r["file"]}'
            assert r['source_sha']==source and r['renderer']==m['renderer'] and r['width']==1280 and r['height']==720,f'{img}: metadata mismatch'
            assert img.is_file() and sha(img)==r['sha256'],f'{img}: missing or changed PNG'
            with Image.open(img) as im:assert im.size==(1280,720) and im.format=='PNG',f'{img}: expected original native PNG'
            key=r['id']
            if key in entries and entries[key]['sha256']!=r['sha256']:raise ValueError(f'Duplicate different capture for {key}; select one manifest set')
            entries[key]=dict(r,_path=str(img),physical_light_units=m.get('physical_light_units',False),runtime_args=m.get('runtime_args',[]))
    return entries,gaps,manifest_docs

def card(canvas,xy,row,width=590):
    x,y=xy;d=ImageDraw.Draw(canvas);h=width*9//16
    d.rounded_rectangle((x,y,x+width+28,y+h+110),radius=10,fill=CARD,outline=(54,73,84),width=1)
    im=Image.open(row['_path']).convert('RGB');im.thumbnail((width,h),Image.Resampling.LANCZOS);canvas.paste(im,(x+14,y+14))
    yy=y+14+h+9;d.text((x+14,yy),f'{row["mode"].upper()}  /  {row["screen"].replace("-"," ").upper()}',font=font(18,BOLD),fill=CREAM)
    light_tag='physical units ON' if row.get('physical_light_units') else 'normalized units OFF'
    d.text((x+14,yy+25),f'{row["observed_state"]}  •  {row["renderer"]}  •  {light_tag}  •  {row["source_sha"][:10]}',font=font(11,MONO),fill=CYAN)
    context='READ-ONLY ENTITLEMENT DEMO' if 'entitlement demo' in row['fixture_context'] else ('STANDALONE CONTROL FIXTURE' if 'standalone' in row['actual_scene'].lower() else 'ACTUAL GAME UI')
    d.text((x+14,yy+45),context,font=font(12,BOLD),fill=ORANGE if 'DEMO' in context else MIST)
    note=' '.join(row.get('note','').split())
    line=textwrap.shorten(note,width=75,placeholder='…');d.text((x+14,yy+64),line,font=font(11),fill=MIST)

def board(dest,title,rows,source):
    cols=2;width=590;card_w=width+28;card_h=width*9//16+110;pad=18;head=94
    height=head+((len(rows)+cols-1)//cols)*(card_h+pad)+pad
    canvas=Image.new('RGB',(cols*card_w+(cols+1)*pad,height),INK);d=ImageDraw.Draw(canvas)
    d.rectangle((pad,19,pad+65,23),fill=ORANGE)
    d.text((pad,31),title,font=font(26,BOLD),fill=CREAM)
    d.text((pad,64),f'Native actual game framebuffer (not browser)  •  1280×720 originals  •  Gameplay source {source[:12]}  •  Reduced contact sheet',font=font(12,MONO),fill=MIST)
    for i,r in enumerate(rows):card(canvas,(pad+(i%cols)*(card_w+pad),head+(i//cols)*(card_h+pad)),r,width)
    canvas.save(dest,quality=91,subsampling=0)

def main():
    p=argparse.ArgumentParser();p.add_argument('inputs',nargs='+',help='manifest.json paths or capture directories');p.add_argument('--source-sha',required=True);p.add_argument('--out',required=True);p.add_argument('--strict',action='store_true');a=p.parse_args()
    if len(a.source_sha)!=40:raise ValueError('Specify complete gameplay source SHA')
    out=Path(a.out);out.mkdir(parents=True,exist_ok=True)
    entries,gaps,docs=load(a.inputs,a.source_sha)
    missing=[];status=[];grouped=defaultdict(list)
    for m,expected in EXPECTED.items():
        for screen in expected:
            key=f'{m}/{screen}';capt=entries.get(key);attempted=[g for g in gaps if g['mode']==m and g['screen']==screen]
            row={'mode':m,'screen':screen,'status':'captured' if capt else ('observed-gap' if attempted else 'not-yet-captured'),'file':capt['file'] if capt else '', 'renderer':capt['renderer'] if capt else '', 'observed_state':capt['observed_state'] if capt else '', 'fixture_context':capt['fixture_context'] if capt else '', 'why':attempted[-1]['why'] if attempted else ''}
            status.append(row)
            if capt:grouped[m].append(capt)
            else:missing.append(key)
    for key,r in entries.items():
        if r['screen'] not in EXPECTED.get(r['mode'],[]):grouped[r['mode']].append(r)
    for m,rows in grouped.items():
        for i in range(0,len(rows),6):board(out/f'{m}-{i//6+1:02d}.jpg',f'TIRE CHAOS  /  {m.upper()} SCREEN INVENTORY',rows[i:i+6],a.source_sha)
    summary_rows=[grouped[m][0] for m in (*MODES,'hub','garage') if grouped.get(m)]
    for i in range(0,len(summary_rows),6):board(out/f'overview-{i//6+1:02d}.jpg','TIRE CHAOS  /  SCREEN INVENTORY OVERVIEW',summary_rows[i:i+6],a.source_sha)
    with (out/'screen-index.csv').open('w',newline='') as f:w=csv.DictWriter(f,fieldnames=status[0].keys());w.writeheader();w.writerows(status)
    result={'source_sha':a.source_sha,'expected_screens':len(status),'captured_required':len(status)-len(missing),'missing_required':missing,'observed_gaps':gaps,'manifest_sources':docs,'complete':not missing,'images':[{k:v for k,v in x.items() if k!='_path'} for x in entries.values()]}
    (out/'coverage.json').write_text(json.dumps(result,indent=2));print(json.dumps({k:result[k] for k in ('source_sha','expected_screens','captured_required','missing_required','complete')},indent=2))
    if a.strict and missing:raise SystemExit(1)
if __name__=='__main__':main()
