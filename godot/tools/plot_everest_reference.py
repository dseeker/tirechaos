#!/usr/bin/env python3
"""Render a compact factual georeferenced relief/contour figure from committed
DEM. Heading lines are potential direct bearings, not simulated tire routes."""
from pathlib import Path
import json, sys, re
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.colors import LightSource, LinearSegmentedColormap
from scipy.ndimage import map_coordinates
root=Path(__file__).resolve().parents[1]
path=root/'assets/elevation/everest'
m=json.loads((path/'everest_manifest.json').read_text())
raw=(path/'everest_dem_30m.tres').read_text()
h=np.fromstring(raw.split('PackedFloat32Array(')[1].split(')')[0],sep=',').reshape(257,257)
xs=np.arange(257)*30-3840;zs=np.arange(257)*30-1920
p=np.array(m['summit_east_south_m'])
fig,ax=plt.subplots(figsize=(11,9.5),facecolor='#101c2a')
fig.subplots_adjust(left=.10,right=.87,bottom=.15,top=.88)
ax.set_facecolor('#101c2a')
cm=LinearSegmentedColormap.from_list('alpine',['#3f503f','#66795f','#777c7d','#9c9b95','#d0d4d7','#f4f7fa'])
ls=LightSource(azdeg=315,altdeg=38)
color=ls.shade(h,cmap=cm,vert_exag=1.0,dx=30,dy=30,vmin=5100,vmax=8750,blend_mode='soft')
ax.imshow(color,extent=(xs[0]/1000,xs[-1]/1000,zs[-1]/1000,zs[0]/1000),interpolation='bilinear')
cs=ax.contour(xs/1000,zs/1000,h,levels=np.arange(5500,8751,500),colors='#162634',linewidths=.55,alpha=.72)
ax.clabel(cs,fmt='%d m',fontsize=8,inline=True,colors='#102333')
finish=ax.contour(xs/1000,zs/1000,h,levels=[6200],colors='#36e6c6',linewidths=2.2,alpha=.9)
ax.scatter(p[0]/1000,p[1]/1000,c='#ffbf4a',marker='*',s=260,edgecolors='#0d1722',linewidths=1.4,zorder=6)
ax.annotate(f'DEM SUMMIT\n{h.max():,.0f} m',xy=(p[0]/1000,p[1]/1000),xytext=(-2.95,-.85),fontsize=12,fontweight='bold',color='#fff1ce',arrowprops=dict(arrowstyle='->',color='#ffbf4a',lw=1.4),bbox=dict(boxstyle='round,pad=.35',facecolor='#101c2a',edgecolor='#ffbf4a',alpha=.91))
for aim,dist,color in [(90,3500,'#ffb25a'),(120,3800,'#60d7ff'),(180,4750,'#f3a5ff'),(270,3600,'#b7df7d')]:
 theta=np.deg2rad(aim)
 endpoint=p+np.array([np.sin(theta),-np.cos(theta)])*dist
 elev=float(map_coordinates(h,[[(endpoint[1]+1920)/30],[(endpoint[0]+3840)/30]],order=1)[0])
 ex,ez=endpoint/1000
 ax.annotate('',xy=(ex,ez),xytext=p/1000,arrowprops=dict(arrowstyle='-|>',linestyle='--',color=color,lw=2.1,mutation_scale=12),zorder=4)
 # Offset endpoint labels in-map to avoid clipping.
 off=(-10,-38) if aim in (90,120) else (10,-27)
 align='right' if aim in (90,120) else 'left'
 ax.annotate(f'{aim}° / {dist/1000:.1f} km\n{elev:,.0f} m',xy=(ex,ez),xytext=off,textcoords='offset points',ha=align,va='top',fontsize=9,fontweight='bold',color=color,bbox=dict(boxstyle='round,pad=.25',facecolor='#101c2a',edgecolor=color,alpha=.88))
ax.set(xlim=(xs[0]/1000,xs[-1]/1000),ylim=(zs[-1]/1000,zs[0]/1000),xlabel='East-west offset from geographic anchor (km)',ylabel='Southward offset from anchor (km)')
ax.set_aspect('equal'); ax.tick_params(colors='#dce8f3'); ax.xaxis.label.set_color('#dce8f3');ax.yaxis.label.set_color('#dce8f3')
for spine in ax.spines.values():spine.set_color('#7f9bb2')
# North arrow and 1 km scale (the projection is intentionally local 1:1).
ax.annotate('N',xy=(3.47,-1.7),xytext=(3.47,-.95),ha='center',color='#fff',fontweight='bold',arrowprops=dict(arrowstyle='-|>',color='#fff',lw=1.6))
ax.plot([-3.5,-2.5],[5.42,5.42],color='#fff',linewidth=3)
ax.text(-3.0,5.28,'1 km',ha='center',va='bottom',color='#fff',fontweight='bold',fontsize=10)
fig.text(.1,.955,'EVEREST · TRUE-SCALE SUMMIT REGION',fontsize=21,fontweight='bold',color='#fff')
fig.text(.1,.914,f'7.68 × 7.68 km  |  30 m digital surface grid  |  {h.max()-h.min():,.0f} m measured relief',fontsize=12,color='#b5cee2')
fig.text(.10,.092,'Green contour: 6,200 m altitude objective. Dashed bearings: candidate direct headings, not actual tire paths.',fontsize=10,color='#dce8f3')
fig.text(.10,.07,'WGS84 anchor: 27.988°N, 86.925°E. Sampled summit differs from true apex at source resolution.',fontsize=9,color='#b5cee2')
fig.text(.10,.044,'Produced using Copernicus WorldDEM-30 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018\nprovided under COPERNICUS by the European Union and ESA; all rights reserved.',fontsize=7.6,color='#a0b7cc')
fig.savefig(Path(sys.argv[1]),dpi=125,facecolor=fig.get_facecolor())
