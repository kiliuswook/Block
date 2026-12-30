'use strict'
const $=s=>document.getElementById(s),{sin,cos,PI}=Math,TAU=2*PI,frac=x=>x-Math.floor(x),rnd=i=>frac(sin(i*12.9898+78.233)*43758.5453)
const state={mode:0,size:0,theme:0,view:innerWidth<940?2:0}
const titles=['현재 게임','간결한 형태','젤리 입체감','강한 움직임'],notes=['같은 높이의 기존 위험 표면입니다.','','','']
const options=[
 ['가는 홍염 두 줄이 느리게 솟습니다.','두꺼운 홍염에 빛방울이 흐르고 두 겹의 태양 표면이 출렁입니다.','네 곳에서 홍염이 솟으며 불꽃이 이동합니다.'],
 ['크기가 다른 두 나선이 잔잔하게 회전합니다.','밝은 주 은하와 작은 위성 은하가 별빛 띠로 연결됩니다.','중앙의 넓은 은하 위로 유성이 가로지릅니다.'],
 ['좁은 틈이 열리고 가장자리에 작은 별이 흐릅니다.','겹겹의 보랏빛 안쪽 면이 움직이며 균열에 깊이를 줍니다.','별과 빛의 고리가 중앙으로 빨려 들어갑니다.']]
const palettes=[
 ['11 지구 궤도','태양 플라스마가 노란 경계를 넘어 발판으로 보이지 않는지 확인해 보세요.'],
 ['12 나선 은하','은하의 크기와 밝기를 바꿔 배경과 하단이 시선을 나누는 정도를 비교해 보세요.'],
 ['13 차원의 공허','가장 어두운 틈에서도 위험선이 먼저 보이는지 확인해 보세요.']]
const tones=[
 [['#ffb642','#ff7624','#e83f2f'],['#ffb449','#ff742f','#dd4334'],['#ffbc50','#fc6d32','#bc2946'],['#ffac3a','#f95928','#c31e4c']],
 [['#ff9050','#ef586f','#903a88'],['#ff9656','#ed597c','#9b3e8d'],['#ff955d','#e34c83','#652486'],['#ff915a','#c8439d','#341568']],
 [['#ff7756','#ae396f','#291b54'],['#ff8364','#bd4072','#372064'],['#ff8365','#a53979','#362063'],['#ff8658','#9b316f','#22104e']]]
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
 $('ref').href=path.replace('_z','_ref')
 cards.forEach((a,i)=>{if(i)a.querySelector('p').textContent=options[state.theme][i-1]})
 const id=++rev,im=new Image();im.src=path
 Promise.all([im.decode(),art.decode()]).then(()=>{if(id!==rev)return;base=im
 for(const a of cards){const c=a.querySelector('canvas');c.width=591;c.height=zoom?252:im.height}
 dirty=true}).catch(()=>{$('error').textContent='장면을 불러오지 못했습니다. 새로고침해 주세요.'})
}
const wave=x=>1+3.1*sin(x*.049-t*1.78)+1.9*sin(x*.079-t*1.15+2)+1.2*sin(x*.019+t)
function grad(c,y,end,...cols){let g=c.createLinearGradient(0,y,0,end);cols.forEach((v,i)=>g.addColorStop(i/(cols.length-1),v));return g}
function oval(c,x,y,w,h,col){c.beginPath();c.ellipse(x,y,w,h,0,0,TAU);c.fillStyle=col;c.fill()}
function tile(c,id,x,y,s=1){c.drawImage(art,id%4*280,Math.floor(id/4)*280,280,280,x-70*s,y-([4,5].includes(id)?30:70)*s,140*s,140*s)}
function ellipseRing(c,x,y,w,h,col,l){
 c.beginPath();c.ellipse(x,y,w,h,0,0,TAU);c.strokeStyle=col;c.lineWidth=l;c.stroke()
}
const TAU2=TAU*2
function line(c,p,color,w){c.strokeStyle=color;c.lineWidth=w;c.stroke(p)}
function curve(f,n=80){
 const p=new Path2D()
 for(let i=0;i<=n;i++){let [x,y]=f(i/n);if(!i)p.moveTo(x,y);else p.lineTo(x,y)}
 return p
}
function band(c,p,col){
 const q=new Path2D(p);q.lineTo(480,100);q.lineTo(0,100);q.closePath()
 c.fillStyle=col;c.fill(q)
}
function haze(c,x,y,w,h,col,opacity=1){
 c.save();c.translate(x,y);c.scale(w,h)
 let g=c.createRadialGradient(0,0,0,0,0,1);g.addColorStop(0,col);g.addColorStop(1,col+'00')
 c.globalAlpha*=opacity;oval(c,0,0,1,1,g);c.restore()
}
function star(c,x,y,r,col='#fff3b9'){
 c.save();c.translate(x,y);c.scale(r,r)
 c.beginPath();c.moveTo(0,-1.25)
 for(let i=0;i<4;i++){c.quadraticCurveTo(.14,-.14,1.25,0);c.rotate(PI/2)}
 c.fillStyle=col;c.fill();c.restore()
}
function sparkle(c,n,y,h,speed,col){
 for(let j=0;j<n;j++){
  let a=frac(t*speed+rnd(j+7)),f=sin(a*PI),x=15+rnd(j+36)*450+8*sin(j+t*.8)
  c.save();c.globalAlpha=f;star(c,x,y+h*rnd(j+71)-a*7,(1.7+3.3*rnd(21+j))*f,col);c.restore()
 }
}
function solar(c,k){
 const old=k===0
 let arcs=[[[91,62,1,2.05*t+1,1],[353,61,.89,1.62*t+3.7,-1],[428,68,.54,2.35*t+2,-1]],
 [[104,59,.84,1.32*t+1,1],[367,60,.65,1.26*t+4,-1]],
 [[92,61,1.06,1.7*t+.8,1],[320,64,.72,1.32*t+3.6,-1],[386,65,.94,1.69*t+2,-1]],
 [[57,62,.65,1.9*t,1],[171,61,1.05,t*2.2+1,1],[337,62,.96,t*1.94+2,-1],[418,64,.7,t*2.4+1,-1]]][k]
 if(k)for(let j=0;j<4;j++)haze(c,60+123*j,42,82,40,'#fff6a3',.23+.15*sin(j+t*2))
 for(let [x,y,s,ph,dir] of arcs){
  const a=.5-.5*cos(ph),h=(17+30*a)*(k===2?1.04:1),w=35+5*sin(ph+.2),d=dir*(11+16*a)
  const point=u=>{let v=1-u;return [x+s*(-w*v*v*v+3*(-w-18+d)*u*v*v+3*(w+25+d)*u*u*v+w*u*u*u),y+s*(3*v*v*v-3*h*(1.28*v+1.42*u)*u*v+5*u*u*u)]}
  const p=curve(point,32)
  if(k===1)line(c,p,'#ffd260',8*s)
  else{
   line(c,p,k===2?'#cc3f2b':old?'#df4b21':'#ff512e',s*(k===2?17:12))
   line(c,p,k===2?'#ff821e':'#ff9d24',s*(k===2?13:8))
   line(c,p,k===2?grad(c,13,62,'#fff5aa','#ffbc37'):'#ffe584',s*(k===2?7:3))
   if(k===2)line(c,curve(u=>point(.2+u*.28),14),'#fffad9',2.6*s)
   if(k===3)line(c,curve(u=>{let [x,y]=point(u);return [x+8*sin(PI*u),y+8*sin(PI*u)]},26),'#ffed7a',2)
  }
  for(let i=0;i<(k===1?1:2);i++){
   const u=frac(ph/TAU+i*.5),[px,py]=point(u),r=s*(2.8+1.5*sin(PI*u))
   if(k===3){haze(c,px,py,20,20,'#ffff92');star(c,px,py,6)}
   else oval(c,px,py,r,r,'#fff6ae')
  }
 }
 let crest=curve(u=>[480*u,57+6*sin(.037*480*u+t*.98)+2.2*sin(.078*480*u-1.52*t)])
 band(c,crest,old?'#ff8c1f':grad(c,48,82,'#ffaf31','#f0482a'));line(c,crest,'#ffdb58',3)
 if(old)for(let j=0;j<5;j++){let x=33+97*j+10*sin(.7*t+j*4);tile(c,2,x,67+4*sin(x*.036+t),.48)}
 if(k===2||k===3){
  const p=curve(u=>[480*u,69+3*sin(25*u+t)+4*cos(18*u-t*1.4)])
  band(c,p,'#ea462f99');line(c,p,'#ffb434',2.3)
 }
 for(let j=0;j<(k===1?5:k===3?18:11);j++){
  let u=frac(t/(1.6+rnd(j+13))+rnd(j+4)),x=10+445*rnd(j+21)+13*u,r=2.3*sin(PI*u)
  oval(c,x,53-u*(26+rnd(j+3)*21),r,r,'#fff090')
 }
 for(let j=0;j<(k===1?2:5);j++){
  let u=frac(t*(.34+.18*rnd(j+49))+rnd(j+55)),x=22+431*rnd(j+14)+5*sin(t+j*7),f=sin(PI*u),y=-6+3.5*sin(x*.058+t*1.57)+1.7*sin(x*.092+t)-f*(7+rnd(j+9)*9)
  oval(c,x,y,4*f,4*f,'#bd4925');oval(c,x,y,2.8*f,2.8*f,'#ffca48')
 }
}
function galaxy(c,k){
 if(!k){
  for(const x of [80,377]){
   c.save();c.translate(x+5*sin(t*.72+x),39+3*cos(t+x));c.rotate(-.25);c.scale(1,.52);c.rotate(t*.52+x);tile(c,6,0,0,x===80?1:.83);c.restore()
  }
  for(const [x,y] of [[27,24],[143,42],[197,23],[304,30],[445,29],[343,61],[63,62]])tile(c,7,x,y,.68+.27*sin(x+t*2.3))
  for(let i=0;i<6;i++){let u=frac(t/(1.65+rnd(i+72))+rnd(i+91));c.globalAlpha=sin(PI*u)*.88;tile(c,7,12+456*rnd(i+84)+6*sin(u*5+i),-11-u*(14+20*rnd(i+56)),.47)}
  c.globalAlpha=1;return
 }
 const groups=k===1?[[109,40,46,.9],[390,47,23,.54]]:k===2?[[112,41,67,1],[375,45,38,.65]]:[[240,43,113,1]]
 if(k>1){
  let p=curve(u=>[480*u,48+11*sin(u*9+.33*t)+7*sin(u*14-1.1*t)])
  line(c,p,'#ffabb554',18);line(c,p,'#ffddbd77',2)
 }
 for(const [x,y,r,alpha] of groups){
  c.save();c.translate(x+4*sin(t*.6+x),y+2*cos(t+x));c.rotate(k===3?-.08:-.19);c.scale(1,k===3?.23:.42)
  c.globalAlpha=alpha;haze(c,0,0,r*1.6,r*1.4,'#ffddaf',.8)
  for(let j=0;j<(k===3?3:2);j++){
   const angle=j*TAU/(k===3?3:2)+t*(k===1?.35:k===2?.53:.73)+x
   const pos=u=>[cos(angle+u*4.4)*u*r,sin(angle+u*4.4)*u*r]
   const spiral=curve(pos,42)
   if(k>1)line(c,spiral,'#ff9b845a',r*.38)
   for(let i=0;i<18;i++){
    const u=i/18;c.globalAlpha=alpha*(1-u*u)
    line(c,curve(v=>pos((v+i)/18),4),k===1?'#ffd4a5':j===1?'#ffe2aa':'#ffbdba',r*(.24-.19*u))
   }
   c.globalAlpha=alpha
  }
  haze(c,0,0,r*.54,r*.65,'#fffdd4');oval(c,0,0,r*.17,r*.17,'#fff7bb')
  c.restore()
 }
 if(k===3)for(let i=0;i<3;i++){
  const a=frac(i*.33+t*.28),pos=u=>[u*540-30,45+16*sin(u*6.8+i)]
  let [x,y]=pos(a);line(c,curve(u=>pos(a-.14*u),15),'#ffddaa91',3);star(c,x,y,6)
 }
 sparkle(c,k===1?7:13,22,47,.27,'#ffecbf');sparkle(c,4,-21,12,.37,'#ffd895')
}
function voidSea(c,k){
 const ph=t*1.45+.8,upper=[],lower=[]
 for(let i=0;i<=80;i++){
  let u=i/80,x=i*6,m=48-17*u-5*sin(TAU*u)+2.5*sin(ph+TAU*u),w=1.6+(15-5*cos(ph))*sin(PI*u)**1.35*(.85+.15*cos(ph+u*TAU))
  if(k===1){m=43-10*u+4*sin(6*u+t*.7);w=1+(10+2*cos(t))*sin(PI*u)}
  if(k===2){m=45-11*u+3*sin(8*u+t*.84);w=1+(19+3*sin(ph))*Math.sqrt(sin(u*PI))*(.94+.06*cos(9*u+t))}
  if(k===3){m=42+3*sin(u*TAU+ph);w=1+(23+3*cos(ph))*sin(PI*u)**2.4}
  upper.push([x,m-w]);lower.push([x,m+w])
 }
 const trace=arr=>curve(u=>arr[Math.round(u*(arr.length-1))],arr.length-1)
 const slit=trace(upper)
 for(const [x,y] of lower.slice().reverse())slit.lineTo(x,y)
 slit.closePath()
 if(k===2||k===3){line(c,slit,'#da467688',16);line(c,slit,'#ff928799',10)}
 c.fillStyle=k?grad(c,14,68,'#70255f','#1b123f','#431e62'):'#160f36';c.fill(slit)
 c.save();c.clip(slit)
 if(k===2){
  for(let j=1;j<=3;j++){
   for(let s of [-1,1])line(c,curve(u=>{let i=Math.round(u*80),[x,y]=upper[i],w=(lower[i][1]-y)/2;return [x,y+w+s*w*(.86-.18*j+.13*sin(9*u+t+j))]},80),'#97459a66',2.7)
  }
 }
 if(k===3){
  for(let i=0;i<5;i++){let f=frac(i*.2+t*.25);c.globalAlpha=sin(PI*f);ellipseRing(c,240,42,158*(1-f)+2,30*(1-f)+1,'#b584ff',2.4)}
  c.globalAlpha=1;haze(c,240,42,64,25,'#e76afb');star(c,240,42,10+2*sin(t*3),'#fff6fa')
 }
 for(let i=0;i<(k===3?25:7);i++){
  let idx=13+i*9+Math.round(2*sin(ph+i)),q=.5+.14*sin(i*11+ph*.3)
  if(k===3){idx=Math.round(40+(i%2?1:-1)*39*(1-frac(t*.27+rnd(i))));q=.18+.64*rnd(i+9)}
  let [x,y]=upper[idx];y+=(lower[idx][1]-y)*q
  c.globalAlpha=.6+.38*sin(ph*2+i)
  if(!k)tile(c,7,x,y,.21+.16*rnd(i+12));else star(c,x,y,1.3+2.4*rnd(i+12),'#ffd9ff')
 }
 c.restore()
 for(let arr of [upper,lower]){
  const p=trace(arr);line(c,p,'#692262',k===1?3:5);line(c,p,k===2?'#ff96ab':'#ed73ae',k===1?1.8:2.6)
 }
 line(c,trace(upper.slice(4,38)),'#ffb496',2.6)
 const [x,y]=upper[Math.round(24+9*sin(ph))]
 if(!k)tile(c,7,x,y,.55+.14*cos(ph));else star(c,x,y,k===1?3:5,'#fff4dc')
 for(let j=0;j<(k===1?4:9);j++){let a=frac(t*.42+rnd(j+43));c.globalAlpha=sin(PI*a);tile(c,7,12+441*rnd(j+19)+a*12,12+a*11,.31)}
 for(let i=0;i<5;i++){let a=frac(t*.4+rnd(i+78));c.globalAlpha=sin(PI*a);tile(c,7,20+440*rnd(i+23),-21+17*a,.37)}
 c.globalAlpha=1
}
function paint(c,k){
 const H=base.height,w=H===1048?440.8:569.4,s=w/480,bottom=H-157,top=bottom-74.4*s,z=state.theme
 c.save();if(zoom)c.translate(0,157+252-H)
 c.drawImage(base,0,0)
 c.translate((591-w)/2,top);c.scale(s,s);c.beginPath();c.rect(0,-75,480,149.4);c.clip()
 c.lineCap=c.lineJoin='round'
 c.fillStyle=grad(c,-55,1,'#ff8a2600','#ff762948');c.fillRect(0,-55,480,56)
 const rear=curve(a=>[480*a,-6+3.5*sin(a*480*.058+t*1.57)+1.7*sin(a*480*.092+t)]),front=curve(a=>[480*a,wave(480*a)])
 const ink=['#632134','#462039','#38213d'][z]
 band(c,rear,['#ff742f','#ee6558','#f4506a'][z]);line(c,rear,ink,2.4)
 band(c,front,grad(c,0,94,...tones[z][k]))
 ;[solar,galaxy,voidSea][z](c,k)
 c.translate(0,3);line(c,front,'#ffdd75',6);c.translate(0,-3);line(c,front,ink,3.3)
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
