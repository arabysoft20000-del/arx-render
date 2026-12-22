// Tideframe • a procedural stage with a separate performance file.
import * as T from './three.module.js'
import {frames,words,shutter,build} from './episode.mjs'
const {size:W}=window.config,H=Math.round(W*16/9)

const figures=[]
let checkNow=false
const qc={frames,stancePairs:0,maxSlip:0,links:0,maxGap:0,stopped:0,maxFloorError:0}
const pi=Math.PI,tau=2*pi,sin=Math.sin,cos=Math.cos,pow=Math.pow,abs=Math.abs,cl=x=>Math.min(1,Math.max(0,x)),mix=(a,b,t)=>a+(b-a)*t,S=x=>cl(x)**2*(3-2*cl(x)),step=(a,b,x)=>S((x-a)/(b-a)),ease=x=>1-(1-cl(x))**3, spring=x=>1-Math.exp(-7*cl(x))*cos(11*cl(x)),V=(...x)=>new T.Vector3(...x)
let seed=29;const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296),rr=(a,b)=>mix(a,b,rand())
const R=new T.WebGLRenderer({antialias:false,preserveDrawingBuffer:true,powerPreference:'high-performance'})
R.setSize(W,H);R.shadowMap.enabled=true;R.shadowMap.type=T.PCFShadowMap
let scene,camera=new T.PerspectiveCamera(39,W/H,.035,130),root,sunLight,rim,practical,hemi,anim=[],t=0,u=0,local=0,focus=6,iris=1,fade=1,bl=1,sky,sea,moon,grade=1
const output=document.createElement('canvas');output.width=W;output.height=H;const ctx=output.getContext('2d',{alpha:false})
const RT=new T.WebGLRenderTarget(W,H,{type:T.HalfFloatType,samples:4,depthTexture:new T.DepthTexture(W,H,T.UnsignedIntType)})
const screen=new T.Scene(),lens=new T.OrthographicCamera(-1,1,1,-1,0,1)
let fsQ=new T.ShaderMaterial({uniforms:{pic:{value:RT.texture},dep:{value:RT.depthTexture},reso:{value:new T.Vector2(W,H)},focal:{value:5},ap:{value:1},time:{value:0},gain:{value:1}},
vertexShader:'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,0.,1.);}',
fragmentShader:`
varying vec2 v;
uniform sampler2D pic,dep;
uniform float time,focal,ap,gain;
uniform vec2 reso;
float depth(vec2 p){return .035*130./(130.-texture2D(dep,p).x*(130.-.035));}
float hash(vec2 p){return fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));}
vec3 film(vec3 x){return clamp(x*(2.51*x+.03)/(x*(2.43*x+.59)+.14),0.,1.);}
void main(){
 vec2 dp=vec2(1./1080.,1./1920.); float z=depth(v);
 float coc=min(11.,abs(1.-focal/z)*ap*8.);
 vec3 col=texture2D(pic,v).rgb, glow=max(col-1.0,0.)*.1;float count=1.;
 float ao=0.;vec2 q=vec2(.68,.73);
 for(int i=1;i<=16;i++){
  q=mat2(-.737,-.675,.675,-.737)*q;
  float k=float(i)/16.;
  vec2 p=v+dp*q*sqrt(k)*coc;
  float dd=depth(p); float w=smoothstep(-.25,0.,(dd-z)/z);
  col+=texture2D(pic,p).rgb*w;count+=w;
  vec3 radiance=texture2D(pic,v+dp*q*(3.+k*k*64.)).rgb;
  glow+=min(max(radiance-1.05,0.),6.)*.052;
  float dz=(z-depth(v+q*dp*(2.+k*22.)))/z;
  ao+=smoothstep(.002,.021,dz)*(1.-smoothstep(.03,.13,dz));
 }
 col/=count; col*=1.-ao*.043;
 float vig=smoothstep(.22,.74,length((v-.5)*vec2(.91,1.08)));
 col=film((col+.20*glow)*gain*(1.-vig*.35));
 col=pow(col,vec3(.4545));col=col*vec3(1.,.992,1.)+vec3(.004,.006,.018);
 col+=(hash(v*reso)-.5)*.011;
 gl_FragColor=vec4(col,1.);
}`})
screen.add(new T.Mesh(new T.PlaneGeometry(2,2),fsQ))
const sphere=new T.SphereGeometry(1,32,20),small=new T.SphereGeometry(1,16,12),boxGeo=new T.BoxGeometry(),cylGeo=new T.CylinderGeometry(1,1,1,32),mats=new Map(),geos=new Map()
function mat(c,r=.68,m=0){if(c?.isMaterial)return c;let k=c+'~'+r+'~'+m;if(!mats.has(k))mats.set(k,new T.MeshStandardMaterial({color:c,roughness:r,metalness:m}));return mats.get(k)}
function lit(c,f=1){let m=new T.MeshBasicMaterial({color:c});m.color.multiplyScalar(f);return m}
function add(parent,obj,x=0,y=0,z=0){obj.position.set(x,y,z);parent.add(obj);return obj}
function group(p,...a){return add(p,new T.Group(),...a)}
function mesh(p,g,c,x,y,z){let a=add(p,new T.Mesh(g,mat(c)),x,y,z);a.castShadow=a.receiveShadow=!a.material.isMeshBasicMaterial;return a}
function ball(p,c,x,y,z,a,b=a,d=a){let o=mesh(p,a<.095?small:sphere,c,x,y,z);o.scale.set(a,b,d);return o}
function box(p,c,x,y,z,a,b,d){let o=mesh(p,boxGeo,c,x,y,z);o.scale.set(a,b,d);return o}
function geo(id,fn){if(!geos.has(id))geos.set(id,fn());return geos.get(id)}
function cyl(p,c,x,y,z,r,h,bot=r,N=32){let o=r===bot&&N===32?mesh(p,cylGeo,c,x,y,z):mesh(p,geo('c'+[r,bot,N],()=>new T.CylinderGeometry(r,bot,1,N)),c,x,y,z);if(r===bot&&N===32)o.scale.set(r,h,r);else o.scale.y=h;return o}
function ring(p,c,x,y,z,r,w,flat=false){let o=mesh(p,geo('r'+[r,w],()=>new T.TorusGeometry(r,w,10,40)),c,x,y,z);if(flat)o.rotation.x=pi/2;return o}
const up=V(0,1,0)
function rod(p,c,a,b,r){let q=V(...a),d=V(...b).sub(q),o=cyl(p,c,...q.addScaledVector(d,.5).toArray(),r,d.length());o.quaternion.setFromUnitVectors(up,d.normalize());return o}
function curve(p,c,points,w){let path=new T.CatmullRomCurve3(points.map(q=>V(...q)));return mesh(p,new T.TubeGeometry(path,Math.max(8,points.length*3),w,8,false),c,0,0,0)}
function canvasTex(w,h,paint){let c=document.createElement('canvas');c.width=w;c.height=h;paint(c.getContext('2d'),w,h);let tx=new T.CanvasTexture(c);tx.colorSpace=T.SRGBColorSpace;tx.anisotropy=4;return tx}
let soft=canvasTex(128,128,g=>{let grad=g.createRadialGradient(64,64,0,64,64,64);[1,.74,.34,.11,.025,0].forEach((a,i)=>grad.addColorStop(i/5,'rgba(255,255,255,'+a+')'));g.fillStyle=grad;g.fillRect(0,0,128,128)})
function glow(p,c,x,y,z,w,alpha=.5){let o=add(p,new T.Sprite(new T.SpriteMaterial({map:soft,color:c,transparent:true,opacity:alpha,blending:T.AdditiveBlending,depthWrite:false})),x,y,z);o.scale.set(w,w,1);return o}
function shadow(p,x,y,z,w,d,a=.78){let o=mesh(p,new T.PlaneGeometry(w,d),new T.MeshBasicMaterial({color:0x100b23,map:soft,transparent:true,opacity:a,depthWrite:false}),x,y,z);o.rotation.x=-pi/2;return o}
const white=0xfff4db,navy=0x14213b,black=0x090c1e,coral=0xe93827,orange=0xff841e,yellow=0xffb620,brass=mat(0xe69738,.32,.52),iron=mat(0x263957,.38,.38),eye=mat(0x100e23,.21),glint=lit(0xffffff,1.7),lamp=lit(0xffcb65,5),ice=lit(0x92fbff,2)
function base(){
 scene=new T.Scene();root=group(scene);anim=[];seed=72;scene.fog=new T.FogExp2(0x294273,.029)
 hemi=add(scene,new T.HemisphereLight(0xbcdcff,0xe39c9b,.89))
 sunLight=add(scene,new T.DirectionalLight(0xffe6c6,1.86),-5,8,5);sunLight.castShadow=true
 sunLight.shadow.mapSize.set(1536,1536);Object.assign(sunLight.shadow.camera,{left:-6,right:6,top:6,bottom:-6,near:.1,far:36});sunLight.shadow.normalBias=.012;sunLight.shadow.bias=-.00022;sunLight.shadow.radius=3
 rim=add(scene,new T.DirectionalLight(0x80eaff,3.8),4,4,-5)
 practical=add(scene,new T.PointLight(0xff9239,8,8,1.7),-2,2,2)
 sky=mesh(scene,new T.SphereGeometry(89,48,32),new T.ShaderMaterial({side:T.BackSide,depthWrite:false,vertexShader:'varying vec3 dir;void main(){dir=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:`
 varying vec3 dir;
 float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.54);}
 float noise(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);}
 void main(){vec3 v=normalize(dir);float h=max(v.y,0.);
 vec3 c=mix(vec3(.033,.108,.202),vec3(.006,.013,.081),smoothstep(.0,.37,h));
 vec2 p=vec2(atan(v.x,-v.z),v.y);
 float n=noise(p*vec2(5.,14.))*.65+noise(p*vec2(12.,37.))*.26+noise(p*vec2(37.,78.))*.09;
 c+=vec3(.044,.045,.086)*smoothstep(.33,.86,n)*exp(-h*4.)+vec3(.137,.099,.152)*smoothstep(.516,.766,n+.121*noise(p*vec2(51.,173.)))*exp(-h*3.);
 vec2 s=p*128.;float r=hash(floor(s));float a=length(fract(s)-vec2(.25+.5*r,.4+.25*cos(61.*r)));
 c+=vec3(.67,.84,1.)*smoothstep(.94,1.,r)*(1.-smoothstep(.016,.16,a))*smoothstep(.02,.2,h)*2.;
 float d=distance(v,normalize(vec3(.133,.24,-1.)));
 c+=vec3(.46,.79,1.)*(.46*exp(-d*9.)+.36*exp(-d*32.)+(1.-smoothstep(.078,.079,d))*(1.46-.61*smoothstep(.35,.76,noise(p*41.)*.64+.36*noise(p*114.))));
 gl_FragColor=vec4(c,1.);}`}),0,0,0);sky.castShadow=sky.receiveShadow=false
}
function cam(a,b,fov=38,roll=0,ap=1){camera.position.set(...a);camera.fov=fov;camera.updateProjectionMatrix();camera.lookAt(...b);camera.rotateZ(roll);focus=camera.position.distanceTo(V(...b));iris=ap;sky.position.copy(camera.position)}
function light(x=0,z=0,s=1){sunLight.position.set(x-6,9,z+5);sunLight.target.position.set(x,0,z);sunLight.target.updateMatrixWorld();sunLight.intensity=1.6*s;hemi.intensity=.8*s;rim.intensity=3.15*s}
// Tileable material library generated in linear relief and albedo
const surfaces=new Map()
function field(i,j){let v=Math.imul(i,1580030173)^Math.imul(j,10309331);v=Math.imul(v^v>>>16,0x45d9f3b);v=Math.imul(v^v>>>16,0x45d9f3b);return ((v^v>>>16)>>>0)/4294967296}
function noise(x,y,w,h=w){
 let i=Math.floor(x*w),j=Math.floor(y*h),f=S(x*w-i),g=S(y*h-j)
 let a=(x,y)=>field((x%w+w)%w,(y%h+h)%h)
 return mix(mix(a(i,j),a(i+1,j),f),mix(a(i,j+1),a(i+1,j+1),f),g)
}
function surface(kind,tint,variant=0){
 let id=kind+'_'+tint+'_'+variant;if(surfaces.has(id))return surfaces.get(id)
 let seed0=seed;seed=7911+variant*13
 let wood=kind==='oak',sand=kind==='shore',bricks=kind==='blocks',roof=kind==='slate',w=wood?2048:1024,h=wood?192:1024
 let high=document.createElement('canvas'),rough=document.createElement('canvas');high.width=rough.width=w;high.height=rough.height=h
 let btx=high.getContext('2d'),rtx=rough.getContext('2d'),b=btx.createImageData(w,h),r=rtx.createImageData(w,h)
 let tx=canvasTex(w,h,g=>{
 let a=g.createImageData(w,h)
 for(let j=0,k=0;j<h;j++)for(let i=0;i<w;i++,k+=4){
 let x=i/w,y=j/h,v=rand(),f=noise(x,y,7,wood?2:7),grain=noise(x,y,84,wood?14:84)
 let shade=0,z=0,m=0,stain=0
 if(wood){
 let dx=(x-.2-variant*.139)*12,dy=y-.26-variant*.126,d=Math.sqrt(.61*dx*dx+5*dy*dy)
 let y1=y+.086*f+.013*grain+.15*dy*Math.exp(-d*d*3)+.038*sin(x*12.566)
 let lines=noise(x,y1,21,76),cut=noise(x,y1,9,175)
 let knot=1-step(.056,.136,d),rings=.5+.5*sin(78*d)
 let fibre=.28*f+.22*lines+.21*cut+.18*grain+.09*v+.051*sin(193*y1)
 let dark=pow(1-cut,6)*.41+.6*knot+.37*rings*Math.exp(-d*d*4)
 let lip=1-step(0,.035,Math.min(y,1-y))
 shade=.24+fibre*.95-dark-.185*lip;z=.28+fibre*.46-dark*.29-.32*lip;m=.354+.46*lines-.22*f;stain=.16*pow(grain,3)+.17*pow(f,4)
 }else if(sand){
 let und=noise(x,y+f*.08,10,33),speck=noise(x,y,247)
 z=.18+.17*grain+.166*und+.14*v+.2*speck
 shade=.52+.105*f+.12*grain+.077*und+.28*v+.18*speck-.38*(v<.04)
 m=.63+.257*grain-.142*f;stain=(.5-v)*.23
 }else{
 let row=y*(roof?13:bricks?9:15),blk=(x+Math.floor(row)*.25)*(roof?14:bricks?6:2)
 let yy=row%1,xx=blk%1,edge=Math.min(yy,1-yy,kind==='paint'?1:Math.min(xx,1-xx)*2)
 let gap=1-step(.018,.069,edge+.028*(grain-.5)),variation=field(Math.floor(blk),Math.floor(row))
 shade=.495+.186*grain+.157*variation+.19*f+.074*v-.27*gap+.15*(yy>.896&&yy<.936)
 z=.41-.33*gap+.212*grain+.11*variation+.082*v-.071*yy
 m=.58+.23*variation+.089*grain;stain=.229*pow(f,3)
 }
 for(let l=0;l<3;l++){a.data[k+l]=255*(shade+stain*(l-1));b.data[k+l]=z*255;r.data[k+l]=m*255}
 a.data[k+3]=b.data[k+3]=r.data[k+3]=255
 }
 g.putImageData(a,0,0);btx.putImageData(b,0,0);rtx.putImageData(r,0,0)
 if(sand)for(let j=0;j<3200;j++){let x=rand()*w,y=rand()*h;g.fillStyle=j%3?'#46242366':'#ffecd3a8';g.fillRect(x,y,rr(1,4),rr(1,3))}
 if(wood){for(let j=0;j<221;j++){let x=rand()*w,y=rand()*h;g.fillStyle=j%3?'#140e164a':'#ffc98154';g.fillRect(x,y,rr(2,184),rr(.28,1.35))}}
 })
 let height=new T.CanvasTexture(high),roughness=new T.CanvasTexture(rough)
 for(let a of [tx,height,roughness]){a.wrapS=a.wrapT=T.RepeatWrapping;a.anisotropy=12;a.repeat.set(wood?3:sand?14:bricks?4:1,sand?12:1)}
 let material=new T.MeshStandardMaterial({color:tint,map:tx,bumpMap:height,bumpScale:wood?.016:sand?.017:.028,roughnessMap:roughness,roughness:wood?.92:1,metalness:wood?.078:.015})
 surfaces.set(id,material);seed=seed0;return material
}
function floorMat(c,wood=false){return surface(wood?'oak':'shore',c)}

const wool=canvasTex(512,512,(c)=>{c.fillStyle="#cec1b9";c.fillRect(0,0,512,512);c.lineCap="round"
for(let j=-1;j<66;j++)for(let i=-1;i<=64;i++)for(let s of [-1,1]){c.beginPath();c.strokeStyle=s===1?"#938681":"#887572";c.lineWidth=3.12;c.moveTo(i*8+s*2.7,j*8);c.lineTo(i*8,j*8+5.6);c.stroke()}})
wool.wrapS=wool.wrapT=T.RepeatWrapping;wool.repeat.set(3.2,1.22)
const knit=new T.MeshStandardMaterial({color:0xef3521,bumpMap:wool,bumpScale:.0018,roughness:.89})
const ink=lit(0x100e19), outline=new T.MeshBasicMaterial({side:T.BackSide,color:0x0b0810})
function bubble(p,c,x,y,z,a,b=a,d=a,w=.019){
 let m=ball(p,c,x,y,z,a,b,d)
 let shell=ball(m,outline,0,0,0,1+w/a,1+w/b,1+w/d)
 return m
}
function facePaint(g,cap,ev){
 let {blink,alarm,angry,happy,say,dx,dy,wink}=ev
 g.fillStyle=cap?'#fff5eb':'#fff9ee';g.fillRect(0,0,1536,768);g.save();g.translate(384,382)
 const line=(x,y,c,d,a,b,w,col='#150f17')=>{g.beginPath();g.moveTo(x,y);g.quadraticCurveTo(c,d,a,b);g.lineCap='round';g.lineWidth=w;g.strokeStyle=col;g.stroke()}
 const oval=(x,y,w,h,col='#100c15',r=0)=>{g.beginPath();g.ellipse(x,y,w,h,r,0,tau);g.fillStyle=col;g.fill()}
 for(let j of [-1,1]){
 let x=j*84, y=-9+dy*15,k=1-Math.max(blink,j<0?wink:0)
 let b=-70-22*alarm+angry*11+6*j*(happy+.6*dx)
 line(x-39,b-j*angry*17+10*j*alarm-2,x-4,b-14,x+35,b+j*angry*18-j*alarm*10,cap?19:14,cap?'#302430':'#1a1116')
 if(k>.14){oval(x+dx*19,y,17+alarm*8,(24+alarm*9-angry*9)*k);
 if(angry>.3){let th=(angry-.3)/.7;line(x-26,y-11+j*th*8,x,y-14,x+26,y-11-j*th*8,9)}
 if(k>.82&&alarm>.42)oval(x+dx*19-6,y-9,5,6,'#fffdfa')}
 else line(x-25,y+4,x,y-9,x+23,y+4,10)
 if(cap){line(x+22*j,24,x+29*j,31,x+44*j,32,5,'#885d53')}
 else {oval(x*1.41,38,34,14,'#ffb29888');for(let k=0;k<3;k++)oval(x*1.33+13*k*j,33+(k%2)*8,3.8,4,'#a35236')}
 }
 let y=cap?98:68,h=alarm*13+say*31
 if(h>6){let w=18+say*28+happy*16
 oval(0,y,w,h+6);if(say>.33){oval(1,y+h*.54,w*.63,h*.32,'#df615c')
 if(say>.67)line(-w*.54,y-h*.51,0,y-h*.29,w*.54,y-h*.51,9,'#fffcdf')}
 }else line(-41,y+happy*2,0,y+43*happy-21*angry-7,37,y-6*happy,10)
 if(cap){for(let j of [-1,1]){oval(j*54,55,66,23,'#1c161e',j*.18);oval(j*53,51,60,18,'#473643',j*.18);line(33*j,46,74*j,46,93*j,58,4,'#947471')}}
 g.restore()
}
function reach(actor,index,target,w=1){actor.targets[index]={target,w:cl(w)}}
function limb(p,r){
 let upper=cyl(p,ink,0,0,0,r,1),lower=cyl(p,ink,0,0,0,r*.95,1),joint=ball(p,ink,0,0,0,r)
 function link(m,x,y){let v=y.clone().sub(x);m.position.lerpVectors(x,y,.5);m.scale.y=v.length();m.quaternion.setFromUnitVectors(up,v.normalize())}
 return (x,y,pole,len)=>{
 let v=y.clone().sub(x),d=v.length();v.normalize()
 pole.addScaledVector(v,-pole.dot(v)).normalize()
 let e=x.clone().lerp(y,.5).addScaledVector(pole,Math.sqrt(Math.max(.00001,len*len-.25*d*d)))
 joint.position.copy(e);link(upper,x,e);link(lower,e,y)
 if(checkNow){
  for(const [m,a,b] of [[upper,x,joint.position],[lower,joint.position,y]]){
   const axis=up.clone().applyQuaternion(m.quaternion).multiplyScalar(m.scale.y*.5)
   const start=m.position.clone().sub(axis),end=m.position.clone().add(axis)
   qc.maxGap=Math.max(qc.maxGap,start.distanceTo(a),end.distanceTo(b));qc.links++
  }
 }
 }
}
function keeper(p,isCap=false,paint){
 const a=group(p),body=group(a,0,.79,0),head=group(body,0,1.08,0),hat=group(head,0,.332,0)
 head.scale.setScalar(.85)
 let coat=paint??(isCap?0x205899:0xffae0a),trim=isCap?0xf9c24c:0xffe083
 let legs=[],arms=[],feet=[],fists=[],joints=[],stains=[],targets=[]
 shadow(a,0,.009,0,1.46,1.04,.78)
 let fabric=new T.MeshStandardMaterial({color:coat,bumpMap:wool,bumpScale:.0015,roughness:.89})
 let rad=isCap?.292:.25
 let coatShape=(p,c,d)=>{let profile=[[0,-.071],[.65*rad,-.071],[.89*rad,-.054],[rad,.014],[rad,.131],[.937*rad,.395],[.862*rad,.544],[.73*rad,.617],[.44*rad,.66],[0,.66]]
 let m=mesh(p,new T.LatheGeometry(profile.map(([x,y])=>new T.Vector2(x+d,y+(y-.29)*d*3)),40),c,0,.026,0);m.scale.z=.82;return m}
 coatShape(body,fabric,0);coatShape(body,outline,.022)
 if(!isCap){let p=group(body,-.114,.397,.175);p.rotation.y=-.43
 bubble(p,navy,0,0,0,.067,.068,.018,.006)
 ring(p,white,0,0,.016,.047,.005);rod(p,trim,[-.021,-.035,.021],[.023,.033,.021],.008)
 for(let j=0;j<25;j++)box(body,trim,.026,.007+j*.022,.212-.029*j/25,.011,.012,.009)}
 
 for(let s of [-1,1]){
 if(isCap){bubble(body,trim,.202*s,.582,.086,.129,.039,.159,.012).rotation.z=-s*.22
 rod(body,white,[0,.423,.244],[s*.139,.619,.152],.019)}
 else {let pocket=box(body,0xe6880b,.135*s,.145,.186,.121,.113,.035);pocket.rotation.y=s*.44
 box(pocket,trim,0,.393,.48,1.069,.23,.17)}
 for(let j=0;j<3;j++)if(s>0||isCap)bubble(body,trim,isCap?.096*s:0,.475-j*.121,.231-j*.002,.024,.024,.016,.006)
 if(!isCap)rod(body,0x542413,[0,.021,.185],[0,.564,.219],.008)
 let b=group(a);b.scale.set(.79,.72,.82);feet.push(b);stains.push(shadow(a,0,.008,0,.454,.708,.84))
 bubble(b,navy,0,.068,.052,.084,.075,.153,.01)
 box(b,ink,0,.031,.044,.157,.028,.218)
 cyl(b,navy,0,.121,-.006,.074,.116,.078);cyl(b,isCap?brass:yellow,0,.163,-.006,.079,.025)
 legs.push(limb(a,.029));arms.push(group(body,.216*s,.564,0));joints.push(limb(a,.031))
 let fist=group(a);fist.scale.setScalar(.81);fists.push(fist);ball(fist,ink,0,0,0,.087,.089,.082);ball(fist,ink,s*-.048,.046,.039,.044)
 }
 if(!isCap){ring(body,ink,0,.647,0,.19,.079,true)
 ring(body,coral,0,.648,0,.193,.086,true)
 bubble(body,coral,-.226,.496,.136,.075,.213,.071,.011).rotation.z=-.42}
 let texture=canvasTex(1536,768,()=>{});texture.anisotropy=8
 const skin=new T.MeshStandardMaterial({map:texture,emissiveMap:texture,emissive:0xffffff,emissiveIntensity:.42,roughness:1})
 let face=mesh(head,new T.SphereGeometry(1,80,56),skin,0,0,0);face.scale.set(.529,.508,.513)
 ball(head,outline,0,0,0,.554,.533,.538)
 let hair=isCap?0x352834:0x442335
 bubble(head,hair,0,.071,-.161,.533,.47,.411,.022)
 for(let s of [-1,1]){
 bubble(head,hair,.474*s,.194,.039,.084,.212,.176,.015).rotation.z=s*.33
 if(!isCap){bubble(head,hair,.397*s,.269,.182,.123,.149,.153,.013)
 bubble(head,hair,.511*s,.126,-.063,.107,.079,.104,.014).rotation.z=s*.26}
 }
 let beam
 if(isCap){
 bubble(hat,navy,0,.094,-.01,.578,.202,.537,.024)
 bubble(hat,white,0,.153,.012,.592,.183,.541,.022)
 bubble(hat,navy,0,-.013,.29,.514,.052,.344,.014).rotation.x=.075
 for(let j=0;j<2;j++)ring(hat,brass,0,.029+j*.041,0,.546,.014,true).scale.y=.934
 let pin=group(hat,0,.144,.559);bubble(pin,navy,0,0,0,.113,.119,.024,.008);ring(pin,brass,0,0,.016,.1,.011)
 rod(pin,yellow,[0,.054,.03],[0,-.063,.03],.011);ring(pin,yellow,0,.056,.03,.021,.009)
 curve(pin,yellow,[[-.067,-.019,.03],[0,-.062,.03],[.067,-.019,.03]],.012)
 }else{
 bubble(hat,knit,-.019,.087,-.025,.537,.238,.502,.022)
 bubble(hat,knit,-.149,.294,-.113,.113,.116,.109,.017)
 bubble(hat,knit,0,.006,0,.56,.117,.508,.021)
 for(let j=0;j<50;j++){let q=j*tau/50;rod(hat,0x9b221d,[.541*sin(q),-.038,.492*cos(q)],[.543*sin(q+.025),.051,.492*cos(q+.025)],.007)}
 let o=group(hat,0,.027,.529);bubble(o,navy,0,0,0,.148,.148,.081,.013)
 ring(o,brass,0,0,.067,.11,.022);ball(o,lit(0xfff2af,3.9),0,0,.079,.097,.097,.042)
 beam=glow(o,0xffac20,0,0,.135,.854,.62)
 }
 const previous=[null,null]
 let state
 function pose(b={}){state=b;targets.length=0;arms[0].rotation.z=-(b.left??.22);arms[1].rotation.z=b.right??.22;head.rotation.set(b.pitch||0,b.look||0,b.tilt||0,'YXZ')}
 // A translating rig follows one straight world-coordinate lane at unit scale.
 // The actor can turn its upper body without dragging a planted foot.
 function finish(){
 if(!a.visible)return
 let {walk=0,aim=0,shock=0,lean=0,run=false,travel=0,heading=0,ground=0}=state
 let leg=run?.64:.49,stepIndex=travel/leg,cycle=stepIndex*pi,weight=cl(walk)
 let tap=0
 let upDown=weight*(run?.121:.05)*(-cos(2*cycle-.4)),phase=sin(cycle)
 let breath=.012*sin(4*t)+.014*shock
 body.position.set(.039*phase*weight+.026*sin(3.12*t),.888+upDown+breath-.078*tap,.039*weight)
 body.rotation.set(-lean+weight*(run?.082:.061)+tap*.22,.19*phase*weight,.02*sin(3*t)-weight*.071*phase+.021*weight*sin(2*cycle-.18),'YXZ')
 head.rotation.x+=lean*.75-.075*weight+.042*sin(2*cycle-.63)*weight+.03*cos(5.2*t)
 head.rotation.y-=.14*phase*weight
 head.rotation.z+=.051*cos(4.1*t)+.056*weight*cos(cycle)
 hat.rotation.z=.082*sin(cycle-.9)*weight+.043*sin(4.7*t)
 hat.position.y=.327+.013*weight*cos(cycle*2-.92)
 let blink=state.blink??1-step(.014,.081,abs(t%2.57-1.42))
 facePaint(texture.image.getContext('2d'),isCap,{blink,alarm:shock,angry:state.angry||0,happy:state.happy||0,
 say:state.say||0,dx:Math.sin(head.rotation.y*2.7),dy:cl(head.rotation.x*2),wink:state.wink||0})
 texture.needsUpdate=true
 a.updateWorldMatrix(true,true)
 for(let j=0;j<2;j++){
 let s=j*2-1,phase=(stepIndex+j)%2, swing=step(.02,.98,phase-1)
 let raise=sin(pi*cl(phase-1)),lift=raise*(run?.285:.162)
 let foot=feet[j]
 const start=Math.floor((stepIndex+j)/2)*2-j
 const reachAt=k=>Math.min(state.strideEnd??Infinity,Math.max(0,k*leg))
 const landing=mix(reachAt(start+.5),reachAt(start+2.5),swing)
 const forward=landing-travel
 const lateral=.141*s
 const anchor=V(a.position.x+sin(heading)*forward+cos(heading)*lateral,
    ground+.001+lift,a.position.z+cos(heading)*forward-sin(heading)*lateral)
 foot.position.copy(a.worldToLocal(anchor))
 foot.rotation.set(raise*.48,heading-a.rotation.y+.08*s,0)
 if(checkNow){
  const planted=phase<=1
  const p=foot.getWorldPosition(V())
  if(planted){
   qc.maxFloorError=Math.max(qc.maxFloorError,abs(p.y-ground-.001))
   if(previous[j]){qc.stancePairs++;qc.maxSlip=Math.max(qc.maxSlip,p.distanceTo(previous[j]))}
  }
  previous[j]=planted?p:null
 }
 stains[j].position.set(foot.position.x,.008,foot.position.z);stains[j].material.opacity=.8*(1-lift*2)
 const placeLeg=legs[j]
 placeLeg(a.worldToLocal(body.localToWorld(V(.103*s,.014,0))),foot.position.clone().add(V(0,.094,0)),V(.085*s,0,1),.408)
 let sh=a.worldToLocal(arms[j].getWorldPosition(V()))
 let ang=s*arms[j].rotation.z, target=V(s*(.058+.667*sin(ang)),-.694*cos(ang),.129+.33*aim+.083*sin(5*t+j)).add(sh)
 let armP=cos(cycle-.17)*s
 let runTarget=V(.158*s,-.317+.281*armP,.191+.52*armP).add(sh)
 target.lerp(runTarget,weight)
 let goal=targets[j]
 if(goal)target.lerp(a.worldToLocal(goal.target.clone()),goal.w)
 const placeArm=joints[j]
 placeArm(sh,target,goal?V(.78*s,-.61,.64):V(.33*s,-.52,-.96),.39)
 fists[j].position.copy(target)
 }
 }
 const fig={a,head,body,hat,arms,feet,pose,beam,finish,targets}
 figures.push(fig);pose();return fig
}

function turtle(p,detail=true){
 let a=group(p),torso=group(a,0,.152,0),neck=group(torso,0,.086,.288),arms=[],eyes=[]
 let green=0x40b985,skin=0x75dab0
 shadow(a,0,.009,0,1.37,1.75,.97);shadow(a,0,.011,.04,.839,1.147,.82)
 ball(torso,0xffd686,0,0,0,.292,.138,.371)
 ball(torso,mat(0x12675d,.442),0,.064,-.031,.312,.206,.382)
 ring(torso,0xffc963,0,.024,-.031,.3,.031,true).scale.y=1.235
 if(detail){for(let i=0;i<6;i++){let b=i*pi/3;let o=ball(torso,mat(i%2?0x248067:0x2f9776,.34),.21*sin(b),.184,.242*cos(b)-.036,.107,.041,.134);o.rotation.order="YXZ";o.rotation.y=b;o.rotation.x=.58}
 ball(torso,mat(0x34a379,.35),0,.26,-.041,.134,.025,.146)}
 ball(neck,green,0,.028,.044,.249,.235,.223);ball(neck,skin,0,-.037,.122,.224,.149,.157)
 for(let s of [-1,1]){
 let e=group(neck,.132*s,.07,.208);eyes.push(e)
 ball(e,eye,0,0,0,.065,.082,.046);ball(e,glint,-.013,.028,.042,.016)
 if(detail){ball(neck,0xff9770,s*.181,-.022,.205,.037,.013,.012);ball(neck,0x227763,s*.041,.001,.272,.009)}
 for(let i=0;i<2;i++){let w=group(torso,s*(i?.19:.227),-.023,i?-.213:.154);arms.push(w);let a1=ball(w,green,s*.101,-.071,.0,i?.123:.183,.053,i?.073:.092);a1.rotation.z=-.36*s}
 }
 if(detail){curve(neck,0x16454b,[[-.064,-.049,.267],[0,-.068,.274],[.064,-.049,.267]],.008)
 for(let j=0;j<6;j++)ball(neck,0x198c73,.078*sin(j*2.4),.245-.018*(j%3),.084+.071*cos(j*2.4),.022,.017,.024)}
 function pose(p,raise=0,walk=1,look=0){
 torso.position.y=.147+.017*walk*sin(p*2)+.014*raise;torso.rotation.z=.105*walk*sin(p);torso.rotation.x=-.077*raise+.054*walk*cos(p*2);torso.rotation.y=.118*sin(p-.5)*walk
 neck.rotation.x=-raise*.38+.098*cos(p);neck.rotation.y=look+.086*walk*sin(p);neck.position.y=.09+.096*raise+.016*sin(p)
 for(let i=0;i<4;i++){arms[i].rotation.y=.783*sin(p+pi*(i%2))*walk+(i%2?.32:0)*(i<2?1:-1);arms[i].rotation.z=.364*cos(p+i*pi)*walk-.151*(i<2?-1:1)*raise}
 for(let e of eyes)e.scale.y=1-.96*(1-step(.005,.086,abs((t+neck.position.x*.5+a.position.x*.37)%2.38-.787)))
 }
 return {a,pose,neck}
}


let lampState=[],crowd=[],props={}
const mirrorCam=new T.PerspectiveCamera(), reflection=new T.WebGLRenderTarget(Math.floor(W*.7),Math.floor(H*.7),{type:T.HalfFloatType,samples:2}), clipPlane=new T.Plane(V(0,1,0),0)
function reflectScene(){
 const y=props.water.position.y
 camera.updateMatrixWorld()
 let p=camera.position.clone(),d=camera.getWorldDirection(V()),h=V(0,1,0).applyQuaternion(camera.quaternion)
 p.y=2*y-p.y;d.y*=-1;h.y*=-1
 mirrorCam.copy(camera);mirrorCam.position.copy(p);mirrorCam.up.copy(h);mirrorCam.lookAt(p.clone().add(d));mirrorCam.fov*=1.17;mirrorCam.updateProjectionMatrix();mirrorCam.updateMatrixWorld()
 sea.mtx.value.multiplyMatrices(mirrorCam.projectionMatrix,mirrorCam.matrixWorldInverse)
 props.water.visible=false;sky.position.copy(p);clipPlane.constant=-y-.008
 if(props.sand)props.sand.visible=false
 R.clippingPlanes=[clipPlane];R.setRenderTarget(reflection);R.render(scene,mirrorCam)
 R.clippingPlanes=[];sky.position.copy(camera.position);props.water.visible=true
 if(props.sand)props.sand.visible=true
}
function ocean(z=0,y=-.13){
 const common=`
 uniform float clock,edge,alpha;uniform vec3 wakes[12];
 float hash(vec2 p){vec3 a=fract(vec3(p.xyx)*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);} // Hash without Sine, (c) 2014 David Hoskins, MIT: see ASSETS.md
 float n(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);}
 vec3 swell(vec2 p,vec2 k,float amp,float speed,float t){float ph=dot(k,p)-t*speed;return amp*vec3(sin(ph),k*cos(ph));}
 vec3 waves(vec2 p,float t){
 vec3 s=swell(p,vec2(1.,3.8),.048,3.8,t)+swell(p,vec2(-1.6,6.6),.022,4.7,t)+swell(p,vec2(-3.3,1.1),.024,3.91,t)+swell(p,vec2(4.,8.5),.012,6.1,t)+swell(p,vec2(2.4,-7.),.008,5.64,t);
 return s*(edge>10.?1.:.34+.48*smoothstep(.35,2.4,edge-p.y));}
 `
 let o=mesh(root,new T.PlaneGeometry(90,83,540,524),new T.ShaderMaterial({uniforms:{clock:{value:0},edge:{value:z},alpha:{value:0},reflectMap:{value:reflection.texture},mtx:{value:new T.Matrix4()},wakes:{value:Array.from({length:12},()=>V(50,50,0))}},vertexShader:common+`
 varying vec3 world;
 void main(){vec4 p=modelMatrix*vec4(position,1.);p.y+=waves(p.xz,clock).x;world=vec3(p);gl_Position=projectionMatrix*viewMatrix*p;}`,fragmentShader:common+`
 uniform mat4 mtx;uniform sampler2D reflectMap;varying vec3 world;
 float micro(vec2 p,float t){
 vec2 a=p*vec2(3.2,12.)+vec2(t*.4,-t*1.7);
 return n(a+n(a*.63+2.6))*.022+n(a*2.35+t*1.8)*.008+n(p*vec2(17.,62.)-t*3.1)*.0032;}
 void main(){
 vec2 p=world.xz;vec3 v=normalize(cameraPosition-world);float dist=length(world-cameraPosition);
 float t=clock*1.04;
 float b=n(p*vec2(1.7,3.7)-t*.54),a=n(p*vec2(7.,10.)+b*2.-t*.67);
 float e=edge-p.y+.136*sin(p.x*3.+t)+.347*sin(t*2.1-p.x*.76)+.185*b+.042*a;
 if(e<-.038)discard;
 vec3 wave=waves(p,clock);vec2 grad=wave.yz;
 float j=micro(p,t);vec2 tiny=vec2(micro(p+vec2(.009,0.),t)-j,micro(p+vec2(0.,.009),t)-j)/.009;
 grad+=tiny*.61/(1.+.037*dist);
 float splash=0.;
 if(edge<5.){
 for (int i=0;i<12;i++){
 vec2 rel=p-wakes[i].xy;float r=length(rel);float ph=23.*r-t*9.+float(i)*1.32+(a+b)*2.67;
 float m=wakes[i].z*exp(-r*2.6);grad+=rel/(r+.001)*m*sin(ph)*1.25;
 splash+=m*smoothstep(.23,1.,sin(ph))*(.22+a)*smoothstep(.17,.79,a);
 }}
 vec3 N=normalize(vec3(-grad.x,1.,-grad.y));vec3 ray=reflect(-v,N);
 vec4 ndc=mtx*vec4(world,1.);
 vec2 uv=ndc.xy/ndc.w*.5+.5;
 uv+=vec2(grad.x,-grad.y)*vec2(.096,.126)*(1.-.7*smoothstep(3.,16.,dist));
 vec3 env=texture2D(reflectMap,clamp(uv,.001,.999)).rgb;
 float fres=.075+.91*pow(1.-clamp(dot(N,v),0.,1.),4.);
 vec3 col=mix(vec3(.019,.206,.214),vec3(.002,.035,.065),smoothstep(.0,2.85,e)*.91+.045*b);
 col*=.82+.19*b+.09*a+wave.x*2.;
 col=mix(col,env,min(.94,.305+fres*.926));
 vec3 moon=normalize(vec3(.133,.24,-1.));
 float m=max(0.,dot(ray,moon));
 col+=vec3(.26,.67,1.)*(pow(m,28.)*.18+pow(m,350.)*1.28+pow(m,1280.)*2.4);
 float spray=n(p*vec2(23.,26.)+vec2(.7,-.31)*t);float foam=(1.-smoothstep(.018,.109,e))*(.34+.42*a+.19*spray)+(1.-smoothstep(.017,.633,e))*smoothstep(.44,.82,a*.63+b*.27+wave.x*5.+.14*spray);
 col=mix(col,vec3(.71,1.,1.)*(.46+.48*a),clamp(foam+splash*1.17,0.,.94));
 col=mix(col,vec3(.066,.204,.322),smoothstep(8.,53.,dist)*.51);
 gl_FragColor=vec4(col,1.);}`,side:T.DoubleSide}),0,y,-27)
 o.rotation.x=-pi/2;o.castShadow=o.receiveShadow=false;sea=o.material.uniforms;props.water=o
}

function village(z,rows=1){
 for(let j=0;j<rows;j++)for(let i=-6;i<=6;i++){
 let h=group(root,i*2.24+.74*(j%2),j*1.14-.2,z-j*2.5),hh=rr(2.32,4),c=[0x4e6378,0x98514a,0xd19358,0x306681,0x3e6680,0x82423f][(i+j+15)%6]
 h.rotation.y=rr(-.12,.12);box(h,surface('paint',c),0,hh*.5,0,2.1,hh,2.15)
 let roof=surface('slate',0x375273)
 for(let s of [-1,1]){box(h,roof,s*.576,hh+.44,0,1.62,.14,2.55).rotation.z=s*-.71;box(h,0xb7afb0,s*.576,hh+.44,1.267,1.62,.069,.061).rotation.z=s*-.71;box(h,0x444154,s*.993,hh*.5,1.075,.061,hh,.058)}
 let tri=new T.Shape();tri.moveTo(-1.066,-.03);tri.lineTo(1.066,-.03);tri.lineTo(0,.881);tri.closePath()
 mesh(h,geo('gable',()=>new T.ExtrudeGeometry(tri,{depth:2.13,bevelEnabled:false})),surface('paint',c),0,hh,-1.065)
 ring(h,navy,0,hh+.329,1.081,.144,.029);ball(h,0x68505c,0,hh+.329,1.064,.132,.132,.011)
 if(!j){box(h,0x6f5554,0,.309,1.11,2.13,.204,.167)
 let sign=group(h,-.76,hh-.818,1.291);rod(sign,iron,[0,.016,-.19],[0,0,.481],.023)
 box(sign,surface('oak',0x946454),0,-.179,.219,.05,.31,.422)
 ring(h,iron,.855,hh-.95,1.15,.016,.005)
 for(let s of [-1,1]){cyl(h,iron,s*.943,hh*.49,1.123,.028,hh)
 for(let j=0;j<4;j++)cyl(h,brass,s*.943,hh*(.193+.227*j),1.123,.042,.062)}
 }
 
 box(h,0x503044,.59,hh+.836,-.32,.314,1.16,.388)
 box(h,roof,.59,hh+1.414,-.32,.416,.147,.45)
 let pane=lit(i%2?0xffac31:0xffd68c,2.49);lampState.push([pane,pane.color.clone(),(i+6)/13])
 for(let row=0;row<2;row++)for(let s of [-1,1]){
 let y=hh-.6-row*1.14,x=s*.463
 box(h,navy,x,y,1.086,.592,.793,.103)
 box(h,pane,x,y,1.148,.45,.651,.036)
 box(h,navy,x,y,1.179,.036,.65,.01)
 box(h,navy,x,y,1.182,.45,.042,.02)
 box(h,0x8f8c8b,x,y-.388,1.14,.68,.069,.17)
 if(!j){let o=glow(h,0xff8622,x,y,1.28,1.92,.34);lampState.push([o,.34,(i+6)/13])}
 }
 }
}
function lamps(z=-2){
 for(let i=-3;i<=3;i++){
 let a=group(root,i*3.38,0,z),h=3.12
 cyl(a,iron,0,h*.5,0,.053,h,.091)
 cyl(a,iron,0,.245,0,.13,.5,.206)
 for(let y of [.5,2.76,2.96,3.095])cyl(a,brass,0,y,0,.117,.053)
 cyl(a,iron,0,3.13,0,.266,.147,.12,6)
 let bulb=lit(0xffcc66,6);lampState.push([bulb,bulb.color.clone(),.5+i*.14])
 cyl(a,bulb,0,3.48,0,.335,.586,.225,6)
 for(let j=0;j<6;j++){let d=j*pi/3;rod(a,iron,[.221*sin(d),3.17,.221*cos(d)],[.345*sin(d),3.79,.345*cos(d)],.019)}
 cyl(a,iron,0,3.912,0,.045,.276,.428,6)
 ball(a,brass,0,4.087,0,.063)
 let o=glow(a,0xff8219,0,3.51,.31,3.65,.84);lampState.push([o,.84,.5+i*.14])
 if(abs(i)<2){let l=add(a,new T.PointLight(0xff9441,10,6,1.69),0,3.34,.3);lampState.push([l,10,.5+i*.14])}
 }
}
function dim(d){for(let [o,c,k] of lampState){let f=1-step(k*.67,k*.67+.14,d);if(o.isColor)continue;if(o.isSprite)o.material.opacity=c*f;else if(o.isLight)o.intensity=c*f;else o.color.copy(c).multiplyScalar(.002+f)}}
function land(){
 let m=floorMat('#efbf91');props.sand=box(root,m,0,-.165,3,36,.32,30)
 for(let i=0;i<80;i++){let x=rr(-8,8),z=rr(-7,8);if(abs(x)<2.57&&abs(z)<3)continue
 if(z<-.98||((i%3!==0)&&abs(x)<1.9))continue;let sz=rr(.027,.153);ball(root,i%4?0x947670:0xf9d794,x,.005,z,sz,.54*sz,.76*sz).rotation.y=rand()*6}
 for(let i=0;i<17;i++){let x=rr(3.21,8)*(i%2?1:-1),z=rr(.6,5);
 ball(root,0x97867b,x,0,z,.42,.225,.309);for(let j=0;j<6;j++)ball(root,0x438077,x+rr(-.18,.18),.21,z,.052,rr(.22,.62),.041).rotation.z=rr(-.75,.75)}
}
function tracks(xs=5){
 for(let j=0;j<xs;j++)for(let i=-11;i<=14;i++){
 let z=i*.25,x=(j-(xs-1)*.5)*1.13+.14*sin(i*.36+j*3)
 for(let s of [-1,1]){let b=ball(root,0x856249,x+s*.101,.001,z+s*.023,.082,.009,.031);b.rotation.y=.54*s;let q=ball(root,0xe9bc81,x+s*.101,.003,z+.034+s*.023,.081,.013,.012);q.rotation.y=.54*s}
 }
}
function pier(width=14,z=0){
 let wood=floorMat('#995944',true)
 for(let i=-8;i<=8;i++){let y=rr(-.007,.002);let plank=box(root,surface('oak',[0xd79065,0xd18d69,0xb98569,0xd99973][(i+8)%4],(i+8)%4),0,y-.088,z+i*.342,width,.17,.33);plank.rotation.y=(i%2)*pi
 for(let j=-3;j<=3;j++)for(let s of [-1,1]){let bolt=cyl(root,iron,j*2.28,y-.002,z+i*.342+s*.092,.023,.005,.025,8);bolt.castShadow=false}}
 for(let i=-3;i<=3;i++){let x=i*2.28;for(let s of [-1,1]){
 if(s===1||props.cleanPier&&s<0)continue;let a=group(root,x,0,z+2.7*s);cyl(a,surface("oak",0x916656),0,-.203,0,.154,1.58,.166,12)
 for(let j=0;j<4;j++)ring(a,0xd2a268,0,.344+j*.045,0,.154,.029,true)
 if(i<3&&s<0)curve(a,0xb38a64,[[0,.44,0],[1.14,.132,0],[2.28,.44,0]],.045)
 }}
}
function boat(x,z,i){
 let o=group(root,x,-.32,z);let color=[0xb52824,0x25868e,0xe88d27][i%3]
 let hull=ball(o,color,0,0,0,1.43,.48,.69);ball(o,white,0,.224,0,1.36,.213,.648)
 box(o,0x693b29,0,.336,0,2.39,.104,.86)
 box(o,white,-.16,.72,0,1.126,.78,.797)
 box(o,navy,-.16,1.13,0,1.38,.116,1)
 for(let s of [-1,1]){box(o,lamp,s*.234-.16,.86,.411,.365,.288,.035);glow(o,orange,s*.234-.16,.86,.45,1.07,.52)}
 cyl(o,coral,-.41,1.392,0,.154,.496)
 cyl(o,black,-.41,1.625,0,.184,.128)
 cyl(o,brass,.55,1.134,0,.037,1.66)
 for(let j of [-1,1]){
 let c=group(o,-.143,.544,.495);box(c,0x714431,.439*j,0,0,.048,.566,.091)
 rod(o,iron,[.552,1.906,.013],[j*1.134,.431,.169],.012)
 rod(o,iron,[j*1.136,.327,.166],[j*1.136,.528,.166],.018)
 rod(o,iron,[j*1.136,.51,.166],[j*.651,.51,.381],.014)
 box(o,iron,.52*j-.16,.851,.447,.041,.32,.052)
 }
 for(let s of [-1,1]){box(o,navy,s*.234-.16,.86,.441,.019,.292,.022);box(o,navy,s*.234-.16,.864,.443,.365,.019,.022)}
 ring(o,white,-.876,.545,.428,.159,.044)
 for(let j=0;j<4;j++)ball(o,coral,-.876+.159*sin(j*pi/2),.545+.159*cos(j*pi/2),.429,.054)
 cyl(o,navy,.55,1.633,0,.056,.11)
 ball(o,lamp,.55,2.011,0,.051);glow(o,orange,.55,2.03,0,.581,.41)
 let flag=box(o,coral,.777,1.848,0,.443,.232,.021)
 for(let j=-1;j<=1;j++)ring(o,navy,.789*j,.27,.68-.1*abs(j),.13,.052)
 anim.push(()=>{o.position.y=-.253+.091*sin(t*2+i);o.rotation.z=sin(t*1.73+i)*.049;o.rotation.y=-.36+sin(t+i)*.065;flag.rotation.y=.35*sin(8*t+i)});return o
}
function tower(){
 let a=group(root);props.tower=a
 for(let i=0;i<21;i++){let q=i*2.4,r=rr(.71,2.16);ball(a,0x354157,r*sin(q),-.17,r*cos(q),rr(.48,1.31),rr(.49,1.15),rr(.46,1.25))}
 for(let i=0;i<5;i++){let h=1.36,r=1.452-i*.129;cyl(a,surface("blocks",i%2?0xe53a2a:0xffedd7),0,h*(i+.5),0,r-.129,h+.01,r,40);let w=group(a,0,h*(i+.5),r-.048);ring(w,brass,0,0,0,.21,.046);ball(w,lamp,0,0,0,.186,.186,.04)}
 cyl(a,iron,0,6.81,0,1.45,.31,1.1);cyl(a,coral,0,7,0,1.47,.112)
 ring(a,brass,0,7.53,0,1.397,.033,true)
 for(let i=0;i<20;i++){let ang=i*pi/10;cyl(a,iron,1.4*sin(ang),7.26,1.4*cos(ang),.022,.543)}
 for(let i=0;i<8;i++){let ang=i*pi/4;cyl(a,iron,.897*sin(ang),7.89,.897*cos(ang),.047,1.69)}
 cyl(a,iron,0,7.194,0,.93,.334)
 cyl(a,coral,0,8.969,0,.114,.85,1.269)
 cyl(a,brass,0,9.52,0,.044,.726);ball(a,brass,0,9.9,0,.107)
 let b=group(a,0,7.964,0);props.beacon=b
 ball(b,lamp,0,0,0,.564,.633,.564);glow(b,0xffac29,0,0,.52,6,.83)
 add(b,new T.PointLight(0xffbd66,13,6),0,0,0)
 let bm=new T.ShaderMaterial({transparent:true,blending:T.AdditiveBlending,depthWrite:false,side:T.DoubleSide,vertexShader:'varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'varying vec2 v;void main(){gl_FragColor=vec4(1.,.68,.22,.21*pow(clamp(1.-v.y,0.,1.),1.23));}'})
 for(let s of [-1,1]){let beam=mesh(b,new T.CylinderGeometry(2.06,.224,16,40,1,true),bm,s*8,0,0);beam.rotation.z=-s*pi*.5;beam.castShadow=false}
}

function shoreline(edge=-.72){
 land();ocean(edge,.038)
 const geo=new T.PlaneGeometry(36,30,1,160);geo.rotateX(-pi/2)
 const p=geo.attributes.position
 for(let k=0;k<p.count;k++)p.setY(k,-.005-.28*step(.14,1.35,edge-p.getZ(k)-3))
 geo.computeVertexNormals()
 let sand=props.sand;sand.geometry=geo;sand.position.y=0;sand.scale.set(1,1,1)
 let beach=sand.material.clone();sand.material=beach
 beach.onBeforeCompile=shader=>{
 shader.uniforms.shore={value:edge};shader.uniforms.tick=sea.clock
 shader.vertexShader='varying vec3 groundPos;\n'+shader.vertexShader.replace('#include <project_vertex>','#include <project_vertex>\n groundPos=(modelMatrix*vec4(transformed,1.)).xyz;')
 shader.fragmentShader='varying vec3 groundPos;uniform float shore,tick;\n'+shader.fragmentShader
 shader.fragmentShader=shader.fragmentShader.replace('#include <roughnessmap_fragment>','#include <roughnessmap_fragment>\n float wetness=1.-smoothstep(.546,1.024,groundPos.z-shore-.228*sin(groundPos.x*1.2)-.075*sin(groundPos.x*3.2+tick));diffuseColor.rgb*=mix(vec3(1.),vec3(.417,.513,.587),wetness);roughnessFactor=mix(roughnessFactor,.211,wetness);')
 }
}
// Monotone cubic motion. A single time drives position, aim, angle and focus.
function glide(points,f){
 let i=Math.max(0,points.findLastIndex(row=>row[0]<=f))
 if(i===points.length-1)return points[i].slice(1)
 let a=points[i],b=points[i+1],len=b[0]-a[0],x=cl((f-a[0])/len)
 return a.slice(1).map((v,k)=>{
  let j=k+1,rate=(p,q)=>(q[j]-p[j])/(q[0]-p[0])
  let slope=(p,q)=>p*q>0?2*p*q/(p+q):0,r=rate(a,b)
  let l=i?slope(rate(points[i-1],a),r):r
  let h=points[i+2]?slope(r,rate(b,points[i+2])):r
  return mix(v,b[j],S(x))+x*(1-x)*len*((1-x)*l-x*h)
 })
}
function follow(points,f){
 let q=glide(points,f);cam(q.slice(0,3),q.slice(3,6),q[6],q[7]??0,q[8]??.84)
}
function wake(id,x,z,amount){
 if(sea)sea.wakes.value[id].set(x,z,cl(amount))
}
function caption(f){
 const cue=words.find(([a,b])=>f>=a&&f<b)
 if(!cue)return
 const [a,b,word,accent]=cue,p=cl((f-a)/4)
 ctx.save();ctx.translate(W/2,H*.798)
 ctx.font='900 82px sans-serif';ctx.textAlign='center';ctx.textBaseline='middle'
 let z=W/1080*(.92+.08*spring(p))*Math.min(1,828/ctx.measureText(word).width)
 ctx.scale(z,z);ctx.lineJoin='round';ctx.lineWidth=17;ctx.strokeStyle='#090d1b'
 ctx.strokeText(word,0,0);ctx.fillStyle=accent?'#ffe075':'#fffdf9';ctx.fillText(word,0,0);ctx.restore()
}
base()
const direct=build({T,V,root,scene,cam,follow,glide,light,hemi,rim,sunLight,practical,keeper,turtle,reach,
 shoreline,wake,ocean,land,village,lamps,dim,pier,boat,tower,tracks,props,group,add,ball,box,cyl,ring,
 rod,curve,bubble,glow,shadow,mesh,mat,lit,surface,step,cl,mix,pi,tau,sin,cos,ease,spring})
let lastCamera
function expose(f,inspect){
 checkNow=inspect;t=f/30;u=f/(frames-1)
 direct(f,t,u)
 for(const actor of figures)actor.finish()
 for(const fn of anim)fn()
 if(sea){sea.clock.value=t;reflectScene()}
 if(checkNow){
  let state=[...camera.position.toArray(),...camera.quaternion.toArray(),camera.fov]
  if(!state.every(Number.isFinite))throw Error('Invalid camera')
  if(lastCamera&&state.every((n,i)=>abs(n-lastCamera[i])<1e-7))qc.stopped++
  lastCamera=state
 }
 R.setRenderTarget(RT);R.render(scene,camera)
 fsQ.uniforms.time.value=t;fsQ.uniforms.focal.value=focus;fsQ.uniforms.ap.value=iris;fsQ.uniforms.gain.value=grade
 R.setRenderTarget(null);R.render(screen,lens)
}
window.frame=f=>{
 const blur=shutter(f)
 const samples=blur>0&&f>0&&f<frames-1?[[-blur,1],[0,.74],[blur,.205]]:[[0,1]]
 for(const [off,w] of samples){
  expose(f+off,off===0);ctx.globalAlpha=w;ctx.drawImage(R.domElement,0,0)
 }
 ctx.globalAlpha=1;caption(f)
 return output.toDataURL('image/jpeg',.965).split(',')[1]
}
window.qc=qc
