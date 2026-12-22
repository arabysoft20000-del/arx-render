// Five seconds. Replace this whole performance for the first real episode.
export const frames=150
// First frame, end frame (exclusive), word, optional emphasis.
export const words=[
 [2,10,'He'],[10,20,'lit'],[20,27,'the'],[27,44,'way.',1],
 [58,72,'They'],[72,84,'took'],[84,92,'the'],[92,112,'lead.',1]
]
// Start, pitch in semitones, gain, decay in seconds, stereo pan.
export const notes=[
 [0,55,.14,.29,-.2],[10,67,.12,.17,.1],[20,70,.105,.23,.22],
 [27,74,.12,.4,.2],[28,50,.16,.3,-.17],[46,62,.061,.14,.11],
 [56,63,.15,.25,-.2],[60,75,.07,.37,.15],[72,70,.14,.26,.12],
 [84,72,.084,.19,-.25],[92,74,.15,.48,.23],[94,50,.16,.46,-.2],
 [104,77,.105,.29,.26],[112,79,.114,.51,-.22],[127,86,.092,.29,.19],
 [129,74,.083,.32,-.17]
]
export const hits=[[9,'click'],[28,'wash'],[57,'peep'],[72,'step'],[89,'step'],[105,'peep'],[124,'wash']]
export const shutter=f=>(f>30&&f<58)||(f>95&&f<117)?.18:0
// Frame, camera XYZ, target XYZ, vertical field of view, roll, focus strength.
const path=[
 [0,-.42,1.56,3.54,-.48,1.79,.19,40,-.036,1.12],
 [29,.49,1.43,3.96,-.41,1.58,.17,41,.018,1.02],
 [52,.67,.67,4.89,-.27,.99,.24,42,.059,.76],
 [85,.376,.39,4.36,-.104,.87,.27,44,.023,.82],
 [111,.11,.345,3.33,.16,.47,.596,43,-.048,1.13],
 [132,.39,.62,4.77,.27,.831,.12,43,-.014,.72],
 [150,.94,.93,5.63,.346,1.23,.035,42,.023,.49]
]
export function build(api){
 const {root,props,light,sunLight,practical,keeper,turtle,shoreline,tower,step,sin,pi,follow}=api
 shoreline(-.59)
 tower();props.tower.scale.setScalar(.52);props.tower.position.set(1.74,-.13,-6.29)
 const guide=keeper(root,false,0xe68c14),babies=[turtle(root),turtle(root)]
 light(0,0,.79);sunLight.color.set(0xffdbad)
 return (f,t)=>{
  const turn=step(23,54,f),walk=step(39,103,f),d=.98*walk
  const lift=step(3,14,f)-step(22,39,f)
  const trail=step(93,132,f)
  guide.a.position.set(-.476+d,0,.005);guide.a.rotation.y=.27+turn*.87-.759*trail
  guide.pose({travel:d,heading:pi/2,strideEnd:.98,walk:sin(pi*walk),
    lean:-.076*sin(pi*walk),left:.18+.178*turn,right:.12+lift*2.15+.93*trail,
    tilt:.09*sin(t*4),pitch:.41*turn,look:.21-.79*turn+.399*trail,
    shock:step(41,58,f)-step(71,92,f),happy:step(71,95,f)})
  guide.beam.material.opacity=.09+step(9,12,f)*.76
  practical.position.set(-.22+d,2.38,1.09);practical.intensity=.9+4.3*step(9,12,f)
  babies.forEach((b,j)=>{
    let progress=step(31+12*j,124+18*j,f)
    b.a.scale.setScalar(.64-.091*j)
    b.a.position.set(-1.39-.35*j+progress*(2.44-.049*j),.003,.561+.376*j+.068*sin(t*5+j))
    b.a.rotation.y=1.36+.107*sin(t*7+j)-1.03*trail
    b.pose(t*9+j*2.16,.22+.71*trail,1-.94*trail,-.11+.18*sin(4*t+j))
  })
  props.beacon.rotation.y=-.83+.56*t
  follow(path,f)
 }
}
