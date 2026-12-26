import fs from 'node:fs';
import {MeshoptDecoder} from './meshopt_decoder.mjs';
await MeshoptDecoder.ready;
const [src,dest]=process.argv.slice(2),s=fs.readFileSync(src),jl=s.readUInt32LE(12),j=JSON.parse(s.subarray(20,20+jl)),bin=s.subarray(28+jl);
const chunks=[];let offset=0;
function push(d){const n=Buffer.from(d);const pad=(4-n.length%4)%4;const o=offset;chunks.push(n,Buffer.alloc(pad));offset+=n.length+pad;return o}
const raw=[];
for(const v of j.bufferViews){let t;
 if(v.extensions?.EXT_meshopt_compression){const e=v.extensions.EXT_meshopt_compression;const d=bin.subarray(e.byteOffset||0,(e.byteOffset||0)+e.byteLength);t=Buffer.alloc(e.count*e.byteStride);MeshoptDecoder.decodeGltfBuffer(t,e.count,e.byteStride,d,e.mode,e.filter||'NONE');if(t.length!==v.byteLength)throw Error('length mismatch');delete v.extensions.EXT_meshopt_compression;if(!Object.keys(v.extensions).length)delete v.extensions;}
 else {if(v.buffer!==0)throw Error('unexpected fallback buffer');t=bin.subarray(v.byteOffset||0,(v.byteOffset||0)+v.byteLength);}
 raw.push(t);v.buffer=0;v.byteOffset=push(t);
}
const attrs=new Set(j.meshes.flatMap(m=>m.primitives.flatMap(p=>Object.entries(p.attributes).filter(([k])=>!k.startsWith('JOINTS')).map(([_,id])=>id))));
const components={SCALAR:1,VEC2:2,VEC3:3,VEC4:4};
const type={5120:[1,'readInt8',127],5121:[1,'readUInt8',255],5122:[2,'readInt16LE',32767],5123:[2,'readUInt16LE',65535]};
let converted=0;
for(const i of attrs){const a=j.accessors[i];if(a.componentType===5126)continue;const [size,read,den]=type[a.componentType]||[];if(!size||!components[a.type]||a.sparse)throw Error('unexpected attribute');const n=components[a.type],v=j.bufferViews[a.bufferView],stride=v.byteStride||n*size,t=Buffer.alloc(a.count*n*4),d=raw[a.bufferView],mi=Array(n).fill(Infinity),ma=Array(n).fill(-Infinity);
 for(let k=0;k<a.count;k++)for(let q=0;q<n;q++){let f=d[read]((a.byteOffset||0)+k*stride+q*size);if(a.normalized)f=Math.max(-1,f/den);const fv=Math.fround(f);t.writeFloatLE(fv,(k*n+q)*4);mi[q]=Math.min(mi[q],fv);ma[q]=Math.max(ma[q],fv);}
 a.bufferView=j.bufferViews.length;j.bufferViews.push({buffer:0,byteOffset:push(t),byteLength:t.length,target:34962});a.byteOffset=0;a.componentType=5126;a.normalized=false;if(a.min)a.min=mi;if(a.max)a.max=ma;converted++;
}
j.buffers=[{byteLength:offset}];
for(const k of ['extensionsRequired','extensionsUsed'])if(j[k])j[k]=j[k].filter(x=>!['EXT_meshopt_compression','KHR_mesh_quantization'].includes(x));
const b=Buffer.concat(chunks),r=Buffer.from(JSON.stringify(j)),rp=Buffer.concat([r,Buffer.alloc((4-r.length%4)%4,32)]),h=Buffer.alloc(20),bh=Buffer.alloc(8);h.write('glTF');h.writeUInt32LE(2,4);h.writeUInt32LE(28+rp.length+b.length,8);h.writeUInt32LE(rp.length,12);h.writeUInt32LE(0x4e4f534a,16);bh.writeUInt32LE(b.length,0);bh.writeUInt32LE(0x004e4942,4);fs.writeFileSync(dest,Buffer.concat([h,rp,bh,b]));console.log(JSON.stringify({src,dest,converted,bytes:b.length}));

