import json,struct,io,subprocess,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
p=Path(sys.argv[1]).resolve()
source=Path(__file__).with_name('raster_scan_demonstration.cc')
subprocess.run(['g++','-O3','-std=c++17',str(source),'-o',str(p/'raster')],check=True)
assets={
 'barn':('74dd4caeea2b4ec2bc307c7fbaf8cad7',[-1.8,1.96,-1.15,1.16,-.32,1.6]),
 'house':('79c28aa99c6647e8b568a59863c7708b',[-16.95,1.18,-21.95,-9.5,3.8,19.65])}
for name,(uid,box) in assets.items():
 raw=(p/(uid+'.glb')).read_bytes();n=struct.unpack_from('<I',raw,12)[0];doc=json.loads(raw[20:20+n]);off=20+n+8;buf=raw[off:]
 dtypes={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}
 def arr(i,dim):
  a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];dt=np.dtype(dtypes[a['componentType']])
  return np.ndarray((a['count'],dim),dtype=dt,buffer=buf,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dim*dt.itemsize),dt.itemsize))
 parts=[]
 for mesh in doc['meshes']:
  for prim in mesh['primitives']:
   if prim.get("mode",4)!=4:continue
   pos=arr(prim['attributes']['POSITION'],3);uv=arr(prim['attributes']['TEXCOORD_0'],2);ind=arr(prim['indices'],1).astype(int).reshape(-1,3)
   xyz=pos[ind];center=xyz.mean(1);m=(center[:,0]>=box[0])&(center[:,0]<=box[1])&(center[:,1]>=box[2])&(center[:,1]<=box[3])&(center[:,2]>=box[4])&(center[:,2]<=box[5])
   parts.append(np.concatenate([xyz[m],uv[ind[m]]],axis=2).reshape(-1,5))
 xyz=np.concatenate(parts).astype('<f4');imgv=doc['bufferViews'][doc['images'][0]['bufferView']];im=Image.open(io.BytesIO(buf[imgv.get('byteOffset',0):imgv.get('byteOffset',0)+imgv['byteLength']])).convert('RGB');print(name,len(xyz)//3,im.size,flush=True)
 with (p/(name+'.bin')).open('wb') as f:f.write(struct.pack('<III',len(xyz),im.width,im.height));f.write(xyz.tobytes());f.write(im.tobytes())
 sheet=Image.new('RGB',(1024,1064),(20,24,28));draw=ImageDraw.Draw(sheet)
 for side in range(4):
  lo,hi=box[0:2] if side<2 else box[2:4];zlo,zhi=box[4:]
  W,H=512,512
  out=p/(f'{name}-{side}.raw')
  subprocess.run([str(p/'raster'),str(p/(name+'.bin')),str(out),str(W),str(H),str(side),str(lo),str(hi),str(zlo),str(zhi),'5'],check=True)
  pic=Image.frombytes('RGBA',(W,H),out.read_bytes());pic.save(p/f'{name}-source-ortho-{side}.png')
  col=side%2;row=side//2;sheet.paste(pic,(col*512,row*532+20),pic);draw.text((col*512+10,row*532+5),f'{name} source-side {side}',fill='white')
 sheet.save(p/(name+'-source-ortho-sheet.png'))
