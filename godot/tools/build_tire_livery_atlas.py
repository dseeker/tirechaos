#!/usr/bin/env python3
"""Original unwrapped sidewall masks. No third-party artwork/brand marks."""
from pathlib import Path
import json
from PIL import Image,ImageDraw,ImageFont
ROOT=Path(__file__).resolve().parents[1]
P=ROOT/'assets/career_tires/livery'
data=json.loads((P/'designs.json').read_text())
W,H,G=1024,64,3
atlas=Image.new('RGB',(W,H*30))
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',13)
small=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',8)
def radial(x):return round(G+x*(H-2*G-1))
def stripe(d,r0,r1,color,left=0,right=W-1):d.rectangle((left,radial(r0),right,radial(r1)),fill=color)
def tile(kind,label,idx):
 masks=[Image.new('L',(W,H),0) for _ in range(3)]
 a,b,t=[ImageDraw.Draw(im) for im in masks]
 # Primary bead-adjacent narrow color stripe, thin breakline. Never paint tread.
 stripe(a,.17,.245,220);stripe(b,.265,.282,190)
 if kind=='pinstripe':
  stripe(a,.47,.515,210);stripe(b,.54,.56,205)
 elif kind=='double':
  stripe(a,.31,.405,230);stripe(b,.425,.447,205)
 elif kind=='dash':
  for k in range(8):
   x=k*W//8+18;stripe(a,.34,.49,230,x,x+63);stripe(b,.50,.53,210,x,x+39)
 elif kind in ['speed','chevron','hazard','ray','spark','checker','block']:
  count={'speed':8,'chevron':10,'hazard':12,'ray':12,'spark':9,'checker':8,'block':8}[kind]
  for k in range(count):
   x=k*W//count+9;dw=W//count-24
   if kind in ('speed','hazard'):
    a.polygon([(x,radial(.34)),(x+dw,radial(.34)),(x+dw-14,radial(.48)),(x-12,radial(.48))],fill=230)
    b.polygon([(x+4,radial(.50)),(x+dw-10,radial(.50)),(x+dw-17,radial(.535)),(x,radial(.535))],fill=215)
   elif kind=='chevron':
    a.polygon([(x,radial(.35)),(x+dw//2,radial(.47)),(x+dw,radial(.35)),(x+dw,radial(.415)),(x+dw//2,radial(.535)),(x,radial(.415))],fill=230)
   elif kind=='ray':
    a.polygon([(x,radial(.31)),(x+dw,radial(.39)),(x+dw//2,radial(.52))],fill=220)
   elif kind=='spark':
    a.polygon([(x,radial(.37)),(x+dw//2,radial(.32)),(x+dw,radial(.43)),(x+dw//2,radial(.49))],fill=232)
    stripe(b,.51,.54,210,x+dw//3,x+2*dw//3)
   elif kind=='checker':
    stripe(a,.34,.41,230,x,x+dw//2);stripe(b,.42,.49,220,x+dw//2,x+dw)
   else:
    stripe(a,.34,.46,230,x,x+dw);stripe(b,.48,.51,200,x+10,x+dw-10)
 # Clear ring bands behind original text; leave quiet negative space.
 for mid in (W//4,3*W//4):
  bbox=t.textbbox((0,0),label,font=font);tw=bbox[2];left=mid-tw//2
  for d in (a,b):d.rectangle((left-13,radial(.30),left+tw+13,radial(.71)),fill=0)
  t.text((left,radial(.36)-bbox[1]),label,font=font,fill=235)
  t.text((left+tw+11,radial(.37)),f'{idx+1:02d}',font=small,fill=145)
 # Restrained upper technical ticks add class-specific silhouette rhythm.
 for k in range(0,W,64):
  stripe(b,.60,.625,155,k+6,k+12)
 # Keep source atlas negative spaces uncluttered; no ink near bead edge or crown.
 return Image.merge('RGB',tuple(masks))
for i,(tid,designs) in enumerate(data.items()):
 for j,(name,label,primary,secondary,ink,motif) in enumerate(designs):
  atlas.paste(tile(motif,label,i),(0,(i*2+j)*H))
atlas.save(P/'sidewall_livery_masks.png',optimize=True)
