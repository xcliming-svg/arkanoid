// Phase 6 candidate generation; legacy HTML data remains historical.
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';
import {createHash} from 'node:crypto';
const root=fileURLToPath(new URL('../../',import.meta.url));
const raw=readFileSync(resolve(root,'docs/ui-design-system/DESIGN_TOKENS.json'),'utf8');
// Scan JSON objects before JSON.parse can discard duplicate keys.
function unique(s) {
 const stack=[]; let i=0;
 while(i<s.length){
  const c=s[i]; if(c==='"'){const start=i++;while(i<s.length){if(s[i++]==='\\'){i++;continue;}if(s[i-1]==='"')break;}let j=i;while(/\s/.test(s[j]??'x'))j++;if(s[j]===':'){const k=JSON.parse(s.slice(start,i)),a=stack.at(-1);if(!(a instanceof Set)||a.has(k))throw Error('duplicate/invalid key '+k);a.add(k);}continue;}
  if(c==='{')stack.push(new Set());else if(c==='[')stack.push(null);else if(c==='}'||c===']')stack.pop();i++;
 }
}
unique(raw);
const doc=JSON.parse(raw);
const t=doc.phase6;
const recipeRaw=readFileSync(resolve(root,'docs/ui-design-system/GUIASSETS_RECIPE.json'));
const recipe=JSON.parse(recipeRaw.toString('utf8'));
const assetManifest=JSON.parse(readFileSync(resolve(root,'docs/ui-design-system/GUIASSETS_GENERATED.json'),'utf8'));
const sha=b=>createHash('sha256').update(b).digest('hex');
if(sha(recipeRaw)!==assetManifest.recipeSha256)throw Error('GuiAssets recipe drift');
for(const [id,asset] of Object.entries(assetManifest.outputs)){
 if(!/^[a-z][a-z0-9_]*$/.test(id)||asset.resourcePath!=='res://assets/ui/approved/guiassets/'+id+'.png'||sha(readFileSync(resolve(root,asset.resourcePath.slice(6))))!==asset.pngSha256)throw Error('GuiAssets output drift '+id);
}
function get(path,seen=[]){
 if(seen.includes(path))throw Error('cyclic alias '+path);
 let v=path.split('.').reduce((a,k)=>a?.[k],doc);
 if(v===undefined)throw Error('missing '+path);
 if(typeof v==='string'&&/^\{[^}]+\}$/.test(v)){
  const dest=v.slice(1,-1),order=['primitive','semantic','component','layout','phase6'];
  if(order.indexOf(dest.split('.')[0])>order.indexOf(path.split('.')[0]))throw Error('forward alias '+path);
  return get(dest,[...seen,path]);
 }
 return v;
}
// Resource paths, crops and margins are constrained to the audited recipe/manifest.
function buildGuiTheme(sizes,colors,recipe,assetManifest){
 const require=(ok,msg)=>{if(!ok)throw Error(msg);};
 const plan=recipe.rolePlan, assets=assetManifest.outputs;
 require(recipe.license.spdx==='CC0-1.0'&&assetManifest.license.spdx==='CC0-1.0','GuiAssets license mismatch');
 require(Object.keys(recipe.outputs).sort().join(',')===Object.keys(assets).sort().join(','),'GuiAssets output set mismatch');
 const sideNames=['left','top','right','bottom'];
 const col=k=>'Color('+colors[k].slice(1).match(/../g).map(x=>(parseInt(x,16)/255).toFixed(6)).join(', ')+', 1)';
 const sections=[],properties=[],used=new Set();
 const flat=(id,bg,border,width,fill=true)=>['[sub_resource type="StyleBoxFlat" id="'+id+'"]','bg_color = '+col(bg),'border_color = '+col(border),...sideNames.map(s=>'border_width_'+s+' = '+width),'draw_center = '+fill,...sideNames.map(s=>'content_margin_'+s+' = '+sizes.tight+'.0')].join('\n');
 sections.push(flat('Focus','surface','focus',2,false),flat('Panel','surface','frame',2));
 function resource(id){
  require(/^[a-z][a-z0-9_]*$/.test(id)&&Object.hasOwn(assets,id),'unapproved texture '+id);
  const meta=assets[id];require(meta.resourcePath==='res://assets/ui/approved/guiassets/'+id+'.png'&&Number.isInteger(meta.w)&&meta.w>0&&Number.isInteger(meta.h)&&meta.h>0,'invalid texture metadata '+id);
  used.add(id);return 'ExtResource("tex_'+id+'")';
 }
 function textureStyle(role,state,texture,margins,padding){
  const res=resource(texture),meta=assets[texture],id=role+'_'+state;
  require(margins.length===4&&margins.every(v=>Number.isInteger(v)&&v>=0)&&margins[0]+margins[2]<meta.w&&margins[1]+margins[3]<meta.h,'invalid nine slice '+id);
  require(padding.length===4&&padding.every(v=>Number.isInteger(v)&&v>=0),'invalid content margins '+id);
  sections.push(['[sub_resource type="StyleBoxTexture" id="'+id+'"]','texture = '+res,...sideNames.map((s,i)=>'texture_margin_'+s+' = '+margins[i]+'.0'),...sideNames.map((s,i)=>'content_margin_'+s+' = '+padding[i]+'.0'),'axis_stretch_horizontal = 0','axis_stretch_vertical = 0','draw_center = true'].join('\n'));
  properties.push(role+'/styles/'+state+' = SubResource("'+id+'")');
 }
 const buttonRoles=['Phase6Button','Phase6Command','Phase6MenuButton','Phase6Compact','Phase6IconButton','Phase6Buy'];
 const expectedFamilies=['button','resume','resume','button','button','buy'];
 for(const [i,role] of buttonRoles.entries()){
  const spec=plan[role];require(spec?.family===expectedFamilies[i],'invalid family '+role);
  const pad=i>=3?sizes.button_compact_padding:role==='Phase6Button'?sizes.tight:sizes.button_padding;
  const vertical=sizes.tight;
  if(role==='Phase6Buy')require(spec.hitSize[0]===sizes.slot&&spec.hitSize[1]===sizes.purchase_height&&spec.productVisualSize[0]===sizes.slot&&spec.productVisualSize[1]===sizes.purchase_height,'purchase layout mismatch');
  properties.push(role+'/base_type = &"'+(role==='Phase6Button'?'Button':'Phase6Button')+'"');
  for(const state of ['normal','hover','pressed','hover_pressed','disabled'])textureStyle(role,state,spec.family+'_'+(state==='hover_pressed'?'pressed':state),spec.textureMargins,[pad,vertical,pad,vertical]);
  properties.push(role+'/styles/focus = SubResource("Focus")',role+'/constants/h_separation = '+sizes.button_icon_gap,role+'/font_sizes/font_size = '+(role==='Phase6MenuButton'?sizes.menu_text:sizes.body));
  const ink=role==='Phase6Buy'?'coin':'text';
  for(const state of ['font_color','font_hover_color','font_pressed_color','font_focus_color','font_hover_pressed_color'])properties.push(role+'/colors/'+state+' = '+col(ink));
  properties.push(role+'/colors/font_disabled_color = '+col('muted'));
 }
 properties.push('Phase6Panel/base_type = &"PanelContainer"','Phase6Panel/styles/panel = SubResource("Panel")','Label/colors/font_color = '+col('text'));
 for(const role of ['VScrollBar','HSlider','CheckButton']){
  const spec=plan[role];require(!!spec,'missing controls '+role);
  const pad=role==='VScrollBar'?sizes.tight:sizes.micro;
  for(const [state,id] of Object.entries(spec.styles??{}))textureStyle(role,state,id,spec.textureMargins,[pad,pad,pad,pad]);
  for(const [state,id] of Object.entries(spec.icons??{}))properties.push(role+'/icons/'+state+' = '+resource(id));
 }
 require(used.size===Object.keys(assets).length,'unused generated textures: '+Object.keys(assets).filter(x=>!used.has(x)).join(','));
 const ext=[...used].sort().map(id=>'[ext_resource type="Texture2D" path="'+assets[id].resourcePath+'" id="tex_'+id+'"]');
 return ['[gd_resource type="Theme" load_steps='+(1+ext.length+sections.length)+' format=3]',...ext,...sections,'[resource]\ndefault_font_size = '+sizes.body+'\n'+properties.join('\n')].join('\n\n')+'\n';
}

function generate(doc,t,get,recipe,assetManifest){
 const sizes=Object.fromEntries(Object.keys(t).filter(k=>!["status","colors"].includes(k)).map(k=>[k,get("phase6."+k)]));
 const fractional=k=>k.startsWith('zoom')||k.endsWith('_alpha')||k.endsWith('_factor');
 for(const [k,v] of Object.entries(sizes))if(!Number.isFinite(v)||v<=0||v>1024||(!fractional(k)&&!Number.isInteger(v))||((k.endsWith('_alpha')||k.endsWith('_factor'))&&v>1))throw Error('invalid logical token '+k);
 if(sizes.zoom_min>=sizes.zoom_max)throw Error('zoom range');
 const colors=Object.fromEntries(Object.keys(t.colors).map(k=>[k,get('phase6.colors.'+k)]));
 for(const [k,v] of Object.entries(colors))if(!/^#[0-9a-f]{6}$/i.test(v))throw Error('invalid color '+k);
 const gd=['extends RefCounted','## Generated candidate; do not edit.'].concat(Object.entries(sizes).map(([k,v])=>'const '+k.toUpperCase()+' = '+(fractional(k)?Number(v).toFixed(2):v)),Object.entries(colors).map(([k,v])=>'const '+k.toUpperCase()+' = Color("'+v+'")')).join('\n')+'\n';
 const theme=buildGuiTheme(sizes,colors,recipe,assetManifest);
 return {'assets/ui/generated/phase6_tokens.gd':gd,'assets/ui/generated/arkanoid_theme.tres':theme};
}
const outputs=generate(doc,t,get,recipe,assetManifest);
for(const [path,content] of Object.entries(outputs)){const full=resolve(root,path);if(process.argv.includes('--check')){if(readFileSync(full,'utf8')!==content)throw Error('drift: '+path);}else writeFileSync(full,content);}
console.log('ARKANOID_PHASE6_TOKENS_OK');
