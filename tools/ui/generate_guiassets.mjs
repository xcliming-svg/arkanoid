// Deterministic, allowlisted CC0 GuiAssets crops. No packages or source writes.
import {readFileSync,writeFileSync,mkdirSync,existsSync,readdirSync} from 'node:fs';
import {resolve,dirname,join,relative,sep} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {decodePng,crc32,canvasModel,hover,resume,metrics} from '../../docs/ui-design-system/guiassets_audit.mjs';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'../..');
const doc=join(root,'docs','ui-design-system');
const recipeFile=join(doc,'GUIASSETS_RECIPE.json');
const recipe=JSON.parse(readFileSync(recipeFile,'utf8'));
const sourceRoot=resolve(root,recipe.sourceRoot);
const inputDir=join(root,'tools','ui','guiassets_inputs');
const outputDir=join(root,'assets','ui','approved','guiassets');
const manifestFile=join(doc,'GUIASSETS_GENERATED.json');
const sha=b=>createHash('sha256').update(b).digest('hex');
const assert=(v,m)=>{if(!v)throw Error(m);};
const exact=(a,b,m)=>assert(a.equals(b),m);
const mode=process.argv[2];
assert(process.argv.length===3&&['--prepare','--check','--check-source'].includes(mode),'use --prepare | --check | --check-source');
assert(recipe.schemaVersion===1&&recipe.license.spdx==='CC0-1.0','recipe license/schema');
const safeId=id=>{assert(/^[a-z][a-z0-9_]*$/.test(id),'invalid id '+id);return id;};
const pngPath=(dir,id)=>join(dir,safeId(id)+'.png');
const sourcePath=rel=>{
 assert(typeof rel==='string'&&/^[A-Za-z0-9_./-]+$/.test(rel)&&!rel.split('/').includes('..'),'invalid source path '+rel);
 const p=resolve(sourceRoot,rel);assert(p.startsWith(sourceRoot+sep),'source containment '+rel);
 let cursor=sourceRoot;for(const part of rel.split('/')){assert(readdirSync(cursor).includes(part),'source path case/missing '+rel);cursor=join(cursor,part);}
 return p;
};
function readSource(rel,hash){
 assert(/^[0-9a-f]{64}$/.test(hash),'invalid expected SHA '+rel);
 const data=readFileSync(sourcePath(rel));assert(sha(data)===hash,'source SHA mismatch '+rel);return decodePng(data);
}
function crop(image,rect){
 const [x,y,w,h]=rect;assert(rect.length===4&&rect.every(Number.isInteger)&&x>=0&&y>=0&&w>0&&h>0&&x+w<=image.w&&y+h<=image.h,'invalid crop '+rect);
 const rgba=Buffer.alloc(w*h*4);for(let row=0;row<h;row++)image.rgba.copy(rgba,row*w*4,((y+row)*image.w+x)*4,((y+row)*image.w+x+w)*4);return {w,h,rgba};
}
function chunk(tag,bytes){
 const type=Buffer.from(tag,'ascii'),out=Buffer.alloc(bytes.length+12);
 out.writeUInt32BE(bytes.length,0);type.copy(out,4);bytes.copy(out,8);out.writeUInt32BE(crc32(out.subarray(4,8+bytes.length)),8+bytes.length);return out;
}
// Explicit stored DEFLATE blocks and Adler32: byte identity is independent of zlib encoder version.
function zlibStored(raw){
 const parts=[Buffer.from([0x78,0x01])];let a=1,b=0;
 for(const v of raw){a=(a+v)%65521;b=(b+a)%65521;}
 for(let p=0;p<raw.length;){const n=Math.min(65535,raw.length-p),head=Buffer.alloc(5);head[0]=p+n===raw.length?1:0;head.writeUInt16LE(n,1);head.writeUInt16LE((~n)&65535,3);parts.push(head,raw.subarray(p,p+n));p+=n;}
 const end=Buffer.alloc(4);end.writeUInt32BE(((b<<16)|a)>>>0);parts.push(end);return Buffer.concat(parts);
}
function encodePng({w,h,rgba}){
 assert(Number.isInteger(w)&&Number.isInteger(h)&&w>0&&h>0&&rgba.length===w*h*4,'invalid RGBA');
 const ihdr=Buffer.alloc(13);ihdr.writeUInt32BE(w,0);ihdr.writeUInt32BE(h,4);ihdr[8]=8;ihdr[9]=6;
 const stride=w*4,raw=Buffer.alloc((stride+1)*h);for(let y=0;y<h;y++)rgba.copy(raw,y*(stride+1)+1,y*stride,(y+1)*stride);
 const bytes=Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ihdr),chunk('IDAT',zlibStored(raw)),chunk('IEND',Buffer.alloc(0))]);
 const decoded=decodePng(bytes);assert(decoded.w===w&&decoded.h===h,'PNG round-trip dimensions');exact(decoded.rgba,rgba,'PNG round-trip RGBA');return bytes;
}
function resizeNearest(src,factor){
 assert(Number.isInteger(factor)&&factor>=1&&factor<=4,'nearest factor');const w=src.w*factor,h=src.h*factor,rgba=Buffer.alloc(w*h*4);
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){const p=(Math.floor(y/factor)*src.w+Math.floor(x/factor))*4;src.rgba.copy(rgba,(y*w+x)*4,p,p+4);}return {w,h,rgba};
}
function nineSlicePalette(src,op){
 const [w,h]=op.size,[l,t,r,b]=op.margins;assert([w,h,l,t,r,b].every(Number.isInteger)&&[l,t,r,b].every(n=>n>=0)&&w>l+r&&h>t+b&&src.w>l+r&&src.h>t+b,'nine slice dimensions');
 const axis=(p,n,m,lo,hi)=>p<lo?p:p>=n-hi?m-(n-p):lo+Math.floor((p-lo+.5)*(m-lo-hi)/(n-lo-hi));
 const rgba=Buffer.alloc(w*h*4);
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const u=axis(x,w,src.w,l,r),v=axis(y,h,src.h,t,b),i=(v*src.w+u)*4,key=src.rgba.subarray(i,i+4).toString('hex'),mapped=op.palette[key];assert(/^[0-9a-f]{8}$/.test(mapped??''),'unmapped palette '+key);Buffer.from(mapped,'hex').copy(rgba,(y*w+x)*4);
 }return {w,h,rgba};
}
function transform(src,ops){
 let d={w:src.w,h:src.h,rgba:Buffer.from(src.rgba)};
 for(const op of ops){
  if(op.op==='canvas')d.rgba=canvasModel(d.rgba);
  else if(op.op==='resume')resume(d.rgba);
  else if(op.op==='hover'){assert(op.factor===1.25,'unapproved hover');hover(d.rgba,op.factor);}
  else if(op.op==='nearest_scale')d=resizeNearest(d,op.factor);
  else if(op.op==='nine_slice_palette')d=nineSlicePalette(d,op);
  else throw Error('unknown transform '+op.op);
 }return d;
}
const atlases=new Map(),inputs=new Map(),generated=new Map(),inputMeta={},outputMeta={};
function verifyReference(img,spec,label){
 if(!spec.reference)return;
 const reference=readSource(spec.reference,spec.referencePngSha256);
 assert(reference.w===img.w&&reference.h===img.h,'reference dimensions '+label);exact(reference.rgba,img.rgba,'reference RGBA '+label);
}
const needsSource=mode!=='--check';
if(needsSource){
 assert(sha(readFileSync(sourcePath(recipe.sourceTheme.path)))===recipe.sourceTheme.sha256,'source Theme SHA mismatch');
 for(const [rel,hash] of Object.entries(recipe.sourceAtlases))atlases.set(rel,readSource(rel,hash));
}
for(const [id,spec] of Object.entries(recipe.sources)){
 safeId(id);assert(Object.hasOwn(recipe.sourceAtlases,spec.atlas),'unapproved atlas '+id);
 let image,bytes;
 if(needsSource){
  image=crop(atlases.get(spec.atlas),spec.rect);
  verifyReference(image,spec,id);bytes=encodePng(image);
  if(mode==='--check-source')exact(readFileSync(pngPath(inputDir,id)),bytes,'input drift '+id);
 }else{
  bytes=readFileSync(pngPath(inputDir,id));image=decodePng(bytes);assert(image.w===spec.rect[2]&&image.h===spec.rect[3],'input dimensions '+id);exact(encodePng(image),bytes,'noncanonical input '+id);
 }
 if(spec.referenceRgbaSha256)assert(sha(image.rgba)===spec.referenceRgbaSha256,'input RGBA mismatch '+id);
 inputs.set(id,{image,bytes});inputMeta[id]={...spec,pngSha256:sha(bytes),...metrics({...image,depth:8,type:6})};
}
for(const [id,spec] of Object.entries(recipe.outputs)){
 safeId(id);assert(inputs.has(spec.input),'missing input '+id);
 const d=transform(inputs.get(spec.input).image,spec.operations);
 if(spec.expectedRgbaSha256)assert(sha(d.rgba)===spec.expectedRgbaSha256,'derived RGBA mismatch '+id);
 if(needsSource)verifyReference(d,spec,id);
 const bytes=encodePng(d);generated.set(id,bytes);
 outputMeta[id]={...spec,resourcePath:'res://assets/ui/approved/guiassets/'+id+'.png',pngSha256:sha(bytes),...metrics({...d,depth:8,type:6})};
}
const manifest=Buffer.from(JSON.stringify({schemaVersion:1,recipeSha256:sha(readFileSync(recipeFile)),license:recipe.license,sourceAtlases:recipe.sourceAtlases,inputs:inputMeta,outputs:outputMeta,blocked:recipe.blocked},null,2)+'\n','utf8');
// Reject unexpected PNGs without deleting or changing them. Godot .import files are allowed.
function verifyDirectory(dir,ids){
 if(!existsSync(dir)){assert(mode==='--prepare','missing directory '+dir);return;}
 const allowed=new Set([...ids].map(id=>id+'.png'));
 for(const name of readdirSync(dir)){if(name.toLowerCase().endsWith('.png'))assert(allowed.has(name),'unexpected PNG '+join(dir,name));}
}
verifyDirectory(inputDir,inputs.keys());verifyDirectory(outputDir,generated.keys());
const notice=Buffer.from(`${recipe.license.pack} by ${recipe.license.author}\nLicense: ${recipe.license.spdx}\nPublisher: ${recipe.license.url}\nLegal code: ${recipe.license.legalcode}\nOnly the documented cropped/derived UI roles are included. See docs/ui-design-system/GUIASSETS_RECIPE.json and GUIASSETS_GENERATED.json for source lineage and hashes.\n`,'utf8');
const files=[...Array.from(inputs,([id,x])=>[pngPath(inputDir,id),x.bytes]),...Array.from(generated,([id,bytes])=>[pngPath(outputDir,id),bytes]),[join(outputDir,'LICENSE.txt'),notice],[manifestFile,manifest]];
// Prepare is intentionally non-overwriting: recipe changes require a reviewed migration rather than clobbering assets.
if(mode==='--prepare'){
 for(const [path,bytes] of files)if(existsSync(path))exact(readFileSync(path),bytes,'refusing overwrite '+relative(root,path));
 for(const [path,bytes] of files){mkdirSync(dirname(path),{recursive:true});if(!existsSync(path))writeFileSync(path,bytes,{flag:'wx'});}
}
for(const [path,bytes] of files)exact(readFileSync(path),bytes,'generated drift '+relative(root,path));
console.log('GUIASSETS_GENERATOR_OK '+mode+' inputs='+inputs.size+' outputs='+generated.size);
