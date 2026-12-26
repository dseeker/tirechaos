import zipfile,numpy as np,json,hashlib
from pathlib import Path
from PIL import Image
from io import BytesIO
D=Path(__import__('sys').argv[1]);v=np.load(D/'v.npy');n=np.load(D/'n.npy');t=np.load(D/'t.npy');f=np.load(D/'faces.npy');v0=v[f[:,:,0]];uv=t[f[:,:,1]];cx,cy,cz=95,-25,185
p=np.array([-.188503656,.0701530993,96.3743649]);
x=v0[:,:,0]-(p[0]*(v0[:,:,1]-cy)+p[1]*(v0[:,:,2]-cz)+p[2]);
z=zipfile.ZipFile(D/'CVM_mesh_textured_20220718.zip');im=Image.open(BytesIO(z.read(next(n for n in z.namelist() if n.endswith('.jpg')))));W,H=im.size;mi=uv.min((0,1));mx=uv.max((0,1));left=max(0,int(mi[0]*W)-3);right=min(W,int(np.ceil(mx[0]*W))+3);top=max(0,int((1-mx[1])*H)-3);bottom=min(H,int(np.ceil((1-mi[1])*H))+3);im.crop((left,top,right,bottom)).save(D/'source_photo_atlas.jpg',quality=84,optimize=True)
# UV source uses bottom-origin; Godot image UV top-origin. Exactly one distinct source vertex/UV pair.
pairs,index=np.unique(f[:,:,:2].reshape(-1,2),axis=0,return_inverse=True);a=v[pairs[:,0]];q=t[pairs[:,1]];relief=a[:,0]-(p[0]*(a[:,1]-cy)+p[1]*(a[:,2]-cz)+p[2]);data=np.c_[a[:,1]-cy,a[:,2]-cz,relief,(q[:,0]*W-left)/(right-left),((1-q[:,1])*H-top)/(bottom-top)]
out={'version':1,'center_utm33n_m':[306365,5141035,2185],'source_face_count':len(f),'vertex_stride':5,'vertices':np.round(data,5).ravel().tolist(),'indices':index.tolist(),'photo_atlas_box_px':[left,top,right,bottom]};(D/'source_wall.json').write_text(json.dumps(out,separators=(',',':')));print('vertices',len(data),'triangles',len(f),'photo',im.size);print('files',[(p.name,p.stat().st_size,hashlib.sha256(p.read_bytes()).hexdigest()) for p in (D/'source_wall.json',D/'source_photo_atlas.jpg')]);print('signed source winding',np.mean(np.cross(v0[:,1,:3]-v0[:,0,:3],v0[:,2,:3]-v0[:,0,:3])[:,0]>0))
