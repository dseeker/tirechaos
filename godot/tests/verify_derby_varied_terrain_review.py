#!/usr/bin/env python3
"""Strict actual Derby active route and known published off/negative parity."""
from pathlib import Path
import argparse
import hashlib
import json


def require(path: Path, summary: str) -> str:
    text=path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or summary not in text:
        raise ValueError(f'actual test did not pass: {path}')
    return text


def result_lines(path: Path) -> list[str]:
    text=require(path,'LONG TRIALS QA 65 assertions, 0 failures')
    rows=[line for line in text.splitlines() if line.startswith('LONG TRIAL RESULT ')]
    if len(rows)!=7 or sum(json.loads(x[x.index('{'):])['success'] for x in rows)!=6:
        raise ValueError(f'expected original six actual natural successes and one genuine safety stop: {path}')
    return rows


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ('published-long','off-long','negative-long','active-review','active-record','off-record','negative-record'):
        p.add_argument('--'+key,type=Path,required=True)
    p.add_argument('--active-record-before-sha256',required=True)
    for arm in ('off','on','negative'):
        p.add_argument('--'+arm+'-render',type=Path,required=True)
        p.add_argument('--'+arm+'-frames',type=Path,required=True)
    a=p.parse_args()
    all_rows=[result_lines(x) for x in (a.published_long,a.off_long,a.negative_long)]
    if not all_rows[0]==all_rows[1]==all_rows[2]:raise ValueError('published/default/negative actual route results differ')
    if a.off_record.read_bytes()!=a.negative_record.read_bytes():raise ValueError('normal record bytes differ with force-negative')
    rec=hashlib.sha256(a.active_record.read_bytes()).hexdigest()
    if rec!=a.active_record_before_sha256:raise ValueError('active experimental run changed prior normal record')
    text=require(a.active_review,'DERBY VARIED TERRAIN REVIEW 41 assertions, 0 failures')
    outcomes=[json.loads(line[len('DERBY REVIEW ACTUAL '):]) for line in text.splitlines() if line.startswith('DERBY REVIEW ACTUAL ')]
    if len(outcomes)!=5 or sum(x['result']['success'] for x in outcomes)!=4 or not outcomes[-1]['result']['safety_stop']:raise ValueError('actual active natural routes or genuine safety stop missing')
    captures=[]; images=[]
    for arm in ('off','on','negative'):
        log=getattr(a,arm+'_render').read_text();rows=[x for x in log.splitlines() if x.startswith('DERBY CAPTURE ')]
        if 'SCRIPT ERROR' in log or 'SHADER ERROR' in log or len(rows)!=4 or not all('save=0' in x for x in rows):raise ValueError(f'actual rendered frames failed {arm}')
        captures.append(rows)
        im={f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in getattr(a,arm+'_frames').glob('*.png')}
        if len(im)!=4:raise ValueError(f'expected four actual rendered frame files {arm}')
        images.append(im)
    if captures[0]!=captures[2] or images[0]!=images[2]:raise ValueError('force-negative actual default render identity not preserved')
    if images[0]==images[1]:raise ValueError('active frame gate failed to change')
    print(json.dumps({'result':'GREEN','published_default_negative_results_sha256':hashlib.sha256('\n'.join(all_rows[0]).encode()).hexdigest(),'default_negative_record_sha256':hashlib.sha256(a.off_record.read_bytes()).hexdigest(),'active_prior_record_sha256':rec,'active_results':[dict(setup=x['setup'],result=x['result'],contact_frames=x['contact_frames'],max_lateral=x['max_lateral'],longest_no_contact_s=x['longest_no_contact_s']) for x in outcomes],'frame_sha256':dict(zip(('off','on','negative'),images))},indent=2))

if __name__=='__main__':main()
