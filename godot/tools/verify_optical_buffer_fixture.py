#!/usr/bin/env python3
"""Independent real buffer correlation, actual two source textures."""
import pathlib,sys,json,math
from PIL import Image,ImageChops,ImageStat,ImageFilter
root=pathlib.Path(sys.argv[1]);summary={}
def mad(a,b,roi):return sum(ImageStat.Stat(ImageChops.difference(a.crop(roi),b.crop(roi))).mean)/3.
def hp(im,roi):
 a=im.crop(roi).convert('L');b=a.filter(ImageFilter.GaussianBlur(2.0))
 return [float(x)-float(y) for x,y in zip(a.getdata(),b.getdata())]
def corr(a,b):
 ma=sum(a)/len(a);mb=sum(b)/len(b);da=[x-ma for x in a];db=[x-mb for x in b]
 d=math.sqrt(sum(x*x for x in da)*sum(x*x for x in db))
 return sum(x*y for x,y in zip(da,db))/d if d>1e-8 else 0
for kind in ('brook','pond'):
 p=root/kind;images=[Image.open(p/f'phase_{i}.png').convert('RGB') for i in range(6)]
 w,h=images[0].size
 assert all(im.size==(w,h) for im in images)
 roi=(int(w*.34),int(h*.36),int(w*.66),int(h*.64))
 q=[hp(im,roi) for im in images]
 summary[kind]={'size':[w,h],'sediment_visible_bed_corr':corr(q[0],q[1]),'grass_visible_bed_corr':corr(q[2],q[3]),'visible_ground_change_MAD':mad(images[0],images[2],roi),'bare_ground_change_MAD':mad(images[1],images[3],roi),'sediment_water_layer_MAD':mad(images[0],images[1],roi),'grass_water_layer_MAD':mad(images[2],images[3],roi),'oblique_water_layer_MAD':mad(images[4],images[5],roi)}
 r=summary[kind]
 assert min(r['sediment_visible_bed_corr'],r['grass_visible_bed_corr'])>=.15,r
 assert r['bare_ground_change_MAD']>=8 and r['visible_ground_change_MAD']>=3,r
 assert min(r['sediment_water_layer_MAD'],r['grass_water_layer_MAD'],r['oblique_water_layer_MAD'])>=2.,r
(root/'independent-optics.json').write_text(json.dumps(summary,indent=2));print(json.dumps(summary,indent=2))
