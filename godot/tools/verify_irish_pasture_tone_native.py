#!/usr/bin/env python3
"""Actual same-pose native pasture tone comparison, no simulated or retouched pixels."""
import pathlib,sys,json,colorsys,statistics
from PIL import Image,ImageChops,ImageStat
root=pathlib.Path(sys.argv[1]);arms=['stock','warm','neutral','turf','combined','negative'];out={};errors=[]
def ck(ok,msg):
 if not ok:errors.append(msg)
def pct(a,q):a=sorted(a);return a[round(q*(len(a)-1))]
def region(img,box):
 w,h=img.size
 crop=img.crop(tuple(round(a*b) for a,b in zip(box,[w,h,w,h])))
 rgb=[p for p in crop.getdata() if p[1]>p[0]*1.05 and p[1]>p[2]*1.10]
 hs=[colorsys.rgb_to_hsv(*(v/255 for v in p)) for p in rgb];y=[.2126*r+.7152*g+.0722*b for r,g,b in rgb]
 return {'rgb_median':[statistics.median(c) for c in zip(*rgb)],'hue_median':statistics.median(x[0] for x in hs),'saturation_median':statistics.median(x[1] for x in hs),'luma_p10_p50_p90':[pct(y,q) for q in [.1,.5,.9]],'count':len(rgb)}
names=['01-all-vegetation','02-exclude-only-opengrass','03-ground-material-only','04-restored-all']
rows={a:json.loads((root/a/'receipt.json').read_text()) for a in arms}
for a,r in rows.items():
 ck(r['arm']==a and r['diagnostic_only'] and r['failures']==0 and r['renderer']=='forward_plus','actual source '+a)
 for k in ('camera','physical_colliders','atlas_sha','tire_position','save'):ck(r[k]==rows['stock'][k],a+' exact '+k)
 for k,x in [('actual_film',a in ('warm','neutral','turf','combined')),('actual_neutral',a in ('neutral','turf','combined')),('actual_turf',a in ('turf','combined'))]:ck(r[k]==x,a+' actual '+k)
 out[a]={'source':r,'actual_regions':{}}
 for name in names:
  im=Image.open(root/a/(name+'.png')).convert('RGB')
  out[a]['actual_regions'][name]={'near_dense':region(im,(.04,.49,.43,.96)),'mid_ground':region(im,(.52,.32,.82,.59))}
for name in names:
 aa=Image.open(root/'stock'/(name+'.png')).convert('RGB');bb=Image.open(root/'negative'/(name+'.png')).convert('RGB')
 ck(ImageChops.difference(aa,bb).getbbox() is None,'actual stock explicit negative pixels '+name)
k='03-ground-material-only';r='near_dense'
warm=out['warm']['actual_regions'][k][r];neutral=out['neutral']['actual_regions'][k][r];turf=out['turf']['actual_regions'][k][r]
ck(neutral['hue_median']>warm['hue_median'] and neutral['saturation_median']<warm['saturation_median'],'neutral correction reverses measured yellow/saturation artifact')
ck(turf['hue_median']>neutral['hue_median'],'actual dry turf moves greenward, no blanket post tint')
ck(out['turf']['source']['lighting']==out['combined']['source']['lighting'],'leaf treatment has no lighting change')
print(json.dumps({'strict_source_raster_pass':not errors,'errors':errors,'arms':out,'editorial_pass':False,'physical_gpu_qualified':False},indent=2));sys.exit(bool(errors))
