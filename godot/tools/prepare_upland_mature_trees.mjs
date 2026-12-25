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
const sourceDir=process.argv[2];const outDir=process.argv[3];const species=process.argv[4];
await fs.mkdir(outDir,{recursive:true});
await MeshoptDecoder.ready;
const basis=await BASIS({wasmBinary:await fs.readFile(new URL('./basis_transcoder.wasm',import.meta.url))});basis.initializeBasis();
const io=new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder':MeshoptDecoder});
const meta={provider:'Tevy',source:`https://tevy.dev/models/${species}`,license:'CC0 1.0',license_url:'https://creativecommons.org/publicdomain/zero/1.0/',version:'v1',format_conversion:'glTF Transform 4.5.1, Meshoptimizer 0.25.0, Three.js r180 official Basis Universal transcoder RGBA32; decoded source alpha maintained, transparent RGB edge padding only for foliage color, no geometry decimation or resculpture',lods:[]};
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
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
for(const lod of [1,2]){
 const infile=path.join(sourceDir,`lod${lod}.glb`);const raw=await fs.readFile(infile);const doc=await io.read(infile);
 await doc.transform(dequantize());
 const lm={lod,source_url:`https://tevy.dev/models/${species}/v1/lod${lod}.glb`,source_sha256:sha(raw),source_bytes:raw.length,textures:[]};
 for(const tex of doc.getRoot().listTextures()){
  if(tex.getMimeType()!=='image/ktx2')continue;
  const name=tex.getName();const img=tex.getImage();const file=new basis.KTX2File(img);
  if(!file.isValid()||!file.startTranscoding())throw Error('KTX2 start failed '+name);
  const w=file.getWidth(),h=file.getHeight(),hasAlpha=file.getHasAlpha(),size=file.getImageTranscodedSizeInBytes(0,0,0,13);
  const rgba=new Uint8Array(size);
  if(!file.transcodeImage(rgba,0,0,0,13,0,-1,-1))throw Error('KTX2 RGBA transcode failed '+name);
  file.close();file.delete();
  let cover=null;
  const isFoliage=/(needles|leaves)_color/.test(name);
  if(isFoliage)cover=padTransparent(rgba,w,h);
  const png=PNG.sync.write({width:w,height:h,data:Buffer.from(rgba)},{colorType:6,deflateLevel:9});
  tex.setImage(new Uint8Array(png)).setMimeType('image/png');
  let fileName=null;
  if(/(needles|leaves)_(color|normal)/.test(name)){
   // Godot importer extracts these exact embedded source bytes.
   fileName=`${species}_lod${lod}_${name}.png`;
  }
  lm.textures.push({name,width:w,height:h,source_has_alpha:hasAlpha,visible_alpha_fraction:cover,decoded_png_sha256:sha(png),external:fileName});
  console.log('TEXTURE',lod,name,w,h,hasAlpha,cover,png.length);
 }
 for(const ext of doc.getRoot().listExtensionsUsed())if(['EXT_meshopt_compression','KHR_mesh_quantization','KHR_texture_basisu'].includes(ext.extensionName))ext.dispose();
 const outfile=path.join(outDir,`${species}_lod${lod}.glb`);
 await io.write(outfile,doc);
 const out=await fs.readFile(outfile);lm.converted_sha256=sha(out);lm.converted_bytes=out.length;meta.lods.push(lm);
 console.log('DERIVATIVE',lod,out.length,lm.converted_sha256);
}
await fs.writeFile(path.join(outDir,'SOURCES.json'),JSON.stringify(meta,null,2)+'\n');
