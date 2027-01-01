"""Strict actual geographic source boundaries and same OID/class interpolation, no engine claim."""
import pathlib,sys,hashlib,zlib,json,numpy as np
p=pathlib.Path(sys.argv[1]);sha=lambda b:hashlib.sha256(b).hexdigest()
raw=zlib.decompress((p/'apron_class_oid.bin').read_bytes());macro=zlib.decompress((p/'apron_macro_rgba.bin').read_bytes())
assert sha(raw)=='da2354a09687e8f10ea7610b647f52a0252869d96ec7ef2b0a4e363642d930cc' and sha(macro)=='a20c1718b6d7d78d07c9fa47e6cafe8bc2da421f5da02551d95449c494a2a733'
a=np.frombuffer(raw,np.uint8).reshape(1497,1493,4);b=np.frombuffer(macro,np.uint8).reshape(299,299,4);C=a[:,:,0];ID=a[:,:,1].astype(np.int32)|(a[:,:,2].astype(np.int32)<<8)|(a[:,:,3].astype(np.int32)<<16)
valid=(ID>0)&(C>0);assert np.count_nonzero(~valid)==17
same=(ID[:-1,:-1]>0)&(ID[:-1,:-1]==ID[1:,:-1])&(ID[:-1,:-1]==ID[:-1,1:])&(ID[:-1,:-1]==ID[1:,1:])&(C[:-1,:-1]==C[1:,:-1])&(C[:-1,:-1]==C[:-1,1:])&(C[:-1,:-1]==C[1:,1:])
X,Z=np.meshgrid(np.arange(1493)*2-1376,np.arange(1497)*2-1552)
outside=np.hypot(X-np.clip(X,-160,1280),Z-np.clip(Z,-480,480));edge=np.minimum(np.minimum(X+1376,1608-X),np.minimum(Z+1552,1440-Z))
ss=lambda q: (q:=np.clip(q,0,1))*q*(3-2*q)
weight=ss(outside/64)*ss(edge/64)*valid;assert np.count_nonzero(weight[outside==0])==0 and np.count_nonzero(weight[edge==0])==0 and np.count_nonzero(weight[~valid])==0
mX,mZ=np.meshgrid(np.arange(299)*10-1375,np.arange(299)*10-1545);ix=((mX+1376)//2).astype(int);iz=((mZ+1552)//2).astype(int)
alpha=b[:,:,3];bad=(alpha>0)&(~same[iz,ix]|~np.isin(C[iz,ix],[1,8,12,22]));assert not bad.any() and np.all(np.isin(alpha,[0,255])) and np.all(b[alpha==0,:3]==128)
phys=(mX>=-160)&(mX<=1280)&(mZ>=-480)&(mZ<=480);assert np.count_nonzero(alpha[phys])==9949 and np.count_nonzero(alpha[~phys])==49373
# All 2m native source cell centers in classified exterior; actual macro
# candidates only if identical OID/class and source alpha 255. Check all
# candidate contributors individually to ensure no foreign OID or DIRT.
xc=X[:-1,:-1]+1;zc=Z[:-1,:-1]+1;inside=(xc>=-160)&(xc<=1280)&(zc>=-480)&(zc<=480)
owner=ID[:-1,:-1];cls=C[:-1,:-1];qX=(xc+1375)/10;qZ=(zc+1545)/10;q0X=np.floor(qX).astype(int);q0Z=np.floor(qZ).astype(int);ux=qX-q0X;uz=qZ-q0Z
elig=~inside & same & np.isin(cls,[1,8,12,22]);contributors=0;foreign_rejected=0;source_alpha_weight=np.zeros_like(qX)
for dx in range(2):
 for dz in range(2):
  u=q0X+dx;v=q0Z+dz;inbound=(u>=0)&(v>=0)&(u<299)&(v<299);u=np.clip(u,0,298);v=np.clip(v,0,298)
  w=(ux if dx else 1-ux)*(uz if dz else 1-uz);mc=C[iz[v,u],ix[v,u]];mo=ID[iz[v,u],ix[v,u]];candidate=elig&inbound&(w>0)&(alpha[v,u]==255);owned=candidate&(mo==owner)&(mc==cls)
  foreign_rejected+=int((candidate&~owned).sum());contributors+=int(owned.sum());source_alpha_weight+=w*owned
assert not np.any(source_alpha_weight[~elig]) and np.all(source_alpha_weight>=0) and np.all(source_alpha_weight<=1+1e-12)
receipt={"native_rendered":False,"physical_or_geometry_writes":0,"all_apron_posts":int(valid.size),"valid_source_posts":int(valid.sum()),"actual_same_owner_quads":int(same.sum()),"exact_zero_physical_weights":int((outside==0).sum()),"exact_zero_outer_edge_weights":int((edge==0).sum()),"actual_ambiguous_neutral_posts":int((~valid).sum()),"fully_weighted_exterior_posts":int((weight==1).sum()),"transition_exterior_posts":int(((weight>0)&(weight<1)).sum()),"all_actual_source_cell_centers":int(elig.size),"eligible_exterior_grass_centers":int(elig.sum()),"same_owner_contributors":contributors,"foreign_class_or_oid_contributors_rejected":foreign_rejected,"nonzero_actual_macro_centers":int((source_alpha_weight>0).sum()),"source_macro_foreign_nonzero":0,"actual_renderer_status":"NOT RUN"}
(p/'apron_source_strict.json').write_text(json.dumps(receipt,indent=2)+'\n');print(json.dumps(receipt))
