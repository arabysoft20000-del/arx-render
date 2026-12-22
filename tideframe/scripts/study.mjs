// Local study of one disposable copy or local verification of a new export.
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {spawnSync} from 'node:child_process'
// Full path from absolute PATH entries only. Windows would otherwise try the current folder first.
export function tool(name){
 for(let dir of (process.env.PATH||'').split(path.delimiter)){
  dir=dir.replace(/^"|"$/g,'')
  if(!path.isAbsolute(dir))continue
  for(const ext of process.platform==='win32'?['.exe','.com']:['']){
   const file=path.join(dir,name+ext)
   try{if(fs.statSync(file).isFile())return file}catch{}
  }
 }
}
function bin(name){const file=tool(name);if(!file)throw Error('Install '+name+' on PATH');return file}
function run(cmd,args){
 let r=spawnSync(bin(cmd),args,{maxBuffer:256*1024*1024})
 if(r.status!==0)throw Error(cmd+' could not read this stream. Check the file format and available memory.')
 return r
}
function ff(args){return run('ffmpeg',['-hide_banner','-nostdin','-v','error',...args])}
function probe(file,fields){
 return JSON.parse(run('ffprobe',['-v','error','-select_streams','v:0','-show_entries',fields,'-of','json',file]).stdout.toString())
}
function mid(a){a.sort((x,y)=>x-y);return (a[Math.floor((a.length-1)/2)]+a[Math.floor(a.length/2)])/2}
export async function inspect(file,folder,mode){
 const data=probe(file,'format=duration:stream=width,height,duration,nb_frames,avg_frame_rate')
 const v=data.streams[0],duration=Number(v.duration)||Number(data.format.duration)
 if(!(duration>0&&duration<=180))throw Error('Use a clip up to three minutes long')
 const times=probe(file,'frame=best_effort_timestamp_time').frames.map(x=>+x.best_effort_timestamp_time)
 const frames=times.length
 const badTiming=times.filter((t,i)=>!Number.isFinite(t)||Math.abs(t-i/30)>.001).length
 const bytes=ff(['-i',file,'-an','-vf','fps=30,scale=54:96:flags=area','-pix_fmt','rgb24','-f','rawvideo','-']).stdout
 const stride=54*96*3,count=bytes.length/stride
 if(!Number.isInteger(count)||!count||frames===0)throw Error('No complete frames')
 let changes=[],black=0,flat=0,hits=0,previous=-15
 let rows=['frame,seconds,average_luma,delta']
 for(let k=0;k<count;k++){
  let sum=0,d=0,n=0
  for(let j=0;j<stride;j+=3){
   let p=k*stride+j,row=Math.floor(j/162)
   sum+=(54*bytes[p]+183*bytes[p+1]+19*bytes[p+2])/256
   if(!k||(row>=63&&row<=76))continue
   for(let c=0;c<3;c++)d+=Math.abs(bytes[p+c]-bytes[p+c-stride])
   n+=3
  }
  let lum=sum/(54*96);d/=n||1
  if(k){changes.push(d);if(d<.02)flat++}
  if(lum<3)black++
  if(d>=15&&k-previous>=15){previous=k;hits++}
  rows.push([k,(k/30).toFixed(4),lum.toFixed(2),d.toFixed(3)].join(','))
 }
 const a=spawnSync(bin('ffmpeg'),['-hide_banner','-nostdin','-nostats','-i',file,'-vn','-af','ebur128=peak=true:framelog=verbose','-f','null','-'],{encoding:'utf8'}).stderr||''
 let loud=a.match(/I[:]\s+([-\d.]+) LUFS/),peak=a.match(/Peak[:]\s+([-\d.]+) dBFS/)
 const stats={frames,width:v.width,height:v.height,duration,normalFrames:count,badTiming,black,flat,
  medianDelta:mid(changes)||0,interval:duration/(1+hits),audio:!!(loud&&peak),
  lufs:loud?+loud[1]:null,peak:peak?+peak[1]:null}
 const page=(name,filter)=>ff(['-n','-i',file,'-an','-vf',filter,'-fps_mode','passthrough','-q:v','2',path.join(folder,name)])
 page('page-%03d.jpg','scale=108:192:force_original_aspect_ratio=decrease:flags=area,pad=108:192:(ow-iw)/2:(oh-ih)/2,tile=10x9:padding=2')
 fs.writeFileSync(path.join(folder,'changes.csv'),rows.join('\n'))
 if(mode==='film'){
  page('board-%03d.jpg','fps=1,scale=180:320:flags=area,tile=5x5:padding=2')
 }
 return stats
}
const root='study-local',marker='.tideframe-pages'
function validFolder(){
 return fs.existsSync(root)&&fs.lstatSync(root).isDirectory()&&
  fs.existsSync(path.join(root,marker))&&fs.lstatSync(path.join(root,marker)).isFile()&&
  fs.readFileSync(path.join(root,marker),'utf8')==='temporary review'
}
if(path.resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 let file=process.argv[2]
 if(file==='clear'){
  if(!validFolder())throw Error('No owned review folder')
  const entries=fs.readdirSync(root)
  if(!entries.every(x=>(x===marker||x==='changes.csv'||/^page-\d+\.jpg$/.test(x))&&fs.lstatSync(path.join(root,x)).isFile()))
   throw Error('Unexpected files. Leave them alone and inspect the folder.')
  for(let x of entries)fs.unlinkSync(path.join(root,x))
  fs.rmdirSync(root);console.log('Removed generated study pages. The supplied copy is untouched.')
 }else{
  if(!file||file.startsWith('-')||file.includes(':')||path.isAbsolute(file)||file.split(/[\\/]/).includes('..')||
   !/\.(?:mp4|mov|webm|mkv)$/i.test(file)||!fs.lstatSync(file).isFile()||
   !fs.realpathSync(file).startsWith(fs.realpathSync('.')+path.sep))throw Error('Supply a local disposable video copy inside this folder')
  fs.mkdirSync(root)
  fs.writeFileSync(path.join(root,marker),'temporary review')
  console.log(JSON.stringify(await inspect(file,root,'study'),null,2))
  console.log('Read every page in order. Only generated pages are removed by clear.')
 }
}
