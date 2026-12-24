const {chromium}=require('playwright');const fs=require('fs');
const [,,mode,mapsA,viewsA,framesA,prof]=process.argv;
const init=(mode)=>{
 if(typeof WebGL2RenderingContext==='undefined')return;
 const P=WebGL2RenderingContext.prototype,g=window.__gl={n:{}};
 const add=(k,b=1)=>{g.n[k]=(g.n[k]||0)+b};
 if(mode==='count'){
  for(const k of Object.getOwnPropertyNames(P)){const d=Object.getOwnPropertyDescriptor(P,k);if(typeof d.value!=='function')continue;
   const o=d.value;P[k]=function(...a){add('calls');add(k);
    if(k==='bufferData'||k==='bufferSubData'){const s=k==='bufferData'?a[1]:a[2];let n=typeof s==='number'?0:s?.byteLength||0;if(k==='bufferData'&&a[4])n=a[4]*(s.BYTES_PER_ELEMENT||1);if(k==='bufferSubData'&&a[4])n=a[4]*(s.BYTES_PER_ELEMENT||1);add('bufferBytes',n)}
    if(k.startsWith('drawElements')){add('draws');add('elements',a[1]*(k.endsWith('Instanced')?a[4]:1))}
    if(k.startsWith('drawArrays')){add('draws');add('arrayVerts',a[2]*(k.endsWith('Instanced')?a[3]:1))}
    return o.apply(this,a)}}
 }else if(mode==='nodraw'){for(const k of['drawElements','drawArrays','drawElementsInstanced','drawArraysInstanced'])P[k]=function(){}}
};
(async()=>{
 const b=await chromium.launch({args:['--ignore-gpu-blocklist','--disable-frame-rate-limit','--disable-gpu-vsync','--no-sandbox']});
 for(const v of viewsA.split(','))for(const m of mapsA.split(',')){
  const ctx=await b.newContext({viewport:{width:1280,height:800},deviceScaleFactor:mode==='nodraw'?1:1});const p=await ctx.newPage();
  p.on('pageerror',e=>console.log('ERR',m,String(e).slice(0,300)));p.on('console',c=>{if(c.type()==='error')console.log('CON',m,c.text().slice(0,200))});
  await p.addInitScript(init,mode);
  await p.goto((process.env.BASE||'http://127.0.0.1:8901')+'/t.html');
  const idle=await p.evaluate(([m,v])=>go(m,v),[m,v]);
  const c=await ctx.newCDPSession(p);await c.send('Performance.enable');
  const M=async()=>Object.fromEntries((await c.send('Performance.getMetrics')).metrics.map(x=>[x.name,x.value]));
  if(mode==='shot'){await p.screenshot({path:`/tmp/web-${m}-${v}.png`});await ctx.close();continue}
  const n=+framesA;await p.evaluate(n=>fly(n),30);
  if(prof){await c.send('Profiler.enable');await c.send('Profiler.setSamplingInterval',{interval:200});await c.send('Profiler.start')}
  const a=await M();const r=await p.evaluate(n=>fly(n),n);const z=await M();
  if(prof){const {profile}=await c.send('Profiler.stop');fs.writeFileSync(`/tmp/prof-${m}-${v}.json`,JSON.stringify(profile))}
  const per=k=>+((z[k]-a[k])*1000/r.frames).toFixed(3);
  const gl=Object.fromEntries(Object.entries(r.gl).map(([k,x])=>[k,+(x/r.frames).toFixed(1)]).sort((a,b)=>b[1]-a[1]));
  console.log(JSON.stringify({mode,m,v,idle,frames:r.frames,wall:+r.wallMs.toFixed(2),work:+r.workMs.toFixed(3),label:r.labelMs,place:r.placeMs,reused:r.reused,task:per('TaskDuration'),script:per('ScriptDuration'),layout:per('LayoutDuration'),heapMB:Math.round(z.JSHeapUsedSize/1e6),gl}));
  await ctx.close()}
 await b.close()})();
