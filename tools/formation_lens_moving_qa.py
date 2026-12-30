#!/usr/bin/env python3
"""Independent moving Formation route strict physical prefix gate."""
import argparse,json,pathlib
def read(p):
    rows=[json.loads(line) for line in p.read_text().splitlines()]
    assert rows[0]['kind']=='before' and rows[-1]['kind']=='end',str(p)
    return rows[0]['data'],[r['data'] for r in rows if r['kind']=='body'],[r['data'] for r in rows if r['kind']=='optics'],rows[-1]['data']
def main():
    p=argparse.ArgumentParser()
    for arm in ('stock','positive','negative','comfort'):
        p.add_argument('--'+arm,type=pathlib.Path,required=True)
    p.add_argument('--out',type=pathlib.Path,required=True);a=p.parse_args()
    w={arm:read(getattr(a,arm)) for arm in ('stock','positive','negative','comfort')}
    fails=[]
    def expect(ok,msg):
        if not ok:fails.append(msg)
    b0,phys0,_,end0=w['stock']
    stats={}
    for arm,(b,phys,optic,end) in w.items():
        expect(b['profile']==arm and end['profile']==arm and end['failures']==0,arm+': actual fixture pass')
        expect(all(b[k]==b0[k] for k in ('site','source_position','power','aim','actual_engine','save_before')),arm+': actual source launch parity')
        expect([r['frame'] for r in phys]==list(range(len(phys))) and all(r['time_scale']==1 and not r['paused'] for r in phys),arm+': actual contiguous one-x')
        expect(phys==phys0,arm+': actual strict complete physical horizon equality')
        expect(end['horizon']==end0['horizon'] and end['actual_natural_result']==end0['actual_natural_result'] and end['natural_terminal_qualified'] is False and end['raster_qualified'] is False,arm+': exact scope')
        expect(bool(optic) and all(o['manual']==7 for o in optic),arm+': real optical readback + Formation')
        if arm=='positive':
            valid=[o for o in optic if o['adaptation'].get('valid')]
            detail=[o for o in valid if not o['lens']['deep'] and o['lens']['focal_mm']>=50 and o['lens']['aperture_f']<7 and o['framing']['all_corners']]
            expect(bool(valid) and all(o['framing']['all_corners'] for o in valid) and bool(detail),arm+': actual moving fitted telephoto')
        else:
            expect(all(not o['adaptation'] and o['lens']['profile']=='FORMATION_DRONE' and o['lens']['deep'] and o['lens']['target_focal_mm']==28 for o in optic),arm+': original optics targets')
        first=next((i for i,(l,r) in enumerate(zip(phys0,phys)) if l!=r),None)
        stats[arm]={'body_rows':len(phys),'optical_samples':len(optic),'first_difference_index':first,'end':end}
    report={'passed':not fails,'failures':fails,'stats':stats,'scope':'actual moving 1200-solver-tick horizon or earlier real RESULTS; no full terminal/retry, raster or hardware qualification','camera_pose_exact_claim':False,'original_ready_fixed_pose_gate_unchanged':True}
    a.out.write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2));return int(bool(fails))
if __name__=='__main__':raise SystemExit(main())
