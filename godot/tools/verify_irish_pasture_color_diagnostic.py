#!/usr/bin/env python3
"""Actual same-camera grass-layer isolation. No gameplay screenshot substitution."""
import pathlib,sys,json,statistics,colorsys
from PIL import Image,ImageChops
root=pathlib.Path(sys.argv[1]);out={}
def pct(a,q):a=sorted(a);return a[round(q*(len(a)-1))]
def region(img,box):
 w,h=img.size
 crop=img.crop(tuple(round(a*b) for a,b in zip(box,[w,h,w,h])))
 rgb=[p for p in crop.getdata() if p[1]>p[0]*1.05 and p[1]>p[2]*1.10]
 hs=[colorsys.rgb_to_hsv(*(v/255 for v in p)) for p in rgb]
 y=[.2126*r+.7152*g+.0722*b for r,g,b in rgb]
 return {'rgb_median':[statistics.median(c) for c in zip(*rgb)],'hue_median':statistics.median(x[0] for x in hs),'saturation_median':statistics.median(x[1] for x in hs),'luma_p10_p50_p90':[pct(y,q) for q in [.1,.5,.9]],'count':len(rgb)}
for arm in ['stock','film']:
 p=root/arm;r=json.loads((p/'receipt.json').read_text());assert r['diagnostic_only'] and r['failures']==0 and r['actual_film']==(arm=='film')
 rows={}
 for name in ['01-all-vegetation','02-exclude-only-opengrass','03-ground-material-only','04-restored-all']:
  im=Image.open(p/(name+'.png')).convert('RGB')
  rows[name]={'near_dense':region(im,(.04,.49,.43,.96)),'mid_ground':region(im,(.52,.32,.82,.59))}
 out[arm]={'source':r,'actual_regions':rows}
print(json.dumps(out,indent=2))
