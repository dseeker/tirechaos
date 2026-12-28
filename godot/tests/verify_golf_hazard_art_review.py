#!/usr/bin/env python3
"""Actual Golf hazard art: strict three-way course/physics/record/frame parity."""
from pathlib import Path
import argparse
import hashlib
import json
from verify_golf_country_club_review import require_review, require_course


def main():
    p=argparse.ArgumentParser(description=__doc__)
    for arm in ('off','on','negative'):
        for kind in ('review','course','record','render','frames'):
            p.add_argument(f'--{kind}-{arm}',type=Path,required=True)
    a=p.parse_args()
    hashes=[]; metadata=[]; images=[]
    for arm in ('off','on','negative'):
        actual=require_review(getattr(a,f'review_{arm}'),81)
        rows,records=require_course(getattr(a,f'course_{arm}'))
        save=getattr(a,f'record_{arm}').read_bytes()
        hashes.append([hashlib.sha256(actual.encode()).hexdigest(),hashlib.sha256('\n'.join(rows).encode()).hexdigest(),hashlib.sha256(save).hexdigest()])
        path=getattr(a,f'render_{arm}'); log=path.read_text()
        if 'SCRIPT ERROR' in log or 'SHADER ERROR' in log or 'err=0' not in log:
            raise ValueError(f'actual renderer problem: {path}')
        meta=[line for line in log.splitlines() if line.startswith('ACTUAL GOLF CAPTURE ')]
        if len(meta)!=4:raise ValueError(f'expected actual four matched frames: {path}')
        metadata.append(meta)
        folder=getattr(a,f'frames_{arm}')
        ims={f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in folder.glob('*.png')}
        if len(ims)!=4:raise ValueError(f'expected four actual PNGs: {folder}')
        images.append(ims)
    if not hashes[0]==hashes[1]==hashes[2]:raise ValueError('actual physics/course/record changed')
    if not metadata[0]==metadata[1]==metadata[2]:raise ValueError('actual camera and physical render capture state changed')
    if images[0]!=images[2]:raise ValueError('forced negative pixel bytes differ from baseline')
    if any(images[0][name]==h for name,h in images[1].items()):raise ValueError('active frame failed to change')
    print(json.dumps({'result':'GREEN','physics':hashes[0][0],'all_18_results':hashes[0][1],'record':hashes[0][2], 'actual_frame_sha256':dict(zip(('off','on','negative'),images)), 'score':records[-1]['score'],'strokes':records[-1]['total_strokes'],'greens':sum(row['reached'] for row in records)},indent=2))

if __name__=='__main__':main()
