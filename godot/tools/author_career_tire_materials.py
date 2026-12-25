"""Generate original next-gen career ladder patterns, not active gameplay.
No copied commercial tread patterns or logos. Color/roughness/scan microdetail
may be paired with the existing CC0 Poly Haven Old Tyre atlas in the preview.
Requires numpy, scipy, Pillow. Run from any path.
"""
from pathlib import Path
import math,json
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/career_tires'
D=json.loads((OUT/'reference_profiles.json').read_text())
W=1536;TILE=256;GUTTER=8;H=TILE-2*GUTTER
U,V=np.meshgrid((np.arange(W)+.5)/W,(np.arange(H)+.5)/H);Y=V-.5;A=np.abs(Y)
def phase(x):return x%1
def dist(x):return np.abs(phase(x+.5)-.5)
def cut(x,width):return dist(x)<width
def channel(y,c,w):return np.abs(y-c)<w
def mask_height(mask,px=1.6):
    q=np.concatenate([mask,mask,mask],axis=1)
    s=(ndimage.distance_transform_edt(q)-ndimage.distance_transform_edt(~q))[:,W:2*W]
    h=np.clip(.5+s/(2*px),0,1).astype(np.float32)
    return ndimage.gaussian_filter(h,(.35,.4),mode=('nearest','wrap'))
def tread(k):
    k=[1,2,0,3,4,5,6,7,11,10,8,9,12,13,14][k]
    if k==0: # Utility ribbed tire, widely spaced longitudinal ribs.
        grooves=channel(Y,-.25,.04)|channel(Y,0,.032)|channel(Y,.25,.04)
        shoulder=(A>.39)&cut(U*23+Y*1.6,.075)
        h=mask_height(~(grooves|shoulder),2.1)
    elif k==1: # Child tire, short alternating diamond knobs with small center blocks.
        lane=np.floor(V*5)
        off=dist(U*43+lane*.5)
        cross=np.abs(phase(V*5)-.5)
        h=mask_height((off+cross*.54)<.46,1.8)
    elif k==2: # Adult gravel/touring, fast center strip with chevron outer blocks.
        shoulder=(A>.13)&cut(U*65+A*2.9+(Y>0)*.35,.11)
        channels=channel(Y,-.16,.016)|channel(Y,.16,.016)
        siping=(A<.15)&cut(U*88+Y*.64,.034)
        h=mask_height(~(shoulder|channels|siping),1.6)
    elif k==3: # Curved sport motorcycle tire, diagonal swept water grooves.
        diag=cut(U*28+np.sin(A*3.4)*1.48+(Y>0)*.06,.105)&(A>.07)
        h=mask_height(~diag,1.9)
    elif k==4: # Compact car, continuous circumferential channels + modest shoulders.
        long=channel(Y,-.225,.029)|channel(Y,0,.025)|channel(Y,.225,.029)
        rows=np.floor(V*4)
        cuts=cut(U*52+rows*.43+Y*1.1,.10)&(A>.08)
        h=mask_height(~(long|cuts),1.55)
    elif k==5: # Luxury asymmetric high performance tread; staggered broad ribs.
        long=channel(Y,-.31,.025)|channel(Y,-.095,.030)|channel(Y,.118,.026)|channel(Y,.335,.021)
        block=cut(U*45+Y*1.65+np.floor((V+.03)*5)*.37,.085)&((Y<-.11)|(Y>.18))
        fine=cut(U*76+Y*3.5,.034)&(Y>.06)&(Y<.17)
        h=mask_height(~(long|block|fine),1.4)
    elif k==6: # SUV deep robust all-terrain polygonal blocks.
        lane=np.floor(V*5)
        phi=dist(U*31+lane*.48+Y*1.7)
        z=np.abs(phase(V*5)-.5)
        h=mask_height((phi<.39)&(z<.42)&(phi+z*.45<.54),1.7)
    elif k==7: # Pneumatic industrial forklift, solid wide tread blocks / channels.
        lane=np.floor(V*3)
        cuts=cut(U*28+lane*.48+Y*1.30,.15)
        long=channel(Y,-.18,.026)|channel(Y,.18,.026)
        h=mask_height(~(cuts|long),2.0)
    elif k==8: # Classic self-cleaning agricultural R1-inspired bars, open center.
        p=phase(U*17+A*1.52+(Y>0)*.5)
        bars=(p>.13)&(p<.72)&(A>.047)
        h=mask_height(bars,2.1)
    elif k==10: # Long-haul truck highway ribs.
        long=channel(Y,-.30,.025)|channel(Y,-.10,.026)|channel(Y,.10,.026)|channel(Y,.30,.025)
        sipes=(A>.31)&cut(U*70+Y*1.35,.055)
        h=mask_height(~(long|sipes),1.9)
    elif k==11: # Compact construction skid steer: staggered slant bars.
        p=phase(U*23+Y*1.35+np.floor(V*3)*.37)
        h=mask_height((p>.12)&(p<.76)&(np.abs(phase(V*3)-.5)<.44),2.2)
    elif k==12: # Quarry loader, robust wide rock bars with open square shoulders.
        p=phase(U*18+np.abs(Y)*.85+(Y>0)*.5)
        h=mask_height((p>.12)&(p<.82)&(A>.031),2.1)
    elif k==13: # Mining haul radial, four staggered massive block lanes.
        lane=np.floor(V*4); z=np.abs(phase(V*4)-.5); x=dist(U*21+lane*.48+Y*.88)
        h=mask_height((x<.40)&(z<.45)&(x+z*.48<.59),2.25)
    elif k==14: # Ultra haul radial, thick center ribs plus deep interrupted shoulders.
        p=phase(U*19+A*1.1+(Y>0)*.48)
        h=mask_height(((p>.09)&(p<.83)&(A>.16))|((A<.12)&~cut(U*38+A*.3,.085)),2.3)
    else: # Monumental flotation tire with broad swept monster racing paddles.
        p=phase(U*20+A*1.85+(Y>0)*.42)
        bars=(p>.12)&(p<.70)&(A>.035)
        center=(A<.055)&(phase(U*40)>.18)&(phase(U*40)<.66)
        h=mask_height(bars|center,2.3)
    edge=np.clip((.5-A)/.018,0,1).astype(np.float32)
    return 1-(1-h)*edge
def sidewall(k,s):
    mask=Image.new('L',(W,H))
    main=ImageFont.truetype(str(ROOT/'assets/fonts/BebasNeue-Regular.ttf'),45 if k not in [0,1] else 38)
    small=ImageFont.truetype(str(ROOT/'assets/fonts/BebasNeue-Regular.ttf'),30)
    brand=ImageFont.truetype(str(ROOT/'assets/fonts/BebasNeue-Regular.ttf'),32)
    def stamp(cx,cy,text,font):
        ink=Image.new('L',(660,95));draw=ImageDraw.Draw(ink);bbox=draw.textbbox((0,0),text,font=font)
        draw.text(((660-(bbox[2]-bbox[0]))*.5-bbox[0],(95-(bbox[3]-bbox[1]))*.5-bbox[1]),text,font=font,fill=255)
        ink=ink.transpose(Image.Transpose.FLIP_TOP_BOTTOM).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        mask.paste(ink,(int(cx-330),int(cy-47)),ink)
    stamp(W*.25,H*.63,s['name'].upper(),main)
    stamp(W*.25,H*.42,s['size'],small)
    stamp(W*.75,H*.63,'TIRE CHAOS',brand)
    stamp(W*.75,H*.42,['CITY','TOURING','UTILITY','RADIALLY CURED','COMPACT','PERFORMANCE','ALL TERRAIN','INDUSTRIAL','CONSTRUCTION','LINE HAUL','FIELD GRIP','COMPETITION','QUARRY','MINE HAUL','ULTRA HAUL'][k],small)
    marks=ndimage.gaussian_filter(np.asarray(mask,dtype=np.float32)/255,.78,mode=('nearest','wrap'))
    n=[115,142,68,100,86,114,64,48,54,76,30,36,32,28,34][k]
    amount=[.23,.22,.40,.21,.27,.25,.65,.82,.84,.60,.75,.91,.84,.88,.92][k]
    rib=amount*(.61+.39*np.cos(U*2*math.pi*n))*np.exp(-((V-.84)/.077)**4)
    rings=.40*np.exp(-((V-.28)/.016)**2)+.55*np.exp(-((V-.91)/.013)**2)
    height=(.00030 if k in [0,1] else .00048 if k<7 else .0012)*marks+(.00035 if k<7 else .0015)*rib+.00022*rings
    dv,du=np.gradient(height)
    nx=-du/(2*np.pi*s['radius']*.82/W)
    ny=-dv/((s['radius']-s['bead_radius'])/H)
    return np.stack([marks,np.clip(nx*.5+.5,0,1),np.clip(ny*.5+.5,0,1),np.clip(rib*.65+rings*.35,0,1)],-1)
at=np.zeros((TILE*len(D['tires']),W,4),np.uint8);asi=np.zeros_like(at)
for k,s in enumerate(D['tires']):
    h=tread(k);gy,gx=np.gradient(h*s['tread_depth'])
    nx=-gx/(2*np.pi*s['radius']/W);ny=-gy/(s['width']/H);n=np.sqrt(1+nx*nx+ny*ny)
    tex=np.stack([h,np.zeros_like(h),nx/n*.5+.5,ny/n*.5+.5],-1)
    for texel,atlas in [(tex,at),(sidewall(k,s),asi)]:
        row=np.uint8(np.clip(texel*255+.5,0,255));lo=k*TILE
        atlas[lo+GUTTER:lo+TILE-GUTTER]=row
        atlas[lo:lo+GUTTER]=row[0]
        atlas[lo+TILE-GUTTER:lo+TILE]=row[-1]
    print(s['id'],'range',float(h.min()),float(h.max()),'unique design',k)
Image.fromarray(at,'RGBA').save(OUT/'career_tread.png',compress_level=8)
Image.fromarray(asi,'RGBA').save(OUT/'career_sidewall.png',compress_level=8)
