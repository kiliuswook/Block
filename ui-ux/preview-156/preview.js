'use strict'
const $=s=>document.getElementById(s),{sin,cos,PI}=Math,TAU=2*PI,frac=x=>x-Math.floor(x),rnd=i=>frac(sin(i*12.9898+78.233)*43758.5453)
const state={mode:0,size:0,theme:0,view:innerWidth<940?2:0}
const titles=['현재 게임','솜사탕 구름','겹구름','번개 구름'],notes=['작은 구름과 번개가 같은 간격으로 반복됩니다.','큰 덩어리가 천천히 부풉니다. 형태가 단순하고 움직임이 차분합니다.','앞뒤 구름이 다른 속도로 밀려옵니다. 둥근 음영으로 깊이를 줬습니다.','구름 안쪽의 빛이 번개를 따라 번집니다. 위험 신호가 가장 강합니다.']
const palettes=[
 ['구름 협곡','살구빛 윗면과 짙은 산호색 골짜기로 협곡의 높이 차를 이어갑니다.','#ffd290','#ff926c','#ed5263','#a6345f','#6e2c59'],
 ['열린 하늘','경계 아래의 밝은 부분을 넓히고 큰 구름 사이를 띄웠습니다.','#ffdfa3','#ffa889','#f76478','#be4068','#7f3269'],
 ['살구빛 노을','노을과 겹치지 않도록 아래로 갈수록 붉은 자주색을 더합니다.','#ffd183','#ff925d','#f15455','#aa325c','#642755'],
 ['달빛 하늘','따뜻한 경계 아래에 보라색 그림자를 두고 달빛이 닿은 가장자리만 밝힙니다.','#ffd29b','#ff9288','#da517c','#843678','#482765']]
let t=2.8,running=!matchMedia('(prefers-reduced-motion: reduce)').matches,zoom=false,dirty=true,base=null,rev=0
const art=new Image();art.src='assets/tide.svg'
const cards=titles.map((title,i)=>{
 const a=document.createElement('article');a.innerHTML='<h2><i>'+['기존','A','B','C'][i]+'</i>'+title+'</h2><canvas aria-label="'+title+'"></canvas><p>'+notes[i]+'</p>'
 $('cards').append(a);return a
})
function mark(b,on){b.setAttribute('aria-pressed',String(on))}
function update(){ document.getElementById("cards").classList.toggle("zoom",zoom);
 for(const k of Object.keys(state))Array.from($(k).children).forEach((b,i)=>{mark(b,state[k]===i);b.onclick=()=>{state[k]=i;update()}})
 $('cards').classList.toggle('duo',!!state.view)
 cards.forEach((a,i)=>{a.hidden=i>0&&state.view>0&&state.view!==i})
 $('tone').textContent=palettes[state.theme][0];$('detail').textContent=palettes[state.theme][1]
 $('zoom').textContent=zoom?'화면 전체 보기':'하단 확대';mark($('zoom'),zoom)
 const path='assets/'+state.mode+'_'+(state.size?1280:1048)+'_z'+(6+state.theme)+'.webp'
 const id=++rev,im=new Image();im.src=path
 Promise.all([im.decode(),art.decode()]).then(()=>{if(id!==rev)return;base=im
 for(const a of cards){const c=a.querySelector('canvas');c.width=591;c.height=zoom?252:im.height}
 dirty=true}).catch(()=>{$('error').textContent='장면을 불러오지 못했습니다. 새로고침해 주세요.'})
}
const wave=x=>1+3.1*sin(x*.049-t*1.78)+1.9*sin(x*.079-t*1.15+2)+1.2*sin(x*.019+t)
function grad(c,y,end,...cols){let g=c.createLinearGradient(0,y,0,end);cols.forEach((v,i)=>g.addColorStop(i/(cols.length-1),v));return g}
function oval(c,x,y,w,h,col){c.beginPath();c.ellipse(x,y,w,h,0,0,TAU);c.fillStyle=col;c.fill()}
function tile(c,id,x,y,s=1){c.drawImage(art,id%4*280,Math.floor(id/4)*280,280,280,x-70*s,y-([4,5].includes(id)?30:70)*s,140*s,140*s)}
function current(c){
 for(let x of [-4,93,185,288,378,472])tile(c,4,x+6*sin(t*.8+x),39+5*sin(t*1.46+x),1+.1*cos(x))
 for(let x of [51,161,265,375,464])tile(c,5,x+5*cos(.8*t+x),68+4*sin(t*1.2+x),1.15+.11*sin(x))
 for(let x of [99,375])tile(c,3,x+4*sin(x+t),31+3*sin(x+t),.8+.1*sin(x+t*3))
 for(let i=0;i<2;i++){
  let q=t/(2.1+1.4*rnd(i+11))+rnd(i+21),u=frac(q),x=22+436*rnd(i+51+Math.floor(q)),y=wave(x)
  if(u<.68){let z=u/.68;tile(c,1,x,y+5+29*(1-z)**2,(.5+.625*rnd(i+41))*Math.min(1,z*4))}
  else{let z=(u-.68)/.32;for(let j of [-1,1])oval(c,x+j*z*17,y-4*z*(1-z)*(j>0?11:18),3.7*(1-z*z),3.7*(1-z*z),'#ffbf42')}
 }
}
function bolt(c,x,y,s,lit){
 c.save();c.translate(x,y);c.scale(s,s);c.rotate(-.06)
 c.lineJoin='round';let p=new Path2D('M-2 -12 L9 -12 L2 -2 L8 -2 L-7 13 L-4 2 L-10 2 Z')
 c.lineWidth=3.6;c.strokeStyle='#76283a';c.stroke(p);c.fillStyle=lit>.58?'#fffde4':grad(c,-11,10,'#fff8bb','#ffce45');c.fill(p);c.restore()
}
function bank(c,points,top,shade,light,soft){
 // Overlapping rounded lobes share a continuous silhouette and one soft edge.
 let p=new Path2D();p.moveTo(-60,110);p.lineTo(-60,44)
 for(let i=0;i<points.length;i++){
  let [x,y,r]=points[i],l=points[i-1],n=points[i+1]
  let a=l?(l[0]+x)/2:-60,b=n?(n[0]+x)/2:540
  let start=l?Math.max(l[1],y)+Math.min(l[2],r)*.36:y+15
  let end=n?Math.max(n[1],y)+Math.min(n[2],r)*.36:y+15
  p.bezierCurveTo(a+(x-a)*.14,start-(start-y)*.7,x-(x-a)*.53,y,x,y)
  p.bezierCurveTo(x+(b-x)*.56,y,b-(b-x)*.14,end-(end-y)*.78,b,end)
 }
 p.lineTo(540,120);p.closePath()
 c.save();c.clip(p)
 c.fillStyle=grad(c,12,86,top,shade);c.fillRect(0,0,480,100)
 for(let [x,y,r] of points){
  let g=c.createRadialGradient(x-r*.23,y+4,0,x-r*.23,y+4,r*1.15)
  g.addColorStop(0,light+(soft?'76':'ac'));g.addColorStop(1,light+'00');c.fillStyle=g;c.fillRect(x-r*1.5,y-2,r*3,r*1.5)
 }
 c.strokeStyle=light+(soft?'51':'99');c.lineWidth=soft?3:5;c.stroke(p);c.restore()
}
function clouds(c,k){
 const [,,sun,peach,pink,berry,deep]=palettes[state.theme],a=k===1,b=k===2,night=state.theme===3
 const spread=[1,1.16,.96,1.06][state.theme],rate=[1.08,.81,.94,.72][state.theme]
 const u=t*rate,glow=Math.pow(Math.max(0,cos(2.5*u)),8)
 const points=(row,depth,amp)=>row.map(([x,y,r],i)=>[
 x+sin(.84*u+1.3*i+depth)*amp,y+sin(1.48*u+2.35*i+depth)*3.2+(night?2:0),r*spread])
 if(a){
  const back=points([[-13,14,44],[44,23,28],[103,12,54],[167,26,32],[226,17,54],[300,12,49],[347,27,26],[407,13,50],[484,20,52]],1,4)
  bank(c,back,peach,pink,sun,true)
  bank(c,points([[-5,42,56],[74,32,46],[132,46,35],[215,37,62],[299,46,41],[380,33,54],[466,42,54]],2,4),pink,berry,peach,true)
 }else{
  const back=points([[-14,18,30],[34,12,43],[74,22,27],[119,14,39],[175,22,40],[244,12,52],[300,23,27],[357,13,43],[409,22,30],[471,12,55]],1,7)
  const mid=points([[-9,27,45],[55,34,28],[109,23,49],[169,35,24],[216,26,39],[279,33,38],[333,21,51],[394,32,36],[458,24,52],[500,35,31]],3,6)
  bank(c,back,peach,pink,sun,true)
  bank(c,mid,b?pink:berry,b?berry:deep,b?peach:pink,false)
  if(!b)for(let x of [103,363]){
   let g=c.createRadialGradient(x,39,1,x,39,46);g.addColorStop(0,'#fff9ba');g.addColorStop(.38,'#ff925fb0');g.addColorStop(1,'#ff794400')
   c.globalAlpha=.48+.52*glow;c.fillStyle=g;c.fillRect(x-46,6,92,80);c.globalAlpha=1
   c.strokeStyle='#ffd486';c.lineWidth=1.6;c.globalAlpha=.3+.6*glow
   c.beginPath();c.moveTo(x-39,40);for(let j=-3;j<=4;j++)c.lineTo(x+10*j,41+sin(3.8*j+u)*5);c.stroke();c.globalAlpha=1
  }
  bank(c,points([[-6,42,48],[67,53,29],[131,45,47],[188,56,28],[258,40,62],[324,55,29],[398,42,52],[462,54,38],[514,46,37]],4.4,8),b?berry:pink,deep,b?pink:peach,true)
 }
 for(let j of [0,1])bolt(c,(j?363:103)+4*sin(u+j*3),34+2.7*sin(u*1.4+j*1.9),a?.87:b?.96:1.08,k===3?glow:0)
}
function paint(c,k){
 const H=base.height,w=H===1048?440.8:569.4,s=w/480,bottom=H-157,top=bottom-74.4*s
 c.save();if(zoom)c.translate(0,157+252-H)
 c.drawImage(base,0,0)
 c.translate((591-w)/2,top);c.scale(s,s);c.beginPath();c.rect(0,-75,480,74.4+75);c.clip()
 c.fillStyle=grad(c,-55,1,'#ff8a2600','#ff762948');c.fillRect(0,-55,480,56)
 const rear=new Path2D(),front=new Path2D()
 for(let x=0;x<=480;x+=6){let f=x?'lineTo':'moveTo';rear[f](x,-6+3.5*sin(x*.058+t*1.57)+1.7*sin(x*.092+t));front[f](x,wave(x))}
 function fill(p,color){let shape=new Path2D(p);shape.lineTo(480,92);shape.lineTo(0,92);shape.closePath();c.fillStyle=color;c.fill(shape)}
 fill(rear,'#ff8353');c.lineWidth=2.4;c.strokeStyle='#542437';c.stroke(rear)
 fill(front,grad(c,0,94,'#ffa254','#ff7371','#d04b65'))
 if(k)clouds(c,k);else current(c)
 c.translate(0,3);c.strokeStyle='#ffdd75';c.lineWidth=6;c.stroke(front);c.translate(0,-3);c.lineWidth=3.3;c.strokeStyle='#542437';c.stroke(front)
 for(let i=0;i<6;i++){
  const u=frac(t/(1.65+rnd(i+72))+rnd(i+91)),x=12+456*rnd(i+84)+6*sin(u*5+i)
  c.globalAlpha=sin(u*PI)*.88;oval(c,x,-11-u*(14+20*rnd(i+56)),2,2,'#ffca63')
 }
 c.restore()
}


let prev=0
function frame(ms){
 requestAnimationFrame(frame)
 if(ms-prev<30)return
 if(running&&!document.hidden&&!$('study').hidden){t=(t+Math.min(.09,(ms-prev)/1000)*Number($('speed').value))%12;dirty=true}
 prev=ms
 if(!base||!dirty||$('study').hidden)return
 dirty=false;$('time').value=t;$('sec').textContent=t.toFixed(1)+'초'
 cards.forEach((a,i)=>{if(!a.hidden)paint(a.querySelector('canvas').getContext('2d'),i)})
}
function run(v){running=v;$('run').textContent=v?'일시정지':'재생'}
$('time').oninput=e=>{run(false);t=Number(e.target.value);dirty=true}
$('run').onclick=()=>run(!running)
$('zoom').onclick=()=>{zoom=!zoom;update()}
function proof(n){
 Array.from($('steps').children).forEach(b=>mark(b,b.value===String(n)))
 document.querySelectorAll('#proof img').forEach((im,i)=>im.src='assets/'+(i?'new':'old')+n+'.webp')
 $('reason').textContent=n===4049?'전환 직전입니다. 두 화면 모두 공허의 틈이 보입니다.':n===4151?'전환이 끝나고 용암만 보입니다.':'왼쪽에 갑자기 등장하던 은하 소용돌이를 제거했습니다. 오른쪽에서는 공허의 틈이 용암으로 이어집니다.'
}
for(const n of [4049,4051,4100,4125,4151]){
 const b=document.createElement('button');b.textContent=n/10+'층';b.value=n;b.onclick=()=>proof(n);$('steps').append(b)
}
$('swap').onclick=()=>{
 const f=$('fix').hidden;$('fix').hidden=!f;$('study').hidden=f
 $('swap').textContent=f?'구름 시안으로':'공허 → 용암 수정 전후'
 $('title').textContent=f?'공허 → 용암':'위험 구름 비교'
 if(f)proof(4051);else dirty=true
}
run(running);update();requestAnimationFrame(frame)

