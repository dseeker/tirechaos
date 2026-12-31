import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
import {createRequire} from 'node:module';
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {dequantize} from '@gltf-transform/functions';
import {MeshoptDecoder} from 'meshoptimizer';
const require=createRequire(import.meta.url);
const BASIS=require('./basis_transcoder.cjs');
const {PNG}=require('pngjs');
const sourceDir=process.argv[2];const outDir=process.argv[3];
if(!sourceDir||!outDir) throw Error('usage source-dir output-dir');
await MeshoptDecoder.ready;
const basis=await BASIS({wasmBinary:await fs.readFile(new URL('./basis_transcoder.wasm',import.meta.url))});basis.initializeBasis();
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const assets=['hazel-shrub','rowan','sedge-tuft','common-reed','lawn-tufts','wildflower-patch','meadow-grass-patch'];
const sourceDocs={
 'lawn-tufts':{dimensions_m:[1.03,.12,1.02],role:'low tileable lawn source, 5–12cm'},
 'wildflower-patch':{dimensions_m:[1.19,.54,1.14],role:'meadow wildflower islands'},
 'meadow-grass-patch':{dimensions_m:[1.89,.76,1.95],role:'flank or wet bank taller grass only'},
 'hazel-shrub':{version_date:'2026-10-26',dimensions_m:[6.9,4.63,5.98],role:'multi-stem native hedgerow woody shrub'},
 'rowan':{version_date:'2026-10-26',dimensions_m:[6.95,8.1,6.35],role:'occasional native tree'},
 'sedge-tuft':{version_date:'2026-11-07',dimensions_m:[1.14,.78,1.13],role:'flexible humid meadow/shore foliage'},
 'common-reed':{version_date:'2026-10-26',dimensions_m:[2.84,3.17,2.19],role:'flexible real shallow-water and bank foliage'}
};
const asBytes=a=>Buffer.from(a.buffer,a.byteOffset,a.byteLength);
function geometry(doc){
 const meshes=[];
 for(const m of doc.getRoot().listMeshes()){
  const ps=[];
  for(const p of m.listPrimitives()){
   const pos=p.getAttribute('POSITION')?.getArray();
   const index=p.getIndices()?.getArray();
   if(!pos||!index)throw Error('missing source position/index');
   ps.push({triangles:index.length/3,vertex_count:pos.length/3,index_sha:sha(asBytes(new Uint32Array(index))),position_sha:sha(asBytes(new Float32Array(pos))),material:p.getMaterial()?.getName()||''});
  }
  meshes.push({name:m.getName(),primitives:ps});
 }
 const nodes=doc.getRoot().listNodes().map(n=>({name:n.getName(),matrix:Array.from(n.getMatrix()).map(v=>Math.round(v*1e8)/1e8),mesh:n.getMesh()?.getName()||''}));
 return {meshes,nodes};
}
function padTransparent(data,w,h){
 const queue=new Int32Array(w*h),source=new Int32Array(w*h);source.fill(-1);let tail=0;
 for(let i=0;i<w*h;i++)if(data[i*4+3]>=128){source[i]=i;queue[tail++]=i;}
 const alpha0=tail/(w*h);
 for(let head=0;head<tail;head++){
  const i=queue[head],x=i%w,y=Math.floor(i/w),s=source[i];
  for(const d of [x>0?i-1:-1,x<w-1?i+1:-1,y>0?i-w:-1,y<h-1?i+w:-1]){
   if(d<0||source[d]>=0)continue;source[d]=s;queue[tail++]=d;
   if(data[d*4+3]===0){for(let c=0;c<3;c++)data[d*4+c]=data[s*4+c];}
  }
 }
 return alpha0;
}
function triangleCount(g){return g.meshes.flatMap(m=>m.primitives).reduce((n,p)=>n+p.triangles,0)}
for(const asset of assets){
 const destination=path.join(outDir,asset);await fs.mkdir(destination,{recursive:true});
 const source={provider:'Tevy',model:asset,source_page:'https://tevy.dev/models/'+asset,license:'CC0 1.0',license_url:'https://creativecommons.org/publicdomain/zero/1.0/',version:'v1',...sourceDocs[asset],format_conversion:'glTF Transform 4.5.1, Meshoptimizer 0.25.0, Three.js r180 official Basis Universal RGBA32, pngjs 7.0.0. Source dequantization and exact indices/node transforms; original alpha and nontransparent RGB unchanged. Only wholly transparent RGB in masked base-color atlases receives source-edge padding.',lods:[]};
 for(const lod of [0,1,2]){
  const input=path.join(sourceDir,asset,'lod'+lod+'.glb');const raw=await fs.readFile(input);
  const rec={lod,source_url:'https://tevy.dev/models/'+asset+'/v1/lod'+lod+'.glb',source_sha256:sha(raw),source_bytes:raw.length,textures:[]};
  const sourceDoc=await io.read(input);await sourceDoc.transform(dequantize());
  const before=geometry(sourceDoc);rec.source_triangle_count=triangleCount(before);rec.source_meshes=before.meshes;
  if(lod===0){rec.runtime=false;source.lods.push(rec);continue}
  const masked=new Set(sourceDoc.getRoot().listMaterials().filter(m=>m.getAlphaMode()==='MASK').map(m=>m.getBaseColorTexture()).filter(Boolean));
  for(const tex of sourceDoc.getRoot().listTextures()){
   if(tex.getMimeType()!=='image/ktx2')continue;
   const name=tex.getName();const img=tex.getImage();const file=new basis.KTX2File(img);
   if(!file.isValid()||!file.startTranscoding())throw Error('KTX2 start failed '+name);
   const w=file.getWidth(),h=file.getHeight(),hasAlpha=file.getHasAlpha(),size=file.getImageTranscodedSizeInBytes(0,0,0,13);
   const rgba=new Uint8Array(size);
   if(!file.transcodeImage(rgba,0,0,0,13,0,-1,-1))throw Error('KTX2 RGBA transcode failed '+name);
   file.close();file.delete();
   const original=rgba.slice();
   let cover=null;
   if(masked.has(tex))cover=padTransparent(rgba,w,h);
   for(let i=0;i<rgba.length;i+=4){
    if(rgba[i+3]!==original[i+3])throw Error('alpha changed '+name);
    if(original[i+3]!==0&&(rgba[i]!==original[i]||rgba[i+1]!==original[i+1]||rgba[i+2]!==original[i+2]))throw Error('visible RGB changed '+name);
   }
   const png=PNG.sync.write({width:w,height:h,data:Buffer.from(rgba)},{colorType:6,deflateLevel:9});
   tex.setImage(new Uint8Array(png)).setMimeType('image/png');
   rec.textures.push({name,width:w,height:h,source_has_alpha:hasAlpha,visible_alpha_fraction:cover,decoded_png_sha256:sha(png),source_ktx2_sha256:sha(img),masked_source_color:masked.has(tex)});
  }
  for(const ext of sourceDoc.getRoot().listExtensionsUsed())if(['EXT_meshopt_compression','KHR_mesh_quantization','KHR_texture_basisu'].includes(ext.extensionName))ext.dispose();
  const output=path.join(destination,asset+'_lod'+lod+'.glb');
  await io.write(output,sourceDoc);
  const out=await fs.readFile(output);const reloaded=await io.read(output);const after=geometry(reloaded);
  if(JSON.stringify(before)!==JSON.stringify(after))throw Error('source geometry/node change '+asset+' '+lod);
  rec.converted_sha256=sha(out);rec.converted_bytes=out.length;rec.runtime=true;rec.geometry_and_nodes_match=true;
  source.lods.push(rec);
  console.log(asset,lod,rec.source_triangle_count,out.length,rec.converted_sha256);
 }
 await fs.writeFile(path.join(destination,'SOURCES.json'),JSON.stringify(source,null,2)+'\n');
}
