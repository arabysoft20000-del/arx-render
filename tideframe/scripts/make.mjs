// Local renderer. A private process pipe carries code and returned frames.
import fs from 'node:fs'
import path from 'node:path'
import {spawn,spawnSync} from 'node:child_process'
import {frames,words} from './episode.mjs'
import {soundtrack} from './sound.mjs'
import {inspect,tool} from './study.mjs'

const action=process.argv[2]
if(!['test','draft','final','doctor'].includes(action))throw Error('Choose doctor, test, draft or final')
const width=action==='final'?1080:action==='draft'?540:360
if(!Number.isInteger(frames)||frames<2||frames>5400)throw Error('Set 2 to 5400 whole frames')
let end=0
for(const [a,b,text] of words){
 if(!(a>=end&&a<b&&b<=frames&&text.trim()&&Number.isInteger(a)&&Number.isInteger(b)))throw Error('Check caption spans')
 end=b
}
// Programs run only by full path, never from the current folder. Standard browser installs need no PATH change.
const installed=process.platform==='win32'?[process.env.ProgramFiles,process.env['ProgramFiles(x86)'],process.env.LOCALAPPDATA].filter(Boolean)
 .flatMap(d=>[path.join(d,'Google','Chrome','Application','chrome.exe'),path.join(d,'Microsoft','Edge','Application','msedge.exe')])
 :process.platform==='darwin'?['Google Chrome','Microsoft Edge','Chromium'].map(n=>'/Applications/'+n+'.app/Contents/MacOS/'+n):[]
const browser=['chrome','msedge','chromium','chromium-browser','google-chrome','Google Chrome','Microsoft Edge'].map(tool).find(Boolean)||
 installed.find(f=>path.isAbsolute(f)&&fs.existsSync(f))
if(!browser)throw Error('Install Chrome or Edge, or put a supported browser on PATH')
const ffmpeg=tool('ffmpeg')
for(let program of ['ffmpeg','ffprobe']){
 const file=tool(program)
 if(!file||spawnSync(file,['-version'],{stdio:'ignore'}).status!==0)throw Error('Install '+program+' on PATH')
}
let three=['.runtime/node_modules/three/build','.runtime'].find(p=>['three.core.js','three.module.js'].every(f=>fs.existsSync(path.join(p,f))))
if(!three)throw Error('Install the two matching Three modules as described in README.md')
for(const [option,required] of [['-encoders',['libx264','aac']],['-filters',['loudnorm','ebur128','tile']]]){
 const listing=spawnSync(ffmpeg,['-hide_banner',option],{encoding:'utf8'}).stdout||''
 for(const item of required)if(!listing.includes(' '+item+' '))throw Error('Missing FFmpeg component '+item)
}
console.log('Tools found. Browser:',path.basename(browser))
const exportsDir='exports'
fs.mkdirSync(exportsDir,{recursive:true})
const serial=1+Math.max(0,...fs.readdirSync(exportsDir).map(s=>Number(/^v(\d+)$/.exec(s)?.[1]||0)))
const id='v'+String(serial).padStart(3,'0')
const dest=path.join(exportsDir,id)
const preflight=action==='doctor'
if(!preflight)fs.mkdirSync(dest)
const temp=fs.mkdtempSync(path.join(preflight?exportsDir:dest,'scratch-'))
const profile=path.resolve(temp,'browser')
const jpg=path.join(temp,'%05d.jpg')
const initial=path.join(dest,'short.mp4')
let child,seq=0,sessionId,closed=false
let pending=new Map(),rest=''
function quit(){if(child&&child.exitCode===null&&!child.killed)child.kill()}
function stop(){
 closed=true
 for(const {reject,timer} of pending.values()){
  clearTimeout(timer);reject(Error('Browser connection ended. Check browser permissions and graphics support.'))
 }
 pending.clear()
}
function ask(method,params={}){
 if(closed)throw Error('The local browser closed before returning a frame')
 return new Promise((resolve,reject)=>{
  const id=++seq,timer=setTimeout(()=>{pending.delete(id);reject(Error('Browser timeout on '+method))},90000)
  pending.set(id,{resolve,reject,timer})
  child.stdio[3].write(JSON.stringify({id,method,params,sessionId})+'\0')
 })
}
async function run(expression){
 const reply=await ask('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})
 if(reply.exceptionDetails)throw Error(reply.exceptionDetails.exception?.description?.split('\n')[0]||'Stage failed to initialize')
 return reply.result.value
}
async function render(){
 const flags=['--headless=new','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist','--enable-webgl','--remote-debugging-pipe','--disable-background-networking',
  '--disable-sync','--no-default-browser-check','--no-first-run','--disable-extensions',
  '--disable-component-update','--disable-crashpad-for-testing','--disable-gpu-shader-disk-cache',
  '--user-data-dir='+profile,'--host-resolver-rules=MAP * ~NOTFOUND','about:blank']
 // Explicit opt-in only for an externally sandboxed, offline process.
 if(process.argv.includes('--isolated-host'))flags.unshift('--no-sandbox')
 child=spawn(browser,flags,{stdio:['ignore','ignore','ignore','pipe','pipe'],windowsHide:true})
 child.once('error',stop);child.once('exit',stop)
 for(const i of [3,4])child.stdio[i].on('error',stop)
 child.stdio[4].setEncoding('utf8').on('data',s=>{
  let messages=(rest+s).split('\0');rest=messages.pop()
  for(let message of messages){
   const msg=JSON.parse(message),q=pending.get(msg.id)
   if(!q)continue
   pending.delete(msg.id);clearTimeout(q.timer)
   if(msg.error)q.reject(Error(msg.error.message));else q.resolve(msg.result)
  }
 })
 const {targetId}=await ask('Target.createTarget',{url:'about:blank'})
 sessionId=(await ask('Target.attachToTarget',{targetId,flatten:true})).sessionId
 await ask('Network.enable')
 await ask('Network.emulateNetworkConditions',{offline:true,latency:0,downloadThroughput:0,uploadThroughput:0})
 const gl=await run("!!document.createElement('canvas').getContext('webgl2')")
 if(!gl)throw Error('Browser lacks WebGL 2')
 await run('window.config={size:'+width+'}')
 async function moduleFile(folder,name,sub={}){
  let code=fs.readFileSync(path.join(folder,name),'utf8')
  for(let [key,value] of Object.entries(sub))code=code.replaceAll('./'+key,value)
  return await run('URL.createObjectURL(new Blob(['+JSON.stringify(code)+'],{type:"text/javascript"}))')
 }
 const core=await moduleFile(three,'three.core.js')
 const lib=await moduleFile(three,'three.module.js',{'three.core.js':core})
 const script=await moduleFile('scripts','episode.mjs')
 const stage=await moduleFile('scripts','stage.mjs',{'three.module.js':lib,'episode.mjs':script})
 await run('import('+JSON.stringify(stage)+').then(()=>true)')
 for(let i=0;i<(preflight?1:frames);i++){
  let packet=Buffer.from(await run('window.frame('+i+')'),'base64')
  if(packet[0]!==255||packet[1]!==216)throw Error('Invalid image from the browser')
  if(preflight){console.log('WebGL 2 and the first frame passed.');return}
  fs.writeFileSync(path.join(temp,String(i).padStart(5,'0')+'.jpg'),packet,{flag:'wx'})
  if((i+1)%150===0)console.log(i+1,'frames rendered')
 }
 return await run('window.qc')
}
function ff(args){
 const result=spawnSync(ffmpeg,['-hide_banner','-loglevel','error','-nostdin',...args],{stdio:'inherit'})
 if(result.status!==0)throw Error('Encoding failed. Check H.264 and AAC support.')
}
try{
 let qc=await render()
 quit()
 if(!preflight){
 if(qc.frames!==frames||!Number.isFinite(qc.maxGap+qc.maxSlip+qc.maxFloorError)||
     qc.maxGap>.0001||qc.maxSlip>.002||qc.maxFloorError>.003||qc.stopped>0)
  throw Error('Check joints, contacts and camera '+JSON.stringify(qc))
 let pcm=path.join(temp,'score.f32')
 fs.writeFileSync(pcm,soundtrack())
 let inputs=['-f','f32le','-ar','48000','-ac','2','-i',pcm]
 let chain='[1:a]anull[m]'
 if(process.argv.includes('--voice')){
  inputs.push('-i','voice.wav')
  chain='[1:a]volume=0.36[bed];[2:a]aresample=48000,apad,atrim=duration='+frames/30+'[v];[bed][v]amix=inputs=2:normalize=0:duration=first[m]'
 }
 ff(['-n','-framerate','30','-i',jpg,...inputs,'-filter_complex',chain+';[m]loudnorm=I=-14.1:TP=-1.9:LRA=8,aresample=48000,apad,atrim=end_sample='+frames*1600+'[a]',
 '-map','0:v','-map','[a]','-vf','scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p',
 '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-preset','fast',
 '-crf','17','-c:a','aac','-b:a','224k','-movflags','+faststart',initial])
 let metrics=await inspect(initial,dest,'film')
 if(metrics.frames!==frames||metrics.width!==width||metrics.height!==width*16/9||Math.abs(metrics.duration-frames/30)>.034||
   !metrics.audio||metrics.black||metrics.badTiming||metrics.flat||metrics.peak>-.9)throw Error('Inspect the encoded picture and sound '+JSON.stringify(metrics))
 for(let file of ['episode.mjs','sound.mjs','stage.mjs','make.mjs','study.mjs'])fs.copyFileSync(path.join('scripts',file),path.join(dest,file))
 fs.writeFileSync(path.join(dest,'check.json'),JSON.stringify({action,...qc,...metrics},null,2))
 console.log('Verified',initial,JSON.stringify({action,...qc,...metrics}))
 }
}finally{
 quit()
 await new Promise(resolve=>setTimeout(resolve,750))
 fs.rmSync(temp,{recursive:true,force:true,maxRetries:12,retryDelay:250})
}
