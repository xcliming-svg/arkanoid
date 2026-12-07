// Read-only source audit. No copied or generated image files.
import {readFileSync,readdirSync,existsSync} from 'node:fs';
import {join,relative} from 'node:path';
import {createHash} from 'node:crypto';
import {inflateSync} from 'node:zlib';

const sha=b=>createHash('sha256').update(b).digest('hex');
const atlas='GuiAssets/GuiAssets/sprites/gdp_styles.png';
const slot='assets/slot-border-palettes/stone/b/slot.png';
const stored='assets/slot-border-palettes/stone/b/selected.png';
const normal='assets/gui/original/normal.png';
const management='assets/gui-management-assets/normal.png';
const guiStates=['normal','hover','pressed','disabled','focus','panel','popup','arrow','lock'];
const cursors=['arrow','hand','crosshair','sword','magnifier','hourglass','text','resize_h','resize_v','move','forbidden','grab','target','pickaxe','talk'];
export const guiAuditPaths=[atlas,'GuiAssets/GuiAssets/sprites/gdp_icons.png',slot,stored,
 ...guiStates.map(k=>'assets/gui/original/'+k+'.png'),
 ...['normal','hover','pressed','disabled'].map(k=>'assets/original-gui-profiles/b/buttons/'+k+'.png'),
 'assets/original-gui-profiles/b/focus.png','assets/original-gui-profiles/b/slot.png','assets/original-gui-profiles/b/selected.png','assets/slot-border-palettes/stone/base/slot.png','assets/slot-border-palettes/stone/base/selected.png','assets/fixed-slot-source.png',
 ...['normal','hover','pressed','disabled'].map(k=>'assets/gui-management-assets/'+k+'.png'),
 ...['frame','fill'].flatMap(k=>['','-32'].map(n=>'assets/hud/floor-hp-'+k+n+'.png')),
 ...['coin','skull','lock','check','exclamation','cross','arrow_down','arrow_right','hammer','home','gear','menu','clock','shield','plus','minus','key',...cursors.map(k=>'cursor_'+k)].map(k=>'pixel-cursors-icons-r4/x1/'+k+'.png')];

export function crc32(b){let c=0xffffffff;for(const n of b){c^=n;for(let k=0;k<8;k++)c=(c>>>1)^((c&1)?0xedb88320:0);}return(c^0xffffffff)>>>0;}
function paeth(a,b,c){const p=a+b-c,pa=Math.abs(p-a),pb=Math.abs(p-b),pc=Math.abs(p-c);return pa<=pb&&pa<=pc?a:pb<=pc?b:c;}
export function decodePng(bytes){
 if(!bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])))throw Error('PNG signature');
 let w,h,depth,type,plte,trns,ended=false;const idat=[];
 for(let p=8;p<bytes.length;){if(p+12>bytes.length)throw Error('truncated chunk');const n=bytes.readUInt32BE(p),end=p+12+n;if(end>bytes.length)throw Error('truncated data');const tag=bytes.toString('ascii',p+4,p+8),d=bytes.subarray(p+8,p+8+n);
  if(crc32(bytes.subarray(p+4,p+8+n))!==bytes.readUInt32BE(p+8+n))throw Error('CRC '+tag);
  if(tag==='IHDR'){if(n!==13)throw Error('IHDR length');w=d.readUInt32BE(0);h=d.readUInt32BE(4);depth=d[8];type=d[9];if(d[10]||d[11]||d[12])throw Error('unsupported PNG mode');}
  else if(tag==='PLTE')plte=d;else if(tag==='tRNS')trns=d;else if(tag==='IDAT')idat.push(d);else if(tag==='IEND'){ended=true;break;}p=end;
 }
 const channels={0:1,2:3,3:1,4:2,6:4}[type];
 if(!ended||!w||!h||w*h>16000000||!channels||!(depth===8||([0,3].includes(type)&&[1,2,4].includes(depth))))throw Error('unsupported PNG layout');
 const stride=Math.ceil(w*channels*depth/8),bpp=Math.max(1,Math.ceil(channels*depth/8)),raw=inflateSync(Buffer.concat(idat),{maxOutputLength:(stride+1)*h});
 if(raw.length!==(stride+1)*h)throw Error('scanline length');
 const rgba=Buffer.alloc(w*h*4);let prev=Buffer.alloc(stride);
 for(let y=0;y<h;y++){
  const p=y*(stride+1),f=raw[p],row=Buffer.alloc(stride);if(f>4)throw Error('filter');
  for(let x=0;x<stride;x++){const a=x>=bpp?row[x-bpp]:0,b=prev[x],c=x>=bpp?prev[x-bpp]:0;row[x]=(raw[p+x+1]+[0,a,b,Math.floor((a+b)/2),paeth(a,b,c)][f])&255;}
  const sample=k=>depth===8?row[k]:(row[Math.floor(k*depth/8)]>>>(8-depth-(k*depth%8)))&((1<<depth)-1);
  for(let x=0;x<w;x++){
   const o=(y*w+x)*4,i=x*channels;let r,g,b,a=255;
   if(type===3){const k=sample(i);if(!plte||k*3+2>=plte.length)throw Error('palette index');r=plte[k*3];g=plte[k*3+1];b=plte[k*3+2];a=trns?.[k]??255;}
   else if(type===0||type===4){const v=sample(i);r=g=b=Math.round(v*255/((1<<depth)-1));if(type===4)a=sample(i+1);else if(trns&&v===trns.readUInt16BE(0))a=0;}
   else {r=sample(i);g=sample(i+1);b=sample(i+2);if(type===6)a=sample(i+3);else if(trns&&r===trns.readUInt16BE(0)&&g===trns.readUInt16BE(2)&&b===trns.readUInt16BE(4))a=0;}
   rgba.set([r,g,b,a],o);
  }prev=row;
 }return {w,h,rgba,depth,type};
}
const count=(m,k)=>m[k]=(m[k]??0)+1;
export function metrics({w,h,rgba,depth,type}){
 const palette={},rings=[{},{},{},{}],alpha={zero:0,partial:0,opaque:0};let x0=w,y0=h,x1=0,y1=0;
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const i=(y*w+x)*4,a=rgba[i+3],k=rgba.subarray(i,i+4).toString('hex');count(palette,k);
  const ring=Math.min(x,y,w-1-x,h-1-y);if(ring<4)count(rings[ring],k);
  if(a===0)alpha.zero++;else{if(a===255)alpha.opaque++;else alpha.partial++;x0=Math.min(x0,x);y0=Math.min(y0,y);x1=Math.max(x1,x+1);y1=Math.max(y1,y+1);}
 }
 return {w,h,depth,type,rgbaSha256:sha(rgba),alpha,ink:alpha.zero===w*h?null:[x0,y0,x1,y1],transparentMargins:alpha.zero===w*h?null:[x0,y0,w-x1,h-y1],palette,rings};
}
function difference(a,b){if(a.length!==b.length)return {same:false,reason:'byte length',a:a.length,b:b.length};let pixels=0,channels=0,max=0;for(let i=0;i<a.length;i+=4){let hit=false;for(let c=0;c<4;c++){const d=Math.abs(a[i+c]-b[i+c]);if(d){channels++;hit=true;max=Math.max(max,d);}}if(hit)pixels++;}return {same:pixels===0,pixels,channels,max};}
// Explicit premultiplied Canvas model. Runtime oracle detects any rounding divergence.
export function canvasModel(raw){const a=Buffer.from(raw);for(let i=0;i<a.length;i+=4){const n=a[i+3];if(n===0)a.fill(0,i,i+3);else if(n!==255)for(let c=0;c<3;c++)a[i+c]=Math.round(Math.round(a[i+c]*n/255)*255/n);}return a;}
export function hover(a,f){for(let i=0;i<a.length;i+=4)if(a[i+3])for(let c=0;c<3;c++)a[i+c]=Math.min(255,Math.round(a[i+c]*f));return a;}
const resumePalette={'13,13,17':[22,25,27],'47,42,52':[43,47,54],'35,28,38':[39,43,50],'71,67,79':[57,61,68],'96,90,102':[70,75,82],'184,178,191':[70,75,82],'0,0,0':[39,43,50],'31,31,31':[43,47,54],'32,32,32':[43,47,54]};
export function resume(a){for(let i=0;i<a.length;i+=4){const alpha=a[i+3];if(!alpha)continue;const rgb=resumePalette[[a[i],a[i+1],a[i+2]].join(',')]??[a[i],a[i+1],a[i+2]];for(let c=0;c<3;c++)a[i+c]=Math.round((rgb[c]*alpha+[43,47,54][c]*(255-alpha))/255);a[i+3]=255;}return a;}
function selection(a,w,h){
 const entries=new Map(),eligible=[];for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const ring=Math.min(x,y,w-1-x,h-1-y),i=(y*w+x)*4;if((ring!==1&&ring!==2)||a[i+3]!==255)continue;
  const rgb=[a[i],a[i+1],a[i+2]],luma=rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722;if(luma<65)continue;
  const key=rgb.join(','),entry=entries.get(key)??{luma,count:0};entry.count++;entries.set(key,entry);eligible.push({i,luma});
 }
 const dominant=[...entries.values()].sort((a,b)=>b.count-a.count).slice(0,2).sort((a,b)=>a.luma-b.luma);
 if(dominant.length!==2||dominant[1].luma-dominant[0].luma<1)throw Error('selection palette not detected');
 const dark=[173,149,101],light=[224,197,138];for(const {i,luma} of eligible){const t=(luma-dominant[0].luma)/(dominant[1].luma-dominant[0].luma);for(let c=0;c<3;c++)a[i+c]=Math.round(Math.max(0,Math.min(255,dark[c]+(light[c]-dark[c])*t)));}return a;
}
function exactCrops(a,b){const matches=[];if(b.w>a.w||b.h>a.h)return matches;
 for(let y=0;y<=a.h-b.h;y++)for(let x=0;x<=a.w-b.w;x++){let yes=true;for(let j=0;j<b.h;j++){const p=((y+j)*a.w+x)*4;if(!a.rgba.subarray(p,p+b.w*4).equals(b.rgba.subarray(j*b.w*4,(j+1)*b.w*4))){yes=false;break;}}if(yes)matches.push([x,y,b.w,b.h]);}
 return matches;
}
function paletteRelation(a,b){
 if(!a||!b||a.w!==b.w||a.h!==b.h)return {comparable:false};
 const table=new Map();let alphaMismatches=0,changed=0;
 for(let i=0;i<a.rgba.length;i+=4){const from=a.rgba.subarray(i,i+4).toString('hex'),to=b.rgba.subarray(i,i+4).toString('hex');if(from!==to)changed++;if(a.rgba[i+3]!==b.rgba[i+3])alphaMismatches++;const values=table.get(from)??new Set();values.add(to);table.set(from,values);}
 return {comparable:true,changedPixels:changed,alphaMismatches,deterministicPalette:[...table.values()].every(v=>v.size===1),mapping:Object.fromEntries([...table].map(([k,v])=>[k,[...v]]))};
}
// A match is geometric/palette evidence, not by itself a source-author declaration.
function nineSlicePalette(source,rect,target,margins){
 const [sx,sy,sw,sh]=rect,[l,t,r,b]=margins;
 if(!source||!target||sw<=l+r||sh<=t+b||target.w<=l+r||target.h<=t+b||sx<0||sy<0||sx+sw>source.w||sy+sh>source.h)return null;
 const axis=(p,n,m,lo,hi)=>p<lo?p:p>=n-hi?m-(n-p):lo+Math.floor((p-lo+.5)*(m-lo-hi)/(n-lo-hi));
 const map=new Map(),reverse=new Map(),colors=new Map();
 for(let y=0;y<target.h;y++)for(let x=0;x<target.w;x++){
  const u=sx+axis(x,target.w,sw,l,r),v=sy+axis(y,target.h,sh,t,b),i=(v*source.w+u)*4,j=(y*target.w+x)*4;
  const from=source.rgba.readUInt32BE(i),to=target.rgba.readUInt32BE(j);
  if(map.has(from)&&map.get(from)!==to)return null;
  map.set(from,to);if(!reverse.has(to))reverse.set(to,new Set());reverse.get(to).add(from);
 }
 const hex=n=>n.toString(16).padStart(8,'0');
 return {rect,margins,palette:Object.fromEntries([...map].map(([k,v])=>[hex(k),hex(v)])),distinctInput:map.size,distinctOutput:reverse.size,oneToOne:map.size===reverse.size};
}
function searchSlotGeometry(source,target){
 // Limit to plausible 4px nine-slice square source and require two-way palette mapping.
 const results=[];if(!source||!target)return results;
 const targetPalette=Object.keys(metrics(target).palette).length;
 for(let n=9;n<=20;n++)for(let y=0;y+n<=source.h;y++)for(let x=0;x+n<=source.w;x++){
  // Four-pixel corners are invariant. Reject inconsistent palette mapping early.
  const l=4,t=4,r=4,b=4,m=new Map(),reverse=new Map();let ok=true;
  for(const [dx,dy] of [[0,0],[1,0],[1,1],[2,2],[3,3],[target.w-1,0],[target.w-2,1],[target.w-3,2],[target.w-1,target.h-1],[target.w-2,target.h-2],[0,target.h-1],[1,target.h-2]]){
   const u=dx<4?dx:n-(target.w-dx),v=dy<4?dy:n-(target.h-dy),from=source.rgba.readUInt32BE(((y+v)*source.w+x+u)*4),to=target.rgba.readUInt32BE((dy*target.w+dx)*4);
   if((m.has(from)&&m.get(from)!==to)||(reverse.has(to)&&reverse.get(to)!==from)){ok=false;break;}m.set(from,to);reverse.set(to,from);
  }
  if(!ok)continue;
  const fit=nineSlicePalette(source,[x,y,n,n],target,[l,t,r,b]);
  if(fit?.oneToOne&&fit.distinctOutput===targetPalette)results.push(fit);
 }
 return results;
}
function derivedLineage(decoded){
 const a=decoded.get(atlas),icons=decoded.get('GuiAssets/GuiAssets/sprites/gdp_icons.png'),arrow=decoded.get('assets/gui/original/arrow.png');
 const activeSlot=decoded.get(slot),profileSlot=decoded.get('assets/original-gui-profiles/b/slot.png');
 const targets=['normal','hover','pressed','disabled','focus'];const rects={normal:[1,29,13,13],hover:[1,15,13,13],pressed:[1,57,13,13],disabled:[1,1,13,13],focus:[15,1,13,13]};
 const purchase=targets.map(state=>{const p=state==='focus'?'assets/original-gui-profiles/b/focus.png':'assets/original-gui-profiles/b/buttons/'+state+'.png';const d=decoded.get(p),matches=[];for(const m of [[4,3,3,3],[3,3,3,3],[4,4,4,4],[2,2,2,2],[3,4,4,3]]){const fit=nineSlicePalette(a,rects[state],d,m);if(fit)matches.push(fit);}return {state,path:p,matches};});
 return {
  slotSquare4px:searchSlotGeometry(a,profileSlot),
  activeSlotSquare4px:searchSlotGeometry(a,activeSlot),
  purchase,arrowExactIconsCrops:icons&&arrow?exactCrops(icons,arrow):[]
 };
}

function themeInventory(demo){
 const base=join(demo,'GuiAssets','GuiAssets'),root=join(demo,'GuiAssets'),theme=join(base,'gdp_theme.tres');
 const refs=[],slots={},resources={},themeBytes=readFileSync(theme),txt=themeBytes.toString('utf8');
 const roles=/^(Button|CheckBox|CheckButton|HScrollBar|VScrollBar|HSlider|VSlider|OptionButton|Panel|PanelContainer|PopupPanel|PopupMenu)\//;
 for(const m of txt.matchAll(/^([^\r\n=]+?)\s*=\s*(ExtResource|SubResource)\("([^"]+)"\)/gm))if(roles.test(m[1]))slots[m[1].trim()]={kind:m[2],id:m[3]};
 const ids=new Set(Object.values(slots).map(x=>x.id));
 function caseExact(rel){let dir=root;for(const part of rel.split('/')){if(!existsSync(dir)||!readdirSync(dir).includes(part))return false;dir=join(dir,part);}return true;}
 for(const m of txt.matchAll(/^\[ext_resource type="([^"]+)"[^\r\n]*?path="res:\/\/([^"]+)"[^\r\n]*?id="([^"]+)"\]/gm)){
  const file=join(root,m[2]);const item={id:m[3],type:m[1],path:m[2],exists:existsSync(file),caseExact:caseExact(m[2])};refs.push(item);
  if(ids.has(m[3])&&item.exists&&file.endsWith('.tres')){const bytes=readFileSync(file);resources[m[3]]={...item,sha256:sha(bytes),properties:bytes.toString('utf8').split(/\r?\n/).filter(l=>/^(region(?:_rect)?|atlas|texture|(?:texture_)?margin_|content_margin_|axis_stretch_|draw_center)/.test(l))};}
 }
 for(const m of txt.matchAll(/^\[sub_resource type="([^"]+)" id="([^"]+)"\]\r?\n([\s\S]*?)(?=^\[|$(?![\s\S]))/gm))if(ids.has(m[2]))resources[m[2]]={type:m[1],properties:m[3].split(/\r?\n/).filter(l=>/^(region(?:_rect)?|atlas|texture|(?:texture_)?margin_|content_margin_|axis_stretch_|draw_center)/.test(l))};
 return {sha256:sha(themeBytes),slots,resources,refs};
}
export async function runGuiAssetsAudit({demo,ev,until,check,report}){
 const decoded=new Map(),assets=[],errors=[],historical=new Map(JSON.parse(readFileSync(join(demo,'assets','manifest.json'),'utf8')).assets.map(a=>[decodeURIComponent(a.url),a.sha256.toLowerCase()]));
 for(const path of guiAuditPaths){try{const bytes=readFileSync(join(demo,path));const d=decodePng(bytes);decoded.set(path,d);const hash=sha(bytes),expected=historical.get(path)??null;assets.push({path,fileSha256:hash,historicalManifestSha256:expected,historicalHashMatches:expected===null?null:hash===expected,...metrics(d)});}catch(e){errors.push({path,error:e.message});}}
 const a=decoded.get(atlas);if(a)for(const item of assets.filter(x=>x.path.startsWith('assets/gui/original/')||x.path===slot||x.path===stored||x.path.startsWith('assets/original-gui-profiles/b/')||x.path==='assets/fixed-slot-source.png')){item.exactAtlasCrops=exactCrops(a,decoded.get(item.path));}
 const lineagePairs=[['assets/original-gui-profiles/b/slot.png',slot],[slot,stored],['assets/fixed-slot-source.png',slot],['assets/original-gui-profiles/b/selected.png',stored]];
 report.guiAudit={assets,errors,derivedLineage:derivedLineage(decoded),paletteRelations:lineagePairs.map(([from,to])=>({from,to,...paletteRelation(decoded.get(from),decoded.get(to))})),theme:themeInventory(demo),rights:{guiAssets:'Publisher Generic Dark Pixel UI CC0: https://flatus.itch.io/generic-dark-pixel-ui; exact local asset lineage pending; no deployment',willosuna:'game use/modify allowed; public image redistribution not cleared'},deployedPngSha256:null};
 check('GUI audit source PNG CRC/decoding',errors.length===0,errors);
 const mismatches=assets.filter(a=>a.historicalHashMatches===false).map(a=>a.path);check('GUI audit historical manifest SHA256',mismatches.length===0,mismatches);
 const paths=[slot,stored,normal,management,'assets/gui/original/pressed.png','assets/gui/original/disabled.png'];
 const expr='(async()=>{const wrap=document.getElementById("wrap"),hud=document.getElementById("castleControls"),url=(e,k)=>getComputedStyle(e).getPropertyValue(k).trim().replace(/^url\\(["\\x27]?|["\\x27]?\\)$/g,"");const derived={selected:selectedFrameSource(activeHudProfile().slot),hover:url(wrap,"--ga-hover"),managementHover:url(hud,"--gui-management-hover")};for(const k of ["normal","hover","pressed","disabled"])derived["resume_"+k]=url(wrap,"--resume-"+k);if(Object.values(derived).some(u=>!u.startsWith("blob:")))return null;const rgba=async src=>{const im=await loadImage(new Image(),src),c=document.createElement("canvas");c.width=im.naturalWidth;c.height=im.naturalHeight;const g=c.getContext("2d",{willReadFrequently:true});g.imageSmoothingEnabled=false;g.drawImage(im,0,0);return {w:c.width,h:c.height,rgba:Array.from(g.getImageData(0,0,c.width,c.height).data)}};return {derived:Object.fromEntries(await Promise.all(Object.entries(derived).map(async ([k,u])=>[k,await rgba(u)]))),inputs:Object.fromEntries(await Promise.all('+JSON.stringify(paths)+'.map(async p=>[p,await rgba(p)]))),factor:hoverBrightness(),profile:activeHudProfile(),grid:wrap.dataset.logicalGrid,dpr:devicePixelRatio,screen:wrap.dataset.screen,viewport:[innerWidth,innerHeight],state:{coins:coins(),hp:castleHP,kills,slots:[...equipped],runSlots:[...runSlots],ranks:{...ranks}}};})()';
 const browser=await until(()=>ev(expr),25000);
 const inputs=paths.map(path=>{const d=decoded.get(path),live=browser.inputs[path];if(!d||!live)throw Error('missing decoded '+path);const raw=Buffer.from(live.rgba);return {path,dimensionsMatch:d.w===live.w&&d.h===live.h,rawVsCanvas:difference(d.rgba,raw),modeledVsCanvas:difference(canvasModel(d.rgba),raw),canvasRgbaSha256:sha(raw)};});
 const cases=[['selected',slot,(a,d)=>selection(a,d.w,d.h)],['hover',normal,a=>hover(a,browser.factor)],['managementHover',management,a=>hover(a,browser.factor)],...['normal','hover','pressed','disabled'].map(k=>['resume_'+k,'assets/gui/original/'+(k==='hover'?'normal':k)+'.png',a=>k==='hover'?hover(resume(a),browser.factor):resume(a)])];
 const comparisons=cases.map(([name,path,transform])=>{const d=decoded.get(path),live=browser.derived[name],expected=canvasModel(transform(canvasModel(d.rgba),d)),actual=Buffer.from(live.rgba),oracleInput=canvasModel(transform(Buffer.from(browser.inputs[path].rgba),d));return {name,path,w:d.w,h:d.h,dimensionsMatch:d.w===live.w&&d.h===live.h,expectedRgbaSha256:sha(expected),runtimeRgbaSha256:sha(actual),comparison:difference(expected,actual),browserDecodedInputComparison:difference(oracleInput,actual)};});
 report.guiAudit.runtime={factor:browser.factor,profile:browser.profile,grid:browser.grid,dpr:browser.dpr,screen:browser.screen,viewport:browser.viewport,state:browser.state,inputs,comparisons,storedVsRuntimeSelected:difference(decoded.get(stored).rgba,Buffer.from(browser.derived.selected.rgba))};
 check('GUI audit live b profile/grid32',browser.profile.size===40&&browser.grid==='32'&&browser.factor===1.25);
 check('GUI audit independent derived RGBA equality',comparisons.every(c=>c.dimensionsMatch&&c.comparison.same),comparisons);
}
