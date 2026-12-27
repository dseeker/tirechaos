from pathlib import Path
import json,sys,hashlib
from PIL import Image,ImageDraw,ImageFont,ImageStat
p=Path(sys.argv[1]);d=json.loads((p/'ramp-motion-trace.json').read_text());rows=d['rows'];air=d['air_rows']
assert d['actual_single_solver_diagnostic'] and d['fps']==30 and len(rows)==90 and len(air)>5
def spread(seq,key):
    vals=[r[key][1] for r in seq];return max(vals)-min(vals)
body=spread(air,'tire'); locked=spread(air,'locked'); low=spread(air,'skate')
assert body>.3 and abs(body-locked)<.002 and low<body*.85,(body,locked,low)
assert all(r['sphere_safe'] and r['framed'] for r in rows)
out=p/'composite';out.mkdir()
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',23)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
for i,r in enumerate(rows):
    ims=[]
    for arm in ['locked','skate']:
        file=p/f'{arm}_{i:04d}.png'
        assert hashlib.sha256(file.read_bytes()).hexdigest()==r[arm+'_sha']
        im=Image.open(file).convert('RGB');im.thumbnail((640,360));ims.append(im)
    # Detect overexposed diagnostic rather than falsely presenting it.
    assert 15<sum(ImageStat.Stat(ims[1]).mean)/3<240
    frame=Image.new('RGB',(1280,720),'#10181f');draw=ImageDraw.Draw(frame)
    draw.text((20,30),'ONE ACTUAL JOLT RAMP RUN • TWO LIVE CAMERAS • 3.45 m REVIEW',font=font,fill='white')
    draw.text((20,112),'LOCKED TO TIRE (diagnostic comparator)',font=font,fill='white')
    draw.text((660,112),'INDEPENDENT SKATE CAMERA',font=font,fill='white')
    frame.paste(ims[0],(0,160));frame.paste(ims[1],(640,160))
    draw.text((20,540),f"Locked camera eye: {r['locked_eye_m']:.2f} m above floor",font=small,fill='white')
    draw.text((660,540),f"Skate camera eye: {r['skate_eye_m']:.2f} m above floor",font=small,fill='white')
    draw.text((20,584),f"Same tire height: {r['tire'][1]:.2f} m  |  actual tire vertical speed: {r['velocity'][1]:+.2f} m/s  |  airborne clearance: {r['clearance_m']:.2f} m",font=small,fill='white')
    draw.text((20,626),f"Measured airborne vertical travel: tire/locked camera {body:.2f} m  |  independent Skate camera {low:.2f} m",font=small,fill='white')
    frame.save(out/f'frame_{i:04d}.png')
summary={'actual_single_simulation':True,'frames':90,'airborne_samples':len(air),'tire_vertical_m':body,'locked_camera_vertical_m':locked,'independent_camera_vertical_m':low}
(p/'ramp-motion-review.json').write_text(json.dumps(summary,indent=2));print(summary)
