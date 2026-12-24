import fs from 'node:fs';import http from 'node:http';import path from 'node:path';
import {createRequire} from 'node:module';
const {chromium}=createRequire(import.meta.url)('playwright');
const [,,suite,filter='']=process.argv;
const tests=path.join(suite,'render/tests');
const dist='/home/user/ref/cap/node_modules/maplibre-gl/dist',rtl='/home/user/ref/cap/node_modules/@mapbox/mapbox-gl-rtl-text/dist/mapbox-gl-rtl-text.js';
const html=`<!doctype html><script type=module>import * as m from '/dist/maplibre-gl.mjs';const g=m.default??m;await g.setRTLTextPlugin(new URL('/rtl.js',location).href,false);window.g=g;</script><style>body{margin:0}</style><div id=m></div>`;
const srv=http.createServer((q,r)=>{const u=new URL(q.url,'http://l').pathname;
 if(u==='/')return r.writeHead(200,{'content-type':'text/html'}).end(html);
 const f=u==='/rtl.js'?rtl:path.join(dist,u.replace('/dist/',''));
 if(!fs.existsSync(f))return r.writeHead(404).end();r.writeHead(200,{'content-type':'text/javascript'}).end(fs.readFileSync(f));}).listen(0,'127.0.0.1');
await new Promise(d=>srv.once('listening',d));
const local=v=>typeof v==='string'?v.replace(/^local:\/\//,'http://127.0.0.1:3900/'):Array.isArray(v)?v.map(local):v&&typeof v==='object'?Object.fromEntries(Object.entries(v).map(([k,x])=>[k,local(x)])):v;
const px=process.env.HTTPS_PROXY;
const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-web-security'],proxy:px?{server:px,bypass:'127.0.0.1,localhost'}:undefined});
const ids=[];const walk=d=>{for(const e of fs.readdirSync(d,{withFileTypes:true}))if(e.isDirectory())walk(path.join(d,e.name));else if(e.name==='style.json')ids.push(path.relative(tests,d));};walk(tests);
for(const id of ids.sort()){if(filter&&!filter.split(',').some(f=>id.startsWith(f)))continue;
 const st=JSON.parse(fs.readFileSync(path.join(tests,id,'style.json')));const t=st.metadata?.test??{};
 const [w,h,pr]=[t.width??512,t.height??512,t.pixelRatio??1];
 const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:1});
 p.on('console',m=>m.type()==='error'&&console.log(id,m.text().slice(0,200)));p.on('pageerror',e=>console.log(id,e.message));
 try{await p.goto(`http://127.0.0.1:${srv.address().port}/`);await p.waitForFunction(()=>window.g?.Map,null,{timeout:20000});
 const png=await p.evaluate(async([style,w,h,pr,mp,pan])=>{const el=document.getElementById('m');el.style.cssText=`width:${w}px;height:${h}px`;
  const map=new g.Map({container:'m',style,pixelRatio:pr,maxPitch:mp,fadeDuration:pan?300:0,attributionControl:false,interactive:false,center:style.center,zoom:style.zoom,bearing:style.bearing??0,pitch:style.pitch??0,canvasContextAttributes:{preserveDrawingBuffer:true,antialias:true}});
  map.on('error',e=>console.error('map error '+(e.error?.message??e)));
  await Promise.race([new Promise(d=>map.once('idle',d)),new Promise(d=>setTimeout(d,90000))]);await new Promise(d=>setTimeout(d,300));
  const frames=[];if(pan){const W=512*2**style.zoom,la=style.center[1]*Math.PI/180;const x0=(style.center[0]+180)/360*W,y0=(1-Math.log(Math.tan(la)+1/Math.cos(la))/Math.PI)/2*W;
   for(let k=0;k<=pan[2];k++){const x=x0+k*pan[0],y=y0+k*pan[1];map.jumpTo({zoom:style.zoom+(k+1)*(pan[3]??0),bearing:(style.bearing??0)+(k+1)*(pan[4]??0),center:[x/W*360-180,Math.atan(Math.sinh(Math.PI*(1-2*y/W)))*180/Math.PI]});
    const t=performance.now();while(performance.now()-t<100){map.triggerRepaint();await new Promise(d=>requestAnimationFrame(d));}
    frames.push(map.getCanvas().toDataURL('image/png'));}window.frames_=frames;}
  return map.getCanvas().toDataURL('image/png');},[local(st),w,h,pr,t.maxPitch??60,t.pan]);
 fs.writeFileSync(path.join(tests,id,'expected.png'),Buffer.from(png.split(',')[1],'base64'));if(t.pan){const fr=await p.evaluate(()=>window.frames_);fr.forEach((f,k)=>fs.writeFileSync(path.join(tests,id,'f'+k+'.png'),Buffer.from(f.split(',')[1],'base64')));}console.log('captured',id);}catch(e){console.log('FAIL',id,e.message.slice(0,300));}
 await p.close();}
await b.close();srv.close();
