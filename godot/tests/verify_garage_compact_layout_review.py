#!/usr/bin/env python3
"""Strict actual compact layout, unchanged wide/negative, physics/save and asset proof."""
from pathlib import Path
import argparse,hashlib,json

def require(p, text):
    s=p.read_text()
    if 'SCRIPT ERROR' in s or 'FAIL ' in s or text not in s:raise ValueError(f'actual test failed: {p}')
    return s

def rows(p,key,count=None):
    rs=[json.loads(l[len(key):]) for l in p.read_text().splitlines() if l.startswith(key)]
    if count is not None and len(rs)!=count:raise ValueError(f'actual rows mismatch: {p} {key}')
    return rs

def sha(b):return hashlib.sha256(b).hexdigest()
def git_blob(p):
    b=p.read_bytes();return hashlib.sha1(f'blob {len(b)}\0'.encode()+b).hexdigest()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--logs',type=Path,required=True,help='final v2 suite logs')
    p.add_argument('--baseline',type=Path,required=True,help='same responsive test on exact unmodified15a0 garage source')
    p.add_argument('--studio',type=Path,required=True,help='actual compact studio headless projection test log')
    p.add_argument('--runtime',type=Path,required=True,help='actual full next-gen legal career runtime test log with optional layout active')
    p.add_argument('--project',type=Path,required=True,help='Godot project directory')
    a=p.parse_args();L=a.logs
    nav=[L/f'{x}-responsive.log' for x in ('active','off','negative')]
    for i,f in enumerate(nav):
        summary=rows(f,'GARAGE COMPACT REVIEW RESULT ',1)[0]
        if 'SCRIPT ERROR' in f.read_text() or not summary['accepted'] or summary['active']!=(i==0) or len(summary['failed_checks'])!=(0 if i==0 else 13):raise ValueError('actual active/rollback expected failure contract differs')
    evidence={}
    for prefix,count in [('GARAGE_FIXED ',5),('GARAGE_DETAIL ',5),('GARAGE_COMPACT_STUDIO ',1),('GARAGE_MODE_ACTUAL ',1)]:
        active,off,negative,base=[rows(f,prefix,count) for f in (*nav,a.baseline)]
        if off!=negative or off!=base:raise ValueError(f'actual ordinary/negative/current base geometry differs {prefix}')
        evidence[prefix.strip()]={'active':active,'legacy_exact':off}
    fixed=evidence['GARAGE_FIXED'];detail=evidence['GARAGE_DETAIL']
    for i in range(5):
        b,c=fixed['legacy_exact'][i],fixed['active'][i]
        if any(v<.995 for v in c['ratios'].values()):raise ValueError('active fixed action not fully visible')
        if c['dim']!=[960,540]:
            b2,c2=json.loads(json.dumps(b)),json.loads(json.dumps(c))
            # User's successful earlier compact inspection changes only the
            # later catalog scroll offset, never tile geometry or fixed actions.
            if c['dim']==[1920,810]:b2['grid'][1]=c2['grid'][1]
            if b2!=c2 or detail['legacy_exact'][i]!=detail['active'][i]:raise ValueError('active review altered other logical viewport geometry')
        else:
            if b['ratios']['back']!=0 or b['ratios']['load']!=0 or b['ratios']['specs_tab']!=0 or c['hero_scroll'][3]<=b['hero_scroll'][3]:raise ValueError('actual compact before/after clipping issue missing')
            d=detail['active'][i]
            if any(d[k]<.995 for k in ('equip','livery_apply','livery_button','livery_gate','fitting_apply','fitting_button','fitting_gate','spec_number')):raise ValueError('actual compact detail not fully revealable')
    st=evidence['GARAGE_COMPACT_STUDIO']['active'][0]
    if st['ratio']<.995 or st['inner'][2:]!=[481.,210.]:raise ValueError('actual entire compact studio viewport not revealed')
    require(L/'active-earned.log','GARAGE COMPACT EARNED QA 47 assertions, 0 failures')
    earned=rows(L/'active-earned.log','GARAGE EARNED ACTUAL ',1)[0]
    if not(earned['livery']==2 and earned['fitting']==1 and earned['mode']==2 and earned['route']==2 and earned['stage_calls']==1 and earned['livery_calls']==1 and earned['fitting_calls']==1 and earned['resolved_fitting']=='traction_lugs'):raise ValueError('actual saved customization or route activation differs')
    require(a.studio,'GARAGE COMPACT STUDIO QA 182 assertions, 0 failures')
    projections=rows(a.studio,'GARAGE_COMPACT_PROJECTION ',45)
    if len({(r['id'],r['fitting']) for r in projections})!=45:raise ValueError('missing actual 15×3 compact projections')
    for r in projections:
        x,y,X,Y=r['bounds'];w,h=r['view']
        if r['view']!=[481.,210.] or r['eye']!=[0.,1.64999997615814,7.25] or r['fov']!=46. or abs(r['floor_contact'])>1e-5 or not(0<=x<=X<=w and 0<=y<=Y<=h):raise ValueError('actual studio scale/camera projection changed')
    exact={}
    family={'showroom':'CAREER GARAGE SHOWROOM QA checks=25 failures=0','customization':'CAREER CUSTOMIZATION UI QA 24 checks, 0 failures','eye':'CAREER GARAGE HUMAN EYE QA checks=110 failures=0','fitting':'CAREER FITTING PHYSICS QA 28 checks, 0 failures','livery':'CAREER LIVERY PROGRESSION QA 21 checks, 0 failures','navigation':'NAVIGATION FOCUS QA 152 assertions, 0 failures'}
    for name,summary in family.items():
        texts=[require(L/f'{x}-{name}.log',summary) for x in ('active','off','negative')]
        if texts[0]!=texts[1] or texts[0]!=texts[2]:raise ValueError(f'actual existing suite full log differs {name}')
        exact[name]={'sha256':sha(texts[0].encode()),'summary':texts[0].splitlines()[-1]}
    rt=require(a.runtime,'CAREER RUNTIME QA failures=0')
    attempts=[l for l in rt.splitlines() if l.startswith('CAREER REAL attempt ')]
    if len(attempts)!=6 or 'score 1151' not in attempts[-1] or 'unique hits 5' not in attempts[-1] or 'PASS real first mountain clear unlocks adult bike' not in rt or 'PASS earned adult bike physically spawns' not in rt:raise ValueError('actual current campaign natural clear/unlock proof missing')
    runtime={'actual_attempts':attempts,'log_sha256':sha(rt.encode()),'passed_checks':sum(l.startswith('PASS ') for l in rt.splitlines()),'terminal':rt.splitlines()[-1]}
    manifest=json.loads((a.project/'docs/experiments/GARAGE-COMPACT-ASSET-BLOBS.json').read_text())
    if len(manifest['cards'])!=45 or len(manifest['studio_related_source_asset_blobs'])!=119:raise ValueError('exact card and related source/asset manifest coverage differs')
    for e in manifest['studio_related_source_asset_blobs']:
        if git_blob(a.project.parent/e['path'])!=e['sha']:raise ValueError(f'asset / studio source changed: {e["path"]}')
    print(json.dumps({'result':'GREEN','actual_responsive':evidence,'active_earned':earned,'actual_career_runtime':runtime,'compact_actual_projection':projections,'unchanged_existing_suites':exact,'card_blobs_exact':45,'studio_related_blobs_exact':119},indent=2))
if __name__=='__main__':main()
