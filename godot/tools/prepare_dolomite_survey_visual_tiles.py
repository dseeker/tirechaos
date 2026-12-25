import sys,json,numpy as np
from pathlib import Path
from analyze_dolomite_survey_cliffs import load,mesh_reconstruct,stats,ORIGIN,SIZE,S
p=Path('godot/assets/elevation/dolomite_survey/schlern_lossless.bin');a=load(p)
xall=ORIGIN[0]+np.arange(SIZE,dtype=np.float32)*S;zall=ORIGIN[1]+np.arange(SIZE,dtype=np.float32)*S;sx=np.where((xall>=-2560)&(xall<=2560))[0];sz=np.where((zall>=-2560)&(zall<=2560))[0];x=xall[sx];z=zall[sz];native=a[np.ix_(sz,sx)];gz,gx=np.gradient(a,S);slope=np.arctan(np.hypot(gx,gz))*180/np.pi;cliff=slope[np.ix_(sz,sx)]
errors={k:np.abs(mesh_reconstruct(a,x,z,k)-native) for k in (16,8,4,2)}
rows=[];adaptive=np.zeros_like(native);base=np.zeros_like(native);counts={};total=0
for iz in range(32):
 for ix in range(32):
  x0=-2560+ix*160;z0=-2560+iz*160;xs=np.where((x>=x0)&((x<x0+160)|((ix==31)&(x<=x0+160))))[0];zs=np.where((z>=z0)&((z<z0+160)|((iz==31)&(z<=z0+160))))[0];sub=np.ix_(zs,xs);sl=cliff[sub];f45=float((sl>=45).mean());f60=float((sl>=60).mean());e4=errors[4][sub];e8=errors[8][sub];e16=errors[16][sub]
  # Measured actual source error, not viewpoint-dependent. Use 2m only
  # the steepest and most unresolved independent tile geography.
  p4=float(np.quantile(e4,.95));p8=float(np.quantile(e8,.95));p16=float(np.quantile(e16,.95));m4=float(e4.max());m8=float(e8.max());
  spacing=2 if f60>.07 and (p4>1.5 or m4>10.0) else (4 if f45>.14 or p8>1.25 or m8>7.5 else (8 if p16>1.0 or f45>.04 else 16))
  counts[spacing]=counts.get(spacing,0)+1;total+=2*(160//spacing)**2
  adaptive[sub]=errors[spacing][sub];rows.append({'key':[ix,iz],'spacing_m':spacing,'fraction_45deg':round(f45,4),'fraction_60deg':round(f60,4),'p95_original_16m_error':round(p16,4),'p95_8m_error':round(p8,4),'p95_4m_error':round(p4,4),'max_4m_error':round(m4,4)})
print('TILES',counts,'triangles',total,'all',stats(adaptive),'cliff60',stats(adaptive[cliff>=60]))
# Last row/column explicitly included; complete native playable posts.
manifest={'schema':1,'origin_world_xz':[-2560,-2560],'tile_m':160,'grid':[32,32],'selection':'Independent actual source steep fractions and same-diagonal mesh error thresholds; 2m on measured steep/error-prone sites, 4m cliff or high residual, 8m moderate, 16m low. No reference camera or tire route used.','tile_counts':counts,'triangle_count':total,'adaptive_error_all':stats(adaptive),'adaptive_error_cliff60':stats(adaptive[cliff>=60]),'tiles':rows}
Path('godot/assets/elevation/dolomite_survey_cliffs/schlern_visual_tiles.json').write_text(json.dumps(manifest,separators=(',',':'))+'\n')
