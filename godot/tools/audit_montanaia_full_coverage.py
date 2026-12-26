import sys,io,zipfile,hashlib,subprocess,json,zlib,math,array,pathlib,os,base64
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import minimum_filter,maximum_filter,label,binary_erosion,binary_fill_holes,distance_transform_edt
from pyproj import Transformer
src=pathlib.Path(sys.argv[1]);dtm=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
assert hashlib.sha256(src.read_bytes()).hexdigest()=="171f65afed87d91614a71d8013411dcf07534c0759217c4941e5eab2d6ed8638"
h=np.frombuffer(zlib.decompress(dtm.read_bytes()),dtype="<f4").reshape(2601,2601)
assert hashlib.sha256(h.tobytes()).hexdigest()=="cbf7a91a925e2c163ea7497ab37bc0fba983757bb796e42000e7bfa62972d5d8"
def raster(Q,F,H,W,T=None,TF=None,tex=None):
    zb=np.full(H*W,-1e9,np.float32);im=np.full((H*W,3),24,np.uint8) if tex is not None else None
    samples=0
    for start in range(0,len(F),100000):
        stop=min(len(F),start+100000);P=Q[F[start:stop]]
        x0=np.maximum(0,np.ceil(P[:,:,0].min(1))).astype(np.int32);x1=np.minimum(W-1,np.floor(P[:,:,0].max(1))).astype(np.int32)
        y0=np.maximum(0,np.ceil(P[:,:,1].min(1))).astype(np.int32);y1=np.minimum(H-1,np.floor(P[:,:,1].max(1))).astype(np.int32)
        nx=x1-x0+1;ny=y1-y0+1;keep=(nx>0)&(ny>0)
        if not keep.any():continue
        ids=np.flatnonzero(keep);P=P[keep];x0=x0[keep];y0=y0[keep];nx=nx[keep];ny=ny[keep]
        sizes=nx.astype(np.int64)*ny
        # Rare huge source faces split separately; never drop triangle pixels.
        for begin in range(0,len(P),10000):
            end=min(len(P),begin+10000);ss=sizes[begin:end];N=int(ss.sum())
            if not N:continue
            k=np.repeat(np.arange(begin,end),ss);pos=np.arange(N)-np.repeat(np.cumsum(ss)-ss,ss)
            x=x0[k]+pos%nx[k];y=y0[k]+pos//nx[k]
            a,b,c=P[k,0],P[k,1],P[k,2]
            den=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1]);ok=np.abs(den)>1e-10
            den=np.where(ok,den,1.)
            u=((b[:,1]-c[:,1])*(x-c[:,0])+(c[:,0]-b[:,0])*(y-c[:,1]))/den
            v=((c[:,1]-a[:,1])*(x-c[:,0])+(a[:,0]-c[:,0])*(y-c[:,1]))/den
            ok&=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1.000001)
            if not ok.any():continue
            k=k[ok];x=x[ok];y=y[ok];u=u[ok];v=v[ok];a=a[ok];b=b[ok];c=c[ok];d=u*a[:,2]+v*b[:,2]+(1-u-v)*c[:,2];pidx=y*W+x
            order=np.lexsort((d,pidx));last=np.r_[pidx[order][1:]!=pidx[order][:-1],True];order=order[last];win=d[order]>zb[pidx[order]];o=order[win]
            zb[pidx[o]]=d[o]
            if im is not None:
                uv=T[TF[start+ids[k[o]]]];p=uv[:,0]*u[o,None]+uv[:,1]*v[o,None]+uv[:,2]*(1-u[o,None]-v[o,None])
                tx=np.clip(np.rint(p[:,0]*(tex.shape[1]-1)).astype(int),0,tex.shape[1]-1);ty=np.clip(np.rint((1-p[:,1])*(tex.shape[0]-1)).astype(int),0,tex.shape[0]-1);im[pidx[o]]=tex[ty,tx]
            samples+=len(pidx)
    print("RASTER exact triangle samples",samples,flush=True)
    return zb.reshape(H,W) if im is None else (im.reshape(H,W,3),zb.reshape(H,W))

z=zipfile.ZipFile(src);obj=next(n for n in z.namelist() if n.endswith(".obj"));vt=array.array("d");faces=array.array("I")
with z.open(obj) as f:
 for line in f:
  if line.startswith(b"v "):vt.extend(map(float,line.split()[1:4]))
  elif line.startswith(b"f "):
   for c in line.split()[1:]:faces.append(int(c.split(b"/",1)[0])-1)
V=np.frombuffer(vt,dtype=np.float64).reshape(-1,3);F=np.frombuffer(faces,dtype=np.uint32).reshape(-1,3)
assert len(V)==2686222 and len(F)==5358060
e,n=Transformer.from_crs(32633,6708,always_xy=True).transform(V[:,0],V[:,1]);X=e-306370.;Z=5141033.-n;Y=V[:,2]-50.36181640625-1100.
xmin=int(np.floor(X.min()));xmax=int(np.ceil(X.max()));zmin=int(np.floor(Z.min()));zmax=int(np.ceil(Z.max()))
# quarter-meter actual vertical ray centers. No interpolating holes.
s=4;ww=(xmax-xmin)*s+1;hh=(zmax-zmin)*s+1
Q=np.c_[(X-xmin)*s,(Z-zmin)*s,Y]
print('actual bounds',xmin,zmin,xmax,zmax,flush=True)
upper=raster(Q,F,hh,ww);valid=upper>-1e8
labels,count=label(valid,np.ones((3,3)));sizes=np.bincount(labels.ravel());sizes[0]=0;largest=labels==sizes.argmax()
holes=binary_fill_holes(largest)&~largest
dist=distance_transform_edt(largest)/s
# Actual 1m cells only if all 5x5 quarter-meter support samples within cell.
cell=np.ones(((hh-1)//4,(ww-1)//4),bool)
for dy in range(5):
 for dx in range(5):cell &= largest[dy:dy+cell.shape[0]*s:s,dx:dx+cell.shape[1]*s:s]
cc,nc=label(cell,np.ones((3,3)));sz=np.bincount(cc.ravel());sz[0]=0;safe=cc==sz.argmax()
# largest all-covered rectangle; independent of visual goal.
heights=np.zeros(cell.shape[1],int);best=(0,0,0,0,0)
for iz,row in enumerate(safe):
 heights=np.where(row,heights+1,0);stack=[]
 for ix in range(len(heights)+1):
  ht=heights[ix] if ix<len(heights) else 0;start=ix
  while stack and stack[-1][1]>ht:
   a,b=stack.pop();start=a;area=(ix-a)*b
   if area>best[0]:best=(int(area),int(a+xmin),int(iz-b+1+zmin),int(ix+xmin),int(iz+1+zmin))
  if not stack or stack[-1][1]<ht:stack.append((start,ht))
# Actual point-sampled edge residuals, not flattening or registration refit.
D=h[(5141500-5141033+zmin):(5141500-5141033+zmax+1), (306370+xmin-305000):(306370+xmax-305000+1)]-1100.
safe_edge=safe&~binary_erosion(safe,structure=np.ones((3,3)),border_value=0)
mx=np.indices(safe.shape);ru=upper[::4,::4][:-1,:-1]-D[:-1,:-1]
rect=[-70,-131,82,85];old=(mx[1]+xmin>=rect[0])&(mx[1]+xmin<rect[2])&(mx[0]+zmin>=rect[1])&(mx[0]+zmin<rect[3])
stats={"source_sha":hashlib.sha256(src.read_bytes()).hexdigest(),"bbox_world":[xmin,zmin,xmax,zmax],"sample_spacing_m":.25,"supported_samples":int(valid.sum()),"connected_components":int(count),"largest_component_samples":int(largest.sum()),"largest_fraction":float(largest.sum()/valid.sum()),"interior_hole_samples":int(holes.sum()),"conservative_1m_cells":int(safe.sum()),"all_1m_cells_supported":int(cell.sum()),"max_fully_supported_axis_rectangle_area_and_bounds":best,"prior_covered_cells":int((old&safe).sum()),"prior_inner_area":152*216,"safe_cell_area_increase_ratio":float(safe.sum()/(152*216)),"safe_mask_edge_cell_count":int(safe_edge.sum()),"edge_residual_abs_p50_p90_p99_max_m":np.percentile(np.abs(ru[safe_edge]),[50,90,99,100]).tolist(),"full_supported_area_m2_estimate":float(valid.sum()/16),"note":"Measured source upper ray coverage only; conservative 1m cells checked at 25 quarter-metre sample points; not continuous exact topology claim. Runtime collar and source boundary require separate audit."}
print(json.dumps(stats),flush=True);(out/'COVERAGE.json').write_text(json.dumps(stats,indent=2)+'\n')
np.savez_compressed(out/'coverage.npz',upper=upper,valid=valid,largest=largest,safe_cells=safe,world_bounds=[xmin,zmin,xmax,zmax])
# Actual source raster only. Label old and larger rectangle plus irregular conservative coverage.
rgb=np.zeros((*safe.shape,3),np.uint8);rgb[safe]=[42,145,111];rgb[old&safe]=[225,165,52];rgb[safe_edge]=[108,196,180]
im=Image.fromarray(rgb).resize((safe.shape[1]*3,safe.shape[0]*3),Image.Resampling.NEAREST);draw=ImageDraw.Draw(im);b=best[1:];draw.rectangle(((b[0]-xmin)*3,(b[1]-zmin)*3,(b[2]-xmin)*3,(b[3]-zmin)*3),outline='white',width=3)
board=Image.new('RGB',(im.width+20,im.height+80),(20,28,34));board.paste(im,(10,65));d=ImageDraw.Draw(board);d.text((12,8),'Actual 2022 Montanaia original source: quarter-metre vertical-ray coverage',fill='white');d.text((12,26),'Gold = prior source clip; green = conservative actual contiguous 1m cells; white = largest safe rectangle',fill='white');d.text((12,44),f'Prior {stats["prior_inner_area"]:,} m²; measured conservative {stats["conservative_1m_cells"]:,} m². Not game footage.',fill='white');board.save(out/'actual-coverage-board.png')
