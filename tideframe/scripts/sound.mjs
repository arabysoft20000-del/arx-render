// Stereo oscillator score and short contact sounds. All times use picture frames.
import {frames,notes,hits} from './episode.mjs'
const rate=48000, tau=2*Math.PI
export function soundtrack(){
 const N=frames*1600
 const mix=new Float32Array(N*2)
 function add(frame,pan,duration,fn){
  const first=Math.round(frame*1600),last=Math.min(N,first+Math.ceil(rate*duration))
  if(first<0||Math.abs(pan)>1)throw Error('Cue outside the score')
  for(let i=first;i<last;i++){
   let x=(i-first)/rate
   let y=fn(x)*Math.min(1,x/.003,(last-i)/200)
   mix[2*i]+=y*Math.sqrt(1-pan);mix[2*i+1]+=y*Math.sqrt(1+pan)
  }
 }
 for(const [f,n,a,d,p] of notes){
  let hz=440*2**((n-69)/12)
  add(f,p,6*d,x=>{
   let q=tau*x*hz
   return a*Math.exp(-x/d)*(Math.sin(q)+.213*Math.sin(q*2.003)+.16*Math.sin(q*3.13)*Math.exp(-24*x))
  })
 }
 let seed=4441
 for(const [f,name] of hits){
  let lp=0
  if(name==='peep')add(f,.33,.2,x=>.097*Math.sin(tau*(788*x+1740*x*x))*Math.sin(Math.PI*x/.2))
  else if(name==='wash'||name==='step'){
   const wash=name==='wash'
   add(f,-.11,wash?1.235:.17,x=>{
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    lp+=.32*(seed/2147483648-1-lp)
    return lp*(wash?.139*Math.sin(x*2.54):.35*Math.exp(-27*x))
   })
  }else if(name==='click')add(f,.1,.152,x=>.18*Math.sin(tau*(1030*x-2320*x*x))*Math.exp(-33*x))
  else throw Error('Unknown effect')
 }
 for(let i=0;i<mix.length;i++){
  const j=Math.floor(i/2)
  const wet=j>4800?mix[i-9600]*.131:0
  mix[i]=Math.tanh(mix[i]+wet)*Math.min(1,(N-j)/7200)
 }
 return Buffer.from(mix.buffer)
}
