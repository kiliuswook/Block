'use strict'
const $=s=>document.getElementById(s),{sin,cos,PI}=Math,TAU=2*PI,frac=x=>x-Math.floor(x),rnd=i=>frac(sin(i*12.9898+78.233)*43758.5453)
const state={mode:0,size:0,theme:0,view:innerWidth<940?2:0}
const titles=['현재 게임','젤리 기포','테마별 암석','겹쳐 흐르는 용암'],notes=['기존 암석과 작은 기포가 함께 떠오릅니다.','큰 기포가 부풀고 터지며 둥근 파문을 남깁니다.','지역마다 암석의 모양과 개수가 달라집니다.','두 겹의 뜨거운 물결이 서로 다른 방향으로 흐릅니다.']
const palettes=[
 ['용암 지대','황금빛 기포와 주홍빛 흐름을 강조했습니다. B안의 갈라진 암석은 벽면의 용암과 색을 맞췄습니다.','#ffbe43','#fa5727','#bc2830','#763047','#ba5341'],
 ['깊은 동굴','짙은 자주색 그림자와 느린 움직임을 사용했습니다. B안의 암석은 푸른 동굴빛을 받습니다.','#ffac41','#eb533c','#9a3053','#423456','#7672a5'],
 ['크리스털 동굴','보랏빛 층을 더하고 기포의 속도를 낮췄습니다. B안의 암석에는 작은 결정이 붙어 있습니다.','#ffb755','#ef5561','#932f73','#5a326c','#c466c1'],
 ['지하 유적','호박빛 표면에 적갈색 음영을 넣었습니다. B안에는 금이 간 석재를 사용했습니다.','#ffc154','#ef6a2e','#ae3d2b','#7e4338','#cd8c4c'],
 ['지하 숲','작은 기포의 수를 늘리고 B안의 암석은 두 개로 줄였습니다.','#ffc95e','#ff7242','#b34846','#594046','#a48a5b'],
 ['지상 입구','산호색으로 밝아진 용암 위로 수증기가 피어오르며 07 구름 협곡을 예고합니다.','#ffcb75','#ff815a','#cb435b','#844051','#dc846a']]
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
 const path='assets/'+state.mode+'_'+(state.size?1280:1048)+'_z'+state.theme+'.webp'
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
 for(const x of [48,204,405])tile(c,2,x+9*sin(t*.7+x),44+6*cos(t*1.3+x))
 for(const [x,s] of [[66,1],[283,.69],[414,.87]]){let a=x+14*sin(t*.61+x);tile(c,0,a,wave(a)+14,s)}
 for(let i=0;i<5;i++){
  let q=t/(2.1+1.4*rnd(i+11))+rnd(i+21),u=frac(q),x=22+436*rnd(i+51+Math.floor(q)),y=wave(x)
  if(u<.68){let z=u/.68;tile(c,1,x,y+5+29*(1-z)**2,(.5+.625*rnd(i+41))*Math.min(1,z*4))}
  else{let z=(u-.68)/.32;for(let j of [-1,1])oval(c,x+j*z*17,y-4*z*(1-z)*(j>0?11:18),3.7*(1-z*z),3.7*(1-z*z),'#ffbf42')}
 }
}
function path(c,d,fill,line,w=1){
 const p=new Path2D(d);if(fill){c.fillStyle=fill;c.fill(p)}
 if(line){c.strokeStyle=line;c.lineWidth=w;c.stroke(p)}
}
function ellipseRing(c,x,y,w,h,col,l){
 c.beginPath();c.ellipse(x,y,w,h,0,0,TAU);c.strokeStyle=col;c.lineWidth=l;c.stroke()
}
function glass(c,x,y,r,col,base){
 c.save();c.translate(x,y);c.scale(r/12,r/12)
 const g=c.createRadialGradient(-3,-6,0,0,0,13)
 g.addColorStop(0,'#fff0a0');g.addColorStop(.45,col);g.addColorStop(.84,base);g.addColorStop(1,'#ffcf68')
 oval(c,0,0,12,11.6,g);ellipseRing(c,0,0,11.8,11.4,'#ffdf83cc',1.3)
 path(c,'M-7 -4 Q-5 -8 -1 -8',null,'#fff8d6',2.4)
 c.restore()
}
function simmer(c,k,z,u,p){
 const count=[6,5,6,5,9,7][z]+(k===1?3:k===3?-1:0)
 for(let i=0;i<count;i++){
  const seed=53*z+i*11+4,q=u/(1.8+2.2*rnd(seed))+rnd(seed+4),f=frac(q),n=Math.floor(q)
  const x=22+(436/count)*(i+.22+.56*rnd(n*19+seed))+6*sin(f*PI*2+seed),y=wave(x)+12
  const r=(k===1?1.22:.88)*(4+9*rnd(2*n+seed+1))
  if(f<.76){
   const a=f/.76,v=y+49*(1-a)**1.7
   glass(c,x,v,r*(.32+.68*a)*Math.min(1,a*5),p[2],p[3])
  }else{
   const a=(f-.76)/.24
   c.save();c.globalAlpha=1-a
   ellipseRing(c,x,y+2,r*(1+a*1.7),2+3*a,'#ffe69d',2)
   for(const d of [-1,1])oval(c,x+d*(5+1.5*r*a),y-4*a*(1-a)*(d>0?13:19),r*.26,r*.33,'#ffde77')
   c.restore()
  }
 }
}
function stone(c,x,y,s,z,i,u,p){
 c.save();c.translate(x,y);c.scale(s,s)
 oval(c,0,9,37,6,'#96284468');ellipseRing(c,0,7,37+2*sin(u+i),5.4,'#ffd671',2.4)
 c.rotate(.055*sin(u*1.3+i*2))
 if(i%2)c.scale(-1,1)
 const shell=['M-29 5 Q-30 -5 -19 -12 Q-14 -16 2 -15 Q13 -17 23 -7 Q30 -1 28 6 Q24 12 -4 11 Q-26 12 -29 5Z','M-27 4 Q-26 -9 -14 -10 L8 -11 Q21 -12 27 0 Q31 9 15 10 L-16 11 Q-30 9 -27 4Z','M-28 6 Q-30 -4 -13 -12 Q-4 -18 9 -12 L24 -5 Q32 5 24 9 Q-22 16 -28 6Z'][z===3?1:i%3]
 path(c,shell,grad(c,-15,11,p[6],p[5],'#622639'),'#512232',2.1)
 c.save();c.clip(new Path2D(shell))
 path(c,'M-30 0 Q-18 -8 -6 -6 T28 -2 L27 -20 H-30Z','#ffc99b38')
 const fissure=z===3?'M-17 -10 L-17 1 L-7 1 L-7 8 M-12 -4 H2 V-12':'M-5 -16 L0 -7 L-6 -1 L2 0 L-2 10 M-6 -1 L-13 -5'
 path(c,fissure,null,'#fc5a30',4.1);path(c,fissure,null,'#ffd476',1.9)
 c.restore()
 if(z===2){
  for(const [a,b,l] of [[7,-7,12],[15,-6,8]]){
   path(c,'M'+(a-5)+' '+b+' l2 -'+l+' 5 -5 3 '+l+' -3 6Z',grad(c,b-l-5,b,'#e9c4ff','#9f5bd9','#6b398f'),'#62326f',1.5)
   path(c,'M'+(a-2)+' '+(b-l)+' l4 -4 -2 9Z','#fceaff')
  }
 }
 path(c,'M-31 6 Q-16 10 0 9 Q18 10 29 6',null,'#ffae42',3)
 c.restore()
}
function steam(c,u,k){
 for(let i=0;i<(k===3?6:4);i++){
  const q=u/(2.2+rnd(i+8))+i*.37,a=frac(q)
  const x=32+412*rnd(77+i+Math.floor(q)*25)+12*sin(a*4+i),y=10-57*a
  c.save();c.translate(x,y);c.globalAlpha=.47*sin(PI*a)**1.6;c.scale(.45+.8*a,.37+.7*a)
  path(c,'M-26 5 C-35 1 -28 -13 -17 -11 C-10 -33 12 -27 13 -14 C27 -17 36 3 21 7 Q-3 13 -26 5Z',grad(c,-24,10,'#fff9de','#ffc4a3','#ffd8b700'))
  c.restore()
 }
}
function ribbon(c,u,z,k,p){
 const speed=[1.1,.84,.74,.86,.92,.71][z]
 for(let i=0;i<2;i++){
  let line=new Path2D()
  for(let x=-4;x<=486;x+=3){
   let a=x*.024+u*speed*(i?-1:1)+i*3.2,b=x*.053-u*1.4+i
   let y=24+i*26+7*sin(a)+3*cos(b)+3*sin(a*2+b*.31)
   if(k===3)y+=Math.pow(.5+.5*sin(x*.077+u*.7+i),4)*(10+7*cos(a))
   if(x<0)line.moveTo(x,y);else line.lineTo(x,y)
  }
  let fill=new Path2D(line);fill.lineTo(490,90);fill.lineTo(-4,90);fill.closePath()
  c.fillStyle=grad(c,18+i*25,84,i?p[4]:p[3],p[4])
  c.globalAlpha=k===3?.86:k===2?.48:.23;c.fill(fill)
  c.lineWidth=k===3?4:2;c.strokeStyle=i?p[2]:'#ffe18a';c.globalAlpha=k===3?.84:.32;c.stroke(line);c.globalAlpha=1
 }
}
function lava(c,k){
 const z=state.theme,p=palettes[z],u=t*[1.09,.86,.8,.91,1.03,.79][z]
 c.save();c.lineJoin=c.lineCap='round'
 ribbon(c,u,z,k,p)
 if(k===3){
  for(let j=0;j<5;j++){
   let x=44+j*94+16*cos(.76*u+j*4),h=10+7*sin(u*1.6+j*5)
   c.save();c.translate(x,8+wave(x));c.scale(1,h/12)
   path(c,'M-23 0 C-7 1 -11 17 0 17 S7 1 23 0Z',grad(c,0,17,p[2]+'00','#ffd95d'))
   oval(c,-2,12,2,2.8,'#fff3aa');c.restore()
  }
 }
 simmer(c,k,z,u,p)
 if(k===2){
  const groups=[[[64,1],[228,.63],[391,.92]],[[99,.91],[344,.72]],[[85,.85],[284,.67],[406,.94]],[[52,.78],[198,1.05],[356,.77]],[[130,.7],[394,.5]],[[288,.58]]]
  groups[z].forEach(([x,s],i)=>stone(c,x+9*sin(.72*u+i*3),25+7*cos(i*8+u*1.25),s,z,i,u,p))
 }
 if(z===5)steam(c,u,k)
 c.restore()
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
 fill(rear,'#f56b28');c.lineWidth=2.4;c.strokeStyle='#532331';c.stroke(rear)
 fill(front,k?grad(c,0,86,...palettes[state.theme].slice(2,5)):grad(c,0,94,'#ff9d32','#fb652b','#da4032'))
 if(k)lava(c,k);else current(c)
 c.translate(0,3);c.strokeStyle='#ffdd75';c.lineWidth=6;c.stroke(front);c.translate(0,-3);c.lineWidth=3.3;c.strokeStyle='#532331';c.stroke(front)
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
 if(running&&!document.hidden&&!$('study').hidden){t=(t+Math.min(.09,(ms-prev)/1000)*Number($('speed').value));dirty=true}
 prev=ms
 if(!base||!dirty||$('study').hidden)return
 dirty=false;$('time').value=t%12;$('sec').textContent=(t%12).toFixed(1)+'초'
 cards.forEach((a,i)=>{if(!a.hidden)paint(a.querySelector('canvas').getContext('2d'),i)})
}
function run(v){running=v;$('run').textContent=v?'일시정지':'재생'}
$('time').oninput=e=>{run(false);t=Math.floor(t/12)*12+Math.min(11.999,Number(e.target.value));dirty=true}
$('run').onclick=()=>run(!running)
$('zoom').onclick=()=>{zoom=!zoom;update()}
run(running);update();requestAnimationFrame(frame)
