import {spawn,execSync} from 'node:child_process';import {writeFileSync} from 'node:fs';
const [,,url,name,after='15000']=process.argv;
const p=spawn('safaridriver',['-p','4999'],{stdio:'ignore'});const wait=(ms)=>new Promise(r=>setTimeout(r,ms));await wait(2500);
const call=async(m,u,b)=>{const r=await fetch(`http://127.0.0.1:4999${u}`,{method:m,body:b&&JSON.stringify(b),headers:{'content-type':'application/json'},signal:AbortSignal.timeout(60000)});const j=await r.json();if(!r.ok)throw Error(JSON.stringify(j.value).slice(0,400));return j.value};
process.on('uncaughtException',(e)=>{console.log('STOP',String(e).slice(0,300));p.kill();process.exit(1)});
const s=await call('POST','/session',{capabilities:{alwaysMatch:{browserName:'safari'}}});const b='/session/'+s.sessionId;
await call('POST',b+'/url',{url});await wait(+after);
const run=(x)=>call('POST',b+'/execute/sync',{args:[],script:'return ('+x+')'});
console.log(await run('window.out?out.join("\\n"):JSON.stringify([seen.errors,seen.map.length,seen.flutter.map(c=>c.isContextLost()),vmapAsk("state")]).slice(0,3000)'), await run('[innerWidth,innerHeight,devicePixelRatio,document.visibilityState].join()'));
writeFileSync(name+'-driver.png',Buffer.from(await call('GET',b+'/screenshot'),'base64'));
try{execSync(`screencapture -x ${name}-screen.png`)}catch(e){console.log('no screen',String(e))}
await call('DELETE',b);p.kill();process.exit();
