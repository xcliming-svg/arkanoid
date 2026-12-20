// Offline asset build, requires the separately cloned pinned PixelFX repo.
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { createHash } from "node:crypto";
const root=resolve(dirname(fileURLToPath(import.meta.url)),"..");
const src=resolve(root,"../arkanoid-pixelfx-src");
const sha=readFileSync(join(src,".git/refs/heads/main"),"utf8").trim();
if(sha!=="5294518ce7c72e48b6100a744596e0acf57f2826") throw Error("PixelFX source pin mismatch");
const {loadEffect,renderFrames}=await import(pathToFileURL(join(src,"tools/lib/fxlib.mjs")));
const {encodePNG}=await import(pathToFileURL(join(src,"tools/lib/png.mjs")));
const recipes=[
 ["hit","impacts/hit-spark",0,0.4],
 ["crit","impacts/crit-hit",0,0.45],
 ["shield","impacts/shield-block",0,0.45],
 ["bomb","explosions/small-explosion",0,0.65],
 ["fire","fire/fire-ring",0.4,1.1],
 ["ice","ice/frost-nova",0.35,1.1],
 ["death","spawn/poof",0,0.65],
 ["dust","explosions/dirt-explosion",0,0.6]
];
const dst=join(root,"assets/fx/pixelfx");
mkdirSync(dst,{recursive:true});
const out={source_sha:sha,effects:{}};
for(const [key,id,from,to] of recipes){
 const fx=await loadEffect(id);
 const r=renderFrames(fx,{fps:30,actor:false,bg:"none",seed:4});
 const chosen=r.frames.filter(f=>f.t>=from-0.001&&f.t<=to+0.001);
 const step=Math.max(1,Math.ceil(Math.max(r.w,r.h)/96));
 const w=Math.ceil(r.w/step),h=Math.ceil(r.h/step),cols=Math.min(8,chosen.length),rows=Math.ceil(chosen.length/cols);
 const data=new Uint8ClampedArray(cols*w*rows*h*4);
 for(let i=0;i<chosen.length;i++) for(let y=0;y<h;y++) for(let x=0;x<w;x++){
   // Sample the strongest alpha within each pixel block, maintaining sharp edges.
   let best=0, at=-1;
   for(let yy=y*step;yy<Math.min((y+1)*step,r.h);yy++) for(let xx=x*step;xx<Math.min((x+1)*step,r.w);xx++){
      const j=(yy*r.w+xx)*4;
      if(chosen[i].clear[j+3]>best){best=chosen[i].clear[j+3];at=j;}
   }
   if(at>=0){const d=((Math.floor(i/cols)*h+y)*cols*w+(i%cols)*w+x)*4;data.set(chosen[i].clear.subarray(at,at+4),d);}
 }
 const png=encodePNG(cols*w,rows*h,data);
 writeFileSync(join(dst,key+".png"),png);
 out.effects[key]={id,w,h,cols,frames:chosen.length,pivot:fx.meta.origin.map(x=>x/step),fps:30,sha256:createHash("sha256").update(png).digest("hex"),source_window:[from,to],downsample:step};
}
writeFileSync(join(dst,"catalog.json"),JSON.stringify(out,null,2)+"\n");
for(const file of ["LICENSE","NOTICE.md"])writeFileSync(join(dst,file),readFileSync(join(src,file)));
writeFileSync(join(dst,"SOURCE.md"),"# PixelFX\nOriginal: https://github.com/patch-gg/pixelfx/tree/"+sha+"\nMIT, see LICENSE and NOTICE.md. Eight selected effect-only transparent sheets; no actor, no gallery font. See catalog.json for source IDs, frame windows, pivots, dimensions and SHA-256. Offline generator: tools/build_pixel_fx.mjs.\n");
console.log("PIXEL_FX_ASSETS_OK",Object.keys(out.effects).length);
