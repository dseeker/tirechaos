#!/usr/bin/env python3
"""Strict actual Speed layout/launch/normal records and released route parity."""
from pathlib import Path
import argparse
import hashlib
import json


def require(path: Path, summary: str) -> str:
    text=path.read_text()
    if 'SCRIPT ERROR' in text or 'FAIL ' in text or summary not in text:raise ValueError(f'actual test failed: {path}')
    return text


def result_lines(path: Path) -> list[str]:
    text=require(path,'LONG TRIALS QA 65 assertions, 0 failures')
    rows=[line for line in text.splitlines() if line.startswith('LONG TRIAL RESULT ')]
    if len(rows)!=7 or sum(json.loads(x[x.index('{'):])['success'] for x in rows)!=6:raise ValueError(f'expected original six actual natural successes and one genuine safety stop: {path}')
    return rows


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ('published-long','off-long','negative-long','active-review','off-layout','negative-layout','active-record','off-record','negative-record'):
        p.add_argument('--'+key,type=Path,required=True)
    p.add_argument('--active-record-before-sha256',required=True)
    a=p.parse_args()
    all_rows=[result_lines(x) for x in (a.published_long,a.off_long,a.negative_long)]
    if not all_rows[0]==all_rows[1]==all_rows[2]:raise ValueError('published/default/negative actual route results differ')
    if a.off_record.read_bytes()!=a.negative_record.read_bytes():raise ValueError('normal record bytes differ with force-negative')
    record=hashlib.sha256(a.active_record.read_bytes()).hexdigest()
    if record!=a.active_record_before_sha256:raise ValueError('active experimental run changed prior normal record')
    texts=[require(a.active_review,'SPEED INTENT REVIEW 96 assertions, 0 failures'),require(a.off_layout,'SPEED INTENT LAYOUT 19 assertions, 0 failures'),require(a.negative_layout,'SPEED INTENT LAYOUT 19 assertions, 0 failures')]
    common=[[s for s in t.splitlines() if s.startswith('SPEED_LAYOUT_COMMON ')] for t in texts]
    if any(len(x)!=3 for x in common) or not common[0]==common[1]==common[2]:raise ValueError('actual physical collision tile hashes or subsequent gates changed')
    gates=[[json.loads(s[len('SPEED_LAYOUT_FIRST '):]) for s in t.splitlines() if s.startswith('SPEED_LAYOUT_FIRST ')] for t in texts]
    def fingerprint(g):return {k:v for k,v in g.items() if k!='camera_right'}
    if any(len(x)!=3 for x in gates) or [fingerprint(g) for g in gates[1]]!=[fingerprint(g) for g in gates[2]]:raise ValueError('off and negative first gate visible/score geometry differ')
    if any(not x['active'] or x['posts']!=2 or x['bar']!=1 or x['label']!=1 or x['camera_right'][2]<.5 for x in gates[0]):raise ValueError('active visible gate or camera direction invalid')
    actual=[json.loads(line[len('SPEED_INTENT_ACTUAL '):]) for line in texts[0].splitlines() if line.startswith('SPEED_INTENT_ACTUAL ')]
    if len(actual)!=11 or sum(x['result']['success'] for x in actual)!=4:raise ValueError('expected four complete actual courses and seven misses')
    if any(not x['result']['recordless'] or x['result']['launch_gate']['accepted']!=x['result']['success'] or abs(x['result']['launch_gate']['crossing'][0]-12.0)>1e-5 for x in actual):raise ValueError('actual recordless swept plane evidence invalid')
    if any(x['result']['points']!=0 or x['result']['checkpoints']!=0 or x['result']['reason']!='MISSED CHECKPOINT' for x in actual if not x['result']['success']):raise ValueError('actual misses incorrectly scored or skipped plane')
    print(json.dumps({'result':'GREEN','published_default_negative_results_sha256':hashlib.sha256('\n'.join(all_rows[0]).encode()).hexdigest(),'default_negative_record_sha256':hashlib.sha256(a.off_record.read_bytes()).hexdigest(),'active_prior_record_sha256':record,'common_physical_and_later_gate_sha256':hashlib.sha256('\n'.join(common[0]).encode()).hexdigest(),'actual_11_launch_results':actual,'source_visible_gate_layout':gates},indent=2))

if __name__=='__main__':main()
