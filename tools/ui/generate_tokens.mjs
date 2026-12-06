// Phase 6 candidate generation; legacy HTML data remains historical.
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {resolve} from 'node:path';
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
function generate(doc,t,get){
 const sizes=Object.fromEntries(Object.keys(t).filter(k=>!["status","colors"].includes(k)).map(k=>[k,get("phase6."+k)]));
 const fractional=k=>k.startsWith('zoom')||k.endsWith('_alpha')||k.endsWith('_factor');
 for(const [k,v] of Object.entries(sizes))if(!Number.isFinite(v)||v<=0||v>1024||(!fractional(k)&&!Number.isInteger(v))||((k.endsWith('_alpha')||k.endsWith('_factor'))&&v>1))throw Error('invalid logical token '+k);
 if(sizes.zoom_min>=sizes.zoom_max)throw Error('zoom range');
 const colors=Object.fromEntries(Object.keys(t.colors).map(k=>[k,get('phase6.colors.'+k)]));
 for(const [k,v] of Object.entries(colors))if(!/^#[0-9a-f]{6}$/i.test(v))throw Error('invalid color '+k);
 const gd=['extends RefCounted','## Generated candidate; do not edit.'].concat(Object.entries(sizes).map(([k,v])=>'const '+k.toUpperCase()+' = '+(fractional(k)?Number(v).toFixed(2):v)),Object.entries(colors).map(([k,v])=>'const '+k.toUpperCase()+' = Color("'+v+'")')).join('\n')+'\n';
 const col=k=>'Color('+colors[k].slice(1).match(/../g).map(x=>(parseInt(x,16)/255).toFixed(6)).join(', ')+', 1)';
 const style=(id,bg,border,width,fill=true)=>['[sub_resource type="StyleBoxFlat" id="'+id+'"]','bg_color = '+col(bg),'border_color = '+col(border),...['left','top','right','bottom'].map(s=>'border_width_'+s+' = '+width),'draw_center = '+fill,...['left','top','right','bottom'].map(s=>'content_margin_'+s+' = '+sizes.tight+'.0')].join('\n');
 const theme=['[gd_resource type="Theme" load_steps=7 format=3]',style('Normal','surface','frame',2),style('Hover','surface','text',2),style('Pressed','world','selected',2),style('Disabled','world','edge_locked',2),style('Focus','surface','focus',2,false),style('Panel','surface','frame',2),'[resource]','default_font_size = '+sizes.body,...['normal','hover','pressed','disabled','focus'].map(k=>'Phase6Button/styles/'+k+' = SubResource("'+k[0].toUpperCase()+k.slice(1)+'")'),'Phase6Button/base_type = &"Button"','Phase6Panel/base_type = &"PanelContainer"','Phase6Panel/styles/panel = SubResource("Panel")','Phase6Button/colors/font_color = '+col('text'),'Phase6Button/colors/font_disabled_color = '+col('muted'),'Label/colors/font_color = '+col('text')].join('\n\n')+'\n';
 return {'assets/ui/generated/phase6_tokens.gd':gd,'assets/ui/generated/arkanoid_theme.tres':theme};
}
const outputs=generate(doc,t,get);
for(const [path,content] of Object.entries(outputs)){const full=resolve(root,path);if(process.argv.includes('--check')){if(readFileSync(full,'utf8')!==content)throw Error('drift: '+path);}else writeFileSync(full,content);}
console.log('ARKANOID_PHASE6_TOKENS_OK');
